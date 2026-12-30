extends Node3D
## A single actor owns its full remaining route. Never tween through empty 3D
## space between optical anchors. Spend the seam cost on the two visible halves.

const RoadGraph = preload("res://scripts/navigation/road_graph.gd")

var route: PackedInt64Array
var visual: Node3D
var crossing: bool = false
var speed_factor: float = 1.0
var airborne: bool = false
# A committed branch retains its graph, including the original two bridge lips.
var road: RoadGraph
var portal_entry: Vector3
var portal_exit: Vector3
var portal_progress: float = -1.0
var needs_portal: bool = false
var _warp_edge: Vector2i = Vector2i(-1, -1)
var _warp_start: float = 0.0
var _travel: float = 0.0


## Campaign cranks share an approach edge. Changing its destination must
## preserve the travel already paid, and never rewind a committed branch.
func turn_at_fork(path: PackedInt64Array) -> bool:
	if path.size() < 3 or past_fork(path[1]):
		return false
	route = path.slice(1) if route[0] == path[1] else path
	return true


func mark_transfer(a: int, b: int) -> void:
	if portal_progress >= 0 or route.size() < 2 or not route.has(a):
		return
	_warp_edge = Vector2i(a, b)
	_warp_start = _travel if route[0] == a else 0.0
	portal_entry = global_position if _warp_start > 0.0 else road.get_point_position(a)
	portal_exit = road.get_point_position(b)
	needs_portal = true


func clear_transfer() -> void:
	if portal_progress < 0.0:
		needs_portal = false
		_warp_edge = Vector2i(-1, -1)


func past_fork(fork: int) -> bool:
	return fork >= 0 and (not route.has(fork) or (route[0] == fork and _travel > 0.000001))


func inside_portal() -> bool:
	return portal_progress >= 0.32 and portal_progress <= 0.62


func bind_road(graph: RoadGraph, path: PackedInt64Array) -> void:
	road = graph
	route = path
	needs_portal = false


func can_keep_road(candidate: RoadGraph) -> bool:
	# A closed optical seam is traversable by portal. Missing physical tiles
	# still invalidate the entire transaction, even for a committed actor.
	for i: int in range(1, route.size()):
		var a: int = route[i - 1]
		var b: int = route[i]
		if not candidate.has_point(a) or not candidate.has_point(b):
			return false
		if road.get_point_position(a) != candidate.get_point_position(a) \
				or road.get_point_position(b) != candidate.get_point_position(b):
			return false
		if not road.is_seam(a, b) and road.edge_cost(a, b) != candidate.edge_cost(a, b):
			return false
	return true


func update_bridge(live: RoadGraph) -> void:
	# Once the fall has started, another snap cannot restart or cancel it.
	if portal_progress >= 0.0:
		return
	needs_portal = false
	for i: int in range(1, route.size()):
		var a: int = route[i - 1]
		var b: int = route[i]
		if not road.is_seam(a, b):
			continue
		if i == 2 and _travel >= road.edge_cost(route[0], a) + road.edge_cost(a, b) * 0.5:
			return # Feet are already on the far side.
		needs_portal = not live.is_seam(a, b)
		portal_entry = road.get_point_position(a)
		portal_exit = road.get_point_position(b)
		if crossing and visual != null:
			visual.position = Vector3.ZERO if needs_portal else portal_exit - portal_entry
		return


## Space for a queue on the path to a static road section. Optical
## crossings are traversed as a unit: reserve room on the far side before
## entering, never designate either bridge lip or portal as a waiting spot.
func queue_distance_to(edge: Vector2i) -> float:
	var index := route.find(edge.x)
	if index < 0 or index + 1 >= route.size() or route[index + 1] != edge.y:
		return INF
	var distance := 0.0 if crossing else -_travel
	var i := 0
	while i < index:
		if i + 3 <= index and road.is_seam(route[i + 1], route[i + 2]):
			i += 3
		else:
			distance += road.edge_cost(route[i], route[i + 1])
			i += 1
	return distance


func remaining_cost(graph: RoadGraph) -> float:
	return maxf(0.0, graph.path_cost(route) - _travel)


