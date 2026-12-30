extends RefCounted
## Stage 3 ("云崖飞渡"), Stage 4 ("终焉星渊"), and Event Stages 101 ("珊瑚回响庭"),
## 102 ("琥珀浮空廊"), 103 ("翡翠彭罗斯殿") themed island diorama builders,
## plus Frost Star Tower (`&"frost"`, Lv.1..3), Flying Bat (`&"bat"`), and
## Abyssal Ember Boss (`&"boss"`) factories for `CampaignArt`.

const StairFlight = preload("res://scenes/main/stair_flight.gd")
const OceanShader: Shader = preload("res://scenes/main/stylized_ocean.gdshader")
const OceanSdfHelper = preload("res://scenes/main/ocean_sdf.gd")
const ExpansionThemes = preload("res://scenes/main/campaign_expansion_themes.gd")
const ChallengeBuilders = preload("res://scenes/main/campaign_challenge_builders.gd")
const EnemyMeshes = preload("res://scenes/main/enemy_meshes.gd")

const FROST_MUZZLE_LOCAL: Vector3 = Vector3(0.0, 1.0, 0.0)
static var _frost_cache: Dictionary = {}


static func get_stage_theme(stage_id: int) -> Dictionary:
	if ChallengeBuilders.has_expedition_theme(stage_id):
		return ChallengeBuilders.get_expedition_theme(stage_id)
	if ExpansionThemes.has_expedition_theme(stage_id):
		return ExpansionThemes.get_expedition_theme(stage_id)
	match stage_id:
		3: # 云崖飞渡: breezy alpine glacier meadow + snowy chalk cliffs + frost crystal spires
			return {
				"name": "CloudcliffCrossing",
				"ground_a": Color(0.36, 0.65, 0.51, 1.0),
				"ground_b": Color(0.31, 0.59, 0.47, 1.0),
				"ground_c": Color(0.42, 0.70, 0.55, 1.0),
				"rim": Color(0.28, 0.52, 0.44, 1.0),
				"cliff": Color(0.80, 0.85, 0.90, 1.0),
				"rock": Color(0.40, 0.52, 0.64, 1.0),
				"beach": Color(0.88, 0.91, 0.92, 1.0),
				"shelf": Color(0.70, 0.81, 0.86, 1.0),
				"grout": Color(0.56, 0.66, 0.74, 1.0),
				"cob_a": Color(0.92, 0.95, 0.97, 1.0),
				"cob_b": Color(0.82, 0.89, 0.94, 1.0),
				"cob_c": Color(0.88, 0.92, 0.95, 1.0),
				"curb": Color(0.62, 0.75, 0.84, 1.0),
				"pillar": Color(0.56, 0.69, 0.80, 1.0),
				"accent": Color(0.36, 0.86, 1.0, 1.0),
				"tree_a": Color(0.24, 0.56, 0.48, 1.0),
				"tree_b": Color(0.78, 0.92, 0.96, 1.0),
				"sea_shallow": Color(0.32, 0.84, 0.82, 1.0),
				"sea_mid": Color(0.11, 0.52, 0.66, 1.0),
				"sea_deep": Color(0.08, 0.39, 0.58, 1.0),
				"sea_edge": Color(0.06, 0.28, 0.46, 1.0),
				"crystal_col": Color(0.45, 0.92, 1.0, 1.0),
				"lantern_col": Color(0.75, 0.94, 1.0, 1.0),
			}
		4: # 终焉星渊: luminous twilight amethyst-indigo royal crown island + gilded starlight spires
			return {
				"name": "StarfallAbyssCrown",
				"ground_a": Color(0.36, 0.32, 0.50, 1.0),
				"ground_b": Color(0.30, 0.27, 0.44, 1.0),
				"ground_c": Color(0.41, 0.36, 0.56, 1.0),
				"rim": Color(0.25, 0.21, 0.39, 1.0),
				"cliff": Color(0.26, 0.21, 0.37, 1.0),
				"rock": Color(0.16, 0.14, 0.27, 1.0),
				"beach": Color(0.52, 0.44, 0.64, 1.0),
				"shelf": Color(0.34, 0.29, 0.48, 1.0),
				"grout": Color(0.28, 0.23, 0.40, 1.0),
				"cob_a": Color(0.84, 0.78, 0.90, 1.0),
				"cob_b": Color(0.72, 0.66, 0.82, 1.0),
				"cob_c": Color(0.90, 0.82, 0.72, 1.0),
				"curb": Color(0.88, 0.70, 0.32, 1.0),
				"pillar": Color(0.30, 0.24, 0.44, 1.0),
				"accent": Color(1.0, 0.78, 0.26, 1.0),
				"tree_a": Color(0.48, 0.28, 0.66, 1.0),
				"tree_b": Color(0.80, 0.50, 0.94, 1.0),
				"sea_shallow": Color(0.28, 0.62, 0.76, 1.0),
				"sea_mid": Color(0.11, 0.36, 0.58, 1.0),
				"sea_deep": Color(0.08, 0.24, 0.48, 1.0),
				"sea_edge": Color(0.055, 0.16, 0.36, 1.0),
				"crystal_col": Color(0.90, 0.54, 1.0, 1.0),
				"lantern_col": Color(1.0, 0.76, 0.28, 1.0),
			}
		101: # 珊瑚回响庭: Monument Valley coral-blush court + turquoise Starlight Aqueduct
			return {
				"name": "CoralEchoCourt",
				"ground_a": Color(0.91, 0.62, 0.68, 1.0),
				"ground_b": Color(0.85, 0.54, 0.62, 1.0),
				"ground_c": Color(0.94, 0.68, 0.72, 1.0),
				"rim": Color(0.78, 0.45, 0.55, 1.0),
				"cliff": Color(0.76, 0.40, 0.50, 1.0),
				"rock": Color(0.56, 0.26, 0.36, 1.0),
				"beach": Color(0.95, 0.84, 0.74, 1.0),
				"shelf": Color(0.84, 0.68, 0.64, 1.0),
				"grout": Color(0.74, 0.56, 0.54, 1.0),
				"cob_a": Color(0.98, 0.94, 0.89, 1.0),
				"cob_b": Color(0.94, 0.88, 0.81, 1.0),
				"cob_c": Color(0.96, 0.91, 0.85, 1.0),
				"curb": Color(0.84, 0.66, 0.58, 1.0),
				"pillar": Color(0.80, 0.46, 0.55, 1.0),
				"accent": Color(0.24, 0.88, 0.86, 1.0),
				"tree_a": Color(0.26, 0.64, 0.58, 1.0),
				"tree_b": Color(0.46, 0.78, 0.68, 1.0),
				"sea_shallow": Color(0.32, 0.84, 0.78, 1.0),
				"sea_mid": Color(0.12, 0.54, 0.64, 1.0),
				"sea_deep": Color(0.09, 0.42, 0.56, 1.0),
				"sea_edge": Color(0.065, 0.31, 0.46, 1.0),
				"crystal_col": Color(0.28, 0.92, 0.88, 1.0),
				"lantern_col": Color(1.0, 0.80, 0.42, 1.0),
			}
		102: # 琥珀浮空廊: Monument Valley honey-amber & sunset sandstone terraces
			return {
				"name": "AmberSkyGallery",
				"ground_a": Color(0.90, 0.69, 0.38, 1.0),
				"ground_b": Color(0.84, 0.62, 0.33, 1.0),
				"ground_c": Color(0.93, 0.74, 0.44, 1.0),
				"rim": Color(0.78, 0.50, 0.30, 1.0),
				"cliff": Color(0.78, 0.44, 0.31, 1.0),
				"rock": Color(0.54, 0.28, 0.22, 1.0),
				"beach": Color(0.94, 0.80, 0.56, 1.0),
				"shelf": Color(0.80, 0.60, 0.40, 1.0),
				"grout": Color(0.66, 0.50, 0.36, 1.0),
				"cob_a": Color(0.98, 0.93, 0.82, 1.0),
				"cob_b": Color(0.93, 0.86, 0.72, 1.0),
				"cob_c": Color(0.96, 0.90, 0.78, 1.0),
				"curb": Color(0.78, 0.58, 0.42, 1.0),
				"pillar": Color(0.80, 0.46, 0.33, 1.0),
				"accent": Color(1.0, 0.78, 0.28, 1.0),
				"tree_a": Color(0.38, 0.60, 0.38, 1.0),
				"tree_b": Color(0.88, 0.66, 0.30, 1.0),
				"sea_shallow": Color(0.28, 0.74, 0.70, 1.0),
				"sea_mid": Color(0.14, 0.44, 0.60, 1.0),
				"sea_deep": Color(0.11, 0.33, 0.52, 1.0),
				"sea_edge": Color(0.08, 0.23, 0.41, 1.0),
				"crystal_col": Color(1.0, 0.78, 0.30, 1.0),
				"lantern_col": Color(1.0, 0.72, 0.28, 1.0),
			}
		_: # 103 翡翠彭罗斯殿: Monument Valley celadon-jade & emerald multi-tier sky-temple
			return {
				"name": "JadePenroseSanctum",
				"ground_a": Color(0.50, 0.78, 0.62, 1.0),
				"ground_b": Color(0.42, 0.72, 0.56, 1.0),
				"ground_c": Color(0.56, 0.82, 0.68, 1.0),
				"rim": Color(0.30, 0.60, 0.46, 1.0),
				"cliff": Color(0.28, 0.58, 0.44, 1.0),
				"rock": Color(0.16, 0.38, 0.30, 1.0),
				"beach": Color(0.82, 0.92, 0.84, 1.0),
				"shelf": Color(0.58, 0.78, 0.68, 1.0),
				"grout": Color(0.46, 0.64, 0.56, 1.0),
				"cob_a": Color(0.94, 0.98, 0.94, 1.0),
				"cob_b": Color(0.86, 0.94, 0.89, 1.0),
				"cob_c": Color(0.90, 0.96, 0.92, 1.0),
				"curb": Color(0.52, 0.72, 0.62, 1.0),
				"pillar": Color(0.24, 0.54, 0.41, 1.0),
				"accent": Color(0.96, 0.44, 0.82, 1.0),
				"tree_a": Color(0.18, 0.52, 0.38, 1.0),
				"tree_b": Color(0.48, 0.82, 0.64, 1.0),
				"sea_shallow": Color(0.32, 0.82, 0.74, 1.0),
				"sea_mid": Color(0.11, 0.50, 0.64, 1.0),
				"sea_deep": Color(0.08, 0.38, 0.56, 1.0),
				"sea_edge": Color(0.06, 0.27, 0.45, 1.0),
				"crystal_col": Color(0.42, 0.96, 0.78, 1.0),
				"lantern_col": Color(0.98, 0.84, 0.44, 1.0),
			}


static func compute_water_cut(stage_id: int) -> Dictionary:
	if ChallengeBuilders.has_expedition_theme(stage_id):
		return ChallengeBuilders.compute_expedition_cut(stage_id)
	if ExpansionThemes.has_expedition_theme(stage_id):
		return ExpansionThemes.compute_expedition_cut(stage_id)
	var cut: Dictionary = {}
	if stage_id == 101:
		# Stage 101 shares the 20-cell chamfered octagon cut (`abs(x)+abs(z) > 7`)
		for iz: int in range(-5, 6):
			for ix: int in range(-5, 6):
				if absi(ix) + absi(iz) > 7:
					cut[Vector2i(ix, iz)] = true
		return cut
	if stage_id == 102:
		# Stage 102 shares Stage 2's 12-cell cove cut
		var cells102: Array[Vector2i] = [
			Vector2i(-5, -5), Vector2i(-4, -5), Vector2i(-5, -4),
			Vector2i(5, -5), Vector2i(4, -5), Vector2i(5, -4), Vector2i(5, -3),
			Vector2i(-5, 5), Vector2i(-5, 4), Vector2i(-4, 5), Vector2i(-3, 5),
			Vector2i(5, 5),
		]
		for c: Vector2i in cells102:
			cut[c] = true
		return cut
	# Stages 3, 4, 103 share the symmetric 12-cell corner cut (3 cells per corner)
	var cells12: Array[Vector2i] = [
		Vector2i(-5, -5), Vector2i(-4, -5), Vector2i(-5, -4),
		Vector2i(5, -5), Vector2i(4, -5), Vector2i(5, -4),
		Vector2i(-5, 5), Vector2i(-5, 4), Vector2i(-4, 5),
		Vector2i(5, 5), Vector2i(4, 5), Vector2i(5, 4),
	]
	for c: Vector2i in cells12:
		cut[c] = true
	return cut


