extends SceneTree
## Run the production scene and signals. Only the unit clock is stepped by hand
## so the tests can sample both sides of an optical seam in one render frame.

const Sandbox = preload("res://scenes/main/illusion_bridge_sandbox.tscn")
const Controller = preload("res://scripts/navigation/navigation_controller.gd")
const Traveler = preload("res://scripts/navigation/route_unit.gd")
const Alignment = preload("res://scripts/illusion/bridge_alignment.gd")
const RoadGraph = preload("res://scripts/navigation/road_graph.gd")

var scene: IllusionBridgeSandbox
var nav: Controller
var camera: OrthoOrbitCamera
var pairs: Array[BridgeAnchorPair]
var decisions: Array[Dictionary] = []
var arrivals: Array[int] = []
var blocked: int = 0
var checks: int = 0
var failures: int = 0


class AdditionalSpawn extends Node:
	var graph: Dictionary

	func get_static_graph_definition() -> Dictionary:
		return graph


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + description)


func _run() -> void:
	scene = Sandbox.instantiate() as IllusionBridgeSandbox
	scene.sandbox_view_evaluated.connect(func(_q: int, _rev: int, decision: Dictionary) -> void:
		decisions.append(decision))
	root.add_child(scene)
	nav = scene.get_node_or_null("NavigationController") as Controller
	if nav == null:
		push_error("Missing the production controller")
		quit(1)
		return
	nav.set_physics_process(false)
	nav.unit_reached_core.connect(func(id: int) -> void: arrivals.append(id))
	camera = scene.get_orbit_camera()
	camera.rotation_blocked.connect(func(_q: int, _reason: String) -> void: blocked += 1)
	pairs = scene.get_bridge_pairs()
	await process_frame
	await process_frame
	_check(nav.get_path_version() == 1 and decisions.size() == 1, "one settled initial snap")
	_check(nav.get_route_cost() == 8.0, "live Q0 at startup")
	camera.snap_duration_sec = 0.0
	_test_geometry()
	_test_routes()
	_test_second_spawn()
	await _test_gestures()
	await _test_rollback()
	_test_travelers()
	# A timer can fire after the deletion queue has already drained for this frame.
	await process_frame
	await process_frame
	_check(nav.get_child_count() == 0, "actors reclaimed after arrival")
	_test_held_drag()
	await process_frame
	await process_frame
	_check(not camera.is_seam_locked() and nav.get_child_count() == 0, "removed actor releases lock")
	_test_buttons()
	print("Phase 1: %d checks, %d failures" % [checks, failures])
	scene.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)


func _test_geometry() -> void:
	for q: int in [0, 1]:
		camera.snap_to_quadrant(q)
		for zoom: float in [camera.min_ortho_size, camera.default_ortho_size, camera.max_ortho_size]:
			camera.set_ortho_size(zoom)
			var desc: Dictionary = pairs[q].get_pair_descriptor()
			var label: String = "Q%d zoom %.1f" % [q, zoom]
			_check(Alignment.aligns(desc, q, camera), label + " aligned")
			_check(not Alignment.aligns(desc, (q + 1) % 4, camera), label + " quadrant filter")
			desc.forward_b = -desc.forward_a
			_check(not Alignment.aligns(desc, q, camera), label + " reversed heading")
			desc.forward_b = desc.forward_a
			desc.anchor_b_pos += Vector3.RIGHT * 0.08
			_check(not Alignment.aligns(desc, q, camera), label + " displaced lip")
			desc = pairs[q].get_pair_descriptor()
			desc.bridge_width = 0.0
			_check(not Alignment.aligns(desc, q, camera), label + " zero width")
	camera.set_ortho_size(camera.default_ortho_size)
	camera.snap_to_quadrant(0)
	var behind: Dictionary = pairs[0].get_pair_descriptor()
	_check(not Alignment.aligns(behind, 0, null), "missing camera")
	behind.anchor_a_pos += Vector3.ONE * 30.0
	behind.anchor_b_pos += Vector3.ONE * 30.0
	_check(not Alignment.aligns(behind, 0, camera), "reject anchors behind lens")
	var broken: Dictionary = scene.get_static_graph_definition()
	broken.static_edges[0].cost = -1.0
	_check(not RoadGraph.new().build(broken, pairs, 0, camera), "invalid edge cost")
	var mismatch: Dictionary = scene.get_static_graph_definition()
	mismatch.nodes[101] += Vector3.RIGHT
	_check(not RoadGraph.new().build(mismatch, pairs, 0, camera), "wrong graph endpoint")
	var at_lip: Dictionary = scene.get_static_graph_definition()
	at_lip.spawn_node_ids.append(101)
	_check(not RoadGraph.new().build(at_lip, pairs, 0, camera), "no spawn directly on seam")
	var no_exit: Dictionary = scene.get_static_graph_definition()
	no_exit.core_node_id = 201
	_check(not RoadGraph.new().build(no_exit, pairs, 0, camera), "no core directly on seam")
	var bad_turn: Dictionary = scene.get_static_graph_definition()
	bad_turn.nodes[12] += Vector3.FORWARD
	_check(not RoadGraph.new().build(bad_turn, pairs, 0, camera), "road must face the bridge")
	var graph: RoadGraph = RoadGraph.new()
	_check(graph.build(scene.get_static_graph_definition(), pairs, 0, camera), "build directed graph")
	_check(graph.get_id_path(201, 101).is_empty(), "no backward path through the seam")
	_check(graph._estimate_cost(10, 90) == 0.0, "admissible heuristic")
	_check(is_inf(graph.path_cost(PackedInt64Array())), "empty route has no finite price")
	_check(is_inf(graph.path_cost(PackedInt64Array([10, 90]))), "missing edge has no finite price")
	var original_cost: float = pairs[0].traversal_cost
	var version: int = nav.get_path_version()
	pairs[0].traversal_cost = 1.5
	_check(nav.refresh_graph() and nav.get_route_cost() == 8.5, "logical cost update")
	_check(nav.get_path_version() == version + 1, "cost-only change increments path version")
	pairs[0].traversal_cost = original_cost
	_check(nav.refresh_graph() and nav.get_route_cost() == 8.0, "restore authored cost")


