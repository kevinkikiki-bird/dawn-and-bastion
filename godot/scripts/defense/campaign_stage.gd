extends RefCounted
## One authoritative description feeds the scenery, waypoints and wave clock.
const Data = preload("res://scripts/defense/stage_data.gd")
const Tide = preload("res://scripts/defense/endless_tide.gd")
const SHOAL: int = 1
const MINE: int = 2
const PRACTICE: int = 100
const CORAL: int = 101
const AMBER: int = 102
const JADE: int = 103
const MIRAGE: int = 104
const GALLERY: int = 105
const TRIO: int = 106
const RING: int = 109
const HARBOR: int = 110
const BUDGET: int = 201
const RELAY: int = 202
const ENDLESS: int = 203
const BREAKWATER: int = 204
const FOG_BAY: int = 205
const LIGHT_DOCK: int = 206
const RAINBOW: int = 207
const LIGHT_ISLES: Array[int] = [FOG_BAY, LIGHT_DOCK, RAINBOW]
const NORMAL: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8]
const OPTICAL: Array[int] = [PRACTICE, MIRAGE, GALLERY, TRIO, 107, 108, RING]
const MECHANICAL: Array[int] = [CORAL, AMBER, JADE, HARBOR]
const CHALLENGE: Array[int] = [BUDGET, RELAY, ENDLESS, BREAKWATER, FOG_BAY, LIGHT_DOCK, RAINBOW]
const EVENTS: Array[int] = [PRACTICE, CORAL, AMBER, JADE, MIRAGE, GALLERY, TRIO, 107, 108, RING, HARBOR,
		BUDGET, RELAY, ENDLESS, BREAKWATER, FOG_BAY, LIGHT_DOCK, RAINBOW]
const CHANNEL: Array[Vector3] = [Vector3(-1, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 2), Vector3(1, 0, 2), Vector3(2, 0, 2)]

var number: int
var relay: Array = []
var title: String
var lanes: Array = []
var pads: Array[Vector3] = []
var rails: Array = []
var gaps: Array = []
var views: Array[int] = []
var routes: Array[String] = []
var titles: Array[String] = []
var waves: Array
var initial_gold: int
var durability: int
var farm_limit: int
var forks: int
var initial: int
var pressure: Array[float] = []
var armory: int


func _init(id: int = SHOAL) -> void:
	var data: Dictionary = Data.LEVELS[id]
	number = id
	var layout: Dictionary = Data.LEVELS[data.get("layout", id)]
	relay = data.get("relay", [])
	title = data.title
	waves = data.waves
	titles.assign(data.titles)
	initial_gold = data.gold
	durability = data.core
	farm_limit = data.farms
	forks = data.get("forks", 0)
	initial = data.get("initial", 0)
	pressure.assign(data.pressure)
	armory = data.get("armory", mini(id, 4))
	pads = _points(layout.pads)
	for road: Array in layout.roads:
		lanes.append(_points(road))
	for track: Array in data.get("rails", []):
		rails.append(_points(track))
	views.assign(layout.get("views", []))
	routes.assign(layout.get("routes", []))
	for i: int in range(views.size()):
		gaps.append([lanes[i][3], lanes[i][4]])


func has_next() -> bool:
	return next_island() != -1


func next_island() -> int:
	# The last mechanism stage follows 103, while 104 belongs to the bridge group.
	for group: Array in [NORMAL, OPTICAL, MECHANICAL, LIGHT_ISLES]:
		var i: int = group.find(number)
		if i >= 0 and i + 1 < group.size():
			return group[i + 1]
	return -1


func _points(cells: Array) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for cell: Array in cells:
		result.append(Vector3(cell[0] - 5, cell[2] if cell.size() > 2 else 0.0, cell[1] - 5))
	return result


func entrances() -> int:
	if not gaps.is_empty():
		return 1
	return forks if forks > 0 else lanes.size()


func route_index(lane: int, state: int, air: bool = false) -> int:
	if not gaps.is_empty():
		return 1 if air else 0
	return (lanes.size() if air else forks * state) + lane


func graph_definition() -> Dictionary:
	# Paths meet and sometimes fork again. Preserve the authored sequence even
	# when a shorter path exists in the union of both crank positions.
	var ids: Dictionary = {}
	var points: Dictionary = {}
	var edges: Array[Dictionary] = []
	var linked: Dictionary = {}
	var starts: Array[int] = []
	var paths: Array[PackedInt64Array] = []
	var core: int = -1
	var routes: Array = lanes.duplicate()
	if gaps.is_empty() and (armory >= 3 or has_enemy(&"bat") or has_enemy(&"ray")):
		for i: int in range(entrances()):
			routes.append([lanes[i][0], lanes[i][-1]])
	for lane: Array in routes:
		var path: PackedInt64Array = []
		for point: Vector3 in lane:
			if not ids.has(point):
				ids[point] = points.size()
				points[ids[point]] = point
			var id: int = ids[point]
			if path.is_empty():
				starts.append(id)
			else:
				var key: Vector2i = Vector2i(path[-1], id)
				if not linked.has(key) and [points[key.x], point] not in gaps:
					linked[key] = true
					var delta: Vector3 = point - points[key.x]
					edges.append({"from": key.x, "to": id, "cost": Vector2(delta.x, delta.z).length()})
			path.append(id)
		core = path[-1]
		paths.append(path)
	if not gaps.is_empty():
		# These polylines form one structure. The camera determines
		# which gaps can be crossed. A distinct, colocated
		# entry keeps the direct flight edge out of ground pathfinding.
		var flight: int = points.size()
		points[flight] = points[starts[0]]
		var delta: Vector3 = points[core] - points[flight]
		edges.append({"from": flight, "to": core, "cost": Vector2(delta.x, delta.z).length()})
		return {"nodes": points, "static_edges": edges, "spawn_node_ids": [starts[0], flight],
				"core_node_id": core, "fork": paths[0][1]}
	return {"nodes": points, "static_edges": edges, "spawn_node_ids": starts, "core_node_id": core, "paths": paths}


func wave_at(night: int) -> Array:
	if number == ENDLESS and night > 1:
		return Tide.wave(night)
	return waves[night - 1]


## The night preview and the gate flags share the actual spawn lane index.
## Directions describe the island, so the names stay put when the camera turns.
func gate_name(index: int) -> String:
	var gate: Vector3 = lanes[index][0]
	if absf(gate.x) >= absf(gate.z):
		return "西门" if gate.x < 0 else "东门"
	return "北门" if gate.z < 0 else "南门"


func forecast(night: int) -> Array[Dictionary]:
	var gates: Array[Dictionary] = []
	for i: int in range(entrances()):
		gates.append({})
	for group: Array in wave_at(night):
		var kind: StringName = group[0]
		var gate: Dictionary = gates[group[3]]
		gate[kind] = gate.get(kind, 0) + group[1]
	return gates


func title_at(night: int) -> String:
	if number == ENDLESS and night > 1:
		return Tide.NAMES[(night - 1) % Tide.NAMES.size()]
	return titles[night - 1]


func health_scale(night: int) -> float:
	if number == ENDLESS:
		return Tide.pressure(night)
	return pressure[night - 1]


func has_enemy(kind: StringName) -> bool:
	if number == ENDLESS:
		return kind in [&"slime", &"goblin", &"golem", &"boss", &"bat", &"ray", &"crab"]
	for wave: Array in waves:
		for group: Array in wave:
			if group[0] == kind:
				return true
	return false
