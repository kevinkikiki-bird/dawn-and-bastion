extends RefCounted
## Monument Valley coral-blush stepped skyway & optical-illusion bridge builder
## for Event Stage 104 ("珊瑚天阶" / Coral Sky-Steps) and generic `CampaignArt.build_mirage()`.
##
## Architectural principles:
## - Strictly isolated from Stages 1-4 and 101-103 (`build`, `build_mine`, `build_expedition`).
## - Zero solid road or bridge slab ever spans any `[low_mouth, high_mouth]` pair in `gaps`.
## - Every bridge mouth terminates flush at its exact endpoint, flat-cut perpendicular to
##   travel direction, width ~0.86, with delicate inward-tucked golden alignment inlays.
## - Large open turquoise ocean beneath elevated skyways & chasms; isolated coral sea-piers,
##   arched viaduct spandrels, and compact `y = 0` terraced meadow islets for farming (>= 6 cells).

const OceanShader: Shader = preload("res://scenes/main/stylized_ocean.gdshader")
const OceanSdfHelper = preload("res://scenes/main/ocean_sdf.gd")
const ExpansionThemes = preload("res://scenes/main/campaign_expansion_themes.gd")
const ChallengeBuilders = preload("res://scenes/main/campaign_challenge_builders.gd")
const MirageStairs = preload("res://scenes/main/campaign_mirage_stairs.gd")

const DECK_WIDTH: float = 0.86
const DECK_HALF: float = 0.43
const DECK_THICK: float = 0.36
const MAX_STEP_RISE: float = 0.13
const SEA_LEVEL: float = -1.35
const PIER_BOTTOM_Y: float = -2.25


## Reusable ground-hugging elevation function matching the exact visual stair & landing geometry
## built by `_build_stair_skyway_segment`.
## - Flat landing `a.y` for `dist_along <= setback`
## - Flat landing `b.y` for `dist_along >= horiz_len - setback`
## - Linear ramp passing through the exact center of every tread (`step_rise <= 0.13`) in between.
static func stair_surface_y(a: Vector3, b: Vector3, dist_along: float, half_width: float = DECK_HALF) -> float:
	var horiz_len: float = Vector2(b.x - a.x, b.z - a.z).length()
	var dy: float = b.y - a.y
	if horiz_len < 0.001 or absf(dy) < 0.02:
		return a.y
	var setback: float = half_width if horiz_len > half_width * 2.0 + 0.20 else horiz_len * 0.32
	if dist_along <= setback:
		return a.y
	if dist_along >= horiz_len - setback:
		return b.y
	var run_len: float = maxf(0.001, horiz_len - 2.0 * setback)
	var t: float = clampf((dist_along - setback) / run_len, 0.0, 1.0)
	return a.y + dy * t


static func get_mirage_palette(stage_id: int) -> Dictionary:
	if ChallengeBuilders.has_mirage_palette(stage_id):
		return ChallengeBuilders.get_mirage_palette(stage_id)
	if ExpansionThemes.has_mirage_palette(stage_id):
		return ExpansionThemes.get_mirage_palette(stage_id)
	# 104: Coral Pink ("珊瑚天阶"), 105: Warm Gold Amber ("琥珀回廊"), 106: Celadon Jade ("翡翠三重奏").
	match stage_id:
		102, 105:
			return {
				"name": "MirageAmberGallery",
				"style": &"amber",
				"ivory_a": Color(0.97, 0.92, 0.82, 1.0),
				"ivory_b": Color(0.92, 0.85, 0.72, 1.0),
				"trim": Color(0.84, 0.67, 0.46, 1.0),
				"coral_main": Color(0.88, 0.61, 0.36, 1.0),
				"coral_mid": Color(0.76, 0.46, 0.28, 1.0),
				"coral_deep": Color(0.56, 0.30, 0.20, 1.0),
				"reef_base": Color(0.42, 0.24, 0.19, 1.0),
				"grass_a": Color(0.46, 0.68, 0.44, 1.0),
				"grass_b": Color(0.40, 0.62, 0.40, 1.0),
				"grass_rim": Color(0.32, 0.52, 0.35, 1.0),
				"accent": Color(0.98, 0.78, 0.30, 1.0),
				"sea_shallow": Color(0.30, 0.78, 0.74, 1.0),
				"sea_mid": Color(0.13, 0.48, 0.62, 1.0),
				"sea_deep": Color(0.10, 0.36, 0.54, 1.0),
				"sea_edge": Color(0.07, 0.25, 0.42, 1.0),
				"lantern": Color(1.0, 0.78, 0.34, 1.0),
			}
		103, 106:
			return {
				"name": "MirageJadeTrio",
				"style": &"jade",
				"ivory_a": Color(0.93, 0.97, 0.93, 1.0),
				"ivory_b": Color(0.85, 0.92, 0.88, 1.0),
				"trim": Color(0.56, 0.76, 0.66, 1.0),
				"coral_main": Color(0.42, 0.72, 0.58, 1.0),
				"coral_mid": Color(0.28, 0.56, 0.45, 1.0),
				"coral_deep": Color(0.18, 0.40, 0.33, 1.0),
				"reef_base": Color(0.14, 0.30, 0.26, 1.0),
				"grass_a": Color(0.38, 0.72, 0.52, 1.0),
				"grass_b": Color(0.32, 0.66, 0.47, 1.0),
				"grass_rim": Color(0.24, 0.54, 0.40, 1.0),
				"accent": Color(0.40, 0.95, 0.80, 1.0),
				"sea_shallow": Color(0.32, 0.84, 0.76, 1.0),
				"sea_mid": Color(0.11, 0.52, 0.64, 1.0),
				"sea_deep": Color(0.08, 0.39, 0.56, 1.0),
				"sea_edge": Color(0.06, 0.28, 0.45, 1.0),
				"lantern": Color(0.98, 0.86, 0.46, 1.0),
			}
		_: # 104 珊瑚天阶 (and 101 coral-pink default)
			return {
				"name": "CoralSkySteps",
				"style": &"coral",
				"ivory_a": Color(0.97, 0.93, 0.88, 1.0),
				"ivory_b": Color(0.92, 0.86, 0.80, 1.0),
				"trim": Color(0.88, 0.72, 0.68, 1.0),
				"coral_main": Color(0.90, 0.58, 0.66, 1.0),
				"coral_mid": Color(0.79, 0.44, 0.54, 1.0),
				"coral_deep": Color(0.60, 0.29, 0.39, 1.0),
				"reef_base": Color(0.44, 0.22, 0.30, 1.0),
				"grass_a": Color(0.42, 0.74, 0.52, 1.0),
				"grass_b": Color(0.36, 0.68, 0.47, 1.0),
				"grass_rim": Color(0.28, 0.56, 0.40, 1.0),
				"accent": Color(0.24, 0.88, 0.84, 1.0),
				"sea_shallow": Color(0.32, 0.84, 0.78, 1.0),
				"sea_mid": Color(0.12, 0.54, 0.64, 1.0),
				"sea_deep": Color(0.09, 0.42, 0.56, 1.0),
				"sea_edge": Color(0.065, 0.31, 0.46, 1.0),
				"lantern": Color(1.0, 0.82, 0.44, 1.0),
			}


