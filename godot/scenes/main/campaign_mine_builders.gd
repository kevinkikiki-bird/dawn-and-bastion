extends RefCounted
## Stage 2 ("双岔矿湾" / Twin-Fork Quarry Bay) modular diorama builders, Lava Mortar
## (Lv.1..3) factory, and mine-themed enemy factories consumed by `CampaignArt`.
##
## Strictly decorative & static-typed:
## - Keeps road surface and all 11 empty build pad tops strictly flush at y = 0.0.
## - Forces PrimitiveMesh RID materialization (`get_aabb(); get_rid()`) for 0 headless errors.

const OceanShader: Shader = preload("res://scenes/main/stylized_ocean.gdshader")
const OceanSdfHelper = preload("res://scenes/main/ocean_sdf.gd")

const MORTAR_MUZZLE_LOCAL: Vector3 = Vector3(0.0, 0.95, -0.34)
static var _mortar_cache: Dictionary = {}


static func compute_mine_island_cells(road_cells: Array[Vector2i], pads: Array[Vector3]) -> Dictionary:
	# Canonical Twin-Fork Quarry Bay (`NORMAL_STAGES[1]`): 11x11 minus 12 corner waterCut cells.
	var cut: Dictionary = {
		Vector2i(-5, -5): true, Vector2i(-4, -5): true, Vector2i(-5, -4): true,
		Vector2i(5, -5): true, Vector2i(4, -5): true, Vector2i(5, -4): true, Vector2i(5, -3): true,
		Vector2i(-5, 5): true, Vector2i(-5, 4): true, Vector2i(-4, 5): true, Vector2i(-3, 5): true,
		Vector2i(5, 5): true,
	}
	var land: Dictionary = {}
	for iz: int in range(-5, 6):
		for ix: int in range(-5, 6):
			var c: Vector2i = Vector2i(ix, iz)
			if not cut.has(c):
				land[c] = true
	for c: Vector2i in road_cells:
		land[c] = true
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			land[c + dir] = true
	for p: Vector3 in pads:
		land[Vector2i(roundi(p.x), roundi(p.z))] = true
	return land


