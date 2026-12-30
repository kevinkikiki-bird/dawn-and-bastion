extends RefCounted
## Equipment for Double Lantern Dike. A barricade consumes movement along a
## real edge. It never edits the graph or invalidates a route across a seam.
const Stage = preload("res://scripts/defense/campaign_stage.gd")
const Trial = preload("res://scripts/defense/defense_trial.gd")
const WALL_PRICE := 30
const LAMP_PRICE := 35
const DURABILITY := 100
const FIRE_HEIGHT := 0.91
const FIRE_RADIUS := 0.78
const FIRE_BONUS := 20
const SCORCH := 13
const STRIKE_PERIOD := 0.56
const CONTACT := 0.47
const GAP := 0.68
const CLEARANCE := 0.84
const SUPPORT := [&"bulwark", &"beacon"]

signal layout_changed
signal struck(site: int, hp: int)
signal kindled(site: int)

class Wall:
	var hp := DURABILITY
	var timer := STRIKE_PERIOD
	var last_hit := -1
	var waiting: Array[Trial.Enemy] = []

	func restore() -> void:
		hp = DURABILITY
		timer = STRIKE_PERIOD
		last_hit = -1
		waiting.clear()


# Stable plot IDs start beyond the numbered pads. This island has no
# farmlands. The edge key uses world-space graph IDs, never screen proximity.
var first: int
var tiles: Array[Vector3] = []
var _directions: Array[Vector3] = []
var _edges: Array[Vector2i] = []
var _offsets: Array[float] = []
var _distances: Dictionary = {}
var _pads: Array[Vector3]
var _gate: Vector3
var walls: Dictionary = {}
var lamps: Dictionary = {}
var _limits: Dictionary = {}
var striking: Dictionary = {}
var fires := 0
var blows := 0


func _init(stage: Stage) -> void:
	_pads = stage.pads
	_gate = stage.lanes[0][0]
	first = _pads.size()
	var graph := stage.graph_definition()
	for edge: Dictionary in graph.static_edges:
		var a: Vector3 = graph.nodes[edge.from]
		var b: Vector3 = graph.nodes[edge.to]
		# The fallback flight edge starts at a separate, colocated node.
		if edge.from == graph.spawn_node_ids[1] or not is_equal_approx(a.y, b.y):
			continue
		var distance := a.distance_to(b)
		if distance < 2.0 * CLEARANCE:
			continue
		# No purchase on the approach or exit of a virtual bridge. These
		# two sections share a single movement cost with the crossing.
		if stage.gaps.any(func(pair: Array) -> bool: return b == pair[0] or a == pair[1]):
			continue
		# Reserve both ends of each straight for forks, entrances, the
		# core, corners and landings. Center one choice per unit of road.
		var count := 1 + floori(distance - 2.0 * CLEARANCE)
		for i in count:
			var center := a.lerp(b, 0.5 + (i - (count - 1) * 0.5) / distance)
			tiles.append(center)
			_directions.append(a.direction_to(b))
			_edges.append(Vector2i(edge.from, edge.to))
			_offsets.append(a.distance_to(center))


func is_tile(site: int) -> bool:
	return site >= first and site - first < tiles.size()


func point(site: int) -> Vector3:
	return tiles[site - first]


func heading(site: int) -> float:
	var direction := _directions[site - first]
	return atan2(direction.x, direction.z)


func on_route(site: int, route: PackedInt64Array) -> bool:
	var edge := _edges[site - first]
	var index := route.find(edge.x)
	return index >= 0 and index + 1 < route.size() and route[index + 1] == edge.y


func road_name(site: int, stage: Stage) -> String:
	# Show how to send the next group past a shield on an inactive road.
	var at := point(site)
	for i in stage.lanes.size():
		var lane: Array = stage.lanes[i]
		for j in range(1, lane.size()):
			var a: Vector3 = lane[j - 1]
			var b: Vector3 = lane[j]
			if is_equal_approx(a.y, b.y) and Geometry3D.get_closest_point_to_segment(at, a, b).is_equal_approx(at):
				if i < stage.views.size():
					return stage.routes[stage.views[i]]
				for q in stage.routes.size():
					if q not in stage.views:
						return stage.routes[q]
	return ""


