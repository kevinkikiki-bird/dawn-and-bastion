extends RefCounted
## Light-Chaser Isles ("追光群岛") diorama themes, original 3D landmarks & offshore accents:
## - 205 "雾灯浅湾" (FogMirrorBay, build_expedition): crystal turquoise cove, frosted sea-glass
##   pale cyan & warm-gold mirror beacon towers, pearlescent shell sand, and floating sea light markers.
## - 206 "逐光船坞" (SunChaserDockyard, build_expedition): warm tangerine-coral sails, crisp
##   blue-white maritime boatyard, moored sailboats & masts; strictly keeps both slider rails
##   `x = ±4, z = -2..2` 100% obstacle-free AND excludes all rail cells from farmable plots.
## - 207 "虹顶天阶" (RainbowCrownSteps, build_mirage): cloud-mist & platinum-porcelain iridescent
##   sky-aqueduct with vibrant sunrise-spectrum rainbow ribbons & prism pillars, keeping every
##   bridge mouth, optical chasm, and pad 100% unobstructed.
##
## Self-contained (zero preloads) and Godot 4.3 headless-safe (`_fin()` on every PrimitiveMesh).

const SEA_LEVEL: float = -1.35


class LightMotion extends Node3D:
	## Lightweight idle rotator/bobber for mirror beacons, floating light buoys, and moored sails.
	var spin_speed: float = 0.0
	var bob_amp: float = 0.0
	var bob_speed: float = 1.6
	var sway_amp: float = 0.0
	var sway_speed: float = 1.3
	var phase: float = 0.0
	var _base_y: float = 0.0
	var _base_rot_z: float = 0.0
	var _ready_done: bool = false

	func _ready() -> void:
		_base_y = position.y
		_base_rot_z = rotation.z
		_ready_done = true

	func _process(delta: float) -> void:
		if not _ready_done or delta <= 0.0:
			return
		var dt: float = minf(delta, 0.05)
		phase = fposmod(phase + dt, TAU * 64.0)
		if absf(spin_speed) > 0.0001:
			rotate_y(dt * spin_speed)
		if bob_amp > 0.0001:
			position.y = _base_y + sin(phase * bob_speed) * bob_amp
		if sway_amp > 0.0001:
			rotation.z = _base_rot_z + sin(phase * sway_speed) * sway_amp


# ==============================================================================
# Part A: Expedition Light-Isles (205 FogMirrorBay, 206 SunChaserDockyard)
# ==============================================================================

static func has_expedition_theme(stage_id: int) -> bool:
	return stage_id == 205 or stage_id == 206


static func get_expedition_theme(stage_id: int) -> Dictionary:
	if stage_id == 205:
		# 205 雾灯浅湾: crystal turquoise cove + sea-glass pale cyan + shell sand + warm-gold mirror trim
		return {
			"name": "FogMirrorBay",
			"ground_a": Color(0.42, 0.78, 0.74, 1.0),
			"ground_b": Color(0.35, 0.71, 0.68, 1.0),
			"ground_c": Color(0.50, 0.84, 0.78, 1.0),
			"rim": Color(0.24, 0.58, 0.58, 1.0),
			"cliff": Color(0.86, 0.79, 0.64, 1.0),
			"rock": Color(0.33, 0.53, 0.58, 1.0),
			"beach": Color(0.96, 0.91, 0.79, 1.0),
			"shelf": Color(0.68, 0.87, 0.84, 1.0),
			"grout": Color(0.58, 0.72, 0.71, 1.0),
			"cob_a": Color(0.98, 0.96, 0.90, 1.0),
			"cob_b": Color(0.88, 0.94, 0.92, 1.0),
			"cob_c": Color(0.94, 0.96, 0.91, 1.0),
			"curb": Color(0.90, 0.74, 0.36, 1.0),
			"pillar": Color(0.34, 0.68, 0.70, 1.0),
			"accent": Color(1.0, 0.84, 0.36, 1.0),
			"tree_a": Color(0.26, 0.66, 0.64, 1.0),
			"tree_b": Color(0.68, 0.92, 0.89, 1.0),
			"sea_shallow": Color(0.28, 0.92, 0.88, 1.0),
			"sea_mid": Color(0.09, 0.60, 0.72, 1.0),
			"sea_deep": Color(0.065, 0.42, 0.60, 1.0),
			"sea_edge": Color(0.048, 0.29, 0.47, 1.0),
			"crystal_col": Color(0.46, 0.96, 0.92, 1.0),
			"lantern_col": Color(1.0, 0.84, 0.40, 1.0),
		}
	# 206 逐光船坞: crisp blue-white coastal dockyard + warm tangerine-coral maritime trim
	return {
		"name": "SunChaserDockyard",
		"ground_a": Color(0.82, 0.90, 0.95, 1.0),
		"ground_b": Color(0.74, 0.84, 0.92, 1.0),
		"ground_c": Color(0.88, 0.94, 0.98, 1.0),
		"rim": Color(0.19, 0.45, 0.70, 1.0),
		"cliff": Color(0.18, 0.38, 0.64, 1.0),
		"rock": Color(0.11, 0.24, 0.46, 1.0),
		"beach": Color(0.93, 0.84, 0.68, 1.0),
		"shelf": Color(0.48, 0.72, 0.86, 1.0),
		"grout": Color(0.56, 0.67, 0.78, 1.0),
		"cob_a": Color(0.97, 0.98, 0.99, 1.0),
		"cob_b": Color(0.86, 0.91, 0.96, 1.0),
		"cob_c": Color(0.93, 0.95, 0.97, 1.0),
		"curb": Color(0.93, 0.45, 0.24, 1.0),
		"pillar": Color(0.20, 0.46, 0.72, 1.0),
		"accent": Color(0.98, 0.48, 0.25, 1.0),
		"tree_a": Color(0.24, 0.56, 0.74, 1.0),
		"tree_b": Color(0.96, 0.54, 0.30, 1.0),
		"sea_shallow": Color(0.24, 0.86, 0.86, 1.0),
		"sea_mid": Color(0.08, 0.48, 0.72, 1.0),
		"sea_deep": Color(0.06, 0.34, 0.58, 1.0),
		"sea_edge": Color(0.045, 0.23, 0.45, 1.0),
		"crystal_col": Color(0.98, 0.60, 0.32, 1.0),
		"lantern_col": Color(1.0, 0.78, 0.38, 1.0),
	}