func plan_for(current: RoadGraph, candidate: RoadGraph) -> PackedInt64Array:
	if crossing:
		return PackedInt64Array()
	if _travel <= 0.000001:
		return candidate.route(route[0])
	# A moving actor must finish the current directed edge before changing turns.
	# Committed branches never replan through this method.
	var a: int = route[0]
	var b: int = route[1]
	if not candidate.has_point(a) or not candidate.has_point(b) \
			or not candidate.are_points_connected(a, b, false):
		return PackedInt64Array()
	if current.get_point_position(a) != candidate.get_point_position(a) \
			or current.get_point_position(b) != candidate.get_point_position(b) \
			or current.edge_cost(a, b) != candidate.edge_cost(a, b):
		return PackedInt64Array()
	var tail: PackedInt64Array = candidate.route(b)
	if not tail.is_empty():
		tail.insert(0, a)
	return tail


## Returns true at the core. Carry extra distance across nodes on long frames.
func advance(graph: RoadGraph, distance: float, rotating: bool) -> bool:
	while distance > 0.0 and route.size() > 1:
		var bridge: bool = route.size() >= 4 and graph.is_seam(route[1], route[2])
		# Wait at the tile during previews. A blocked gesture must never pause
		# an actor already crossing or indefinitely hold the lock.
		if bridge and rotating and not crossing:
			break
		var end: int = 3 if bridge else 1
		var cost: float = graph.edge_cost(route[0], route[1])
		var split: float = 0.0
		if bridge:
			var seam_cost: float = graph.edge_cost(route[1], route[2])
			split = cost + seam_cost * 0.5
			cost += seam_cost + graph.edge_cost(route[2], route[3])
		var step: float = minf(distance, cost - _travel)
		_travel += step
		distance -= step
		var transfer: bool = _warp_edge == Vector2i(route[0], route[1])
		if transfer:
			portal_progress = clampf((_travel - _warp_start) / maxf(cost - _warp_start, 0.00001), 0, 1)
			global_position = portal_entry if portal_progress < 0.5 else portal_exit
			_sink(1.0 - absf(2.0 * portal_progress - 1.0))
		elif bridge and _travel < split:
			# The two lips coincide on screen. Draw the same visual on the near
			# plane early so the upper ledge doesn't clip its feet on approach.
			# The logical actor still changes levels exactly at the seam.
			var offset: Vector3 = Vector3.ZERO
			if not needs_portal:
				offset = graph.get_point_position(route[2]) - graph.get_point_position(route[1])
			_place(graph, 0, _travel / split, offset)
		elif bridge:
			var t: float = (_travel - split) / (cost - split)
			if needs_portal:
				_transfer(graph, t)
			else:
				_place(graph, 2, t)
		else:
			_place(graph, 0, _travel / cost)
		crossing = bridge
		if _travel < cost:
			break
		route = route.slice(end)
		if bridge or transfer:
			_warp_edge = Vector2i(-1, -1)
			if portal_progress >= 0.0 and visual != null:
				visual.position = Vector3.ZERO
				visual.scale = Vector3.ONE
			portal_progress = -1.0
			needs_portal = false
		crossing = false
		_travel = 0.0
	return route.size() == 1


func _transfer(graph: RoadGraph, t: float) -> void:
	# Use the original crossing budget. The same actor drops at the lower lip
	# and rises at the upper lip, without crossing the intervening world space.
	portal_progress = t
	var emerging: bool = t >= 0.5
	var f: float = 2.0 * t - 1.0 if emerging else 2.0 * t
	if emerging:
		_place(graph, 2, f)
	else:
		_place(graph, 0, 1.0)
	_sink(1.0 - f if emerging else f)


func _sink(progress: float) -> void:
	if visual != null:
		var depth: float = progress * progress
		visual.position = Vector3.DOWN * depth * 0.50
		# A small horizontal squeeze reads as suction at either lip. The
		# vertical motion, targeting point and crossing cost stay unchanged.
		var taper := 1.0 - 0.17 * sin(PI * progress)
		visual.scale = Vector3(taper, 1.0, taper) * maxf(0.03, 1.0 - depth)


func _place(graph: RoadGraph, index: int, t: float, offset: Vector3 = Vector3.ZERO) -> void:
	var start: Vector3 = graph.get_point_position(route[index])
	var target: Vector3 = graph.get_point_position(route[index + 1])
	global_position = start.lerp(target, t) if airborne else graph.walk_point(start, target, t)
	if visual != null:
		visual.global_position = global_position + offset
		visual.rotation.y = atan2(start.x - target.x, start.z - target.z)