## Builds the complete Monument Valley mirage island diorama under `built_root`.
## Returns a Dictionary containing:
## - `"water_mat"`: ShaderMaterial
## - `"farm_cells"`: Array[Vector3]
## - `"portal_veils"`: Array[Node3D]
## - `"core_crystal"`: Node3D
## - `"core_ring_outer"`: Node3D
## - `"core_ring_inner"`: Node3D
## - `"core_base_y"`: float
static func build_mirage_island(built_root: Node3D, stage_id: int, lanes: Array,
		pads: Array[Vector3], gaps: Array, is_night: bool,
		shared_mats: Dictionary, night_light_cb: Callable) -> Dictionary:
	var pal: Dictionary = get_mirage_palette(stage_id)
	var mats: Dictionary = _make_palette_materials(pal, shared_mats)

	var gap_pairs: Array[Array] = _normalize_gaps(gaps)
	var parsed: Dictionary = _extract_segments_and_mouths(lanes, gap_pairs)
	var segments: Array[Dictionary] = parsed["segments"]
	var mouths: Array[Dictionary] = parsed["mouths"]
	var entrances: Array[Dictionary] = parsed["entrances"]
	var core_pos: Vector3 = parsed["core_pos"]
	var has_core: bool = parsed["has_core"]

	# Collect footprints that actually pierce the sea (for baked OceanSdf).
	var sdf_boxes: Array[Rect2] = []
	var sdf_circles: Array[Vector3] = []

	# 1. Select independent y = 0 farmable grass pockets (guaranteed >= 6 cells, avoiding
	#    all roads, gap chasms, 4-quadrant gap projections, pads, entrances, and core).
	var farm_cells: Array[Vector3] = _select_mirage_farm_cells(
		segments, gap_pairs, pads, entrances, core_pos, has_core)

	# 2. Build skyways, stairs, arched viaducts, and isolated coral sea-piers.
	var sky_root: Node3D = Node3D.new()
	sky_root.name = "MirageSkyways"
	built_root.add_child(sky_root)
	_build_skyways_and_piers(sky_root, segments, mouths, mats, sdf_circles, night_light_cb)

	# 3. Build flush golden bridge-mouth alignment markers at every gap endpoint.
	var mouth_root: Node3D = Node3D.new()
	mouth_root.name = "BridgeMouthMarkers"
	built_root.add_child(mouth_root)
	_build_bridge_mouth_markers(mouth_root, mouths, mats)

	# 3b. Stage 202 ONLY: build 4 low cantilevered dynamic relay beacons beside each gaps[i][0].
	var relay_beacons: Array[Dictionary] = []
	if stage_id == 202:
		relay_beacons = ChallengeBuilders.build_relay_beacons(
			built_root, gap_pairs, mouths, segments, pads, mats)

	# 4. Build individual coral-pedestal tower pads at each pad's exact (x, y, z).
	var pad_root: Node3D = Node3D.new()
	pad_root.name = "MiragePads"
	built_root.add_child(pad_root)
	_build_mirage_pads(pad_root, pads, mats, sdf_circles)

	# 5. Build independent y = 0 coral-rimmed lush meadow garden islets for farm cells.
	var meadow_root: Node3D = Node3D.new()
	meadow_root.name = "MeadowGardenIslets"
	built_root.add_child(meadow_root)
	_build_meadow_islets(meadow_root, farm_cells, mats, sdf_circles, sdf_boxes)

	# 6. Build Entrance Temple Archway(s) & Elevated Star Core Sanctuary.
	var style: StringName = pal["style"] as StringName
	var lm_root: Node3D = Node3D.new()
	lm_root.name = "MirageLandmarks"
	built_root.add_child(lm_root)
	var portal_veils: Array[Node3D] = []
	for i: int in range(entrances.size()):
		var ent: Dictionary = entrances[i]
		var veil: Node3D = _build_entrance_gate(
			lm_root, "MirageGate%d" % i, ent["pos"] as Vector3, ent["fwd"] as Vector3,
			style, mats, sdf_circles, night_light_cb)
		if veil != null:
			portal_veils.append(veil)

	var core_handles: Dictionary = {}
	if has_core:
		core_handles = _build_core_sanctuary(
			lm_root, core_pos, style, mats, sdf_circles, night_light_cb)

	# 7. Distant coral/amber/jade/sakura/lunar/aurora lagoon accents well outside play footprints.
	_build_distant_sea_accents(built_root, style, segments, pads, farm_cells, mats, sdf_circles, night_light_cb)

	# 8. Build stylized turquoise sea with SDF baked purely from actual sea-pier / islet footprints
	#    so wide open ocean shimmers right beneath the outer elevated walkways!
	var water_mat: ShaderMaterial = _build_mirage_sea(
		built_root, pal, core_pos, entrances, sdf_boxes, sdf_circles, is_night)

	return {
		"water_mat": water_mat,
		"farm_cells": farm_cells,
		"portal_veils": portal_veils,
		"core_crystal": core_handles.get("crystal", null),
		"core_ring_outer": core_handles.get("ring_outer", null),
		"core_ring_inner": core_handles.get("ring_inner", null),
		"core_base_y": core_handles.get("base_y", 1.38),
		"relay_beacons": relay_beacons,
	}


static func _make_palette_materials(pal: Dictionary, shared: Dictionary) -> Dictionary:
	var accent_mat: StandardMaterial3D = _matte(pal["accent"] as Color, 0.36)
	accent_mat.emission_enabled = true
	accent_mat.emission = pal["accent"] as Color
	accent_mat.emission_energy_multiplier = 0.55

	var gold_lip: StandardMaterial3D = StandardMaterial3D.new()
	gold_lip.albedo_color = Color(0.95, 0.78, 0.34, 1.0)
	gold_lip.roughness = 0.34
	gold_lip.metallic = 0.42
	gold_lip.emission_enabled = true
	gold_lip.emission = Color(0.95, 0.74, 0.26, 1.0)
	gold_lip.emission_energy_multiplier = 0.32

	var ivory_a_col: Color = pal["ivory_a"] as Color
	var ivory_b_col: Color = pal["ivory_b"] as Color
	var trim_col: Color = pal["trim"] as Color
	var coral_main_col: Color = pal["coral_main"] as Color
	var coral_mid_col: Color = pal["coral_mid"] as Color
	var coral_deep_col: Color = pal["coral_deep"] as Color
	var reef_base_col: Color = pal["reef_base"] as Color

	var deck_rim_col: Color = trim_col.lerp(coral_mid_col, 0.45).lerp(coral_deep_col, 0.18)
	var stringer_cap_col: Color = coral_mid_col.lerp(trim_col, 0.30).lerp(coral_deep_col, 0.14)
	var tread_nosing_col: Color = coral_mid_col.lerp(coral_deep_col, 0.42)

	return {
		"ivory_a": _matte(ivory_a_col, 0.90),
		"ivory_b": _matte(ivory_b_col, 0.91),
		"trim": _matte(trim_col, 0.89),
		"coral_main": _matte(coral_main_col, 0.88),
		"coral_mid": _matte(coral_mid_col, 0.90),
		"coral_deep": _matte(coral_deep_col, 0.92),
		"reef_base": _matte(reef_base_col, 0.95),
		# Architectural stair & deck separation tones derived harmoniously from each stage palette
		"deck_rim": _matte(deck_rim_col, 0.89),
		"deck_body_hi": _matte(coral_main_col.lerp(coral_mid_col, 0.24), 0.88),
		"deck_body_lo": _matte(coral_mid_col.lerp(coral_deep_col, 0.16), 0.90),
		"slab_lo_a": _matte(ivory_a_col.lerp(trim_col, 0.14), 0.90),
		"slab_lo_b": _matte(ivory_b_col.lerp(trim_col, 0.20), 0.91),
		"stair_tread_a": _matte(ivory_a_col.lerp(trim_col, 0.18), 0.89),
		"stair_tread_b": _matte(ivory_b_col.lerp(trim_col, 0.32), 0.90),
		"tread_nosing": _matte(tread_nosing_col, 0.90),
		"stair_riser": _matte(coral_mid_col.lerp(coral_deep_col, 0.48), 0.92),
		"stringer_cheek": _matte(coral_mid_col.lerp(coral_deep_col, 0.30), 0.90),
		"stringer_cap": _matte(stringer_cap_col, 0.88),
		"soffit_shadow": _matte(coral_deep_col.lerp(reef_base_col, 0.30), 0.94),
		"landing_border": _matte(trim_col.lerp(coral_mid_col, 0.36), 0.90),
		"grass_a": _matte(pal["grass_a"] as Color, 0.90),
		"grass_b": _matte(pal["grass_b"] as Color, 0.91),
		"grass_rim": _matte(pal["grass_rim"] as Color, 0.92),
		"accent": accent_mat,
		"gold_lip": gold_lip,
		"gold": shared["gold"],
		"gold_soft": shared["gold_soft"],
		"pad_dish": shared["pad_dish"],
		"pad_stone": shared["pad_stone"],
		"portal_veil": shared["portal_veil"],
		"core_crystal": shared["core_crystal"],
		"lantern_glow": shared["lantern_glow"],
		"flower_cream": shared["flower_cream"],
		"flower_coral": shared["flower_coral"],
		"lantern_col": pal["lantern"],
	}


static func _normalize_gaps(gaps: Array) -> Array[Array]:
	var out: Array[Array] = []
	for item: Variant in gaps:
		var arr: Array = item as Array
		if arr != null and arr.size() >= 2:
			var a: Vector3 = arr[0] as Vector3
			var b: Vector3 = arr[1] as Vector3
			out.append([a, b])
	return out