static func compute_expedition_cut(stage_id: int) -> Dictionary:
	var cut: Dictionary = {}
	if stage_id == 205:
		# Graceful crescent shallow-bay coastline (keeps all roads, 8 pads, and ample open plots on land)
		var cells205: Array[Vector2i] = [
			Vector2i(-5, -5), Vector2i(-4, -5), Vector2i(-3, -5), Vector2i(-5, -4), Vector2i(-4, -4),
			Vector2i(5, -5), Vector2i(4, -5), Vector2i(5, -4),
			Vector2i(-5, 5), Vector2i(-4, 5), Vector2i(-5, 4), Vector2i(-5, 3), Vector2i(-5, 2),
			Vector2i(5, 5), Vector2i(4, 5), Vector2i(3, 5), Vector2i(5, 4), Vector2i(4, 4), Vector2i(5, 3),
		]
		for c: Vector2i in cells205:
			cut[c] = true
		return cut
	# 206: Crisp seaside dockyard quay (x in [-4..4], bevelled boat slips at corners) so both slider
	# rails at x = ±4, z = -2..2 sit cleanly on the waterfront apron facing moored sailboats!
	for iz: int in range(-5, 6):
		cut[Vector2i(-5, iz)] = true
		cut[Vector2i(5, iz)] = true
	var slips206: Array[Vector2i] = [
		Vector2i(-4, -5), Vector2i(4, -5), Vector2i(3, -5),
		Vector2i(-4, 5), Vector2i(4, 5), Vector2i(-3, 5),
	]
	for c: Vector2i in slips206:
		cut[c] = true
	return cut


static func build_expedition_stage_props(props_root: Node3D, stage_id: int, land_set: Dictionary,
		road_heights: Dictionary, pad_set: Dictionary, theme: Dictionary,
		mat_timber: StandardMaterial3D, mat_timber_dark: StandardMaterial3D,
		mat_gold: StandardMaterial3D, mat_gold_soft: StandardMaterial3D,
		mat_lantern_glow: StandardMaterial3D, mat_shadow_disc: StandardMaterial3D,
		add_night_light_cb: Callable) -> Array[Vector3]:
	var blockers: Array[Vector3] = []
	var reserved: Dictionary = {}
	for core_c: Vector2i in [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	]:
		reserved[core_c] = true

	var lantern_col: Color = theme["lantern_col"] as Color
	if stage_id == 205:
		_build_stage205_fog_bay(props_root, land_set, road_heights, pad_set, reserved,
			blockers, lantern_col, mat_gold, mat_gold_soft, mat_lantern_glow, mat_shadow_disc,
			add_night_light_cb)
	else:
		_build_stage206_light_dock(props_root, land_set, road_heights, pad_set, reserved,
			blockers, lantern_col, mat_timber, mat_timber_dark, mat_gold, mat_gold_soft,
			mat_lantern_glow, mat_shadow_disc, add_night_light_cb)
	return blockers


static func _can_place_prop(cell: Vector2i, land_set: Dictionary, road_heights: Dictionary,
		pad_set: Dictionary, reserved: Dictionary) -> bool:
	if not land_set.has(cell):
		return false
	if road_heights.has(cell) or pad_set.has(cell) or reserved.has(cell):
		return false
	return true


