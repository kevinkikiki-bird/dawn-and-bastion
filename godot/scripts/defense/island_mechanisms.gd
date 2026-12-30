extends Node3D
## Moving platforms and a physical span across the diagonal gap. The same
## stage positions drive movement, placement, firing and interaction.
const Stage = preload("res://scripts/defense/campaign_stage.gd")
const Campaign = preload("res://scripts/defense/campaign_trial.gd")
const Brief = preload("res://ui/dawn/tide_brief.gd")
const Board = preload("res://scripts/defense/defense_board.gd")
const Anchor = preload("res://scenes/components/bridge_anchor_pair.tscn")
const CYAN: Color = Color("#61fdee")
const GOLD: Color = Color("#ffcc69")
const StairFlight = preload("res://scenes/main/stair_flight.gd")
var span: Node3D = Node3D.new()
var pairs: Array[BridgeAnchorPair] = []
var _flag_anchors: PackedVector2Array = []
var _flags: PackedVector2Array = []


func configure(stage: Stage, pads: Array[Node3D]) -> void:
	span.name = "LightBridge"
	add_child(span)
	if not stage.gaps.is_empty():
		var nodes: Dictionary = stage.graph_definition().nodes
		for q: int in range(stage.gaps.size()):
			var pair: BridgeAnchorPair = Anchor.instantiate()
			pair.pair_id = StringName("mirage_%d_q%d" % [stage.number, stage.views[q]])
			pair.allowed_quadrants.assign([stage.views[q]])
			pair.endpoint_a_local_pos = stage.gaps[q][0]
			pair.endpoint_b_local_pos = stage.gaps[q][1]
			pair.endpoint_a_id = nodes.find_key(pair.endpoint_a_local_pos)
			pair.endpoint_b_id = nodes.find_key(pair.endpoint_b_local_pos)
			pair.road_forward_dir = (pair.endpoint_a_local_pos - stage.lanes[q][2]).normalized()
			pair.bridge_width = 0.86
			pair.get_node("SeamPatchMesh").scale.x = pair.bridge_width
			add_child(pair)
			pairs.append(pair)
	for i: int in range(stage.rails.size()):
		var platform: Node3D = pads[stage.pads.size() + i]
		_disc(platform, 0.33, 0.10, -0.12, Color("#4b6e89"))
		_disc(platform, 0.39, 0.045, -0.075, GOLD)
		_disc(platform, 0.41, 0.039, -0.038, CYAN)
		_disc(platform, 0.36, 0.024, -0.012, Color("#155077"))
		_disc(platform, 0.14, 0.008, 0.004, GOLD)
	if stage.number == Stage.JADE:
		var road: Array = stage.lanes[stage.forks]
		_jade_flight(road[2], road[3])


func _jade_flight(a: Vector3, b: Vector3) -> void:
	var flight := StairFlight.new(_jade_paint(Color("#3b6976")), _jade_paint(Color("#348d8c")),
		_jade_paint(Color("#66edda"), 0.35), _jade_paint(Color("#e4fff4")), _jade_paint(Color("#b3e2d7")))
	flight.build(span, "Link", a, b, StairFlight.LINK_STEPS, StairFlight.LINK_WIDTH, StairFlight.LINK_SETBACK)