static func _is_gap_pair(p: Vector3, q: Vector3, gap_pairs: Array[Array]) -> bool:
	for pair: Array in gap_pairs:
		var a: Vector3 = pair[0] as Vector3
		var b: Vector3 = pair[1] as Vector3
		if (p.distance_to(a) < 0.06 and q.distance_to(b) < 0.06) or (p.distance_to(b) < 0.06 and q.distance_to(a) < 0.06):
			return true
	return false


static func _is_gap_mouth(pt: Vector3, gap_pairs: Array[Array]) -> bool:
	for pair: Array in gap_pairs:
		if pt.distance_to(pair[0] as Vector3) < 0.06 or pt.distance_to(pair[1] as Vector3) < 0.06:
			return true
	return false


static func _pt_key(p: Vector3) -> String:
	return "%d_%d_%d" % [roundi(p.x * 100.0), roundi(p.y * 100.0), roundi(p.z * 100.0)]


static func _seg_key(a: Vector3, b: Vector3) -> String:
	var ka: String = _pt_key(a)
	var kb: String = _pt_key(b)
	return (ka + "|" + kb) if ka <= kb else (kb + "|" + ka)


static func _extract_segments_and_mouths(lanes: Array, gap_pairs: Array[Array]) -> Dictionary:
	var segments: Array[Dictionary] = []
	var seen_segs: Dictionary = {}
	var mouths: Array[Dictionary] = []
	var seen_mouths: Dictionary = {}
	var entrances: Array[Dictionary] = []
	var seen_entrances: Dictionary = {}
	var core_pos: Vector3 = Vector3.ZERO
	var has_core: bool = false

	for lane_var: Variant in lanes:
		var lane: Array = lane_var as Array
		if lane == null or lane.is_empty():
			continue
		var s0: Vector3 = lane[0] as Vector3
		var s1: Vector3 = (lane[1] as Vector3) if lane.size() >= 2 else (s0 + Vector3.RIGHT)
		var sk: String = _pt_key(s0)
		if not seen_entrances.has(sk):
			seen_entrances[sk] = true
			var efwd: Vector3 = Vector3(s1.x - s0.x, 0.0, s1.z - s0.z)
			efwd = efwd.normalized() if efwd.length_squared() > 0.0001 else Vector3.RIGHT
			entrances.append({"pos": s0, "fwd": efwd})
		if not has_core:
			core_pos = lane[lane.size() - 1] as Vector3
			has_core = true

		for i: int in range(lane.size() - 1):
			var p: Vector3 = lane[i] as Vector3
			var q: Vector3 = lane[i + 1] as Vector3
			if p.distance_to(q) < 0.01:
				continue
			if _is_gap_pair(p, q, gap_pairs):
				# Record both mouths with their exact inward solid-deck directions!
				if i - 1 >= 0:
					var prev_pt: Vector3 = lane[i - 1] as Vector3
					var d_in: Vector3 = Vector3(prev_pt.x - p.x, 0.0, prev_pt.z - p.z)
					if d_in.length_squared() > 0.0001:
						var mk: String = _pt_key(p)
						if not seen_mouths.has(mk):
							seen_mouths[mk] = true
							mouths.append({"pos": p, "inward": d_in.normalized()})
				if i + 2 < lane.size():
					var next_pt: Vector3 = lane[i + 2] as Vector3
					var d_out: Vector3 = Vector3(next_pt.x - q.x, 0.0, next_pt.z - q.z)
					if d_out.length_squared() > 0.0001:
						var mk2: String = _pt_key(q)
						if not seen_mouths.has(mk2):
							seen_mouths[mk2] = true
							mouths.append({"pos": q, "inward": d_out.normalized()})
				continue

			var key: String = _seg_key(p, q)
			if seen_segs.has(key):
				continue
			seen_segs[key] = true
			segments.append({
				"a": p,
				"b": q,
				"a_mouth": _is_gap_mouth(p, gap_pairs),
				"b_mouth": _is_gap_mouth(q, gap_pairs),
			})

	return {
		"segments": segments,
		"mouths": mouths,
		"entrances": entrances,
		"core_pos": core_pos,
		"has_core": has_core,
	}


static func _build_skyways_and_piers(root: Node3D, segments: Array[Dictionary],
		mouths: Array[Dictionary], mats: Dictionary, sdf_circles: Array[Vector3],
		night_light_cb: Callable) -> void:
	var pier_nodes: Dictionary = {}
	var mandatory_piers: Dictionary = {}
	var landing_nodes: Dictionary = {}

	# Pass 1: Collect unique stair-endpoint landings so multi-flight & flat-to-stair corners
	#         are built cleanly ONCE with zero coplanar overlap or Z-fighting.
	for seg: Dictionary in segments:
		var a: Vector3 = seg["a"] as Vector3
		var b: Vector3 = seg["b"] as Vector3
		if absf(b.y - a.y) >= 0.02:
			_register_pier_node(landing_nodes, a)
			_register_pier_node(landing_nodes, b)

	var l_idx: int = 0
	for lv: Variant in landing_nodes.values():
		var lp: Vector3 = lv as Vector3
		MirageStairs.build_corner_landing(root, "LandingNode_%d" % l_idx, lp,
			DECK_WIDTH, DECK_THICK, mats)
		l_idx += 1

	# Pass 2: Build flat skyway spans (butt-joining flush against LandingNodes) and
	#         monolithic smooth-underside staircases.
	var seg_idx: int = 0
	for seg: Dictionary in segments:
		var a: Vector3 = seg["a"] as Vector3
		var b: Vector3 = seg["b"] as Vector3
		var a_mouth: bool = seg["a_mouth"] as bool
		var b_mouth: bool = seg["b_mouth"] as bool
		var horiz: Vector3 = Vector3(b.x - a.x, 0.0, b.z - a.z)
		var horiz_len: float = horiz.length()
		if horiz_len < 0.01:
			continue
		var dir: Vector3 = horiz / horiz_len
		var dy: float = b.y - a.y

		if absf(dy) < 0.02:
			var a_landing: bool = landing_nodes.has(_pt_key(a))
			var b_landing: bool = landing_nodes.has(_pt_key(b))
			_build_flat_skyway_segment(root, "Skyway_%d" % seg_idx, a, b, dir, horiz_len,
				a_mouth, b_mouth, a_landing, b_landing, mats)
		else:
			_build_stair_skyway_segment(root, "StairRun_%d" % seg_idx, a, b, dir, horiz_len, mats)
			if not a_mouth:
				_register_pier_node(mandatory_piers, a)
			if not b_mouth:
				_register_pier_node(mandatory_piers, b)

		if not a_mouth:
			_register_pier_node(pier_nodes, a)
		if not b_mouth:
			_register_pier_node(pier_nodes, b)
		seg_idx += 1

	# Build sculpted Monument Valley isolated sea-piers at structural vertices & ALL stair landings,
	# keeping short bridge-mouth overhangs cleanly open.
	var built_piers: Array[Vector3] = []
	var mouth_positions: Array[Vector3] = []
	for m: Dictionary in mouths:
		mouth_positions.append(m["pos"] as Vector3)

	var p_idx: int = 0
	# 1. Always support every stair landing with a grounded sea-pier (unless duplicate at same XZ)
	for mv: Variant in mandatory_piers.values():
		var mp_pos: Vector3 = mv as Vector3
		var dup: bool = false
		for bp: Vector3 in built_piers:
			if Vector2(mp_pos.x - bp.x, mp_pos.z - bp.z).length() < 0.45:
				dup = true
				break
		if dup:
			continue
		_build_isolated_sea_pier(root, "StairPier_%d" % p_idx, mp_pos, mats, sdf_circles,
			(p_idx % 2 == 0) and mp_pos.y >= 1.2, night_light_cb)
		built_piers.append(mp_pos)
		p_idx += 1

	# 2. Support remaining flat skyway corners & long spans with balanced piers
	var pier_list: Array[Vector3] = []
	for pv: Variant in pier_nodes.values():
		pier_list.append(pv as Vector3)
	pier_list.sort_custom(func(u: Vector3, v: Vector3) -> bool:
		if not is_equal_approx(u.y, v.y):
			return u.y > v.y
		return u.length_squared() > v.length_squared()
	)

	for p: Vector3 in pier_list:
		var near_mouth: bool = false
		for mp: Vector3 in mouth_positions:
			var d_xz: float = Vector2(p.x - mp.x, p.z - mp.z).length()
			if d_xz < 0.85 and absf(p.y - mp.y) < 0.35:
				near_mouth = true
				break
		if near_mouth:
			continue
		var too_close: bool = false
		for bp: Vector3 in built_piers:
			if Vector2(p.x - bp.x, p.z - bp.z).length() < 1.35 and absf(p.y - bp.y) < 0.5:
				too_close = true
				break
		if too_close:
			continue

		_build_isolated_sea_pier(root, "SeaPier_%d" % p_idx, p, mats, sdf_circles,
			(p_idx % 2 == 0) and p.y >= 1.5, night_light_cb)
		built_piers.append(p)
		p_idx += 1


