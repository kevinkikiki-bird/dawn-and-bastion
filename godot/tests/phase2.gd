extends SceneTree
## Run the production defense scene. Step the shared enemy/projectile clock at
## 60 Hz, independently of frame rate. Use real viewport events for controls.

const Game = preload("res://scripts/defense/defense_sandbox.gd")
const Scene = preload("res://scenes/main/defense_sandbox.tscn")
const Layout = preload("res://scripts/defense/defense_layout.gd")
const Trial = preload("res://scripts/defense/defense_trial.gd")
const Traveler = preload("res://scripts/navigation/route_unit.gd")
const DT: float = 1.0 / 60.0

var game: Game
var trial: Trial
var camera: OrthoOrbitCamera
var checks: int = 0
var failures: int = 0
var hits: int = 0
var shots: int = 0
var kills_on_seam: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + description)


func _run() -> void:
	game = Scene.instantiate() as Game
	root.add_child(game)
	trial = game.trial
	camera = game.camera
	trial.set_physics_process(false)
	trial.fired.connect(func(_site: int, _target: Vector3) -> void: shots += 1)
	trial.impact.connect(_on_impact)
	await process_frame
	await process_frame
	_check(game.nav.split_fork == 11, "event branches at the west junction")
	_check(game.pads.size() == 5 and trial.built.is_empty(), "five vacant sites")
	_check(game.nav.get_route_cost() == 8 and not game.board.sections.is_empty(), "initial route ready")
	_check(not game.nav.is_physics_processing(), "single movement clock")
	_check(not (game.island.get_node("CanvasLayer") as CanvasLayer).visible, "engineering controls hidden")
	_key(KEY_B)
	_key(KEY_P)
	_check(game.island.enable_baseline_detour and not game.island.get_test_occlusion_pillar().visible, "debug keys inactive")
	camera.snap_duration_sec = 0.0
	_geometry()
	await process_frame
	await _controls()
	_targeting()
	_combat()
	_rotations()
	_fork_boundary()
	await process_frame
	await process_frame
	_check(game.nav.get_child_count() == 0, "all travelers reclaimed")
	print("Phase 2: %d checks, %d failures" % [checks, failures])
	game.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)


func _on_impact(point: Vector3, defeated: bool) -> void:
	hits += 1
	if defeated:
		for enemy: Trial.Enemy in trial.enemies:
			if enemy.actor.crossing and enemy.aim_point().is_equal_approx(point):
				kills_on_seam += 1


func _geometry() -> void:
	var start_zoom: float = camera.get_ortho_size()
	for q: int in range(4):
		camera.snap_to_quadrant(q)
		var sections: Array[Dictionary] = game.board.sections
		var cost: float = 0.0
		var clearance: float = INF
		for segment: Dictionary in sections:
			cost += segment.cost
			var a: Vector2 = Layout.floor_point(segment.a)
			var b: Vector2 = Layout.floor_point(segment.b)
			for p: Vector3 in Layout.POSITIONS:
				var pad: Vector2 = Layout.floor_point(p)
				var closest: Vector2 = Geometry2D.get_closest_point_to_segment(pad, a, b)
				clearance = minf(clearance, pad.distance_to(closest))
		_check(is_equal_approx(cost, game.nav.get_route_cost()), "Q%d seam cost retained" % q)
		_check(sections.size() == game.nav.get_route().size() - (2 if q < 2 else 1), "Q%d omit air gaps" % q)
		_check(clearance > 0.52 + 0.5, "Q%d pads clear the whole road" % q)
		for zoom: float in [camera.min_ortho_size, start_zoom, camera.max_ortho_size]:
			camera.set_ortho_size(zoom)
			for i: int in range(game.pads.size()):
				var center: Vector2 = _site(i)
				var label: Vector2 = center + Vector2.DOWN * (camera.get_pixels_per_world_unit() * 0.33 + 8.0)
				var can_pick: bool = true
				for point: Vector2 in [center, label]:
					game.select_site(-1)
					_click(point)
					can_pick = can_pick and root.get_visible_rect().has_point(point) and game.selected == i
				_check(can_pick, "Q%d zoom %.2f click pad and number %d" % [q, zoom, i + 1])
		game.select_site(-1)
		camera.set_ortho_size(start_zoom)
		_sample_walk(q)
	camera.snap_to_quadrant(0)