static func _jade_paint(tint: Color, glow: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.82
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = tint
		material.emission_energy_multiplier = glow
	return material


func _disc(parent: Node3D, radius: float, height: float, y: float, color: Color) -> void:
	var shape: CylinderMesh = CylinderMesh.new()
	shape.radial_segments = 10
	shape.top_radius = radius
	shape.bottom_radius = radius * 0.91
	shape.height = height
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_color = color
	paint.emission_enabled = true
	paint.emission = color
	paint.emission_energy_multiplier = 0.3 if color.v >= 0.9 else 0.06
	shape.material = paint
	shape.get_rid()
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = shape
	mesh.position.y = y
	parent.add_child(mesh)


func slide_marker(board: Board, battle: Campaign, i: int) -> Vector2:
	var end: Vector3 = battle.stage.rails[i][int(not battle.to_high[i])]
	var anchors: PackedVector2Array = []
	for position_3d: Vector3 in battle.positions:
		anchors.append(board.camera.project_world_to_screen(position_3d))
	return Board.clear_marker(board.camera.project_world_to_screen(end), anchors, board.marker_positions())


# Rotate the labels with the entrances, but keep a clear space around the
# arch, tower markers and other HUD elements. Use all lanes even if this
# particular night uses only two of them, so labels stay put between nights.
func gate_flags(board: Board, battle: Campaign) -> PackedVector2Array:
	var bases: PackedVector2Array = []
	for i: int in range(battle.stage.entrances()):
		bases.append(board.camera.project_world_to_screen(battle.stage.lanes[i][0]))
	var anchors := bases.duplicate()
	anchors.append(board.size)
	for point: Vector3 in battle.positions:
		anchors.append(board.camera.project_world_to_screen(point))
	if anchors == _flag_anchors:
		return _flags
	_flag_anchors = anchors
	_flags.clear()
	var avoid: Array[Rect2] = []
	for center: Vector2 in board.marker_positions():
		avoid.append(Rect2(center - Vector2(34, 27), Vector2(68, 54)))
	for n: int in range(bases.size() + 1, anchors.size()):
		avoid.append(Rect2(anchors[n] - Vector2(38, 32), Vector2(76, 60)))
	for base: Vector2 in bases:
		var height := board.camera.get_pixels_per_world_unit() * 1.35
		avoid.append(Rect2(base - Vector2(45, height + 14), Vector2(90, height + 36)))
	for base: Vector2 in bases:
		var flag := _open_water(base, board.size, avoid)
		_flags.append(flag)
		avoid.append(Rect2(flag - Vector2(46, 30), Vector2(92, 60)))
	return _flags


static func _open_water(base: Vector2, area: Vector2, avoid: Array[Rect2]) -> Vector2:
	var outward := (base - area * 0.5).normalized()
	var safe := Rect2(224, 110, area.x - 266, area.y - 228)
	for radius: float in [58.0, 78.0, 106.0]:
		for angle: float in [0.0, -30.0, 30.0, -60.0, 60.0, -90.0, 90.0, -120.0, 120.0, 180.0]:
			var candidate := (base + outward.rotated(deg_to_rad(angle)) * radius).round()
			if not safe.has_point(candidate):
				continue
			var clear := true
			for bounds: Rect2 in avoid:
				if bounds.has_point(candidate):
					clear = false
					break
			if clear:
				return candidate
	return (base + outward * 54).clamp(safe.position, safe.end)


func draw_gates(board: Board, battle: Campaign, gates: Array[Dictionary]) -> void:
	# Pin each active gate to its world entrance, not its initial screen side.
	var font := board.get_theme_default_font()
	var flags := gate_flags(board, battle)
	for i: int in range(gates.size()):
		if gates[i].is_empty():
			continue
		var origin: Vector3 = battle.stage.lanes[i][0]
		var base := board.camera.project_world_to_screen(origin)
		var flag := flags[i]
		var tint := Brief.GATE_COLORS[i]
		var tail := flag.direction_to(base)
		var start := flag + tail * (13.0 + absf(tail.x) * 7.0)
		var tip := base - tail * 23.0
		board.draw_line(start, tip, Color("#13324acc"), 4.0, true)
		board.draw_line(start, tip, tint, 1.5, true)
		board.draw_circle(tip, 2.8, tint, true, -1, true)
		var caption := battle.stage.gate_name(i)
		var at := flag + Vector2(-15, 5)
		board.draw_string_outline(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color("#173851"))
		board.draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, tint)


static func beacon_point(battle: Campaign) -> Vector3:
	var q := battle.next_beacon()
	return Vector3.INF if q < 0 else battle.stage.gaps[battle.stage.views.find(q)][0]