## Rasterizes all orthogonal lane segments into a Dictionary[Vector2i, float] storing each
## road cell's top elevation `y` (deduplicated; keeps max elevation when two routes overlap).
## Automatically skips diagonal Penrose optical-leap segments (where both dx != 0 and dz != 0,
## e.g. 103's (-3,0,-1) -> (-2,0.91,-3)) so no solid road fills the illusion chasm.
static func rasterize_expedition_lanes(lanes: Array) -> Dictionary:
	var road_heights: Dictionary = {}
	for lane_var: Variant in lanes:
		var lane: Array = lane_var as Array
		if lane == null or lane.is_empty():
			continue
		for i: int in range(lane.size()):
			var p: Vector3 = lane[i] as Vector3
			var cell_p: Vector2i = Vector2i(roundi(p.x), roundi(p.z))
			_store_road_height(road_heights, cell_p, p.y)
			if i + 1 >= lane.size():
				continue
			var q: Vector3 = lane[i + 1] as Vector3
			var cell_q: Vector2i = Vector2i(roundi(q.x), roundi(q.z))
			var dx: int = cell_q.x - cell_p.x
			var dz: int = cell_q.y - cell_p.y
			# Skip diagonal Penrose seam leap — leave chasm open!
			if dx != 0 and dz != 0:
				continue
			var steps: int = maxi(absi(dx), absi(dz))
			if steps <= 0:
				continue
			var sx: int = signi(dx)
			var sz: int = signi(dz)
			for s: int in range(steps + 1):
				var t: float = float(s) / float(steps)
				var cc: Vector2i = Vector2i(cell_p.x + sx * s, cell_p.y + sz * s)
				var hy: float = lerpf(p.y, q.y, t)
				_store_road_height(road_heights, cc, hy)
	return road_heights


static func _store_road_height(dict: Dictionary, cell: Vector2i, y_val: float) -> void:
	if not dict.has(cell) or y_val > float(dict[cell]):
		dict[cell] = y_val


static func compute_expedition_land(stage_id: int, road_heights: Dictionary, pads: Array[Vector3]) -> Dictionary:
	var cut: Dictionary = compute_water_cut(stage_id)
	var land: Dictionary = {}
	for iz: int in range(-5, 6):
		for ix: int in range(-5, 6):
			var c: Vector2i = Vector2i(ix, iz)
			if not cut.has(c):
				land[c] = true
	for cell_var: Variant in road_heights.keys():
		var c: Vector2i = cell_var as Vector2i
		land[c] = true
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + dir
			if absi(nb.x) <= 5 and absi(nb.y) <= 5 and not cut.has(nb):
				land[nb] = true
	for p: Vector3 in pads:
		land[Vector2i(roundi(p.x), roundi(p.z))] = true
	return land


static func build_expedition_sea(built_root: Node3D, stage_id: int, land_set: Dictionary,
		theme: Dictionary, is_night: bool) -> ShaderMaterial:
	var sdf_boxes: Array[Rect2] = []
	var sdf_circles: Array[Vector3] = [
		Vector3(-5.9, -3.2, 0.45),
		Vector3(5.9, -3.1, 0.45),
		Vector3(-5.8, 3.4, 0.45),
		Vector3(5.8, 3.5, 0.45),
		Vector3(0.4, -6.0, 0.44),
	]
	for cell_var: Variant in land_set.keys():
		var c: Vector2i = cell_var as Vector2i
		var is_edge: bool = false
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not land_set.has(c + dir):
				is_edge = true
				break
		if is_edge:
			sdf_circles.append(Vector3(float(c.x), float(c.y), 0.78))
		else:
			sdf_boxes.append(Rect2(float(c.x) - 0.52, float(c.y) - 0.52, 1.04, 1.04))
	var coast_tex: ImageTexture = OceanSdfHelper.bake(sdf_boxes, sdf_circles, 16.0, 8.0, 128)

	var water_mat: ShaderMaterial = ShaderMaterial.new()
	water_mat.shader = OceanShader
	water_mat.set_shader_parameter("coast_sdf", coast_tex)
	water_mat.set_shader_parameter("sdf_bounds_half", 16.0)
	water_mat.set_shader_parameter("sdf_max_dist", 8.0)
	water_mat.set_shader_parameter("use_coast_sdf", 1.0)
	water_mat.set_shader_parameter("island_center", Vector2(0.0, 0.0))
	water_mat.set_shader_parameter("deep_radius", 11.4)
	water_mat.set_shader_parameter("night_mix", 1.0 if is_night else 0.0)
	water_mat.set_shader_parameter("day_shallow", theme["sea_shallow"] as Color)
	water_mat.set_shader_parameter("day_shoal_mid", (theme["sea_shallow"] as Color).lerp(theme["sea_mid"] as Color, 0.48))
	water_mat.set_shader_parameter("day_mid", theme["sea_mid"] as Color)
	water_mat.set_shader_parameter("day_deep", theme["sea_deep"] as Color)
	water_mat.set_shader_parameter("day_edge", theme["sea_edge"] as Color)
	water_mat.set_shader_parameter("warm_glow_0", Vector4(-4.8, -1.35, 0.0, 3.8))
	water_mat.set_shader_parameter("warm_glow_1", Vector4(4.8, -1.35, 0.0, 3.8))
	water_mat.set_shader_parameter("warm_glow_2", Vector4(0.0, -1.35, 4.8, 3.8))
	water_mat.set_shader_parameter("warm_glow_3", Vector4(0.0, -1.35, -4.8, 3.6))
	var core_glow: Vector4 = Vector4(4.8, -1.35, 0.0, 4.2) if stage_id == 101 else (
		Vector4(4.8, -1.35, 4.3, 4.2) if stage_id == 102 else Vector4(0.0, -1.35, 0.0, 4.2)
	)
	water_mat.set_shader_parameter("cool_glow_0", core_glow)

	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(68.0, 68.0)
	plane.subdivide_width = 56
	plane.subdivide_depth = 56
	plane.material = water_mat

	var sea_node: MeshInstance3D = MeshInstance3D.new()
	sea_node.name = "ExpeditionSea"
	sea_node.mesh = _fin(plane)
	sea_node.position = Vector3(0.0, -1.35, 0.0)
	built_root.add_child(sea_node)
	return water_mat


static func build_expedition_terrain(built_root: Node3D, land_set: Dictionary,
		road_heights: Dictionary, theme: Dictionary) -> void:
	var terrain_root: Node3D = Node3D.new()
	terrain_root.name = "ExpeditionTerrain"
	built_root.add_child(terrain_root)

	var mat_ga: StandardMaterial3D = _matte(theme["ground_a"] as Color, 0.90)
	var mat_gb: StandardMaterial3D = _matte(theme["ground_b"] as Color, 0.91)
	var mat_gc: StandardMaterial3D = _matte(theme["ground_c"] as Color, 0.89)
	var mat_rim: StandardMaterial3D = _matte(theme["rim"] as Color, 0.92)
	var mat_cliff: StandardMaterial3D = _matte(theme["cliff"] as Color, 0.91)
	var mat_rock: StandardMaterial3D = _matte(theme["rock"] as Color, 0.94)
	var mat_beach: StandardMaterial3D = _matte(theme["beach"] as Color, 0.89)
	var mat_shelf: StandardMaterial3D = _matte(theme["shelf"] as Color, 0.91)
	var mat_grout: StandardMaterial3D = _matte(theme["grout"] as Color, 0.93)

	var box_a: BoxMesh = _box_mesh(Vector3(1.0, 0.24, 1.0), mat_ga)
	var box_b: BoxMesh = _box_mesh(Vector3(1.0, 0.24, 1.0), mat_gb)
	var box_c: BoxMesh = _box_mesh(Vector3(1.0, 0.24, 1.0), mat_gc)
	var box_road: BoxMesh = _box_mesh(Vector3(1.0, 0.24, 1.0), mat_grout)

	var round_a: CylinderMesh = _cyl_mesh(0.72, 0.76, 0.24, 14, mat_ga)
	var round_b: CylinderMesh = _cyl_mesh(0.72, 0.76, 0.24, 14, mat_gb)
	var round_c: CylinderMesh = _cyl_mesh(0.72, 0.76, 0.24, 14, mat_gc)
	var lip_cyl: CylinderMesh = _cyl_mesh(0.77, 0.72, 0.11, 14, mat_rim)
	var cliff_cyl: CylinderMesh = _cyl_mesh(0.70, 0.74, 0.64, 12, mat_cliff)
	var rock_cyl: CylinderMesh = _cyl_mesh(0.69, 0.73, 0.72, 12, mat_rock)
	var beach_cyl: CylinderMesh = _cyl_mesh(0.82, 0.94, 0.26, 14, mat_beach)
	var shelf_cyl: CylinderMesh = _cyl_mesh(0.95, 1.08, 0.18, 14, mat_shelf)

	var pb_a: SphereMesh = _sph_mesh(0.105, 8, 4, mat_beach)
	var pb_b: SphereMesh = _sph_mesh(0.085, 8, 4, mat_cliff)

	for cell_var: Variant in land_set.keys():
		var c: Vector2i = cell_var as Vector2i
		var is_road: bool = road_heights.has(c)
		var is_edge: bool = false
		var out_vec: Vector2 = Vector2.ZERO
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not land_set.has(c + dir):
				is_edge = true
				out_vec += Vector2(float(dir.x), float(dir.y))

		var h: int = posmod(c.x * 7 + c.y * 13 + c.x * c.y * 3, 5)
		var eps: float = float(posmod(c.x * 3 + c.y * 5, 5)) * 0.0012
		var top_mi: MeshInstance3D = MeshInstance3D.new()
		top_mi.name = "Tile_%d_%d" % [c.x, c.y]
		if is_road and float(road_heights[c]) <= 0.05:
			top_mi.mesh = box_road
			top_mi.position = Vector3(float(c.x), -0.14, float(c.y))
		elif is_edge:
			top_mi.mesh = round_c if h == 0 else (round_a if h <= 2 else round_b)
			top_mi.position = Vector3(float(c.x), -0.143 - eps, float(c.y))
			top_mi.rotation.y = float(h) * 0.45
		else:
			top_mi.mesh = box_c if h == 0 else (box_a if h <= 2 else box_b)
			top_mi.position = Vector3(float(c.x), -0.14, float(c.y))
		terrain_root.add_child(top_mi)

		if is_edge:
			if not is_road or float(road_heights[c]) > 0.05:
				var rim_mi: MeshInstance3D = MeshInstance3D.new()
				rim_mi.mesh = lip_cyl
				rim_mi.position = Vector3(float(c.x), -0.25 - eps, float(c.y))
				terrain_root.add_child(rim_mi)

			var cliff_mi: MeshInstance3D = MeshInstance3D.new()
			cliff_mi.mesh = cliff_cyl
			cliff_mi.position = Vector3(float(c.x), -0.58 - eps, float(c.y))
			cliff_mi.rotation.y = float(h) * 0.5
			terrain_root.add_child(cliff_mi)

			var rock_mi: MeshInstance3D = MeshInstance3D.new()
			rock_mi.mesh = rock_cyl
			rock_mi.position = Vector3(float(c.x), -1.22 - eps, float(c.y))
			terrain_root.add_child(rock_mi)

			var beach_mi: MeshInstance3D = MeshInstance3D.new()
			beach_mi.mesh = beach_cyl
			beach_mi.position = Vector3(float(c.x), -1.16 - eps, float(c.y))
			terrain_root.add_child(beach_mi)

			var shelf_mi: MeshInstance3D = MeshInstance3D.new()
			shelf_mi.mesh = shelf_cyl
			shelf_mi.position = Vector3(float(c.x), -1.35 - eps, float(c.y))
			terrain_root.add_child(shelf_mi)

			if out_vec.length_squared() > 0.01 and (posmod(c.x * 5 + c.y * 11, 3) != 0):
				var out_n: Vector2 = out_vec.normalized()
				var tan_n: Vector2 = Vector2(-out_n.y, out_n.x)
				var p1: MeshInstance3D = MeshInstance3D.new()
				p1.mesh = pb_a
				p1.position = Vector3(float(c.x) + out_n.x * 0.74 + tan_n.x * 0.16, -1.03, float(c.y) + out_n.y * 0.74 + tan_n.y * 0.16)
				p1.scale = Vector3(1.22, 0.52, 0.94)
				terrain_root.add_child(p1)

				var p2: MeshInstance3D = MeshInstance3D.new()
				p2.mesh = pb_b
				p2.position = Vector3(float(c.x) + out_n.x * 0.82 - tan_n.x * 0.18, -1.07, float(c.y) + out_n.y * 0.82 - tan_n.y * 0.18)
				p2.scale = Vector3(1.15, 0.50, 0.88)
				terrain_root.add_child(p2)

	_add_cyl(terrain_root, "ExpeditionUnderCore", 5.2, 5.55, 1.25, 16, Vector3(0.0, -0.88, 0.0), mat_rock)


