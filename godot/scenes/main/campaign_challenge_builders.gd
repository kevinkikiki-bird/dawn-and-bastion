extends RefCounted
## Standalone Challenge Island diorama themes, landmarks, and dynamic relay beacons:
## - 201 "限金守城" (GildedVaultBastion): fairy-tale verdigris-copper treasury fortress,
##   rotating brass clockwork gears, bank vault safe doors, and minted gold coin totems.
## - 202 "潮汐接力" (PlatinumRelayRing): luminous platinum-gold & sea-cyan relay lantern
##   sanctuary (distinct from 109 Aurora Sky Ring) + 4 low cantilevered dynamic relay beacons
##   beside each `gaps[i][0]` driven without per-frame allocations by `CampaignArt.set_relay_state`.
## - 203 "无尽浪潮" (VortexBeaconAtoll): swirling indigo-and-white vortex lighthouses,
##   sculpted ocean wave crests, glowing sea beacons, and crystal cyan-blue ocean waters.
##
## Self-contained (zero preloads) and Godot 4.3 headless-safe (`_fin()` on every PrimitiveMesh).

const SEA_LEVEL: float = -1.35
const LightBuilders = preload("res://scenes/main/campaign_light_builders.gd")


class ChallengeSpinner extends Node3D:
	## Lightweight idle rotator for 201 brass vault gears and 203 lighthouse beams / sea vortices.
	var axis: Vector3 = Vector3.UP
	var speed: float = 0.9

	func _process(delta: float) -> void:
		rotate_object_local(axis.normalized(), delta * speed)


# ==============================================================================
# Part A: Expedition Challenge Themes (201 GildedVaultBastion, 203 VortexBeaconAtoll)
# ==============================================================================

static func has_expedition_theme(stage_id: int) -> bool:
	return stage_id == 201 or stage_id == 203 or LightBuilders.has_expedition_theme(stage_id)


static func get_expedition_theme(stage_id: int) -> Dictionary:
	if LightBuilders.has_expedition_theme(stage_id):
		return LightBuilders.get_expedition_theme(stage_id)
	if stage_id == 201:
		# 限金守城: fairy-tale verdigris-copper patina fortress + burnished brass & champagne stone
		return {
			"name": "GildedVaultBastion",
			"ground_a": Color(0.32, 0.62, 0.56, 1.0),
			"ground_b": Color(0.26, 0.55, 0.51, 1.0),
			"ground_c": Color(0.39, 0.68, 0.60, 1.0),
			"rim": Color(0.21, 0.44, 0.42, 1.0),
			"cliff": Color(0.68, 0.48, 0.28, 1.0),
			"rock": Color(0.34, 0.26, 0.22, 1.0),
			"beach": Color(0.90, 0.80, 0.58, 1.0),
			"shelf": Color(0.68, 0.62, 0.46, 1.0),
			"grout": Color(0.50, 0.44, 0.34, 1.0),
			"cob_a": Color(0.96, 0.92, 0.80, 1.0),
			"cob_b": Color(0.88, 0.82, 0.68, 1.0),
			"cob_c": Color(0.93, 0.87, 0.74, 1.0),
			"curb": Color(0.88, 0.68, 0.26, 1.0),
			"pillar": Color(0.72, 0.54, 0.26, 1.0),
			"accent": Color(1.0, 0.82, 0.28, 1.0),
			"tree_a": Color(0.20, 0.54, 0.46, 1.0),
			"tree_b": Color(0.92, 0.74, 0.30, 1.0),
			"sea_shallow": Color(0.28, 0.82, 0.78, 1.0),
			"sea_mid": Color(0.10, 0.52, 0.68, 1.0),
			"sea_deep": Color(0.08, 0.39, 0.58, 1.0),
			"sea_edge": Color(0.06, 0.28, 0.46, 1.0),
			"crystal_col": Color(1.0, 0.84, 0.30, 1.0),
			"lantern_col": Color(1.0, 0.80, 0.32, 1.0),
		}
	# 203 无尽浪潮: sea-washed storm-cerulean stone + deep indigo tides + glowing coastal beacons
	return {
		"name": "VortexBeaconAtoll",
		"ground_a": Color(0.32, 0.52, 0.68, 1.0),
		"ground_b": Color(0.26, 0.45, 0.61, 1.0),
		"ground_c": Color(0.39, 0.59, 0.74, 1.0),
		"rim": Color(0.20, 0.36, 0.54, 1.0),
		"cliff": Color(0.22, 0.33, 0.56, 1.0),
		"rock": Color(0.14, 0.22, 0.40, 1.0),
		"beach": Color(0.84, 0.94, 0.96, 1.0),
		"shelf": Color(0.46, 0.74, 0.86, 1.0),
		"grout": Color(0.30, 0.44, 0.62, 1.0),
		"cob_a": Color(0.92, 0.96, 0.98, 1.0),
		"cob_b": Color(0.80, 0.89, 0.95, 1.0),
		"cob_c": Color(0.87, 0.93, 0.97, 1.0),
		"curb": Color(0.24, 0.48, 0.78, 1.0),
		"pillar": Color(0.22, 0.36, 0.60, 1.0),
		"accent": Color(0.36, 0.92, 1.0, 1.0),
		"tree_a": Color(0.18, 0.46, 0.68, 1.0),
		"tree_b": Color(0.68, 0.94, 0.98, 1.0),
		"sea_shallow": Color(0.26, 0.88, 0.90, 1.0),
		"sea_mid": Color(0.09, 0.54, 0.76, 1.0),
		"sea_deep": Color(0.07, 0.38, 0.64, 1.0),
		"sea_edge": Color(0.055, 0.26, 0.50, 1.0),
		"crystal_col": Color(0.40, 0.94, 1.0, 1.0),
		"lantern_col": Color(1.0, 0.86, 0.42, 1.0),
	}


static func compute_expedition_cut(stage_id: int) -> Dictionary:
	if LightBuilders.has_expedition_theme(stage_id):
		return LightBuilders.compute_expedition_cut(stage_id)
	var cut: Dictionary = {}
	if stage_id == 201:
		# Fortified symmetric octagonal vault island (cleanly keeps all roads & pads on land)
		for iz: int in range(-5, 6):
			for ix: int in range(-5, 6):
				if absi(ix) + absi(iz) >= 8:
					cut[Vector2i(ix, iz)] = true
		return cut
	# 203: Swirling tidal atoll cove indentations (protects W/E/NE/SW gates and all 12 pads)
	var cells203: Array[Vector2i] = [
		Vector2i(-5, -5), Vector2i(-4, -5), Vector2i(-3, -5), Vector2i(-5, -4), Vector2i(-5, -3),
		Vector2i(5, 5), Vector2i(4, 5), Vector2i(3, 5), Vector2i(5, 4), Vector2i(5, 3),
		Vector2i(5, -5), Vector2i(5, -4),
		Vector2i(-5, 5), Vector2i(-5, 4),
	]
	for c: Vector2i in cells203:
		cut[c] = true
	return cut


