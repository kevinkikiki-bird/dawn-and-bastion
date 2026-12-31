extends "res://tests/modes.gd"
## Exercise the real event view. The stair surfaces, free orbit and camera
## inspection gesture must agree without touching a player's progress.
const LEVELS := [100, 103, 104, 105, 106, 107, 108, 204, 207]
const PRESS := Vector2(658, 469)
const PULL := Vector2(679, 251)
var min_top := INF
var max_bottom := 0.0
var max_riser := 0.0
var treads := 0
var _sections: Array[Dictionary] = []


func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = Scene.instantiate() as Modes
	game.progress.preview = true
	root.add_child(game)
	await process_frame
	game.switch_to(Modes.Mode.EVENT)
	for id: int in LEVELS + [109, 202]:
		game.change_stage(id)
		await process_frame
		await process_frame
		var view := game.active
		var cam := view.camera
		cam.snap_duration_sec = 0.0
		var points: Array = []
		if id == 100:
			points = view.get_node("Island").get_static_graph_definition().nodes.values()
		else:
			for lane: Array in (view as Normal).battle.stage.lanes:
				points.append_array(lane)
		_sections.clear()
		_frame(cam, points, view.trial.positions, id)
		for q: int in range(4):
			cam.snap_to_quadrant(q)
			_sections.append_array(view.board.sections)
			var pitch: float = -cam.get_camera_3d().get_parent().rotation.x
			var optical := q in [0, 1] if id == 100 else q in (view as Normal).battle.stage.views
			_check(is_equal_approx(pitch, cam.ISO_PITCH_RAD) if optical else pitch > cam.ISO_PITCH_RAD,
				"pitch %d Q%d" % [id, q])
			if id in [105, 107]:
				_core_clearance(view as Normal)
			if id in LEVELS:
				_inspect(view, q)
		if id in LEVELS:
			_walk(view)
			if id == Campaign.Stage.JADE:
				_lamp_clearance(view as Normal)
			_raise_mid_turn(view, id)
			_turn_from_above(cam, points, view.trial.positions, id)
			_turn(cam)
			_gesture_direction(view, id)
			_interrupt(view)
		else:
			_mouse(PRESS, true)
			_motion(PULL)
			_check(not cam.is_inspecting_stairs(), "four optical views stay isometric")
			_mouse(PULL, false)
	_check(treads == 152, "all 152 physical steps tested once")
	game.queue_free()
	await process_frame
	print("Stairs: %d steps, max rise %.3f, vertical bounds %.1f..%.1f, %d checks, %d failures" %
		[treads, max_riser, min_top, max_bottom, checks, failures])
	quit(int(failures != 0))


func _frame(cam: OrthoOrbitCamera, points: Array, pads: Array, id: int) -> void:
	var old := -1.0
	for angle: int in range(0, 361, 5):
		cam._set_tween_yaw_deg(float(angle))
		var pitch: float = -cam.get_camera_3d().get_parent().rotation.x
		_check(old < 0 or absf(pitch - old) < deg_to_rad(0.6), "smooth camera on %d at %d" % [id, angle])
		old = pitch
		_check_frame(cam, points, pads, id)


func _lamp_clearance(view: Normal) -> void:
	var stage := view.battle.stage
	var road: Array = stage.lanes[stage.forks]
	var a: Vector3 = road[2]
	var b: Vector3 = road[3]
	var lamps := view.art.find_children("ThemeLantern*", "Node3D", true, false)
	_check(not lamps.is_empty(), "keep the road lit on Jade")
	for lamp: Node3D in lamps:
		var p := Vector2(lamp.global_position.x, lamp.global_position.z)
		var edge := Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z))
		# Include the off-centre lamp shade and both cut ends, even when
		# the span itself is hidden.
		_check(p.distance_to(edge) > Normal.Mechanisms.StairFlight.LINK_WIDTH * 0.5 + 0.22, "clear Jade stair lamp")
	_check(Vector3(-3, 0, -3) not in view.battle.fields, "no farm under the Jade socket")