static func _register_pier_node(dict: Dictionary, p: Vector3) -> void:
	var k: String = _pt_key(p)
	if not dict.has(k):
		dict[k] = p


static func _build_flat_skyway_segment(root: Node3D, seg_name: String, a: Vector3, b: Vector3,
		dir: Vector3, horiz_len: float, a_mouth: bool, b_mouth: bool,
		a_landing: bool, b_landing: bool, mats: Dictionary) -> void:
	# - Bridge mouths extend by EXACTLY 0.0 so the optical cut is razor-flush at the mouth.
	# - Stair landing joints pull back by -DECK_HALF (-0.43) to butt-join cleanly against the
	#   deduplicated square LandingNode without any overlapping or coplanar faces.
	# - Regular flat-to-flat corners extend by +DECK_HALF (+0.43) for full square miters.
	var ext_a: float = 0.0 if a_mouth else (-DECK_HALF if a_landing else DECK_HALF)
	var ext_b: float = 0.0 if b_mouth else (-DECK_HALF if b_landing else DECK_HALF)
	var total_len: float = horiz_len + ext_a + ext_b
	if total_len < 0.01:
		return
	var start_pt: Vector3 = a - dir * ext_a
	var end_pt: Vector3 = b + dir * ext_b
	var center: Vector3 = (start_pt + end_pt) * 0.5

	# Tiny 1.5mm vertical separation between X-axis and Z-axis flat spans prevents coplanar Z-fighting at junctions
	var axis_eps: float = 0.0 if absf(dir.x) >= absf(dir.z) else -0.0015

	var holder: Node3D = Node3D.new()
	holder.name = seg_name
	var right_vec: Vector3 = Vector3.UP.cross(dir).normalized()
	holder.transform = Transform3D(Basis(right_vec, Vector3.UP, dir), center + Vector3(0.0, axis_eps, 0.0))
	root.add_child(holder)

	# Upper coral-ivory roadway deck body: top flush at y = 0 (local), thickness DECK_THICK
	var is_upper: bool = a.y >= 1.2
	var body_mat: StandardMaterial3D = mats["deck_body_hi"] if is_upper else mats["deck_body_lo"]
	var cap_h: float = 0.026
	var body_w: float = DECK_WIDTH - 0.016 # 0.844 -> crisp 8mm overhang reveal under exact 0.860 cap
	var body_h: float = DECK_THICK - cap_h

	# Main structural deck slab (y: -0.36 .. -0.026)
	_add_box(holder, "DeckBody", Vector3(body_w, body_h, total_len),
		Vector3(0.0, -cap_h - body_h * 0.5, 0.0), body_mat)

	# Continuous flush stepped under-cornice molding (zero hanging teeth; never protrudes past mouths)
	var trim_len: float = maxf(0.05, total_len - (0.03 if a_mouth else 0.0) - (0.03 if b_mouth else 0.0))
	var trim_z_off: float = ((0.03 if a_mouth else 0.0) - (0.03 if b_mouth else 0.0)) * 0.5
	_add_box(holder, "DeckSoffit", Vector3(DECK_WIDTH - 0.144, 0.110, trim_len),
		Vector3(0.0, -DECK_THICK - 0.055, trim_z_off), mats["soffit_shadow"])

	# Top stone coping cap flush at exact y = 0.0 and exact width 0.860 (crisp border separating
	# foreground high bridges cleanly from recessed staircases behind them!)
	_add_box(holder, "DeckTopCap", Vector3(DECK_WIDTH, cap_h, total_len),
		Vector3(0.0, -cap_h * 0.5, 0.0), mats["deck_rim"])

	# Individual carved flagstones along the walkway, pulled back cleanly from mouths and landings
	var slab_start: float = -total_len * 0.5 + (0.10 if a_mouth else (0.04 if a_landing else 0.07))
	var slab_end: float = total_len * 0.5 - (0.10 if b_mouth else (0.04 if b_landing else 0.07))
	var usable_len: float = slab_end - slab_start
	if usable_len >= 0.24:
		var count: int = maxi(1, roundi(usable_len / 0.88))
		var step: float = usable_len / float(count)
		var mat_sa: StandardMaterial3D = mats["ivory_a"] if is_upper else mats["slab_lo_a"]
		var mat_sb: StandardMaterial3D = mats["ivory_b"] if is_upper else mats["slab_lo_b"]
		for i: int in range(count):
			var zc: float = slab_start + (float(i) + 0.5) * step
			var slab_len: float = maxf(0.16, step - 0.06)
			var slab_mat: StandardMaterial3D = mat_sa if (i % 2 == 0) else mat_sb
			_add_box(holder, "Slab_%d" % i, Vector3(DECK_WIDTH - 0.14, 0.015, slab_len),
				Vector3(0.0, 0.002, zc), slab_mat)


static func _build_stair_skyway_segment(root: Node3D, seg_name: String, a: Vector3, b: Vector3,
		dir: Vector3, horiz_len: float, mats: Dictionary) -> void:
	MirageStairs.build_stair_flight(root, seg_name, a, b, dir, horiz_len,
		DECK_WIDTH, DECK_HALF, DECK_THICK, MAX_STEP_RISE, mats)


static func _build_isolated_sea_pier(root: Node3D, pier_name: String, top_pos: Vector3,
		mats: Dictionary, sdf_circles: Array[Vector3], add_lantern: bool,
		night_light_cb: Callable) -> void:
	var pier: Node3D = Node3D.new()
	pier.name = pier_name
	pier.position = Vector3(top_pos.x, 0.0, top_pos.z)
	root.add_child(pier)

	var cap_top: float = top_pos.y - DECK_THICK
	var shaft_h: float = maxf(0.6, cap_top - PIER_BOTTOM_Y)
	var shaft_mid: float = (cap_top + PIER_BOTTOM_Y) * 0.5

	# Sculpted octagonal Monument Valley capital directly beneath the deck soffit
	_add_cyl(pier, "CapitalTop", 0.36, 0.28, 0.20, 8, Vector3(0.0, cap_top - 0.08, 0.0), mats["coral_main"])
	_add_cyl(pier, "CapitalRing", 0.29, 0.26, 0.08, 8, Vector3(0.0, cap_top - 0.21, 0.0), mats["trim"])
	if top_pos.y >= 1.5:
		# Delicate Monument Valley golden waist collar on elevated sea-piers
		_add_torus(pier, "PierGoldBelt", 0.22, 0.27, Vector3(0.0, 0.38, 0.0), Vector3(1.0, 0.45, 1.0), mats["gold_soft"])
	# Slender tapered coral shaft plunging cleanly into the ocean
	_add_cyl(pier, "Shaft", 0.22, 0.28, shaft_h, 8, Vector3(0.0, shaft_mid, 0.0), mats["coral_deep"])
	# Waterline reef collar so foam hugs the pier naturally
	_add_cyl(pier, "SeaCollar", 0.36, 0.46, 0.34, 10, Vector3(0.0, SEA_LEVEL - 0.04, 0.0), mats["reef_base"])
	_add_cyl(pier, "SeaBand", 0.33, 0.36, 0.08, 10, Vector3(0.0, SEA_LEVEL + 0.12, 0.0), mats["coral_mid"])

	# Register slim pier radius in OceanSdf so delicate white foam rings form around every pier!
	sdf_circles.append(Vector3(top_pos.x, top_pos.z, 0.52))

	if add_lantern and night_light_cb.is_valid():
		# Warm golden under-arch glow on elevated piers at night
		_add_box(pier, "PierLanternGem", Vector3(0.11, 0.14, 0.11),
			Vector3(0.0, cap_top - 0.28, 0.0), mats["lantern_glow"])
		night_light_cb.call(pier, Vector3(0.0, cap_top - 0.35, 0.0), mats["lantern_col"], 1.35, 4.4)


