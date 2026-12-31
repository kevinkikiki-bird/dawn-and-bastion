extends TextureRect
## The guide gets one transparent viewport on demand. It owns the displayed
## model, lighting and animation clock, with no actors in the battle world.
const Art = preload("res://scenes/main/campaign_art.gd")
const Head = preload("res://scripts/defense/tower_motion.gd")
const Flowers = preload("res://scenes/main/sunflower_bed.gd")
const Rules = preload("res://scripts/defense/campaign_trial.gd")
const Shield = preload("res://scenes/main/tide_bulwark.gd")
const Lantern = preload("res://scenes/main/kindling_beacon.gd")
const Spire = preload("res://scenes/main/prism_spire.gd")
const Nautilus = preload("res://scenes/main/mist_nautilus.gd")
const AREA := Vector2(352, 220)
const NONE := -2
const MOUSE := -1
# Target height, depth and vertical camera span. Include the tallest pose,
# extended wings, the gun's resting muzzle and the rising harvest grains.
const FRAME := {
	&"spire": Vector3(0.55, 0, 1.52), &"nautilus": Vector3(0.35, 0, 1.04),
	&"slime": Vector3(0.35, 0, 0.99), &"goblin": Vector3(0.42, -0.08, 1.16),
	&"golem": Vector3(0.49, 0, 1.37), &"crab": Vector3(0.25, 0, 0.88),
	&"bat": Vector3(0.98, 0, 1.04), &"ray": Vector3(0.97, 0.08, 0.95),
	&"boss": Vector3(0.56, 0, 1.55), &"farm": Vector3(0.38, 0, 1.17),
	&"arrow": Vector3(0.56, 0, 1.47), &"mortar": Vector3(0.54, 0, 1.45),
	&"frost": Vector3(0.60, 0, 1.61),
	&"bulwark": Vector3(0.30, 0, 0.99), &"beacon": Vector3(0.61, 0, 1.61),
}
const MINE_FRAME := {
	&"slime": Vector3(0.36, 0, 1.01), &"goblin": Vector3(0.40, -0.08, 1.14),
	&"golem": Vector3(0.53, 0, 1.48),
}

var _world := SubViewport.new()
var _art := Art.new()
var _camera := Camera3D.new()
var _track := Node3D.new()
var _model: Node3D
var _weapon: Head
var _field: Flowers
var _speed := 0.0
var _focus := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _press := NONE
var _until_action := 0.0
var _demo_step := 0


func _ready() -> void:
	name = "ModelView"
	expand_mode = EXPAND_IGNORE_SIZE
	size = AREA
	mouse_default_cursor_shape = CURSOR_DRAG
	texture_filter = TEXTURE_FILTER_LINEAR
	_world.own_world_3d = true
	_world.transparent_bg = true
	_world.gui_disable_input = true
	_world.size = Vector2i(AREA * 2.0)
	_world.msaa_3d = Viewport.MSAA_2X
	_world.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_world)
	_world.add_child(_art)
	_art.set_process(false)
	_world.add_child(_track)
	_track.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 0.1
	_camera.far = 12.0
	_camera.environment = Environment.new()
	_camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_camera.environment.ambient_light_color = Color("#e4edff")
	_camera.environment.ambient_light_energy = 0.37
	_camera.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_camera.environment.tonemap_exposure = 0.9
	_light(Vector3(-46, 107, 0), Color("#ffebd4"), 1.24)
	_light(Vector3(-28, -43, 0), Color("#b2ddff"), 0.48)
	texture = _world.get_texture()


func _light(angles: Vector3, tint: Color, power: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = tint
	light.light_energy = power
	_world.add_child(light)


func display(kind: StringName, tier: int, mine: bool, keep_angle := false) -> void:
	cancel_drag()
	_weapon = null
	_field = null
	if _model != null:
		_model.hide()
		_model.queue_free()
	var framing: Vector3 = MINE_FRAME.get(kind, FRAME[kind]) if mine else FRAME[kind]
	_focus = Vector3(0, framing.x, framing.y)
	_camera.size = framing.z
	_pitch = deg_to_rad(23.0 if kind in [&"crab", &"ray", &"farm"] else 18.0)
	if not keep_angle:
		_yaw = deg_to_rad(156.0)
		if kind == &"farm":
			_yaw = deg_to_rad(26.0)
		elif kind == &"mortar":
			_yaw = deg_to_rad(134.0)
	_track.position = Vector3.ZERO
	_aim()
	_until_action = 0.74 if kind == &"bulwark" else 0.42
	_demo_step = 0
	_speed = 0.0
	if kind == &"spire":
		_model = Spire.new()
	elif kind == &"nautilus":
		_model = Nautilus.new()
	elif Rules.STATS.has(kind):
		_speed = float(Rules.STATS[kind].speed)
		_model = _art.make_enemy(kind, mine)
	elif kind == &"bulwark":
		_model = Shield.new()
	elif kind == &"beacon":
		_model = Lantern.new()
	else:
		_model = _art.make_building(kind, tier)
	_track.add_child(_model)
	# The book already casts a soft ellipse beneath the model.
	for part: MeshInstance3D in _model.find_children("*Shadow*", "MeshInstance3D", true, false):
		part.hide()
	if kind == &"farm":
		_field = _model.get_node("SunflowerBed") as Flowers
	elif _model.has_node("EmitterCrystal"):
		_weapon = Head.new()
		_model.add_child(_weapon)
		_weapon.mount()
	if DisplayServer.get_name() == "headless":
		RenderingServer.force_draw(false)


func _aim() -> void:
	var direction := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	_camera.position = _focus + 4.0 * direction
	_camera.look_at(_track.to_global(_focus))


func _process(delta: float) -> void:
	# Move the runner and its camera together. The real walk rig sees the
	# same distance travelled as on a straight road, with no battle clock.
	if _speed > 0:
		_track.position.z -= _speed * minf(delta, 0.05)
		if _track.position.z < -64.0:
			_track.position.z += 64.0
		return
	_until_action -= delta
	if _until_action <= 0:
		if _model is Shield:
			_demo_step = (_demo_step + 1) % 4
			_model.set_integrity([1.0, 0.6, 0.25, 0.0][_demo_step])
			if _demo_step:
				_model.pulse()
		elif _model is Spire:
			_demo_step = (_demo_step + 1) % 4
			_model.set_axis(_demo_step < 2)
			if _demo_step % 2 == 1:
				_model.pulse()
		elif _model is Nautilus:
			_demo_step = 1 - _demo_step
			_model.set_exposed(_demo_step == 1)
		elif _model is Lantern:
			_model.pulse()
		elif _field:
			_field.harvest()
		elif _weapon:
			_weapon.fire(_track.to_global(Vector3.FORWARD))
		_until_action = 1.65 if _field else 1.12


func cancel_drag() -> void:
	_press = NONE


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT:
		return
	var pointer := MOUSE
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		pointer = event.index
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed and _press == NONE:
			_press = pointer
		elif not event.pressed and _press == pointer:
			cancel_drag()
	elif (event is InputEventMouseMotion or event is InputEventScreenDrag) and _press == pointer:
		_yaw = wrapf(_yaw - event.relative.x * TAU / AREA.x, -PI, PI)
		_aim()
	accept_event()