func _raise_mid_turn(view: Modes.View, id: int) -> void:
	var cam := view.camera
	for turn: bool in [false, true]:
		cam.snap_to_quadrant(0)
		var version := view.nav.get_path_version()
		var target := 1 if turn else 0
		cam.snap_duration_sec = 0.22
		if turn:
			_key(KEY_E)
		else:
			_mouse(PRESS, true)
			_motion(PRESS + Vector2.LEFT * 80.0)
			_mouse(PRESS + Vector2.LEFT * 80.0, false)
		cam._snap_tween.custom_step(0.06)
		var before := cam.get_current_yaw_deg()
		_touch(0, true, PRESS)
		_swipe(0, PULL)
		_check(cam.is_inspecting_stairs() and is_equal_approx(before, cam.get_current_yaw_deg()),
			"raise during a turn without a jump on %d" % id)
		if cam._snap_tween != null:
			cam._snap_tween.custom_step(0.30)
		_check(cam.is_inspecting_stairs() and is_equal_approx(cam.get_current_yaw_deg(), cam.quadrant_to_yaw_deg(target)),
			"yaw finishes while raised on %d" % id)
		_check(cam.get_committed_quadrant() == 0 and view.nav.get_path_version() == version,
			"do not evaluate a bridge from above")
		_touch(0, false, PULL)
		if cam._snap_tween != null:
			cam._snap_tween.custom_step(0.30)
		_check(not cam.is_transitioning() and not cam.is_inspecting_stairs() and cam.get_committed_quadrant() == target,
			"release keeps the intended turn on %d" % id)
		if not turn:
			_check(view.nav.get_path_version() == version, "a returning view does not change roads")
		cam.snap_duration_sec = 0.0


func _turn_from_above(cam: OrthoOrbitCamera, points: Array, pads: Array, id: int) -> void:
	# An interrupted inspection combines pitch, yaw and zoom. The closest
	# approach to the HUD can be between the two settled poses.
	for q: int in range(4):
		for direction: int in [-1, 1]:
			cam.snap_to_quadrant(q)
			_mouse(PRESS, true)
			_motion(PULL)
			_check(cam.is_inspecting_stairs(), "raise camera before turn")
			cam.snap_duration_sec = 0.22
			_key(KEY_E if direction > 0 else KEY_Q)
			_mouse(PULL, false)
			for frame: int in range(14):
				if not cam.is_transitioning():
					break
				_check_frame(cam, points, pads, id)
				cam._snap_tween.custom_step(1.0 / 60.0)
			_check(not cam.is_transitioning() and cam.get_committed_quadrant() == posmod(q + direction, 4),
				"inspection interrupted by a turn on %d from Q%d" % [id, q])
			cam.snap_duration_sec = 0.0


func _check_frame(cam: OrthoOrbitCamera, points: Array, pads: Array, id: int) -> void:
	# The HUD hides numbers during drags. Only the physical plinth needs
	# clearance until the camera settles and the number is visible again.
	var pad_margin := 26.0 if cam.is_transitioning() else 40.0
	var high := INF
	var low := 0.0
	for p: Vector3 in points:
		high = minf(high, cam.project_world_to_screen(p + Vector3.UP * 1.24).y)
		low = maxf(low, cam.project_world_to_screen(p).y + 12.0)
	for p: Vector3 in pads:
		high = minf(high, cam.project_world_to_screen(p + Vector3.UP * 1.24).y)
		low = maxf(low, cam.project_world_to_screen(p).y + pad_margin)
	min_top = minf(min_top, high)
	max_bottom = maxf(max_bottom, low)
	_check(high > 92.0 and low < 622.0, "HUD clearance %d at %d: %.1f..%.1f" % [id, roundi(cam.get_current_yaw_deg()), high, low])


func _core_clearance(view: Normal) -> void:
	var cam := view.camera
	var core := view.board.core_center
	var nearest := INF
	for step: MeshInstance3D in view.find_children("*Tread_*", "MeshInstance3D", true, false):
		var feet := step.global_position + Vector3.UP * step.get_aabb().size.y * 0.5
		for h: float in [0.0, 0.4]:
			var pos := cam.project_world_to_screen(feet + Vector3.UP * h)
			nearest = minf(nearest, cam.project_world_to_screen(core).distance_to(pos))
	_check(nearest >= 26.0, "core clear of stairs and monsters, %.1f px" % nearest)


func _walk(view: Modes.View) -> void:
	# A switched-off bridge is still a real surface for the front of the
	# wave. Check the union of all committed paths, not only the last view.
	var flights: Dictionary = {}
	for mesh: MeshInstance3D in view.find_children("*Tread_*", "MeshInstance3D", true, false):
		var key := mesh.get_parent()
		if not flights.has(key):
			flights[key] = []
		flights[key].append(mesh.global_position + Vector3.UP * mesh.get_aabb().size.y * 0.5)
	for steps: Array in flights.values():
		_check(_match(view, steps), "walkable flight at %s" % [steps[0]])