static func _build_bridge_mouth_markers(root: Node3D, mouths: Array[Dictionary],
		mats: Dictionary) -> void:
	for i: int in range(mouths.size()):
		var m: Dictionary = mouths[i]
		var pos: Vector3 = m["pos"] as Vector3
		var inward: Vector3 = (m["inward"] as Vector3).normalized()
		var right_vec: Vector3 = Vector3.UP.cross(inward).normalized()

		var holder: Node3D = Node3D.new()
		holder.name = "MouthMarker_%d" % i
		# Local +Z points strictly INWARD onto the solid deck; Z = 0 is the exact cut plane!
		holder.transform = Transform3D(Basis(right_vec, Vector3.UP, inward), pos)
		root.add_child(holder)

		# Flush crisp golden lip threshold bar (z in [0.015 .. 0.068], never crossing z = 0!)
		_add_box(holder, "GoldLipBar", Vector3(DECK_WIDTH - 0.14, 0.014, 0.052),
			Vector3(0.0, 0.012, 0.042), mats["gold_lip"])

		# Subtle inward golden alignment chevron pointing toward the optical seam (z = 0)
		var chev_l: MeshInstance3D = _add_box(holder, "GoldChevronL", Vector3(0.17, 0.014, 0.042),
			Vector3(-0.062, 0.012, 0.185), mats["gold_lip"])
		chev_l.rotation.y = deg_to_rad(-36.0)
		var chev_r: MeshInstance3D = _add_box(holder, "GoldChevronR", Vector3(0.17, 0.014, 0.042),
			Vector3(0.062, 0.012, 0.185), mats["gold_lip"])
		chev_r.rotation.y = deg_to_rad(36.0)

		# Twin miniature golden corner lip studs tucked cleanly inside z = 0.06 at x = +-0.39
		for side: float in [-1.0, 1.0]:
			var tag: String = "L" if side < 0.0 else "R"
			_add_box(holder, "StudBase_%s" % tag, Vector3(0.075, 0.085, 0.075),
				Vector3(side * 0.39, 0.042, 0.055), mats["pad_dish"])
			_add_box(holder, "StudGold_%s" % tag, Vector3(0.055, 0.045, 0.055),
				Vector3(side * 0.39, 0.105, 0.055), mats["gold_lip"])


static func _build_mirage_pads(root: Node3D, pads: Array[Vector3], mats: Dictionary,
		sdf_circles: Array[Vector3]) -> void:
	for i: int in range(pads.size()):
		var p: Vector3 = pads[i]
		var holder: Node3D = Node3D.new()
		holder.name = "MiragePad_%d" % i
		holder.position = p
		root.add_child(holder)

		# Compact bevelled octagonal ivory-stone socket deck flush at local y = 0 (radius 0.46)
		var top_deck: MeshInstance3D = _add_cyl(holder, "TopDeck", 0.43, 0.46, 0.08, 8,
			Vector3(0.0, -0.04, 0.0), mats["ivory_a"])
		top_deck.rotation.y = PI / 8.0

		# Dark slate-teal inner dish for crisp golden '+' readability
		var dish: MeshInstance3D = _add_cyl(holder, "InnerDish", 0.33, 0.33, 0.014, 8,
			Vector3(0.0, -0.002, 0.0), mats["pad_dish"])
		dish.rotation.y = PI / 8.0

		# Golden trim ring & central golden plus sign
		_add_torus(holder, "GoldRing", 0.32, 0.365, Vector3(0.0, -0.001, 0.0),
			Vector3(1.0, 0.38, 1.0), mats["gold"])
		_add_box(holder, "PlusX", Vector3(0.24, 0.016, 0.058), Vector3(0.0, 0.009, 0.0), mats["gold"])
		_add_box(holder, "PlusZ", Vector3(0.058, 0.016, 0.24), Vector3(0.0, 0.009, 0.0), mats["gold"])

		# Stepped coral pedestal collar & slender sea-column reaching into the ocean
		var collar: MeshInstance3D = _add_cyl(holder, "CoralCollar", 0.40, 0.27, 0.24, 8,
			Vector3(0.0, -0.20, 0.0), mats["coral_main"])
		collar.rotation.y = PI / 8.0
		_add_cyl(holder, "CoralBand", 0.28, 0.25, 0.07, 8, Vector3(0.0, -0.34, 0.0), mats["trim"])

		var col_top: float = -0.36
		var col_bottom: float = PIER_BOTTOM_Y - p.y
		var col_h: float = maxf(0.5, col_top - col_bottom)
		var col_mid: float = (col_top + col_bottom) * 0.5
		var shaft: MeshInstance3D = _add_cyl(holder, "PadSeaPier", 0.17, 0.22, col_h, 8,
			Vector3(0.0, col_mid, 0.0), mats["coral_deep"])
		shaft.rotation.y = PI / 8.0

		# Waterline coral sea-skirt at world y = SEA_LEVEL
		var water_local_y: float = SEA_LEVEL - p.y
		_add_cyl(holder, "PadReefBase", 0.30, 0.40, 0.30, 10,
			Vector3(0.0, water_local_y - 0.04, 0.0), mats["reef_base"])
		sdf_circles.append(Vector3(p.x, p.z, 0.46))


static func _select_mirage_farm_cells(segments: Array[Dictionary], gap_pairs: Array[Array],
		pads: Array[Vector3], entrances: Array[Dictionary], core_pos: Vector3,
		has_core: bool) -> Array[Vector3]:
	var candidates: Array[Vector2i] = []

	for iz: int in range(-4, 5):
		for ix: int in range(-4, 5):
			var pt2: Vector2 = Vector2(float(ix), float(iz))
			if not _is_farm_cell_clear(pt2, segments, gap_pairs, pads, entrances, core_pos, has_core, 0.92, 1.12, 1.10):
				continue
			candidates.append(Vector2i(ix, iz))

	# Fallback relax slightly into [-5..5] if an unusual custom layout has fewer than 6 cells.
	if candidates.size() < 6:
		for iz: int in range(-5, 6):
			for ix: int in range(-5, 6):
				var c: Vector2i = Vector2i(ix, iz)
				if c in candidates:
					continue
				if _is_farm_cell_clear(Vector2(float(ix), float(iz)), segments, gap_pairs, pads,
						entrances, core_pos, has_core, 0.88, 1.02, 0.95):
					candidates.append(c)

	# Prefer compact 2..4 cell garden pockets first (clean terraces over isolated lone posts),
	# while guaranteeing >= 6 (target 8) valid y = 0 farm cells!
	var cand_set: Dictionary = {}
	for c: Vector2i in candidates:
		cand_set[c] = true

	var scored: Array[Dictionary] = []
	for c: Vector2i in candidates:
		var adj: int = 0
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if cand_set.has(c + d):
				adj += 1
		var dist_center: float = Vector2(float(c.x), float(c.y)).length()
		var pair_bonus: float = (4.5 + float(mini(adj, 2)) * 1.2) if adj >= 1 else 0.0
		var score: float = pair_bonus - absf(dist_center - 3.6) * 0.55
		scored.append({"cell": c, "adj": adj, "score": score})

	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)

	var chosen: Array[Vector2i] = []
	for item: Dictionary in scored:
		if chosen.size() >= 8:
			break
		if int(item["adj"]) >= 1 or chosen.size() < 6:
			chosen.append(item["cell"] as Vector2i)

	chosen.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x
	)

	var out: Array[Vector3] = []
	for c: Vector2i in chosen:
		out.append(Vector3(float(c.x), 0.0, float(c.y)))
	return out