func _sample_walk(q: int) -> void:
	# Measure the real actor at equal time intervals, independently of circle clipping.
	var id: int = game.nav.spawn_unit()
	var actor: Traveler = game.nav.get_unit(id)
	_check(actor.visual.has_node("Rig/LeftFoot"), "Q%d articulated actor installed" % q)
	var samples: int = 2400
	var dt: float = game.nav.get_route_cost() / (samples * game.nav.speed)
	var counts: Array[int] = [0, 0, 0, 0, 0]
	var combined: int = 0
	var valid: bool = true
	var previous: float = INF
	for n: int in range(samples):
		game.nav.advance_units(dt * (0.5 if n == 0 else 1.0))
		var current: float = game.nav.remaining_cost(id)
		valid = valid and current < previous and current > 0.0
		previous = current
		var covered: bool = false
		for i: int in range(counts.size()):
			if Layout.in_range(i, actor.global_position):
				counts[i] += 1
				covered = covered or i in [0, 1, 2]
		if covered:
			combined += 1
	_check(valid, "Q%d remaining cost decreases across seam and corners" % q)
	for i: int in range(counts.size()):
		var actual: float = float(counts[i]) / samples
		_check(absf(actual - Layout.coverage([i], game.board.sections)) < 0.002, "Q%d coverage site %d" % [q, i + 1])
	var expected: float = float(combined) / samples
	_check(absf(expected - Layout.coverage([0, 1, 2], game.board.sections)) < 0.002, "Q%d no overlap double count" % q)
	_check(game.nav.despawn_unit(id) and not game.nav.despawn_unit(id), "despawn once")
	_check(game.nav.get_unit(id) == null and is_inf(game.nav.remaining_cost(id)), "no stale target")


func _site(site: int) -> Vector2:
	return camera.project_world_to_screen(game.pads[site].global_position)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)


func _button(name: String) -> void:
	var button: Button = game.hud.get_node(name) as Button
	_click(button.get_global_rect().get_center())


func _click(point: Vector2) -> void:
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _touch(index: int, point: Vector2, down: bool, canceled: bool = false) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.position = point
	event.index = index
	event.pressed = down
	event.canceled = canceled
	root.push_input(event, true)