func _match(view: Modes.View, steps: Array) -> bool:
	for section: Dictionary in _sections:
		var a: Vector3 = section.a
		var b: Vector3 = section.b
		if a.y == b.y:
			continue
		var flat := Vector3(b.x - a.x, 0, b.z - a.z)
		var fraction: float = (steps[0] - a).dot(flat) / flat.length_squared()
		if fraction <= 0 or fraction >= 1 or view.nav.walk_point(a, b, fraction).distance_to(steps[0]) > 0.015:
			continue
		var last := a
		var depth: float = absf((steps[1] - steps[0]).dot(flat)) / flat.length_squared()
		for center: Vector3 in steps:
			var t := (center - a).dot(flat) / flat.length_squared()
			var foot := view.nav.walk_point(a, b, t)
			_check(foot.distance_to(center) < 0.015, "foot lands on step %s" % center)
			for side: float in [-1.0, 1.0]:
				# Follow the pitch between nosings. The decorative lip extends
				# slightly over the next tread and is not part of the stride.
				foot = view.nav.walk_point(a, b, t + side * depth * 0.48)
				_check(absf(foot.y - center.y) < 0.08, "foot follows step %s" % center)
			max_riser = maxf(max_riser, absf(center.y - last.y))
			last = center
			treads += 1
		max_riser = maxf(max_riser, absf(b.y - last.y))
		_check(max_riser <= 0.13, "landing heights match the steps")
		return true
	return false


