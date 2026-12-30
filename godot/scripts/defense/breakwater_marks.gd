extends RefCounted
## Selection, durability and a short firing guide on the dike. These marks
## never participate in hit detection, which uses the world-space projectile.
const Board = preload("res://scripts/defense/defense_board.gd")
const Campaign = preload("res://scripts/defense/campaign_trial.gd")
const Kit = Campaign.Dike
const SKY := Color("#75ffe0")
const LIGHT := Color("#ffd27a")
const RESERVE := Color("#96baff")
const ASH := Color("#b8baca")
const INK := Color("#112f48")
const FIRE := Color("#ff7035")
const CENTER := Vector3.UP * 0.04

# Store world-space aims, not pixels. Zooming or inspecting the stairs
# simply reprojects them. Rebuild only after changing a route or a tower.
var _selection := -1
var _path := -1
var _arcs: Array[PackedVector3Array] = []
var _links := Vector2i.ZERO


func invalidate() -> void:
	_selection = -1


static func pick(battle: Campaign, cam: OrthoOrbitCamera, screen: Vector2, tool: bool) -> int:
	var dike := battle.dike
	var closest := clampf(cam.get_pixels_per_world_unit() * (0.52 if tool else 0.36), 15, 26)
	var found := -1
	for i in dike.tiles.size():
		var tile := dike.tiles[i]
		var site := i + dike.first
		var foot := cam.project_world_to_screen(tile)
		var distance := screen.distance_to(foot)
		if dike.walls.has(site) and dike.walls[site].hp > 0:
			var summit := cam.project_world_to_screen(tile + Vector3.UP * 0.51)
			distance = screen.distance_to(Geometry2D.get_closest_point_to_segment(screen, foot, summit))
		if distance < closest:
			closest = distance
			found = site
	if found >= 0 and forbidden(battle, cam, screen, closest):
		return -1
	return found


static func forbidden(battle: Campaign, cam: OrthoOrbitCamera, screen: Vector2, limit := 17.0) -> bool:
	if cam.project_world_to_screen(battle.stage.lanes[0][1]).distance_to(screen) < limit:
		return true
	for pair: Array in battle.stage.gaps:
		for point: Vector3 in pair:
			if cam.project_world_to_screen(point).distance_to(screen) < limit:
				return true
	return false


func draw(board: Board, battle: Campaign, tool: bool) -> void:
	var dike := battle.dike
	var chosen := board.selected
	var cam := board.camera
	var route := battle.nav.get_route()
	for i in dike.tiles.size():
		var site := i + dike.first
		var spot := dike.tiles[i]
		var p := cam.project_world_to_screen(spot + CENTER)
		var active := chosen == site or board.hovered == site
		var wall := dike.walls.get(site) as Kit.Wall
		if wall != null and wall.hp > 0:
			if active or wall.hp < Kit.DURABILITY:
				var above := cam.project_world_to_screen(spot + Vector3.UP * 0.78)
				_health(board, above, float(wall.hp) / Kit.DURABILITY)
		elif tool or active or wall != null:
			var unavailable := wall != null or dike.occupied(site, battle.enemies)
			var color := SKY if dike.on_route(site, route) else RESERVE
			_marker(board, p, ASH if unavailable else (LIGHT if active else color), unavailable)
		if chosen == site:
			_ring(board, spot + CENTER, 0.50, LIGHT)
	if tool:
		return
	for site: int in dike.lamps:
		if chosen == site or chosen in battle.built:
			_ring(board, dike.lamps[site], Kit.FIRE_RADIUS, LIGHT)
	if chosen >= 0 and chosen < dike.first and (battle.phase == Campaign.Phase.PLAN or not battle.structure(chosen)):
		if not battle.structure(chosen) and not battle.built.is_empty():
			_ring(board, battle.positions[chosen] + Vector3.UP * Kit.FIRE_HEIGHT, Kit.FIRE_RADIUS, LIGHT)
		for arc in _arcs:
			_draw_arc(board, arc[0], arc[1], arc[2])