static func build_expedition_road(built_root: Node3D, stage_id: int, road_heights: Dictionary,
		theme: Dictionary, mat_gold: StandardMaterial3D, lanes: Array) -> void:
	var road_root: Node3D = Node3D.new()
	road_root.name = "ExpeditionRoad"
	built_root.add_child(road_root)

	var is_monument: bool = (stage_id >= 100 and stage_id != 203) or stage_id == 8
	var mat_grout: StandardMaterial3D = _matte(theme["grout"] as Color, 0.92)
	var mat_ca: StandardMaterial3D = _matte(theme["cob_a"] as Color, 0.86)
	var mat_cb: StandardMaterial3D = _matte(theme["cob_b"] as Color, 0.88)
	var mat_cc: StandardMaterial3D = _matte(theme["cob_c"] as Color, 0.87)
	var mat_curb: StandardMaterial3D = _matte(theme["curb"] as Color, 0.88)
	var mat_pillar: StandardMaterial3D = _matte(theme["pillar"] as Color, 0.90)
	var mat_trim: StandardMaterial3D = _matte(theme["accent"] as Color, 0.72)

	var grout_mesh: BoxMesh = _box_mesh(Vector3(0.98, 0.056, 0.98), mat_grout)
	var slab_a: BoxMesh = _box_mesh(Vector3(0.86, 0.036, 0.86), mat_ca)
	var slab_b: BoxMesh = _box_mesh(Vector3(0.86, 0.036, 0.86), mat_cb)
	var stone_a: CylinderMesh = _cyl_mesh(0.195, 0.228, 0.032, 10, mat_ca)
	var stone_b: CylinderMesh = _cyl_mesh(0.188, 0.220, 0.032, 10, mat_cb)
	var stone_c: CylinderMesh = _cyl_mesh(0.182, 0.214, 0.032, 10, mat_cc)
	var edge_cobble: CylinderMesh = _cyl_mesh(0.060, 0.078, 0.042, 8, mat_curb)

	var cobbles: Array[CylinderMesh] = [stone_a, stone_b, stone_c]
	var offsets: Array[Vector2] = [
		Vector2(-0.225, -0.225),
		Vector2(0.225, -0.215),
		Vector2(-0.215, 0.225),
		Vector2(0.225, 0.220),
	]
	var edge_t: PackedFloat32Array = PackedFloat32Array([-0.31, 0.0, 0.31])

	# Build each grade as one flight, even if two routes share it. A
	# diagonal span moves with its switch, leaving just the two sockets here.
	var stairs: Dictionary = {}
	var sockets: Dictionary = {}
	if stage_id == 103:
		var step_shadow := _matte(Color("#356969"), 0.94)
		var flight := StairFlight.new(step_shadow, mat_pillar, mat_curb, mat_ca, mat_cb)
		for lane: Array in lanes:
			for i: int in range(1, lane.size()):
				var a: Vector3 = lane[i - 1]
				var b: Vector3 = lane[i]
				var n := StairFlight.jade_steps(a, b)
				if n == 0:
					continue
				var start := Vector2i(roundi(a.x), roundi(a.z))
				var end := Vector2i(roundi(b.x), roundi(b.z))
				var direction := (end - start).sign()
				if direction.x != 0 and direction.y != 0:
					sockets[start] = Vector2(end - start).normalized()
					sockets[end] = -sockets[start]
				elif not stairs.has(start + direction):
					flight.build(road_root, "Ramp", a, b, n, 0.96, StairFlight.JADE_SETBACK)
					for j: int in range(1, roundi(Vector2(end - start).length())):
						stairs[start + direction * j] = true

	var idx: int = 0
	for cell_var: Variant in road_heights.keys():
		var c: Vector2i = cell_var as Vector2i
		var cx: float = float(c.x)
		var cz: float = float(c.y)
		var hy: float = float(road_heights[c])

		if stairs.has(c):
			continue
		if sockets.has(c):
			var dir: Vector2 = sockets[c]
			var pos := Vector3(cx, hy, cz)
			_socket(road_root, pos, dir, 0.49, -0.43, -0.035, mat_grout)
			_socket(road_root, pos, dir, 0.44, -0.035, 0, mat_cb)
			if hy > 0.43:
				_jade_pier(road_root, pos, mat_pillar, mat_gold, mat_cb)
			var lip_offset := StairFlight.LINK_SETBACK - 0.038
			var lip := _add_box(road_root, "LinkLip", Vector3(StairFlight.LINK_WIDTH, 0.028, 0.068),
				pos + Vector3(dir.x * lip_offset, 0.01, dir.y * lip_offset), mat_gold)
			lip.rotation.y = atan2(dir.x, dir.y)
			continue

		# If elevated (Stage 103 Penrose skybridge & stepped ramp), build sculpted Monument viaduct pier!
		if stage_id == 103 and hy > 0.04:
			# Full-depth, flush landings: no half-cell gap above a pier.
			var center := Vector3(cx, hy, cz)
			_add_box(road_root, "ViaductDeck_%d" % idx, Vector3(1, 0.42, 1),
				center - Vector3.UP * 0.221, mat_grout)
			if hy > 0.49:
				_jade_pier(road_root, center, mat_pillar, mat_gold, mat_cb)
		elif hy > 0.04:
			var pier_h: float = hy + 0.04
			_add_box(road_root, "ViaductDeck_%d" % idx, Vector3(0.98, 0.14, 0.98),
				Vector3(cx, hy - 0.08, cz), mat_grout)
			if pier_h > 0.16:
				var col_h: float = pier_h - 0.12
				_add_box(road_root, "ViaductPier_%d" % idx, Vector3(0.76, col_h, 0.76),
					Vector3(cx, hy - 0.14 - col_h * 0.5, cz), mat_pillar)
				_add_box(road_root, "ViaductCornice_%d" % idx, Vector3(0.88, 0.045, 0.88),
					Vector3(cx, hy - 0.16, cz), mat_trim)
		else:
			var grout_mi: MeshInstance3D = MeshInstance3D.new()
			grout_mi.mesh = grout_mesh
			grout_mi.position = Vector3(cx, hy - 0.052, cz)
			road_root.add_child(grout_mi)

		if is_monument:
			# Crisp Monument Valley chamfered flagstones on event stages 101/102/103
			var slab_mi: MeshInstance3D = MeshInstance3D.new()
			slab_mi.mesh = slab_a if ((c.x + c.y) % 2 == 0) else slab_b
			slab_mi.position = Vector3(cx, hy - 0.018, cz)
			road_root.add_child(slab_mi)
		else:
			# Soft storybook rounded cobblestones on campaign stages 3 & 4
			for s: int in range(4):
				var h_idx: int = posmod(idx * 5 + s * 3 + c.x * 7 + c.y * 11, 9)
				var st_mi: MeshInstance3D = MeshInstance3D.new()
				st_mi.mesh = cobbles[h_idx % 3]
				var off: Vector2 = offsets[s]
				st_mi.position = Vector3(cx + off.x + sin(float(idx * 13 + s * 7)) * 0.015, hy - 0.016, cz + off.y + cos(float(idx * 17 + s * 5)) * 0.015)
				st_mi.scale = Vector3(1.06, 1.0, 1.04)
				st_mi.rotation.y = sin(float(h_idx) * 1.9) * 0.14
				road_root.add_child(st_mi)

		# Border edging only on edges that don't connect at a similar elevation
		var dirs: Array[Array] = [
			[Vector2i(0, -1), Vector3(0.0, 0.0, -0.455), true],
			[Vector2i(0, 1), Vector3(0.0, 0.0, 0.455), true],
			[Vector2i(-1, 0), Vector3(-0.455, 0.0, 0.0), false],
			[Vector2i(1, 0), Vector3(0.455, 0.0, 0.0), false],
		]
		for d_arr: Array in dirs:
			var nb: Vector2i = c + (d_arr[0] as Vector2i)
			var connected: bool = road_heights.has(nb) and absf(float(road_heights[nb]) - hy) < 0.45
			if not connected:
				var off_v: Vector3 = d_arr[1] as Vector3
				var horiz: bool = bool(d_arr[2])
				for k: int in range(edge_t.size()):
					var ce: MeshInstance3D = MeshInstance3D.new()
					ce.mesh = edge_cobble
					ce.position = Vector3(cx + (edge_t[k] if horiz else off_v.x), hy - 0.008, cz + (off_v.z if horiz else edge_t[k]))
					ce.scale = Vector3(1.85, 1.0, 0.85) if horiz else Vector3(0.85, 1.0, 1.85)
					road_root.add_child(ce)
		idx += 1


static func _jade_pier(parent: Node3D, pos: Vector3, base: Material, gold: Material, stone: Material) -> void:
	_add_cyl(parent, "JadeShaft", 0.213, 0.26, pos.y - 0.37, 8, pos * Vector3(1, 0.5, 1) - Vector3.UP * 0.25, base)
	_add_cyl(parent, "JadeCollar", 0.32, 0.24, 0.10, 8, pos - Vector3.UP * 0.47, stone)
	_add_cyl(parent, "JadeRing", 0.26, 0.26, 0.045, 8, pos - Vector3.UP * 0.53, gold)


## Clip the corner facing the bridge and extend the two shoulders to its
## real angled cut. Both sides close flush without trimming the first step.
static func _socket(parent: Node3D, pos: Vector3, direction: Vector2, half: float,
		bottom: float, top: float, material: Material) -> void:
	var face := direction * StairFlight.LINK_SETBACK
	var corner := direction.orthogonal() * StairFlight.LINK_WIDTH * 0.5
	var points := PackedVector2Array([face - corner, face + corner])
	for x: float in [-half, half]:
		for z: float in [-half, half]:
			var p := Vector2(x, z)
			if p.dot(direction) < StairFlight.LINK_SETBACK:
				points.append(p)
	var hull := Geometry2D.convex_hull(points)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	for i: int in range(hull.size() - 1):
		var a := Vector3(hull[i].x, 0, hull[i].y)
		var b := Vector3(hull[i + 1].x, 0, hull[i + 1].y)
		var u := Vector3.UP * top
		var d := Vector3.UP * bottom
		for vertex: Vector3 in [u, a+u, b+u, d, b+d, a+d, a+u, a+d, b+d, a+u, b+d, b+u]:
			st.add_vertex(vertex)
	st.generate_normals()
	var socket := MeshInstance3D.new()
	socket.name = "Socket"
	socket.mesh = st.commit()
	socket.position = pos
	parent.add_child(socket)