func _motion(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = at
	e.relative = at - PRESS
	root.push_input(e, true)


func _touch(index: int, down: bool, at: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = down
	e.position = at
	root.push_input(e, true)


func _swipe(index: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = at
	e.relative = at - PRESS
	root.push_input(e, true)


func _inspect(view: Modes.View, q: int) -> void:
	var cam := view.camera
	var lens := cam.get_camera_3d()
	var resting := lens.global_transform
	var version := view.nav.get_path_version()
	var route := view.nav.get_route()
	var zoom := lens.size
	_mouse(PRESS, true)
	_motion(PRESS + Vector2.UP * 4.0)
	_check(not cam.is_transitioning(), "dead zone still permits taps")
	_motion(PULL)
	_check(cam.is_inspecting_stairs() and cam.get_current_yaw_deg() == cam.quadrant_to_yaw_deg(q),
		"inspection is independent of yaw")
	_check(is_equal_approx(lens.get_parent().rotation_degrees.x, -57.0), "inspection reaches 57 degrees")
	_motion(PULL + Vector2(220, 0))
	cam.snap_duration_sec = 0.22
	_mouse(PULL, false)
	_check(cam.is_transitioning(), "release eases back")
	if cam._snap_tween != null:
		cam._snap_tween.custom_step(0.05)
		_check(lens.size > zoom and lens.get_parent().rotation_degrees.x > -57.0, "intermediate camera pose")
		cam._snap_tween.custom_step(0.3)
	_check(not cam.is_transitioning() and not cam.is_inspecting_stairs() and
		resting.is_equal_approx(lens.global_transform) and is_equal_approx(lens.size, zoom), "exact return")
	_check(view.nav.get_route() == route and view.nav.get_path_version() == version, "unchanged route")
	cam.snap_duration_sec = 0.0


func _turn(cam: OrthoOrbitCamera) -> void:
	# Use the 315 -> 45 degree seam to catch both a first-frame kick and
	# a long-way-around interpolation at the end of the compass.
	cam.snap_to_quadrant(3)
	cam.snap_duration_sec = 0.22
	cam.snap_to_quadrant(0)
	var initial := cam.get_current_yaw_deg()
	var peak := 0.0
	for frame: int in range(14):
		var previous := cam.get_current_yaw_deg()
		if cam.is_transitioning():
			cam._snap_tween.custom_step(1.0 / 60.0)
		var swept := wrapf(cam.get_current_yaw_deg() - previous, -180.0, 180.0)
		if frame == 0:
			_check(swept > 0.0 and swept < 2.0, "gentle first frame after %s" % initial)
		peak = maxf(peak, absf(swept))
	_check(peak < 11.0 and not cam.is_transitioning() and cam.get_committed_quadrant() == 0,
		"one turn settles on time, peak %.2f degrees/frame" % peak)
	cam.snap_duration_sec = 0.0


func _gesture_direction(view: Modes.View, id: int) -> void:
	var cam := view.camera
	cam.snap_to_quadrant(1)
	var version := view.nav.get_path_version()
	var left := PRESS + Vector2(-210.0, -12.0)
	_mouse(PRESS, true)
	_motion(PRESS + Vector2.UP * 12.0)
	_motion(left)
	_check(not cam.is_inspecting_stairs() and cam.get_current_yaw_deg() > 190.0,
		"small initial rise does not consume a horizontal swipe")
	_check(view.nav.get_path_version() == version, "a preview does not change the road")
	_mouse(left, false)
	_check(cam.get_committed_quadrant() == 2, "corrected swipe commits one turn")
	cam.snap_to_quadrant(1)
	_touch(0, true, PRESS)
	_swipe(0, PRESS + Vector2.RIGHT * 12.0)
	_swipe(0, PULL)
	_swipe(0, PULL + Vector2.LEFT * 210.0)
	_check(cam.is_inspecting_stairs() and is_equal_approx(cam.get_current_yaw_deg(), 135.0),
		"initial drift permits inspection, subsequent drift keeps it")
	_touch(0, false, PULL)
	_check(cam.get_committed_quadrant() == 1, "no turn on inspection release")
	if id == 100:
		var pairs: Array[BridgeAnchorPair] = view.get_node("Island").get_bridge_pairs()
		for q: int in [0, 1]:
			cam.snap_to_quadrant(q)
			var pair := pairs[q]
			_check(pair.is_bridge_visual_active(), "practice patch is visible when aligned")
			_mouse(PRESS, true)
			var midway := PRESS + Vector2.LEFT * 105.0
			_motion(midway)
			_check(not pair.is_bridge_visual_active(), "no floating practice patch during a turn")
			_mouse(midway, false)
			_check(pair.is_bridge_visual_active(), "practice patch returns on snap")


func _interrupt(view: Modes.View) -> void:
	var cam := view.camera
	cam.snap_to_quadrant(0)
	var version := view.nav.get_path_version()
	var zoom := cam.get_ortho_size()
	_touch(0, true, PRESS)
	_swipe(0, PULL)
	_check(cam.is_inspecting_stairs(), "touch inspection")
	_touch(1, true, PRESS + Vector2.RIGHT * 120)
	_swipe(1, PRESS + Vector2.RIGHT * 310)
	_touch(1, false, PRESS + Vector2.RIGHT * 310)
	_swipe(0, PULL + Vector2.RIGHT * 300)
	_touch(0, false, PULL)
	_check(not cam.is_transitioning() and not cam.is_inspecting_stairs() and
		cam.get_committed_quadrant() == 0 and view.nav.get_path_version() == version, "pinch cancels inspection")
	_check(cam.get_ortho_size() < zoom, "pinch still zooms")
	cam.set_ortho_size(zoom)
	_mouse(PRESS, true)
	_motion(PULL)
	cam._clear_pointer_state_on_focus_loss()
	_check(not cam.is_inspecting_stairs() and not cam.is_transitioning(), "focus loss resets lift")
	_mouse(PRESS, true)
	_motion(PULL)
	cam.snap_duration_sec = 0.22
	_key(KEY_E)
	cam._snap_tween.custom_step(0.04)
	_motion(PULL + Vector2(2, -3))
	_mouse(PULL, false)
	if cam._snap_tween != null:
		cam._snap_tween.custom_step(0.3)
	_check(cam.get_committed_quadrant() == 1 and not cam.is_inspecting_stairs(), "turn interrupts inspection")
	_touch(0, true, PRESS)
	_swipe(0, PULL)
	cam.step_quadrant(-1)
	cam._snap_tween.custom_step(0.04)
	_swipe(0, PULL + Vector2(-3, 2))
	_touch(0, false, PULL)
	if cam._snap_tween != null:
		cam._snap_tween.custom_step(0.3)
	_check(cam.get_committed_quadrant() == 0 and not cam.is_inspecting_stairs(), "button wins over old touch")
	cam.snap_duration_sec = 0.0
	view.action()
	_mouse(PRESS, true)
	_motion(PULL)
	_check(not cam.is_inspecting_stairs(), "night gestures remain horizontal")
	_mouse(PULL, false)