static func build_expedition_stage_props(props_root: Node3D, stage_id: int, land_set: Dictionary,
		road_heights: Dictionary, pad_set: Dictionary, theme: Dictionary,
		mat_timber: StandardMaterial3D, mat_timber_dark: StandardMaterial3D,
		mat_gold: StandardMaterial3D, mat_gold_soft: StandardMaterial3D,
		mat_lantern_glow: StandardMaterial3D, mat_shadow_disc: StandardMaterial3D,
		add_night_light_cb: Callable) -> Array[Vector3]:
	if LightBuilders.has_expedition_theme(stage_id):
		return LightBuilders.build_expedition_stage_props(
			props_root, stage_id, land_set, road_heights, pad_set, theme,
			mat_timber, mat_timber_dark, mat_gold, mat_gold_soft,
			mat_lantern_glow, mat_shadow_disc, add_night_light_cb)
	var blockers: Array[Vector3] = []
	var reserved: Dictionary = {}
	for core_c: Vector2i in [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	]:
		reserved[core_c] = true

	var lantern_col: Color = theme["lantern_col"] as Color
	if stage_id == 201:
		_build_stage201_vault_bastion(props_root, land_set, road_heights, pad_set, reserved,
			blockers, lantern_col, mat_gold, mat_gold_soft, mat_lantern_glow, mat_shadow_disc,
			add_night_light_cb)
	else:
		_build_stage203_vortex_atoll(props_root, land_set, road_heights, pad_set, reserved,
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


# --- Stage 201: GildedVaultBastion (限金守城 · 金库要塞) ---
static func _build_stage201_vault_bastion(props_root: Node3D, land_set: Dictionary,
		road_heights: Dictionary, pad_set: Dictionary, reserved: Dictionary,
		blockers: Array[Vector3], lantern_col: Color,
		mat_gold: StandardMaterial3D, mat_gold_soft: StandardMaterial3D,
		mat_lantern_glow: StandardMaterial3D, mat_shadow_disc: StandardMaterial3D,
		add_night_light_cb: Callable) -> void:
	var mat_verdigris: StandardMaterial3D = _matte(Color(0.24, 0.62, 0.56, 1.0), 0.72)
	var mat_verdigris_dark: StandardMaterial3D = _matte(Color(0.14, 0.42, 0.40, 1.0), 0.78)
	var mat_stone_cream: StandardMaterial3D = _matte(Color(0.94, 0.89, 0.76, 1.0), 0.84)
	var mat_bronze_dark: StandardMaterial3D = _metal(Color(0.32, 0.22, 0.14, 1.0), 0.48, 0.45)
	var mat_brass: StandardMaterial3D = _metal(Color(0.92, 0.72, 0.26, 1.0), 0.34, 0.58)
	var mat_coin_glow: StandardMaterial3D = _emissive(Color(1.0, 0.86, 0.34, 1.0), Color(0.98, 0.74, 0.16, 1.0), 0.72, 0.26)

	# 1. Two Fairy-Tale Verdigris-Copper Vault Houses with circular armored brass safe doors
	var vault_candidates: Array[Vector2i] = [
		Vector2i(-2, 4), Vector2i(2, -4), Vector2i(-3, 3), Vector2i(3, -3),
		Vector2i(-4, 2), Vector2i(4, -2),
	]
	var vault_count: int = 0
	for c: Vector2i in vault_candidates:
		if vault_count >= 2:
			break
		if not _can_place_prop(c, land_set, road_heights, pad_set, reserved):
			continue
		reserved[c] = true
		var vh: Node3D = Node3D.new()
		vh.name = "CopperVaultHouse%d" % vault_count
		vh.position = Vector3(float(c.x), 0.0, float(c.y))
		# Face +Z/+X toward Q0/Q1 and add safe doors on both +Z & +X so vault reads cleanly across views
		vh.rotation.y = 0.0 if c.x < 0 else deg_to_rad(-90.0)
		props_root.add_child(vh)
		blockers.append(Vector3(vh.position.x, vh.position.z, 0.40))

		_add_cyl(vh, "Shadow", 0.36, 0.36, 0.008, 12, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_box(vh, "VaultPlinth", Vector3(0.62, 0.10, 0.58), Vector3(0.0, 0.05, 0.0), mat_bronze_dark)
		_add_box(vh, "VaultBody", Vector3(0.54, 0.44, 0.50), Vector3(0.0, 0.32, 0.0), mat_stone_cream)
		# Brass vertical corner armor strips
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_add_box(vh, "CornerTrim_%d_%d" % [int(sx), int(sz)], Vector3(0.06, 0.46, 0.06),
					Vector3(sx * 0.26, 0.32, sz * 0.24), mat_brass)
		# Fairy-tale verdigris copper dome roof + brass cupola finial
		_add_box(vh, "RoofEave", Vector3(0.62, 0.065, 0.58), Vector3(0.0, 0.56, 0.0), mat_verdigris_dark)
		var dome: MeshInstance3D = _add_sph(vh, "CopperDome", 0.28, Vector3(0.0, 0.62, 0.0), mat_verdigris)
		dome.scale = Vector3(1.06, 0.84, 1.0)
		_add_torus(vh, "DomeGoldBelt", 0.21, 0.255, Vector3(0.0, 0.66, 0.0), Vector3(1.0, 0.45, 1.0), mat_gold)
		_add_cyl(vh, "FinialSpire", 0.014, 0.048, 0.18, 6, Vector3(0.0, 0.92, 0.0), mat_gold)

		# Heavy circular brass bank-safe door on front (+Z) and side (+X) for all-quadrant readability
		_build_safe_door_face(vh, "Front", Vector3(0.0, 0.31, 0.255), Vector3.ZERO, mat_brass, mat_bronze_dark, mat_gold)
		_build_safe_door_face(vh, "Side", Vector3(0.275, 0.31, 0.0), Vector3(0.0, deg_to_rad(90.0), 0.0), mat_brass, mat_bronze_dark, mat_gold)

		_emit_night_light(add_night_light_cb, vh, Vector3(0.18, 0.52, 0.36), lantern_col, 2.0, 5.0)
		vault_count += 1

	# 2. Two slowly rotating Giant Brass Clockwork Gear Monuments cleanly separated from vault houses
	var gear_candidates: Array[Vector2i] = [
		Vector2i(-4, 2), Vector2i(4, -2), Vector2i(-4, 1), Vector2i(4, -1),
		Vector2i(-1, 4), Vector2i(1, -4), Vector2i(-4, -1), Vector2i(4, 1),
	]
	var gear_count: int = 0
	for c: Vector2i in gear_candidates:
		if gear_count >= 2:
			break
		if not _can_place_prop(c, land_set, road_heights, pad_set, reserved):
			continue
		reserved[c] = true
		var gm: Node3D = Node3D.new()
		gm.name = "BrassGearMonument%d" % gear_count
		gm.position = Vector3(float(c.x), 0.0, float(c.y))
		gm.rotation.y = deg_to_rad(45.0) if (gear_count == 0) else deg_to_rad(-45.0)
		props_root.add_child(gm)
		blockers.append(Vector3(gm.position.x, gm.position.z, 0.36))

		_add_cyl(gm, "Shadow", 0.30, 0.30, 0.008, 12, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_cyl(gm, "GearPedestal", 0.22, 0.28, 0.22, 8, Vector3(0.0, 0.11, 0.0), mat_verdigris_dark)
		_add_box(gm, "AxleBracket", Vector3(0.14, 0.38, 0.12), Vector3(0.0, 0.36, 0.0), mat_bronze_dark)

		# Rotating vertical brass clockwork gear wheel
		var wheel: ChallengeSpinner = ChallengeSpinner.new()
		wheel.name = "BrassGearWheel"
		wheel.position = Vector3(0.0, 0.54, 0.0)
		wheel.axis = Vector3.FORWARD
		wheel.speed = 0.72 if (gear_count == 0) else -0.68
		gm.add_child(wheel)

		var rim: MeshInstance3D = _add_torus(wheel, "GearRim", 0.145, 0.225, Vector3.ZERO, Vector3(1.0, 0.42, 1.0), mat_brass)
		rim.rotation.x = deg_to_rad(90.0)
		_add_cyl(wheel, "GearHub", 0.075, 0.075, 0.085, 8, Vector3.ZERO, mat_gold, Vector3(deg_to_rad(90.0), 0.0, 0.0))
		_add_box(wheel, "SpokeA", Vector3(0.32, 0.042, 0.045), Vector3.ZERO, mat_brass)
		_add_box(wheel, "SpokeB", Vector3(0.042, 0.32, 0.045), Vector3.ZERO, mat_brass)
		for t: int in range(8):
			var ang: float = float(t) * (TAU / 8.0)
			_add_box(wheel, "Tooth%d" % t, Vector3(0.068, 0.075, 0.062),
				Vector3(cos(ang) * 0.245, sin(ang) * 0.245, 0.0), mat_gold, Vector3(0.0, 0.0, ang))

		_emit_night_light(add_night_light_cb, gm, Vector3(0.0, 0.62, 0.0), lantern_col, 1.85, 4.8)
		gear_count += 1

	# 3. Two upright Minted Gold Coin Totem Lamps (5th+ warm night lights)
	var coin_candidates: Array[Vector2i] = [
		Vector2i(-5, 0), Vector2i(5, 0), Vector2i(0, -5), Vector2i(0, 5),
		Vector2i(-4, 0), Vector2i(4, 0), Vector2i(0, -4), Vector2i(0, 4),
	]
	var coin_count: int = 0
	for c: Vector2i in coin_candidates:
		if coin_count >= 2:
			break
		if not _can_place_prop(c, land_set, road_heights, pad_set, reserved):
			continue
		reserved[c] = true
		var ct: Node3D = Node3D.new()
		ct.name = "MintedCoinTotem%d" % coin_count
		ct.position = Vector3(float(c.x), 0.0, float(c.y))
		props_root.add_child(ct)
		blockers.append(Vector3(ct.position.x, ct.position.z, 0.26))

		_add_cyl(ct, "Shadow", 0.20, 0.20, 0.008, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		_add_cyl(ct, "CoinBase", 0.14, 0.19, 0.20, 8, Vector3(0.0, 0.10, 0.0), mat_verdigris)
		_add_cyl(ct, "CoinStem", 0.036, 0.048, 0.22, 8, Vector3(0.0, 0.30, 0.0), mat_bronze_dark)
		# Slowly spinning radiant minted gold coin medallion with verdigris square center hole
		var coin_spin: ChallengeSpinner = ChallengeSpinner.new()
		coin_spin.name = "CoinSpinner"
		coin_spin.position = Vector3(0.0, 0.58, 0.0)
		coin_spin.axis = Vector3.UP
		coin_spin.speed = 0.85
		ct.add_child(coin_spin)
		_add_cyl(coin_spin, "CoinDisc", 0.17, 0.17, 0.044, 14, Vector3.ZERO, mat_coin_glow, Vector3(deg_to_rad(90.0), 0.0, 0.0))
		var coin_rim: MeshInstance3D = _add_torus(coin_spin, "CoinRim", 0.145, 0.185, Vector3.ZERO, Vector3(1.0, 0.65, 1.0), mat_gold)
		coin_rim.rotation.x = deg_to_rad(90.0)
		_add_box(coin_spin, "MintHole", Vector3(0.072, 0.072, 0.056), Vector3.ZERO, mat_verdigris_dark)

		if coin_count == 0:
			_emit_night_light(add_night_light_cb, ct, Vector3(0.0, 0.60, 0.0), lantern_col, 1.85, 4.6)
		coin_count += 1

	# 4. Offshore brass-capped treasury mooring buoys
	var buoy_spots: Array[Vector3] = [
		Vector3(-5.8, SEA_LEVEL + 0.06, -3.2),
		Vector3(5.8, SEA_LEVEL + 0.06, -3.1),
		Vector3(-5.8, SEA_LEVEL + 0.06, 3.2),
		Vector3(5.8, SEA_LEVEL + 0.06, 3.1),
	]
	for i: int in range(buoy_spots.size()):
		var bp: Vector3 = buoy_spots[i]
		var buoy: Node3D = Node3D.new()
		buoy.name = "VaultSeaBuoy%d" % i
		buoy.position = bp
		props_root.add_child(buoy)
		_add_cyl(buoy, "BuoyHull", 0.20, 0.26, 0.24, 8, Vector3(0.0, 0.04, 0.0), mat_verdigris_dark)
		_add_torus(buoy, "BuoyRing", 0.18, 0.23, Vector3(0.0, 0.16, 0.0), Vector3(1.0, 0.45, 1.0), mat_gold_soft)
		_add_sph(buoy, "BuoyLamp", 0.062, Vector3(0.0, 0.26, 0.0), mat_lantern_glow)


static func _build_safe_door_face(parent_node: Node3D, tag: String, pos: Vector3, rot: Vector3,
		mat_brass: StandardMaterial3D, mat_bronze: StandardMaterial3D, mat_gold: StandardMaterial3D) -> void:
	var door: Node3D = Node3D.new()
	door.name = "SafeDoor_%s" % tag
	door.position = pos
	door.rotation = rot
	parent_node.add_child(door)
	_add_cyl(door, "DoorPlate", 0.155, 0.165, 0.036, 12, Vector3.ZERO, mat_bronze, Vector3(deg_to_rad(90.0), 0.0, 0.0))
	var frame: MeshInstance3D = _add_torus(door, "DoorRing", 0.14, 0.18, Vector3(0.0, 0.0, 0.01), Vector3(1.0, 0.55, 1.0), mat_brass)
	frame.rotation.x = deg_to_rad(90.0)
	_add_box(door, "WheelH", Vector3(0.17, 0.024, 0.024), Vector3(0.0, 0.0, 0.034), mat_gold)
	_add_box(door, "WheelV", Vector3(0.024, 0.17, 0.024), Vector3(0.0, 0.0, 0.034), mat_gold)
	_add_sph(door, "WheelHub", 0.032, Vector3(0.0, 0.0, 0.038), mat_gold)


# --- Stage 203: VortexBeaconAtoll (无尽浪潮 · 海潮与漩涡灯塔) ---
static func _build_stage203_vortex_atoll(props_root: Node3D, land_set: Dictionary,
		road_heights: Dictionary, pad_set: Dictionary, reserved: Dictionary,
		blockers: Array[Vector3], lantern_col: Color,
		mat_timber: StandardMaterial3D, mat_timber_dark: StandardMaterial3D,
		mat_gold: StandardMaterial3D, mat_gold_soft: StandardMaterial3D,
		mat_lantern_glow: StandardMaterial3D, mat_shadow_disc: StandardMaterial3D,
		add_night_light_cb: Callable) -> void:
	var mat_indigo: StandardMaterial3D = _matte(Color(0.14, 0.28, 0.62, 1.0), 0.72)
	var mat_wave_mid: StandardMaterial3D = _matte(Color(0.20, 0.54, 0.84, 1.0), 0.64)
	var mat_foam: StandardMaterial3D = _matte(Color(0.92, 0.98, 1.0, 1.0), 0.68)
	var mat_tower_white: StandardMaterial3D = _matte(Color(0.95, 0.97, 0.99, 1.0), 0.76)
	var mat_beacon_cyan: StandardMaterial3D = _emissive(Color(0.42, 0.95, 1.0, 1.0), Color(0.24, 0.86, 1.0, 1.0), 1.45, 0.18)
	var mat_beacon_gold: StandardMaterial3D = _emissive(Color(1.0, 0.92, 0.54, 1.0), Color(1.0, 0.78, 0.24, 1.0), 1.55, 0.18)
	var mat_beam: StandardMaterial3D = _emissive(Color(0.66, 0.96, 1.0, 0.28), Color(0.46, 0.92, 1.0, 1.0), 1.10, 0.20)
	mat_beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mat_swirl: StandardMaterial3D = _emissive(Color(0.76, 0.98, 1.0, 0.65), Color(0.46, 0.92, 1.0, 1.0), 0.55, 0.25)
	mat_swirl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# 1. Two iconic Swirling Vortex Lighthouses on open opposite outer corners
	var lh_candidates: Array[Vector2i] = [
		Vector2i(-4, -3), Vector2i(4, 3), Vector2i(-3, -4), Vector2i(3, 4),
		Vector2i(-4, -2), Vector2i(4, 2), Vector2i(-2, -4), Vector2i(2, 4),
	]
	var lh_count: int = 0
	for c: Vector2i in lh_candidates:
		if lh_count >= 2:
			break
		if not _can_place_prop(c, land_set, road_heights, pad_set, reserved):
			continue
		reserved[c] = true
		var lh: Node3D = Node3D.new()
		lh.name = "VortexLighthouse%d" % lh_count
		lh.position = Vector3(float(c.x), 0.0, float(c.y))
		props_root.add_child(lh)
		blockers.append(Vector3(lh.position.x, lh.position.z, 0.38))

		_add_cyl(lh, "Shadow", 0.34, 0.34, 0.008, 12, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		# Sculpted indigo-and-foam wave crest ring swirling around lighthouse base
		_add_torus(lh, "WaveCollarIndigo", 0.20, 0.32, Vector3(0.0, 0.07, 0.0), Vector3(1.0, 0.58, 1.0), mat_indigo)
		_add_torus(lh, "WaveCollarFoam", 0.17, 0.26, Vector3(0.0, 0.14, 0.0), Vector3(1.0, 0.45, 1.0), mat_foam)
		# Striped indigo & white lighthouse tower
		_add_cyl(lh, "TowerLow", 0.17, 0.21, 0.34, 10, Vector3(0.0, 0.24, 0.0), mat_tower_white)
		_add_cyl(lh, "TowerBand", 0.15, 0.17, 0.22, 10, Vector3(0.0, 0.52, 0.0), mat_indigo)
		_add_cyl(lh, "TowerHigh", 0.13, 0.15, 0.20, 10, Vector3(0.0, 0.72, 0.0), mat_tower_white)
		_add_cyl(lh, "GalleryDeck", 0.20, 0.17, 0.06, 10, Vector3(0.0, 0.85, 0.0), mat_indigo)
		_add_torus(lh, "GalleryGold", 0.16, 0.20, Vector3(0.0, 0.89, 0.0), Vector3(1.0, 0.45, 1.0), mat_gold)
		# Glowing lighthouse lantern chamber & domed indigo cap
		_add_cyl(lh, "BeaconCore", 0.10, 0.105, 0.17, 10, Vector3(0.0, 0.96, 0.0), mat_beacon_gold)
		_add_cyl(lh, "RoofDome", 0.014, 0.155, 0.18, 10, Vector3(0.0, 1.13, 0.0), mat_indigo)
		_add_sph(lh, "RoofFinial", 0.036, Vector3(0.0, 1.24, 0.0), mat_gold)

		# Slowly sweeping translucent dual lighthouse beam
		var beam_rig: ChallengeSpinner = ChallengeSpinner.new()
		beam_rig.name = "LighthouseBeam"
		beam_rig.position = Vector3(0.0, 0.96, 0.0)
		beam_rig.axis = Vector3.UP
		beam_rig.speed = 0.85 if (lh_count == 0) else -0.78
		lh.add_child(beam_rig)
		_add_cyl(beam_rig, "BeamConeA", 0.03, 0.14, 0.62, 8, Vector3(0.36, 0.0, 0.0), mat_beam, Vector3(0.0, 0.0, deg_to_rad(90.0)))
		_add_cyl(beam_rig, "BeamConeB", 0.03, 0.14, 0.62, 8, Vector3(-0.36, 0.0, 0.0), mat_beam, Vector3(0.0, 0.0, deg_to_rad(-90.0)))

		_emit_night_light(add_night_light_cb, lh, Vector3(0.0, 1.02, 0.0), lantern_col, 2.25, 5.6)
		lh_count += 1

	# 2. Three sculpted Indigo Wave-Crest & Glowing Tide Beacon Pillars on outer perimeter
	var wave_candidates: Array[Vector2i] = [
		Vector2i(4, -4), Vector2i(-4, 4), Vector2i(0, -5), Vector2i(0, 5),
		Vector2i(-2, -5), Vector2i(2, 5), Vector2i(5, -2), Vector2i(-5, 2),
	]
	var wave_count: int = 0
	for c: Vector2i in wave_candidates:
		if wave_count >= 3:
			break
		if not _can_place_prop(c, land_set, road_heights, pad_set, reserved):
			continue
		reserved[c] = true
		var wp: Node3D = Node3D.new()
		wp.name = "WaveBeaconCrest%d" % wave_count
		wp.position = Vector3(float(c.x), 0.0, float(c.y))
		wp.rotation.y = float(wave_count) * 1.4
		props_root.add_child(wp)
		blockers.append(Vector3(wp.position.x, wp.position.z, 0.30))

		_add_cyl(wp, "Shadow", 0.24, 0.24, 0.008, 10, Vector3(0.0, 0.005, 0.0), mat_shadow_disc)
		# Curling stylized indigo & seafoam wave fins cradling a glowing cyan tide beacon orb
		_add_cyl(wp, "WaveCurlA", 0.03, 0.14, 0.42, 7, Vector3(-0.08, 0.20, 0.0), mat_indigo, Vector3(0.14, 0.0, -0.28))
		_add_cyl(wp, "WaveCurlB", 0.024, 0.11, 0.36, 7, Vector3(0.10, 0.18, 0.05), mat_wave_mid, Vector3(-0.16, 0.2, 0.26))
		_add_sph(wp, "FoamTipA", 0.068, Vector3(-0.02, 0.40, 0.04), mat_foam)
		_add_sph(wp, "FoamTipB", 0.054, Vector3(0.07, 0.34, 0.09), mat_foam)
		_add_cyl(wp, "BeaconPost", 0.030, 0.042, 0.56, 7, Vector3(0.0, 0.28, -0.02), mat_timber_dark)
		_add_box(wp, "BeaconCrystal", Vector3(0.12, 0.16, 0.12), Vector3(0.0, 0.62, -0.02),
			mat_beacon_cyan, Vector3(deg_to_rad(30.0), deg_to_rad(45.0), deg_to_rad(30.0)))
		_add_torus(wp, "BeaconRing", 0.10, 0.125, Vector3(0.0, 0.62, -0.02), Vector3(1.0, 0.45, 1.0), mat_gold_soft)

		_emit_night_light(add_night_light_cb, wp, Vector3(0.0, 0.64, 0.0), Color(0.45, 0.92, 1.0, 1.0), 1.80, 4.6)
		wave_count += 1

	# 3. Four Offshore Glowing Tide-Beacon Buoys & Slowly Spinning Sea Vortex Foam Rings
	var sea_spots: Array[Vector3] = [
		Vector3(-5.9, SEA_LEVEL + 0.04, -3.5),
		Vector3(5.9, SEA_LEVEL + 0.04, 3.5),
		Vector3(-5.6, SEA_LEVEL + 0.04, 4.4),
		Vector3(5.6, SEA_LEVEL + 0.04, -4.4),
	]
	for i: int in range(sea_spots.size()):
		var sp: Vector3 = sea_spots[i]
		var buoy: Node3D = Node3D.new()
		buoy.name = "SeaVortexBuoy%d" % i
		buoy.position = sp
		props_root.add_child(buoy)

		# Slowly spinning water-surface vortex foam swirl
		var swirl: ChallengeSpinner = ChallengeSpinner.new()
		swirl.name = "VortexSwirl"
		swirl.axis = Vector3.UP
		swirl.speed = 0.62 if (i % 2 == 0) else -0.58
		buoy.add_child(swirl)
		_add_torus(swirl, "SwirlOuter", 0.42, 0.49, Vector3(0.0, 0.01, 0.0), Vector3(1.0, 0.18, 1.0), mat_swirl)
		_add_box(swirl, "SwirlArmA", Vector3(0.32, 0.024, 0.08), Vector3(0.28, 0.015, 0.22), mat_foam, Vector3(0.0, deg_to_rad(-32.0), 0.0))
		_add_box(swirl, "SwirlArmB", Vector3(0.32, 0.024, 0.08), Vector3(-0.28, 0.015, -0.22), mat_foam, Vector3(0.0, deg_to_rad(-32.0), 0.0))

		# Bobbing indigo-and-white glowing tide beacon buoy in vortex eye
		_add_cyl(buoy, "BuoyBase", 0.16, 0.22, 0.22, 8, Vector3(0.0, 0.06, 0.0), mat_indigo)
		_add_cyl(buoy, "BuoyMast", 0.022, 0.030, 0.34, 6, Vector3(0.0, 0.30, 0.0), mat_timber)
		_add_sph(buoy, "BuoyLight", 0.068, Vector3(0.0, 0.48, 0.0),
			mat_beacon_cyan if (i % 2 == 0) else mat_lantern_glow)


# ==============================================================================
# Part B: Challenge Mirage Themes (202 PlatinumRelayRing, 204 TwinLanternBreakwater)
# ==============================================================================

static func has_mirage_palette(stage_id: int) -> bool:
	return stage_id == 202 or stage_id == 204 or LightBuilders.has_mirage_palette(stage_id)


static func get_mirage_palette(stage_id: int) -> Dictionary:
	if LightBuilders.has_mirage_palette(stage_id):
		return LightBuilders.get_mirage_palette(stage_id)
	if stage_id == 204:
		# 双灯海堤: luminous glazed sea-teal terracotta & pale bronze seawall + warm red harbor lanterns
		return {
			"name": "TwinLanternBreakwater",
			"style": &"breakwater",
			"ivory_a": Color(0.96, 0.93, 0.86, 1.0),
			"ivory_b": Color(0.90, 0.86, 0.77, 1.0),
			"trim": Color(0.84, 0.68, 0.44, 1.0),
			"coral_main": Color(0.27, 0.68, 0.74, 1.0),
			"coral_mid": Color(0.21, 0.56, 0.64, 1.0),
			"coral_deep": Color(0.16, 0.43, 0.52, 1.0),
			"reef_base": Color(0.17, 0.36, 0.45, 1.0),
			"grass_a": Color(0.32, 0.64, 0.54, 1.0),
			"grass_b": Color(0.26, 0.56, 0.48, 1.0),
			"grass_rim": Color(0.19, 0.45, 0.41, 1.0),
			"accent": Color(0.96, 0.38, 0.22, 1.0),
			"sea_shallow": Color(0.24, 0.80, 0.78, 1.0),
			"sea_mid": Color(0.09, 0.46, 0.60, 1.0),
			"sea_deep": Color(0.065, 0.34, 0.49, 1.0),
			"sea_edge": Color(0.05, 0.24, 0.38, 1.0),
			"lantern": Color(1.0, 0.52, 0.26, 1.0),
		}
	# 202 潮汐接力: luminous platinum-gold & sea-cyan relay sanctuary (distinct from 109 Aurora)
	return {
		"name": "PlatinumRelayRing",
		"style": &"relay",
		"ivory_a": Color(0.98, 0.97, 0.93, 1.0),
		"ivory_b": Color(0.93, 0.91, 0.85, 1.0),
		"trim": Color(0.88, 0.80, 0.56, 1.0),
		"coral_main": Color(0.76, 0.86, 0.84, 1.0),
		"coral_mid": Color(0.32, 0.68, 0.68, 1.0),
		"coral_deep": Color(0.18, 0.45, 0.50, 1.0),
		"reef_base": Color(0.13, 0.32, 0.38, 1.0),
		"grass_a": Color(0.40, 0.76, 0.64, 1.0),
		"grass_b": Color(0.34, 0.70, 0.59, 1.0),
		"grass_rim": Color(0.24, 0.56, 0.48, 1.0),
		"accent": Color(0.28, 0.95, 0.86, 1.0),
		"sea_shallow": Color(0.30, 0.88, 0.84, 1.0),
		"sea_mid": Color(0.10, 0.54, 0.68, 1.0),
		"sea_deep": Color(0.08, 0.40, 0.58, 1.0),
		"sea_edge": Color(0.06, 0.29, 0.46, 1.0),
		"lantern": Color(0.48, 0.96, 0.88, 1.0),
	}


static func build_mirage_gate_structure(holder: Node3D, style: StringName, mats: Dictionary) -> bool:
	if LightBuilders.build_mirage_gate_structure(holder, style, mats):
		return true
	if style == &"breakwater":
		return _build_breakwater_gate(holder, mats)
	if style != &"relay":
		return false

	var mat_ivory_a: StandardMaterial3D = mats["ivory_a"] as StandardMaterial3D
	var mat_coral_main: StandardMaterial3D = mats["coral_main"] as StandardMaterial3D
	var mat_coral_mid: StandardMaterial3D = mats["coral_mid"] as StandardMaterial3D
	var mat_gold: StandardMaterial3D = mats["gold"] as StandardMaterial3D
	var mat_cyan_glow: StandardMaterial3D = _emissive(Color(0.56, 1.0, 0.94, 1.0), Color(0.24, 0.92, 0.86, 1.0), 1.35, 0.18)

	# Fluted platinum-white columns with burnished gold collars (clear opening x in [-0.34..0.34], y <= 1.18)
	for side: float in [-1.0, 1.0]:
		var tag: String = "L" if side < 0.0 else "R"
		var px: float = side * 0.43
		_add_box(holder, "RelayPlinth_%s" % tag, Vector3(0.17, 0.16, 0.18), Vector3(px, 0.08, -0.40), mat_coral_mid)
		_add_cyl(holder, "RelayCol_%s" % tag, 0.066, 0.074, 1.08, 8, Vector3(px, 0.70, -0.40), mat_ivory_a)
		_add_torus(holder, "RelayColRing_%s" % tag, 0.064, 0.088, Vector3(px, 1.16, -0.40), Vector3(1.0, 0.45, 1.0), mat_gold)
		_add_box(holder, "RelayCap_%s" % tag, Vector3(0.17, 0.09, 0.18), Vector3(px, 1.29, -0.40), mat_gold)

	# Platinum lintel + twin sculpted sweeping wings flanking a central star-lantern crest
	_add_box(holder, "RelayLintel", Vector3(1.16, 0.11, 0.20), Vector3(0.0, 1.39, -0.40), mat_ivory_a)
	_add_box(holder, "RelayGoldBeam", Vector3(1.22, 0.045, 0.22), Vector3(0.0, 1.46, -0.40), mat_gold)

	for side: float in [-1.0, 1.0]:
		var tag: String = "L" if side < 0.0 else "R"
		_add_box(holder, "RelayWingUpper_%s" % tag, Vector3(0.46, 0.062, 0.085),
			Vector3(side * 0.36, 1.66, -0.40), mat_ivory_a, Vector3(0.0, 0.0, side * deg_to_rad(20.0)))
		_add_box(holder, "RelayWingLower_%s" % tag, Vector3(0.36, 0.048, 0.075),
			Vector3(side * 0.32, 1.56, -0.40), mat_coral_main, Vector3(0.0, 0.0, side * deg_to_rad(10.0)))

	# Central hanging winged cyan star-lantern ornament
	_add_torus(holder, "RelayCrestHalo", 0.115, 0.148, Vector3(0.0, 1.72, -0.40), Vector3(1.0, 1.0, 0.42), mat_gold)
	_add_box(holder, "RelayCrestGem", Vector3(0.115, 0.155, 0.115), Vector3(0.0, 1.72, -0.40),
		mat_cyan_glow, Vector3(0.0, deg_to_rad(45.0), deg_to_rad(45.0)))
	return true


static func build_mirage_core_accents(shrine: Node3D, style: StringName, mats: Dictionary) -> void:
	if style == &"rainbow":
		LightBuilders.build_mirage_core_accents(shrine, style, mats)
		return
	if style == &"breakwater":
		_build_breakwater_core(shrine, mats)
		return
	if style != &"relay":
		return
	var mat_gold: StandardMaterial3D = mats["gold"] as StandardMaterial3D
	var mat_cyan_slit: StandardMaterial3D = _emissive(Color(0.56, 1.0, 0.94, 1.0), Color(0.24, 0.92, 0.86, 1.0), 1.15, 0.18)
	# Strictly below y = 0.0 on the temple pedestal
	_add_torus(shrine, "RelayCoreGoldBelt", 0.52, 0.585, Vector3(0.0, -0.58, 0.0), Vector3(1.0, 0.50, 1.0), mat_gold)
	_add_torus(shrine, "RelayCoreGoldLow", 0.51, 0.565, Vector3(0.0, -1.04, 0.0), Vector3(1.0, 0.45, 1.0), mat_gold)
	for i: int in range(4):
		var ang: float = float(i) * (PI * 0.5) + PI * 0.25
		_add_box(shrine, "RelayCoreWindow%d" % i, Vector3(0.085, 0.30, 0.05),
			Vector3(sin(ang) * 0.525, -0.80, cos(ang) * 0.525), mat_cyan_slit, Vector3(0.0, ang, 0.0))


static func build_mirage_sea_accents(cluster: Node3D, idx: int, style: StringName,
		mats: Dictionary, night_light_cb: Callable) -> bool:
	if LightBuilders.build_mirage_sea_accents(cluster, idx, style, mats, night_light_cb):
		return true
	if style == &"breakwater":
		return _build_breakwater_sea_accent(cluster, idx, mats, night_light_cb)
	if style != &"relay":
		return false

	var mat_ivory_a: StandardMaterial3D = mats["ivory_a"] as StandardMaterial3D
	var mat_coral_mid: StandardMaterial3D = mats["coral_mid"] as StandardMaterial3D
	var mat_gold: StandardMaterial3D = mats["gold"] as StandardMaterial3D
	var mat_teal_glow: StandardMaterial3D = _emissive(Color(0.58, 1.0, 0.94, 1.0), Color(0.26, 0.92, 0.86, 1.0), 1.25, 0.18)

	# Graceful Platinum-and-Cyan Winged Relay Lantern Spire on outer lagoon reef
	_add_cyl(cluster, "RelayReefPedestal", 0.22, 0.30, 0.24, 8, Vector3(0.0, 0.08, 0.0), mat_ivory_a)
	_add_cyl(cluster, "RelayReefCol", 0.075, 0.115, 0.46, 8, Vector3(0.0, 0.42, 0.0), mat_coral_mid)
	_add_torus(cluster, "RelayReefRing", 0.10, 0.14, Vector3(0.0, 0.64, 0.0), Vector3(1.0, 0.48, 1.0), mat_gold)
	# Twin delicate platinum wings & glowing cyan relay lantern
	for side: float in [-1.0, 1.0]:
		var tag: String = "L" if side < 0.0 else "R"
		_add_box(cluster, "ReefWing_%s" % tag, Vector3(0.24, 0.048, 0.055),
			Vector3(side * 0.19, 0.78, 0.0), mat_ivory_a, Vector3(0.0, 0.0, side * deg_to_rad(22.0)))
	_add_box(cluster, "ReefLanternOrb", Vector3(0.11, 0.16, 0.11), Vector3(0.0, 0.78, 0.0),
		mat_teal_glow, Vector3(0.0, deg_to_rad(45.0), deg_to_rad(45.0)))
	_add_cyl(cluster, "ReefLanternCap", 0.014, 0.095, 0.10, 8, Vector3(0.0, 0.94, 0.0), mat_gold)

	if idx % 2 == 0:
		_emit_night_light(night_light_cb, cluster, Vector3(0.0, 0.80, 0.0), Color(0.46, 0.96, 0.88, 1.0), 1.55, 4.4)
	return true


# --- Stage 204: TwinLanternBreakwater (双灯海堤 · 釉陶防波堤与暖红渔港双灯) ---

static func _build_breakwater_gate(holder: Node3D, mats: Dictionary) -> bool:
	var mat_ivory_a: StandardMaterial3D = mats["ivory_a"] as StandardMaterial3D
	var mat_teal: StandardMaterial3D = mats["coral_main"] as StandardMaterial3D
	var mat_teal_mid: StandardMaterial3D = mats["coral_mid"] as StandardMaterial3D
	var mat_bronze: StandardMaterial3D = _metal(Color(0.80, 0.60, 0.36, 1.0), 0.38, 0.42)
	var mat_red_lantern: StandardMaterial3D = _emissive(Color(0.98, 0.36, 0.18, 1.0), Color(1.0, 0.42, 0.16, 1.0), 1.45, 0.18)

	# Glazed sea-teal masonry piers + pale-bronze collars (clear opening x in [-0.34..0.34], y <= 1.22)
	for side: float in [-1.0, 1.0]:
		var tag: String = "L" if side < 0.0 else "R"
		var px: float = side * 0.43
		_add_box(holder, "BreakwaterPlinth_%s" % tag, Vector3(0.18, 0.18, 0.19), Vector3(px, 0.09, -0.40), mat_teal_mid)
		_add_cyl(holder, "BreakwaterCol_%s" % tag, 0.068, 0.078, 1.06, 8, Vector3(px, 0.70, -0.40), mat_teal)
		_add_torus(holder, "BreakwaterRing_%s" % tag, 0.066, 0.092, Vector3(px, 1.14, -0.40), Vector3(1.0, 0.46, 1.0), mat_bronze)
		_add_box(holder, "BreakwaterCap_%s" % tag, Vector3(0.18, 0.09, 0.19), Vector3(px, 1.27, -0.40), mat_ivory_a)

	# Pale-bronze harbor lintel & gently sloped glazed terracotta gable roof
	_add_box(holder, "BreakwaterLintel", Vector3(1.38, 0.11, 0.20), Vector3(0.0, 1.38, -0.40), mat_ivory_a)
	_add_box(holder, "BreakwaterRoofLow", Vector3(1.50, 0.07, 0.25), Vector3(0.0, 1.46, -0.40), mat_teal)
	_add_box(holder, "BreakwaterRoofTop", Vector3(0.90, 0.08, 0.18), Vector3(0.0, 1.54, -0.40), mat_teal_mid)
	_add_box(holder, "BreakwaterRidge", Vector3(0.96, 0.038, 0.09), Vector3(0.0, 1.60, -0.40), mat_bronze)

	# Prominent twin hanging warm-red fishing-port paper lanterns under outer eaves (clear of arch opening!)
	for side: float in [-1.0, 1.0]:
		var tag: String = "L" if side < 0.0 else "R"
		var lx: float = side * 0.65
		_add_cyl(holder, "PortCord_%s" % tag, 0.012, 0.012, 0.13, 6, Vector3(lx, 1.38, -0.40), mat_bronze)
		var orb: MeshInstance3D = _add_sph(holder, "PortLantern_%s" % tag, 0.105, Vector3(lx, 1.24, -0.40), mat_red_lantern)
		orb.scale = Vector3(1.0, 1.22, 1.0)
		_add_cyl(holder, "PortLanternCap_%s" % tag, 0.032, 0.090, 0.042, 8, Vector3(lx, 1.348, -0.40), mat_bronze)
		_add_cyl(holder, "PortLanternFoot_%s" % tag, 0.064, 0.028, 0.036, 8, Vector3(lx, 1.125, -0.40), mat_bronze)
	return true


static func _build_breakwater_core(shrine: Node3D, mats: Dictionary) -> void:
	var mat_bronze: StandardMaterial3D = _metal(Color(0.80, 0.60, 0.36, 1.0), 0.38, 0.42)
	var mat_red_porthole: StandardMaterial3D = _emissive(Color(0.98, 0.38, 0.20, 1.0), Color(1.0, 0.44, 0.18, 1.0), 1.35, 0.20)
	# Strictly below y = 0.0 on the harbor pier temple shaft
	_add_torus(shrine, "BreakwaterCoreBeltA", 0.52, 0.59, Vector3(0.0, -0.56, 0.0), Vector3(1.0, 0.48, 1.0), mat_bronze)
	_add_torus(shrine, "BreakwaterCoreBeltB", 0.51, 0.57, Vector3(0.0, -1.06, 0.0), Vector3(1.0, 0.44, 1.0), mat_bronze)
	for i: int in range(4):
		var ang: float = float(i) * (PI * 0.5) + PI * 0.25
		_add_cyl(shrine, "BreakwaterPortholeRing%d" % i, 0.102, 0.102, 0.040, 10,
			Vector3(sin(ang) * 0.515, -0.80, cos(ang) * 0.515), mat_bronze, Vector3(PI * 0.5, ang, 0.0))
		_add_sph(shrine, "BreakwaterPortholeGlow%d" % i, 0.074,
			Vector3(sin(ang) * 0.532, -0.80, cos(ang) * 0.532), mat_red_porthole)


static func _build_breakwater_sea_accent(cluster: Node3D, idx: int, mats: Dictionary,
		night_light_cb: Callable) -> bool:
	var mat_ivory_a: StandardMaterial3D = mats["ivory_a"] as StandardMaterial3D
	var mat_teal: StandardMaterial3D = mats["coral_main"] as StandardMaterial3D
	var mat_teal_mid: StandardMaterial3D = mats["coral_mid"] as StandardMaterial3D
	var mat_bronze: StandardMaterial3D = _metal(Color(0.80, 0.60, 0.36, 1.0), 0.38, 0.42)
	var mat_red_lantern: StandardMaterial3D = _emissive(Color(0.98, 0.36, 0.18, 1.0), Color(1.0, 0.42, 0.16, 1.0), 1.48, 0.18)

	# Compact low offshore harbor landmarks strictly in distant sea (top stays below y = 0 walkway!)
	if idx == 0 or idx == 2:
		# Iconic Twin-Lantern Harbor Entrance Piling (clearly a low hanging-lantern marker, NOT a buildable fire tower!)
		# Orient crossbar broadside to Q0/Q3 so both hanging red lanterns stay cleanly separated in real play.
		var davit: Node3D = Node3D.new()
		davit.name = "HarborTwinDavit"
		davit.rotation.y = 0.78 if idx == 2 else 0.15
		cluster.add_child(davit)
		_add_cyl(davit, "HarborPilingBase", 0.28, 0.37, 0.28, 8, Vector3(0.0, 0.11, 0.0), mat_teal_mid)
		_add_cyl(davit, "HarborPilingCap", 0.26, 0.29, 0.075, 8, Vector3(0.0, 0.275, 0.0), mat_ivory_a)
		_add_cyl(davit, "HarborDavitPost", 0.044, 0.056, 0.56, 8, Vector3(0.0, 0.57, 0.0), mat_bronze)
		_add_box(davit, "HarborDavitCrossbar", Vector3(0.74, 0.042, 0.048), Vector3(0.0, 0.84, 0.0), mat_bronze)
		# Small glazed-teal fishing-port gable cap over the crossbar (reinforces hanging harbor lantern silhouette!)
		_add_box(davit, "HarborDavitEave", Vector3(0.82, 0.046, 0.12), Vector3(0.0, 0.895, 0.0), mat_teal)
		_add_box(davit, "HarborDavitRidge", Vector3(0.46, 0.042, 0.075), Vector3(0.0, 0.935, 0.0), mat_bronze)
		for side: float in [-1.0, 1.0]:
			var tag: String = "L" if side < 0.0 else "R"
			var lx: float = side * 0.285
			_add_cyl(davit, "TwinCord_%s" % tag, 0.012, 0.012, 0.11, 6, Vector3(lx, 0.775, 0.0), mat_bronze)
			var orb: MeshInstance3D = _add_sph(davit, "TwinRedLantern_%s" % tag, 0.112, Vector3(lx, 0.645, 0.0), mat_red_lantern)
			orb.scale = Vector3(1.0, 1.24, 1.0)
			_add_cyl(davit, "TwinCap_%s" % tag, 0.030, 0.095, 0.042, 8, Vector3(lx, 0.758, 0.0), mat_bronze)
			_add_cyl(davit, "TwinFoot_%s" % tag, 0.068, 0.030, 0.034, 8, Vector3(lx, 0.525, 0.0), mat_bronze)
		_emit_night_light(night_light_cb, cluster, Vector3(0.0, 0.68, 0.0), Color(1.0, 0.48, 0.22, 1.0), 1.85, 4.8)
	else:
		# Low coastal glazed sea-teal breakwater bollard & bronze mooring ring
		_add_cyl(cluster, "SeawallBollard", 0.15, 0.23, 0.30, 8, Vector3(0.0, 0.12, 0.0), mat_teal)
		_add_cyl(cluster, "SeawallBollardCap", 0.17, 0.16, 0.065, 8, Vector3(0.0, 0.29, 0.0), mat_ivory_a)
		_add_torus(cluster, "MooringBronzeRing", 0.115, 0.158, Vector3(0.0, 0.255, 0.0), Vector3(1.0, 0.45, 1.0), mat_bronze)
		_add_sph(cluster, "ReefSideStone", 0.14, Vector3(0.23, 0.02, 0.12), mat_teal_mid)
	return true


## Builds one low, airy, cantilevered dynamic relay beacon strictly beside each `gaps[i][0]`
## for Stage 202 ONLY (never called on 109).
## - Computes the cleanest perpendicular side relative to `inward` so the beacon never crowds the
##   walkway, optical gap projection, pads, or the 2D target badge anchored 42px above `gaps[i][0]`.
## - Pre-allocates one orb material, one halo ring material, and one OmniLight3D per beacon so
##   `CampaignArt.set_relay_state(order, lit)` and `_process` perform ZERO per-frame allocations.
static func build_relay_beacons(parent_node: Node3D, gap_pairs: Array[Array],
		mouths: Array[Dictionary], segments: Array[Dictionary], pads: Array[Vector3],
		mats: Dictionary) -> Array[Dictionary]:
	var beacons_root: Node3D = Node3D.new()
	beacons_root.name = "RelayBeacons"
	parent_node.add_child(beacons_root)

	var mat_ivory_a: StandardMaterial3D = mats["ivory_a"] as StandardMaterial3D
	var mat_gold_soft: StandardMaterial3D = mats["gold_soft"] as StandardMaterial3D
	var mat_coral_mid: StandardMaterial3D = mats["coral_mid"] as StandardMaterial3D
	var results: Array[Dictionary] = []

	for i: int in range(gap_pairs.size()):
		var pair: Array = gap_pairs[i]
		var low_pos: Vector3 = pair[0] as Vector3
		var high_pos: Vector3 = pair[1] as Vector3

		# Look up the exact inward solid-deck direction recorded for `low_pos`
		var inward: Vector3 = Vector3(-1.0, 0.0, 0.0)
		for m: Dictionary in mouths:
			var mp: Vector3 = m["pos"] as Vector3
			if mp.distance_to(low_pos) < 0.08:
				inward = (m["inward"] as Vector3).normalized()
				break

		var perp: Vector3 = Vector3.UP.cross(inward).normalized()
		var gap_xz: Vector2 = Vector2(high_pos.x - low_pos.x, high_pos.z - low_pos.z)

		# Generically pick the perpendicular side with maximum clearance from all roads & pads,
		# breaking ties away from the gap direction (zero hardcoded pad or bridge coordinates).
		var best_side: float = 1.0
		var best_score: float = -INF
		for s: float in [-1.0, 1.0]:
			var cand: Vector3 = low_pos + inward * 0.18 + perp * (s * 0.65)
			var c2: Vector2 = Vector2(cand.x, cand.z)
			var min_road: float = 10.0
			for seg: Dictionary in segments:
				var a: Vector3 = seg["a"] as Vector3
				var b: Vector3 = seg["b"] as Vector3
				var cp: Vector2 = Geometry2D.get_closest_point_to_segment(c2, Vector2(a.x, a.z), Vector2(b.x, b.z))
				min_road = minf(min_road, c2.distance_to(cp))
			var min_pad: float = 10.0
			for p: Vector3 in pads:
				min_pad = minf(min_pad, c2.distance_to(Vector2(p.x, p.z)))
			var away_bonus: float = -Vector2(perp.x * s, perp.z * s).dot(gap_xz.normalized()) * 0.15 if gap_xz.length_squared() > 0.001 else 0.0
			var score: float = minf(min_road, 0.72) * 2.2 + minf(min_pad, 1.2) * 0.8 + away_bonus
			if score > best_score:
				best_score = score
				best_side = s

		var lat_dir: Vector3 = perp * best_side
		var beacon_pos: Vector3 = low_pos + inward * 0.18 + lat_dir * 0.65
		var anchor_pos: Vector3 = low_pos + inward * 0.18 + lat_dir * 0.42

		var holder: Node3D = Node3D.new()
		holder.name = "RelayBeacon_%d" % i
		holder.position = beacon_pos
		beacons_root.add_child(holder)

		# Delicate platinum cantilevered bracket connecting deck edge to the low lantern pedestal
		var arm_vec: Vector3 = anchor_pos - beacon_pos
		var arm_len: float = arm_vec.length()
		var arm_yaw: float = atan2(arm_vec.x, arm_vec.z)
		_add_box(holder, "BracketArm", Vector3(0.068, 0.056, arm_len + 0.04),
			arm_vec * 0.5 + Vector3(0.0, -0.06, 0.0), mat_ivory_a, Vector3(0.0, arm_yaw, 0.0))
		_add_cyl(holder, "LanternCup", 0.125, 0.078, 0.12, 8, Vector3(0.0, -0.02, 0.0), mat_coral_mid)
		_add_torus(holder, "CupGoldRim", 0.105, 0.138, Vector3(0.0, 0.045, 0.0), Vector3(1.0, 0.45, 1.0), mat_gold_soft)

		# Pre-allocated dedicated emissive materials for zero-allocation runtime updates
		var orb_mat: StandardMaterial3D = _emissive(
			Color(0.68, 0.78, 0.84, 1.0), Color(0.46, 0.62, 0.72, 1.0), 0.18, 0.22)
		var ring_mat: StandardMaterial3D = _emissive(
			Color(0.74, 0.78, 0.80, 1.0), Color(0.56, 0.66, 0.72, 1.0), 0.12, 0.30)
		ring_mat.metallic = 0.28

		# Low airy floating diamond lantern crystal (y = 0.23, total silhouette top <= 0.41)
		var orb_base_y: float = 0.23
		var orb: MeshInstance3D = _add_box(holder, "BeaconOrb", Vector3(0.145, 0.185, 0.145),
			Vector3(0.0, orb_base_y, 0.0), orb_mat, Vector3(deg_to_rad(30.0), deg_to_rad(45.0), deg_to_rad(30.0)))
		var ring: MeshInstance3D = _add_torus(holder, "BeaconHalo", 0.135, 0.165,
			Vector3(0.0, orb_base_y, 0.0), Vector3(1.0, 0.45, 1.0), ring_mat)
		_add_cyl(holder, "TinyCap", 0.012, 0.068, 0.065, 6, Vector3(0.0, 0.385, 0.0), mat_gold_soft)

		# Dedicated subtle local OmniLight3D toggled/pulsed cleanly by set_relay_state
		var light: OmniLight3D = OmniLight3D.new()
		light.name = "BeaconLight"
		light.position = Vector3(0.0, orb_base_y + 0.04, 0.0)
		light.light_color = Color(0.70, 0.82, 0.88, 1.0)
		light.light_energy = 0.0
		light.omni_range = 2.8
		light.omni_attenuation = 1.7
		light.shadow_enabled = false
		light.visible = false
		holder.add_child(light)

		results.append({
			"root": holder,
			"orb": orb,
			"ring": ring,
			"orb_mat": orb_mat,
			"ring_mat": ring_mat,
			"light": light,
			"base_y": orb_base_y,
			"state": &"dim",
		})

	return results


# ==============================================================================
# Shared Headless-Safe Helpers (`_fin()` on every PrimitiveMesh)
# ==============================================================================

static func _emit_night_light(cb: Callable, parent_node: Node3D, pos: Vector3,
		col: Color, energy: float, light_range: float) -> void:
	if cb.is_valid():
		cb.call(parent_node, pos, col, energy, light_range)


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


static func _metal(col: Color, rough: float, metallic: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = _matte(col, rough)
	m.metallic = metallic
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