## Builds empty build pads at their exact provided `Vector3(x, y, z)`, adding sculpted
## high-ground architectural stone pedestals whenever `pad.y > 0.05`.
static func build_expedition_pads(built_root: Node3D, pads: Array[Vector3], theme: Dictionary,
		mat_pad_stone: StandardMaterial3D, mat_pad_dish: StandardMaterial3D,
		mat_gold: StandardMaterial3D, mat_gold_soft: StandardMaterial3D) -> void:
	var pads_root: Node3D = Node3D.new()
	pads_root.name = "BuildPads"
	built_root.add_child(pads_root)

	var mat_pillar: StandardMaterial3D = _matte(theme["pillar"] as Color, 0.88)
	var mat_trim: StandardMaterial3D = _matte(theme["accent"] as Color, 0.72)

	var outer_mesh: CylinderMesh = _cyl_mesh(0.395, 0.415, 0.08, 8, mat_pad_stone)
	var dish_mesh: CylinderMesh = _cyl_mesh(0.305, 0.305, 0.012, 8, mat_pad_dish)
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.295
	ring_mesh.outer_radius = 0.335
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 8
	ring_mesh.material = mat_gold
	_fin(ring_mesh)
	var plus_x_mesh: BoxMesh = _box_mesh(Vector3(0.24, 0.016, 0.056), mat_gold)
	var plus_z_mesh: BoxMesh = _box_mesh(Vector3(0.056, 0.016, 0.24), mat_gold)

	for i: int in range(pads.size()):
		var pad_pos: Vector3 = pads[i]
		var holder: Node3D = Node3D.new()
		holder.name = "Pad%d" % (i + 1)
		holder.position = pad_pos
		pads_root.add_child(holder)

		# Sculpted high-ground Monument pedestal column reaching down to y = -0.02
		if pad_pos.y > 0.05:
			var col_h: float = pad_pos.y + 0.02
			_add_cyl(holder, "HighGroundCol", 0.38, 0.44, col_h, 8,
				Vector3(0.0, -col_h * 0.5 - 0.03, 0.0), mat_pillar, Vector3(0.0, PI / 8.0, 0.0))
			_add_torus(holder, "HighGroundCollar", 0.35, 0.43, Vector3(0.0, -0.09, 0.0), Vector3(1.0, 0.5, 1.0), mat_gold_soft)
			_add_cyl(holder, "HighGroundFoot", 0.45, 0.48, 0.08, 8,
				Vector3(0.0, -pad_pos.y + 0.02, 0.0), mat_trim, Vector3(0.0, PI / 8.0, 0.0))

		var outer_mi: MeshInstance3D = MeshInstance3D.new()
		outer_mi.name = "PadRim"
		outer_mi.mesh = outer_mesh
		outer_mi.position = Vector3(0.0, -0.04, 0.0)
		outer_mi.rotation.y = PI / 8.0
		holder.add_child(outer_mi)

		var dish_mi: MeshInstance3D = MeshInstance3D.new()
		dish_mi.name = "PadDish"
		dish_mi.mesh = dish_mesh
		dish_mi.position = Vector3(0.0, -0.002, 0.0)
		dish_mi.rotation.y = PI / 8.0
		holder.add_child(dish_mi)

		var ring_mi: MeshInstance3D = MeshInstance3D.new()
		ring_mi.name = "GoldRing"
		ring_mi.mesh = ring_mesh
		ring_mi.position = Vector3(0.0, -0.001, 0.0)
		ring_mi.scale = Vector3(1.0, 0.38, 1.0)
		holder.add_child(ring_mi)

		var px_mi: MeshInstance3D = MeshInstance3D.new()
		px_mi.name = "GoldPlusX"
		px_mi.mesh = plus_x_mesh
		px_mi.position = Vector3(0.0, 0.008, 0.0)
		holder.add_child(px_mi)

		var pz_mi: MeshInstance3D = MeshInstance3D.new()
		pz_mi.name = "GoldPlusZ"
		pz_mi.mesh = plus_z_mesh
		pz_mi.position = Vector3(0.0, 0.008, 0.0)
		holder.add_child(pz_mi)


static func build_expedition_portal(parent_node: Node3D, node_name: String, start_pos: Vector3,
		next_pos: Vector3, theme: Dictionary, mat_gold: StandardMaterial3D,
		mat_pad_dish: StandardMaterial3D, mat_portal_veil: StandardMaterial3D,
		add_night_light_cb: Callable) -> Node3D:
	var fwd_dir: Vector3 = Vector3.RIGHT
	var raw_dir: Vector3 = Vector3(next_pos.x - start_pos.x, 0.0, next_pos.z - start_pos.z)
	if raw_dir.length_squared() > 0.001:
		fwd_dir = raw_dir.normalized()
	var right_dir: Vector3 = Vector3.UP.cross(fwd_dir).normalized()

	var mat_stone: StandardMaterial3D = _matte(theme["cob_a"] as Color, 0.86)
	var mat_pillar: StandardMaterial3D = _matte(theme["pillar"] as Color, 0.88)
	var mat_cap: StandardMaterial3D = _matte(theme["accent"] as Color, 0.72)

	var gate: Node3D = Node3D.new()
	gate.name = node_name
	gate.transform = Transform3D(Basis(right_dir, Vector3.UP, fwd_dir), start_pos)
	parent_node.add_child(gate)

	_add_cyl(gate, "SpawnMedallion", 0.34, 0.37, 0.02, 16, Vector3(0.0, 0.006, 0.0), mat_pad_dish)
	_add_torus(gate, "SpawnRing", 0.28, 0.32, Vector3(0.0, 0.012, 0.0), Vector3(1.0, 0.35, 1.0), mat_gold)

	for side: float in [-1.0, 1.0]:
		var tag: String = "L" if side < 0.0 else "R"
		var sx: float = side * 0.43
		_add_box(gate, "GateBase_%s" % tag, Vector3(0.18, 0.16, 0.18), Vector3(sx, 0.08, -0.40), mat_pillar)
		_add_cyl(gate, "GateCol_%s" % tag, 0.068, 0.078, 1.08, 8, Vector3(sx, 0.70, -0.40), mat_stone)
		_add_box(gate, "GateCap_%s" % tag, Vector3(0.17, 0.09, 0.17), Vector3(sx, 1.28, -0.40), mat_cap)

	_add_box(gate, "GateLintel", Vector3(1.12, 0.14, 0.20), Vector3(0.0, 1.39, -0.40), mat_stone)
	_add_box(gate, "GateRoof", Vector3(0.88, 0.09, 0.14), Vector3(0.0, 1.50, -0.40), mat_cap)
	_add_box(gate, "GateCrest", Vector3(0.11, 0.11, 0.11), Vector3(0.0, 1.62, -0.40), mat_gold, Vector3(0.0, 0.0, deg_to_rad(45.0)))

	var veil_mi: MeshInstance3D = MeshInstance3D.new()
	veil_mi.name = "PortalVeil"
	veil_mi.mesh = _box_mesh(Vector3(0.68, 1.10, 0.035), mat_portal_veil)
	veil_mi.position = Vector3(0.0, 0.64, -0.43)
	gate.add_child(veil_mi)

	add_night_light_cb.call(gate, Vector3(0.0, 1.22, -0.22), theme["lantern_col"] as Color, 1.45, 4.0)
	return veil_mi