func _test_routes() -> void:
	var alpha: Array[int] = [10, 11, 12, 101, 201, 21, 22, 90]
	var beta: Array[int] = [10, 11, 13, 102, 202, 23, 24, 90]
	var stairs: Array[int] = [10, 11, 31, 32, 33, 22, 90]
	var routes: Array = [alpha, beta, stairs, stairs]
	for q: int in range(4):
		camera.snap_to_quadrant(q)
		_check(nav.get_route() == PackedInt64Array(routes[q]), "Q%d exact directed route" % q)
		_check(nav.get_route_cost() == [8.0, 12.0, 16.0, 16.0][q], "Q%d cost" % q)
		for i: int in range(2):
			_check(pairs[i].is_bridge_visual_active() == (q == i), "Q%d bridge %d visibility" % [q, i])
			_check(pairs[i].get_active_path_version() == nav.get_path_version(), "bridge version")
	camera.snap_to_quadrant(0)
	var version: int = nav.get_path_version()
	var old: Dictionary = nav.on_view_snapped(1, camera.get_current_revision() - 1, camera, pairs)
	_check(not old.accepted and old.reason == "stale_revision", "stale callback")
	_check(nav.get_path_version() == version and nav.get_route_cost() == 8.0, "stale snap has no effect")


func _test_second_spawn() -> void:
	# The ordinary spawn can reach the core from either view. This additional
	# spawn starts beyond the fork and cannot use beta or the detour.
	var host: AdditionalSpawn = AdditionalSpawn.new()
	host.graph = scene.get_static_graph_definition()
	host.graph.spawn_node_ids.append(12)
	var other: Controller = Controller.new()
	host.add_child(other)
	root.add_child(host)
	var initial: Dictionary = other.on_view_snapped(0, camera.get_current_revision(), camera, pairs)
	_check(initial.accepted, "both spawns reach alpha")
	camera.snap_to_quadrant(1)
	var attempt: Dictionary = other.on_view_snapped(1, camera.get_current_revision(), camera, pairs)
	_check(not attempt.accepted and attempt.reason == "no_valid_path_to_core", "validate every spawn")
	_check(other.get_route_cost() == 8.0 and attempt.path_version == initial.path_version, "atomic refusal")
	camera.snap_to_quadrant(0)
	host.queue_free()