static func _is_farm_cell_clear(pt2: Vector2, segments: Array[Dictionary], gap_pairs: Array[Array],
		pads: Array[Vector3], entrances: Array[Dictionary], core_pos: Vector3, has_core: bool,
		road_margin: float, pad_margin: float, proj_margin: float) -> bool:
	# 1. Clear of all non-gap skyway segments in XZ (avoiding both y=0 roads & y=2 overhangs)
	for seg: Dictionary in segments:
		var a: Vector3 = seg["a"] as Vector3
		var b: Vector3 = seg["b"] as Vector3
		var a2: Vector2 = Vector2(a.x, a.z)
		var b2: Vector2 = Vector2(b.x, b.z)
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(pt2, a2, b2)
		if pt2.distance_to(closest) < road_margin:
			return false

	# 2. Clear of every tower pad
	for p: Vector3 in pads:
		if pt2.distance_to(Vector2(p.x, p.z)) < pad_margin:
			return false

	# 3. Clear of every entrance portal & its back arch
	for ent: Dictionary in entrances:
		var ep: Vector3 = ent["pos"] as Vector3
		var ef: Vector3 = ent["fwd"] as Vector3
		var back: Vector2 = Vector2(ep.x - ef.x * 0.42, ep.z - ef.z * 0.42)
		if pt2.distance_to(Vector2(ep.x, ep.z)) < 0.98 or pt2.distance_to(back) < 1.05:
			return false

	# 4. Clear of Star Core sanctuary
	if has_core and pt2.distance_to(Vector2(core_pos.x, core_pos.z)) < 1.15:
		return false

	# 5. Clear of every gap segment in XZ AND its exact 4-quadrant orthographic projections!
	#    For orthographic 45/135/225/315 isometric rays, two points overlap on screen when their
	#    (x + sx*y, z + sz*y) match for (sx, sz) in {(-1,-1), (-1,+1), (+1,+1), (+1,-1)}.
	for pair: Array in gap_pairs:
		var ga: Vector3 = pair[0] as Vector3
		var gb: Vector3 = pair[1] as Vector3
		var closest_gap: Vector2 = Geometry2D.get_closest_point_to_segment(
			pt2, Vector2(ga.x, ga.z), Vector2(gb.x, gb.z))
		if pt2.distance_to(closest_gap) < 1.15:
			return false
		for q_sign: Vector2 in [Vector2(-1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, -1.0)]:
			var pa: Vector2 = Vector2(ga.x + q_sign.x * ga.y, ga.z + q_sign.y * ga.y)
			var pb: Vector2 = Vector2(gb.x + q_sign.x * gb.y, gb.z + q_sign.y * gb.y)
			if pt2.distance_to(pa) < proj_margin or pt2.distance_to(pb) < proj_margin:
				return false

	return true


static func _build_meadow_islets(root: Node3D, farm_cells: Array[Vector3], mats: Dictionary,
		sdf_circles: Array[Vector3], sdf_boxes: Array[Rect2]) -> void:
	var cell_set: Dictionary = {}
	for f: Vector3 in farm_cells:
		cell_set[Vector2i(roundi(f.x), roundi(f.z))] = true

	for i: int in range(farm_cells.size()):
		var f: Vector3 = farm_cells[i]
		var c: Vector2i = Vector2i(roundi(f.x), roundi(f.z))
		var tile: Node3D = Node3D.new()
		tile.name = "MeadowCell_%d_%d" % [c.x, c.y]
		tile.position = f
		root.add_child(tile)

		var g_mat: StandardMaterial3D = mats["grass_a"] if (posmod(c.x + c.y, 2) == 0) else mats["grass_b"]
		# Soft rounded octagonal grass cushion flush just under y = 0 (-0.13 .. -0.01) so farms sit clean
		var cap: MeshInstance3D = _add_cyl(tile, "GrassCap", 0.56, 0.59, 0.14, 12,
			Vector3(0.0, -0.08, 0.0), g_mat)
		cap.rotation.y = PI / 12.0
		# Bridge seamlessly to cardinal neighbor meadow cells if paired
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			if cell_set.has(c + dir):
				var bridge_pos: Vector3 = Vector3(float(dir.x) * 0.5, -0.082, float(dir.y) * 0.5)
				var bsize: Vector3 = Vector3(0.56, 0.138, 0.90) if dir.x != 0 else Vector3(0.90, 0.138, 0.56)
				_add_box(tile, "MeadowBridge_%d_%d" % [dir.x, dir.y], bsize, bridge_pos, g_mat)
				var rock_size: Vector3 = Vector3(0.52, 0.86, 0.78) if dir.x != 0 else Vector3(0.78, 0.86, 0.52)
				_add_box(tile, "MeadowCliffBridge_%d_%d" % [dir.x, dir.y], rock_size,
					Vector3(bridge_pos.x, -0.60, bridge_pos.z), mats["coral_mid"])
				sdf_boxes.append(Rect2(f.x + bridge_pos.x - 0.35, f.z + bridge_pos.z - 0.35, 0.70, 0.70))

		# Coral-trimmed grassy overhang & sculpted terraced coral-cliff islet dropping into the sea
		_add_cyl(tile, "GrassRim", 0.60, 0.56, 0.09, 12, Vector3(0.0, -0.18, 0.0), mats["grass_rim"])
		_add_cyl(tile, "CoralLedge", 0.54, 0.45, 0.42, 10, Vector3(0.0, -0.43, 0.0), mats["coral_main"])
		_add_cyl(tile, "CoralCliff", 0.44, 0.36, 0.72, 10, Vector3(0.0, -0.98, 0.0), mats["coral_deep"])
		_add_cyl(tile, "CoralReefFoot", 0.48, 0.62, 0.32, 12, Vector3(0.0, SEA_LEVEL - 0.04, 0.0), mats["reef_base"])

		# Tiny pastel coral-daisy petals tucked strictly on the outer bevel (r = 0.50, outside farm 0.45)
		var out_dirs: Array[Vector2i] = []
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not cell_set.has(c + d):
				out_dirs.append(d)
		if not out_dirs.is_empty():
			var d0: Vector2i = out_dirs[posmod(i, out_dirs.size())]
			var fx: float = float(d0.x) * 0.48
			var fz: float = float(d0.y) * 0.48
			_add_sph(tile, "EdgeDaisyA", 0.042, Vector3(fx, -0.015, fz), mats["flower_cream"])
			_add_sph(tile, "EdgeDaisyB", 0.036, Vector3(fx - float(d0.y) * 0.14, -0.018, fz + float(d0.x) * 0.14), mats["flower_coral"])

		sdf_circles.append(Vector3(f.x, f.z, 0.66))


static func _build_entrance_gate(root: Node3D, gate_name: String, spawn_pos: Vector3,
		fwd: Vector3, style: StringName, mats: Dictionary, sdf_circles: Array[Vector3],
		night_light_cb: Callable) -> Node3D:
	var holder: Node3D = Node3D.new()
	holder.name = gate_name
	var right_vec: Vector3 = Vector3.UP.cross(fwd).normalized()
	holder.transform = Transform3D(Basis(right_vec, Vector3.UP, fwd), spawn_pos)
	root.add_child(holder)

	# Recessed threshold medallion flush on the walkway
	_add_cyl(holder, "SpawnMedallion", 0.34, 0.37, 0.022, 16, Vector3(0.0, 0.008, 0.0), mats["pad_dish"])
	_add_torus(holder, "SpawnGoldRing", 0.27, 0.31, Vector3(0.0, 0.016, 0.0),
		Vector3(1.0, 0.35, 1.0), mats["gold_soft"])

	# Monument Valley twin-column temple arch standing cleanly behind spawn (z = -0.40)
	if not ChallengeBuilders.build_mirage_gate_structure(holder, style, mats) and not ExpansionThemes.build_mirage_gate_structure(holder, style, mats):
		for side: float in [-1.0, 1.0]:
			var tag: String = "L" if side < 0.0 else "R"
			var px: float = side * 0.42
			_add_box(holder, "GateBase_%s" % tag, Vector3(0.18, 0.16, 0.18), Vector3(px, 0.08, -0.40), mats["ivory_a"])
			_add_cyl(holder, "GateCol_%s" % tag, 0.068, 0.078, 1.12, 8, Vector3(px, 0.72, -0.40), mats["ivory_b"])
			_add_box(holder, "GateCap_%s" % tag, Vector3(0.17, 0.09, 0.17), Vector3(px, 1.31, -0.40), mats["coral_main"])

		_add_box(holder, "GateLintel", Vector3(1.12, 0.14, 0.22), Vector3(0.0, 1.42, -0.40), mats["ivory_a"])
		if style == &"amber":
			# Sun-stepped desert obelisk crown + gilded solar disc (105 Amber Gallery)
			_add_box(holder, "GateAmberStepA", Vector3(0.76, 0.11, 0.18), Vector3(0.0, 1.54, -0.40), mats["coral_main"])
			_add_box(holder, "GateAmberStepB", Vector3(0.42, 0.11, 0.14), Vector3(0.0, 1.65, -0.40), mats["trim"])
			_add_torus(holder, "GateSunHalo", 0.10, 0.145, Vector3(0.0, 1.84, -0.40), Vector3(1.0, 1.0, 0.45), mats["gold"])
			_add_sph(holder, "GateSunOrb", 0.072, Vector3(0.0, 1.84, -0.40), mats["accent"])
		elif style == &"jade":
			# Upturned celadon pagoda eaves + twin jade lotus finials (106 Jade Trio)
			_add_box(holder, "GateJadeEaveA", Vector3(1.24, 0.08, 0.24), Vector3(0.0, 1.52, -0.40), mats["coral_main"])
			_add_box(holder, "GateJadeEaveB", Vector3(0.74, 0.11, 0.18), Vector3(0.0, 1.62, -0.40), mats["coral_mid"])
			_add_cyl(holder, "GateJadeSpire", 0.022, 0.09, 0.26, 8, Vector3(0.0, 1.80, -0.40), mats["accent"])
			for side: float in [-1.0, 1.0]:
				_add_sph(holder, "GateEaveOrb_%d" % int(side), 0.048, Vector3(side * 0.58, 1.58, -0.40), mats["gold"])
		else:
			# Sculpted coral-pink stepped crown + diamond crest (104 Coral Sky-Steps)
			_add_box(holder, "GateCrown", Vector3(0.84, 0.11, 0.16), Vector3(0.0, 1.54, -0.40), mats["coral_main"])
			var crest: MeshInstance3D = _add_box(holder, "GateCrest", Vector3(0.11, 0.14, 0.11),
				Vector3(0.0, 1.69, -0.40), mats["gold"])
			crest.rotation = Vector3(0.0, deg_to_rad(45.0), deg_to_rad(45.0))

	# Subtle glowing turquoise portal veil
	var veil: MeshInstance3D = _add_box(holder, "PortalVeil", Vector3(0.66, 1.12, 0.036),
		Vector3(0.0, 0.66, -0.42), mats["portal_veil"])

	# Warm lantern glow on entrance arch at night
	_add_sph(holder, "GateLantern", 0.068, Vector3(0.0, 1.30, -0.28), mats["lantern_glow"])
	if night_light_cb.is_valid():
		night_light_cb.call(holder, Vector3(0.0, 1.26, -0.15), mats["lantern_col"], 1.9, 5.2)

	sdf_circles.append(Vector3(spawn_pos.x, spawn_pos.z, 0.56))
	return veil


