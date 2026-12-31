extends Node3D
## Shared player input and presentation for both boards.
signal pig_sound(sample: AudioStreamWAV)

const Controller = preload("res://scripts/navigation/navigation_controller.gd")
const Layout = preload("res://scripts/defense/defense_layout.gd")
const Trial = preload("res://scripts/defense/defense_trial.gd")
const Board = preload("res://scripts/defense/defense_board.gd")
const Hud = preload("res://scripts/defense/defense_hud.gd")
const Projectiles = preload("res://scripts/defense/projectile_models.gd")
const Portals = preload("res://scripts/defense/bridge_portals.gd")
const TowerMotion = preload("res://scripts/defense/tower_motion.gd")
const PigLauncher = preload("res://scripts/defense/pig_launcher.gd")
const MOUSE: int = -1
const NONE: int = -2
# At the furthest corner the elevated road, rig and health bar project
# roughly 5.3 world units from the pivot. Keep them and all pads on screen.
const MIN_VIEW_SPAN: float = 11.0

var nav: Controller
var camera: OrthoOrbitCamera
var trial: Trial
var portals: Portals
var projectiles: Projectiles
var hud: Hud
var board: Board = Board.new()
var pads: Array[Node3D] = []
var towers: Dictionary = {}
var selected: int = -1
var water_level: float = -1.6
var pig_playlist := PigLauncher.Playlist.new()
var launcher: PigLauncher
var emblem: BaseButton = BaseButton.new()
var _island_art: Node3D
var _overlay_open := false
var _secret_taps: int = 0
var _last_tap: int = 0
var _pressed: int = NONE
var _last_phase: int = -1
var _origin: Vector2
var _touches: Dictionary = {}


func attach_view(island_art: Node3D) -> void:
	_island_art = island_art
	trial.name = "Trial"
	trial.configure(nav, camera)
	add_child(trial)
	portals = Portals.new()
	portals.name = "BridgePortals"
	portals.trial = trial
	trial.add_child(portals)
	projectiles = Projectiles.new()
	projectiles.name = "Projectiles"
	projectiles.trial = trial
	trial.add_child(projectiles)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "Interface"
	layer.layer = 3
	add_child(layer)
	board.name = "Board"
	board.trial = trial
	board.camera = camera
	layer.add_child(board)
	hud.name = "Hud"
	hud.trial = trial
	layer.add_child(hud)
	emblem.name = "Emblem"
	emblem.position = Vector2(34, 32)
	emblem.size = Vector2(62, 62)
	emblem.focus_mode = Control.FOCUS_NONE
	emblem.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	emblem.tooltip_text = "这里好像藏着什么……连点三下试试"
	emblem.pressed.connect(_tap_emblem)
	hud.add_child(emblem)
	hud.rotate.connect(camera.step_quadrant)
	hud.deploy.connect(deploy)
	hud.action.connect(action)
	trial.changed.connect(_sync)
	trial.fired.connect(_on_shot)
	trial.shell_launched.connect(_position_shell)
	camera.view_drag_started.connect(_cancel_press)
	camera.gesture_release_consumed.connect(_end_gesture)
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()
	_flush_headless_meshes()


## The landing, risers and route markers share the deck builder's horizontal
## distances. Blend around each nosing to keep the foot lift continuous.
func _stair_height(a: Vector3, b: Vector3, t: float, half_width: float) -> float:
	var along: float = Layout.floor_point(a).distance_to(Layout.floor_point(b)) * t
	var y: float = CampaignArt.sample_stair_y(a, b, along, half_width)
	if y == a.y or y == b.y:
		return y
	var count: int = maxi(2, ceili(absf(b.y - a.y) / CampaignArt.MirageBuilders.MAX_STEP_RISE))
	var f: float = inverse_lerp(a.y, b.y, y) * count
	var edge: float = roundf(f)
	var lo: float = maxf(0, edge - 0.5)
	var hi: float = minf(count, edge + 0.5)
	var lift: float = smoothstep(maxf(0, edge - 0.31), minf(count, edge + 0.22), f)
	return lerpf(a.y, b.y, lerpf(lo, hi, lift) / count)