## Builds unique stage landmarks, Starlight Aqueduct (101), glider/crank clearance zones (101/102/103),
## themed crystal outcrops, lanterns, and soft perimeter flora; returns blocker circles `(x, z, radius)`.
static func build_expedition_props(built_root: Node3D, stage_id: int, land_set: Dictionary,
		road_heights: Dictionary, pad_set: Dictionary, theme: Dictionary,
		mat_timber: StandardMaterial3D, mat_timber_dark: StandardMaterial3D,
		mat_gold: StandardMaterial3D, mat_gold_soft: StandardMaterial3D,
		mat_lantern_glow: StandardMaterial3D, mat_shadow_disc: StandardMaterial3D,
		add_night_light_cb: Callable) -> Array[Vector3]:
	var props_root: Node3D = Node3D.new()
	props_root.name = "ExpeditionProps"
	built_root.add_child(props_root)
	if ChallengeBuilders.has_expedition_theme(stage_id):
		return ChallengeBuilders.build_expedition_stage_props(
			props_root, stage_id, land_set, road_heights, pad_set, theme,
			mat_timber, mat_timber_dark, mat_gold, mat_gold_soft,
			mat_lantern_glow, mat_shadow_disc, add_night_light_cb)
	if ExpansionThemes.has_expedition_theme(stage_id):
		return ExpansionThemes.build_expedition_stage_props(
			props_root, stage_id, land_set, road_heights, pad_set, theme,
			mat_timber, mat_timber_dark, mat_gold, mat_gold_soft,
			mat_lantern_glow, mat_shadow_disc, add_night_light_cb)
	var blockers: Array[Vector3] = []

	# Reserve interactive mechanic footprints (cranks, bridges, aqueducts, glider tracks & endpoints)
	var reserved: Dictionary = {}
	if stage_id == 101:
		# Crank (-2,1), bridge (-1,0), east altar (4,0), & 5 Starlight Aqueduct cells
		for rc: Vector2i in [Vector2i(-2, 1), Vector2i(-1, 0), Vector2i(4, 0),
				Vector2i(-1, 1), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)]:
			reserved[rc] = true
			blockers.append(Vector3(float(rc.x), float(rc.y), 0.45))
		_build_starlight_aqueduct(props_root, mat_gold_soft)
	elif stage_id == 102:
		# Glider g1 (-2,-1) & (1,-1), glider g2 (0,2) & (3,1), SE altar (4,4) kept clear for Codex's glider rig
		for rc: Vector2i in [Vector2i(-2, -1), Vector2i(1, -1),
				Vector2i(0, 2), Vector2i(3, 1),
				Vector2i(4, 3), Vector2i(4, 4), Vector2i(3, 4)]:
			reserved[rc] = true
			blockers.append(Vector3(float(rc.x), float(rc.y), 0.45))
	elif stage_id == 103:
		# Prism crank (-4,-2), illusion bridge (-3,-2), glider (-2,2) & (1,-2), central core (0,0)
		for rc: Vector2i in [Vector2i(-4, -2), Vector2i(-3, -2), Vector2i(-2, 2), Vector2i(1, -2),
				Vector2i(0, 0), Vector2i(0, -1), Vector2i(-2, -2)]:
			reserved[rc] = true
			blockers.append(Vector3(float(rc.x), float(rc.y), 0.45))

	var mat_crys: StandardMaterial3D = _emissive(theme["crystal_col"] as Color, theme["crystal_col"] as Color, 0.65, 0.24)
	var mat_rock: StandardMaterial3D = _matte(theme["cliff"] as Color, 0.90)
	var mat_ta: StandardMaterial3D = _matte(theme["tree_a"] as Color, 0.86)
	var mat_tb: StandardMaterial3D = _matte(theme["tree_b"] as Color, 0.85)
	var lantern_col: Color = theme["lantern_col"] as Color

	# 1. Perimeter themed crystal/spire landmarks (strictly outer empty cells, zero sightline clutter)
	var spire_spots: Array[Vector2i] = [
		Vector2i(-4, -3), Vector2i(4, -3), Vector2i(-4, 3), Vector2i(4, 3),
		Vector2i(-3, -4), Vector2i(3, -4), Vector2i(-3, 4), Vector2i(3, 4),
	]
	for i: int in range(spire_spots.size()):
		var c: Vector2i = spire_spots[i]
		if not land_set.has(c) or road_heights.has(c) or pad_set.has(c) or reserved.has(c):
			continue
		var prop: Node3D = Node3D.new()
		prop.name = "ThemeSpire%d" % i
		prop.position = Vector3(float(c.x) + sin(float(i) * 2.1) * 0.10, 0.0, float(c.y) + cos(float(i) * 1.7) * 0.10)
		prop.rotation.y = float(i) * 1.15
		props_root.add_child(prop)
		blockers.append(Vector3(prop.position.x, prop.position.z, 0.34))

		_add_cyl(prop, "Shadow", 0.26, 0.26, 0.008, 12, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		if stage_id == 4:
			# Starfall Abyss gilded obsidian obelisk
			_add_cyl(prop, "ObeliskBase", 0.22, 0.28, 0.14, 8, Vector3(0.0, 0.07, 0.0), mat_rock)
			_add_cyl(prop, "ObeliskShaft", 0.05, 0.16, 0.56, 6, Vector3(0.0, 0.42, 0.0), mat_rock)
			_add_torus(prop, "ObeliskGold", 0.13, 0.18, Vector3(0.0, 0.28, 0.0), Vector3(1.0, 0.5, 1.0), mat_gold)
			_add_box(prop, "ObeliskGem", Vector3(0.13, 0.13, 0.13), Vector3(0.0, 0.78, 0.0), mat_crys, Vector3(0.7, 0.7, 0.0))
		else:
			# Smooth rock + twin glowing themed crystal cluster (ice / coral / amber / jade)
			var b: MeshInstance3D = _add_sph(prop, "BaseRock", 0.22, Vector3(0.0, 0.12, 0.0), mat_rock)
			b.scale = Vector3(1.16, 0.70, 1.04)
			_add_cyl(prop, "CrystalA", 0.015, 0.082, 0.38, 6, Vector3(-0.04, 0.30, -0.02), mat_crys, Vector3(0.14, 0.2, -0.20))
			_add_cyl(prop, "CrystalB", 0.012, 0.060, 0.26, 6, Vector3(0.10, 0.22, 0.04), mat_crys, Vector3(-0.20, 0.4, 0.26))

	# 2. Outer themed trees / cypresses (only on outermost perimeter ring to maximize interior farm cells!)
	var tree_spots: Array[Vector2i] = [
		Vector2i(-5, -2), Vector2i(-5, 2), Vector2i(5, -2), Vector2i(5, 2),
		Vector2i(-2, -5), Vector2i(2, -5), Vector2i(-2, 5), Vector2i(2, 5),
	]
	for i: int in range(tree_spots.size()):
		var tc: Vector2i = tree_spots[i]
		if not land_set.has(tc) or road_heights.has(tc) or pad_set.has(tc) or reserved.has(tc):
			continue
		var tree: Node3D = Node3D.new()
		tree.name = "ThemeTree%d" % i
		tree.position = Vector3(float(tc.x) + sin(float(i) * 2.3) * 0.10, 0.0, float(tc.y) + cos(float(i) * 1.9) * 0.10)
		tree.rotation.y = float(i) * 1.1
		props_root.add_child(tree)
		blockers.append(Vector3(tree.position.x, tree.position.z, 0.32))

		_add_cyl(tree, "Shadow", 0.23, 0.23, 0.008, 12, Vector3(0.0, 0.006, 0.0), mat_shadow_disc)
		_add_cyl(tree, "Trunk", 0.048, 0.068, 0.26, 7, Vector3(0.0, 0.12, 0.0), mat_timber_dark)
		if stage_id == 3 or stage_id >= 100:
			# Snow-dusted pine or sleek Mediterranean cypress
			_add_cyl(tree, "CrownLow", 0.07, 0.25, 0.32, 9, Vector3(0.0, 0.36, 0.0), mat_ta)
			_add_cyl(tree, "CrownTop", 0.03, 0.18, 0.26, 9, Vector3(0.0, 0.56, 0.0), mat_tb)
			_add_sph(tree, "Tip", 0.068, Vector3(0.0, 0.70, 0.0), mat_tb)
		else:
			# Twilight star-blossom puff tree
			_add_sph(tree, "PuffA", 0.20, Vector3(0.0, 0.40, 0.0), mat_ta)
			_add_sph(tree, "PuffB", 0.14, Vector3(0.13, 0.33, 0.07), mat_tb)
			_add_sph(tree, "PuffC", 0.12, Vector3(-0.11, 0.36, -0.08), mat_crys)

	# 3. Cozy roadside lanterns with night OmniLights (placed at half-grid off road/pads)
	var lamp_spots: Array[Vector3] = [
		# Keep the Jade lamp (and its night light) west of the diagonal
		# span and the projecting stone socket. Occupy the same farm cell.
		Vector3(-3.22, 0.0, -2.96) if stage_id == 103 else Vector3(-2.65, 0.0, -2.65),
		Vector3(2.65, 0.0, -2.65),
		Vector3(-2.65, 0.0, 2.65),
		Vector3(2.65, 0.0, 2.65),
		Vector3(0.65, 0.0, -1.65),
		Vector3(-1.65, 0.0, 0.65),
	]
	var lid: int = 0
	for lp: Vector3 in lamp_spots:
		var cell: Vector2i = Vector2i(roundi(lp.x), roundi(lp.z))
		if not land_set.has(cell) or road_heights.has(cell) or pad_set.has(cell) or reserved.has(cell):
			continue
		var lamp: Node3D = Node3D.new()
		lamp.name = "ThemeLantern%d" % lid
		lamp.position = lp
		lamp.rotation.y = float(lid) * 1.2
		# Keep lamps beside a build slot below its projected inlay.
		for tile: Vector2i in pad_set:
			if Vector2(lp.x, lp.z).distance_squared_to(Vector2(tile)) < 1.0:
				lamp.scale = Vector3.ONE * 0.62
				break
		props_root.add_child(lamp)
		blockers.append(Vector3(lp.x, lp.z, 0.16))

		_add_cyl(lamp, "Shadow", 0.12, 0.12, 0.006, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_sph(lamp, "Base", 0.08, Vector3(0.0, 0.034, 0.0), mat_rock)
		_add_cyl(lamp, "Post", 0.025, 0.035, 0.58, 7, Vector3(0.0, 0.32, 0.0), mat_timber_dark)
		_add_cyl(lamp, "Arm", 0.018, 0.022, 0.17, 6, Vector3(0.06, 0.60, 0.0), mat_timber, Vector3(0.0, 0.0, deg_to_rad(78.0)))
		_add_sph(lamp, "GlowOrb", 0.068, Vector3(0.12, 0.50, 0.0), mat_lantern_glow)
		_add_cyl(lamp, "Cap", 0.018, 0.095, 0.06, 8, Vector3(0.12, 0.56, 0.0), mat_gold_soft)
		add_night_light_cb.call(lamp, Vector3(0.12, 0.51, 0.0), lantern_col, 1.85, 4.5)
		lid += 1

	# 4. Offshore smooth coastal shoal rocks
	var shore_rocks: Array[Vector3] = [
		Vector3(-5.9, -1.25, -3.2),
		Vector3(5.9, -1.26, -3.1),
		Vector3(-5.8, -1.26, 3.4),
		Vector3(5.8, -1.25, 3.5),
		Vector3(0.4, -1.26, -6.0),
	]
	for i: int in range(shore_rocks.size()):
		var rp: Vector3 = shore_rocks[i]
		var ra: MeshInstance3D = _add_sph(props_root, "CoastRock%d" % i, 0.35, rp + Vector3(0.0, -0.02, 0.0), mat_rock)
		ra.scale = Vector3(1.18, 0.72, 1.02)
		ra.rotation.y = float(i) * 0.9

	return blockers


static func _build_starlight_aqueduct(parent_node: Node3D, mat_gold_soft: StandardMaterial3D) -> void:
	# Luminous turquoise Starlight Aqueduct channels on Stage 101 (`gx,gy` minus 5)
	var aq_cells: Array[Vector2i] = [
		Vector2i(-1, 1), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2),
	]
	var mat_water: StandardMaterial3D = _emissive(Color(0.24, 0.88, 0.92, 1.0), Color(0.16, 0.82, 0.94, 1.0), 0.78, 0.22)
	var mat_wall: StandardMaterial3D = _matte(Color(0.96, 0.91, 0.85, 1.0), 0.86)
	for i: int in range(aq_cells.size()):
		var c: Vector2i = aq_cells[i]
		var node: Node3D = Node3D.new()
		node.name = "AqueductCell%d" % i
		node.position = Vector3(float(c.x), 0.0, float(c.y))
		parent_node.add_child(node)
		_add_box(node, "ChannelBase", Vector3(0.86, 0.06, 0.86), Vector3(0.0, 0.01, 0.0), mat_wall)
		_add_box(node, "StarWater", Vector3(0.64, 0.055, 0.64), Vector3(0.0, 0.026, 0.0), mat_water)
		_add_torus(node, "AquaTrim", 0.22, 0.27, Vector3(0.0, 0.052, 0.0), Vector3(1.0, 0.35, 1.0), mat_gold_soft)


## Builds detached Lv.1..3 Frost Star Tower (`&"frost"`).
## Origin at foot (y = 0), radius <= 0.44, preserves `FrostChalice`, `SnowPetal*`,
## `EmitterCrystal` (local half-height <= 0.19 at y = 1.0), and `MuzzlePoint` at y = 1.0.
static func build_frost_tower_model(lv: int, mat_gold: StandardMaterial3D,
		mat_gold_soft: StandardMaterial3D, mat_shadow_disc: StandardMaterial3D) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "FrostStarTowerLv%d" % lv

	# Cool glacier-stone & royal sapphire-gold palette avoiding chalky blown-out white
	var mat_ice_stone: StandardMaterial3D = _matte(Color(0.75, 0.84, 0.93, 1.0), 0.76)
	var mat_ice_trim: StandardMaterial3D = _matte(Color(0.56, 0.73, 0.89, 1.0), 0.64)
	var mat_sapphire: StandardMaterial3D = _matte(Color(0.13, 0.37, 0.73, 1.0), 0.42)
	mat_sapphire.metallic = 0.18
	var mat_sapphire_deep: StandardMaterial3D = _matte(Color(0.08, 0.23, 0.53, 1.0), 0.46)
	mat_sapphire_deep.metallic = 0.20
	var mat_frost_inlay: StandardMaterial3D = _emissive(Color(0.22, 0.76, 0.98, 1.0), Color(0.10, 0.50, 0.88, 1.0), 0.46, 0.20)
	var mat_chalice_pool: StandardMaterial3D = _emissive(Color(0.12, 0.56, 0.90, 1.0), Color(0.08, 0.44, 0.84, 1.0), 0.52, 0.16)
	var mat_crest_gem: StandardMaterial3D = _emissive(Color(0.18, 0.72, 1.0, 1.0), Color(0.10, 0.54, 0.92, 1.0), 0.62, 0.16)
	var mat_trim_gold: StandardMaterial3D = mat_gold_soft if lv == 1 else mat_gold

	var base_r: float = 0.36 if lv == 1 else (0.40 if lv == 2 else 0.43)
	_add_cyl(root, "GroundShadow", base_r + 0.02, base_r + 0.02, 0.006, 14, Vector3(0.0, 0.004, 0.0), mat_shadow_disc)

	# Stepped octagonal glacier-marble & deep sapphire plinth with gilded collar trim
	_add_cyl(root, "FrostBaseFoot", base_r - 0.01, base_r, 0.048, 8, Vector3(0.0, 0.024, 0.0), mat_sapphire_deep, Vector3(0.0, PI / 8.0, 0.0))
	_add_cyl(root, "FrostBase", base_r - 0.045, base_r - 0.012, 0.115, 8, Vector3(0.0, 0.105, 0.0), mat_ice_stone, Vector3(0.0, PI / 8.0, 0.0))
	_add_cyl(root, "SapphireBand", base_r - 0.055, base_r - 0.032, 0.056, 8, Vector3(0.0, 0.182, 0.0), mat_sapphire, Vector3(0.0, PI / 8.0, 0.0))
	_add_torus(root, "BaseGoldTrim", base_r - 0.072, base_r - 0.040, Vector3(0.0, 0.210, 0.0), Vector3(1.0, 0.44, 1.0), mat_trim_gold)

	# Tapered hexagonal frost-spire shaft with recessed sapphire neck & flush hexagonal waist filigree band
	var shaft_top: float = 0.175 if lv == 1 else (0.195 if lv == 2 else 0.212)
	var shaft_bot: float = 0.250 if lv == 1 else (0.280 if lv == 2 else 0.305)
	_add_cyl(root, "FrostShaft", shaft_top, shaft_bot, 0.54, 6, Vector3(0.0, 0.48, 0.0), mat_ice_stone)
	_add_cyl(root, "ShaftNeckBand", shaft_top + 0.014, shaft_top + 0.024, 0.058, 6, Vector3(0.0, 0.715, 0.0), mat_sapphire_deep)
	if lv >= 2:
		var mid_r: float = lerpf(shaft_bot, shaft_top, 0.46)
		_add_cyl(root, "ShaftWaistSapphire", mid_r + 0.008, mid_r + 0.014, 0.052, 6, Vector3(0.0, 0.46, 0.0), mat_sapphire)
		_add_cyl(root, "ShaftWaistGold", mid_r + 0.014, mid_r + 0.017, 0.020, 6, Vector3(0.0, 0.46, 0.0), mat_gold_soft if lv == 2 else mat_gold)

	# Sculpted layered sapphire buttress fins (angular offsets leave -Z front crest 100% open across all levels!)
	var fin_count: int = 3 if lv == 1 else (4 if lv == 2 else 6)
	var fin_offset: float = 0.0 if lv == 1 else (PI * 0.25 if lv == 2 else PI / 6.0)
	for i: int in range(fin_count):
		var a: float = fin_offset + float(i) * (TAU / float(fin_count))
		var r_fin: float = 0.215 if lv == 1 else (0.244 if lv == 2 else 0.268)
		var fin_mat: StandardMaterial3D = mat_sapphire if (i % 2 == 0) else mat_ice_trim
		_add_box(root, "IceButtress%d" % i, Vector3(0.054, 0.43, 0.086),
			Vector3(sin(a) * r_fin, 0.44, cos(a) * r_fin), fin_mat, Vector3(0.0, a, 0.0))
		_add_box(root, "ButtressVein%d" % i, Vector3(0.022, 0.33, 0.026),
			Vector3(sin(a) * (r_fin + 0.036), 0.44, cos(a) * (r_fin + 0.036)), mat_frost_inlay, Vector3(0.0, a, 0.0))
		if lv >= 2:
			_add_box(root, "ButtressCap%d" % i, Vector3(0.062, 0.034, 0.094),
				Vector3(sin(a) * r_fin, 0.665, cos(a) * r_fin), mat_gold_soft if lv == 2 else mat_gold, Vector3(0.0, a, 0.0))

	# Unobstructed front (and rear on Lv.2..3) miniature golden snowflake & sapphire gem medallion
	var crest_sides: PackedFloat32Array = PackedFloat32Array([-1.0]) if lv == 1 else PackedFloat32Array([-1.0, 1.0])
	for side_z: float in crest_sides:
		var stag: String = "F" if side_z < 0.0 else "B"
		var rz: float = lerpf(shaft_bot, shaft_top, 0.46) * 0.90 + (0.022 if lv >= 2 else 0.008)
		var crest: Node3D = Node3D.new()
		crest.name = "FrostCrest_%s" % stag
		crest.position = Vector3(0.0, 0.46, side_z * rz)
		crest.rotation.y = 0.0 if side_z > 0.0 else PI
		root.add_child(crest)
		_add_box(crest, "CrestBacking", Vector3(0.088, 0.088, 0.018), Vector3(0.0, 0.0, 0.0), mat_sapphire_deep, Vector3(0.0, 0.0, deg_to_rad(45.0)))
		var rays: int = 2 if lv == 1 else 3
		for k: int in range(rays):
			var ra: float = float(k) * (PI / float(rays))
			_add_box(crest, "SnowRay%d" % k, Vector3(0.016, 0.145 if lv >= 2 else 0.11, 0.016),
				Vector3(0.0, 0.0, 0.010), mat_trim_gold, Vector3(0.0, 0.0, ra))
		_add_box(crest, "CrestGem", Vector3(0.056, 0.056, 0.024), Vector3(0.0, 0.0, 0.014), mat_crest_gem, Vector3(0.0, 0.0, deg_to_rad(45.0)))

	# Upper star-blossom chalice with deep sapphire rim & luminous frost mirror pool cradling y = 1.0 crystal
	var ch_top: float = 0.275 if lv < 3 else 0.325
	_add_cyl(root, "FrostChalice", ch_top, 0.19, 0.13, 6, Vector3(0.0, 0.80, 0.0), mat_sapphire)
	_add_cyl(root, "ChaliceFrostPool", ch_top * 0.78, ch_top * 0.68, 0.022, 6, Vector3(0.0, 0.862, 0.0), mat_chalice_pool)
	_add_torus(root, "ChaliceGoldRim", ch_top - 0.036, ch_top + 0.018,
		Vector3(0.0, 0.858, 0.0), Vector3(1.0, 0.48, 1.0), mat_trim_gold)

	# Pale frosted-ice crystal petals (`SnowPetal*`, preserving exact height & 28° hinge for TowerMotion!)
	if lv >= 2:
		var petals: int = 4 if lv == 2 else 6
		var p_h: float = 0.26 if lv == 2 else 0.32
		var petal_mesh: ArrayMesh = _frost_petal_mesh(lv, p_h)
		for i: int in range(petals):
			var a: float = float(i) * (TAU / float(petals))
			_add_raw_mesh(root, "SnowPetal%d" % i, petal_mesh,
				Vector3(sin(a) * 0.23, 0.96, cos(a) * 0.23),
				Vector3(cos(a) * deg_to_rad(28.0), 0.0, -sin(a) * deg_to_rad(28.0)))

	# Lv.3 royal gilded diadem ring cradling the petal roots cleanly below the blooming crystal silhouette
	if lv >= 3:
		_add_torus(root, "FrostHaloLv3", 0.292, 0.324, Vector3(0.0, 0.908, 0.0), Vector3(1.0, 0.44, 1.0), mat_gold)

	# Multi-faceted refractive sapphire-cyan star crystal at y = 1.0 (local half-height <= 0.19!)
	_add_raw_mesh(root, "EmitterCrystal", _frost_crystal_mesh(lv), Vector3(0.0, 1.0, 0.0))

	var muzzle: Marker3D = Marker3D.new()
	muzzle.name = "MuzzlePoint"
	muzzle.position = FROST_MUZZLE_LOCAL
	root.add_child(muzzle)
	return root


## Builds a shared cached flat-faceted star-sapphire ice crystal (local half-height 0.168 / 0.180 / 0.189 <= 0.19).
static func _frost_crystal_mesh(lv: int) -> ArrayMesh:
	var key: String = "frost_crystal_%d" % lv
	if _frost_cache.has(key):
		return _frost_cache[key] as ArrayMesh
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_h: float = 0.168 if lv == 1 else (0.180 if lv == 2 else 0.189)
	var r_eq: float = 0.114 if lv == 1 else (0.128 if lv == 2 else 0.140)
	var r_crown: float = r_eq * 0.66
	var r_pav: float = r_eq * 0.62
	var y_top: float = half_h
	var y_crown: float = half_h * 0.48
	var y_eq: float = half_h * 0.05
	var y_pav: float = -half_h * 0.46
	var y_bot: float = -half_h * 0.96
	var segs: int = 6 if lv == 1 else 8

	# Deep jewel-toned refractive sapphire -> electric turquoise -> glacial aqua facet ladder
	var col_top_bright := Color("#ccfaff")
	var col_top_mid := Color("#6ce2ff")
	var col_top_deep := Color("#36bdf8")
	var col_mid_cyan := Color("#38c6ff")
	var col_mid_azure := Color("#1684e0")
	var col_mid_royal := Color("#0c57b5")
	var col_low_royal := Color("#0b4294")
	var col_low_cobalt := Color("#1459b8")
	var col_bot_deep := Color("#06255c")
	var col_bot_mid := Color("#0d3c85")
	var col_glint := Color("#ebfdff")

	var ring_c: Array[Vector3] = []
	var ring_e: Array[Vector3] = []
	var ring_p: Array[Vector3] = []
	for i: int in range(segs):
		var a: float = float(i) * (TAU / float(segs))
		var a_rot: float = a + PI / float(segs)
		# Alternating subtle star-cut radius modulation on Lv.3 for crisp faceted sparkle
		var star_m: float = (1.05 if (i % 2 == 0) else 0.95) if lv == 3 else 1.0
		ring_c.append(Vector3(cos(a) * r_crown * star_m, y_crown, sin(a) * r_crown * star_m))
		ring_e.append(Vector3(cos(a_rot) * r_eq, y_eq, sin(a_rot) * r_eq))
		ring_p.append(Vector3(cos(a) * r_pav, y_pav, sin(a) * r_pav))

	var p_top: Vector3 = Vector3(0.0, y_top, 0.0)
	var p_bot: Vector3 = Vector3(0.0, y_bot, 0.0)

	for i: int in range(segs):
		var j: int = (i + 1) % segs
		# Upper crown star facets (luminous ice-cyan light heart without flat white blowout)
		var c_crown: Color = col_top_bright if (i % 3 == 0) else (col_top_mid if (i % 3 == 1) else col_top_deep)
		_flat_tri(st, p_top, ring_c[i], ring_c[j], c_crown)
		# Upper girdle staggered kite facets (high-contrast refractive sapphire-cyan bounce)
		var c_up: Color = col_mid_cyan if (i % 2 == 0) else col_mid_azure
		var c_dn: Color = col_mid_royal if (i % 2 == 0) else col_mid_azure
		_flat_tri(st, ring_c[i], ring_e[i], ring_c[j], c_up)
		_flat_tri(st, ring_c[j], ring_e[i], ring_e[j], c_dn)
		# Lower pavilion rich sapphire facets
		_flat_tri(st, ring_e[i], ring_p[i], ring_e[j], col_low_royal if (i % 2 == 0) else col_low_cobalt)
		_flat_tri(st, ring_e[j], ring_p[i], ring_p[j], col_low_cobalt if (i % 2 == 0) else col_low_royal)
		# Deep cobalt bottom termination
		_flat_tri(st, ring_p[i], p_bot, ring_p[j], col_bot_deep if (i % 2 == 0) else col_bot_mid)

	# Crisp thin specular edge slivers along alternating upper crown ribs for cut-gem brilliance
	var glint_step: int = 2
	for idx: int in range(0, segs, glint_step):
		var dir: Vector3 = Vector3(ring_c[idx].x, 0.0, ring_c[idx].z).normalized()
		var tan_v: Vector3 = Vector3(-dir.z, 0.0, dir.x) * 0.0085
		var a0: Vector3 = p_top + dir * 0.003
		var a1: Vector3 = ring_c[idx] + dir * 0.004 + tan_v
		var a2: Vector3 = ring_c[idx] + dir * 0.004 - tan_v
		_flat_tri(st, a0, a1, a2, col_glint)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.11
	mat.metallic = 0.24
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	# Controlled cool sapphire self-glow keeps night readability crisp without blowing out closeup facets
	mat.emission_enabled = true
	mat.emission = Color(0.08, 0.42, 0.78, 1.0)
	mat.emission_energy_multiplier = 0.40
	st.set_material(mat)

	var mesh: ArrayMesh = st.commit()
	mesh.get_aabb()
	mesh.get_rid()
	_frost_cache[key] = mesh
	return mesh


## Builds a shared cached paler glacier-frost tapered crystal petal (exact height `p_h`)
## so outer petals frame the deeper royal-sapphire central `EmitterCrystal` with clean tonal contrast.
static func _frost_petal_mesh(lv: int, p_h: float) -> ArrayMesh:
	var key: String = "frost_petal_%d" % lv
	if _frost_cache.has(key):
		return _frost_cache[key] as ArrayMesh
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var hh: float = p_h * 0.5
	var r_bot: float = 0.044
	var r_mid: float = 0.036
	var segs: int = 5
	var ring_b: Array[Vector3] = []
	var ring_m: Array[Vector3] = []
	for i: int in range(segs):
		var a: float = float(i) * (TAU / float(segs))
		ring_b.append(Vector3(cos(a) * r_bot, -hh, sin(a) * r_bot))
		ring_m.append(Vector3(cos(a) * r_mid, hh * 0.14, sin(a) * r_mid))
	var tip: Vector3 = Vector3(0.0, hh, 0.0)
	var bot_c: Vector3 = Vector3(0.0, -hh, 0.0)

	# Paler glacier-frost petal tones (frosted aqua-white tip -> crisp sky blue -> cerulean base)
	var c_base_a := Color("#2a7fd4")
	var c_base_b := Color("#46a2ea")
	var c_tip_a := Color("#d8faff")
	var c_tip_b := Color("#88e4ff")
	for i: int in range(segs):
		var j: int = (i + 1) % segs
		_flat_tri(st, ring_b[i], ring_m[i], ring_m[j], c_base_a if (i % 2 == 0) else c_base_b)
		_flat_tri(st, ring_b[i], ring_m[j], ring_b[j], c_base_b if (i % 2 == 0) else c_base_a)
		_flat_tri(st, ring_m[i], tip, ring_m[j], c_tip_a if (i % 2 == 0) else c_tip_b)
		_flat_tri(st, bot_c, ring_b[j], ring_b[i], c_base_a)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.22
	mat.metallic = 0.10
	mat.emission_enabled = true
	mat.emission = Color(0.14, 0.50, 0.78, 1.0)
	mat.emission_energy_multiplier = 0.24
	st.set_material(mat)

	var mesh: ArrayMesh = st.commit()
	mesh.get_aabb()
	mesh.get_rid()
	_frost_cache[key] = mesh
	return mesh


static func _flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	var center: Vector3 = (a + b + c) / 3.0
	if n.dot(center) < 0.0:
		var tmp: Vector3 = b
		b = c
		c = tmp
		n = -n
	var nrm: Vector3 = n.normalized() if n.length_squared() > 1e-10 else Vector3.UP
	st.set_normal(nrm)
	st.set_color(col)
	st.add_vertex(a)
	st.set_normal(nrm)
	st.set_color(col)
	st.add_vertex(b)
	st.set_normal(nrm)
	st.set_color(col)
	st.add_vertex(c)


## Builds Nether Wing Bat (`&"bat"`): ground shadow disc at y = 0.012, flying body centered
## at local y = 0.95 facing -Z, with sculpted 2-segment scalloped bat wings driven by `EnemyWalkAnimator`.
static func build_bat_model(anim: Node3D, mat_gold: StandardMaterial3D,
		mat_shadow_disc: StandardMaterial3D) -> void:
	var shadow_disc: MeshInstance3D = _add_cyl(anim, "ShadowDisc", 0.20, 0.21, 0.014, 14, Vector3(0.0, 0.012, 0.0), mat_shadow_disc)

	var body_pivot: Node3D = Node3D.new()
	body_pivot.name = "BatBodyPivot"
	body_pivot.position = Vector3(0.0, 0.95, 0.0)
	anim.add_child(body_pivot)

	# Rich velvety twilight-violet wings contrasting clearly against berry-plum body & pastel blush face
	var mat_body: StandardMaterial3D = _matte(Color(0.76, 0.23, 0.56, 1.0), 0.62)
	var mat_wing_mem: StandardMaterial3D = _matte(Color(0.30, 0.11, 0.49, 1.0), 0.64)
	var mat_wing_bone: StandardMaterial3D = _matte(Color(0.56, 0.16, 0.45, 1.0), 0.54)
	var mat_belly: StandardMaterial3D = _matte(Color(0.98, 0.78, 0.90, 1.0), 0.70)
	var mat_ear_in: StandardMaterial3D = _matte(Color(0.96, 0.60, 0.80, 1.0), 0.68)
	var mat_eye_rim: StandardMaterial3D = _matte(Color(0.22, 0.06, 0.24, 1.0), 0.40)
	var mat_eye: StandardMaterial3D = _emissive(Color(1.0, 0.88, 0.34, 1.0), Color(1.0, 0.70, 0.14, 1.0), 1.10, 0.22)
	var mat_pupil: StandardMaterial3D = _matte(Color(0.11, 0.05, 0.13, 1.0), 0.18)
	var mat_glint: StandardMaterial3D = _emissive(Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 0.98, 0.94, 1.0), 0.80, 0.14)
	var mat_nose: StandardMaterial3D = _matte(Color(1.0, 0.52, 0.72, 1.0), 0.48)
	var mat_fang: StandardMaterial3D = _matte(Color(1.0, 0.98, 0.95, 1.0), 0.28)

	# Plump berry-violet body + plush blush belly + sculpted ears with pink inner-ear highlights (-Z)
	var torso: MeshInstance3D = _add_sph(body_pivot, "BatTorso", 0.155, Vector3.ZERO, mat_body)
	torso.scale = Vector3(1.05, 0.95, 1.10)
	var belly: MeshInstance3D = _add_sph(body_pivot, "BatBelly", 0.105, Vector3(0.0, -0.042, -0.075), mat_belly)
	belly.scale = Vector3(0.96, 0.86, 0.92)
	_add_cyl(body_pivot, "EarL", 0.010, 0.056, 0.18, 6, Vector3(-0.088, 0.165, -0.015), mat_body, Vector3(deg_to_rad(-8.0), 0.0, deg_to_rad(20.0)))
	_add_cyl(body_pivot, "EarR", 0.010, 0.056, 0.18, 6, Vector3(0.088, 0.165, -0.015), mat_body, Vector3(deg_to_rad(-8.0), 0.0, deg_to_rad(-20.0)))
	_add_cyl(body_pivot, "EarInL", 0.006, 0.032, 0.13, 5, Vector3(-0.086, 0.156, -0.042), mat_ear_in, Vector3(deg_to_rad(-8.0), 0.0, deg_to_rad(20.0)))
	_add_cyl(body_pivot, "EarInR", 0.006, 0.032, 0.13, 5, Vector3(0.086, 0.156, -0.042), mat_ear_in, Vector3(deg_to_rad(-8.0), 0.0, deg_to_rad(-20.0)))
	# Sleek golden forehead crest high on brow so it frames eyes cleanly without crowding them
	_add_box(body_pivot, "CrownGem", Vector3(0.042, 0.052, 0.024), Vector3(0.0, 0.125, -0.122), mat_gold, Vector3(deg_to_rad(-18.0), 0.0, deg_to_rad(45.0)))
	# Dark-rimmed expressive golden eyes + glossy pupils + catchlights + cute pink nose & twin tiny fangs
	_add_sph(body_pivot, "EyeRimL", 0.043, Vector3(-0.064, 0.032, -0.141), mat_eye_rim)
	_add_sph(body_pivot, "EyeRimR", 0.043, Vector3(0.064, 0.032, -0.141), mat_eye_rim)
	_add_sph(body_pivot, "EyeL", 0.040, Vector3(-0.064, 0.032, -0.147), mat_eye)
	_add_sph(body_pivot, "EyeR", 0.040, Vector3(0.064, 0.032, -0.147), mat_eye)
	_add_sph(body_pivot, "EyePupilL", 0.020, Vector3(-0.062, 0.033, -0.179), mat_pupil)
	_add_sph(body_pivot, "EyePupilR", 0.020, Vector3(0.062, 0.033, -0.179), mat_pupil)
	_add_sph(body_pivot, "EyeGlintL", 0.009, Vector3(-0.054, 0.045, -0.189), mat_glint)
	_add_sph(body_pivot, "EyeGlintR", 0.009, Vector3(0.070, 0.045, -0.189), mat_glint)
	var nose: MeshInstance3D = _add_sph(body_pivot, "BatNose", 0.018, Vector3(0.0, -0.006, -0.166), mat_nose)
	nose.scale = Vector3(1.20, 0.80, 0.85)
	_add_cyl(body_pivot, "FangL", 0.014, 0.003, 0.038, 4, Vector3(-0.034, -0.042, -0.156), mat_fang)
	_add_cyl(body_pivot, "FangR", 0.014, 0.003, 0.038, 4, Vector3(0.034, -0.042, -0.156), mat_fang)

	# Sculpted curved 2-segment scalloped bat wings (shared cached ArrayMeshes, zero seam gap!)
	var left_wing: Node3D = Node3D.new()
	left_wing.name = "LeftWing"
	left_wing.position = Vector3(-0.125, 0.020, 0.010)
	body_pivot.add_child(left_wing)
	_add_raw_mesh(left_wing, "WingInnerL", EnemyMeshes.bat_wing_inner_membrane(-1.0, mat_wing_mem))
	_add_raw_mesh(left_wing, "WingSparL", EnemyMeshes.bat_wing_inner_bones(-1.0, mat_wing_bone))
	_add_sph(left_wing, "WingClaspL", 0.030, Vector3(-0.215, 0.024, -0.088), mat_gold)
	_add_cyl(left_wing, "WingThumbL", 0.004, 0.014, 0.052, 5, Vector3(-0.218, 0.044, -0.105), mat_gold, Vector3(deg_to_rad(-34.0), 0.0, deg_to_rad(14.0)))

	var left_outer: Node3D = Node3D.new()
	left_outer.name = "LeftWingOuter"
	left_outer.position = Vector3(-0.215, 0.020, -0.085)
	left_wing.add_child(left_outer)
	_add_raw_mesh(left_outer, "WingOuterL", EnemyMeshes.bat_wing_outer_membrane(-1.0, mat_wing_mem))
	_add_raw_mesh(left_outer, "WingOuterSparL", EnemyMeshes.bat_wing_outer_bones(-1.0, mat_wing_bone))

	var right_wing: Node3D = Node3D.new()
	right_wing.name = "RightWing"
	right_wing.position = Vector3(0.125, 0.020, 0.010)
	body_pivot.add_child(right_wing)
	_add_raw_mesh(right_wing, "WingInnerR", EnemyMeshes.bat_wing_inner_membrane(1.0, mat_wing_mem))
	_add_raw_mesh(right_wing, "WingSparR", EnemyMeshes.bat_wing_inner_bones(1.0, mat_wing_bone))
	_add_sph(right_wing, "WingClaspR", 0.030, Vector3(0.215, 0.024, -0.088), mat_gold)
	_add_cyl(right_wing, "WingThumbR", 0.004, 0.014, 0.052, 5, Vector3(0.218, 0.044, -0.105), mat_gold, Vector3(deg_to_rad(-34.0), 0.0, deg_to_rad(-14.0)))

	var right_outer: Node3D = Node3D.new()
	right_outer.name = "RightWingOuter"
	right_outer.position = Vector3(0.215, 0.020, -0.085)
	right_wing.add_child(right_outer)
	_add_raw_mesh(right_outer, "WingOuterR", EnemyMeshes.bat_wing_outer_membrane(1.0, mat_wing_mem))
	_add_raw_mesh(right_outer, "WingOuterSparR", EnemyMeshes.bat_wing_outer_bones(1.0, mat_wing_bone))

	anim.set("body_pivot", body_pivot)
	anim.set("left_arm", left_wing)
	anim.set("right_arm", right_wing)
	anim.set("left_foot", left_outer)
	anim.set("right_foot", right_outer)
	anim.set("shadow_disc", shadow_disc)