func _touch(index: int, x: float, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = Vector2(x, 300)
	event.pressed = pressed
	camera._unhandled_input(event)


func _drag(index: int, x: float) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = Vector2(x, 300)
	camera._unhandled_input(event)


func _test_gestures() -> void:
	var count: int = decisions.size()
	var version: int = nav.get_path_version()
	_touch(0, 600, true)
	_drag(0, 606)
	_touch(0, 606, false)
	_check(decisions.size() == count and camera.get_current_yaw_deg() == 45.0, "tap dead zone")
	_drag(7, 120)
	_check(not camera.is_transitioning(), "ignore drag starting on HUD")
	var emulated: InputEventMouseButton = InputEventMouseButton.new()
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	emulated.pressed = true
	emulated.button_index = MOUSE_BUTTON_WHEEL_UP
	camera._unhandled_input(emulated)
	_check(camera.get_ortho_size() == camera.default_ortho_size, "ignore emulated duplicate")
	_touch(0, 500, true)
	_touch(1, 700, true)
	_drag(1, 800)
	_touch(0, 500, false)
	_drag(1, 950)
	_touch(1, 950, false)
	_check(camera.get_ortho_size() < camera.default_ortho_size, "pinch zoom")
	_check(decisions.size() == count and not camera.is_transitioning(), "pinch release cannot rotate")
	camera.set_ortho_size(camera.default_ortho_size)
	_touch(0, 600, true)
	_drag(0, 320)
	_check(nav.get_path_version() == version and decisions.size() == count, "drag only previews")
	_check(not scene.set_baseline_detour_enabled(false), "no topology edit during preview")
	var release: InputEventScreenTouch = InputEventScreenTouch.new()
	var controls: Control = scene.get_node("CanvasLayer/ControlPanel")
	release.position = controls.get_global_rect().get_center()
	release.index = 0
	release.pressed = false
	camera._input(release)  # HUD consumes it before _unhandled_input.
	_check(nav.get_route_cost() == 12.0, "drag release commits nearest quadrant")
	_drag(0, 150)
	_check(not camera.is_transitioning(), "release over HUD clears tracked touch")
	count = decisions.size()
	camera.snap_duration_sec = 0.12
	camera.snap_to_quadrant(2)
	await process_frame
	var latest: int = camera.snap_to_quadrant(0)
	await create_timer(0.3).timeout
	_check(camera.get_committed_quadrant() == 0 and camera.get_current_revision() == latest, "reverse tween")
	_check(decisions.size() == count + 1 and nav.get_route_cost() == 8.0, "only the final snap commits")
	camera.snap_duration_sec = 0.0


func _test_rollback() -> void:
	_check(scene.set_baseline_detour_enabled(false), "disable stairs with alpha connected")
	var version: int = nav.get_path_version()
	_check(pairs[0].get_active_path_version() == version, "detour refresh updates bridge version")
	for target: int in [2, 3]:
		var index: int = decisions.size()
		camera.snap_duration_sec = 0.08 if target == 3 else 0.0
		camera.snap_to_quadrant(target)
		if target == 3:
			_check(camera.is_transitioning(), "animated rejection starts as a preview")
			await create_timer(0.35).timeout
			_check(not camera.is_transitioning(), "rollback animation settles")
			camera.snap_duration_sec = 0.0
		_check(decisions.size() > index and decisions[index].reason == "no_valid_path_to_core", "reject gap")
		_check(camera.get_committed_quadrant() == 0 and pairs[0].is_bridge_visual_active(), "safe rollback")
		_check(nav.get_path_version() == version and nav.get_route_cost() == 8.0, "no phantom edit")
		var hud: Label = scene.get_node("CanvasLayer/HudPanel/MarginContainer/StatusLabel")
		_check(hud.text.contains("无有效通路") and hud.text.contains("退回 Q0"), "rollback explanation persists")
	_check(scene.set_baseline_detour_enabled(true), "restore stairs")
	camera.snap_to_quadrant(2)
	_check(not scene.set_baseline_detour_enabled(false) and scene.enable_baseline_detour, "refuse last road removal")
	var stairs: Node3D = scene.get_node("Architecture/BaselineDetourStairs")
	_check(stairs.visible, "rejected change remains visible")
	camera.snap_to_quadrant(0)
	var center: Vector3 = pairs[0].get_anchor_a_global_pos().lerp(pairs[0].get_anchor_b_global_pos(), 0.5)
	_check(scene.get_test_occlusion_pillar().global_position.distance_to(center) > 1, "clear default pillar")
	scene.set_occlusion_pillar_intrude_seam(true)
	_check(scene.get_test_occlusion_pillar().global_position.is_equal_approx(center), "pillar on the exact seam ray")
	scene.set_occlusion_pillar_intrude_seam(false)


func _advance(cost: float) -> void:
	nav._physics_process(cost / nav.speed)


func _test_travelers() -> void:
	var id: int = scene.request_spawn_unit()
	var actor: Traveler = nav.get_child(0) as Traveler
	_check(id > 0 and actor.has_node("UnitVisual"), "one visible actor")
	_advance(1.0)
	var previous: Vector3 = actor.global_position
	camera.snap_to_quadrant(1)
	_check(actor.global_position == previous and actor.route.has(102), "upstream reroute without rewind")
	_advance(1.5)
	var index: int = decisions.size()
	camera.snap_to_quadrant(0)
	_check(decisions[index].reason == "unit_stranded" and actor.route.has(102), "individual route validates")
	_check(camera.get_committed_quadrant() == 1, "preserve committed direction")
	_advance(1.499)
	var lower: Vector2 = camera.project_world_to_screen(actor.global_position)
	_check(camera.is_seam_locked() and actor.global_position.y == 0.0, "beta lower lip")
	_check(actor.visual.global_position.y == 2.0, "render feet in front of upper ledge")
	_check(lower.distance_to(camera.project_world_to_screen(actor.visual.global_position)) < 0.01, "depth shift preserves projection")
	_advance(0.002)
	_check(actor.global_position.y == 2.0 and nav.get_child(0) == actor, "same beta actor changes level")
	_check(actor.visual.position.is_zero_approx(), "clear local offset after transfer")
	_check(lower.distance_to(camera.project_world_to_screen(actor.global_position)) < 0.15, "subpixel crossing")
	_advance(8.1)
	_check(arrivals == [id] and not camera.is_seam_locked(), "arrive once with excess delta")

	camera.snap_to_quadrant(0)
	var a: int = scene.request_spawn_unit()
	_advance(0.5)
	var b: int = scene.request_spawn_unit()
	_advance(3.25)
	_check(camera.is_seam_locked(), "two units on alpha")
	var version: int = nav.get_path_version()
	camera.set_seam_lock(false)
	_check(not nav.refresh_graph() and camera.is_seam_locked(), "occupancy survives incorrect camera unlock")
	camera.step_quadrant(1)
	camera.snap_to_quadrant(1)
	_check(blocked == 2 and nav.get_path_version() == version, "step and direct snap are blocked")
	_check(not scene.set_baseline_detour_enabled(false), "locked snapshot stays intact")
	_advance(1.5)
	_check(camera.is_seam_locked(), "one occupant still locks both endpoints")
	_advance(0.5)
	_check(not camera.is_seam_locked(), "last occupant releases lock")
	camera.snap_to_quadrant(2)
	_advance(3.0)
	_check(arrivals == [id, a, b], "departed units finish after bridge closes")
	var c: int = scene.request_spawn_unit()
	_advance(3.0)
	camera.snap_to_quadrant(0)
	_check(not scene.set_baseline_detour_enabled(false), "keep stairs under moving unit")
	_advance(13.0)
	_check(arrivals == [id, a, b, c], "detour completes without backtracking")


func _test_held_drag() -> void:
	var version: int = nav.get_path_version()
	scene.request_spawn_unit()
	_advance(3.5)
	var actor: Traveler = nav.get_child(0) as Traveler
	_check(actor.crossing and camera.is_seam_locked(), "alpha actor enters seam")
	_touch(0, 620, true)
	_drag(0, 300)
	_advance(2.0)
	_check(not camera.is_seam_locked() and actor.global_position.y == 2.0, "held drag cannot stall crossing")
	scene._process(0.0)
	var status: Label = scene.get_node("CanvasLayer/HudPanel/MarginContainer/StatusLabel")
	_check(status.text.contains("可旋转") and not status.text.contains("已锁定"), "release clears obsolete lock message")
	_drag(0, 80)
	_check(absf(camera.get_current_yaw_deg() - 45.0) <= camera.locked_deflection_limit_deg, "gesture stays damped")
	_touch(0, 80, false)
	_check(camera.get_current_yaw_deg() == 45.0 and nav.get_path_version() == version, "no latent snap")
	_advance(3.0)
	scene.request_spawn_unit()
	_advance(3.5)
	_check(camera.is_seam_locked(), "actor locked before removal")
	nav.get_child(-1).queue_free()


func _click(button_name: String) -> void:
	var button: Button = scene.get_node("CanvasLayer/ControlPanel/MarginContainer/ActionBar/" + button_name)
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _test_buttons() -> void:
	var status: Label = scene.get_node("CanvasLayer/HudPanel/MarginContainer/StatusLabel")
	_click("DetailsToggleButton")
	_check(status.text.contains("缩放"), "details expand on click")
	_click("DetailsToggleButton")
	_check(not status.text.contains("缩放"), "details collapse on click")
	_click("PillarToggleButton")
	_check(scene.occlusion_pillar_intrude_seam, "toggle pillar on click")
	_click("DetourToggleButton")
	_check(not scene.enable_baseline_detour, "toggle detour on click")
	_click("RotateRightButton")
	_check(camera.get_committed_quadrant() == 1, "right button")
	_click("RotateLeftButton")
	_check(camera.get_committed_quadrant() == 0, "left button")
	_click("SpawnUnitButton")
	_check(nav.get_child_count() == 1, "spawn button creates exactly one actor")