func _tap_emblem() -> void:
	var now: int = Time.get_ticks_msec()
	_secret_taps = _secret_taps + 1 if now - _last_tap < 750 else 1
	_last_tap = now
	if _secret_taps >= 3:
		_secret_taps = 0
		_launch()


func _launch() -> void:
	if _overlay_open or not emblem.visible:
		return
	if launcher == null:
		launcher = PigLauncher.new(pig_playlist)
		launcher.name = "PigLauncher"
		add_child(launcher)
		launcher.sound.connect(pig_sound.emit)
	launcher.launch(camera, water_level)


func set_overlay_open(opened: bool) -> void:
	# Modal controls keep running. The island, moving platforms, creatures,
	# projectiles and model-bound tweens all resume on the same frame.
	if opened == _overlay_open:
		return
	_overlay_open = opened
	emblem.visible = not opened
	board.visible = not opened
	var mode := PROCESS_MODE_DISABLED if opened else PROCESS_MODE_INHERIT
	trial.process_mode = mode
	_island_art.process_mode = mode
	board.process_mode = mode
	nav.process_mode = mode
	for tower: Node3D in towers.values():
		tower.process_mode = mode
	if launcher:
		launcher.process_mode = mode
		launcher.visible = not opened and launcher.flying


func _flush_headless_meshes() -> void:
	# Godot 4.3's dummy renderer has no frame draw to flush new primitive
	# meshes. Removing a pad/tower before that flush leaves a stale mesh RID.
	if DisplayServer.get_name() == "headless":
		RenderingServer.force_draw(false)


func _fit_camera() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var lens: Camera3D = camera.get_camera_3d()
	lens.keep_aspect = Camera3D.KEEP_WIDTH if size.x < size.y else Camera3D.KEEP_HEIGHT


func _process(_delta: float) -> void:
	hud.set_bearing(camera.get_current_yaw_deg())
	board.hide_guides = launcher != null and launcher.flying
	if hud.preview != camera.is_transitioning() or hud.inspecting != camera.is_inspecting_stairs():
		hud.inspecting = camera.is_inspecting_stairs()
		hud.preview = camera.is_transitioning()
		board.hovered = -1
		hud.refresh()


func _sync() -> void:
	camera.can_inspect_stairs = trial.phase == Trial.Phase.PLAN
	if trial.phase == Trial.Phase.REPORT:
		selected = -1
	if _last_phase != trial.phase or selected != hud.selected:
		_pressed = NONE
		hud.cancel_press()
		_last_phase = trial.phase
	board.selected = selected
	hud.selected = selected
	hud.refresh()


func select_site(site: int) -> void:
	if camera.is_transitioning() or trial.phase == Trial.Phase.REPORT:
		return
	selected = site if site >= 0 and site < pads.size() else -1
	_sync()


func deploy() -> void:
	pass


func action() -> void:
	pass


func _special_key(_code: int) -> bool:
	return false


