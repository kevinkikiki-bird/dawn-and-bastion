extends RefCounted
## Theme palettes, water-cut coastlines, and signature 3D landmarks for 8 expansion islands:
## - Part A (Expedition stages 5, 6, 7, 8, 110):
##   5 "萤灯苇湾" (FireflyReedCove), 6 "赤陶风港" (TerracottaWindport),
##   7 "镜雪群峰" (MirrorSnowPeaks), 8 "日蚀王庭" (EclipseRoyalCourt),
##   110 "双轨潮汐港" (DualRailTideport).
## - Part B (Mirage optical stages 107, 108, 109):
##   107 "樱潮折桥" (SakuraTideBridge), 108 "月轮水镜" (LunarMirrorSteps),
##   109 "极光天环" (AuroraSkyRing).
##
## Self-contained (zero preloads of `campaign_art.gd` or sibling builders) and headless-safe
## (`_fin()` calls `mesh.get_aabb()` + `mesh.get_rid()` on every `PrimitiveMesh`).

const SEA_LEVEL: float = -1.35


class MillSpinner extends Node3D:
	## Lightweight idle sail rotation for Stage 6 terracotta coastal windmills.
	var axis: Vector3 = Vector3.FORWARD
	var speed: float = 1.15

	func _process(delta: float) -> void:
		rotate_object_local(axis.normalized(), delta * speed)


# ==============================================================================
# Part A: 5 Expedition Expansion Themes (5, 6, 7, 8, 110)
# ==============================================================================

static func has_expedition_theme(stage_id: int) -> bool:
	return stage_id == 5 or stage_id == 6 or stage_id == 7 or stage_id == 8 or stage_id == 110


static func get_expedition_theme(stage_id: int) -> Dictionary:
	match stage_id:
		5: # 萤灯苇湾: aqua-emerald marshy cove, sandy moss cliffs, reed-cream cobbles, honey-gold firefly glow
			return {
				"name": "FireflyReedCove",
				"ground_a": Color(0.32, 0.68, 0.54, 1.0),
				"ground_b": Color(0.27, 0.61, 0.49, 1.0),
				"ground_c": Color(0.39, 0.73, 0.58, 1.0),
				"rim": Color(0.22, 0.52, 0.42, 1.0),
				"cliff": Color(0.56, 0.64, 0.50, 1.0),
				"rock": Color(0.34, 0.44, 0.40, 1.0),
				"beach": Color(0.84, 0.86, 0.74, 1.0),
				"shelf": Color(0.58, 0.74, 0.66, 1.0),
				"grout": Color(0.54, 0.60, 0.50, 1.0),
				"cob_a": Color(0.94, 0.92, 0.81, 1.0),
				"cob_b": Color(0.88, 0.86, 0.74, 1.0),
				"cob_c": Color(0.91, 0.90, 0.78, 1.0),
				"curb": Color(0.70, 0.73, 0.58, 1.0),
				"pillar": Color(0.46, 0.58, 0.48, 1.0),
				"accent": Color(0.98, 0.82, 0.30, 1.0),
				"tree_a": Color(0.20, 0.56, 0.40, 1.0),
				"tree_b": Color(0.48, 0.78, 0.50, 1.0),
				"sea_shallow": Color(0.24, 0.82, 0.72, 1.0),
				"sea_mid": Color(0.09, 0.54, 0.64, 1.0),
				"sea_deep": Color(0.07, 0.40, 0.56, 1.0),
				"sea_edge": Color(0.055, 0.29, 0.46, 1.0),
				"crystal_col": Color(1.0, 0.88, 0.36, 1.0),
				"lantern_col": Color(1.0, 0.84, 0.34, 1.0),
			}
		6: # 赤陶风港: sunny Mediterranean olive meadow, baked terracotta cliffs, cream-sand cobbles, azure sea
			return {
				"name": "TerracottaWindport",
				"ground_a": Color(0.58, 0.67, 0.36, 1.0),
				"ground_b": Color(0.51, 0.60, 0.32, 1.0),
				"ground_c": Color(0.65, 0.73, 0.41, 1.0),
				"rim": Color(0.46, 0.52, 0.28, 1.0),
				"cliff": Color(0.82, 0.46, 0.32, 1.0),
				"rock": Color(0.60, 0.31, 0.24, 1.0),
				"beach": Color(0.95, 0.85, 0.67, 1.0),
				"shelf": Color(0.84, 0.66, 0.48, 1.0),
				"grout": Color(0.72, 0.56, 0.44, 1.0),
				"cob_a": Color(0.97, 0.92, 0.82, 1.0),
				"cob_b": Color(0.92, 0.85, 0.73, 1.0),
				"cob_c": Color(0.95, 0.89, 0.78, 1.0),
				"curb": Color(0.84, 0.50, 0.35, 1.0),
				"pillar": Color(0.86, 0.48, 0.33, 1.0),
				"accent": Color(0.90, 0.43, 0.26, 1.0),
				"tree_a": Color(0.24, 0.62, 0.34, 1.0),
				"tree_b": Color(0.46, 0.76, 0.40, 1.0),
				"sea_shallow": Color(0.26, 0.86, 0.86, 1.0),
				"sea_mid": Color(0.09, 0.56, 0.76, 1.0),
				"sea_deep": Color(0.07, 0.42, 0.66, 1.0),
				"sea_edge": Color(0.055, 0.30, 0.52, 1.0),
				"crystal_col": Color(1.0, 0.66, 0.34, 1.0),
				"lantern_col": Color(1.0, 0.74, 0.34, 1.0),
			}
		7: # 镜雪群峰: frosted snow-ivory peaks, mirror blue-white cliffs, silver-slate cobbles, arctic cobalt sea
			return {
				"name": "MirrorSnowPeaks",
				"ground_a": Color(0.88, 0.93, 0.96, 1.0),
				"ground_b": Color(0.80, 0.89, 0.93, 1.0),
				"ground_c": Color(0.93, 0.96, 0.98, 1.0),
				"rim": Color(0.68, 0.82, 0.90, 1.0),
				"cliff": Color(0.66, 0.80, 0.92, 1.0),
				"rock": Color(0.36, 0.50, 0.66, 1.0),
				"beach": Color(0.86, 0.93, 0.97, 1.0),
				"shelf": Color(0.60, 0.78, 0.90, 1.0),
				"grout": Color(0.44, 0.54, 0.66, 1.0),
				"cob_a": Color(0.68, 0.76, 0.85, 1.0),
				"cob_b": Color(0.60, 0.69, 0.79, 1.0),
				"cob_c": Color(0.73, 0.81, 0.89, 1.0),
				"curb": Color(0.42, 0.58, 0.74, 1.0),
				"pillar": Color(0.48, 0.64, 0.80, 1.0),
				"accent": Color(0.32, 0.88, 1.0, 1.0),
				"tree_a": Color(0.16, 0.44, 0.46, 1.0),
				"tree_b": Color(0.92, 0.96, 0.99, 1.0),
				"sea_shallow": Color(0.36, 0.84, 0.90, 1.0),
				"sea_mid": Color(0.11, 0.50, 0.74, 1.0),
				"sea_deep": Color(0.08, 0.36, 0.62, 1.0),
				"sea_edge": Color(0.06, 0.25, 0.49, 1.0),
				"crystal_col": Color(0.38, 0.92, 1.0, 1.0),
				"lantern_col": Color(0.62, 0.92, 1.0, 1.0),
			}
		8: # 日蚀王庭: obsidian-slate & plum-charcoal terraces, imperial gold curbs, luminous midnight-sapphire sea
			return {
				"name": "EclipseRoyalCourt",
				"ground_a": Color(0.21, 0.19, 0.27, 1.0),
				"ground_b": Color(0.17, 0.15, 0.23, 1.0),
				"ground_c": Color(0.26, 0.23, 0.33, 1.0),
				"rim": Color(0.14, 0.12, 0.20, 1.0),
				"cliff": Color(0.18, 0.16, 0.24, 1.0),
				"rock": Color(0.12, 0.11, 0.18, 1.0),
				"beach": Color(0.46, 0.40, 0.48, 1.0),
				"shelf": Color(0.28, 0.25, 0.38, 1.0),
				"grout": Color(0.22, 0.19, 0.26, 1.0),
				"cob_a": Color(0.92, 0.87, 0.76, 1.0),
				"cob_b": Color(0.72, 0.64, 0.76, 1.0),
				"cob_c": Color(0.84, 0.77, 0.64, 1.0),
				"curb": Color(0.94, 0.74, 0.24, 1.0),
				"pillar": Color(0.20, 0.18, 0.27, 1.0),
				"accent": Color(1.0, 0.78, 0.22, 1.0),
				"tree_a": Color(0.24, 0.20, 0.34, 1.0),
				"tree_b": Color(0.96, 0.76, 0.26, 1.0),
				"sea_shallow": Color(0.20, 0.60, 0.82, 1.0),
				"sea_mid": Color(0.10, 0.38, 0.68, 1.0),
				"sea_deep": Color(0.08, 0.28, 0.58, 1.0),
				"sea_edge": Color(0.065, 0.21, 0.46, 1.0),
				"crystal_col": Color(1.0, 0.76, 0.24, 1.0),
				"lantern_col": Color(1.0, 0.78, 0.26, 1.0),
			}
		_: # 110 双轨潮汐港: coastal limestone-ivory, white-chalk & marine-blue quay walls, Aegean blue-turquoise sea
			return {
				"name": "DualRailTideport",
				"ground_a": Color(0.86, 0.89, 0.91, 1.0),
				"ground_b": Color(0.79, 0.84, 0.88, 1.0),
				"ground_c": Color(0.91, 0.93, 0.94, 1.0),
				"rim": Color(0.24, 0.50, 0.74, 1.0),
				"cliff": Color(0.90, 0.93, 0.96, 1.0),
				"rock": Color(0.22, 0.42, 0.64, 1.0),
				"beach": Color(0.94, 0.92, 0.86, 1.0),
				"shelf": Color(0.68, 0.81, 0.89, 1.0),
				"grout": Color(0.48, 0.59, 0.70, 1.0),
				"cob_a": Color(0.96, 0.97, 0.98, 1.0),
				"cob_b": Color(0.85, 0.90, 0.95, 1.0),
				"cob_c": Color(0.92, 0.94, 0.96, 1.0),
				"curb": Color(0.18, 0.48, 0.78, 1.0),
				"pillar": Color(0.20, 0.50, 0.80, 1.0),
				"accent": Color(0.16, 0.56, 0.88, 1.0),
				"tree_a": Color(0.20, 0.52, 0.62, 1.0),
				"tree_b": Color(0.92, 0.95, 0.98, 1.0),
				"sea_shallow": Color(0.28, 0.85, 0.88, 1.0),
				"sea_mid": Color(0.08, 0.52, 0.78, 1.0),
				"sea_deep": Color(0.06, 0.38, 0.68, 1.0),
				"sea_edge": Color(0.05, 0.27, 0.54, 1.0),
				"crystal_col": Color(0.32, 0.84, 0.98, 1.0),
				"lantern_col": Color(1.0, 0.84, 0.44, 1.0),
			}