static func build_mine_sea(built_root: Node3D, land_set: Dictionary, is_night: bool) -> ShaderMaterial:
	var sdf_boxes: Array[Rect2] = []
	var sdf_circles: Array[Vector3] = [
		Vector3(-5.9, -2.8, 0.48),
		Vector3(5.8, -1.6, 0.45),
		Vector3(-5.2, 4.9, 0.46),
		Vector3(5.6, 4.6, 0.48),
		Vector3(1.2, -5.9, 0.44),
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
	# Warm sunlit mineral-bay palette (jade-turquoise cove -> soft coastal peacock blue)
	water_mat.set_shader_parameter("day_shallow", Color(0.26, 0.77, 0.67, 1.0))
	water_mat.set_shader_parameter("day_shoal_mid", Color(0.16, 0.61, 0.64, 1.0))
	water_mat.set_shader_parameter("day_mid", Color(0.11, 0.47, 0.59, 1.0))
	water_mat.set_shader_parameter("day_deep", Color(0.09, 0.38, 0.53, 1.0))
	water_mat.set_shader_parameter("day_edge", Color(0.068, 0.285, 0.435, 1.0))
	# Warm mining lantern & cool SE Star Core reflections on night ripples
	water_mat.set_shader_parameter("warm_glow_0", Vector4(-4.9, -1.35, -2.0, 3.8))
	water_mat.set_shader_parameter("warm_glow_1", Vector4(0.0, -1.35, -5.0, 3.8))
	water_mat.set_shader_parameter("warm_glow_2", Vector4(-4.5, -1.35, 2.5, 3.6))
	water_mat.set_shader_parameter("warm_glow_3", Vector4(4.8, -1.35, -1.5, 3.5))
	water_mat.set_shader_parameter("cool_glow_0", Vector4(4.8, -1.35, 4.3, 4.2))

	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(68.0, 68.0)
	plane.subdivide_width = 56
	plane.subdivide_depth = 56
	plane.material = water_mat

	var sea_node: MeshInstance3D = MeshInstance3D.new()
	sea_node.name = "QuarryBaySea"
	sea_node.mesh = _fin(plane)
	sea_node.position = Vector3(0.0, -1.35, 0.0)
	built_root.add_child(sea_node)
	return water_mat


static func build_mine_terrain(built_root: Node3D, land_set: Dictionary, road_set: Dictionary) -> void:
	var terrain_root: Node3D = Node3D.new()
	terrain_root.name = "QuarryTerrain"
	built_root.add_child(terrain_root)

	# Warm golden-ochre quarry plateau & sunlit olive-sage coastal moss — unmistakably distinct
	# from Stage 1's emerald meadow while keeping the exact same cozy rounded diorama softness.
	var mat_ochre_a: StandardMaterial3D = _matte(Color(0.74, 0.58, 0.40, 1.0), 0.91)
	var mat_ochre_b: StandardMaterial3D = _matte(Color(0.69, 0.53, 0.36, 1.0), 0.92)
	var mat_ochre_c: StandardMaterial3D = _matte(Color(0.78, 0.62, 0.44, 1.0), 0.90)
	var mat_sage_rim: StandardMaterial3D = _matte(Color(0.45, 0.58, 0.33, 1.0), 0.90)
	var mat_sage_lip: StandardMaterial3D = _matte(Color(0.36, 0.48, 0.27, 1.0), 0.92)
	var mat_terracotta_cliff: StandardMaterial3D = _matte(Color(0.60, 0.37, 0.27, 1.0), 0.92)
	var mat_slate_base: StandardMaterial3D = _matte(Color(0.28, 0.33, 0.39, 1.0), 0.94)
	var mat_amber_beach: StandardMaterial3D = _matte(Color(0.86, 0.72, 0.48, 1.0), 0.90)
	var mat_amber_shelf: StandardMaterial3D = _matte(Color(0.72, 0.56, 0.38, 1.0), 0.92)
	var mat_road_bed: StandardMaterial3D = _matte(Color(0.46, 0.38, 0.31, 1.0), 0.94)
	var mat_pebble_gold: StandardMaterial3D = _matte(Color(0.88, 0.76, 0.54, 1.0), 0.88)
	var mat_pebble_slate: StandardMaterial3D = _matte(Color(0.50, 0.48, 0.49, 1.0), 0.90)

	var box_a: BoxMesh = _box_mesh(Vector3(1.0, 0.24, 1.0), mat_ochre_a)
	var box_b: BoxMesh = _box_mesh(Vector3(1.0, 0.24, 1.0), mat_ochre_b)
	var box_c: BoxMesh = _box_mesh(Vector3(1.0, 0.24, 1.0), mat_ochre_c)
	var box_road: BoxMesh = _box_mesh(Vector3(1.0, 0.24, 1.0), mat_road_bed)

	var round_ochre: CylinderMesh = _cyl_mesh(0.72, 0.76, 0.24, 14, mat_ochre_c)
	var round_sage: CylinderMesh = _cyl_mesh(0.72, 0.76, 0.24, 14, mat_sage_rim)
	var lip_sage: CylinderMesh = _cyl_mesh(0.77, 0.72, 0.11, 14, mat_sage_lip)
	var lip_ochre: CylinderMesh = _cyl_mesh(0.77, 0.72, 0.11, 14, mat_ochre_b)
	var cliff_cyl: CylinderMesh = _cyl_mesh(0.70, 0.74, 0.64, 12, mat_terracotta_cliff)
	var rock_cyl: CylinderMesh = _cyl_mesh(0.69, 0.73, 0.72, 12, mat_slate_base)
	var beach_cyl: CylinderMesh = _cyl_mesh(0.82, 0.94, 0.26, 14, mat_amber_beach)
	var shelf_cyl: CylinderMesh = _cyl_mesh(0.95, 1.08, 0.18, 14, mat_amber_shelf)

	var pb_gold: SphereMesh = _sph_mesh(0.11, 8, 4, mat_pebble_gold)
	var pb_slate: SphereMesh = _sph_mesh(0.088, 8, 4, mat_pebble_slate)

	for cell_var: Variant in land_set.keys():
		var c: Vector2i = cell_var as Vector2i
		var is_road: bool = road_set.has(c)
		var is_edge: bool = false
		var out_vec: Vector2 = Vector2.ZERO
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not land_set.has(c + dir):
				is_edge = true
				out_vec += Vector2(float(dir.x), float(dir.y))

		var h: int = posmod(c.x * 7 + c.y * 13 + c.x * c.y * 3, 5)
		var eps: float = float(posmod(c.x * 3 + c.y * 5, 5)) * 0.0012
		var use_sage: bool = is_edge and (posmod(c.x * 3 + c.y * 7, 3) != 0)
		var top_mi: MeshInstance3D = MeshInstance3D.new()
		top_mi.name = "MineTile_%d_%d" % [c.x, c.y]
		if is_road:
			top_mi.mesh = box_road
			top_mi.position = Vector3(float(c.x), -0.14, float(c.y))
		elif is_edge:
			top_mi.mesh = round_sage if use_sage else round_ochre
			top_mi.position = Vector3(float(c.x), -0.143 - eps, float(c.y))
			top_mi.rotation.y = float(h) * 0.45
		else:
			top_mi.mesh = box_c if h == 0 else (box_a if h <= 2 else box_b)
			top_mi.position = Vector3(float(c.x), -0.14, float(c.y))
		terrain_root.add_child(top_mi)

		if is_edge:
			if not is_road:
				var rim_mi: MeshInstance3D = MeshInstance3D.new()
				rim_mi.mesh = lip_sage if use_sage else lip_ochre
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
				p1.mesh = pb_gold
				p1.position = Vector3(float(c.x) + out_n.x * 0.74 + tan_n.x * 0.16, -1.03, float(c.y) + out_n.y * 0.74 + tan_n.y * 0.16)
				p1.scale = Vector3(1.25, 0.52, 0.95)
				p1.rotation.y = float(h) * 1.1
				terrain_root.add_child(p1)

				var p2: MeshInstance3D = MeshInstance3D.new()
				p2.mesh = pb_slate
				p2.position = Vector3(float(c.x) + out_n.x * 0.82 - tan_n.x * 0.18, -1.07, float(c.y) + out_n.y * 0.82 - tan_n.y * 0.18)
				p2.scale = Vector3(1.18, 0.50, 0.90)
				p2.rotation.y = float(h) * 1.7
				terrain_root.add_child(p2)

	# Solid rounded dark-slate quarry foundation under-core
	_add_cyl(terrain_root, "QuarryUnderCore", 5.2, 5.55, 1.25, 16, Vector3(0.0, -0.88, 0.0), mat_slate_base)


static func build_mine_road(built_root: Node3D, road_cells: Array[Vector2i], road_set: Dictionary,
		mat_timber: StandardMaterial3D, mat_gold_soft: StandardMaterial3D) -> void:
	var road_root: Node3D = Node3D.new()
	road_root.name = "QuarryTrackRoad"
	built_root.add_child(road_root)

	# Warm dark-umber gravel mortar bed (top at y = -0.024) + warm cream-slate quarry cobbles (top y = 0.0)
	var mat_gravel: StandardMaterial3D = _matte(Color(0.45, 0.37, 0.30, 1.0), 0.94)
	var mat_cob_a: StandardMaterial3D = _matte(Color(0.84, 0.78, 0.68, 1.0), 0.88)
	var mat_cob_b: StandardMaterial3D = _matte(Color(0.75, 0.71, 0.65, 1.0), 0.89)
	var mat_cob_c: StandardMaterial3D = _matte(Color(0.88, 0.81, 0.69, 1.0), 0.88)
	var mat_curb: StandardMaterial3D = _matte(Color(0.56, 0.47, 0.40, 1.0), 0.90)
	var mat_rail: StandardMaterial3D = StandardMaterial3D.new()
	mat_rail.albedo_color = Color(0.52, 0.45, 0.38, 1.0)
	mat_rail.metallic = 0.42
	mat_rail.roughness = 0.48

	var grout_mesh: BoxMesh = _box_mesh(Vector3(0.98, 0.056, 0.98), mat_gravel)
	var stone_a: CylinderMesh = _cyl_mesh(0.195, 0.228, 0.032, 10, mat_cob_a)
	var stone_b: CylinderMesh = _cyl_mesh(0.188, 0.220, 0.032, 10, mat_cob_b)
	var stone_c: CylinderMesh = _cyl_mesh(0.182, 0.214, 0.032, 10, mat_cob_c)
	var edge_cobble: CylinderMesh = _cyl_mesh(0.060, 0.078, 0.042, 8, mat_curb)

	# Flush recessed miniature wooden mine-rail sleepers & bronze rail strips (top at y = -0.002)
	var tie_ns: BoxMesh = _box_mesh(Vector3(0.54, 0.012, 0.085), mat_timber)
	var tie_ew: BoxMesh = _box_mesh(Vector3(0.085, 0.012, 0.54), mat_timber)
	var rail_ns: BoxMesh = _box_mesh(Vector3(0.036, 0.014, 0.96), mat_rail)
	var rail_ew: BoxMesh = _box_mesh(Vector3(0.96, 0.014, 0.036), mat_rail)

	var cobbles: Array[CylinderMesh] = [stone_a, stone_b, stone_c]
	var offsets: Array[Vector2] = [
		Vector2(-0.225, -0.225),
		Vector2(0.225, -0.215),
		Vector2(-0.215, 0.225),
		Vector2(0.225, 0.220),
	]
	var edge_t: PackedFloat32Array = PackedFloat32Array([-0.31, 0.0, 0.31])
	var tie_t: PackedFloat32Array = PackedFloat32Array([-0.32, 0.0, 0.32])

	for i: int in range(road_cells.size()):
		var c: Vector2i = road_cells[i]
		var cx: float = float(c.x)
		var cz: float = float(c.y)

		var grout_mi: MeshInstance3D = MeshInstance3D.new()
		grout_mi.mesh = grout_mesh
		grout_mi.position = Vector3(cx, -0.052, cz)
		road_root.add_child(grout_mi)

		for s: int in range(4):
			var h_idx: int = posmod(i * 5 + s * 3 + c.x * 7 + c.y * 11, 9)
			var st_mi: MeshInstance3D = MeshInstance3D.new()
			st_mi.mesh = cobbles[h_idx % 3]
			var off: Vector2 = offsets[s]
			st_mi.position = Vector3(cx + off.x + sin(float(i * 13 + s * 7)) * 0.016, -0.016, cz + off.y + cos(float(i * 17 + s * 5)) * 0.016)
			st_mi.scale = Vector3(1.06, 1.0, 1.04)
			st_mi.rotation.y = sin(float(h_idx) * 1.9) * 0.14
			road_root.add_child(st_mi)

		var has_n: bool = road_set.has(c + Vector2i(0, -1))
		var has_s: bool = road_set.has(c + Vector2i(0, 1))
		var has_w: bool = road_set.has(c + Vector2i(-1, 0))
		var has_e: bool = road_set.has(c + Vector2i(1, 0))

		# Flush decorative mine rails on straight track segments
		var is_ns_straight: bool = (has_n or has_s) and not (has_w or has_e)
		var is_ew_straight: bool = (has_w or has_e) and not (has_n or has_s)
		if is_ns_straight:
			for tk: int in range(tie_t.size()):
				var tm: MeshInstance3D = MeshInstance3D.new()
				tm.mesh = tie_ns
				tm.position = Vector3(cx, -0.006, cz + tie_t[tk])
				road_root.add_child(tm)
			for side: float in [-0.19, 0.19]:
				var rm: MeshInstance3D = MeshInstance3D.new()
				rm.mesh = rail_ns
				rm.position = Vector3(cx + side, -0.002, cz)
				road_root.add_child(rm)
		elif is_ew_straight:
			for tk: int in range(tie_t.size()):
				var tm: MeshInstance3D = MeshInstance3D.new()
				tm.mesh = tie_ew
				tm.position = Vector3(cx + tie_t[tk], -0.006, cz)
				road_root.add_child(tm)
			for side: float in [-0.19, 0.19]:
				var rm: MeshInstance3D = MeshInstance3D.new()
				rm.mesh = rail_ew
				rm.position = Vector3(cx, -0.002, cz + side)
				road_root.add_child(rm)

		# Rounded stone border cobbles along exposed sides
		if not has_n:
			for k: int in range(edge_t.size()):
				var cn: MeshInstance3D = MeshInstance3D.new()
				cn.mesh = edge_cobble
				cn.position = Vector3(cx + edge_t[k], -0.008, cz - 0.455)
				cn.scale = Vector3(1.85, 1.0, 0.85)
				road_root.add_child(cn)
		if not has_s:
			for k: int in range(edge_t.size()):
				var cs: MeshInstance3D = MeshInstance3D.new()
				cs.mesh = edge_cobble
				cs.position = Vector3(cx + edge_t[k], -0.008, cz + 0.455)
				cs.scale = Vector3(1.85, 1.0, 0.85)
				road_root.add_child(cs)
		if not has_w:
			for k: int in range(edge_t.size()):
				var cw: MeshInstance3D = MeshInstance3D.new()
				cw.mesh = edge_cobble
				cw.position = Vector3(cx - 0.455, -0.008, cz + edge_t[k])
				cw.scale = Vector3(0.85, 1.0, 1.85)
				road_root.add_child(cw)
		if not has_e:
			for k: int in range(edge_t.size()):
				var ce: MeshInstance3D = MeshInstance3D.new()
				ce.mesh = edge_cobble
				ce.position = Vector3(cx + 0.455, -0.008, cz + edge_t[k])
				ce.scale = Vector3(0.85, 1.0, 1.85)
				road_root.add_child(ce)

	# Flush brass-and-timber Minecart Junction Turntable Medallion at the dual-lane merge (0, 0, 0)
	if road_set.has(Vector2i(0, 0)):
		var hub: Node3D = Node3D.new()
		hub.name = "ConfluenceTurntable"
		hub.position = Vector3(0.0, 0.0, 0.0)
		road_root.add_child(hub)
		_add_cyl(hub, "HubWoodDisc", 0.36, 0.38, 0.014, 16, Vector3(0.0, -0.003, 0.0), mat_timber)
		_add_torus(hub, "HubBrassRing", 0.33, 0.38, Vector3(0.0, 0.003, 0.0), Vector3(1.0, 0.25, 1.0), mat_gold_soft)
		_add_box(hub, "HubCrossX", Vector3(0.64, 0.012, 0.055), Vector3(0.0, 0.001, 0.0), mat_rail)
		_add_box(hub, "HubCrossZ", Vector3(0.055, 0.012, 0.64), Vector3(0.0, 0.001, 0.0), mat_rail)
		_add_cyl(hub, "HubPivotCap", 0.09, 0.11, 0.016, 12, Vector3(0.0, 0.004, 0.0), mat_gold_soft)


static func build_mine_portal(parent_node: Node3D, node_name: String, lane: Array[Vector3],
		mat_stone_mid: StandardMaterial3D, mat_timber: StandardMaterial3D,
		mat_timber_dark: StandardMaterial3D, mat_gold: StandardMaterial3D,
		mat_pad_dish: StandardMaterial3D, mat_portal_veil: StandardMaterial3D,
		mat_lantern_glow: StandardMaterial3D, add_night_light_cb: Callable) -> Node3D:
	if lane.is_empty():
		return null
	var spawn_pos: Vector3 = Vector3(lane[0].x, 0.0, lane[0].z)
	var fwd_dir: Vector3 = Vector3.RIGHT
	if lane.size() >= 2:
		var raw_dir: Vector3 = Vector3(lane[1].x - lane[0].x, 0.0, lane[1].z - lane[0].z)
		if raw_dir.length_squared() > 0.001:
			fwd_dir = raw_dir.normalized()
	var right_dir: Vector3 = Vector3.UP.cross(fwd_dir).normalized()

	var gate: Node3D = Node3D.new()
	gate.name = node_name
	gate.transform = Transform3D(Basis(right_dir, Vector3.UP, fwd_dir), spawn_pos)
	parent_node.add_child(gate)

	# Cozy minehead timber-arch tunnel entrance (strictly behind rear lip z = -0.40)
	_add_cyl(gate, "MineSpawnPad", 0.34, 0.37, 0.018, 16, Vector3(0.0, 0.006, 0.0), mat_pad_dish)
	_add_torus(gate, "MineSpawnRing", 0.28, 0.32, Vector3(0.0, 0.012, 0.0), Vector3(1.0, 0.35, 1.0), mat_gold)

	for side: float in [-1.0, 1.0]:
		var tag: String = "L" if side < 0.0 else "R"
		var sx: float = side * 0.43
		_add_box(gate, "TimberFoot_%s" % tag, Vector3(0.20, 0.18, 0.22), Vector3(sx, 0.09, -0.39), mat_stone_mid)
		_add_box(gate, "TimberPost_%s" % tag, Vector3(0.14, 1.06, 0.16), Vector3(sx, 0.70, -0.39), mat_timber)
		_add_box(gate, "Brace_%s" % tag, Vector3(0.09, 0.28, 0.10), Vector3(sx - side * 0.11, 1.12, -0.39),
			mat_timber_dark, Vector3(0.0, 0.0, side * deg_to_rad(42.0)))

	# Heavy timber minehead lintel beam, iron collar bands & hanging glowing miner's lamp
	_add_box(gate, "MineBeamMain", Vector3(1.18, 0.16, 0.24), Vector3(0.0, 1.30, -0.39), mat_timber_dark)
	_add_box(gate, "MineBeamCap", Vector3(1.00, 0.10, 0.18), Vector3(0.0, 1.42, -0.39), mat_stone_mid)
	_add_box(gate, "MineGoldCrest", Vector3(0.12, 0.12, 0.12), Vector3(0.0, 1.54, -0.39), mat_gold, Vector3(0.0, 0.0, deg_to_rad(45.0)))
	_add_sph(gate, "MineHangingLamp", 0.072, Vector3(0.0, 1.13, -0.26), mat_lantern_glow)

	var veil_mesh: BoxMesh = _box_mesh(Vector3(0.68, 1.10, 0.035), mat_portal_veil)
	var veil_mi: MeshInstance3D = MeshInstance3D.new()
	veil_mi.name = "PortalVeil"
	veil_mi.mesh = veil_mesh
	veil_mi.position = Vector3(0.0, 0.63, -0.43)
	gate.add_child(veil_mi)

	add_night_light_cb.call(gate, Vector3(0.0, 1.15, -0.18), Color(1.0, 0.74, 0.34), 1.65, 4.2)
	return veil_mi


static func build_mine_props_and_flora(built_root: Node3D, land_set: Dictionary,
		road_set: Dictionary, pad_set: Dictionary,
		mat_timber: StandardMaterial3D, mat_timber_dark: StandardMaterial3D,
		mat_stone_mid: StandardMaterial3D, mat_gold: StandardMaterial3D,
		mat_gold_soft: StandardMaterial3D, mat_lantern_glow: StandardMaterial3D,
		mat_shadow_disc: StandardMaterial3D, add_night_light_cb: Callable) -> Array[Vector3]:
	var props_root: Node3D = Node3D.new()
	props_root.name = "QuarryProps"
	built_root.add_child(props_root)
	var blockers: Array[Vector3] = []

	var mat_iron: StandardMaterial3D = _matte(Color(0.24, 0.27, 0.32, 1.0), 0.62)
	var mat_rock_warm: StandardMaterial3D = _matte(Color(0.47, 0.40, 0.37, 1.0), 0.90)
	var mat_ore_gold: StandardMaterial3D = _emissive(Color(1.0, 0.78, 0.24, 1.0), Color(0.95, 0.62, 0.14, 1.0), 0.42, 0.34)
	var mat_ore_ruby: StandardMaterial3D = _emissive(Color(0.96, 0.36, 0.26, 1.0), Color(0.92, 0.28, 0.16, 1.0), 0.48, 0.30)
	var mat_ore_cyan: StandardMaterial3D = _emissive(Color(0.22, 0.84, 0.96, 1.0), Color(0.16, 0.74, 0.96, 1.0), 0.52, 0.28)
	var mat_pine_a: StandardMaterial3D = _matte(Color(0.24, 0.48, 0.29, 1.0), 0.88)
	var mat_pine_b: StandardMaterial3D = _matte(Color(0.36, 0.58, 0.32, 1.0), 0.86)
	var mat_bush_gold: StandardMaterial3D = _matte(Color(0.76, 0.64, 0.28, 1.0), 0.86)
	var mat_flower_cream: StandardMaterial3D = _matte(Color(0.98, 0.95, 0.84, 1.0), 0.82)

	var reserved: Dictionary = {
		Vector2i(4, 3): true, Vector2i(4, 4): true, Vector2i(3, 4): true,
		Vector2i(5, 4): true, Vector2i(4, 5): true,
	}

	# 1. Two adorable miniature ore minecarts on short decorative sidings
	var cart_spots: Array[Array] = [
		[Vector2i(-4, 2), deg_to_rad(24.0), mat_ore_gold, mat_ore_ruby],
		[Vector2i(3, -4), deg_to_rad(-32.0), mat_ore_cyan, mat_ore_gold],
	]
	for i: int in range(cart_spots.size()):
		var cell: Vector2i = cart_spots[i][0] as Vector2i
		if not land_set.has(cell) or road_set.has(cell) or pad_set.has(cell):
			continue
		var yaw: float = float(cart_spots[i][1])
		var ore_m1: StandardMaterial3D = cart_spots[i][2] as StandardMaterial3D
		var ore_m2: StandardMaterial3D = cart_spots[i][3] as StandardMaterial3D
		var cart: Node3D = Node3D.new()
		cart.name = "OreMinecart%d" % i
		cart.position = Vector3(float(cell.x), 0.0, float(cell.y))
		cart.rotation.y = yaw
		props_root.add_child(cart)
		blockers.append(Vector3(cart.position.x, cart.position.z, 0.42))

		_add_cyl(cart, "Shadow", 0.34, 0.34, 0.008, 12, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		# Short decorative siding sleepers & rails
		for tz: float in [-0.28, 0.0, 0.28]:
			_add_box(cart, "Tie", Vector3(0.46, 0.022, 0.075), Vector3(0.0, 0.011, tz), mat_timber_dark)
		for rx: float in [-0.16, 0.16]:
			_add_box(cart, "Rail", Vector3(0.032, 0.025, 0.72), Vector3(rx, 0.025, 0.0), mat_iron)
		# Cute plump wooden ore cart tub & iron wheels
		for wx: float in [-0.16, 0.16]:
			for wz: float in [-0.15, 0.15]:
				_add_cyl(cart, "Wheel", 0.068, 0.068, 0.04, 10, Vector3(wx, 0.095, wz), mat_iron, Vector3(0.0, 0.0, PI * 0.5))
		_add_box(cart, "CartBody", Vector3(0.36, 0.20, 0.44), Vector3(0.0, 0.22, 0.0), mat_timber)
		_add_box(cart, "CartRim", Vector3(0.40, 0.045, 0.48), Vector3(0.0, 0.32, 0.0), mat_iron)
		_add_box(cart, "CartStrap", Vector3(0.38, 0.18, 0.05), Vector3(0.0, 0.22, 0.0), mat_gold_soft)
		# Brimming glowing faceted ore gems inside cart
		_add_box(cart, "OreChunkA", Vector3(0.14, 0.14, 0.14), Vector3(-0.05, 0.36, -0.06), ore_m1, Vector3(0.4, 0.6, 0.3))
		_add_box(cart, "OreChunkB", Vector3(0.12, 0.16, 0.12), Vector3(0.07, 0.37, 0.06), ore_m2, Vector3(-0.3, 0.9, 0.4))
		_add_box(cart, "OreChunkC", Vector3(0.10, 0.11, 0.10), Vector3(-0.04, 0.34, 0.11), ore_m1, Vector3(0.2, 0.3, -0.5))

	# 2. Glowing crystal & gold-ore quarry rock outcrops tucked along outer quarry edges
	var ore_cells: Array[Vector2i] = [
		Vector2i(-4, -3), Vector2i(-4, 3), Vector2i(-2, 4),
		Vector2i(2, -4), Vector2i(5, 0), Vector2i(4, 2),
		Vector2i(-5, -1), Vector2i(2, 5),
	]
	for i: int in range(ore_cells.size()):
		var c: Vector2i = ore_cells[i]
		if not land_set.has(c) or road_set.has(c) or pad_set.has(c) or reserved.has(c):
			continue
		var outcrop: Node3D = Node3D.new()
		outcrop.name = "OreOutcrop%d" % i
		outcrop.position = Vector3(float(c.x) + sin(float(i) * 2.1) * 0.12, 0.0, float(c.y) + cos(float(i) * 1.7) * 0.12)
		outcrop.rotation.y = float(i) * 1.2
		props_root.add_child(outcrop)
		blockers.append(Vector3(outcrop.position.x, outcrop.position.z, 0.34))

		_add_cyl(outcrop, "Shadow", 0.28, 0.28, 0.008, 12, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		var boulder: MeshInstance3D = _add_sph(outcrop, "QuarryBoulder", 0.24, Vector3(0.0, 0.13, 0.0), mat_rock_warm)
		boulder.scale = Vector3(1.18, 0.72, 1.04)
		var b2: MeshInstance3D = _add_sph(outcrop, "QuarryBoulderSub", 0.15, Vector3(0.18, 0.08, 0.10), mat_stone_mid)
		b2.scale = Vector3(1.15, 0.68, 0.95)
		var gem_mat: StandardMaterial3D = mat_ore_gold if (i % 3 == 0) else (mat_ore_ruby if (i % 3 == 1) else mat_ore_cyan)
		_add_cyl(outcrop, "CrystalMain", 0.015, 0.085, 0.34, 6, Vector3(-0.04, 0.28, -0.02), gem_mat, Vector3(0.16, 0.2, -0.22))
		_add_cyl(outcrop, "CrystalSide", 0.012, 0.062, 0.24, 6, Vector3(0.10, 0.21, -0.06), gem_mat, Vector3(-0.22, 0.4, 0.28))

	# 3. Cozy warm hanging brass miner's lanterns along key bends (with night OmniLight3D)
	var lantern_spots: Array[Vector3] = [
		Vector3(-2.65, 0.0, -1.35),
		Vector3(-0.65, 0.0, -3.35),
		Vector3(-0.65, 0.0, 0.65),
		Vector3(1.35, 0.0, 0.65),
		Vector3(2.65, 0.0, 1.65),
		Vector3(2.65, 0.0, -1.65),
		Vector3(-3.35, 0.0, 1.35),
	]
	var lamp_idx: int = 0
	for lp: Vector3 in lantern_spots:
		var cell: Vector2i = Vector2i(roundi(lp.x), roundi(lp.z))
		if not land_set.has(cell) or road_set.has(cell) or pad_set.has(cell) or reserved.has(cell):
			continue
		var lamp: Node3D = Node3D.new()
		lamp.name = "MineLantern%d" % lamp_idx
		lamp.position = lp
		lamp.rotation.y = float(lamp_idx) * 1.1
		props_root.add_child(lamp)

		_add_cyl(lamp, "Shadow", 0.13, 0.13, 0.006, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_sph(lamp, "BaseStone", 0.085, Vector3(0.0, 0.036, 0.0), mat_rock_warm)
		_add_cyl(lamp, "Post", 0.026, 0.038, 0.60, 7, Vector3(0.0, 0.33, 0.0), mat_timber_dark, Vector3(0.0, 0.0, deg_to_rad(-3.5)))
		_add_cyl(lamp, "Arm", 0.018, 0.022, 0.18, 6, Vector3(0.065, 0.61, 0.0), mat_timber, Vector3(0.0, 0.0, deg_to_rad(78.0)))
		_add_cyl(lamp, "CageTop", 0.03, 0.095, 0.055, 8, Vector3(0.13, 0.565, 0.0), mat_gold_soft)
		_add_cyl(lamp, "GlowCore", 0.064, 0.064, 0.11, 8, Vector3(0.13, 0.495, 0.0), mat_lantern_glow)
		_add_cyl(lamp, "CageBot", 0.075, 0.05, 0.032, 8, Vector3(0.13, 0.43, 0.0), mat_gold_soft)
		add_night_light_cb.call(lamp, Vector3(0.13, 0.50, 0.0), Color(1.0, 0.68, 0.24), 1.95, 4.5)
		blockers.append(Vector3(lp.x, lp.z, 0.16))
		lamp_idx += 1

	# 4. Soft quarry scrub pines, golden-sage bush clusters & tiny wildflowers around the outer rim
	var tree_cells: Array[Vector2i] = [
		Vector2i(-5, -3), Vector2i(-3, -5), Vector2i(1, -5), Vector2i(3, -5),
		Vector2i(-5, 1), Vector2i(-4, 4), Vector2i(0, 5), Vector2i(5, -2),
		Vector2i(5, 2), Vector2i(3, 5),
	]
	var tid: int = 0
	for tc: Vector2i in tree_cells:
		if not land_set.has(tc) or road_set.has(tc) or pad_set.has(tc) or reserved.has(tc):
			continue
		var tree: Node3D = Node3D.new()
		tree.name = "QuarryTree%d" % tid
		tree.position = Vector3(float(tc.x) + sin(float(tid) * 2.3) * 0.12, 0.0, float(tc.y) + cos(float(tid) * 1.9) * 0.12)
		tree.rotation.y = float(tid) * 1.2
		props_root.add_child(tree)
		blockers.append(Vector3(tree.position.x, tree.position.z, 0.32))

		_add_cyl(tree, "Shadow", 0.24, 0.24, 0.008, 12, Vector3(0.0, 0.006, 0.0), mat_shadow_disc)
		if tid % 2 == 0:
			_add_cyl(tree, "Trunk", 0.05, 0.072, 0.28, 7, Vector3(0.0, 0.13, 0.0), mat_timber_dark)
			_add_cyl(tree, "TierLow", 0.08, 0.27, 0.29, 9, Vector3(0.0, 0.35, 0.0), mat_pine_a)
			_add_cyl(tree, "TierTop", 0.05, 0.20, 0.25, 9, Vector3(0.01, 0.54, 0.0), mat_pine_b)
			_add_sph(tree, "Bobble", 0.075, Vector3(0.02, 0.69, 0.0), mat_bush_gold)
		else:
			_add_cyl(tree, "Trunk", 0.048, 0.068, 0.26, 7, Vector3(0.0, 0.12, 0.0), mat_timber)
			_add_sph(tree, "PuffMain", 0.205, Vector3(0.0, 0.40, 0.0), mat_pine_b)
			_add_sph(tree, "PuffSide", 0.145, Vector3(0.13, 0.32, 0.07), mat_bush_gold)
			_add_sph(tree, "PuffBack", 0.125, Vector3(-0.11, 0.35, -0.08), mat_pine_a)
		tid += 1

	# Cozy shrub & wildflower accents tucked along outer rim (keeping quarry interior free for farms)
	var shrub_cells: Array[Vector2i] = [
		Vector2i(-5, -2), Vector2i(-5, 0), Vector2i(-5, 2), Vector2i(-2, -5),
		Vector2i(2, -5), Vector2i(4, -4), Vector2i(5, -1),
		Vector2i(5, 1), Vector2i(5, 3), Vector2i(-1, 5), Vector2i(1, 5),
	]
	for i: int in range(shrub_cells.size()):
		var sc: Vector2i = shrub_cells[i]
		if not land_set.has(sc) or road_set.has(sc) or pad_set.has(sc) or reserved.has(sc):
			continue
		var tuft: Node3D = Node3D.new()
		tuft.name = "QuarryShrub%d" % i
		tuft.position = Vector3(float(sc.x) + sin(float(i) * 2.9) * 0.20, 0.0, float(sc.y) + cos(float(i) * 2.3) * 0.20)
		props_root.add_child(tuft)
		blockers.append(Vector3(tuft.position.x, tuft.position.z, 0.24))
		_add_sph(tuft, "BushA", 0.105, Vector3(0.0, 0.065, 0.0), mat_pine_b if (i % 2 == 0) else mat_bush_gold)
		_add_sph(tuft, "BushB", 0.078, Vector3(0.09, 0.048, 0.05), mat_pine_a)
		if i % 2 == 0:
			_add_sph(tuft, "Blossom", 0.030, Vector3(-0.06, 0.11, 0.04), mat_flower_cream)
			_add_sph(tuft, "BlossomGold", 0.028, Vector3(0.08, 0.10, -0.04), mat_gold)

	# Smooth coastal boulders out in the shallow mineral bay
	var shore_rocks: Array[Vector3] = [
		Vector3(-5.9, -1.25, -2.8),
		Vector3(5.8, -1.26, -1.6),
		Vector3(-5.2, -1.26, 4.9),
		Vector3(5.6, -1.25, 4.6),
		Vector3(1.2, -1.26, -5.9),
	]
	for i: int in range(shore_rocks.size()):
		var rp: Vector3 = shore_rocks[i]
		var ra: MeshInstance3D = _add_sph(props_root, "BayRock%d" % i, 0.36, rp + Vector3(0.0, -0.02, 0.0), mat_rock_warm)
		ra.scale = Vector3(1.18, 0.72, 1.02)
		ra.rotation.y = float(i) * 0.9
		var rb: MeshInstance3D = _add_sph(props_root, "BayRockSub%d" % i, 0.20, rp + Vector3(0.30, -0.07, 0.18), mat_stone_mid)
		rb.scale = Vector3(1.22, 0.58, 0.95)
	return blockers


## Builds detached Lv.1..3 Lava Mortar (`&"mortar"`).
## Origin at foot (y = 0), radius <= 0.44, barrel pitched upward facing -Z,
## preserves `BarrelPivot`, `Trunnion*`, `EmitterCrystal` (retracting molten sphere at (0, 0.91, -0.30)),
## and `MuzzlePoint` at `MORTAR_MUZZLE_LOCAL`.
static func build_mortar_model(lv: int, mat_stone_light: StandardMaterial3D,
		mat_terracotta: StandardMaterial3D, _mat_gold: StandardMaterial3D,
		_mat_gold_soft: StandardMaterial3D, mat_shadow_disc: StandardMaterial3D) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "LavaMortarLv%d" % lv

	var mat_basalt: StandardMaterial3D = _matte(Color(0.22, 0.20, 0.24, 1.0), 0.74)
	var mat_iron: StandardMaterial3D = StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.19, 0.20, 0.24, 1.0)
	mat_iron.metallic = 0.56
	mat_iron.roughness = 0.40
	var mat_iron_trim: StandardMaterial3D = StandardMaterial3D.new()
	mat_iron_trim.albedo_color = Color(0.28, 0.26, 0.28, 1.0)
	mat_iron_trim.metallic = 0.22
	mat_iron_trim.roughness = 0.62
	var mat_turntable: StandardMaterial3D = StandardMaterial3D.new()
	mat_turntable.albedo_color = Color(0.21, 0.20, 0.23, 1.0)
	mat_turntable.metallic = 0.14
	mat_turntable.roughness = 0.72
	var mat_lip_steel: StandardMaterial3D = StandardMaterial3D.new()
	mat_lip_steel.albedo_color = Color(0.23, 0.22, 0.25, 1.0)
	mat_lip_steel.metallic = 0.62
	mat_lip_steel.roughness = 0.32
	var mat_bronze: StandardMaterial3D = StandardMaterial3D.new()
	mat_bronze.albedo_color = Color(0.68, 0.44, 0.19, 1.0)
	mat_bronze.metallic = 0.56
	mat_bronze.roughness = 0.36
	var mat_forge_gold: StandardMaterial3D = StandardMaterial3D.new()
	mat_forge_gold.albedo_color = Color(0.84, 0.57, 0.17, 1.0) if lv == 2 else Color(0.89, 0.63, 0.18, 1.0)
	mat_forge_gold.metallic = 0.68
	mat_forge_gold.roughness = 0.29
	var mat_ring_accent: StandardMaterial3D = mat_bronze if lv == 1 else mat_forge_gold
	var mat_ember_deep: StandardMaterial3D = _emissive(Color(0.76, 0.18, 0.04, 1.0), Color(0.86, 0.20, 0.03, 1.0), 0.90, 0.30)
	var mat_lava_vent: StandardMaterial3D = _emissive(Color(0.92, 0.34, 0.06, 1.0), Color(0.98, 0.32, 0.04, 1.0), 0.96, 0.24)
	var mat_molten_shader := ShaderMaterial.new()
	mat_molten_shader.shader = preload("res://scenes/main/molten_core.gdshader")

	var base_r: float = 0.37 if lv == 1 else (0.40 if lv == 2 else 0.43)
	_add_cyl(root, "GroundShadow", base_r + 0.02, base_r + 0.02, 0.006, 14, Vector3(0.0, 0.004, 0.0), mat_shadow_disc)

	# Heavy octagonal volcanic bastion pedestal (y = 0 .. 0.32) with forged iron foot & antique brass gear trim
	var plinth_mat: StandardMaterial3D = mat_stone_light if lv == 1 else (mat_terracotta if lv == 2 else mat_basalt)
	_add_cyl(root, "BaseFootRing", base_r - 0.005, base_r, 0.042, 8, Vector3(0.0, 0.021, 0.0), mat_iron, Vector3(0.0, PI / 8.0, 0.0))
	_add_cyl(root, "MortarBase", base_r - 0.032, base_r - 0.008, 0.13, 8, Vector3(0.0, 0.105, 0.0), plinth_mat, Vector3(0.0, PI / 8.0, 0.0))
	_add_cyl(root, "MortarDeck", base_r - 0.052, base_r - 0.022, 0.15, 8, Vector3(0.0, 0.245, 0.0), mat_basalt, Vector3(0.0, PI / 8.0, 0.0))
	_add_torus(root, "BaseGearRing", base_r - 0.078, base_r - 0.030, Vector3(0.0, 0.312, 0.0), Vector3(1.0, 0.44, 1.0), mat_ring_accent)
	# Forged outer rim rivet lugs on cardinal faces (strictly outside & below rotating Trunnion sweep!)
	for r_idx: int in range(4):
		var ra: float = float(r_idx) * (PI * 0.5)
		var rr: float = base_r - 0.036
		_add_box(root, "DeckStud%d" % r_idx, Vector3(0.048, 0.042, 0.044),
			Vector3(sin(ra) * rr, 0.296, cos(ra) * rr), mat_iron_trim, Vector3(0.0, ra, 0.0))

	# Rotating turret turntable + trunnion cradle (ALL prefixed "Trunnion" so TowerMotion rotates them cleanly!)
	var cheek_x: float = 0.205 if lv == 1 else (0.228 if lv == 2 else 0.246)
	_add_cyl(root, "TrunnionTurntable", cheek_x + 0.048, cheek_x + 0.058, 0.026, 14, Vector3(0.0, 0.328, 0.0), mat_turntable)
	for side: float in [-1.0, 1.0]:
		var tag: String = "L" if side < 0.0 else "R"
		_add_box(root, "TrunnionFoot_%s" % tag, Vector3(0.088, 0.048, 0.205),
			Vector3(side * cheek_x, 0.352, 0.02), mat_iron_trim)
		_add_box(root, "TrunnionCheek_%s" % tag, Vector3(0.068, 0.255, 0.190),
			Vector3(side * cheek_x, 0.478, 0.02), mat_terracotta if lv >= 2 else mat_basalt)
		_add_box(root, "TrunnionCap_%s" % tag, Vector3(0.080, 0.038, 0.155),
			Vector3(side * cheek_x, 0.610, 0.02), mat_iron_trim)
		_add_cyl(root, "TrunnionCollar_%s" % tag, 0.064, 0.064, 0.030, 10,
			Vector3(side * (cheek_x + 0.028), 0.56, 0.02), mat_iron, Vector3(0.0, 0.0, PI * 0.5))
		_add_cyl(root, "TrunnionBolt_%s" % tag, 0.044, 0.044, 0.084, 10,
			Vector3(side * (cheek_x + 0.032), 0.56, 0.02), mat_ring_accent, Vector3(0.0, 0.0, PI * 0.5))

	# Hollow thick-walled forged mortar barrel pitched 44 deg upward facing -Z (pivot at (0, 0.56, 0.04))
	var barrel_pivot: Node3D = Node3D.new()
	barrel_pivot.name = "BarrelPivot"
	barrel_pivot.position = Vector3(0.0, 0.56, 0.04)
	barrel_pivot.rotation.x = deg_to_rad(-44.0)
	root.add_child(barrel_pivot)

	var b_rad: float = 0.165 if lv == 1 else (0.184 if lv == 2 else 0.198)
	_add_sph(barrel_pivot, "BreechDome", b_rad * 1.01, Vector3(0.0, -0.075, 0.0), mat_iron)
	_add_sph(barrel_pivot, "BreechPommel", b_rad * 0.34, Vector3(0.0, -0.075 - b_rad * 1.01, 0.0), mat_ring_accent)
	# Real hollow thick-walled barrel with charred soot-black to dark-crimson interior cavity!
	var barrel_mi: MeshInstance3D = MeshInstance3D.new()
	barrel_mi.name = "BarrelTube"
	barrel_mi.mesh = _mortar_barrel_mesh(lv, b_rad, mat_iron)
	barrel_pivot.add_child(barrel_mi)
	# Thick outer forged bronze/gold muzzle collar & beveled steel inner rim (leaving hollow bore 100% open!)
	_add_torus(barrel_pivot, "MuzzleLipRing", b_rad * 0.96, b_rad * 1.19, Vector3(0.0, 0.482, 0.0), Vector3(1.0, 0.66, 1.0), mat_ring_accent)
	_add_torus(barrel_pivot, "MuzzleInnerTrim", b_rad * 0.78, b_rad * 0.97, Vector3(0.0, 0.497, 0.0), Vector3(1.0, 0.34, 1.0), mat_lip_steel)
	_add_torus(barrel_pivot, "WaistBand", b_rad * 0.95, b_rad * 1.13, Vector3(0.0, 0.175, 0.0), Vector3(1.0, 0.54, 1.0), mat_ring_accent)
	# Deep recessed ember hearth ring inside the hollow bore bottom (y = 0.245, never blocks muzzle opening!)
	_add_cyl(barrel_pivot, "LavaBore", b_rad * 0.64, b_rad * 0.60, 0.04, 10, Vector3(0.0, 0.245, 0.0), mat_ember_deep)

	if lv >= 2:
		# Burnished iron-framed furnace heat vents along barrel sides & glowing ammo shells on rear base
		for side: float in [-1.0, 1.0]:
			var sx: float = side * (b_rad + 0.014)
			_add_box(barrel_pivot, "HeatVentFrame_%d" % int(side), Vector3(0.036, 0.250, 0.086),
				Vector3(sx, 0.24, 0.0), mat_iron_trim)
			_add_box(barrel_pivot, "HeatVent_%d" % int(side), Vector3(0.042, 0.198, 0.048),
				Vector3(sx + side * 0.004, 0.24, 0.0), mat_lava_vent)
		_add_sph(root, "AmmoShellA", 0.078, Vector3(-0.26, 0.115, 0.22), mat_molten_shader)
		_add_sph(root, "AmmoShellB", 0.072, Vector3(0.25, 0.108, 0.22), mat_molten_shader)

	if lv >= 3:
		# Lv.3 Grand Volcano Bastion: sloped armored diagonal ribs, barrel crown band, flush front diamond furnace rune & ammo stack
		for i: int in range(4):
			var a: float = float(i) * (PI * 0.5) + PI * 0.25
			_add_box(root, "VolcanoFin%d" % i, Vector3(0.058, 0.205, 0.078),
				Vector3(cos(a) * 0.362, 0.185, sin(a) * 0.362), mat_forge_gold, Vector3(0.0, -a, 0.0))
			_add_box(root, "VolcanoFinCore%d" % i, Vector3(0.026, 0.145, 0.086),
				Vector3(cos(a) * 0.368, 0.185, sin(a) * 0.368), mat_ember_deep, Vector3(0.0, -a, 0.0))
		_add_torus(barrel_pivot, "CrownRingLv3", b_rad * 0.99, b_rad * 1.19, Vector3(0.0, 0.345, 0.0), Vector3(1.0, 0.54, 1.0), mat_forge_gold)
		# Proud beveled front furnace medallion aligned cleanly to the octagonal bastion slope
		var rune_holder: Node3D = Node3D.new()
		rune_holder.name = "FrontRuneMount"
		rune_holder.position = Vector3(0.0, 0.195, -0.378)
		rune_holder.rotation.x = deg_to_rad(-11.0)
		root.add_child(rune_holder)
		_add_box(rune_holder, "FrontRuneFrame", Vector3(0.148, 0.148, 0.028), Vector3(0.0, 0.0, 0.0), mat_forge_gold, Vector3(0.0, 0.0, deg_to_rad(45.0)))
		_add_box(rune_holder, "FrontRuneBed", Vector3(0.118, 0.118, 0.032), Vector3(0.0, 0.0, -0.005), mat_iron, Vector3(0.0, 0.0, deg_to_rad(45.0)))
		_add_box(rune_holder, "FrontFurnaceRune", Vector3(0.084, 0.084, 0.036), Vector3(0.0, 0.0, -0.010), mat_lava_vent, Vector3(0.0, 0.0, deg_to_rad(45.0)))
		_add_sph(root, "AmmoShellTop", 0.068, Vector3(-0.22, 0.195, 0.20), mat_molten_shader)

	# Nestled volcanic magma fire core orb inside the dark hollow bore (retracts with TowerMotion!)
	_add_sph(root, "EmitterCrystal", b_rad * 0.59, Vector3(0.0, 0.91, -0.30), _mortar_core_material())

	var muzzle: Marker3D = Marker3D.new()
	muzzle.name = "MuzzlePoint"
	muzzle.position = MORTAR_MUZZLE_LOCAL
	root.add_child(muzzle)
	return root


## Returns a shared volumetric dark-crimson-to-molten-orange magma shader material with subtle lava crust
## depth and crisp glossy highlight so `EmitterCrystal` glows richly inside the dark hollow bore.
static func _mortar_core_material() -> ShaderMaterial:
	const KEY := "mortar_core_mat"
	if _mortar_cache.has(KEY):
		return _mortar_cache[KEY] as ShaderMaterial
	var sh: Shader = Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_schlick_ggx;

varying vec3 v_local;

void vertex() {
	v_local = normalize(VERTEX);
}

void fragment() {
	// Align radial heat depth along both camera view and barrel bore exit (+Y/-Z)
	vec3 bore_dir = normalize(vec3(0.0, 0.72, -0.69));
	float view_face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float bore_face = clamp(dot(v_local, bore_dir) * 0.5 + 0.5, 0.0, 1.0);
	float heat = clamp(view_face * 0.72 + bore_face * 0.34, 0.0, 1.0);

	// Subtle organic volcanic crust veins near the cooler outer rim
	float crust = sin(v_local.x * 13.0 + v_local.y * 9.0) * cos(v_local.z * 11.0 - v_local.x * 7.0);
	float vein = smoothstep(0.18, 0.72, crust) * (1.0 - smoothstep(0.32, 0.85, heat));

	vec3 c_rim = vec3(0.16, 0.018, 0.012);
	vec3 c_crimson = vec3(0.62, 0.065, 0.012);
	vec3 c_orange = vec3(0.95, 0.27, 0.022);
	vec3 c_amber = vec3(1.00, 0.58, 0.09);
	vec3 c_heart = vec3(1.00, 0.80, 0.28);

	vec3 col = mix(c_rim, c_crimson, smoothstep(0.08, 0.45, heat));
	col = mix(col, c_orange, smoothstep(0.42, 0.74, heat));
	col = mix(col, c_amber, smoothstep(0.72, 0.90, heat));
	col = mix(col, c_heart, smoothstep(0.90, 0.99, heat));
	col *= (1.0 - 0.34 * vein);

	ALBEDO = col;
	ROUGHNESS = mix(0.38, 0.16, smoothstep(0.35, 0.88, heat));
	METALLIC = 0.06;
	SPECULAR = 0.78;
	// Keep outer edges deep dark crimson while only the molten interior radiates fire glow
	EMISSION = col * mix(0.14, 0.78, smoothstep(0.38, 0.94, heat));
}
"""
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = sh
	_mortar_cache[KEY] = mat
	return mat


## Builds a shared cached 2-surface hollow thick-walled cannon barrel:
## - Surface 0: Forged dark gunmetal-iron exterior + beveled muzzle rim + breech cap.
## - Surface 1: Deep hollow recessed bore transitioning from charred soot black to smoldering crimson magma.
static func _mortar_barrel_mesh(lv: int, b_rad: float, mat_iron: StandardMaterial3D) -> ArrayMesh:
	var key: String = "mortar_barrel_%d" % lv
	if _mortar_cache.has(key):
		return _mortar_cache[key] as ArrayMesh

	var segs: int = 16
	# Surface 0: outer tapered barrel wall + chamfered muzzle lip (y = -0.06 .. +0.50)
	var st_out: SurfaceTool = SurfaceTool.new()
	st_out.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_out.set_material(mat_iron)
	var out_profile: Array[Vector2] = [
		Vector2(b_rad * 0.94, -0.060),
		Vector2(b_rad * 1.02, 0.175),
		Vector2(b_rad * 1.10, 0.465),
		Vector2(b_rad * 1.08, 0.500),
		Vector2(b_rad * 0.81, 0.500),
	]
	var out_rings: Array[Array] = []
	for pt: Vector2 in out_profile:
		var ring: Array[Vector3] = []
		for i: int in range(segs):
			var a: float = float(i) * (TAU / float(segs))
			ring.append(Vector3(cos(a) * pt.x, pt.y, sin(a) * pt.x))
		out_rings.append(ring)
	for r: int in range(out_rings.size() - 1):
		for i: int in range(segs):
			var j: int = (i + 1) % segs
			var p00: Vector3 = out_rings[r][i]
			var p01: Vector3 = out_rings[r][j]
			var p10: Vector3 = out_rings[r + 1][i]
			var p11: Vector3 = out_rings[r + 1][j]
			var out_dir: Vector3 = Vector3.UP if r == out_rings.size() - 2 else Vector3((p00.x + p01.x) * 0.5, 0.0, (p00.z + p01.z) * 0.5).normalized()
			_m_quad_out(st_out, p00, p01, p11, p10, out_dir)
	var bot_c: Vector3 = Vector3(0.0, -0.060, 0.0)
	for i: int in range(segs):
		var j: int = (i + 1) % segs
		_m_tri_out(st_out, bot_c, out_rings[0][i], out_rings[0][j], Vector3.DOWN)
	st_out.index()
	st_out.generate_normals()
	var mesh: ArrayMesh = st_out.commit()

	# Surface 1: recessed deep hollow bore cavity (soot black rim -> scorched charcoal -> dark crimson hearth!)
	var st_in: SurfaceTool = SurfaceTool.new()
	st_in.begin(Mesh.PRIMITIVE_TRIANGLES)
	var in_profile: Array[Array] = [
		[b_rad * 0.81, 0.500, Color("#12090d")],
		[b_rad * 0.78, 0.435, Color("#1b0b0c")],
		[b_rad * 0.75, 0.345, Color("#4a0e07")],
		[b_rad * 0.70, 0.230, Color("#9c2208")],
	]
	var in_rings: Array[Array] = []
	var in_cols: Array[Color] = []
	for row: Array in in_profile:
		var rad: float = float(row[0])
		var yv: float = float(row[1])
		var ring: Array[Vector3] = []
		for i: int in range(segs):
			var a: float = float(i) * (TAU / float(segs))
			ring.append(Vector3(cos(a) * rad, yv, sin(a) * rad))
		in_rings.append(ring)
		in_cols.append(row[2] as Color)
	for r: int in range(in_rings.size() - 1):
		var c0: Color = in_cols[r]
		var c1: Color = in_cols[r + 1]
		for i: int in range(segs):
			var j: int = (i + 1) % segs
			var p00: Vector3 = in_rings[r][i]
			var p01: Vector3 = in_rings[r][j]
			var p10: Vector3 = in_rings[r + 1][i]
			var p11: Vector3 = in_rings[r + 1][j]
			# Inward radial normal pointing toward bore axis (0, y, 0)
			var in_dir: Vector3 = Vector3(-(p00.x + p01.x) * 0.5, 0.0, -(p00.z + p01.z) * 0.5).normalized()
			_m_quad_col(st_in, p00, c0, p01, c0, p11, c1, p10, c1, in_dir)
	var floor_c: Vector3 = Vector3(0.0, 0.230, 0.0)
	var c_floor_mid := Color("#c8360a")
	var c_floor_edge: Color = in_cols[in_cols.size() - 1]
	for i: int in range(segs):
		var j: int = (i + 1) % segs
		_m_tri_col(st_in, floor_c, c_floor_mid, in_rings[in_rings.size() - 1][i], c_floor_edge, in_rings[in_rings.size() - 1][j], c_floor_edge, Vector3.UP)

	var mat_bore: StandardMaterial3D = StandardMaterial3D.new()
	mat_bore.vertex_color_use_as_albedo = true
	mat_bore.vertex_color_is_srgb = true
	mat_bore.roughness = 0.72
	mat_bore.emission_enabled = true
	mat_bore.emission = Color(0.55, 0.10, 0.02, 1.0)
	mat_bore.emission_energy_multiplier = 0.26
	st_in.set_material(mat_bore)
	st_in.index()
	st_in.generate_normals()
	st_in.commit(mesh)

	mesh.get_aabb()
	mesh.get_rid()
	_mortar_cache[key] = mesh
	return mesh


static func _m_tri_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out_hint: Vector3) -> void:
	if (c - a).cross(b - a).dot(out_hint) < 0.0:
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)
	else:
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)


static func _m_quad_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out_hint: Vector3) -> void:
	_m_tri_out(st, a, b, c, out_hint)
	_m_tri_out(st, a, c, d, out_hint)


static func _m_tri_col(st: SurfaceTool, a: Vector3, ca: Color, b: Vector3, cb: Color,
		c: Vector3, cc: Color, out_hint: Vector3) -> void:
	if (c - a).cross(b - a).dot(out_hint) < 0.0:
		st.set_color(ca); st.add_vertex(a)
		st.set_color(cc); st.add_vertex(c)
		st.set_color(cb); st.add_vertex(b)
	else:
		st.set_color(ca); st.add_vertex(a)
		st.set_color(cb); st.add_vertex(b)
		st.set_color(cc); st.add_vertex(c)


static func _m_quad_col(st: SurfaceTool, a: Vector3, ca: Color, b: Vector3, cb: Color,
		c: Vector3, cc: Color, d: Vector3, cd: Color, out_hint: Vector3) -> void:
	_m_tri_col(st, a, ca, b, cb, c, cc, out_hint)
	_m_tri_col(st, a, ca, c, cc, d, cd, out_hint)


## Builds mine-themed 3D enemies (`slime`, `goblin`, `golem`) preserving host interface & animation rig.
static func build_mine_slime(anim: Node3D, mat_shadow_disc: StandardMaterial3D) -> void:
	var shadow_disc: MeshInstance3D = _add_cyl(anim, "ShadowDisc", 0.23, 0.24, 0.016, 14, Vector3(0.0, 0.01, 0.0), mat_shadow_disc)

	# Anchor BodyPivot at y = 0.0 so squash & stretch pivots cleanly on the road sole!
	var body_pivot: Node3D = Node3D.new()
	body_pivot.name = "BodyPivot"
	body_pivot.position = Vector3(0.0, 0.0, 0.0)
	anim.add_child(body_pivot)

	# Plump glowing amber-magma ore slime with crystal shards sprouting from its crown
	var mat_amber: StandardMaterial3D = _emissive(Color(0.96, 0.52, 0.16, 1.0), Color(0.88, 0.36, 0.08, 1.0), 0.34, 0.34)
	var mat_shard: StandardMaterial3D = _emissive(Color(1.0, 0.84, 0.28, 1.0), Color(1.0, 0.66, 0.12, 1.0), 0.72, 0.24)
	var mat_ruby: StandardMaterial3D = _emissive(Color(0.95, 0.26, 0.22, 1.0), Color(0.90, 0.20, 0.14, 1.0), 0.58, 0.28)
	var mat_eye: StandardMaterial3D = _matte(Color(0.20, 0.11, 0.08, 1.0), 0.25)
	var mat_glint: StandardMaterial3D = _emissive(Color(1.0, 0.98, 0.90, 1.0), Color(1.0, 0.94, 0.80, 1.0), 0.75, 0.16)
	var mat_cheek: StandardMaterial3D = _matte(Color(1.0, 0.62, 0.50, 1.0), 0.65)

	var dome: MeshInstance3D = _add_sph(body_pivot, "OreSlimeDome", 0.22, Vector3(0.0, 0.192, 0.0), mat_amber)
	dome.scale = Vector3(1.14, 0.86, 1.14)
	_add_cyl(body_pivot, "CrystalSpikeMain", 0.014, 0.072, 0.22, 6, Vector3(0.0, 0.402, 0.03), mat_shard, Vector3(0.18, 0.3, -0.10))
	_add_cyl(body_pivot, "CrystalSpikeL", 0.010, 0.052, 0.16, 6, Vector3(-0.11, 0.342, 0.06), mat_ruby, Vector3(0.22, 0.0, 0.38))
	_add_cyl(body_pivot, "CrystalSpikeR", 0.010, 0.048, 0.15, 6, Vector3(0.11, 0.332, 0.05), mat_shard, Vector3(0.18, 0.0, -0.40))
	# Cute facing -Z glossy dark eyes with sparkle catchlights & rosy cheeks
	_add_sph(body_pivot, "EyeL", 0.036, Vector3(-0.078, 0.222, -0.205), mat_eye)
	_add_sph(body_pivot, "EyeR", 0.036, Vector3(0.078, 0.222, -0.205), mat_eye)
	_add_sph(body_pivot, "EyeGlintL", 0.013, Vector3(-0.068, 0.236, -0.236), mat_glint)
	_add_sph(body_pivot, "EyeGlintR", 0.013, Vector3(0.088, 0.236, -0.236), mat_glint)
	_add_sph(body_pivot, "CheekL", 0.026, Vector3(-0.125, 0.187, -0.185), mat_cheek)
	_add_sph(body_pivot, "CheekR", 0.026, Vector3(0.125, 0.187, -0.185), mat_cheek)

	anim.set("body_pivot", body_pivot)
	anim.set("shadow_disc", shadow_disc)


static func build_mine_goblin(anim: Node3D, mat_timber_dark: StandardMaterial3D,
		mat_gold: StandardMaterial3D, mat_shadow_disc: StandardMaterial3D) -> void:
	var shadow_disc: MeshInstance3D = _add_cyl(anim, "ShadowDisc", 0.21, 0.22, 0.016, 14, Vector3(0.0, 0.01, 0.0), mat_shadow_disc)

	var mat_boot: StandardMaterial3D = _matte(Color(0.24, 0.16, 0.12, 1.0), 0.84)
	var mat_vest: StandardMaterial3D = _matte(Color(0.54, 0.32, 0.19, 1.0), 0.78)
	var mat_skin: StandardMaterial3D = _matte(Color(0.42, 0.66, 0.30, 1.0), 0.74)
	var mat_helm: StandardMaterial3D = _matte(Color(0.96, 0.76, 0.20, 1.0), 0.45)
	var mat_lamp: StandardMaterial3D = _emissive(Color(0.68, 0.96, 1.0, 1.0), Color(0.40, 0.88, 1.0, 1.0), 1.25, 0.20)
	var mat_iron: StandardMaterial3D = _matte(Color(0.76, 0.80, 0.85, 1.0), 0.38)
	var mat_eye_rim: StandardMaterial3D = _matte(Color(0.16, 0.24, 0.12, 1.0), 0.42)
	var mat_eye: StandardMaterial3D = _emissive(Color(1.0, 0.92, 0.56, 1.0), Color(1.0, 0.78, 0.28, 1.0), 0.78, 0.22)
	var mat_pupil: StandardMaterial3D = _matte(Color(0.12, 0.09, 0.08, 1.0), 0.18)
	var mat_glint: StandardMaterial3D = _emissive(Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 0.98, 0.94, 1.0), 0.80, 0.14)
	var mat_ear_in: StandardMaterial3D = _matte(Color(0.72, 0.84, 0.48, 1.0), 0.72)
	var mat_cheek: StandardMaterial3D = _matte(Color(0.92, 0.56, 0.44, 1.0), 0.68)
	var mat_brow: StandardMaterial3D = _matte(Color(0.24, 0.42, 0.18, 1.0), 0.76)

	# Foot sole flush on road (radius 0.062 * 0.72 = 0.0446 -> center y = 0.046)
	var left_foot: MeshInstance3D = _add_sph(anim, "LeftFoot", 0.062, Vector3(-0.085, 0.046, 0.0), mat_boot)
	left_foot.scale = Vector3(0.85, 0.72, 1.25)
	var right_foot: MeshInstance3D = _add_sph(anim, "RightFoot", 0.062, Vector3(0.085, 0.046, 0.0), mat_boot)
	right_foot.scale = Vector3(0.85, 0.72, 1.25)

	var body_pivot: Node3D = Node3D.new()
	body_pivot.name = "TorsoPivot"
	body_pivot.position = Vector3(0.0, 0.14, 0.0)
	anim.add_child(body_pivot)

	_add_cyl(body_pivot, "MinerVest", 0.12, 0.175, 0.30, 8, Vector3(0.0, 0.15, 0.0), mat_vest)
	_add_torus(body_pivot, "Belt", 0.14, 0.174, Vector3(0.0, 0.06, 0.0), Vector3(1.0, 0.45, 1.0), mat_gold)
	# Cute gold ore backpack on +Z back
	_add_box(body_pivot, "OrePack", Vector3(0.18, 0.18, 0.12), Vector3(0.0, 0.18, 0.15), mat_timber_dark)
	_add_box(body_pivot, "PackGem", Vector3(0.09, 0.09, 0.08), Vector3(0.0, 0.28, 0.15), mat_gold, Vector3(0.4, 0.5, 0.2))

	var left_arm: Node3D = Node3D.new()
	left_arm.name = "LeftArm"
	left_arm.position = Vector3(-0.16, 0.24, 0.0)
	body_pivot.add_child(left_arm)
	_add_cyl(left_arm, "ArmMesh", 0.036, 0.042, 0.20, 6, Vector3(0.0, -0.09, 0.0), mat_skin)

	var right_arm: Node3D = Node3D.new()
	right_arm.name = "RightArm"
	right_arm.position = Vector3(0.16, 0.24, 0.0)
	body_pivot.add_child(right_arm)
	_add_cyl(right_arm, "ArmMesh", 0.036, 0.042, 0.20, 6, Vector3(0.0, -0.09, 0.0), mat_skin)
	# Forged miner's pickaxe held forward (-Z)
	_add_cyl(right_arm, "PickShaft", 0.017, 0.019, 0.44, 6, Vector3(0.02, -0.10, -0.14), mat_timber_dark, Vector3(deg_to_rad(78.0), 0.0, 0.0))
	_add_box(right_arm, "PickHead", Vector3(0.24, 0.045, 0.055), Vector3(0.02, -0.05, -0.35), mat_iron)

	var head_pivot: Node3D = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 0.31, 0.0)
	body_pivot.add_child(head_pivot)

	var head: MeshInstance3D = _add_sph(head_pivot, "Head", 0.130, Vector3(0.0, 0.096, 0.0), mat_skin)
	head.scale = Vector3(1.04, 0.96, 1.00)
	# Jaunty tilted miner's hard-hat with shortened upturned brim so 45° overhead view keeps eyes 100% unobstructed!
	var helm: MeshInstance3D = _add_sph(head_pivot, "MinerHelmet", 0.136, Vector3(0.0, 0.186, 0.022), mat_helm)
	helm.scale = Vector3(1.03, 0.78, 1.04)
	helm.rotation.x = deg_to_rad(18.0)
	_add_cyl(head_pivot, "HelmBrim", 0.134, 0.138, 0.020, 14, Vector3(0.0, 0.165, 0.008), mat_helm, Vector3(deg_to_rad(18.0), 0.0, 0.0))
	_add_torus(head_pivot, "HeadlampBezel", 0.038, 0.052, Vector3(0.0, 0.214, -0.098), Vector3(1.0, 0.55, 1.0), mat_gold)
	var bezel: Node3D = head_pivot.get_node("HeadlampBezel")
	bezel.rotation.x = deg_to_rad(74.0)
	_add_cyl(head_pivot, "Headlamp", 0.040, 0.042, 0.046, 10, Vector3(0.0, 0.214, -0.108), mat_lamp, Vector3(deg_to_rad(74.0), 0.0, 0.0))
	# Sculpted upturned goblin ears with soft inner-ear cone peeking cleanly beside the helmet
	_add_cyl(head_pivot, "EarL", 0.010, 0.044, 0.165, 6, Vector3(-0.152, 0.102, 0.015), mat_skin, Vector3(deg_to_rad(12.0), 0.0, deg_to_rad(64.0)))
	_add_cyl(head_pivot, "EarR", 0.010, 0.044, 0.165, 6, Vector3(0.152, 0.102, 0.015), mat_skin, Vector3(deg_to_rad(12.0), 0.0, deg_to_rad(-64.0)))
	_add_cyl(head_pivot, "EarInL", 0.005, 0.024, 0.115, 5, Vector3(-0.145, 0.100, -0.006), mat_ear_in, Vector3(deg_to_rad(12.0), 0.0, deg_to_rad(64.0)))
	_add_cyl(head_pivot, "EarInR", 0.005, 0.024, 0.115, 5, Vector3(0.145, 0.100, -0.006), mat_ear_in, Vector3(deg_to_rad(12.0), 0.0, deg_to_rad(-64.0)))
	# Big round expressive eyes with dark rim, glossy pupils, sparkle catchlights, brows, cheeks & cute upturned nose (-Z)
	_add_sph(head_pivot, "EyeRimL", 0.040, Vector3(-0.052, 0.104, -0.108), mat_eye_rim)
	_add_sph(head_pivot, "EyeRimR", 0.040, Vector3(0.052, 0.104, -0.108), mat_eye_rim)
	_add_sph(head_pivot, "EyeL", 0.035, Vector3(-0.052, 0.104, -0.116), mat_eye)
	_add_sph(head_pivot, "EyeR", 0.035, Vector3(0.052, 0.104, -0.116), mat_eye)
	_add_sph(head_pivot, "PupilL", 0.019, Vector3(-0.050, 0.107, -0.142), mat_pupil)
	_add_sph(head_pivot, "PupilR", 0.019, Vector3(0.050, 0.107, -0.142), mat_pupil)
	_add_sph(head_pivot, "GlintL", 0.009, Vector3(-0.043, 0.118, -0.151), mat_glint)
	_add_sph(head_pivot, "GlintR", 0.009, Vector3(0.057, 0.118, -0.151), mat_glint)
	_add_box(head_pivot, "BrowL", Vector3(0.052, 0.016, 0.020), Vector3(-0.052, 0.140, -0.118), mat_brow, Vector3(0.0, 0.0, deg_to_rad(-12.0)))
	_add_box(head_pivot, "BrowR", Vector3(0.052, 0.016, 0.020), Vector3(0.052, 0.140, -0.118), mat_brow, Vector3(0.0, 0.0, deg_to_rad(12.0)))
	var nose: MeshInstance3D = _add_sph(head_pivot, "Nose", 0.024, Vector3(0.0, 0.080, -0.136), mat_skin)
	nose.scale = Vector3(1.15, 0.85, 1.05)
	_add_sph(head_pivot, "CheekL", 0.022, Vector3(-0.090, 0.078, -0.096), mat_cheek)
	_add_sph(head_pivot, "CheekR", 0.022, Vector3(0.090, 0.078, -0.096), mat_cheek)

	anim.set("left_foot", left_foot)
	anim.set("right_foot", right_foot)
	anim.set("left_arm", left_arm)
	anim.set("right_arm", right_arm)
	anim.set("body_pivot", body_pivot)
	anim.set("head_pivot", head_pivot)
	anim.set("shadow_disc", shadow_disc)


static func build_mine_golem(anim: Node3D, mat_gold: StandardMaterial3D,
		mat_shadow_disc: StandardMaterial3D) -> void:
	var shadow_disc: MeshInstance3D = _add_cyl(anim, "ShadowDisc", 0.31, 0.32, 0.018, 14, Vector3(0.0, 0.01, 0.0), mat_shadow_disc)

	var mat_basalt: StandardMaterial3D = _matte(Color(0.24, 0.22, 0.26, 1.0), 0.84)
	var mat_armor: StandardMaterial3D = _matte(Color(0.35, 0.26, 0.22, 1.0), 0.78)
	var mat_magma: StandardMaterial3D = _emissive(Color(1.0, 0.56, 0.14, 1.0), Color(1.0, 0.42, 0.08, 1.0), 1.25, 0.24)
	var mat_ore_gold: StandardMaterial3D = _emissive(Color(1.0, 0.84, 0.30, 1.0), Color(0.95, 0.65, 0.14, 1.0), 0.72, 0.28)
	var mat_visor_core: StandardMaterial3D = _emissive(Color(1.0, 0.94, 0.62, 1.0), Color(1.0, 0.84, 0.32, 1.0), 1.48, 0.18)

	var left_foot: MeshInstance3D = _add_box(anim, "LeftFoot", Vector3(0.15, 0.14, 0.19), Vector3(-0.13, 0.07, 0.0), mat_armor)
	var right_foot: MeshInstance3D = _add_box(anim, "RightFoot", Vector3(0.15, 0.14, 0.19), Vector3(0.13, 0.07, 0.0), mat_armor)

	var body_pivot: Node3D = Node3D.new()
	body_pivot.name = "TorsoPivot"
	body_pivot.position = Vector3(0.0, 0.18, 0.0)
	anim.add_child(body_pivot)

	_add_box(body_pivot, "TorsoCore", Vector3(0.44, 0.45, 0.32), Vector3(0.0, 0.25, 0.0), mat_basalt)
	_add_box(body_pivot, "ShoulderL", Vector3(0.17, 0.17, 0.27), Vector3(-0.25, 0.43, 0.0), mat_armor)
	_add_box(body_pivot, "ShoulderR", Vector3(0.17, 0.17, 0.27), Vector3(0.25, 0.43, 0.0), mat_armor)
	# Erupting golden-amber ore crystals on both shoulders
	_add_cyl(body_pivot, "OreSpikeL1", 0.015, 0.07, 0.22, 6, Vector3(-0.26, 0.59, 0.02), mat_ore_gold, Vector3(0.12, 0.2, 0.26))
	_add_cyl(body_pivot, "OreSpikeR1", 0.015, 0.07, 0.22, 6, Vector3(0.26, 0.59, -0.02), mat_magma, Vector3(-0.10, 0.4, -0.28))
	# Glowing fiery molten chest furnace core (-Z)
	_add_box(body_pivot, "ChestMagma", Vector3(0.16, 0.16, 0.045), Vector3(0.0, 0.27, -0.165), mat_magma, Vector3(0.0, 0.0, deg_to_rad(45.0)))

	var left_arm: Node3D = Node3D.new()
	left_arm.name = "LeftArm"
	left_arm.position = Vector3(-0.30, 0.36, 0.0)
	body_pivot.add_child(left_arm)
	_add_box(left_arm, "GauntletL", Vector3(0.14, 0.36, 0.16), Vector3(0.0, -0.16, 0.0), mat_basalt)
	_add_box(left_arm, "BrassCuffL", Vector3(0.16, 0.06, 0.18), Vector3(0.0, -0.26, 0.0), mat_gold)

	var right_arm: Node3D = Node3D.new()
	right_arm.name = "RightArm"
	right_arm.position = Vector3(0.30, 0.36, 0.0)
	body_pivot.add_child(right_arm)
	_add_box(right_arm, "GauntletR", Vector3(0.14, 0.36, 0.16), Vector3(0.0, -0.16, 0.0), mat_basalt)
	_add_box(right_arm, "BrassCuffR", Vector3(0.16, 0.06, 0.18), Vector3(0.0, -0.26, 0.0), mat_gold)

	var head_pivot: Node3D = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 0.49, 0.0)
	body_pivot.add_child(head_pivot)

	_add_box(head_pivot, "QuarryHelm", Vector3(0.25, 0.23, 0.23), Vector3(0.0, 0.11, 0.0), mat_armor)
	_add_box(head_pivot, "HelmBrow", Vector3(0.26, 0.034, 0.045), Vector3(0.0, 0.172, -0.11), mat_gold)
	_add_box(head_pivot, "VisorSlit", Vector3(0.18, 0.052, 0.032), Vector3(0.0, 0.12, -0.12), mat_magma)
	_add_box(head_pivot, "VisorEyeL", Vector3(0.042, 0.030, 0.022), Vector3(-0.048, 0.12, -0.131), mat_visor_core)
	_add_box(head_pivot, "VisorEyeR", Vector3(0.042, 0.030, 0.022), Vector3(0.048, 0.12, -0.131), mat_visor_core)
	_add_cyl(head_pivot, "CrownOre", 0.012, 0.055, 0.15, 6, Vector3(0.0, 0.28, 0.0), mat_ore_gold)

	anim.set("left_foot", left_foot)
	anim.set("right_foot", right_foot)
	anim.set("left_arm", left_arm)
	anim.set("right_arm", right_arm)
	anim.set("body_pivot", body_pivot)
	anim.set("head_pivot", head_pivot)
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