func _beacon(board: Board, battle: Campaign) -> void:
	var q := battle.next_beacon()
	if q < 0:
		return
	var deck := board.camera.project_world_to_screen(board.beacon)
	var tip := deck - Vector2(0, 42 + sin(board._time * 3.8) * 3)
	var light := GOLD if board.camera.get_committed_quadrant() != q else CYAN
	board.draw_line(deck, tip, Color(light, 0.20), 8.0, true)
	board.draw_line(deck, tip, light, 1.8, true)
	board.draw_set_transform(deck, 0, Vector2(1, 0.58))
	board.draw_arc(Vector2.ZERO, 17.0, 0, TAU, 32, Color("#15364cab"), 5.0, true)
	board.draw_arc(Vector2.ZERO, 17.0, 0, TAU, 32, light, 2.4, true)
	board.draw_set_transform(Vector2.ZERO)
	board.draw_circle(tip, 14.0, Color("#133448"), true, -1, true)
	board.draw_arc(tip, 14.0, 0, TAU, 32, light, 1.8, true)
	board.draw_string(board.get_theme_default_font(), tip + Vector2(-9, 5), "Q%d" % q, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, light)
	if battle.signal_time > 0:
		board.draw_arc(tip, 18, -PI / 2, -PI / 2 + TAU * battle.signal_time / Campaign.SIGNAL_SECONDS, 42, GOLD, 2.8, true)


func _overload(board: Board, battle: Campaign) -> void:
	var lens := board.camera
	var foot := battle.site_point(battle.overload_site)
	var top := lens.project_world_to_screen(foot + Vector3.UP * 1.04)
	var radius := lens.get_pixels_per_world_unit() * 0.46
	var fraction := battle.overload_left / Campaign.OVERLOAD_SECONDS
	board.draw_arc(top, radius, 0, TAU, 48, Color("#732b3099"), 4.5, true)
	board.draw_arc(top, radius, -PI / 2, -PI / 2 + fraction * TAU, 48, GOLD, 2.8, true)


func draw_markers(board: Board, battle: Campaign, aiming: bool, aim: Vector3) -> void:
	var cam: OrthoOrbitCamera = board.camera
	var stage: Stage = battle.stage
	if battle.overload_left > 0:
		_overload(board, battle)
	if aiming:
		if not aim.is_finite():
			return
		var p: Vector2 = cam.project_world_to_screen(aim)
		var r: float = cam.get_pixels_per_world_unit() * 2.2
		board.draw_set_transform(p, 0, Vector2(1, 0.575))
		board.draw_circle(Vector2.ZERO, r, Color(GOLD, 0.19), true, -1, true)
		board.draw_arc(Vector2.ZERO, r, 0, TAU, 72, GOLD, 2.4, true)
		board.draw_set_transform(Vector2.ZERO)
		board.draw_line(p - Vector2(0, 12), p + Vector2(0, 12), Color.WHITE, 2, true)
		board.draw_line(p - Vector2(12, 0), p + Vector2(12, 0), Color.WHITE, 2, true)
		return
	if stage.number == Stage.RELAY:
		_beacon(board, battle)
	if stage.number == Stage.CORAL and battle.branch == 1:
		for point: Vector3 in Stage.CHANNEL:
			var px: Vector2 = cam.project_world_to_screen(point + Vector3.UP * 0.16)
			board.draw_circle(px, 8, Color(CYAN, 0.22), true, -1, true)
			board.draw_circle(px, 3, CYAN, true, -1, true)
	for i: int in range(stage.rails.size()):
		var pos: Vector2 = slide_marker(board, battle, i)
		var from: Vector2 = cam.project_world_to_screen(battle.positions[stage.pads.size() + i])
		for j: int in range(2, 12):
			board.draw_circle(from.lerp(pos, j / 13.0), 2.1, Color(CYAN, 0.80), true, -1, true)
		board.draw_circle(pos, 12, Color("#173954"), true, -1, true)
		board.draw_arc(pos, 12, 0.0, TAU, 28, CYAN, 1.4, true)
		var direction: Vector2 = from.direction_to(pos)
		board.draw_polyline([pos - direction.rotated(0.9) * 7, pos + direction * 4, pos - direction.rotated(-0.9) * 7], CYAN, 2.3, true)
