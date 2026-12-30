extends RefCounted
## Only open soil is selectable. Use the physical ground plane at every yaw,
## rather than the screen-space pick boxes for tall tower models.
const Campaign = preload("res://scripts/defense/campaign_trial.gd")
const Board = preload("res://scripts/defense/defense_board.gd")
const LEAF: Color = Color("#a9ffa5")
const SOIL: Color = Color("#17483f")


static func pick(battle: Campaign, camera: OrthoOrbitCamera, screen: Vector2) -> int:
	var lens: Camera3D = camera.get_camera_3d()
	var hit: Variant = Plane(Vector3.UP, 0).intersects_ray(lens.project_ray_origin(screen), lens.project_ray_normal(screen))
	if hit == null:
		return -1
	var ground: Vector3 = hit
	var index: int = battle.fields.find(Vector3(roundf(ground.x), 0, roundf(ground.z)))
	if index >= 0:
		return battle.positions.size() + index
	# A windmill can rise above the clickable ground tile.
	var nearest: int = -1
	var closest: float = camera.get_pixels_per_world_unit() * 0.31
	for site: int in battle.structures:
		if not battle.is_field(site):
			continue
		var base: Vector3 = battle.site_point(site)
		var foot: Vector2 = camera.project_world_to_screen(base)
		var top: Vector2 = camera.project_world_to_screen(base + Vector3.UP * 0.57)
		var distance: float = screen.distance_to(Geometry2D.get_closest_point_to_segment(screen, foot, top))
		if distance < closest:
			closest = distance
			nearest = site
	return nearest


static func paint(board: Board, battle: Campaign, planting: bool) -> void:
	var cam: OrthoOrbitCamera = board.camera
	for i: int in range(battle.fields.size()):
		var id: int = i + battle.positions.size()
		var planted: bool = battle.structures.has(id)
		var focused: bool = board.selected == id or board.hovered == id
		if not focused and (not planting or planted):
			continue
		var full: bool = not planted and battle.farm_count() >= battle.stage.farm_limit
		var color: Color = Color("#ffd29e") if full else (Board.GOLD if board.selected == id else LEAF)
		var site: Vector3 = battle.fields[i] + Vector3.UP * 0.035
		var center: Vector2 = cam.project_world_to_screen(site)
		var radius: float = 0.45 if focused else 0.38
		var outline: PackedVector2Array = []
		for dir: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]:
			outline.append(cam.project_world_to_screen(site + dir * radius))
		if not planted:
			board.draw_colored_polygon(outline, Color(color, 0.32 if focused else 0.14))
		outline.append(outline[0])
		board.draw_polyline(outline, Color(SOIL, 0.75), 4 if focused else 2, true)
		board.draw_polyline(outline, Color(color, 1 if focused else 0.77), 2.6 if focused else 1.25, true)
		if not planted and not full:
			board.draw_circle(center, 8.3, Color(SOIL, 0.85), true, -1, true)
			board.draw_line(center + Vector2(0, 3), center - Vector2(0, 2), color, 1.6, true)
			board.draw_line(center, center + Vector2(-3.6, -1.5), color, 3.3, true)
			board.draw_line(center + Vector2(0, -1), center + Vector2(3.4, -3.8), color, 3.5, true)