static func _marker(board: Board, p: Vector2, color: Color, disabled: bool) -> void:
	var edge := PackedVector2Array([p + Vector2(0, -11), p + Vector2(10, -7),
			p + Vector2(9, 3), p + Vector2(6, 8), p + Vector2(0, 12),
			p + Vector2(-6, 8), p + Vector2(-9, 3), p + Vector2(-10, -7), p + Vector2(0, -11)])
	board.draw_colored_polygon(edge.slice(0, 8), INK)
	board.draw_polyline(edge, color, 2.3, true)
	board.draw_line(p + Vector2.LEFT * 5, p + Vector2.RIGHT * 5, color, 2.2, true)
	if not disabled:
		board.draw_line(p + Vector2.UP * 5, p + Vector2.DOWN * 5, color, 2.2, true)


static func _health(board: Board, p: Vector2, ratio: float) -> void:
	var left := p + Vector2.LEFT * 15
	var tint := SKY if ratio > 0.3 else FIRE
	board.draw_line(left, left + Vector2.RIGHT * 30, INK, 7, true)
	board.draw_line(left + Vector2.RIGHT, left + Vector2.RIGHT * (1.0 + 28 * ratio), tint, 4, true)


static func _ring(board: Board, center: Vector3, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for j in 41:
		var v := Vector3.RIGHT.rotated(Vector3.UP, TAU * j / 40.0)
		points.append(board.camera.project_world_to_screen(center + v * radius))
	board.draw_polyline(points, Color(INK, 0.58), 4.5, true)
	board.draw_polyline(points, color, 2.0, true)


## Preview one reachable shot per matching pair. Test multiple points on
## the walkable road, and prefer the one passing closest to the flame.
func preview_links(board: Board, battle: Campaign, chosen: int) -> Vector2i:
	if chosen == _selection and _path == battle.nav.get_path_version():
		return _links
	_arcs.clear()
	_links = Vector2i.ZERO
	_selection = chosen
	_path = battle.nav.get_path_version()
	var dike := battle.dike
	var candidate := battle.structure(chosen) == null
	var shooters := battle.built.duplicate()
	var lights := dike.lamps.keys()
	# A free pad can be the other half of an existing tower or beacon.
	if candidate:
		shooters.append(chosen)
		lights.append(chosen)
	for gun: int in shooters:
		for lamp: int in lights:
			if gun == lamp or (chosen != gun and chosen != lamp):
				continue
			var flame := battle.positions[lamp] + Vector3.UP * Kit.FIRE_HEIGHT
			var origin := battle.positions[gun] + Vector3.UP
			var nearest := Kit.FIRE_RADIUS * Kit.FIRE_RADIUS
			var target := Vector3.INF
			if origin.distance_to(flame) > battle.gun_at(gun).radius + Kit.FIRE_RADIUS:
				continue
			for section: Dictionary in board.sections:
				var length: int = ceili(section.cost * 4.0)
				for i in length:
					var foot: Vector3 = battle.nav.walk_point(section.a, section.b, (i + 0.5) / length)
					if not battle.in_range(gun, foot):
						continue
					var aim := foot + Vector3.UP * 0.35
					for k in range(1, 10):
						var point := Campaign.Arrow.arc(origin, aim, k * 0.1)
						var distance := point.distance_squared_to(flame)
						if distance < nearest:
							target = aim
							nearest = distance
			if target.is_finite():
				_arcs.append(PackedVector3Array([origin, target, flame]))
				if chosen == lamp:
					_links.x += 1
				else:
					_links.y += 1
	return _links


static func _draw_arc(board: Board, origin: Vector3, target: Vector3, flame: Vector3) -> void:
	var lit := false
	var previous := origin
	for j in range(1, 19):
		var current := Campaign.Arrow.arc(origin, target, j / 18.0)
		lit = lit or Kit.crosses_fire(previous, current, flame)
		var a := board.camera.project_world_to_screen(previous)
		var b := board.camera.project_world_to_screen(current)
		board.draw_line(a, b, Color(INK, 0.4), 4.2, true)
		board.draw_line(a, b, FIRE if lit else SKY, 2.6, true)
		previous = current
	var at := board.camera.project_world_to_screen(target)
	board.draw_circle(at, 5.0, FIRE, true, -1, true)
	board.draw_circle(at, 2.6, LIGHT, true, -1, true)