func occupied(site: int, enemies: Array[Trial.Enemy]) -> bool:
	var at := point(site)
	for enemy in enemies:
		if not enemy.flying and enemy.actor.global_position.distance_squared_to(at) < 0.70 * 0.70:
			return true
	return false


func add(site: int, kind: StringName) -> void:
	if kind == &"bulwark":
		walls[site] = Wall.new()
	elif kind == &"beacon":
		lamps[site] = _pads[site] + Vector3.UP * FIRE_HEIGHT


func remove(site: int) -> void:
	walls.erase(site)
	lamps.erase(site)
	layout_changed.emit()


func reset() -> void:
	walls.clear()
	lamps.clear()
	restore()
	layout_changed.emit()


func restore() -> void:
	_distances.clear()
	for wall: Wall in walls.values():
		wall.restore()
	_limits.clear()
	striking.clear()
	fires = 0
	blows = 0


## A queue can reach the gate, especially if the nearest shield is up.
## Wait for room on the pavement instead of stacking new bodies at z=-5.
func gate_full(enemies: Array[Trial.Enemy]) -> bool:
	for enemy in enemies:
		if not enemy.flying and enemy.actor.global_position.distance_squared_to(_gate) < GAP * GAP:
			return true
	return false


func movement(enemies: Array[Trial.Enemy], delta: float) -> Dictionary:
	_limits.clear()
	striking.clear()
	for site: int in walls:
		var wall: Wall = walls[site]
		if wall.hp == 0:
			continue
		var edge := _edges[site - first]
		var offset := _offsets[site - first]
		_distances.clear()
		for enemy in enemies:
			var actor := enemy.actor
			if enemy.flying:
				continue
			var distance := actor.queue_distance_to(edge) + offset
			if distance <= 0.0 or not is_finite(distance):
				continue
			_distances[enemy.id] = distance
			# The first monster in line attacks. Each follower closes the
			# space left by a kill and walks on when the shield breaks.
			var i := wall.waiting.size()
			while i > 0 and _distances[wall.waiting[i - 1].id] > distance:
				i -= 1
			wall.waiting.insert(i, enemy)
		for i in wall.waiting.size():
			var foe := wall.waiting[i]
			# Include in-flight units in the order but always let an already
			# committed crossing finish. Later arrivals wait on dry land.
			if foe.actor.crossing:
				continue
			var gap: float = _distances[foe.id] - CONTACT - i * GAP
			_limits[foe.id] = minf(_limits.get(foe.id, INF), maxf(0.0, gap))
			if i == 0 and gap <= 0.001 and foe.actor.route[0] == edge.x:
				striking[foe.id] = wall
				wall.timer -= delta
				if wall.timer <= 0.00001:
					wall.last_hit = foe.id
					wall.timer += STRIKE_PERIOD
					wall.hp = maxi(0, wall.hp - maxi(15, foe.core_damage))
					blows += 1
					struck.emit(site, wall.hp)
		wall.waiting.clear()
	return _limits


static func crosses_fire(a: Vector3, b: Vector3, flame: Vector3) -> bool:
	var nearest := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(flame, a, b)
	return nearest.distance_squared_to(flame) <= FIRE_RADIUS * FIRE_RADIUS


func light(arrows: Array[Trial.Arrow], delta: float) -> void:
	# Sweep each segment of the real homing trajectory, including the last
	# one. A camera turn, stacked decks or a second lamp must not fake a hit.
	for arrow in arrows:
		if arrow.scorch > 0:
			continue
		var tip := arrow.sample(arrow.elapsed + delta)
		var previous := arrow.previous_tip if arrow.elapsed > 0.0 else arrow.start
		arrow.previous_tip = tip
		# Homing a target whose visual just changed decks can move the tip
		# discontinuously. Only test the current arc on that frame.
		if arrow.elapsed > 0.0 and previous.distance_squared_to(tip) > 1.0:
			previous = arrow.sample(arrow.elapsed)
		for site: int in lamps:
			if crosses_fire(previous, tip, lamps[site]):
				arrow.damage += FIRE_BONUS
				arrow.enemy.pending += FIRE_BONUS
				arrow.scorch = SCORCH
				arrow.ignition_time = arrow.elapsed
				fires += 1
				kindled.emit(site)
				break