## Builds Abyssal Ember Lord (`&"boss"`): origin at foot y = 0, facing -Z, total height ~1.08
## (within 0.95..1.15 spec), sculpted chamfered crimson-obsidian armor, regal 5-spire crown,
## blazing ember core, golden command scepter & draped curled cape.
static func build_boss_model(anim: Node3D, mat_gold: StandardMaterial3D,
		mat_shadow_disc: StandardMaterial3D) -> void:
	var shadow_disc: MeshInstance3D = _add_cyl(anim, "ShadowDisc", 0.36, 0.38, 0.018, 16, Vector3(0.0, 0.01, 0.0), mat_shadow_disc)

	var mat_armor: StandardMaterial3D = _matte(Color(0.24, 0.10, 0.17, 1.0), 0.66)
	var mat_crimson: StandardMaterial3D = _matte(Color(0.76, 0.14, 0.18, 1.0), 0.64)
	var mat_ember: StandardMaterial3D = _emissive(Color(1.0, 0.56, 0.14, 1.0), Color(1.0, 0.40, 0.08, 1.0), 1.35, 0.22)
	var mat_horn: StandardMaterial3D = _emissive(Color(0.96, 0.62, 0.20, 1.0), Color(0.88, 0.36, 0.10, 1.0), 0.45, 0.36)

	# Beveled armored sabaton boots (exact AABB y in [-0.080, +0.080] -> sole flush at y = 0.0000!)
	var boot_mesh: ArrayMesh = EnemyMeshes.boss_boot_mesh(mat_armor)
	var left_foot: MeshInstance3D = _add_raw_mesh(anim, "LeftFoot", boot_mesh, Vector3(-0.14, 0.08, 0.0))
	var right_foot: MeshInstance3D = _add_raw_mesh(anim, "RightFoot", boot_mesh, Vector3(0.14, 0.08, 0.0))
	_add_box(left_foot, "BootTrimL", Vector3(0.155, 0.030, 0.175), Vector3(0.0, 0.055, -0.004), mat_gold)
	_add_box(right_foot, "BootTrimR", Vector3(0.155, 0.030, 0.175), Vector3(0.0, 0.055, -0.004), mat_gold)

	var body_pivot: Node3D = Node3D.new()
	body_pivot.name = "BossTorsoPivot"
	body_pivot.position = Vector3(0.0, 0.20, 0.0)
	anim.add_child(body_pivot)

	# Sculpted beveled cuirass, gilded war-belt & central buckle, glowing chest ember crystal (-Z)
	_add_raw_mesh(body_pivot, "BossChest", EnemyMeshes.boss_cuirass_mesh(mat_armor))
	_add_raw_mesh(body_pivot, "BossBelt", EnemyMeshes.boss_belt_mesh(mat_gold))
	_add_box(body_pivot, "BeltBuckle", Vector3(0.11, 0.10, 0.045), Vector3(0.0, 0.090, -0.182), mat_ember, Vector3(0.0, 0.0, deg_to_rad(45.0)))
	_add_box(body_pivot, "ChestCoreFrame", Vector3(0.215, 0.215, 0.038), Vector3(0.0, 0.285, -0.184), mat_gold, Vector3(0.0, 0.0, deg_to_rad(45.0)))
	_add_box(body_pivot, "ChestEmberCore", Vector3(0.158, 0.158, 0.054), Vector3(0.0, 0.285, -0.192), mat_ember, Vector3(0.0, 0.0, deg_to_rad(45.0)))
	# Golden mantle clasp medallions at upper shoulders
	_add_sph(body_pivot, "ClaspL", 0.044, Vector3(-0.175, 0.455, -0.140), mat_gold)
	_add_sph(body_pivot, "ClaspR", 0.044, Vector3(0.175, 0.455, -0.140), mat_gold)

	# Flowing draped crimson cape with 3 folds & curled golden lower hem hinged at shoulders
	var cape_pivot: Node3D = Node3D.new()
	cape_pivot.name = "CapePivot"
	cape_pivot.position = Vector3(0.0, 0.48, 0.175)
	cape_pivot.rotation = Vector3(deg_to_rad(-16.0), 0.0, 0.0)
	body_pivot.add_child(cape_pivot)
	_add_raw_mesh(cape_pivot, "BossCape", EnemyMeshes.boss_cape_mesh(mat_crimson))
	_add_raw_mesh(cape_pivot, "CapeHem", EnemyMeshes.boss_cape_hem_mesh(mat_gold))

	# Curved domed royal pauldrons with arched golden crests
	_add_raw_mesh(body_pivot, "PauldronL", EnemyMeshes.boss_pauldron_mesh(-1.0, mat_crimson), Vector3(-0.22, 0.42, 0.0))
	_add_raw_mesh(body_pivot, "PauldronTrimL", EnemyMeshes.boss_pauldron_trim_mesh(-1.0, mat_gold), Vector3(-0.22, 0.42, 0.0))
	_add_raw_mesh(body_pivot, "PauldronR", EnemyMeshes.boss_pauldron_mesh(1.0, mat_crimson), Vector3(0.22, 0.42, 0.0))
	_add_raw_mesh(body_pivot, "PauldronTrimR", EnemyMeshes.boss_pauldron_trim_mesh(1.0, mat_gold), Vector3(0.22, 0.42, 0.0))

	# Chamfered armored gauntlets with gilded cuffs & rounded knuckles
	var gaunt_mesh: ArrayMesh = EnemyMeshes.boss_gauntlet_mesh(mat_armor)
	var left_arm: Node3D = Node3D.new()
	left_arm.name = "LeftArm"
	left_arm.position = Vector3(-0.33, 0.38, 0.0)
	body_pivot.add_child(left_arm)
	_add_raw_mesh(left_arm, "GauntletL", gaunt_mesh)
	_add_cyl(left_arm, "CuffL", 0.088, 0.086, 0.056, 8, Vector3(0.0, -0.275, 0.0), mat_gold)
	_add_sph(left_arm, "FistL", 0.068, Vector3(0.0, -0.355, -0.005), mat_armor)

	var right_arm: Node3D = Node3D.new()
	right_arm.name = "RightArm"
	right_arm.position = Vector3(0.33, 0.38, 0.0)
	body_pivot.add_child(right_arm)
	_add_raw_mesh(right_arm, "GauntletR", gaunt_mesh)
	_add_cyl(right_arm, "CuffR", 0.088, 0.086, 0.056, 8, Vector3(0.0, -0.275, 0.0), mat_gold)
	_add_sph(right_arm, "FistR", 0.068, Vector3(0.0, -0.355, -0.005), mat_armor)
	# Molten golden command scepter held forward (-Z), cleanly separated from chest silhouette
	_add_cyl(right_arm, "ScepterShaft", 0.022, 0.024, 0.58, 6, Vector3(0.04, -0.16, -0.18), mat_gold, Vector3(deg_to_rad(72.0), 0.0, 0.0))
	_add_torus(right_arm, "ScepterCradle", 0.056, 0.070, Vector3(0.04, -0.07, -0.44), Vector3(1.0, 1.0, 0.65), mat_gold)
	_add_box(right_arm, "ScepterOrb", Vector3(0.115, 0.115, 0.115), Vector3(0.04, -0.07, -0.44), mat_ember, Vector3(0.6, 0.7, 0.4))

	# Sculpted beveled war-helm, 5-spire golden overlord crown & curved fiery demon horns (top ~1.08)
	var head_pivot: Node3D = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 0.52, 0.0)
	body_pivot.add_child(head_pivot)

	_add_raw_mesh(head_pivot, "BossHelm", EnemyMeshes.boss_helm_mesh(mat_armor))
	_add_raw_mesh(head_pivot, "Crown", EnemyMeshes.boss_crown_mesh(mat_gold))
	_add_box(head_pivot, "CrownGem", Vector3(0.048, 0.068, 0.032), Vector3(0.0, 0.242, -0.154), mat_ember, Vector3(0.0, 0.0, deg_to_rad(45.0)))
	# Regal blazing ember halo crest behind the crown (keeps total height ~1.08 within 0.95..1.15)
	var halo_node: MeshInstance3D = _add_torus(head_pivot, "EmberHalo", 0.185, 0.220, Vector3(0.0, 0.21, 0.15), Vector3(1.0, 1.0, 0.35), mat_ember)
	# Sweeping curved glowing fiery demon horns
	_add_raw_mesh(head_pivot, "HornL", EnemyMeshes.boss_horn_mesh(-1.0, mat_horn))
	_add_raw_mesh(head_pivot, "HornR", EnemyMeshes.boss_horn_mesh(1.0, mat_horn))
	# Fierce glowing ember eyes (-Z) beneath sculpted brow
	_add_box(head_pivot, "EyeL", Vector3(0.075, 0.042, 0.032), Vector3(-0.062, 0.118, -0.140), mat_ember)
	_add_box(head_pivot, "EyeR", Vector3(0.075, 0.042, 0.032), Vector3(0.062, 0.118, -0.140), mat_ember)

	anim.set("left_foot", left_foot)
	anim.set("right_foot", right_foot)
	anim.set("left_arm", left_arm)
	anim.set("right_arm", right_arm)
	anim.set("body_pivot", body_pivot)
	anim.set("head_pivot", head_pivot)
	anim.set("cape_pivot", cape_pivot)
	anim.set("halo_node", halo_node)
	anim.set("shadow_disc", shadow_disc)