static func _build_core_sanctuary(root: Node3D, core_pos: Vector3, style: StringName,
		mats: Dictionary, sdf_circles: Array[Vector3], night_light_cb: Callable) -> Dictionary:
	var shrine: Node3D = Node3D.new()
	shrine.name = "StarCoreSanctuary"
	shrine.position = core_pos
	root.add_child(shrine)

	# Flush astrolabe plinth on the upper walkway surface (clear of walking monsters)
	_add_cyl(shrine, "CorePlinth", 0.41, 0.45, 0.055, 8, Vector3(0.0, 0.025, 0.0), mats["pad_dish"])
	_add_torus(shrine, "CoreGoldRim", 0.35, 0.405, Vector3(0.0, 0.056, 0.0),
		Vector3(1.0, 0.42, 1.0), mats["gold"])

	# Low corner beads leaving all 4 quadrant sightlines clean
	for i: int in range(4):
		var ang: float = float(i) * (PI * 0.5) + PI * 0.25
		_add_box(shrine, "CornerStud%d" % i, Vector3(0.06, 0.065, 0.06),
			Vector3(cos(ang) * 0.40, 0.068, sin(ang) * 0.40), mats["gold"])

	# Tiered Monument Valley temple pedestal descending from core_pos.y into the turquoise sea
	var seg_count: int = 6 if style == &"jade" else 8
	_add_cyl(shrine, "TempleDeck", 0.62, 0.56, 0.36, seg_count, Vector3(0.0, -0.19, 0.0), mats["coral_main"])
	_add_cyl(shrine, "TempleTrimA", 0.58, 0.52, 0.12, seg_count, Vector3(0.0, -0.43, 0.0), mats["trim"])
	_add_cyl(shrine, "TempleTierMid", 0.48, 0.54, 1.35, seg_count, Vector3(0.0, -1.16, 0.0), mats["coral_mid"])
	if style == &"amber":
		_add_torus(shrine, "AmberBelt", 0.50, 0.57, Vector3(0.0, -0.78, 0.0), Vector3(1.0, 0.55, 1.0), mats["gold"])
	elif style == &"jade":
		_add_cyl(shrine, "JadeEaveMid", 0.66, 0.56, 0.12, 6, Vector3(0.0, -0.68, 0.0), mats["coral_main"])
	else:
		ChallengeBuilders.build_mirage_core_accents(shrine, style, mats)
		ExpansionThemes.build_mirage_core_accents(shrine, style, mats)
	_add_cyl(shrine, "TempleTierDeep", 0.56, 0.64, 1.65, seg_count, Vector3(0.0, -2.65, 0.0), mats["coral_deep"])
	_add_cyl(shrine, "TempleReef", 0.72, 0.88, 0.42, 12,
		Vector3(0.0, SEA_LEVEL - core_pos.y - 0.05, 0.0), mats["reef_base"])

	# Decorative recessed temple niches around the upper temple tier (purely below road)
	for i: int in range(4):
		var a: float = float(i) * (PI * 0.5)
		var niche: MeshInstance3D = _add_box(shrine, "TempleNiche%d" % i,
			Vector3(0.18, 0.46, 0.06),
			Vector3(sin(a) * 0.49, -0.92, cos(a) * 0.49), mats["accent"])
		niche.rotation.y = a

	# Elevated Star Core diamond & twin rotating astrolabe rings at y = +1.38 above road
	# (leaves full vertical clearance for approaching monsters up to height ~0.95 in Q0..Q3!)
	var base_y: float = 1.38
	var ring_outer: MeshInstance3D = _add_torus(shrine, "AstrolabeOuter", 0.34, 0.375,
		Vector3(0.0, base_y, 0.0), Vector3.ONE, mats["gold"])
	ring_outer.rotation = Vector3(deg_to_rad(62.0), 0.0, deg_to_rad(18.0))

	var ring_inner: MeshInstance3D = _add_torus(shrine, "AstrolabeInner", 0.24, 0.27,
		Vector3(0.0, base_y, 0.0), Vector3.ONE, mats["gold_soft"])
	ring_inner.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(25.0), 0.0)

	var crystal: MeshInstance3D = _add_box(shrine, "StarCoreCrystal", Vector3(0.30, 0.46, 0.30),
		Vector3(0.0, base_y, 0.0), mats["core_crystal"])
	crystal.rotation = Vector3(deg_to_rad(35.0), deg_to_rad(45.0), deg_to_rad(35.0))

	if night_light_cb.is_valid():
		night_light_cb.call(shrine, Vector3(0.0, base_y + 0.15, 0.0), Color(0.42, 0.90, 1.0), 2.5, 6.2)

	sdf_circles.append(Vector3(core_pos.x, core_pos.z, 0.88))
	return {
		"crystal": crystal,
		"ring_outer": ring_outer,
		"ring_inner": ring_inner,
		"base_y": base_y,
	}