static func compute_expedition_cut(stage_id: int) -> Dictionary:
	var cut: Dictionary = {}
	var cells: Array[Vector2i] = []
	match stage_id:
		5:
			# 14 cells: asymmetric marshy lagoon inlets carving a soft curving cove silhouette
			cells = [
				Vector2i(-5, -5), Vector2i(-4, -5), Vector2i(-3, -5), Vector2i(-5, -4), Vector2i(-5, -3),
				Vector2i(5, -5), Vector2i(4, -5), Vector2i(5, -4), Vector2i(5, -3),
				Vector2i(5, 5), Vector2i(4, 5), Vector2i(3, 5), Vector2i(5, 4),
				Vector2i(-5, 5),
			]
		6:
			# 14 cells: breezy curving harbor bay along south/east and NW edges
			cells = [
				Vector2i(-5, -5), Vector2i(-4, -5), Vector2i(-5, -4), Vector2i(-5, -3),
				Vector2i(5, -5), Vector2i(4, -5),
				Vector2i(5, 5), Vector2i(4, 5), Vector2i(3, 5), Vector2i(5, 4), Vector2i(5, 3),
				Vector2i(-5, 5), Vector2i(-4, 5), Vector2i(-5, 4),
			]
		7:
			# 14 cells: crisp jagged alpine ridge cut diagonally across all four corners
			cells = [
				Vector2i(-5, -5), Vector2i(-4, -5), Vector2i(-3, -5), Vector2i(-5, -4),
				Vector2i(5, -5), Vector2i(4, -5), Vector2i(3, -5), Vector2i(5, -4),
				Vector2i(-5, 5), Vector2i(-4, 5), Vector2i(-5, 4), Vector2i(-5, 3),
				Vector2i(5, 5), Vector2i(4, 5),
			]
		8:
			# 16 cells: regal symmetric palace terrace corner cutouts across all four corners
			cells = [
				Vector2i(-5, -5), Vector2i(-4, -5), Vector2i(-5, -4), Vector2i(-4, -4),
				Vector2i(5, -5), Vector2i(4, -5), Vector2i(5, -4), Vector2i(4, -4),
				Vector2i(-5, 5), Vector2i(-4, 5), Vector2i(-5, 4), Vector2i(-4, 4),
				Vector2i(5, 5), Vector2i(4, 5), Vector2i(5, 4), Vector2i(4, 4),
			]
		_:
			# 12 cells (Stage 110): crisp stepped rectangular harbor dock cutouts leaving clean quay piers
			cells = [
				Vector2i(-5, -5), Vector2i(-4, -5), Vector2i(-5, -4),
				Vector2i(5, -5), Vector2i(4, -5), Vector2i(5, -4),
				Vector2i(-5, 5), Vector2i(-4, 5), Vector2i(-5, 4),
				Vector2i(5, 5), Vector2i(4, 5), Vector2i(5, 4),
			]
	for c: Vector2i in cells:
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
	var lantern_col: Color = theme["lantern_col"] as Color

	match stage_id:
		5:
			_build_stage5_firefly_cove(props_root, land_set, road_heights, pad_set, reserved,
				blockers, lantern_col, mat_timber, mat_timber_dark, mat_gold_soft,
				mat_lantern_glow, mat_shadow_disc, add_night_light_cb)
		6:
			_build_stage6_terracotta_windport(props_root, land_set, road_heights, pad_set, reserved,
				blockers, theme, lantern_col, mat_timber, mat_timber_dark, mat_gold, mat_gold_soft,
				mat_lantern_glow, mat_shadow_disc, add_night_light_cb)
		7:
			_build_stage7_mirror_snow_peaks(props_root, land_set, road_heights, pad_set, reserved,
				blockers, lantern_col, mat_timber, mat_timber_dark, mat_gold_soft,
				mat_lantern_glow, mat_shadow_disc, add_night_light_cb)
		8:
			_build_stage8_eclipse_court(props_root, land_set, road_heights, pad_set, reserved,
				blockers, lantern_col, mat_gold, mat_gold_soft,
				mat_lantern_glow, mat_shadow_disc, add_night_light_cb)
		_:
			_build_stage110_tideport(props_root, land_set, road_heights, pad_set, reserved,
				blockers, lantern_col, mat_timber, mat_timber_dark, mat_gold, mat_gold_soft,
				mat_lantern_glow, mat_shadow_disc, add_night_light_cb)

	return blockers


static func _can_place_prop(c: Vector2i, land_set: Dictionary, road_heights: Dictionary,
		pad_set: Dictionary, reserved: Dictionary, outer_only: bool = false) -> bool:
	if not land_set.has(c) or road_heights.has(c) or pad_set.has(c) or reserved.has(c):
		return false
	# Strictly protect central Star Core (0, 0) and its 4 cardinal neighbors
	if absi(c.x) + absi(c.y) <= 1:
		return false
	if outer_only and absi(c.x) < 4 and absi(c.y) < 4:
		return false
	return true


static func _emit_night_light(cb: Callable, host: Node3D, pos: Vector3, col: Color,
		energy: float, radius: float) -> void:
	if cb.is_valid():
		cb.call(host, pos, col, energy, radius)


