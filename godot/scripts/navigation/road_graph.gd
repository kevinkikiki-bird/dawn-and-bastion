extends AStar3D
## One directed snapshot per candidate view. The committed graph stays usable
## until every spawn and every remaining unit path has passed validation.

const Alignment = preload("res://scripts/illusion/bridge_alignment.gd")

var spawns: PackedInt64Array
var core: int
var active_pairs: Array[StringName] = []
var surface_height: Callable
var costs: Dictionary = {}
var _seams: Dictionary = {}


func build(definition: Dictionary, pairs: Array[BridgeAnchorPair], quadrant: int,
		camera: OrthoOrbitCamera) -> bool:
	var points: Dictionary = definition.nodes
	core = definition.core_node_id
	spawns = PackedInt64Array(definition.spawn_node_ids)
	if spawns.is_empty() or spawns.has(core) or not points.has(core):
		return false
	for id: int in points:
		var pos: Vector3 = points[id]
		if id < 0 or not pos.is_finite():
			return false
		add_point(id, pos)

	for edge: Dictionary in definition.static_edges:
		if not _link(edge.from, edge.to, edge.cost):
			return false
	for pair: BridgeAnchorPair in pairs:
		var info: Dictionary = pair.get_pair_descriptor()
		if not Alignment.aligns(info, quadrant, camera):
			continue
		var a: int = info.endpoint_a_id
		var b: int = info.endpoint_b_id
		# Only use the actual authored lips. A moved pair must never connect two
		# unrelated graph nodes just because the new markers project together.
		if not has_point(a) or not has_point(b) or active_pairs.has(info.pair_id):
			return false
		if not get_point_position(a).is_equal_approx(info.anchor_a_pos) \
				or not get_point_position(b).is_equal_approx(info.anchor_b_pos):
			return false
		if spawns.has(a) or b == core or not _has_approaches(definition.static_edges, info):
			return false
		# The traversal model needs a separate road segment on either side of
		# each seam. Two jumps must not share a landing or a single road segment.
		for other: Vector2i in _seams:
			if other.y == a or b == other.x or costs.has(Vector2i(other.y, a)) \
					or costs.has(Vector2i(b, other.x)):
				return false
		if not _link(a, b, info.traversal_cost):
			return false
		active_pairs.append(info.pair_id)
		_seams[Vector2i(a, b)] = info.pair_id
	return true


func _has_approaches(edges: Array, info: Dictionary) -> bool:
	var incoming: bool = false
	var outgoing: bool = false
	for edge: Dictionary in edges:
		if edge.to != info.endpoint_a_id and edge.from != info.endpoint_b_id:
			continue
		var direction: Vector3 = (get_point_position(edge.to) - get_point_position(edge.from)).normalized()
		if edge.to == info.endpoint_a_id:
			if direction.dot(info.forward_a) < Alignment.MIN_HEADING_DOT:
				return false
			incoming = true
		if edge.from == info.endpoint_b_id:
			if direction.dot(info.forward_b) < Alignment.MIN_HEADING_DOT:
				return false
			outgoing = true
	return incoming and outgoing


func _link(a: int, b: int, cost: float) -> bool:
	if a == b or not has_point(a) or not has_point(b) or not is_finite(cost) or cost <= 0.0:
		return false
	var key: Vector2i = Vector2i(a, b)
	if costs.has(key):
		return false
	costs[key] = cost
	connect_points(a, b, false)
	return true


func is_seam(a: int, b: int) -> bool:
	return _seams.has(Vector2i(a, b))


func walk_point(a: Vector3, b: Vector3, t: float) -> Vector3:
	var p: Vector3 = a.lerp(b, t)
	if a.y != b.y and surface_height.is_valid():
		p.y = surface_height.call(a, b, t)
	return p


func route(start: int) -> PackedInt64Array:
	if not has_point(start):
		return PackedInt64Array()
	return get_id_path(start, core, false)


func path_cost(path: PackedInt64Array) -> float:
	if path.size() < 2:
		return INF
	var total: float = 0.0
	for i: int in range(1, path.size()):
		total += edge_cost(path[i - 1], path[i])
	return total


func edge_cost(from_id: int, to_id: int) -> float:
	return costs.get(Vector2i(from_id, to_id), INF)


func _compute_cost(from_id: int, to_id: int) -> float:
	return edge_cost(from_id, to_id)


func _estimate_cost(_from_id: int, _to_id: int) -> float:
	# A seam may cost less than the Euclidean distance between its anchors.
	return 0.0
