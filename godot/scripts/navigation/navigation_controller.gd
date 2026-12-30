extends Node
## The sandbox owns the camera and all visible objects. Only commit a validated
## graph here. Preview events and failed transactions never change live paths.

signal unit_spawned(unit: Node3D)
signal unit_reached_core(unit_id: int)
signal graph_refreshed(decision: Dictionary)

const RoadGraph = preload("res://scripts/navigation/road_graph.gd")
const Traveler = preload("res://scripts/navigation/route_unit.gd")

@export_range(0.1, 10.0) var speed: float = 2.0
# Opt in only for the event. The original engineering scene keeps its seam lock.
var split_fork: int = -1
var surface_height: Callable

var _camera: OrthoOrbitCamera
var _graph: RoadGraph
var _definition: Dictionary = {}
var _routes: Array[PackedInt64Array] = []
var _quadrant: int = 0
var _last_revision: int = -1
var _path_version: int = 0
var _next_id: int = 1
var _units: Dictionary = {}


func on_view_snapped(quadrant: int, revision: int, camera: OrthoOrbitCamera,
		bridge_pairs: Array[BridgeAnchorPair]) -> Dictionary:
	if camera == null or revision <= _last_revision or revision != camera.get_current_revision():
		return _decision(false, "stale_revision")
	if camera.is_transitioning() or quadrant != camera.get_committed_quadrant():
		return _decision(false, "unsettled_view")
	_camera = camera
	_last_revision = revision
	return _evaluate(quadrant, bridge_pairs)


## A detour toggle isn't a new camera snap. Validate it against the settled view.
func refresh_graph() -> bool:
	if _camera == null or _camera.is_transitioning() or _camera.get_committed_quadrant() != _quadrant:
		return false
	var pairs: Array[BridgeAnchorPair] = get_parent().call("get_bridge_pairs")
	var result: Dictionary = _evaluate(_quadrant, pairs)
	if result.accepted:
		graph_refreshed.emit(result)
	return result.accepted


func _has_crossing_unit() -> bool:
	for actor: Traveler in _units.values():
		if actor.crossing:
			return true
	return false


func _evaluate(quadrant: int, pairs: Array[BridgeAnchorPair]) -> Dictionary:
	# The actors are authoritative even if an input handler cleared the camera lock.
	if split_fork < 0 and _has_crossing_unit():
		_camera.set_seam_lock(true, "seam_occupied")
	if _camera.is_seam_locked():
		return _decision(false, "seam_occupied")
	var definition: Dictionary = get_parent().call("get_static_graph_definition")
	var candidate: RoadGraph = RoadGraph.new()
	candidate.surface_height = surface_height
	if not candidate.build(definition, pairs, quadrant, _camera):
		return _decision(false, "invalid_graph")
	var paths: Array[PackedInt64Array] = []
	var authored: Array = definition.get("paths", [])
	if not authored.is_empty() and authored.size() != candidate.spawns.size():
		return _decision(false, "invalid_graph")
	for i: int in range(candidate.spawns.size()):
		var spawn_id: int = candidate.spawns[i]
		var spawn_path: PackedInt64Array = candidate.route(spawn_id) if authored.is_empty() else authored[i]
		if spawn_path.size() < 2 or spawn_path[0] != spawn_id or spawn_path[-1] != candidate.core \
				or not is_finite(candidate.path_cost(spawn_path)):
			return _decision(false, "no_valid_path_to_core")
		paths.append(spawn_path)

	var plans: Dictionary = {}
	for id: int in _units:
		var actor: Traveler = _units[id]
		if actor.past_fork(split_fork):
			if not actor.can_keep_road(candidate):
				return _decision(false, "unit_stranded")
			continue
		var path: PackedInt64Array = actor.plan_for(_graph, candidate)
		if path.is_empty():
			return _decision(false, "unit_stranded")
		plans[id] = path

	# Reverting to the same topology must not generate a phantom path revision.
	if _graph == null or definition != _definition or candidate.active_pairs != _graph.active_pairs \
			or candidate.costs != _graph.costs:
		_path_version += 1
	_definition = definition
	_graph = candidate
	_routes = paths
	_quadrant = quadrant
	var kept: int = 0
	for id: int in _units:
		var actor: Traveler = _units[id]
		if plans.has(id):
			actor.bind_road(candidate, plans[id])
		else:
			actor.update_bridge(candidate)
			if on_old_branch(actor):
				kept += 1
	var result: Dictionary = _decision(true, "ok")
	result["kept"] = kept
	return result


func _decision(accepted: bool, reason: String) -> Dictionary:
	return {
		"accepted": accepted,
		"path_version": _path_version,
		"active_pair_ids": _graph.active_pairs.duplicate() if _graph != null else [],
		"fallback_quadrant": _quadrant,
		"reason": reason,
	}


func get_path_version() -> int:
	return _path_version