func _drag(index: int, point: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = point
	root.push_input(event, true)


func _controls() -> void:
	var version: int = game.nav.get_path_version()
	var start_zoom: float = camera.get_ortho_size()
	var p: Vector2 = _site(1)
	_touch(0, p, true)
	_touch(0, p, false, true)
	_check(game.selected == -1, "cancelled tap ignored")
	var button: Vector2 = (game.hud.get_node("Left") as Button).get_global_rect().get_center()
	_touch(0, p, true)
	_touch(0, button, false)
	_touch(0, button, true)
	_touch(0, p, false)
	_check(game.selected == -1 and game.hud.quadrant == 0, "releases across controls leave no stale tap")
	_touch(0, p, true)
	_touch(1, p + Vector2(100, 0), true)
	_drag(1, p + Vector2(180, 0))
	_touch(1, p + Vector2(180, 0), false)
	_touch(0, p, false)
	_check(game.selected == -1 and camera.get_ortho_size() < start_zoom, "pinch does not select")
	camera.set_ortho_size(start_zoom)
	_touch(0, p, true)
	_drag(0, p + Vector2(25, 0))
	_drag(0, p)
	_touch(0, p, false)
	_check(game.selected == -1, "drag back to start is not a tap")
	_touch(0, p, true)
	_touch(0, p + Vector2(2, 0), false)
	_check(game.selected == 1 and trial.built.is_empty() and game.hud.coverage == 74, "tap only previews")
	_button("Deploy")
	_check(trial.built == [1] and game.towers.has(1), "deploy by button")
	_key(KEY_3)
	_key(KEY_ENTER)
	_click(_site(3))
	_key(KEY_ENTER)
	_check(trial.built == [1, 2, 3] and game.towers.size() == 3, "keyboard and pointer build")
	_key(KEY_5)
	_key(KEY_ENTER)
	_check(trial.built.size() == 3 and not game.towers.has(4), "three slots only")
	_check(not trial.toggle(-1) and not trial.toggle(5), "reject invalid sites")
	_click(_site(3))
	_button("Deploy")
	_check(trial.built == [1, 2] and not game.towers.has(3), "vacate site")
	_check(game.nav.get_path_version() == version, "building never changes path")
	_key(KEY_2)
	_button("Right")
	_check(game.hud.quadrant == 1 and game.hud.coverage == 18, "same tower under Q1")
	_check((game.towers[1] as Node3D).global_position == Layout.POSITIONS[1], "tower world position fixed")
	_key(KEY_ESCAPE)
	# On the north route, site 3 already covers the final stretch in site 2's range.
	_check(game.selected == -1 and game.hud.coverage == 67, "deselect shows union of covered road")
	_button("Left")
	camera.snap_duration_sec = 0.12
	_key(KEY_E)
	_key(KEY_E)
	_key(KEY_1)
	_key(KEY_SPACE)
	_check(camera.is_transitioning() and game.selected == -1 and trial.phase == Trial.Phase.PLAN, "preview gates board actions")
	await create_timer(0.3).timeout
	_check(game.hud.quadrant == 2 and game.nav.get_route_cost() == 16, "rapid camera steps accumulate")
	_key(KEY_Q)
	_key(KEY_E)
	await create_timer(0.3).timeout
	_check(game.hud.quadrant == 2 and not camera.is_transitioning(), "quick reversal leaves no pending step")
	camera.snap_duration_sec = 0
	_button("Trial")
	_key(KEY_2)
	_key(KEY_ENTER)
	_check(trial.phase == Trial.Phase.DEFEND and trial.built == [1, 2] and not trial.start(), "combat freezes formation")
	_key(KEY_SPACE)
	_check(trial.phase == Trial.Phase.PLAN and trial.built == [1, 2], "abort keeps formation")
	_formation([])


func _formation(sites: Array[int]) -> void:
	if trial.phase != Trial.Phase.PLAN:
		game.action()
	for site: int in trial.built.duplicate():
		if site not in sites:
			game.select_site(site)
			game.deploy()
	for site: int in sites:
		if site not in trial.built:
			game.select_site(site)
			game.deploy()
	game.select_site(-1)


func _tick(count: int) -> void:
	for n: int in range(count):
		trial._physics_process(DT)


func _targeting() -> void:
	_formation([])
	camera.snap_to_quadrant(0)
	game.action()
	_tick(140)
	_check(trial.enemies.size() == 2, "two targets in range")
	var lead: Trial.Enemy = trial.enemies[0]
	var rear: Trial.Enemy = trial.enemies[1]
	trial.enemies.reverse()
	_check(trial._choose_target(0) == lead, "closest to core wins over array order")
	lead.pending = Trial.DAMAGE * 3
	_check(trial._choose_target(0) == rear, "already lethal arrows reserve target")
	_check(trial._choose_target(4) == null, "no target beyond horizontal range")
	lead.pending = 0
	# The leader has just passed the fork. Only the rear can change roads.
	var version: int = game.nav.get_path_version()
	_key(KEY_E)
	_check(game.hud.quadrant == 1 and game.nav.get_path_version() == version + 1, "change immediately after fork")
	_check(101 in lead.actor.route and 102 in rear.actor.route and lead.actor.needs_portal, "same wave uses two roads")
	_check(game.nav.on_old_branch(lead.actor) and not game.nav.on_old_branch(rear.actor), "mark only the separated front group")
	game.action()
	# Stress a health change after two towers have committed their arrows.
	_formation([0, 3])
	for same_tick: bool in [false, true]:
		game.action()
		_tick(34)
		_check(trial.arrows.size() == 2 and trial.enemies.size() == 1, "two simultaneous attackers")
		var target: Trial.Enemy = trial.enemies[0]
		target.health = 1
		if same_tick:
			trial.arrows[1].flight_time = trial.arrows[0].flight_time
		var before: int = hits
		_tick(10)
		_check(trial.kills == 1 and hits == before + 1, "one lethal impact even with redundant arrows")
		_check(trial.arrows.is_empty() and target.pending == 0 and game.nav.get_unit(target.id) == null, "cancel surplus shots")
		game.action()


func _wave(q: int, sites: Array[int], expected_kills: int) -> void:
	_formation(sites)
	camera.snap_to_quadrant(q)
	shots = 0
	hits = 0
	kills_on_seam = 0
	game.action()
	_tick(60 * 23)
	var label: String = "Q%d %s" % [q, str(sites)]
	_check(trial.phase == Trial.Phase.REPORT and trial.spawned == Trial.COUNT, label + " wave finished")
	_check(trial.kills == expected_kills and trial.kills + trial.leaks == Trial.COUNT, label + " exact outcome")
	_check(trial.core_hp() == 100 - (Trial.COUNT - expected_kills) * Trial.CORE_DAMAGE, label + " core damage")
	_check(trial.enemies.is_empty() and trial.arrows.is_empty() and not camera.is_seam_locked(), label + " clean end")
	_check(shots >= hits and hits >= trial.kills * 3, label + " damage requires impacts")
	if expected_kills == 6:
		_check(hits == 18 and shots == hits, label + " no overkill")
	_tick(120)
	_check(trial.kills == expected_kills and trial.kills + trial.leaks == Trial.COUNT, label + " stable result")
	game.action()
	_check(trial.built == sites and trial.core_hp() == 100 and trial.spawned == 0, label + " reset")


func _combat() -> void:
	_wave(0, [], 0)
	_wave(0, [1], 6)
	_check(kills_on_seam > 0, "defeat mid-crossing tested")
	_wave(1, [1], 3)
	_wave(0, [2], 0)
	_wave(1, [2], 6)
	_wave(2, [3], 6)
	_wave(3, [3], 6)
	_wave(0, [0, 1, 2], 6)
	_wave(1, [0, 1, 2], 6)
	_wave(2, [0, 1, 2], 6)
	_wave(3, [0, 1, 2], 6)


func _rotations() -> void:
	_formation([0])
	camera.snap_to_quadrant(0)
	game.action()
	_tick(34)
	_check(trial.arrows.size() == 1 and trial.enemies.size() == 1, "one arrow in flight before fork")
	var enemy: Trial.Enemy = trial.enemies[0]
	var remaining: float = game.nav.remaining_cost(enemy.id)
	var before: int = shots
	var p: Vector2 = Vector2(800, 300)
	_touch(0, p, true)
	_drag(0, p - Vector2(290, 0))
	_tick(240)
	_check(camera.is_transitioning() and game.nav.remaining_cost(enemy.id) == remaining, "preview holds travel")
	_check(trial.spawned == 1 and enemy.health == Trial.HP and shots == before, "no free shots, hits or spawns")
	_touch(0, p - Vector2(290, 0), false)
	_check(game.hud.quadrant == 1 and 102 in enemy.actor.route and game.nav.remaining_cost(enemy.id) > remaining, "reroute before fork")
	_tick(25)
	_check(enemy.health == Trial.HP - Trial.DAMAGE, "arrow keeps target across accepted route change")
	_formation([])
	game.action()
	_tick(185)
	enemy = trial.enemies[0]
	var actor: Traveler = enemy.actor
	_check(not camera.is_seam_locked() and actor.crossing, "can rotate on occupied north bridge")
	enemy.health = 34
	remaining = game.nav.remaining_cost(enemy.id)
	_key(KEY_E)
	_check(game.hud.quadrant == 2 and actor.needs_portal and 31 in trial.enemies[1].actor.route, "rear takes stairs")
	_check(game.nav.remaining_cost(enemy.id) == remaining and actor.visual.position.is_zero_approx(), "no time lost or visual hanging above lip")
	_tick(48)
	_check(actor.portal_progress > 0 and actor.portal_progress < 0.5 and actor.visual.global_position.y < 0, "drop through north lip")
	var progress: float = actor.portal_progress
	_key(KEY_Q)
	_key(KEY_Q)
	_check(actor.portal_progress == progress and actor.needs_portal, "no rewinding a fall")
	_tick(22)
	_check(actor.portal_progress > 0.5 and actor.global_position.z <= -3.5 and actor.global_position.y == 2.0, "emerge on original north bridge")
	_tick(22)
	_check(not actor.crossing and not actor.needs_portal and actor.visual.scale == Vector3.ONE, "clear transfer state")
	_check(game.nav.get_unit(enemy.id) == actor and enemy.health == 34, "one traveler and original health")
	_tick(1300)
	_check(trial.leaks == 6 and trial.spawned == 6 and trial.core_hp() == 40, "split wave settles once")
	game.action()
	_check(trial.enemies.is_empty() and trial.arrows.is_empty(), "reset clears actors")
	camera.snap_to_quadrant(0)
	game.action()
	_tick(185)
	_touch(0, p, true)
	_drag(0, p - Vector2(290, 0))
	_touch(0, p - Vector2(290, 0), false)
	_check(game.hud.quadrant == 1 and trial.enemies[0].actor.needs_portal, "touch turns while east bridge occupied")
	_tick(50)
	_check(trial.enemies[0].actor.portal_progress > 0.0, "abort inside portal")
	game.action()
	_check(trial.enemies.is_empty() and trial.kills == 0 and trial.leaks == 0, "no stranded actors on abort")
	camera.snap_to_quadrant(0)
	_formation([1])
	game.action()
	_tick(134)
	_check(not trial.arrows.is_empty(), "arrow in flight before abort")
	game.action()
	_tick(100)
	_check(trial.arrows.is_empty() and trial.spawned == 0 and trial.core_hp() == 100, "no delayed hits after abort")


func _fork_boundary() -> void:
	_formation([])
	camera.snap_to_quadrant(0)
	game.action()
	trial._spawn(Trial.Enemy.new())
	var target: Trial.Enemy = trial.enemies[0]
	var actor: Traveler = target.actor
	game.nav.advance_units(2.0 / game.nav.speed)
	_check(actor.route[0] == 11 and not actor.past_fork(11), "at the fork is not past the fork")
	_key(KEY_E)
	_check(102 in actor.route and not actor.needs_portal, "at the fork chooses new road")
	game.nav.advance_units(0.01 / game.nav.speed)
	_key(KEY_Q)
	_check(102 in actor.route and actor.needs_portal and game.nav.on_old_branch(actor), "one step commits to original bridge")
	_key(KEY_E)
	_check(not actor.needs_portal and not game.nav.on_old_branch(actor), "reconnect before falling")
	_key(KEY_Q)
	game.nav.advance_units(2.24 / game.nav.speed)
	_check(actor.needs_portal and not actor.inside_portal() and trial._choose_target(0) == target, "visible at entry")
	trial._shoot(0, target)
	game.nav.advance_units(0.15 / game.nav.speed)
	_check(actor.inside_portal() and trial._choose_target(0) == null and trial.in_range(0, actor.global_position), "no new shots while submerged")
	trial._step_arrows(1.0)
	_check(target.health == Trial.HP - Trial.DAMAGE and target.pending == 0, "one shot already airborne still resolves once")
	game.nav.advance_units(0.68 / game.nav.speed)
	_check(actor.visual.position == Vector3.ZERO and actor.visual.scale == Vector3.ONE and not actor.needs_portal, "normal pose restored after overshoot")
	game.action()