# --- Stage 205: FogMirrorBay (雾灯浅湾 · 清透碧湾、海玻璃淡青与暖金镜塔、贝壳砂、海上光标) ---
static func _build_stage205_fog_bay(props_root: Node3D, land_set: Dictionary,
		road_heights: Dictionary, pad_set: Dictionary, reserved: Dictionary,
		blockers: Array[Vector3], lantern_col: Color,
		mat_gold: StandardMaterial3D, mat_gold_soft: StandardMaterial3D,
		mat_lantern_glow: StandardMaterial3D, mat_shadow_disc: StandardMaterial3D,
		add_night_light_cb: Callable) -> void:
	var mat_seaglass: StandardMaterial3D = _emissive(Color(0.56, 0.92, 0.90, 1.0), Color(0.24, 0.78, 0.78, 1.0), 0.36, 0.20)
	var mat_seaglass_deep: StandardMaterial3D = _matte(Color(0.22, 0.62, 0.66, 1.0), 0.42)
	var mat_shell_cream: StandardMaterial3D = _matte(Color(0.98, 0.94, 0.86, 1.0), 0.76)
	var mat_shell_blush: StandardMaterial3D = _matte(Color(0.97, 0.80, 0.74, 1.0), 0.72)
	var mat_sand_dune: StandardMaterial3D = _matte(Color(0.96, 0.89, 0.74, 1.0), 0.86)
	var mat_mirror_gold: StandardMaterial3D = _emissive(Color(1.0, 0.91, 0.56, 1.0), Color(1.0, 0.78, 0.26, 1.0), 1.30, 0.16)
	var mat_halo_aqua: StandardMaterial3D = _emissive(Color(0.54, 0.98, 0.95, 0.68), Color(0.32, 0.92, 0.90, 1.0), 0.78, 0.18)
	mat_halo_aqua.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# 1. Two Warm-Gold & Frosted Sea-Glass Mirror Beacon Towers on open outer bayside headlands
	var tower_candidates: Array[Vector2i] = [
		Vector2i(-1, -4), Vector2i(4, 1), Vector2i(0, -4), Vector2i(4, 0),
		Vector2i(-3, 4), Vector2i(4, -3),
	]
	var t_count: int = 0
	for c: Vector2i in tower_candidates:
		if t_count >= 2:
			break
		if not _can_place_prop(c, land_set, road_heights, pad_set, reserved):
			continue
		reserved[c] = true
		var mt: Node3D = Node3D.new()
		mt.name = "SeaGlassMirrorTower%d" % t_count
		mt.position = Vector3(float(c.x), 0.0, float(c.y))
		props_root.add_child(mt)
		blockers.append(Vector3(mt.position.x, mt.position.z, 0.38))

		_add_cyl(mt, "Shadow", 0.32, 0.32, 0.008, 12, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_cyl(mt, "ShellPlinth", 0.24, 0.30, 0.14, 8, Vector3(0.0, 0.07, 0.0), mat_shell_cream)
		_add_cyl(mt, "GlassShaft", 0.14, 0.20, 0.44, 6, Vector3(0.0, 0.36, 0.0), mat_seaglass_deep)
		_add_torus(mt, "GoldCollar", 0.15, 0.195, Vector3(0.0, 0.58, 0.0), Vector3(1.0, 0.46, 1.0), mat_gold)
		_add_cyl(mt, "GlassCup", 0.16, 0.12, 0.14, 6, Vector3(0.0, 0.66, 0.0), mat_seaglass)

		# Slowly sweeping warm-gold concave mirror reflector cradling a sunlit orb
		var mirror_head: LightMotion = LightMotion.new()
		mirror_head.name = "MirrorHead"
		mirror_head.position = Vector3(0.0, 0.86, 0.0)
		mirror_head.spin_speed = 0.65 if t_count == 0 else -0.58
		mt.add_child(mirror_head)
		_add_torus(mirror_head, "MirrorCradle", 0.145, 0.182, Vector3.ZERO, Vector3(0.85, 1.0, 1.0),
			mat_gold, Vector3(0.0, 0.0, PI * 0.5))
		_add_cyl(mirror_head, "MirrorDish", 0.135, 0.075, 0.055, 10, Vector3(-0.07, 0.0, 0.0),
			mat_gold_soft, Vector3(0.0, 0.0, PI * 0.5))
		_add_sph(mirror_head, "MirrorSunOrb", 0.095, Vector3(0.02, 0.0, 0.0), mat_mirror_gold)
		_add_sph(mt, "TopGem", 0.042, Vector3(0.0, 1.08, 0.0), mat_seaglass)

		_emit_night_light(add_night_light_cb, mt, Vector3(0.0, 0.92, 0.0), lantern_col, 2.2, 5.4)
		t_count += 1

	# 2. Three Pearlescent Shell-Sand Dunes & Frosted Sea-Glass Crystal Outcrops along cove edges
	var cove_candidates: Array[Vector2i] = [
		Vector2i(-3, 4), Vector2i(4, -3), Vector2i(-4, 0), Vector2i(1, 4),
		Vector2i(-2, -4), Vector2i(3, 4),
	]
	var cove_count: int = 0
	for c: Vector2i in cove_candidates:
		if cove_count >= 3:
			break
		if not _can_place_prop(c, land_set, road_heights, pad_set, reserved):
			continue
		reserved[c] = true
		var sc: Node3D = Node3D.new()
		sc.name = "ShellGlassCove%d" % cove_count
		sc.position = Vector3(float(c.x), 0.0, float(c.y))
		sc.rotation.y = float(cove_count) * 1.45
		props_root.add_child(sc)
		blockers.append(Vector3(sc.position.x, sc.position.z, 0.34))

		_add_cyl(sc, "SandMound", 0.24, 0.34, 0.075, 10, Vector3(0.0, 0.036, 0.0), mat_sand_dune)
		# Translucent frosted sea-glass hexagonal prisms rising from shell sand
		_add_cyl(sc, "SeaGlassTall", 0.03, 0.095, 0.38, 6, Vector3(-0.08, 0.22, -0.04),
			mat_seaglass, Vector3(0.10, 0.2, -0.14))
		_add_cyl(sc, "SeaGlassMid", 0.024, 0.075, 0.26, 6, Vector3(0.04, 0.16, -0.11),
			mat_seaglass_deep, Vector3(-0.14, 0.6, 0.18))
		# Cute sculpted pearlescent scallop shell resting beside the sea glass
		var sh: MeshInstance3D = _add_sph(sc, "ScallopShell", 0.125, Vector3(0.11, 0.10, 0.09), mat_shell_blush)
		sh.scale = Vector3(1.10, 0.68, 0.92)
		_add_sph(sc, "ShellPearl", 0.048, Vector3(0.14, 0.15, 0.13), mat_shell_cream)
		_add_sph(sc, "ShellGoldBead", 0.028, Vector3(-0.14, 0.09, 0.12), mat_gold_soft)
		cove_count += 1

	# 3. Two Low Warm-Gold Bayside Light-Cairn Posts for cozy shore glow
	var post_candidates: Array[Vector2i] = [
		Vector2i(2, -4), Vector2i(-1, 4), Vector2i(-4, 1), Vector2i(4, -1),
	]
	var post_count: int = 0
	for c: Vector2i in post_candidates:
		if post_count >= 2:
			break
		if not _can_place_prop(c, land_set, road_heights, pad_set, reserved):
			continue
		reserved[c] = true
		var lp: Node3D = Node3D.new()
		lp.name = "BayLightPost%d" % post_count
		lp.position = Vector3(float(c.x), 0.0, float(c.y))
		props_root.add_child(lp)
		blockers.append(Vector3(lp.position.x, lp.position.z, 0.26))

		_add_cyl(lp, "Shadow", 0.18, 0.18, 0.008, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_cyl(lp, "Base", 0.12, 0.16, 0.14, 8, Vector3(0.0, 0.07, 0.0), mat_shell_cream)
		_add_cyl(lp, "Stem", 0.032, 0.045, 0.42, 8, Vector3(0.0, 0.34, 0.0), mat_gold)
		_add_box(lp, "LanternPrism", Vector3(0.11, 0.15, 0.11), Vector3(0.0, 0.60, 0.0),
			mat_lantern_glow, Vector3(0.0, deg_to_rad(45.0), 0.0))
		_add_cyl(lp, "Cap", 0.015, 0.11, 0.10, 6, Vector3(0.0, 0.72, 0.0), mat_seaglass_deep)
		_emit_night_light(add_night_light_cb, lp, Vector3(0.0, 0.62, 0.0), lantern_col, 1.75, 4.4)
		post_count += 1

	# 4. Five Floating Offshore Sea Light-Markers ("海上光标") + Shallow Shell Reefs & Mini Bay Jetties
	#    framing the shoreline like a cozy coastal lantern cove (100% outside pads, roads, farms & rays!)
	var sea_markers: Array[Vector3] = [
		Vector3(-5.7, SEA_LEVEL + 0.06, -4.5),
		Vector3(5.6, SEA_LEVEL + 0.06, -4.2),
		Vector3(5.6, SEA_LEVEL + 0.06, 4.3),
		Vector3(-5.6, SEA_LEVEL + 0.06, 3.8),
		Vector3(0.2, SEA_LEVEL + 0.06, 5.9),
	]
	for i: int in range(sea_markers.size()):
		var mp: Vector3 = sea_markers[i]
		var marker: LightMotion = LightMotion.new()
		marker.name = "OffshoreLightMarker%d" % i
		marker.position = mp
		marker.bob_amp = 0.045
		marker.bob_speed = 1.65
		marker.phase = float(i) * 1.25
		props_root.add_child(marker)

		# Luminous sea-glass halo ring floating flush at the water surface
		_add_torus(marker, "SeaHalo", 0.34, 0.42, Vector3(0.0, 0.02, 0.0), Vector3(1.0, 0.20, 1.0), mat_halo_aqua)
		_add_cyl(marker, "FloatBase", 0.18, 0.24, 0.18, 8, Vector3(0.0, 0.05, 0.0), mat_seaglass_deep)
		_add_torus(marker, "GoldRim", 0.16, 0.21, Vector3(0.0, 0.14, 0.0), Vector3(1.0, 0.45, 1.0), mat_gold)

		var gem_spin: LightMotion = LightMotion.new()
		gem_spin.name = "BeaconCrystal"
		gem_spin.position = Vector3(0.0, 0.44, 0.0)
		gem_spin.spin_speed = 0.95 if (i % 2 == 0) else -0.88
		marker.add_child(gem_spin)
		_add_box(gem_spin, "LightDiamond", Vector3(0.14, 0.22, 0.14), Vector3.ZERO,
			mat_mirror_gold if (i % 2 == 0) else mat_seaglass,
			Vector3(deg_to_rad(32.0), deg_to_rad(45.0), deg_to_rad(32.0)))
		_add_torus(gem_spin, "AxisHalo", 0.14, 0.175, Vector3.ZERO, Vector3(1.0, 0.45, 1.0), mat_gold_soft)
		if i < 3:
			_emit_night_light(add_night_light_cb, marker, Vector3(0.0, 0.48, 0.0), lantern_col, 1.55, 4.2)

	# 5. Three Low Shallow Shell-Sand Shoal Reefs tucked cleanly into open outer bay coves
	var mat_reef_timber: StandardMaterial3D = _matte(Color(0.62, 0.46, 0.30, 1.0), 0.86)
	var mat_reef_stone: StandardMaterial3D = _matte(Color(0.42, 0.66, 0.68, 1.0), 0.82)
	var reef_spots: Array[Array] = [
		[Vector3(-4.95, SEA_LEVEL + 0.02, -4.45), 0.4],
		[Vector3(5.25, SEA_LEVEL + 0.02, -3.65), 2.1],
		[Vector3(3.65, SEA_LEVEL + 0.02, 5.15), -0.9],
	]
	for r_i: int in range(reef_spots.size()):
		var rs: Array = reef_spots[r_i]
		var reef: Node3D = Node3D.new()
		reef.name = "BayShellReef%d" % r_i
		reef.position = rs[0] as Vector3
		reef.rotation.y = float(rs[1])
		props_root.add_child(reef)
		_add_cyl(reef, "ShoalBar", 0.48, 0.68, 0.22, 10, Vector3(0.0, 0.04, 0.0), mat_sand_dune)
		_add_cyl(reef, "ShoalRock", 0.19, 0.30, 0.28, 7, Vector3(-0.18, 0.14, 0.08), mat_reef_stone)
		var sh_r: MeshInstance3D = _add_sph(reef, "ShoalShell", 0.15, Vector3(0.18, 0.17, -0.06), mat_shell_blush)
		sh_r.scale = Vector3(1.18, 0.68, 0.94)
		_add_sph(reef, "ShoalPearl", 0.058, Vector3(0.22, 0.22, -0.02), mat_shell_cream)
		_add_cyl(reef, "ShoalGlass", 0.024, 0.072, 0.26, 6, Vector3(-0.04, 0.25, 0.18), mat_seaglass, Vector3(0.14, 0.0, -0.18))

	# 6. Two Compact Coastal Timber Boat-Jetties with Warm Mooring Lanterns jutting cleanly into the foreground bay
	#    (strictly outside island cliffs, top y = -0.62 -> zero ray, pad, road or farm conflict!)
	var jetty_specs: Array[Array] = [
		[Vector3(4.65, SEA_LEVEL + 0.38, 4.45), deg_to_rad(44.0)],
		[Vector3(-2.65, SEA_LEVEL + 0.38, 5.25), deg_to_rad(-16.0)],
	]
	for j_i: int in range(jetty_specs.size()):
		var js: Array = jetty_specs[j_i]
		var jetty: Node3D = Node3D.new()
		jetty.name = "BayMiniJetty%d" % j_i
		jetty.position = js[0] as Vector3
		jetty.rotation.y = float(js[1])
		props_root.add_child(jetty)
		# Four timber pilings anchored down into the clear turquoise lagoon
		for sx: float in [-0.28, 0.28]:
			for sz: float in [-0.38, 0.38]:
				_add_cyl(jetty, "Piling_%d_%d" % [int(sx * 10), int(sz * 10)], 0.048, 0.058, 0.60, 7,
					Vector3(sx, -0.16, sz), mat_reef_timber)
		# Neat slatted timber jetty planks + small warm lantern mooring bollard at pier nose
		for p_k: int in range(5):
			var pz: float = -0.40 + float(p_k) * 0.20
			_add_box(jetty, "Plank%d" % p_k, Vector3(0.72, 0.048, 0.155), Vector3(0.0, 0.08, pz), mat_shell_cream if p_k % 2 == 0 else mat_reef_timber)
		_add_cyl(jetty, "JettyPost", 0.038, 0.046, 0.38, 7, Vector3(0.26, 0.28, 0.36), mat_gold)
		_add_sph(jetty, "JettyLantern", 0.062, Vector3(0.26, 0.49, 0.36), mat_lantern_glow)
		_add_torus(jetty, "RopeRing", 0.058, 0.090, Vector3(-0.26, 0.14, 0.36), Vector3(1.0, 0.55, 1.0), mat_sand_dune)
		_emit_night_light(add_night_light_cb, jetty, Vector3(0.26, 0.52, 0.36), lantern_col, 1.45, 4.0)


# --- Stage 206: SunChaserDockyard (逐光船坞 · 橘红船帆、蓝白船坞、帆船桅杆、双滑轨净空) ---
static func _build_stage206_light_dock(props_root: Node3D, land_set: Dictionary,
		road_heights: Dictionary, pad_set: Dictionary, reserved: Dictionary,
		blockers: Array[Vector3], lantern_col: Color,
		mat_timber: StandardMaterial3D, mat_timber_dark: StandardMaterial3D,
		mat_gold: StandardMaterial3D, mat_gold_soft: StandardMaterial3D,
		mat_lantern_glow: StandardMaterial3D, mat_shadow_disc: StandardMaterial3D,
		add_night_light_cb: Callable) -> void:
	var mat_dock_white: StandardMaterial3D = _matte(Color(0.96, 0.97, 0.99, 1.0), 0.78)
	var mat_dock_blue: StandardMaterial3D = _matte(Color(0.18, 0.48, 0.78, 1.0), 0.68)
	var mat_dock_navy: StandardMaterial3D = _matte(Color(0.12, 0.28, 0.54, 1.0), 0.72)
	var mat_sail_orange: StandardMaterial3D = _emissive(Color(0.98, 0.45, 0.22, 1.0), Color(0.86, 0.30, 0.10, 1.0), 0.20, 0.58)
	var mat_sail_cream: StandardMaterial3D = _matte(Color(0.99, 0.93, 0.80, 1.0), 0.68)
	var mat_channel_water: StandardMaterial3D = _emissive(Color(0.14, 0.44, 0.66, 1.0), Color(0.08, 0.34, 0.56, 1.0), 0.22, 0.24)
	var mat_rail_metal: StandardMaterial3D = _matte(Color(0.76, 0.84, 0.90, 1.0), 0.30)
	mat_rail_metal.metallic = 0.52

	# CRITICAL: Strictly reserve BOTH slider rails `x = ±4, z = -2..2` AND add farm blockers
	# with radius 0.48 (min_dist = 0.93 -> blocks x=±4, z=-2..2 completely while leaving x=±3 open!)
	# Sculpt each trackway as a crisp maritime canal slipway with twin coping curbs, recessed water-blue
	# trough, evenly spaced timber sleepers, twin raised steel/brass guide rails, and end dispatch lamps
	# (zero arrows, low clearance y <= 0.032 so the gliding platform glides smoothly overhead!).
	for rx: int in [-4, 4]:
		for rz: int in range(-2, 3):
			var rc: Vector2i = Vector2i(rx, rz)
			reserved[rc] = true
			blockers.append(Vector3(float(rx), float(rz), 0.48))
		var track: Node3D = Node3D.new()
		track.name = "DockSlipwayTrack_%d" % rx
		track.position = Vector3(float(rx), 0.0, 0.0)
		props_root.add_child(track)
		# Recessed shallow maritime slipway trough bed (sits flush at y = 0.002)
		_add_box(track, "SlipTrough", Vector3(0.56, 0.008, 4.66), Vector3(0.0, 0.002, 0.0), mat_channel_water)
		# Twin crisp stone-and-navy coping edge curbs framing the canal bed
		for sx: float in [-1.0, 1.0]:
			var tag: String = "L" if sx < 0.0 else "R"
			_add_box(track, "SlipCurb_%s" % tag, Vector3(0.11, 0.022, 4.76), Vector3(sx * 0.335, 0.011, 0.0), mat_dock_navy)
			_add_box(track, "SlipCap_%s" % tag, Vector3(0.085, 0.012, 4.74), Vector3(sx * 0.335, 0.024, 0.0), mat_dock_white)
			# Twin gleaming steel-and-brass parallel guide rails recessed cleanly inside the curbs
			_add_box(track, "GuideRail_%s" % tag, Vector3(0.044, 0.026, 4.60), Vector3(sx * 0.215, 0.018, 0.0), mat_rail_metal)
			_add_box(track, "GuideTop_%s" % tag, Vector3(0.024, 0.008, 4.60), Vector3(sx * 0.215, 0.033, 0.0), mat_gold_soft)
		# Nine warm varnished timber cross-ties / sleepers bridging the channel cleanly
		for s_i: int in range(9):
			var tz: float = -2.0 + float(s_i) * 0.50
			_add_box(track, "Sleeper_%d" % s_i, Vector3(0.52, 0.016, 0.115), Vector3(0.0, 0.010, tz), mat_timber)
		# End bumper beams & compact warm dispatch indicator lamps tucked outside the rail ends (z = ±2.44)
		for sz: float in [-1.0, 1.0]:
			var etag: String = "N" if sz < 0.0 else "S"
			_add_box(track, "EndStop_%s" % etag, Vector3(0.76, 0.032, 0.10), Vector3(0.0, 0.016, sz * 2.40), mat_dock_navy)
			_add_box(track, "EndTrim_%s" % etag, Vector3(0.68, 0.014, 0.055), Vector3(0.0, 0.034, sz * 2.40), mat_gold)
			# Tiny coastal dispatch lantern bollard on the waterside corner of each track end
			var lx: float = 0.34 if rx > 0 else -0.34
			_add_cyl(track, "DispatchPost_%s" % etag, 0.034, 0.044, 0.16, 8, Vector3(lx, 0.08, sz * 2.42), mat_dock_blue)
			_add_sph(track, "DispatchLamp_%s" % etag, 0.046, Vector3(lx, 0.18, sz * 2.42), mat_lantern_glow)

	# 1. Two Blue-White Maritime Boatyard Sail-Sheds on clear opposite dockyard corners
	var shed_candidates: Array[Vector2i] = [
		Vector2i(3, -4), Vector2i(-3, 4), Vector2i(2, -4), Vector2i(-2, 4),
		Vector2i(4, -4), Vector2i(-4, 4),
	]
	var shed_count: int = 0
	for c: Vector2i in shed_candidates:
		if shed_count >= 2:
			break
		if not _can_place_prop(c, land_set, road_heights, pad_set, reserved):
			continue
		reserved[c] = true
		var sh: Node3D = Node3D.new()
		sh.name = "DockSailShed%d" % shed_count
		sh.position = Vector3(float(c.x), 0.0, float(c.y))
		sh.rotation.y = deg_to_rad(-90.0) if c.x > 0 else deg_to_rad(90.0)
		props_root.add_child(sh)
		blockers.append(Vector3(sh.position.x, sh.position.z, 0.40))

		_add_cyl(sh, "Shadow", 0.34, 0.34, 0.008, 12, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_box(sh, "ShedPlinth", Vector3(0.60, 0.08, 0.54), Vector3(0.0, 0.04, 0.0), mat_dock_navy)
		_add_box(sh, "ShedWall", Vector3(0.54, 0.34, 0.46), Vector3(0.0, 0.25, 0.0), mat_dock_white)
		# Crisp cobalt-blue gabled boatyard roof + ridge beam
		_add_box(sh, "RoofL", Vector3(0.34, 0.065, 0.54), Vector3(-0.14, 0.49, 0.0),
			mat_dock_blue, Vector3(0.0, 0.0, deg_to_rad(28.0)))
		_add_box(sh, "RoofR", Vector3(0.34, 0.065, 0.54), Vector3(0.14, 0.49, 0.0),
			mat_dock_blue, Vector3(0.0, 0.0, deg_to_rad(-28.0)))
		_add_box(sh, "RoofRidge", Vector3(0.07, 0.06, 0.56), Vector3(0.0, 0.56, 0.0), mat_dock_white)
		# Warm tangerine-coral sailcloth awning & brass porthole
		_add_box(sh, "OrangeAwning", Vector3(0.46, 0.042, 0.16), Vector3(0.0, 0.32, 0.28),
			mat_sail_orange, Vector3(deg_to_rad(24.0), 0.0, 0.0))
		_add_cyl(sh, "PortholeRim", 0.068, 0.068, 0.025, 10, Vector3(0.0, 0.24, -0.235),
			mat_gold, Vector3(PI * 0.5, 0.0, 0.0))
		_add_cyl(sh, "PortholeGlass", 0.048, 0.048, 0.030, 10, Vector3(0.0, 0.24, -0.238),
			mat_lantern_glow, Vector3(PI * 0.5, 0.0, 0.0))
		_emit_night_light(add_night_light_cb, sh, Vector3(0.0, 0.44, 0.30), lantern_col, 1.9, 4.8)
		shed_count += 1

	# 2. Two Slender Nautical Signal Masts with Billowing Tangerine-Coral Pennants (strictly outside rails!)
	var mast_candidates: Array[Vector2i] = [
		Vector2i(-4, -4), Vector2i(4, 4), Vector2i(-4, 4), Vector2i(4, -4),
		Vector2i(1, -5), Vector2i(-1, 5),
	]
	var mast_count: int = 0
	for c: Vector2i in mast_candidates:
		if mast_count >= 2:
			break
		if not _can_place_prop(c, land_set, road_heights, pad_set, reserved):
			continue
		reserved[c] = true
		var ms: Node3D = Node3D.new()
		ms.name = "DockSignalMast%d" % mast_count
		ms.position = Vector3(float(c.x), 0.0, float(c.y))
		props_root.add_child(ms)
		blockers.append(Vector3(ms.position.x, ms.position.z, 0.30))

		_add_cyl(ms, "Shadow", 0.22, 0.22, 0.008, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_cyl(ms, "MastPlinth", 0.14, 0.18, 0.14, 8, Vector3(0.0, 0.07, 0.0), mat_dock_blue)
		_add_cyl(ms, "MainMast", 0.026, 0.042, 0.94, 8, Vector3(0.0, 0.56, 0.0), mat_timber)
		_add_cyl(ms, "YardArm", 0.018, 0.018, 0.44, 6, Vector3(0.0, 0.72, 0.0), mat_dock_white, Vector3(0.0, 0.0, PI * 0.5))
		_add_sph(ms, "MastLamp", 0.056, Vector3(0.0, 1.05, 0.0), mat_lantern_glow)
		# Gently swaying warm tangerine-coral maritime sail-pennant
		var flag_rig: LightMotion = LightMotion.new()
		flag_rig.name = "PennantRig"
		flag_rig.position = Vector3(0.0, 0.86, 0.0)
		flag_rig.sway_amp = 0.07
		flag_rig.sway_speed = 2.1
		flag_rig.phase = float(mast_count) * 1.9
		ms.add_child(flag_rig)
		_add_box(flag_rig, "PennantA", Vector3(0.32, 0.14, 0.024), Vector3(0.17, 0.0, 0.0), mat_sail_orange)
		_add_box(flag_rig, "PennantStripe", Vector3(0.28, 0.042, 0.028), Vector3(0.16, 0.0, 0.0), mat_sail_cream)
		_emit_night_light(add_night_light_cb, ms, Vector3(0.0, 1.05, 0.0), lantern_col, 1.85, 4.8)
		mast_count += 1

	# 3. Two Compact Harbor Rope Bollard & Shipwright Rig Clusters (at far N/S pier tips)
	var bol_candidates: Array[Vector2i] = [
		Vector2i(1, -5), Vector2i(-1, 5), Vector2i(0, -5), Vector2i(0, 5),
	]
	var bol_count: int = 0
	for c: Vector2i in bol_candidates:
		if bol_count >= 2:
			break
		if not _can_place_prop(c, land_set, road_heights, pad_set, reserved):
			continue
		reserved[c] = true
		var bl: Node3D = Node3D.new()
		bl.name = "HarborBollardRig%d" % bol_count
		bl.position = Vector3(float(c.x), 0.0, float(c.y))
		props_root.add_child(bl)
		blockers.append(Vector3(bl.position.x, bl.position.z, 0.28))

		_add_cyl(bl, "Bollard", 0.082, 0.095, 0.24, 8, Vector3(-0.10, 0.12, 0.0), mat_dock_navy)
		_add_cyl(bl, "BollardCap", 0.105, 0.092, 0.045, 8, Vector3(-0.10, 0.24, 0.0), mat_gold)
		_add_torus(bl, "RopeCoil", 0.09, 0.135, Vector3(-0.10, 0.06, 0.0), Vector3(1.0, 0.55, 1.0), mat_sail_cream)
		_add_box(bl, "WorkCrate", Vector3(0.24, 0.18, 0.20), Vector3(0.12, 0.09, 0.06), mat_timber)
		_add_box(bl, "SailRoll", Vector3(0.26, 0.09, 0.09), Vector3(0.12, 0.22, 0.06), mat_sail_orange, Vector3(0.0, 0.25, 0.0))
		bol_count += 1

	# 4. Four Adorable Moored Sailboats with Warm Tangerine-Coral Sails Bobbing Alongside the Quay!
	var boats: Array[Array] = [
		[Vector3(-5.85, SEA_LEVEL + 0.08, -2.0), deg_to_rad(14.0), 0.0],
		[Vector3(5.85, SEA_LEVEL + 0.08, 2.0), deg_to_rad(194.0), 1.6],
		[Vector3(-5.65, SEA_LEVEL + 0.08, 2.8), deg_to_rad(-18.0), 3.1],
		[Vector3(5.65, SEA_LEVEL + 0.08, -2.8), deg_to_rad(162.0), 4.4],
	]
	for i: int in range(boats.size()):
		var spec: Array = boats[i]
		var boat: LightMotion = LightMotion.new()
		boat.name = "HarborSailboat%d" % i
		boat.position = spec[0] as Vector3
		boat.rotation.y = float(spec[1])
		boat.bob_amp = 0.038
		boat.bob_speed = 1.45
		boat.sway_amp = 0.045
		boat.sway_speed = 1.15
		boat.phase = float(spec[2])
		props_root.add_child(boat)

		# Compact charming blue-and-white wooden hull
		var hull: MeshInstance3D = _add_sph(boat, "BoatHull", 0.34, Vector3(0.0, 0.06, 0.0), mat_dock_white)
		hull.scale = Vector3(0.76, 0.56, 1.48)
		var stripe: MeshInstance3D = _add_sph(boat, "HullBlueBand", 0.35, Vector3(0.0, 0.09, 0.0), mat_dock_blue)
		stripe.scale = Vector3(0.78, 0.24, 1.45)
		_add_box(boat, "DeckBoard", Vector3(0.42, 0.05, 0.78), Vector3(0.0, 0.17, 0.0), mat_timber)
		_add_box(boat, "Cabin", Vector3(0.28, 0.14, 0.28), Vector3(0.0, 0.24, 0.12), mat_dock_navy)

		# Slender mast + billowing warm tangerine-coral triangular mainsail & cream jib sail
		_add_cyl(boat, "Mast", 0.022, 0.032, 0.96, 8, Vector3(0.0, 0.64, -0.02), mat_timber_dark)
		_add_cyl(boat, "Boom", 0.016, 0.016, 0.52, 6, Vector3(0.0, 0.36, 0.20), mat_timber, Vector3(PI * 0.5, 0.0, 0.0))
		# Sculpted triangular mainsail (warm tangerine-coral with crisp cream stripe!)
		var main_sail: MeshInstance3D = _add_sail_mesh(boat, "MainSail",
			Vector3(0.0, 0.36, -0.01), Vector3(0.0, 1.06, -0.01), Vector3(0.08, 0.36, 0.44),
			mat_sail_orange)
		main_sail.position = Vector3.ZERO
		_add_sail_mesh(boat, "JibSail",
			Vector3(0.0, 0.94, -0.03), Vector3(-0.05, 0.30, -0.46), Vector3(0.0, 0.34, -0.05),
			mat_sail_cream)
		# Tiny glowing golden bow lantern for warm harbor reflection at night
		_add_sph(boat, "BowLantern", 0.048, Vector3(0.0, 0.30, -0.46), mat_lantern_glow)
		if i < 2:
			_emit_night_light(add_night_light_cb, boat, Vector3(0.0, 0.58, -0.25), lantern_col, 1.65, 4.4)


static func _add_sail_mesh(parent: Node3D, node_name: String, a: Vector3, b: Vector3, c: Vector3,
		mat: StandardMaterial3D) -> MeshInstance3D:
	# Slightly billowing double-sided triangular sail with crisp thickness illusion
	var mid: Vector3 = (a + b + c) / 3.0 + Vector3(0.055, 0.0, 0.0)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri: Array in [
		[a, b, mid], [b, c, mid], [c, a, mid],
		[b, a, mid], [c, b, mid], [a, c, mid],
	]:
		st.add_vertex(tri[0] as Vector3)
		st.add_vertex(tri[1] as Vector3)
		st.add_vertex(tri[2] as Vector3)
	st.generate_normals()
	var m: ArrayMesh = st.commit()
	m.surface_set_material(0, mat)
	m.get_rid()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = m
	parent.add_child(mi)
	return mi


# ==============================================================================
# Part B: Mirage Light-Isle (207 RainbowCrownSteps · 虹顶天阶)
# ==============================================================================

static func has_mirage_palette(stage_id: int) -> bool:
	return stage_id == 207


static func get_mirage_palette(_stage_id: int) -> Dictionary:
	# 207 虹顶天阶: cloud-mist & platinum-porcelain iridescent sky-aqueduct + sunrise rainbow accents
	return {
		"name": "RainbowCrownSteps",
		"style": &"rainbow",
		"ivory_a": Color(0.99, 0.98, 0.96, 1.0),
		"ivory_b": Color(0.94, 0.92, 0.96, 1.0),
		"trim": Color(0.95, 0.78, 0.46, 1.0),
		"coral_main": Color(0.84, 0.76, 0.92, 1.0),
		"coral_mid": Color(0.58, 0.65, 0.88, 1.0),
		"coral_deep": Color(0.35, 0.44, 0.72, 1.0),
		"reef_base": Color(0.24, 0.34, 0.58, 1.0),
		"grass_a": Color(0.42, 0.78, 0.62, 1.0),
		"grass_b": Color(0.35, 0.72, 0.57, 1.0),
		"grass_rim": Color(0.46, 0.78, 0.74, 1.0),
		"accent": Color(1.0, 0.62, 0.30, 1.0),
		"sea_shallow": Color(0.32, 0.90, 0.88, 1.0),
		"sea_mid": Color(0.11, 0.52, 0.74, 1.0),
		"sea_deep": Color(0.08, 0.36, 0.60, 1.0),
		"sea_edge": Color(0.06, 0.25, 0.47, 1.0),
		"lantern": Color(1.0, 0.78, 0.40, 1.0),
	}


static func _rainbow_mats() -> Array[StandardMaterial3D]:
	return [
		_emissive(Color("#ff6b6b"), Color("#ff4c58"), 0.58, 0.26), # Sunrise coral-red
		_emissive(Color("#ffad42"), Color("#ff8c1a"), 0.62, 0.26), # Sunrise tangerine
		_emissive(Color("#ffe464"), Color("#ffd230"), 0.65, 0.24), # Sunlit gold
		_emissive(Color("#48ebb8"), Color("#22d6a8"), 0.60, 0.24), # Dawn mint-aqua
		_emissive(Color("#9e7cff"), Color("#7d5cff"), 0.62, 0.24), # Sunrise violet
	]


static func build_mirage_gate_structure(holder: Node3D, style: StringName, mats: Dictionary) -> bool:
	if style != &"rainbow":
		return false
	var mat_porcelain: StandardMaterial3D = mats["ivory_a"] as StandardMaterial3D
	var mat_lav: StandardMaterial3D = mats["coral_main"] as StandardMaterial3D
	var mat_gold: StandardMaterial3D = mats["gold"] as StandardMaterial3D
	var mat_cloud: StandardMaterial3D = _matte(Color(0.97, 0.97, 1.0, 1.0), 0.88)
	var rb: Array[StandardMaterial3D] = _rainbow_mats()

	# Fluted platinum-porcelain columns with cloud-scroll bases & gilded capitals (clear x in [-0.34..0.34])
	for side: float in [-1.0, 1.0]:
		var tag: String = "L" if side < 0.0 else "R"
		var px: float = side * 0.43
		_add_box(holder, "RainbowPlinth_%s" % tag, Vector3(0.18, 0.16, 0.18), Vector3(px, 0.08, -0.40), mat_lav)
		_add_cyl(holder, "RainbowCol_%s" % tag, 0.068, 0.076, 1.08, 10, Vector3(px, 0.70, -0.40), mat_porcelain)
		_add_torus(holder, "RainbowGoldRing_%s" % tag, 0.065, 0.088, Vector3(px, 1.18, -0.40), Vector3(1.0, 0.45, 1.0), mat_gold)
		_add_box(holder, "RainbowCap_%s" % tag, Vector3(0.17, 0.09, 0.18), Vector3(px, 1.29, -0.40), mat_porcelain)
		# Cute fluffy cloud puffs nestled at the outer feet of the entrance arch
		_add_sph(holder, "GateCloud_%s" % tag, 0.11, Vector3(side * 0.56, 0.10, -0.40), mat_cloud)

	# Platinum-porcelain lintel crowned by a vibrant 5-band sunrise rainbow ribbon arch!
	_add_box(holder, "RainbowLintel", Vector3(1.16, 0.11, 0.20), Vector3(0.0, 1.39, -0.40), mat_porcelain)
	_add_box(holder, "RainbowGoldTrim", Vector3(1.22, 0.042, 0.22), Vector3(0.0, 1.46, -0.40), mat_gold)
	for b_idx: int in range(5):
		var w: float = 0.94 - float(b_idx) * 0.13
		var y_band: float = 1.52 + float(b_idx) * 0.052
		_add_box(holder, "GateRainbowBand%d" % b_idx, Vector3(w, 0.044, 0.12),
			Vector3(0.0, y_band, -0.40), rb[b_idx])
	# Iridescent prism diamond finial at the sunrise arch crown
	_add_box(holder, "GatePrismGem", Vector3(0.12, 0.16, 0.12), Vector3(0.0, 1.88, -0.40),
		rb[2], Vector3(0.0, deg_to_rad(45.0), deg_to_rad(45.0)))
	return true


static func build_mirage_core_accents(shrine: Node3D, style: StringName, mats: Dictionary) -> void:
	if style != &"rainbow":
		return
	var mat_gold: StandardMaterial3D = mats["gold"] as StandardMaterial3D
	var mat_cloud: StandardMaterial3D = _matte(Color(0.97, 0.98, 1.0, 1.0), 0.88)
	var rb: Array[StandardMaterial3D] = _rainbow_mats()

	# Five vivid sunrise-rainbow porcelain collar rings & gilded flutes strictly BELOW y = 0.0!
	for i: int in range(5):
		var y_r: float = -0.52 - float(i) * 0.135
		_add_torus(shrine, "CoreRainbowBand%d" % i, 0.505, 0.568, Vector3(0.0, y_r, 0.0),
			Vector3(1.0, 0.42, 1.0), rb[i])
	_add_torus(shrine, "CoreGoldLowerBelt", 0.52, 0.585, Vector3(0.0, -1.24, 0.0), Vector3(1.0, 0.48, 1.0), mat_gold)

	# Billowing cloud-mist wreath gently hugging the temple base just above the sea (strictly below y = -1.6)
	for c_idx: int in range(6):
		var a: float = float(c_idx) * (TAU / 6.0) + 0.25
		var cl: MeshInstance3D = _add_sph(shrine, "CoreCloudPuff%d" % c_idx, 0.24,
			Vector3(cos(a) * 0.78, -2.95, sin(a) * 0.78), mat_cloud)
		cl.scale = Vector3(1.18, 0.65, 1.12)


static func build_mirage_sea_accents(cluster: Node3D, idx: int, style: StringName,
		mats: Dictionary, night_light_cb: Callable) -> bool:
	if style != &"rainbow":
		return false
	var mat_porcelain: StandardMaterial3D = mats["ivory_a"] as StandardMaterial3D
	var mat_gold: StandardMaterial3D = mats["gold"] as StandardMaterial3D
	var mat_cloud: StandardMaterial3D = _matte(Color(0.97, 0.98, 1.0, 1.0), 0.88)
	var rb: Array[StandardMaterial3D] = _rainbow_mats()
	var main_band: StandardMaterial3D = rb[posmod(idx, rb.size())]
	var sub_band: StandardMaterial3D = rb[posmod(idx + 2, rb.size())]

	# Sculpted billowing cloud-mist bank cradling a sunrise-spectrum prism pillar & rainbow ribbon arch!
	var cloud_offsets: Array[Array] = [
		[Vector3(0.0, 0.08, 0.0), 0.28, Vector3(1.25, 0.62, 1.18)],
		[Vector3(-0.24, 0.05, 0.14), 0.21, Vector3(1.15, 0.58, 1.10)],
		[Vector3(0.26, 0.06, -0.10), 0.22, Vector3(1.18, 0.60, 1.08)],
		[Vector3(0.06, 0.04, 0.24), 0.18, Vector3(1.10, 0.55, 1.05)],
	]
	for k: int in range(cloud_offsets.size()):
		var spec: Array = cloud_offsets[k]
		var puff: MeshInstance3D = _add_sph(cluster, "SeaCloud%d" % k, float(spec[1]), spec[0] as Vector3, mat_cloud)
		puff.scale = spec[2] as Vector3

	# Platinum-porcelain pedestal + faceted iridescent sunrise prism spire rising out of the mist
	_add_cyl(cluster, "PrismPedestal", 0.14, 0.19, 0.22, 6, Vector3(0.0, 0.20, 0.0), mat_porcelain)
	_add_torus(cluster, "PrismGoldRing", 0.14, 0.175, Vector3(0.0, 0.30, 0.0), Vector3(1.0, 0.45, 1.0), mat_gold)
	_add_cyl(cluster, "RainbowPrismTall", 0.025, 0.105, 0.56, 6, Vector3(0.0, 0.58, 0.0), main_band)
	_add_cyl(cluster, "RainbowPrismSide", 0.018, 0.072, 0.34, 6, Vector3(0.16, 0.38, 0.06),
		sub_band, Vector3(0.14, 0.0, -0.24))

	# Graceful arching 3-strand sunrise rainbow ribbon halo curving over every alternating cloud cluster
	if idx % 2 == 0:
		for s: int in range(3):
			var r_in: float = 0.28 + float(s) * 0.055
			var arc_m: StandardMaterial3D = rb[posmod(idx + s, rb.size())]
			_add_torus(cluster, "RainbowRibbon%d" % s, r_in, r_in + 0.036,
				Vector3(0.0, 0.38, 0.0), Vector3(1.0, 1.0, 0.42), arc_m, Vector3(0.0, 0.35, 0.0))

	if night_light_cb.is_valid() and idx < 4:
		night_light_cb.call(cluster, Vector3(0.0, 0.68, 0.0), mats["lantern_col"], 1.45, 4.4)
	return true


# ==============================================================================
# Shared Headless-Safe Material & Primitive Helpers
# ==============================================================================

static func _emit_night_light(cb: Callable, parent_node: Node3D, pos: Vector3, col: Color,
		energy: float, range_val: float) -> void:
	if cb.is_valid():
		cb.call(parent_node, pos, col, energy, range_val)


static func _fin(mesh: PrimitiveMesh) -> PrimitiveMesh:
	mesh.get_aabb()
	mesh.get_rid()
	return mesh


static func _matte(col: Color, rough: float = 0.85) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


static func _emissive(albedo: Color, glow: Color, energy: float, rough: float = 0.28) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.emission_enabled = true
	m.emission = glow
	m.emission_energy_multiplier = energy
	return m


static func _add_box(parent_node: Node3D, node_name: String, sz: Vector3, pos: Vector3,
		mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var b: BoxMesh = BoxMesh.new()
	b.size = sz
	b.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _fin(b)
	mi.position = pos
	mi.rotation = rot
	parent_node.add_child(mi)
	return mi


static func _add_cyl(parent_node: Node3D, node_name: String, rt: float, rb: float, h: float,
		segs: int, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = segs
	c.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _fin(c)
	mi.position = pos
	mi.rotation = rot
	parent_node.add_child(mi)
	return mi


static func _add_sph(parent_node: Node3D, node_name: String, r: float, pos: Vector3,
		mat: Material) -> MeshInstance3D:
	var s: SphereMesh = SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 8
	s.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _fin(s)
	mi.position = pos
	parent_node.add_child(mi)
	return mi


static func _add_torus(parent_node: Node3D, node_name: String, ri: float, ro: float,
		pos: Vector3, scl: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var t: TorusMesh = TorusMesh.new()
	t.inner_radius = ri
	t.outer_radius = ro
	t.rings = 16
	t.ring_segments = 8
	t.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _fin(t)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent_node.add_child(mi)
	return mi