func _install(site: int, tower: Node3D, upgrade := false) -> void:
	pads[site].add_child(tower)
	towers[site] = tower
	if tower.has_node("EmitterCrystal"):
		var head := TowerMotion.new()
		head.name = "FiringHead"
		tower.add_child(head)
		head.mount(trial, site)
	_flush_headless_meshes()
	# An upgrade keeps the footprint. New buildings rise from their base.
	tower.scale = Vector3(0.96, 0.78, 0.96) if upgrade else Vector3(0.62, 0.04, 0.62)
	var tween := tower.create_tween()
	tower.set_meta(&"rise", tween)
	tween.tween_property(tower, "scale", Vector3(0.97, 1.06, 0.97), 0.12 if upgrade else 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(tower, "scale", Vector3.ONE, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _remove(site: int) -> void:
	var placed: Node3D = towers[site]
	towers.erase(site)
	placed.hide()
	placed.queue_free()


func _on_shot(site: int, target: Vector3) -> void:
	var tower: Node3D = towers.get(site) as Node3D
	if not is_instance_valid(tower):
		return
	# Night construction can complete on the same tick as the first shot.
	if tower.has_meta(&"rise"):
		var rise := tower.get_meta(&"rise") as Tween
		if rise.is_valid():
			rise.kill()
			tower.scale = Vector3.ONE
		tower.remove_meta(&"rise")
	var head := tower.get_node_or_null("FiringHead") as TowerMotion
	if head != null:
		head.fire(target)


func _position_shell(site: int, shell: Trial.Shell) -> void:
	var tower: Node3D = towers.get(site) as Node3D
	if is_instance_valid(tower):
		var muzzle: Node3D = tower.get_node_or_null("MuzzlePoint") as Node3D
		if muzzle != null:
			shell.start = muzzle.global_position


func pick_site(point: Vector2) -> int:
	var best: int = -1
	var closest: float = INF
	var px: float = camera.get_pixels_per_world_unit()
	for i: int in range(trial.positions.size()):
		var center: Vector2 = camera.project_world_to_screen(trial.positions[i])
		# Include both the projected plinth and its number, plus the tower crown.
		var high: float = -px * 0.9 if i in towers else -px * 0.14
		var offset: Vector2 = point - center
		offset.y -= clampf(offset.y, high, px * 0.33 + 8.0)
		var distance: float = offset.length()
		if distance < maxf(25.0, px * 0.53) and distance < closest:
			closest = distance
			best = i
	return best


func _cancel_press(_quadrant: int, _revision: int) -> void:
	_pressed = NONE


func _end_gesture(index: int) -> void:
	_touches.erase(index)
	if _pressed == index:
		_pressed = NONE


func _input(event: InputEvent) -> void:
	# A canceled touch delivers its emulated mouse release first.
	if event.is_canceled() or (event is InputEventKey and event.pressed and not event.echo):
		hud.cancel_press()
		_pressed = NONE
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	# A new press must not complete an old gesture released over a button.
	if event is InputEventMouseButton and event.pressed:
		_pressed = NONE
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			if not _touches.is_empty():
				hud.cancel_press()
			_pressed = NONE
			_touches[touch.index] = true
		else:
			_touches.erase(touch.index)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_touches.clear()
		_pressed = NONE
		if hud != null:
			hud.cancel_press()


func _unhandled_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if not key.pressed or key.echo:
			return
		var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
		if _special_key(code):
			pass
		elif code == KEY_P:
			_launch()
		elif code >= KEY_1 and code <= KEY_9 and code < KEY_1 + trial.positions.size():
			select_site(code - KEY_1)
		elif code == KEY_0 and trial.positions.size() >= 10:
			select_site(9)
		elif code == KEY_MINUS and trial.positions.size() >= 11:
			select_site(10)
		elif code == KEY_ESCAPE:
			select_site(-1)
		elif code == KEY_ENTER or code == KEY_KP_ENTER:
			deploy()
		elif code == KEY_SPACE:
			action()
		else:
			return
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			_pointer(MOUSE, button.position, button.pressed)
	elif event is InputEventMouseMotion and not camera.is_transitioning():
		board.hovered = pick_site((event as InputEventMouseMotion).position)
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		_pointer(touch.index, touch.position, touch.pressed)


func _pointer(id: int, point: Vector2, down: bool) -> void:
	if down:
		_pressed = id if _touches.size() < 2 and not camera.is_transitioning() else NONE
		_origin = point
	elif _pressed == id:
		_pressed = NONE
		if point.distance_to(_origin) < camera.drag_deadzone_px:
			select_site(pick_site(point))