# --- Stage 5: FireflyReedCove (萤灯苇湾) ---
static func _build_stage5_firefly_cove(props_root: Node3D, land_set: Dictionary,
		road_heights: Dictionary, pad_set: Dictionary, reserved: Dictionary,
		blockers: Array[Vector3], lantern_col: Color,
		mat_timber: StandardMaterial3D, mat_timber_dark: StandardMaterial3D,
		mat_gold_soft: StandardMaterial3D, mat_lantern_glow: StandardMaterial3D,
		mat_shadow_disc: StandardMaterial3D, add_night_light_cb: Callable) -> void:
	var mat_stalk: StandardMaterial3D = _matte(Color(0.22, 0.58, 0.36, 1.0), 0.85)
	var mat_cattail: StandardMaterial3D = _matte(Color(0.48, 0.30, 0.16, 1.0), 0.88)
	var mat_bamboo: StandardMaterial3D = _matte(Color(0.62, 0.56, 0.34, 1.0), 0.84)
	var mat_firefly: StandardMaterial3D = _emissive(Color(1.0, 0.90, 0.42, 1.0), Color(1.0, 0.82, 0.24, 1.0), 1.35, 0.20)
	var mat_lily_pad: StandardMaterial3D = _matte(Color(0.22, 0.62, 0.38, 1.0), 0.80)
	var mat_lily_petal: StandardMaterial3D = _matte(Color(0.98, 0.84, 0.86, 1.0), 0.78)

	# 1. Four outer-perimeter cattail reed clumps with arched bamboo firefly lanterns + glowing orbs
	var reed_candidates: Array[Vector2i] = [
		Vector2i(-4, -3), Vector2i(4, -3), Vector2i(-4, 4), Vector2i(4, 3),
		Vector2i(-2, -5), Vector2i(2, -5), Vector2i(-2, 5), Vector2i(2, 5),
		Vector2i(-5, 2), Vector2i(5, -2),
	]
	var reed_count: int = 0
	for i: int in range(reed_candidates.size()):
		if reed_count >= 4:
			break
		var c: Vector2i = reed_candidates[i]
		if not _can_place_prop(c, land_set, road_heights, pad_set, reserved):
			continue
		reserved[c] = true
		var clump: Node3D = Node3D.new()
		clump.name = "FireflyReedClump%d" % reed_count
		clump.position = Vector3(float(c.x) + sin(float(reed_count) * 1.9) * 0.08, 0.0,
			float(c.y) + cos(float(reed_count) * 1.7) * 0.08)
		clump.rotation.y = float(reed_count) * 1.45
		props_root.add_child(clump)
		blockers.append(Vector3(clump.position.x, clump.position.z, 0.34))

		_add_cyl(clump, "Shadow", 0.26, 0.26, 0.008, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		# 4 slender emerald cattail stalks + 2 warm brown-gold cattail heads
		_add_cyl(clump, "StalkA", 0.012, 0.020, 0.58, 6, Vector3(-0.11, 0.28, -0.05), mat_stalk, Vector3(0.10, 0.0, 0.14))
		_add_cyl(clump, "HeadA", 0.024, 0.026, 0.11, 6, Vector3(-0.15, 0.50, -0.02), mat_cattail, Vector3(0.10, 0.0, 0.14))
		_add_cyl(clump, "StalkB", 0.012, 0.019, 0.50, 6, Vector3(-0.04, 0.24, 0.09), mat_stalk, Vector3(-0.14, 0.0, 0.08))
		_add_cyl(clump, "HeadB", 0.022, 0.024, 0.10, 6, Vector3(-0.055, 0.43, 0.064), mat_cattail, Vector3(-0.14, 0.0, 0.08))
		_add_cyl(clump, "StalkC", 0.011, 0.018, 0.44, 6, Vector3(0.06, 0.21, -0.10), mat_stalk, Vector3(0.12, 0.0, -0.14))
		_add_cyl(clump, "HeadC", 0.020, 0.022, 0.09, 6, Vector3(0.084, 0.38, -0.079), mat_cattail, Vector3(0.12, 0.0, -0.14))
		_add_cyl(clump, "StalkD", 0.010, 0.016, 0.38, 6, Vector3(-0.14, 0.18, 0.06), mat_stalk, Vector3(-0.10, 0.0, 0.18))
		# Arched bamboo pole hanging a glowing honey-gold firefly lantern + lush marsh reed tuft
		_add_cyl(clump, "ReedLeafA", 0.008, 0.022, 0.56, 5, Vector3(-0.14, 0.26, 0.08), mat_stalk, Vector3(0.22, 0.3, 0.28))
		_add_cyl(clump, "ReedLeafB", 0.008, 0.022, 0.50, 5, Vector3(0.11, 0.23, -0.12), mat_stalk, Vector3(-0.24, 0.2, -0.22))
		_add_cyl(clump, "BambooPole", 0.022, 0.030, 0.72, 6, Vector3(0.04, 0.35, 0.02), mat_bamboo, Vector3(0.0, 0.0, deg_to_rad(-8.0)))
		_add_cyl(clump, "BambooArch", 0.016, 0.020, 0.20, 6, Vector3(0.16, 0.695, 0.02), mat_bamboo, Vector3(0.0, 0.0, deg_to_rad(-105.0)))
		_add_sph(clump, "FireflyLantern", 0.080, Vector3(0.22, 0.57, 0.02), mat_lantern_glow)
		_add_cyl(clump, "LanternCap", 0.016, 0.098, 0.055, 8, Vector3(0.22, 0.645, 0.02), mat_gold_soft)
		# Floating golden firefly orbs
		_add_sph(clump, "FireflyOrbA", 0.032, Vector3(-0.18, 0.70, 0.12), mat_firefly)
		_add_sph(clump, "FireflyOrbB", 0.028, Vector3(0.16, 0.44, -0.16), mat_firefly)
		_add_sph(clump, "FireflyOrbC", 0.024, Vector3(-0.04, 0.82, -0.06), mat_firefly)

		_emit_night_light(add_night_light_cb, clump, Vector3(0.22, 0.58, 0.02), lantern_col, 1.95, 4.8)
		reed_count += 1

	# 2. One extra cozy cove lantern post along the mid-outer perimeter (5th night light)
	var lamp_candidates: Array[Vector2i] = [
		Vector2i(-2, 5), Vector2i(2, -5), Vector2i(-5, 2), Vector2i(5, -2),
		Vector2i(-3, 2), Vector2i(3, -2),
	]
	for lc: Vector2i in lamp_candidates:
		if not _can_place_prop(lc, land_set, road_heights, pad_set, reserved):
			continue
		reserved[lc] = true
		var post: Node3D = Node3D.new()
		post.name = "MarshLanternPost"
		post.position = Vector3(float(lc.x), 0.0, float(lc.y))
		props_root.add_child(post)
		blockers.append(Vector3(post.position.x, post.position.z, 0.22))

		_add_cyl(post, "Shadow", 0.14, 0.14, 0.006, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_cyl(post, "Post", 0.025, 0.034, 0.62, 6, Vector3(0.0, 0.31, 0.0), mat_timber_dark)
		_add_cyl(post, "Arm", 0.018, 0.022, 0.18, 6, Vector3(0.08, 0.61, 0.0), mat_bamboo, Vector3(0.0, 0.0, deg_to_rad(78.0)))
		_add_sph(post, "Orb", 0.068, Vector3(0.14, 0.51, 0.0), mat_lantern_glow)
		_add_cyl(post, "Cap", 0.016, 0.09, 0.055, 8, Vector3(0.14, 0.58, 0.0), mat_gold_soft)
		_emit_night_light(add_night_light_cb, post, Vector3(0.14, 0.52, 0.0), lantern_col, 1.85, 4.6)
		break

	# 3. Offshore floating green lily pads with cream-pink water lilies & warm wooden marsh posts
	var lily_spots: Array[Vector3] = [
		Vector3(-5.8, SEA_LEVEL + 0.02, -3.1),
		Vector3(5.8, SEA_LEVEL + 0.02, -3.0),
		Vector3(-5.7, SEA_LEVEL + 0.02, 3.4),
		Vector3(5.8, SEA_LEVEL + 0.02, 3.5),
	]
	for i: int in range(lily_spots.size()):
		var lp: Vector3 = lily_spots[i]
		var patch: Node3D = Node3D.new()
		patch.name = "LilyPadCluster%d" % i
		patch.position = lp
		patch.rotation.y = float(i) * 1.25
		props_root.add_child(patch)

		_add_cyl(patch, "LilyPadA", 0.24, 0.25, 0.024, 10, Vector3(-0.08, 0.01, -0.04), mat_lily_pad)
		_add_cyl(patch, "LilyPadB", 0.17, 0.18, 0.022, 10, Vector3(0.20, 0.008, 0.12), mat_lily_pad)
		_add_sph(patch, "WaterLily", 0.058, Vector3(-0.06, 0.045, -0.02), mat_lily_petal)
		_add_cyl(patch, "MarshPost", 0.042, 0.054, 0.56, 7, Vector3(0.16, 0.16, -0.18), mat_timber, Vector3(0.06, 0.0, -0.05))


# --- Stage 6: TerracottaWindport (赤陶风港) ---
static func _build_stage6_terracotta_windport(props_root: Node3D, land_set: Dictionary,
		road_heights: Dictionary, pad_set: Dictionary, reserved: Dictionary,
		blockers: Array[Vector3], theme: Dictionary, lantern_col: Color,
		mat_timber: StandardMaterial3D, mat_timber_dark: StandardMaterial3D,
		mat_gold: StandardMaterial3D, mat_gold_soft: StandardMaterial3D,
		mat_lantern_glow: StandardMaterial3D, mat_shadow_disc: StandardMaterial3D,
		add_night_light_cb: Callable) -> void:
	var mat_stucco: StandardMaterial3D = _matte(Color(0.97, 0.93, 0.85, 1.0), 0.86)
	var mat_terra: StandardMaterial3D = _matte(Color(0.84, 0.41, 0.27, 1.0), 0.84)
	var mat_canvas: StandardMaterial3D = _matte(Color(0.99, 0.96, 0.89, 1.0), 0.82)
	var mat_palm_trunk: StandardMaterial3D = _matte(Color(0.58, 0.41, 0.25, 1.0), 0.88)
	var mat_palm_frond: StandardMaterial3D = _matte(Color(0.24, 0.66, 0.34, 1.0), 0.82)
	var mat_shoal: StandardMaterial3D = _matte(theme["cliff"] as Color, 0.90)

	# 1. Two iconic rotating terracotta coastal windmills on outer corners
	var mill_candidates: Array[Vector2i] = [
		Vector2i(-4, -4), Vector2i(4, -4), Vector2i(-4, 4), Vector2i(4, 4),
		Vector2i(-5, -2), Vector2i(5, -2), Vector2i(-5, 2), Vector2i(5, 2),
	]
	var mill_count: int = 0
	for i: int in range(mill_candidates.size()):
		if mill_count >= 2:
			break
		var c: Vector2i = mill_candidates[i]
		if not _can_place_prop(c, land_set, road_heights, pad_set, reserved):
			continue
		reserved[c] = true
		var mill: Node3D = Node3D.new()
		mill.name = "TerracottaWindmill%d" % mill_count
		mill.position = Vector3(float(c.x), 0.0, float(c.y))
		mill.rotation.y = deg_to_rad(35.0) if c.x < 0 else deg_to_rad(-35.0)
		props_root.add_child(mill)
		blockers.append(Vector3(mill.position.x, mill.position.z, 0.38))

		_add_cyl(mill, "Shadow", 0.32, 0.32, 0.008, 12, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_cyl(mill, "MillPlinth", 0.25, 0.28, 0.14, 10, Vector3(0.0, 0.07, 0.0), mat_terra)
		_add_cyl(mill, "MillTower", 0.165, 0.235, 0.64, 10, Vector3(0.0, 0.45, 0.0), mat_stucco)
		_add_cyl(mill, "MillRoof", 0.015, 0.225, 0.26, 10, Vector3(0.0, 0.89, 0.0), mat_terra)
		_add_sph(mill, "MillFinial", 0.044, Vector3(0.0, 1.03, 0.0), mat_gold)
		_add_box(mill, "MillDoor", Vector3(0.11, 0.20, 0.05), Vector3(0.0, 0.18, 0.22), mat_timber_dark)

		var spinner: MillSpinner = MillSpinner.new()
		spinner.name = "MillSailSpinner"
		spinner.position = Vector3(0.0, 0.67, 0.20)
		spinner.axis = Vector3.FORWARD
		spinner.speed = 1.10 if (mill_count % 2 == 0) else -0.95
		mill.add_child(spinner)

		_add_cyl(spinner, "SailHub", 0.048, 0.054, 0.09, 8, Vector3.ZERO, mat_timber_dark, Vector3(deg_to_rad(90.0), 0.0, 0.0))
		_add_box(spinner, "SparV", Vector3(0.032, 0.82, 0.026), Vector3(0.0, 0.0, 0.03), mat_timber)
		_add_box(spinner, "SparH", Vector3(0.82, 0.032, 0.026), Vector3(0.0, 0.0, 0.03), mat_timber)
		_add_box(spinner, "SailTop", Vector3(0.11, 0.29, 0.014), Vector3(0.068, 0.25, 0.036), mat_canvas)
		_add_box(spinner, "SailBot", Vector3(0.11, 0.29, 0.014), Vector3(-0.068, -0.25, 0.036), mat_canvas)
		_add_box(spinner, "SailR", Vector3(0.29, 0.11, 0.014), Vector3(0.25, -0.068, 0.036), mat_canvas)
		_add_box(spinner, "SailL", Vector3(0.29, 0.11, 0.014), Vector3(-0.25, 0.068, 0.036), mat_canvas)

		_emit_night_light(add_night_light_cb, mill, Vector3(0.0, 0.44, 0.30), lantern_col, 1.90, 4.8)
		mill_count += 1

	# 2. Three sculpted tropical palm trees on outer perimeter cells (keeping Pad 11 at (1,4) clear)
	var palm_candidates: Array[Vector2i] = [
		Vector2i(-5, 2), Vector2i(5, -3), Vector2i(-2, 5), Vector2i(-3, -5),
		Vector2i(3, -5), Vector2i(5, 2), Vector2i(-5, -2), Vector2i(2, 5),
	]
	var palm_count: int = 0
	for i: int in range(palm_candidates.size()):
		if palm_count >= 3:
			break
		var pc: Vector2i = palm_candidates[i]
		if not _can_place_prop(pc, land_set, road_heights, pad_set, reserved):
			continue
		reserved[pc] = true
		var palm: Node3D = Node3D.new()
		palm.name = "CoastalPalm%d" % palm_count
		palm.position = Vector3(float(pc.x), 0.0, float(pc.y))
		palm.rotation.y = float(palm_count) * 2.05
		props_root.add_child(palm)
		blockers.append(Vector3(palm.position.x, palm.position.z, 0.30))

		_add_cyl(palm, "Shadow", 0.24, 0.24, 0.008, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_cyl(palm, "TrunkLow", 0.044, 0.066, 0.36, 7, Vector3(0.02, 0.18, 0.0), mat_palm_trunk, Vector3(0.0, 0.0, deg_to_rad(-8.0)))
		_add_cyl(palm, "TrunkHigh", 0.032, 0.046, 0.34, 7, Vector3(0.09, 0.49, 0.0), mat_palm_trunk, Vector3(0.0, 0.0, deg_to_rad(-18.0)))
		var crown_pos: Vector3 = Vector3(0.15, 0.64, 0.0)
		_add_sph(palm, "Coconuts", 0.056, crown_pos + Vector3(0.0, -0.04, 0.0), mat_timber_dark)
		for f: int in range(5):
			var ang: float = float(f) * (TAU / 5.0)
			var f_pos: Vector3 = crown_pos + Vector3(sin(ang) * 0.16, 0.02, cos(ang) * 0.16)
			var frond: MeshInstance3D = _add_box(palm, "Frond%d" % f, Vector3(0.095, 0.024, 0.32),
				f_pos, mat_palm_frond)
			frond.rotation = Vector3(deg_to_rad(22.0), ang, 0.0)
		palm_count += 1

	# 3. Two terracotta amphora & warm harbor lamp clusters (+1 standalone lamp = 5 night lights)
	var port_lamp_candidates: Array[Vector2i] = [
		Vector2i(-3, 5), Vector2i(3, -5), Vector2i(-4, 2), Vector2i(4, -2),
		Vector2i(-2, -5), Vector2i(2, 5), Vector2i(4, 3), Vector2i(-4, -3),
	]
	var port_lamps: int = 0
	for i: int in range(port_lamp_candidates.size()):
		if port_lamps >= 3:
			break
		var lc: Vector2i = port_lamp_candidates[i]
		if not _can_place_prop(lc, land_set, road_heights, pad_set, reserved):
			continue
		reserved[lc] = true
		var lnode: Node3D = Node3D.new()
		lnode.name = "HarborLampCluster%d" % port_lamps
		lnode.position = Vector3(float(lc.x), 0.0, float(lc.y))
		lnode.rotation.y = float(port_lamps) * 1.5
		props_root.add_child(lnode)
		blockers.append(Vector3(lnode.position.x, lnode.position.z, 0.24))

		_add_cyl(lnode, "Shadow", 0.16, 0.16, 0.006, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_cyl(lnode, "Post", 0.024, 0.032, 0.56, 7, Vector3(0.0, 0.28, 0.0), mat_timber_dark)
		_add_sph(lnode, "LampOrb", 0.068, Vector3(0.0, 0.58, 0.0), mat_lantern_glow)
		_add_cyl(lnode, "LampCap", 0.018, 0.095, 0.055, 8, Vector3(0.0, 0.65, 0.0), mat_gold_soft)
		if port_lamps < 2:
			_add_cyl(lnode, "AmphoraA", 0.042, 0.062, 0.19, 8, Vector3(0.14, 0.095, 0.06), mat_terra)
			_add_cyl(lnode, "AmphoraB", 0.034, 0.050, 0.14, 8, Vector3(-0.12, 0.07, 0.10), mat_stucco)
		_emit_night_light(add_night_light_cb, lnode, Vector3(0.0, 0.60, 0.0), lantern_col, 1.85, 4.6)
		port_lamps += 1

	# 4. Offshore terracotta-sand shoal rocks & mooring pilings
	var shoal_spots: Array[Vector3] = [
		Vector3(-5.9, SEA_LEVEL + 0.08, -3.1),
		Vector3(5.9, SEA_LEVEL + 0.08, -2.8),
		Vector3(5.7, SEA_LEVEL + 0.08, 3.6),
	]
	for i: int in range(shoal_spots.size()):
		var sp: Vector3 = shoal_spots[i]
		var shoal: Node3D = Node3D.new()
		shoal.name = "WindportShoal%d" % i
		shoal.position = sp
		shoal.rotation.y = float(i) * 1.3
		props_root.add_child(shoal)
		var r_mesh: MeshInstance3D = _add_sph(shoal, "ShoalRock", 0.30, Vector3(0.0, -0.05, 0.0), mat_shoal)
		r_mesh.scale = Vector3(1.22, 0.62, 1.04)
		_add_cyl(shoal, "MooringPiling", 0.046, 0.058, 0.52, 7, Vector3(0.24, 0.10, 0.10), mat_timber)


# --- Stage 7: MirrorSnowPeaks (镜雪群峰) ---
static func _build_stage7_mirror_snow_peaks(props_root: Node3D, land_set: Dictionary,
		road_heights: Dictionary, pad_set: Dictionary, reserved: Dictionary,
		blockers: Array[Vector3], lantern_col: Color,
		mat_timber: StandardMaterial3D, mat_timber_dark: StandardMaterial3D,
		mat_gold_soft: StandardMaterial3D, mat_lantern_glow: StandardMaterial3D,
		mat_shadow_disc: StandardMaterial3D, add_night_light_cb: Callable) -> void:
	var mat_pine: StandardMaterial3D = _matte(Color(0.15, 0.42, 0.44, 1.0), 0.86)
	var mat_snow: StandardMaterial3D = _matte(Color(0.95, 0.98, 1.0, 1.0), 0.82)
	var mat_glacier: StandardMaterial3D = _matte(Color(0.58, 0.74, 0.88, 1.0), 0.84)
	var mat_ice_spire: StandardMaterial3D = _emissive(Color(0.46, 0.90, 1.0, 1.0), Color(0.24, 0.78, 1.0, 1.0), 0.75, 0.18)
	var mat_ice_tip: StandardMaterial3D = _emissive(Color(0.84, 0.98, 1.0, 1.0), Color(0.45, 0.92, 1.0, 1.0), 1.15, 0.16)
	var mat_floe: StandardMaterial3D = _matte(Color(0.84, 0.94, 0.99, 1.0), 0.65)

	# 1. Four luminous blue-ice crystal spires on outer corners + cold-blue night OmniLights
	var spire_candidates: Array[Vector2i] = [
		Vector2i(4, -4), Vector2i(-4, 4), Vector2i(-5, -2), Vector2i(5, -2),
		Vector2i(-2, -5), Vector2i(2, 5), Vector2i(-5, 2), Vector2i(4, 2),
	]
	var spire_count: int = 0
	for i: int in range(spire_candidates.size()):
		if spire_count >= 4:
			break
		var sc: Vector2i = spire_candidates[i]
		if not _can_place_prop(sc, land_set, road_heights, pad_set, reserved):
			continue
		reserved[sc] = true
		var spire: Node3D = Node3D.new()
		spire.name = "BlueIceSpire%d" % spire_count
		spire.position = Vector3(float(sc.x), 0.0, float(sc.y))
		spire.rotation.y = float(spire_count) * 1.35
		props_root.add_child(spire)
		blockers.append(Vector3(spire.position.x, spire.position.z, 0.35))

		_add_cyl(spire, "Shadow", 0.28, 0.28, 0.008, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_cyl(spire, "GlacierPlinth", 0.22, 0.27, 0.14, 6, Vector3(0.0, 0.07, 0.0), mat_glacier)
		_add_cyl(spire, "MainSpire", 0.048, 0.115, 0.64, 6, Vector3(0.0, 0.40, 0.0), mat_ice_spire)
		_add_cyl(spire, "GlowingTip", 0.008, 0.052, 0.30, 6, Vector3(0.0, 0.85, 0.0), mat_ice_tip)
		_add_cyl(spire, "SidePrismA", 0.012, 0.068, 0.44, 6, Vector3(0.13, 0.28, 0.05), mat_ice_spire, Vector3(0.16, 0.2, -0.26))
		_add_cyl(spire, "SidePrismB", 0.010, 0.056, 0.34, 6, Vector3(-0.12, 0.22, -0.06), mat_ice_spire, Vector3(-0.18, 0.4, 0.24))

		_emit_night_light(add_night_light_cb, spire, Vector3(0.0, 0.68, 0.0), lantern_col, 1.95, 5.0)
		spire_count += 1

	# 2. Four snow-draped alpine cedars on outer perimeter cells
	var cedar_candidates: Array[Vector2i] = [
		Vector2i(-2, -5), Vector2i(2, -5), Vector2i(-2, 5), Vector2i(2, 5),
		Vector2i(-5, -3), Vector2i(5, -3), Vector2i(-5, 2), Vector2i(3, 5),
	]
	var cedar_count: int = 0
	for i: int in range(cedar_candidates.size()):
		if cedar_count >= 4:
			break
		var cc: Vector2i = cedar_candidates[i]
		if not _can_place_prop(cc, land_set, road_heights, pad_set, reserved):
			continue
		reserved[cc] = true
		var cedar: Node3D = Node3D.new()
		cedar.name = "SnowCedar%d" % cedar_count
		cedar.position = Vector3(float(cc.x), 0.0, float(cc.y))
		cedar.rotation.y = float(cedar_count) * 1.15
		props_root.add_child(cedar)
		blockers.append(Vector3(cedar.position.x, cedar.position.z, 0.32))

		_add_cyl(cedar, "Shadow", 0.24, 0.24, 0.008, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_cyl(cedar, "Trunk", 0.045, 0.065, 0.24, 7, Vector3(0.0, 0.12, 0.0), mat_timber_dark)
		_add_cyl(cedar, "BoughLow", 0.08, 0.26, 0.28, 8, Vector3(0.0, 0.32, 0.0), mat_pine)
		_add_cyl(cedar, "SnowLow", 0.09, 0.23, 0.09, 8, Vector3(0.0, 0.43, 0.0), mat_snow)
		_add_cyl(cedar, "BoughMid", 0.045, 0.19, 0.24, 8, Vector3(0.0, 0.54, 0.0), mat_pine)
		_add_cyl(cedar, "SnowMid", 0.05, 0.16, 0.085, 8, Vector3(0.0, 0.63, 0.0), mat_snow)
		_add_sph(cedar, "SnowTip", 0.064, Vector3(0.0, 0.72, 0.0), mat_snow)
		cedar_count += 1

	# 3. One cozy frost-capped alpine trail lantern (5th night light)
	var lamp_candidates: Array[Vector2i] = [
		Vector2i(-1, -5), Vector2i(1, 5), Vector2i(-5, 1), Vector2i(5, -1),
		Vector2i(-2, -2), Vector2i(2, 2),
	]
	for lc: Vector2i in lamp_candidates:
		if not _can_place_prop(lc, land_set, road_heights, pad_set, reserved):
			continue
		reserved[lc] = true
		var lamp: Node3D = Node3D.new()
		lamp.name = "AlpineLantern"
		lamp.position = Vector3(float(lc.x), 0.0, float(lc.y))
		props_root.add_child(lamp)
		blockers.append(Vector3(lamp.position.x, lamp.position.z, 0.20))

		_add_cyl(lamp, "Shadow", 0.14, 0.14, 0.006, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_cyl(lamp, "Post", 0.026, 0.035, 0.58, 6, Vector3(0.0, 0.29, 0.0), mat_timber)
		_add_sph(lamp, "Orb", 0.068, Vector3(0.0, 0.60, 0.0), mat_lantern_glow)
		_add_cyl(lamp, "Cap", 0.02, 0.095, 0.06, 8, Vector3(0.0, 0.67, 0.0), mat_gold_soft)
		_add_sph(lamp, "SnowCap", 0.048, Vector3(0.0, 0.71, 0.0), mat_snow)
		_emit_night_light(add_night_light_cb, lamp, Vector3(0.0, 0.62, 0.0), lantern_col, 1.85, 4.6)
		break

	# 4. Offshore sculpted floating glacial ice floes
	var floe_spots: Array[Vector3] = [
		Vector3(-6.0, SEA_LEVEL + 0.03, -3.0),
		Vector3(6.0, SEA_LEVEL + 0.03, -2.6),
		Vector3(-5.8, SEA_LEVEL + 0.03, 3.3),
		Vector3(6.0, SEA_LEVEL + 0.03, 3.6),
		Vector3(0.3, SEA_LEVEL + 0.03, -6.1),
	]
	for i: int in range(floe_spots.size()):
		var fp: Vector3 = floe_spots[i]
		var floe: Node3D = Node3D.new()
		floe.name = "GlacialIceFloe%d" % i
		floe.position = fp
		floe.rotation.y = float(i) * 1.1
		props_root.add_child(floe)
		_add_cyl(floe, "FloeSlab", 0.40, 0.44, 0.12, 6, Vector3(0.0, 0.02, 0.0), mat_floe)
		_add_cyl(floe, "FloeRidge", 0.02, 0.14, 0.26, 5, Vector3(0.08, 0.18, -0.04), mat_ice_spire, Vector3(0.14, 0.3, -0.18))


# --- Stage 8: EclipseRoyalCourt (日蚀王庭) ---
static func _build_stage8_eclipse_court(props_root: Node3D, land_set: Dictionary,
		road_heights: Dictionary, pad_set: Dictionary, reserved: Dictionary,
		blockers: Array[Vector3], lantern_col: Color,
		mat_gold: StandardMaterial3D, mat_gold_soft: StandardMaterial3D,
		mat_lantern_glow: StandardMaterial3D, mat_shadow_disc: StandardMaterial3D,
		add_night_light_cb: Callable) -> void:
	var mat_obsidian: StandardMaterial3D = _matte(Color(0.14, 0.13, 0.20, 1.0), 0.56)
	var mat_obsidian_mid: StandardMaterial3D = _matte(Color(0.22, 0.20, 0.30, 1.0), 0.68)
	var mat_corona: StandardMaterial3D = _emissive(Color(1.0, 0.82, 0.28, 1.0), Color(1.0, 0.72, 0.16, 1.0), 1.35, 0.22)
	var mat_ember: StandardMaterial3D = _emissive(Color(1.0, 0.66, 0.18, 1.0), Color(1.0, 0.54, 0.12, 1.0), 1.45, 0.24)

	# 1. Four regal Eclipse Sun-Disc Palace Obelisks on outer palace terrace corners
	var obelisk_candidates: Array[Vector2i] = [
		Vector2i(-3, -4), Vector2i(3, -4), Vector2i(-3, 4), Vector2i(3, 4),
		Vector2i(-4, -3), Vector2i(4, 3), Vector2i(-5, -2), Vector2i(5, 2),
		Vector2i(-2, -5), Vector2i(2, 5),
	]
	var obelisk_count: int = 0
	for i: int in range(obelisk_candidates.size()):
		if obelisk_count >= 4:
			break
		var oc: Vector2i = obelisk_candidates[i]
		if not _can_place_prop(oc, land_set, road_heights, pad_set, reserved):
			continue
		reserved[oc] = true
		var ob: Node3D = Node3D.new()
		ob.name = "EclipseObelisk%d" % obelisk_count
		ob.position = Vector3(float(oc.x), 0.0, float(oc.y))
		ob.rotation.y = deg_to_rad(45.0) if ((oc.x * oc.y) > 0) else deg_to_rad(-45.0)
		props_root.add_child(ob)
		blockers.append(Vector3(ob.position.x, ob.position.z, 0.36))

		_add_cyl(ob, "Shadow", 0.29, 0.29, 0.008, 12, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_cyl(ob, "Plinth", 0.22, 0.28, 0.16, 8, Vector3(0.0, 0.08, 0.0), mat_obsidian_mid)
		_add_torus(ob, "GoldCollar", 0.14, 0.19, Vector3(0.0, 0.18, 0.0), Vector3(1.0, 0.55, 1.0), mat_gold)
		_add_cyl(ob, "Shaft", 0.072, 0.135, 0.62, 8, Vector3(0.0, 0.48, 0.0), mat_obsidian)
		# Dark obsidian eclipse sphere encircled by crossed blazing golden solar corona tori
		# so the iconic Eclipse Sun reads clearly from all 4 isometric quadrants (Q0..Q3)
		_add_sph(ob, "EclipseOrb", 0.152, Vector3(0.0, 0.94, 0.0), mat_obsidian)
		var corona_a: MeshInstance3D = _add_torus(ob, "SolarCoronaA", 0.158, 0.218,
			Vector3(0.0, 0.94, 0.0), Vector3(1.0, 0.62, 1.0), mat_corona)
		corona_a.rotation.x = deg_to_rad(90.0)
		var corona_b: MeshInstance3D = _add_torus(ob, "SolarCoronaB", 0.158, 0.214,
			Vector3(0.0, 0.94, 0.0), Vector3(1.0, 0.62, 1.0), mat_corona)
		corona_b.rotation = Vector3(deg_to_rad(90.0), deg_to_rad(90.0), 0.0)

		_emit_night_light(add_night_light_cb, ob, Vector3(0.0, 0.94, 0.0), lantern_col, 2.05, 5.2)
		obelisk_count += 1

	# 2. Four ornate obsidian-and-gold royal flame braziers with balustrade accents
	var brazier_candidates: Array[Vector2i] = [
		Vector2i(-5, -2), Vector2i(5, -2), Vector2i(-5, 2), Vector2i(5, 2),
		Vector2i(-2, -5), Vector2i(2, -5), Vector2i(-2, 5), Vector2i(2, 5),
		Vector2i(-4, 3), Vector2i(4, -3),
	]
	var brazier_count: int = 0
	for i: int in range(brazier_candidates.size()):
		if brazier_count >= 4:
			break
		var bc: Vector2i = brazier_candidates[i]
		if not _can_place_prop(bc, land_set, road_heights, pad_set, reserved):
			continue
		reserved[bc] = true
		var br: Node3D = Node3D.new()
		br.name = "RoyalBrazier%d" % brazier_count
		br.position = Vector3(float(bc.x), 0.0, float(bc.y))
		br.rotation.y = (PI * 0.5) if (absi(bc.x) > absi(bc.y)) else 0.0
		props_root.add_child(br)
		blockers.append(Vector3(br.position.x, br.position.z, 0.26))

		_add_cyl(br, "Shadow", 0.22, 0.22, 0.008, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_box(br, "BalustradeBase", Vector3(0.42, 0.14, 0.18), Vector3(0.0, 0.07, 0.0), mat_obsidian_mid)
		_add_box(br, "BalustradeTrim", Vector3(0.45, 0.04, 0.20), Vector3(0.0, 0.15, 0.0), mat_gold_soft)
		_add_cyl(br, "BrazierBowl", 0.135, 0.072, 0.22, 8, Vector3(0.0, 0.27, 0.0), mat_obsidian)
		var flame_mat: StandardMaterial3D = mat_ember if (brazier_count % 2 == 0) else mat_lantern_glow
		_add_sph(br, "FlameCore", 0.088, Vector3(0.0, 0.41, 0.0), flame_mat)
		if brazier_count == 0:
			_emit_night_light(add_night_light_cb, br, Vector3(0.0, 0.46, 0.0), lantern_col, 1.90, 4.6)
		brazier_count += 1

	# 3. Offshore obsidian-gold sunken monoliths
	var mono_spots: Array[Vector3] = [
		Vector3(-6.0, SEA_LEVEL + 0.06, -3.2),
		Vector3(6.0, SEA_LEVEL + 0.06, -3.2),
		Vector3(-6.0, SEA_LEVEL + 0.06, 3.2),
		Vector3(6.0, SEA_LEVEL + 0.06, 3.2),
	]
	for i: int in range(mono_spots.size()):
		var mp: Vector3 = mono_spots[i]
		var mono: Node3D = Node3D.new()
		mono.name = "SunkenMonolith%d" % i
		mono.position = mp
		mono.rotation = Vector3(0.14 if (i % 2 == 0) else -0.14, float(i) * 1.4, -0.12)
		props_root.add_child(mono)
		_add_box(mono, "Slab", Vector3(0.24, 0.64, 0.18), Vector3(0.0, 0.16, 0.0), mat_obsidian)
		_add_box(mono, "GoldInlay", Vector3(0.26, 0.07, 0.20), Vector3(0.0, 0.30, 0.0), mat_gold)


# --- Stage 110: DualRailTideport (双轨潮汐港) ---
static func _build_stage110_tideport(props_root: Node3D, land_set: Dictionary,
		road_heights: Dictionary, pad_set: Dictionary, reserved: Dictionary,
		blockers: Array[Vector3], lantern_col: Color,
		mat_timber: StandardMaterial3D, mat_timber_dark: StandardMaterial3D,
		mat_gold: StandardMaterial3D, mat_gold_soft: StandardMaterial3D,
		mat_lantern_glow: StandardMaterial3D, mat_shadow_disc: StandardMaterial3D,
		add_night_light_cb: Callable) -> void:
	# Strictly reserve dual sliding rail corridors `(-4,-2)..(1,-2)` and `(-1,2)..(4,2)`
	for rx: int in range(-4, 2):
		var rc_n: Vector2i = Vector2i(rx, -2)
		reserved[rc_n] = true
		blockers.append(Vector3(float(rc_n.x), float(rc_n.y), 0.45))
	for rx: int in range(-1, 5):
		var rc_s: Vector2i = Vector2i(rx, 2)
		reserved[rc_s] = true
		blockers.append(Vector3(float(rc_s.x), float(rc_s.y), 0.45))

	var mat_white: StandardMaterial3D = _matte(Color(0.95, 0.97, 0.99, 1.0), 0.78)
	var mat_blue: StandardMaterial3D = _matte(Color(0.14, 0.46, 0.80, 1.0), 0.72)
	var mat_orange: StandardMaterial3D = _matte(Color(0.88, 0.44, 0.24, 1.0), 0.82)
	var mat_buoy_red: StandardMaterial3D = _matte(Color(0.86, 0.22, 0.22, 1.0), 0.76)
	var mat_cable: StandardMaterial3D = _matte(Color(0.22, 0.26, 0.32, 1.0), 0.55)

	# 1. Three iconic white-and-Aegean-blue harbor cargo cranes strictly on outermost quay cells (abs == 5)
	var crane_spots: Array[Vector2i] = [
		Vector2i(3, -5), Vector2i(-3, 5), Vector2i(5, -3),
		Vector2i(-5, 3), Vector2i(-2, -5), Vector2i(2, 5),
	]
	var crane_count: int = 0
	for i: int in range(crane_spots.size()):
		if crane_count >= 3:
			break
		var cc: Vector2i = crane_spots[i]
		if not _can_place_prop(cc, land_set, road_heights, pad_set, reserved, true):
			continue
		reserved[cc] = true
		var crane: Node3D = Node3D.new()
		crane.name = "HarborCrane%d" % crane_count
		crane.position = Vector3(float(cc.x), 0.0, float(cc.y))
		# Point jib arm outward over the water edge (+Z faces sea)
		var yaw: float = 0.0
		if cc.y <= -4:
			yaw = PI
		elif cc.y >= 4:
			yaw = 0.0
		elif cc.x >= 4:
			yaw = PI * 0.5
		else:
			yaw = -PI * 0.5
		crane.rotation.y = yaw
		props_root.add_child(crane)
		blockers.append(Vector3(crane.position.x, crane.position.z, 0.36))

		_add_cyl(crane, "Shadow", 0.30, 0.30, 0.008, 12, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_box(crane, "QuayBase", Vector3(0.42, 0.14, 0.42), Vector3(0.0, 0.07, 0.0), mat_white)
		_add_box(crane, "CraneCab", Vector3(0.28, 0.32, 0.28), Vector3(0.0, 0.30, -0.02), mat_blue)
		_add_box(crane, "CabRoof", Vector3(0.32, 0.05, 0.32), Vector3(0.0, 0.48, -0.02), mat_white)
		_add_box(crane, "JibArm", Vector3(0.085, 0.88, 0.085), Vector3(0.0, 0.72, 0.24),
			mat_blue, Vector3(deg_to_rad(38.0), 0.0, 0.0))
		_add_box(crane, "TieBar", Vector3(0.06, 0.06, 0.34), Vector3(0.0, 0.56, -0.14), mat_white)
		_add_cyl(crane, "Cable", 0.011, 0.011, 0.42, 6, Vector3(0.0, 0.82, 0.50), mat_cable)
		var hook: MeshInstance3D = _add_torus(crane, "GoldHook", 0.028, 0.048,
			Vector3(0.0, 0.59, 0.50), Vector3(1.0, 0.65, 1.0), mat_gold)
		hook.rotation.x = deg_to_rad(90.0)
		_add_box(crane, "SlungCrate", Vector3(0.16, 0.14, 0.16), Vector3(0.0, 0.49, 0.50), mat_orange)

		_emit_night_light(add_night_light_cb, crane, Vector3(0.0, 0.66, 0.18), lantern_col, 1.90, 4.8)
		crane_count += 1

	# 2. Four neat cargo crate & container stacks tucked strictly on outermost quay edges
	var crate_spots: Array[Vector2i] = [
		Vector2i(-3, -5), Vector2i(3, 5), Vector2i(-5, 2), Vector2i(5, -2),
		Vector2i(-1, -5), Vector2i(1, 5), Vector2i(-5, -3), Vector2i(5, 3),
	]
	var crate_count: int = 0
	for i: int in range(crate_spots.size()):
		if crate_count >= 4:
			break
		var sc: Vector2i = crate_spots[i]
		if not _can_place_prop(sc, land_set, road_heights, pad_set, reserved, true):
			continue
		reserved[sc] = true
		var stack: Node3D = Node3D.new()
		stack.name = "CargoStack%d" % crate_count
		stack.position = Vector3(float(sc.x), 0.0, float(sc.y))
		stack.rotation.y = (PI * 0.5) if (absi(sc.x) > absi(sc.y)) else 0.0
		props_root.add_child(stack)
		blockers.append(Vector3(stack.position.x, stack.position.z, 0.34))

		_add_cyl(stack, "Shadow", 0.28, 0.28, 0.008, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_box(stack, "ContainerLow", Vector3(0.38, 0.22, 0.26), Vector3(0.0, 0.11, 0.0), mat_blue)
		_add_box(stack, "ContainerRib", Vector3(0.40, 0.04, 0.28), Vector3(0.0, 0.22, 0.0), mat_white)
		var top_mat: StandardMaterial3D = mat_orange if (crate_count % 2 == 0) else mat_timber
		_add_box(stack, "CrateTop", Vector3(0.24, 0.18, 0.22), Vector3(0.04, 0.33, 0.0),
			top_mat, Vector3(0.0, deg_to_rad(14.0), 0.0))
		crate_count += 1

	# 3. Two striped harbor bollard & quay lamp pairs on outermost edges (4th & 5th night lights)
	var lamp_spots: Array[Vector2i] = [
		Vector2i(0, -5), Vector2i(0, 5), Vector2i(-5, 0), Vector2i(5, 0),
		Vector2i(-2, -5), Vector2i(2, 5),
	]
	var lamp_count: int = 0
	for i: int in range(lamp_spots.size()):
		if lamp_count >= 2:
			break
		var lc: Vector2i = lamp_spots[i]
		if not _can_place_prop(lc, land_set, road_heights, pad_set, reserved, true):
			continue
		reserved[lc] = true
		var ql: Node3D = Node3D.new()
		ql.name = "QuayLampBollard%d" % lamp_count
		ql.position = Vector3(float(lc.x), 0.0, float(lc.y))
		props_root.add_child(ql)
		blockers.append(Vector3(ql.position.x, ql.position.z, 0.24))

		_add_cyl(ql, "Shadow", 0.18, 0.18, 0.006, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_cyl(ql, "BollardBlue", 0.068, 0.082, 0.16, 8, Vector3(-0.14, 0.08, 0.0), mat_blue)
		_add_cyl(ql, "BollardWhite", 0.084, 0.068, 0.07, 8, Vector3(-0.14, 0.19, 0.0), mat_white)
		_add_cyl(ql, "LampPost", 0.024, 0.034, 0.62, 7, Vector3(0.10, 0.31, 0.0), mat_white)
		_add_sph(ql, "LampGlobe", 0.068, Vector3(0.10, 0.64, 0.0), mat_lantern_glow)
		_add_cyl(ql, "LampHood", 0.018, 0.095, 0.055, 8, Vector3(0.10, 0.71, 0.0), mat_blue)
		_emit_night_light(add_night_light_cb, ql, Vector3(0.10, 0.65, 0.0), lantern_col, 1.85, 4.6)
		lamp_count += 1

	# 4. Offshore red/blue harbor navigation buoys & bundled timber pier pilings
	var buoy_spots: Array[Vector3] = [
		Vector3(-6.0, SEA_LEVEL + 0.04, -3.4),
		Vector3(6.0, SEA_LEVEL + 0.04, 3.4),
	]
	for i: int in range(buoy_spots.size()):
		var bp: Vector3 = buoy_spots[i]
		var buoy: Node3D = Node3D.new()
		buoy.name = "HarborBuoy%d" % i
		buoy.position = bp
		props_root.add_child(buoy)
		var hull_mat: StandardMaterial3D = mat_buoy_red if (i % 2 == 0) else mat_blue
		_add_cyl(buoy, "BuoyHull", 0.08, 0.18, 0.34, 10, Vector3(0.0, 0.06, 0.0), hull_mat)
		_add_cyl(buoy, "BuoyStripe", 0.125, 0.145, 0.08, 10, Vector3(0.0, 0.12, 0.0), mat_white)
		_add_sph(buoy, "BuoyBeacon", 0.046, Vector3(0.0, 0.27, 0.0), mat_lantern_glow)

	var piling_spots: Array[Vector3] = [
		Vector3(-5.9, SEA_LEVEL + 0.04, 3.1),
		Vector3(5.9, SEA_LEVEL + 0.04, -3.3),
	]
	for i: int in range(piling_spots.size()):
		var pp: Vector3 = piling_spots[i]
		var pile: Node3D = Node3D.new()
		pile.name = "DockPilings%d" % i
		pile.position = pp
		pile.rotation.y = float(i) * 1.5
		props_root.add_child(pile)
		_add_cyl(pile, "PilingA", 0.048, 0.058, 0.56, 7, Vector3(-0.07, 0.14, 0.0), mat_timber)
		_add_cyl(pile, "PilingB", 0.044, 0.054, 0.48, 7, Vector3(0.07, 0.10, 0.05), mat_timber_dark)
		_add_cyl(pile, "PilingC", 0.042, 0.052, 0.42, 7, Vector3(0.01, 0.08, -0.08), mat_timber)
		_add_torus(pile, "RopeCollar", 0.10, 0.135, Vector3(0.0, 0.24, 0.0), Vector3(1.0, 0.55, 1.0), mat_gold_soft)


# ==============================================================================
# Part B: 3 Mirage Expansion Themes (107, 108, 109)
# ==============================================================================

static func has_mirage_palette(stage_id: int) -> bool:
	return stage_id == 107 or stage_id == 108 or stage_id == 109


static func get_mirage_palette(stage_id: int) -> Dictionary:
	match stage_id:
		107: # 樱潮折桥: blush-cream walkways, sakura-pink & lacquer-vermilion, spring garden grass, cyan sea
			return {
				"name": "SakuraTideBridge",
				"style": &"sakura",
				"ivory_a": Color(0.99, 0.93, 0.94, 1.0),
				"ivory_b": Color(0.95, 0.86, 0.89, 1.0),
				"trim": Color(0.90, 0.54, 0.62, 1.0),
				"coral_main": Color(0.95, 0.67, 0.76, 1.0),
				"coral_mid": Color(0.84, 0.48, 0.58, 1.0),
				"coral_deep": Color(0.56, 0.28, 0.36, 1.0),
				"reef_base": Color(0.42, 0.22, 0.29, 1.0),
				"grass_a": Color(0.44, 0.76, 0.48, 1.0),
				"grass_b": Color(0.37, 0.70, 0.43, 1.0),
				"grass_rim": Color(0.28, 0.58, 0.36, 1.0),
				"accent": Color(0.92, 0.28, 0.26, 1.0),
				"sea_shallow": Color(0.32, 0.84, 0.84, 1.0),
				"sea_mid": Color(0.11, 0.54, 0.70, 1.0),
				"sea_deep": Color(0.08, 0.40, 0.60, 1.0),
				"sea_edge": Color(0.06, 0.29, 0.48, 1.0),
				"lantern": Color(1.0, 0.78, 0.56, 1.0),
			}
		108: # 月轮水镜: alabaster-silver walkways, silver-blue marble piers, sage-blue grass, sapphire mirror sea
			return {
				"name": "LunarMirrorSteps",
				"style": &"lunar",
				"ivory_a": Color(0.93, 0.96, 0.99, 1.0),
				"ivory_b": Color(0.84, 0.90, 0.96, 1.0),
				"trim": Color(0.72, 0.81, 0.92, 1.0),
				"coral_main": Color(0.64, 0.76, 0.90, 1.0),
				"coral_mid": Color(0.42, 0.56, 0.76, 1.0),
				"coral_deep": Color(0.24, 0.34, 0.54, 1.0),
				"reef_base": Color(0.18, 0.26, 0.42, 1.0),
				"grass_a": Color(0.40, 0.66, 0.66, 1.0),
				"grass_b": Color(0.34, 0.60, 0.62, 1.0),
				"grass_rim": Color(0.26, 0.48, 0.52, 1.0),
				"accent": Color(0.98, 0.89, 0.58, 1.0),
				"sea_shallow": Color(0.34, 0.74, 0.88, 1.0),
				"sea_mid": Color(0.13, 0.44, 0.72, 1.0),
				"sea_deep": Color(0.09, 0.32, 0.60, 1.0),
				"sea_edge": Color(0.07, 0.23, 0.48, 1.0),
				"lantern": Color(0.84, 0.92, 1.0, 1.0),
			}
		_: # 109 极光天环: polar frost-ivory walkways, glacier-teal & indigo piers, polar mint grass, arctic sea
			return {
				"name": "AuroraSkyRing",
				"style": &"aurora",
				"ivory_a": Color(0.92, 0.96, 0.98, 1.0),
				"ivory_b": Color(0.83, 0.90, 0.95, 1.0),
				"trim": Color(0.58, 0.82, 0.90, 1.0),
				"coral_main": Color(0.48, 0.78, 0.86, 1.0),
				"coral_mid": Color(0.32, 0.48, 0.74, 1.0),
				"coral_deep": Color(0.20, 0.28, 0.52, 1.0),
				"reef_base": Color(0.15, 0.21, 0.40, 1.0),
				"grass_a": Color(0.34, 0.74, 0.64, 1.0),
				"grass_b": Color(0.28, 0.68, 0.58, 1.0),
				"grass_rim": Color(0.22, 0.54, 0.48, 1.0),
				"accent": Color(0.34, 0.96, 0.78, 1.0),
				"sea_shallow": Color(0.28, 0.82, 0.86, 1.0),
				"sea_mid": Color(0.10, 0.48, 0.72, 1.0),
				"sea_deep": Color(0.08, 0.34, 0.60, 1.0),
				"sea_edge": Color(0.06, 0.24, 0.48, 1.0),
				"lantern": Color(0.54, 0.96, 0.86, 1.0),
			}


static func build_mirage_gate_structure(holder: Node3D, style: StringName, mats: Dictionary) -> bool:
	if style != &"sakura" and style != &"lunar" and style != &"aurora":
		return false

	var mat_gold: StandardMaterial3D = mats["gold"] as StandardMaterial3D
	var mat_ivory_a: StandardMaterial3D = mats["ivory_a"] as StandardMaterial3D
	var mat_coral_main: StandardMaterial3D = mats["coral_main"] as StandardMaterial3D
	var mat_coral_deep: StandardMaterial3D = mats["coral_deep"] as StandardMaterial3D

	if style == &"sakura":
		# Iconic Vermilion Torii Gate (鸟居) at z = -0.40, clear opening x in [-0.34..+0.34], y in [0..1.18]
		var mat_vermilion: StandardMaterial3D = _matte(Color(0.84, 0.21, 0.19, 1.0), 0.62)
		var mat_nemaki: StandardMaterial3D = _matte(Color(0.20, 0.20, 0.24, 1.0), 0.88)
		var mat_slate: StandardMaterial3D = _matte(Color(0.17, 0.18, 0.23, 1.0), 0.82)

		for side: float in [-1.0, 1.0]:
			var tag: String = "L" if side < 0.0 else "R"
			var px: float = side * 0.43
			_add_cyl(holder, "ToriiSock_%s" % tag, 0.082, 0.088, 0.20, 10, Vector3(px, 0.10, -0.40), mat_nemaki)
			_add_cyl(holder, "ToriiCol_%s" % tag, 0.066, 0.074, 1.24, 10, Vector3(px, 0.80, -0.40), mat_vermilion)
			_add_cyl(holder, "ToriiCollar_%s" % tag, 0.084, 0.074, 0.06, 10, Vector3(px, 1.38, -0.40), mat_vermilion)

		# Protruding lower nuki beam (bottom at y = 1.182)
		_add_box(holder, "ToriiNuki", Vector3(1.32, 0.084, 0.11), Vector3(0.0, 1.224, -0.40), mat_vermilion)
		# Sweeping upper kasagi beam + upturned eave tips + dark slate roof cap
		_add_box(holder, "ToriiKasagiMid", Vector3(1.26, 0.098, 0.16), Vector3(0.0, 1.43, -0.40), mat_vermilion)
		_add_box(holder, "ToriiRoofMid", Vector3(1.30, 0.052, 0.19), Vector3(0.0, 1.505, -0.40), mat_slate)
		for side: float in [-1.0, 1.0]:
			var tag: String = "L" if side < 0.0 else "R"
			var tilt_z: float = side * deg_to_rad(16.0)
			_add_box(holder, "ToriiEave_%s" % tag, Vector3(0.24, 0.088, 0.155),
				Vector3(side * 0.68, 1.46, -0.40), mat_vermilion, Vector3(0.0, 0.0, tilt_z))
			_add_box(holder, "ToriiRoofTip_%s" % tag, Vector3(0.26, 0.050, 0.185),
				Vector3(side * 0.69, 1.532, -0.40), mat_slate, Vector3(0.0, 0.0, tilt_z))
		# Central golden calligraphy plaque (gakuzuka)
		_add_box(holder, "ToriiPlaqueFrame", Vector3(0.18, 0.18, 0.09), Vector3(0.0, 1.325, -0.40), mat_slate)
		_add_box(holder, "ToriiPlaqueGold", Vector3(0.11, 0.125, 0.105), Vector3(0.0, 1.325, -0.40), mat_gold)
		return true

	if style == &"lunar":
		# Graceful Silver-Blue Crescent Arch (月牙门) crowned by a sculpted pale-gold crescent moon
		var mat_crescent: StandardMaterial3D = _emissive(Color(1.0, 0.92, 0.62, 1.0), Color(0.98, 0.86, 0.44, 1.0), 0.72, 0.28)
		var mat_moon_orb: StandardMaterial3D = _emissive(Color(0.76, 0.94, 1.0, 1.0), Color(0.52, 0.86, 1.0, 1.0), 1.25, 0.18)

		for side: float in [-1.0, 1.0]:
			var tag: String = "L" if side < 0.0 else "R"
			var px: float = side * 0.43
			_add_box(holder, "LunarPlinth_%s" % tag, Vector3(0.16, 0.16, 0.18), Vector3(px, 0.08, -0.40), mat_coral_deep)
			_add_cyl(holder, "LunarCol_%s" % tag, 0.066, 0.074, 1.08, 8, Vector3(px, 0.70, -0.40), mat_ivory_a)
			_add_box(holder, "LunarCap_%s" % tag, Vector3(0.17, 0.09, 0.18), Vector3(px, 1.28, -0.40), mat_coral_main)

		# Arched silver-blue lintel (clear above y = 1.18)
		_add_box(holder, "LunarLintel", Vector3(1.10, 0.10, 0.19), Vector3(0.0, 1.37, -0.40), mat_ivory_a)
		_add_box(holder, "LunarArchKey", Vector3(0.46, 0.12, 0.17), Vector3(0.0, 1.48, -0.40), mat_coral_main)
		for side: float in [-1.0, 1.0]:
			var tag: String = "L" if side < 0.0 else "R"
			_add_box(holder, "LunarArchWing_%s" % tag, Vector3(0.32, 0.085, 0.16),
				Vector3(side * 0.34, 1.44, -0.40), mat_coral_main, Vector3(0.0, 0.0, -side * deg_to_rad(14.0)))

		# Sculpted luminous pale-gold crescent moon cradling a glowing moonlit-blue orb at y = 1.72
		var arc_center: Vector3 = Vector3(0.0, 1.76, -0.40)
		var arc_r: float = 0.21
		var seg_count: int = 7
		for s: int in range(seg_count):
			var u: float = float(s) / float(seg_count - 1) # 0..1
			var ang: float = lerpf(deg_to_rad(-114.0), deg_to_rad(114.0), u)
			var mid_weight: float = 1.0 - absf(u * 2.0 - 1.0)
			var thick: float = lerpf(0.026, 0.068, mid_weight)
			var seg_pos: Vector3 = arc_center + Vector3(sin(ang) * arc_r, -cos(ang) * arc_r, 0.0)
			_add_box(holder, "CrescentArc%d" % s, Vector3(0.095, thick, 0.055),
				seg_pos, mat_crescent, Vector3(0.0, 0.0, ang))
		_add_sph(holder, "LunarMoonOrb", 0.078, Vector3(0.0, 1.74, -0.40), mat_moon_orb)
		return true

	# &"aurora": Polar Aurora Crystal Arch (极光晶门) with 7 iridescent crystal shards
	var aurora_mats: Array[StandardMaterial3D] = _make_aurora_materials()
	for side: float in [-1.0, 1.0]:
		var tag: String = "L" if side < 0.0 else "R"
		var px: float = side * 0.43
		_add_cyl(holder, "AuroraPlinth_%s" % tag, 0.082, 0.090, 0.18, 6, Vector3(px, 0.09, -0.40), mat_coral_deep)
		_add_cyl(holder, "AuroraCol_%s" % tag, 0.066, 0.076, 1.08, 6, Vector3(px, 0.72, -0.40), mat_ivory_a)
		_add_cyl(holder, "AuroraCap_%s" % tag, 0.092, 0.072, 0.10, 6, Vector3(px, 1.30, -0.40), mat_coral_main)

	_add_box(holder, "AuroraLintelLow", Vector3(1.12, 0.11, 0.20), Vector3(0.0, 1.39, -0.40), mat_ivory_a)
	_add_box(holder, "AuroraLintelTop", Vector3(0.84, 0.09, 0.16), Vector3(0.0, 1.49, -0.40), mat_coral_main)

	for i: int in range(7):
		var u: float = float(i) / 6.0 # 0..1
		var ang: float = lerpf(deg_to_rad(-54.0), deg_to_rad(54.0), u)
		var center_factor: float = 1.0 - absf(u * 2.0 - 1.0)
		var h: float = lerpf(0.24, 0.39, center_factor)
		var sx: float = sin(ang) * 0.44
		var sy: float = 1.56 + cos(ang) * 0.11 + h * 0.32
		_add_cyl(holder, "AuroraShard%d" % i, 0.012, 0.044, h, 6,
			Vector3(sx, sy, -0.40), aurora_mats[i], Vector3(0.0, 0.0, -ang * 0.65))
	return true


static func build_mirage_core_accents(shrine: Node3D, style: StringName, mats: Dictionary) -> void:
	# Strictly below y = 0.0 on the temple pedestal (zero obstruction to monster clearance)
	if style == &"sakura":
		var mat_vermilion: StandardMaterial3D = _matte(Color(0.84, 0.21, 0.19, 1.0), 0.64)
		var mat_sakura_a: StandardMaterial3D = _matte(Color(0.98, 0.72, 0.82, 1.0), 0.78)
		var mat_sakura_b: StandardMaterial3D = _matte(Color(1.0, 0.87, 0.91, 1.0), 0.78)
		_add_cyl(shrine, "SakuraLacquerEave", 0.66, 0.58, 0.085, 8, Vector3(0.0, -0.44, 0.0), mat_vermilion)
		for i: int in range(4):
			var ang: float = float(i) * (PI * 0.5) + PI * 0.25
			var bx: float = cos(ang) * 0.59
			var bz: float = sin(ang) * 0.59
			_add_sph(shrine, "SakuraSprigA%d" % i, 0.072, Vector3(bx, -0.48, bz), mat_sakura_a)
			_add_sph(shrine, "SakuraSprigB%d" % i, 0.052, Vector3(bx * 0.92, -0.53, bz * 1.06), mat_sakura_b)
	elif style == &"lunar":
		var mat_gold: StandardMaterial3D = mats["gold"] as StandardMaterial3D
		var mat_slit: StandardMaterial3D = _emissive(Color(0.76, 0.92, 1.0, 1.0), Color(0.56, 0.86, 1.0, 1.0), 1.10, 0.20)
		_add_torus(shrine, "LunarCrescentBand", 0.51, 0.57, Vector3(0.0, -0.78, 0.0), Vector3(1.0, 0.55, 1.0), mat_gold)
		for i: int in range(4):
			var ang: float = float(i) * (PI * 0.5) + PI * 0.25
			_add_box(shrine, "LunarWindowSlit%d" % i, Vector3(0.075, 0.34, 0.05),
				Vector3(sin(ang) * 0.525, -0.78, cos(ang) * 0.525), mat_slit, Vector3(0.0, ang, 0.0))
	elif style == &"aurora":
		var aurora_mats: Array[StandardMaterial3D] = _make_aurora_materials()
		for i: int in range(7):
			var ang: float = float(i) * (TAU / 7.0)
			var cx: float = sin(ang) * 0.56
			var cz: float = cos(ang) * 0.56
			_add_cyl(shrine, "AuroraCorePrism%d" % i, 0.012, 0.052, 0.24, 6,
				Vector3(cx, -0.68, cz), aurora_mats[i],
				Vector3(cos(ang) * deg_to_rad(26.0), 0.0, -sin(ang) * deg_to_rad(26.0)))


static func build_mirage_sea_accents(cluster: Node3D, idx: int, style: StringName,
		mats: Dictionary, night_light_cb: Callable) -> bool:
	if style != &"sakura" and style != &"lunar" and style != &"aurora":
		return false

	var mat_ivory_a: StandardMaterial3D = mats["ivory_a"] as StandardMaterial3D
	var mat_coral_mid: StandardMaterial3D = mats["coral_mid"] as StandardMaterial3D
	var mat_coral_deep: StandardMaterial3D = mats["coral_deep"] as StandardMaterial3D
	var mat_gold: StandardMaterial3D = mats["gold"] as StandardMaterial3D

	if style == &"sakura":
		var mat_vermilion: StandardMaterial3D = _matte(Color(0.84, 0.21, 0.19, 1.0), 0.62)
		var mat_slate: StandardMaterial3D = _matte(Color(0.18, 0.19, 0.24, 1.0), 0.84)
		var mat_cherry_bark: StandardMaterial3D = _matte(Color(0.32, 0.18, 0.18, 1.0), 0.88)
		var mat_sakura_a: StandardMaterial3D = _matte(Color(0.98, 0.72, 0.82, 1.0), 0.78)
		var mat_sakura_b: StandardMaterial3D = _matte(Color(1.0, 0.87, 0.91, 1.0), 0.78)
		var mat_petal_glow: StandardMaterial3D = mats["lantern_glow"] as StandardMaterial3D

		if idx == 1:
			# Charming miniature water-torii gate perched on the reef
			for side: float in [-1.0, 1.0]:
				var tag: String = "L" if side < 0.0 else "R"
				_add_cyl(cluster, "WaterToriiSock_%s" % tag, 0.042, 0.048, 0.10, 8, Vector3(side * 0.22, 0.05, 0.0), mat_slate)
				_add_cyl(cluster, "WaterToriiPost_%s" % tag, 0.032, 0.038, 0.60, 8, Vector3(side * 0.22, 0.34, 0.0), mat_vermilion)
			_add_box(cluster, "WaterToriiNuki", Vector3(0.66, 0.048, 0.065), Vector3(0.0, 0.50, 0.0), mat_vermilion)
			_add_box(cluster, "WaterToriiKasagi", Vector3(0.76, 0.058, 0.095), Vector3(0.0, 0.63, 0.0), mat_vermilion)
			_add_box(cluster, "WaterToriiCap", Vector3(0.80, 0.036, 0.11), Vector3(0.0, 0.675, 0.0), mat_slate)
			_add_box(cluster, "WaterToriiPlaque", Vector3(0.075, 0.09, 0.06), Vector3(0.0, 0.565, 0.0), mat_gold)
			_emit_night_light(night_light_cb, cluster, Vector3(0.0, 0.52, 0.08), Color(1.0, 0.78, 0.58, 1.0), 1.55, 4.2)
		else:
			# Gracefully leaning cherry blossom tree + lush layered pastel blossom clouds + fallen petals
			_add_cyl(cluster, "SakuraTrunkA", 0.048, 0.074, 0.50, 7, Vector3(-0.04, 0.24, 0.0),
				mat_cherry_bark, Vector3(0.08, 0.0, deg_to_rad(-16.0)))
			_add_cyl(cluster, "SakuraBranchB", 0.028, 0.046, 0.34, 6, Vector3(0.10, 0.48, 0.04),
				mat_cherry_bark, Vector3(-0.14, 0.0, deg_to_rad(-32.0)))
			_add_sph(cluster, "BlossomMain", 0.29, Vector3(0.06, 0.66, 0.02), mat_sakura_a)
			_add_sph(cluster, "BlossomSideA", 0.22, Vector3(0.27, 0.56, 0.09), mat_sakura_b)
			_add_sph(cluster, "BlossomSideB", 0.20, Vector3(-0.16, 0.55, -0.09), mat_sakura_b)
			_add_sph(cluster, "BlossomCrown", 0.19, Vector3(0.02, 0.82, -0.04), mat_sakura_a)
			_add_sph(cluster, "BlossomAccent", 0.15, Vector3(-0.06, 0.62, 0.19), mat_sakura_b)
			for p: int in range(3):
				var pang: float = float(p) * 2.1 + 0.4
				var petal: MeshInstance3D = _add_sph(cluster, "FallenPetal%d" % p, 0.036,
					Vector3(cos(pang) * 0.19, 0.02, sin(pang) * 0.19), mat_sakura_a)
				petal.scale = Vector3(1.2, 0.28, 0.9)
			if idx % 2 == 0:
				_add_sph(cluster, "SakuraLantern", 0.048, Vector3(0.18, 0.34, 0.10), mat_petal_glow)
				_emit_night_light(night_light_cb, cluster, Vector3(0.18, 0.35, 0.10), Color(1.0, 0.78, 0.58, 1.0), 1.45, 4.0)
		return true

	if style == &"lunar":
		# Slender Crescent Silver-Blue Lighthouse (~1.05 tall) crowned by a tiny golden crescent finial
		var mat_chamber: StandardMaterial3D = _emissive(Color(0.98, 0.95, 0.80, 1.0), Color(0.86, 0.92, 1.0, 1.0), 1.25, 0.20)
		var mat_crescent: StandardMaterial3D = _emissive(Color(1.0, 0.92, 0.62, 1.0), Color(0.98, 0.86, 0.44, 1.0), 0.72, 0.28)

		_add_cyl(cluster, "TowerBase", 0.145, 0.185, 0.38, 10, Vector3(0.0, 0.19, 0.0), mat_ivory_a)
		_add_cyl(cluster, "TowerBand", 0.125, 0.145, 0.22, 10, Vector3(0.0, 0.49, 0.0), mat_coral_mid)
		_add_cyl(cluster, "TowerUpper", 0.110, 0.125, 0.18, 10, Vector3(0.0, 0.69, 0.0), mat_ivory_a)
		_add_cyl(cluster, "GalleryRim", 0.152, 0.135, 0.05, 10, Vector3(0.0, 0.80, 0.0), mat_coral_deep)
		_add_cyl(cluster, "LanternChamber", 0.088, 0.094, 0.14, 10, Vector3(0.0, 0.89, 0.0), mat_chamber)
		_add_cyl(cluster, "RoofCone", 0.014, 0.125, 0.15, 10, Vector3(0.0, 1.03, 0.0), mat_coral_deep)
		# Tiny golden crescent finial
		_add_box(cluster, "FinialHornL", Vector3(0.026, 0.085, 0.024), Vector3(-0.036, 1.15, 0.0),
			mat_crescent, Vector3(0.0, 0.0, deg_to_rad(28.0)))
		_add_box(cluster, "FinialHornR", Vector3(0.026, 0.085, 0.024), Vector3(0.036, 1.15, 0.0),
			mat_crescent, Vector3(0.0, 0.0, deg_to_rad(-28.0)))
		_add_box(cluster, "FinialBase", Vector3(0.068, 0.028, 0.026), Vector3(0.0, 1.115, 0.0), mat_crescent)

		if idx % 2 == 0:
			_emit_night_light(night_light_cb, cluster, Vector3(0.0, 0.90, 0.0), Color(0.82, 0.92, 1.0, 1.0), 1.65, 4.4)
		return true

	# &"aurora": Vivid 7-color polar aurora crystal cluster on a frosted snow-ice sea-floe base
	var mat_floe: StandardMaterial3D = _matte(Color(0.88, 0.95, 0.99, 1.0), 0.64)
	var aurora_mats: Array[StandardMaterial3D] = _make_aurora_materials()
	_add_cyl(cluster, "IceFloeBase", 0.42, 0.46, 0.11, 7, Vector3(0.0, 0.02, 0.0), mat_floe)

	var main_idx: int = posmod(idx, 7)
	_add_cyl(cluster, "AuroraSpireMain", 0.016, 0.092, 0.92, 6, Vector3(0.0, 0.48, 0.0),
		aurora_mats[main_idx], Vector3(0.06, 0.0, -0.05))
	for s: int in range(6):
		var ang: float = float(s) * (TAU / 6.0) + float(idx) * 0.45
		var rad: float = 0.17 + float(s % 2) * 0.045
		var h: float = 0.42 + float((s + idx) % 3) * 0.14
		var mat_idx: int = posmod(idx + s + 1, 7)
		var tilt: float = deg_to_rad(18.0 + float(s % 3) * 6.0)
		_add_cyl(cluster, "AuroraSpire%d" % s, 0.013, 0.062, h, 6,
			Vector3(sin(ang) * rad, h * 0.46 + 0.05, cos(ang) * rad),
			aurora_mats[mat_idx],
			Vector3(cos(ang) * tilt, 0.0, -sin(ang) * tilt))

	if idx % 2 == 0:
		var glow_col: Color = Color(0.32, 0.96, 0.80, 1.0) if (idx % 4 == 0) else Color(0.56, 0.64, 1.0, 1.0)
		_emit_night_light(night_light_cb, cluster, Vector3(0.0, 0.52, 0.0), glow_col, 1.60, 4.2)
	return true


static func _make_aurora_materials() -> Array[StandardMaterial3D]:
	var hues: Array[Color] = [
		Color(0.24, 0.94, 0.62, 1.0), # Emerald
		Color(0.22, 0.90, 0.92, 1.0), # Turquoise-Cyan
		Color(0.32, 0.74, 1.00, 1.0), # Sky-Blue
		Color(0.42, 0.48, 0.98, 1.0), # Cobalt-Indigo
		Color(0.68, 0.42, 0.98, 1.0), # Polar Violet
		Color(0.94, 0.38, 0.82, 1.0), # Aurora Magenta
		Color(1.00, 0.82, 0.42, 1.0), # Polar Rose-Gold
	]
	var out: Array[StandardMaterial3D] = []
	for col: Color in hues:
		out.append(_emissive(col, col, 0.82, 0.18))
	return out


# ==============================================================================
# Headless-Safe Primitive & Material Helpers (`_fin()` on every PrimitiveMesh)
# ==============================================================================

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


static func _add_box(parent_node: Node3D, node_name: String, sz: Vector3, pos: Vector3,
		mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m: BoxMesh = BoxMesh.new()
	m.size = sz
	m.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _fin(m)
	mi.position = pos
	mi.rotation = rot
	parent_node.add_child(mi)
	return mi


static func _add_cyl(parent_node: Node3D, node_name: String, top_r: float, bot_r: float,
		h: float, segs: int, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	m.radial_segments = segs
	m.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _fin(m)
	mi.position = pos
	mi.rotation = rot
	parent_node.add_child(mi)
	return mi


static func _add_sph(parent_node: Node3D, node_name: String, r: float,
		pos: Vector3, mat: Material) -> MeshInstance3D:
	var m: SphereMesh = SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 12
	m.rings = 6
	m.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _fin(m)
	mi.position = pos
	parent_node.add_child(mi)
	return mi


static func _add_torus(parent_node: Node3D, node_name: String, inner_r: float, outer_r: float,
		pos: Vector3, scl: Vector3, mat: Material) -> MeshInstance3D:
	var m: TorusMesh = TorusMesh.new()
	m.inner_radius = inner_r
	m.outer_radius = outer_r
	m.rings = 18
	m.ring_segments = 8
	m.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _fin(m)
	mi.position = pos
	mi.scale = scl
	parent_node.add_child(mi)
	return mi