static func _build_distant_sea_accents(built_root: Node3D, style: StringName,
		segments: Array[Dictionary], pads: Array[Vector3], farm_cells: Array[Vector3],
		mats: Dictionary, sdf_circles: Array[Vector3], night_light_cb: Callable) -> void:
	var coast_root: Node3D = Node3D.new()
	coast_root.name = "MirageLagoonAccents"
	built_root.add_child(coast_root)

	# Sculptural themed lagoon accents tucked purely in the outer sea (never near walkways/farms/gaps)
	var is_expansion: bool = style == &"sakura" or style == &"lunar" or style == &"aurora" or style == &"relay"
	var candidate_spots: Array[Vector3] = [
		Vector3(-5.8, SEA_LEVEL + 0.06, -1.6),
		Vector3(-5.5, SEA_LEVEL + 0.06, 2.8),
		Vector3(5.6, SEA_LEVEL + 0.06, -2.2),
		Vector3(5.5, SEA_LEVEL + 0.06, 1.2),
		Vector3(1.6, SEA_LEVEL + 0.06, -5.6),
		Vector3(-0.6, SEA_LEVEL + 0.06, 5.5),
	]
	if is_expansion:
		candidate_spots = [
			Vector3(-6.2, SEA_LEVEL + 0.06, -2.1),
			Vector3(-5.9, SEA_LEVEL + 0.06, 2.6),
			Vector3(6.1, SEA_LEVEL + 0.06, -2.3),
			Vector3(6.0, SEA_LEVEL + 0.06, 1.9),
			Vector3(2.2, SEA_LEVEL + 0.06, -6.1),
			Vector3(-2.5, SEA_LEVEL + 0.06, -6.1),
			Vector3(-1.8, SEA_LEVEL + 0.06, 6.2),
			Vector3(3.6, SEA_LEVEL + 0.06, 6.0),
		]
	var placed: int = 0
	for i: int in range(candidate_spots.size()):
		if is_expansion and placed >= 5:
			break
		var rp: Vector3 = candidate_spots[i]
		var r2: Vector2 = Vector2(rp.x, rp.z)
		var blocked: bool = false
		for p: Vector3 in pads:
			if r2.distance_to(Vector2(p.x, p.z)) < 1.35:
				blocked = true
				break
		if not blocked:
			for f: Vector3 in farm_cells:
				if r2.distance_to(Vector2(f.x, f.z)) < 1.35:
					blocked = true
					break
		if not blocked:
			for seg: Dictionary in segments:
				var a: Vector3 = seg["a"] as Vector3
				var b: Vector3 = seg["b"] as Vector3
				var cp: Vector2 = Geometry2D.get_closest_point_to_segment(r2, Vector2(a.x, a.z), Vector2(b.x, b.z))
				if r2.distance_to(cp) < 1.35:
					blocked = true
					break
		if blocked:
			continue

		var cluster: Node3D = Node3D.new()
		cluster.name = "LagoonAccent_%d" % placed
		cluster.position = rp
		cluster.rotation.y = float(placed) * 1.18
		coast_root.add_child(cluster)

		_add_cyl(cluster, "Base", 0.28, 0.42, 0.34, 10, Vector3(0.0, -0.16, 0.0), mats["reef_base"])
		if ChallengeBuilders.build_mirage_sea_accents(cluster, placed, style, mats, night_light_cb):
			pass
		elif ExpansionThemes.build_mirage_sea_accents(cluster, placed, style, mats, night_light_cb):
			pass
		elif style == &"amber":
			# Stepped sandstone sea-obelisk & glowing amber prism (105 Amber Gallery)
			_add_cyl(cluster, "ObeliskA", 0.04, 0.14, 0.48, 4, Vector3(0.0, 0.20, 0.0), mats["coral_main"])
			var cr: MeshInstance3D = _add_box(cluster, "AmberShard", Vector3(0.11, 0.22, 0.11),
				Vector3(0.14, 0.12, 0.06), mats["accent"])
			cr.rotation = Vector3(0.22, 0.4, -0.28)
			_add_cyl(cluster, "AmberCap", 0.08, 0.11, 0.06, 4, Vector3(0.0, 0.44, 0.0), mats["gold"])
		elif style == &"jade":
			# Hexagonal jade lantern monolith & glowing celadon crystal cluster (106 Jade Trio)
			_add_cyl(cluster, "JadeSpireA", 0.05, 0.13, 0.46, 6, Vector3(0.0, 0.19, 0.0), mats["coral_main"])
			var cr_j: MeshInstance3D = _add_cyl(cluster, "JadeCrystalA", 0.02, 0.085, 0.32, 6,
				Vector3(0.15, 0.14, 0.05), mats["accent"])
			cr_j.rotation = Vector3(-0.18, 0.0, -0.32)
			var cr_k: MeshInstance3D = _add_cyl(cluster, "JadeCrystalB", 0.02, 0.065, 0.24, 6,
				Vector3(-0.12, 0.10, -0.07), mats["trim"])
			cr_k.rotation = Vector3(0.20, 0.0, 0.26)
		else:
			# Sculpted branching coral cluster with pastel bulbs (104 Coral Sky-Steps)
			var br_a: MeshInstance3D = _add_cyl(cluster, "BranchA", 0.048, 0.092, 0.38, 7,
				Vector3(0.0, 0.16, 0.0), mats["coral_main"])
			br_a.rotation = Vector3(0.18, 0.0, -0.14)
			var br_b: MeshInstance3D = _add_cyl(cluster, "BranchB", 0.042, 0.076, 0.30, 7,
				Vector3(0.15, 0.12, 0.07), mats["trim"])
			br_b.rotation = Vector3(-0.22, 0.0, -0.26)
			var br_c: MeshInstance3D = _add_cyl(cluster, "BranchC", 0.036, 0.068, 0.25, 7,
				Vector3(-0.12, 0.10, -0.09), mats["coral_mid"])
			br_c.rotation = Vector3(0.14, 0.0, 0.24)
			_add_sph(cluster, "BulbA", 0.068, Vector3(-0.04, 0.35, 0.07), mats["coral_main"])
			_add_sph(cluster, "BulbB", 0.056, Vector3(0.22, 0.25, 0.02), mats["trim"])
		sdf_circles.append(Vector3(rp.x, rp.z, 0.46))
		placed += 1


static func _build_mirage_sea(built_root: Node3D, pal: Dictionary, core_pos: Vector3,
		entrances: Array[Dictionary], sdf_boxes: Array[Rect2], sdf_circles: Array[Vector3],
		is_night: bool) -> ShaderMaterial:
	var coast_tex: ImageTexture = OceanSdfHelper.bake(sdf_boxes, sdf_circles, 16.0, 8.0, 128)

	var water_mat: ShaderMaterial = ShaderMaterial.new()
	water_mat.shader = OceanShader
	water_mat.set_shader_parameter("coast_sdf", coast_tex)
	water_mat.set_shader_parameter("sdf_bounds_half", 16.0)
	water_mat.set_shader_parameter("sdf_max_dist", 8.0)
	water_mat.set_shader_parameter("use_coast_sdf", 1.0)
	water_mat.set_shader_parameter("island_center", Vector2(0.0, 0.0))
	water_mat.set_shader_parameter("deep_radius", 10.6)
	water_mat.set_shader_parameter("night_mix", 1.0 if is_night else 0.0)
	water_mat.set_shader_parameter("day_shallow", pal["sea_shallow"] as Color)
	water_mat.set_shader_parameter("day_shoal_mid", (pal["sea_shallow"] as Color).lerp(pal["sea_mid"] as Color, 0.46))
	water_mat.set_shader_parameter("day_mid", pal["sea_mid"] as Color)
	water_mat.set_shader_parameter("day_deep", pal["sea_deep"] as Color)
	water_mat.set_shader_parameter("day_edge", pal["sea_edge"] as Color)

	var ent_pos: Vector3 = (entrances[0]["pos"] as Vector3) if not entrances.is_empty() else Vector3(-4.0, 0.0, 0.0)
	water_mat.set_shader_parameter("warm_glow_0", Vector4(ent_pos.x, SEA_LEVEL, ent_pos.z, 3.6))
	water_mat.set_shader_parameter("warm_glow_1", Vector4(-2.0, SEA_LEVEL, 3.0, 3.2))
	water_mat.set_shader_parameter("warm_glow_2", Vector4(3.0, SEA_LEVEL, -4.0, 3.2))
	water_mat.set_shader_parameter("warm_glow_3", Vector4(0.0, SEA_LEVEL, -3.5, 3.0))
	water_mat.set_shader_parameter("cool_glow_0", Vector4(core_pos.x, SEA_LEVEL, core_pos.z, 4.4))

	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(68.0, 68.0)
	plane.subdivide_width = 56
	plane.subdivide_depth = 56
	plane.material = water_mat

	var sea_node: MeshInstance3D = MeshInstance3D.new()
	sea_node.name = "MirageSea"
	sea_node.mesh = _fin(plane)
	sea_node.position = Vector3(0.0, SEA_LEVEL, 0.0)
	built_root.add_child(sea_node)
	return water_mat


# ==============================================================================
# Primitive & Material Helpers (Godot 4.3 headless-safe: _fin() on every mesh)
# ==============================================================================

static func _matte(col: Color, rough: float = 0.90) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


static func _fin(mesh: PrimitiveMesh) -> PrimitiveMesh:
	mesh.get_mesh_arrays()
	return mesh


static func _add_box(parent_node: Node3D, node_name: String, sz: Vector3,
		pos: Vector3, mat: Material) -> MeshInstance3D:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	bm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _fin(bm)
	mi.position = pos
	parent_node.add_child(mi)
	return mi


static func _add_cyl(parent_node: Node3D, node_name: String, top_r: float, bot_r: float,
		h: float, segs: int, pos: Vector3, mat: Material) -> MeshInstance3D:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	cm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _fin(cm)
	mi.position = pos
	parent_node.add_child(mi)
	return mi


static func _add_sph(parent_node: Node3D, node_name: String, r: float,
		pos: Vector3, mat: Material) -> MeshInstance3D:
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	sm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _fin(sm)
	mi.position = pos
	parent_node.add_child(mi)
	return mi


static func _add_torus(parent_node: Node3D, node_name: String, inner_r: float, outer_r: float,
		pos: Vector3, scl: Vector3, mat: Material) -> MeshInstance3D:
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 18
	tm.ring_segments = 8
	tm.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _fin(tm)
	mi.position = pos
	mi.scale = scl
	parent_node.add_child(mi)
	return mi