func get_route(lane: int = 0) -> PackedInt64Array:
	return _routes[lane].duplicate() if lane >= 0 and lane < _routes.size() else PackedInt64Array()


func get_route_cost(lane: int = 0) -> float:
	return _graph.path_cost(get_route(lane)) if _graph != null else INF


func walk_point(a: Vector3, b: Vector3, t: float) -> Vector3:
	return _graph.walk_point(a, b, t)


## The marker disappears as soon as the two routes merge, or when the
## player reopens this branch. The road reference itself stays immutable.
func on_old_branch(actor: Traveler) -> bool:
	if split_fork < 0 or actor.road == _graph:
		return false
	for lane: int in range(_routes.size()):
		if shares_tail(actor, lane):
			return false
	return true


func shares_tail(actor: Traveler, lane: int) -> bool:
	var start: int = _routes[lane].size() - actor.route.size()
	if start < 0:
		return false
	for i: int in range(actor.route.size()):
		if _routes[lane][start + i] != actor.route[i]:
			return false
	return true


## Only expose walkable surfaces. A jump has a time cost but no visible line
## through space. Share that cost between the two approaches, as RouteUnit does.
func get_walk_sections(indices: Array[int] = []) -> Array[Dictionary]:
	var sections: Array[Dictionary] = []
	var seen: Dictionary = {}
	for lane: int in range(_routes.size()):
		if indices.is_empty() or lane in indices:
			_append_sections(_routes[lane], seen, sections)
	return sections


func _append_sections(path: PackedInt64Array, seen: Dictionary, sections: Array[Dictionary]) -> void:
	var prefix: float = -_graph.path_cost(path)
	for i: int in range(1, path.size()):
		var a: int = path[i - 1]
		var b: int = path[i]
		if _graph.is_seam(a, b):
			continue
		var cost: float = _graph.edge_cost(a, b)
		if i > 1 and _graph.is_seam(path[i - 2], a):
			cost += 0.5 * _graph.edge_cost(path[i - 2], a)
		if i + 1 < path.size() and _graph.is_seam(b, path[i + 1]):
			cost += 0.5 * _graph.edge_cost(b, path[i + 1])
		var key: Vector2i = Vector2i(a, b)
		if not seen.has(key):
			seen[key] = true
			sections.append({"a": _graph.get_point_position(a), "b": _graph.get_point_position(b),
					"cost": cost, "prefix": prefix})
		prefix += cost


func get_unit(id: int) -> Traveler:
	return _units.get(id) as Traveler


func remaining_cost(id: int) -> float:
	var actor: Traveler = get_unit(id)
	return actor.remaining_cost(actor.road) if actor != null else INF


## Defeat, cancellation and reaching the core are mutually exclusive outcomes.
func despawn_unit(id: int) -> bool:
	var actor: Traveler = get_unit(id)
	if actor == null:
		return false
	_on_unit_exiting(id)
	actor.hide()
	actor.queue_free()
	return true


func spawn_unit(lane: int = 0) -> int:
	var path: PackedInt64Array = get_route(lane)
	if path.size() < 2:
		return -1
	var actor: Traveler = Traveler.new()
	var id: int = _next_id
	_next_id += 1
	actor.bind_road(_graph, path)
	actor.name = "Traveler%d" % id
	add_child(actor)
	actor.global_position = _graph.get_point_position(path[0])
	_units[id] = actor
	actor.tree_exiting.connect(_on_unit_exiting.bind(id), CONNECT_ONE_SHOT)
	unit_spawned.emit(actor)
	actor.visual = actor.get_node_or_null("UnitVisual") as Node3D
	return id


func _on_unit_exiting(id: int) -> void:
	# Also release an occupied seam if the actor is removed before arrival.
	if _units.erase(id) and is_instance_valid(_camera):
		_camera.set_seam_lock(split_fork < 0 and _has_crossing_unit(), "seam_occupied")


func _physics_process(delta: float) -> void:
	advance_units(delta)


## The defense trial drives this directly to share one clock with projectiles.
func advance_units(delta: float, travel_limits: Dictionary = {}) -> void:
	if _units.is_empty():
		return
	var occupied: bool = false
	var arrived: Array[int] = []
	for id: int in _units:
		var actor: Traveler = _units[id]
		var step := speed * actor.speed_factor * delta
		if not travel_limits.is_empty():
			step = minf(step, travel_limits.get(id, step))
		if actor.advance(actor.road, step, _camera.is_transitioning()):
			arrived.append(id)
		occupied = occupied or (split_fork < 0 and actor.crossing)

	if _camera.is_seam_locked() != occupied:
		_camera.set_seam_lock(occupied, "seam_occupied")
	for id: int in arrived:
		if not _units.has(id):
			continue # A lethal arrival can clear the rest of the wave.
		var actor: Traveler = _units[id]
		_units.erase(id)
		actor.queue_free()
		unit_reached_core.emit(id)