static func _fin(mesh: PrimitiveMesh) -> PrimitiveMesh:
	mesh.get_aabb()
	mesh.get_rid()
	return mesh


static func _matte(col: Color, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = 0.0
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return m


static func _emissive(col: Color, emit_col: Color, energy: float, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = _matte(col, rough)
	m.emission_enabled = true
	m.emission = emit_col
	m.emission_energy_multiplier = energy
	return m


static func _box_mesh(sz: Vector3, mat: Material) -> BoxMesh:
	var m: BoxMesh = BoxMesh.new()
	m.size = sz
	m.material = mat
	return _fin(m) as BoxMesh


static func _cyl_mesh(top_r: float, bot_r: float, h: float, segs: int, mat: Material) -> CylinderMesh:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	m.radial_segments = segs
	m.material = mat
	return _fin(m) as CylinderMesh


static func _sph_mesh(r: float, segs: int, rings: int, mat: Material) -> SphereMesh:
	var m: SphereMesh = SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = rings
	m.material = mat
	return _fin(m) as SphereMesh


static func _add_raw_mesh(p: Node3D, nm: String, mesh: Mesh,
		pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	p.add_child(mi)
	return mi


static func _add_box(p: Node3D, nm: String, sz: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm
	mi.mesh = _box_mesh(sz, mat)
	mi.position = pos
	mi.rotation = rot
	p.add_child(mi)
	return mi


static func _add_cyl(p: Node3D, nm: String, top_r: float, bot_r: float, h: float, segs: int,
		pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm
	mi.mesh = _cyl_mesh(top_r, bot_r, h, segs, mat)
	mi.position = pos
	mi.rotation = rot
	p.add_child(mi)
	return mi


static func _add_sph(p: Node3D, nm: String, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm
	mi.mesh = _sph_mesh(r, 12, 6, mat)
	mi.position = pos
	p.add_child(mi)
	return mi


static func _add_torus(p: Node3D, nm: String, inner_r: float, outer_r: float,
		pos: Vector3, scl: Vector3, mat: Material) -> MeshInstance3D:
	var m: TorusMesh = TorusMesh.new()
	m.inner_radius = inner_r
	m.outer_radius = outer_r
	m.rings = 18
	m.ring_segments = 8
	m.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm
	mi.mesh = _fin(m)
	mi.position = pos
	mi.scale = scl
	p.add_child(mi)
	return mi
