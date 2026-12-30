extends Node3D
## Tide Bulwark ("潮盾礁") — standalone original 3D coastal seawall barricade.
## - Sits centered on a 0.86-wide elevated road (foot at y = 0.0, front facing -Z).
## - Dimensions: width ~0.81 (0.78..0.84), depth ~0.37 (<=0.40), height ~0.595 (0.52..0.64).
## - Sculpted glazed sea-blue/teal ceramic enamel + cream scallop-shell flutes + golden anchor
##   & pearl crown (non-plant, no face/eyes, detailed front and rear, no health bar).
## - `set_integrity(fraction)` is idempotent in [0, 1] across intact / cracked / battered /
##   0.58s crumble-sink collapse; `pulse()` plays a short elastic impact tremor.
## - Never modifies root transform; pauses automatically when hidden or parent-paused; zero
##   per-frame allocations and Godot 4.3 headless-safe.

const COLLAPSE_SECONDS: float = 0.54
const PULSE_SECONDS: float = 0.24

static var _mesh_cache: Dictionary = {}

# Pre-allocated nodes & per-instance materials (zero runtime allocations)
var _rig: Node3D
var _left_wing: Node3D
var _center_core: Node3D
var _right_wing: Node3D
var _top_crest: Node3D
var _anchor_node: Node3D
var _pearl_node: MeshInstance3D
var _crack_a: Node3D
var _crack_b: Node3D
var _rubble_low: Node3D
var _shards: Array[MeshInstance3D] = []
var _shard_vel: Array[Vector3] = []
var _shard_spin: Array[Vector3] = []
var _shard_start: Array[Vector3] = []
var _shard_base_scale: Array[Vector3] = []
var _outer_rib_tips: Array[Node3D] = []

var _mat_enamel: StandardMaterial3D
var _mat_enamel_deep: StandardMaterial3D
var _mat_shell: StandardMaterial3D
var _mat_stone: StandardMaterial3D
var _mat_gold: StandardMaterial3D
var _mat_pearl: StandardMaterial3D

var _integrity: float = 1.0
var _tier: int = 3 # 3=intact, 2=cracked, 1=battered, 0=destroyed
var _destroyed: bool = false
var _collapse_t: float = 0.0
var _pulse_t: float = 0.0
var _built: bool = false


func _ready() -> void:
	if _built:
		return
	_built = true
	_build_model()
	_apply_tier(_compute_tier(_integrity), false)


## Idempotent durability update in [0.0, 1.0].
## - (0.66..1.0]: intact glazed shell & stone barrier.
## - (0.33..0.66]: visible fissures, chipped outer tips, slightly dulled glaze.
## - (0.0..0.33]: heavy fractures, sagging wings, askew anchor, dim pearl, rubble chips.
## - <= 0.0: triggers one-shot ~0.54s shattering collapse sinking into y = 0.
func set_integrity(fraction: float) -> void:
	var clamped: float = clampf(fraction, 0.0, 1.0)
	_integrity = clamped
	if not _built:
		return
	var next_tier: int = _compute_tier(clamped)
	if next_tier == 0:
		if not _destroyed:
			_destroyed = true
			_collapse_t = 0.0
			_tier = 0
			_begin_collapse()
		return
	# Restoring from destroyed (or switching tiers in Almanac) deterministically resets pieces
	var was_destroyed: bool = _destroyed
	_destroyed = false
	_collapse_t = 0.0
	if was_destroyed or next_tier != _tier:
		_tier = next_tier
		_apply_tier(next_tier, was_destroyed)


## Short elastic impact recoil when struck from -Z (does not modify root transform).
func pulse() -> void:
	if _destroyed or not _built:
		return
	_pulse_t = PULSE_SECONDS


func _compute_tier(f: float) -> int:
	if f <= 0.0001:
		return 0
	if f <= 0.33:
		return 1
	if f <= 0.66:
		return 2
	return 3


func _process(delta: float) -> void:
	if not _built or delta <= 0.0 or not is_visible_in_tree():
		return
	var dt: float = minf(delta, 0.05)

	if _destroyed:
		if _collapse_t < COLLAPSE_SECONDS:
			_collapse_t = minf(COLLAPSE_SECONDS, _collapse_t + dt)
			_step_collapse(_collapse_t / COLLAPSE_SECONDS)
		return

	if _pulse_t > 0.0:
		_pulse_t = maxf(0.0, _pulse_t - dt)
		var u: float = 1.0 - (_pulse_t / PULSE_SECONDS) # 0 -> 1
		var env: float = (1.0 - u) * (1.0 - u)
		var osc: float = sin(u * TAU * 1.85)
		var kick: float = sin(minf(u * 3.8, 1.0) * PI)
		_rig.position = Vector3(osc * 0.014 * env, -0.012 * kick * env, 0.042 * kick * env)
		_rig.rotation = Vector3(0.085 * kick * env, 0.0, osc * 0.045 * env)
		_rig.scale = Vector3(1.0 + 0.048 * kick * env, 1.0 - 0.072 * kick * env, 1.0 - 0.035 * kick * env)
		# Crisp cyan-white enamel flash on impact
		var flash: float = maxf(0.0, 1.0 - u * 2.4)
		_mat_enamel.emission_energy_multiplier = 0.08 + flash * 0.52
		if _pulse_t <= 0.0:
			_reset_rig_pose()
			_apply_material_state(_tier)


func _reset_rig_pose() -> void:
	_rig.position = Vector3.ZERO
	_rig.rotation = Vector3.ZERO
	_rig.scale = Vector3.ONE


func _build_model() -> void:
	_rig = Node3D.new()
	_rig.name = "BulwarkRig"
	add_child(_rig)

	# Soft elliptical ground shadow (cached mesh avoids Godot 4.3 headless free RID warning; *Shadow* auto-hidden in Almanac)
	var sh_mesh: CylinderMesh = _shadow_cyl_mesh()
	var sh_mi: MeshInstance3D = MeshInstance3D.new()
	sh_mi.name = "GroundShadow"
	sh_mi.mesh = sh_mesh
	sh_mi.position = Vector3(0.0, 0.003, 0.0)
	sh_mi.scale = Vector3(1.0, 1.0, 0.50)
	_rig.add_child(sh_mi)

	# Dedicated per-instance materials so damage dulling & impact flash never leak across instances
	_mat_enamel = _make_mat(Color("#2488a0"), 0.28, 0.16)
	_mat_enamel.emission_enabled = true
	_mat_enamel.emission = Color("#38c6d8")
	_mat_enamel.emission_energy_multiplier = 0.13
	_mat_enamel_deep = _make_mat(Color("#155370"), 0.36, 0.16)
	_mat_shell = _make_mat(Color("#ece1cb"), 0.58, 0.04)
	_mat_stone = _make_mat(Color("#c0bab0"), 0.86, 0.0)
	_mat_gold = _make_mat(Color("#ebb94c"), 0.30, 0.60)
	_mat_pearl = _make_mat(Color("#fff3e2"), 0.16, 0.12)
	_mat_pearl.emission_enabled = true
	_mat_pearl.emission = Color("#ffe5c4")
	_mat_pearl.emission_energy_multiplier = 0.36

	var mat_wet_foot: StandardMaterial3D = _make_mat(Color("#546b75"), 0.78, 0.06)
	var mat_crack: StandardMaterial3D = _make_mat(Color("#16232e"), 0.94, 0.0)
	var mat_brass_dark: StandardMaterial3D = _make_mat(Color("#735632"), 0.44, 0.54)

	# --- Sub-assemblies (LeftWing, CenterCore, RightWing, TopCrest) for clean multi-piece damage ---
	_left_wing = Node3D.new()
	_left_wing.name = "LeftWing"
	_rig.add_child(_left_wing)

	_center_core = Node3D.new()
	_center_core.name = "CenterCore"
	_rig.add_child(_center_core)

	_right_wing = Node3D.new()
	_right_wing.name = "RightWing"
	_rig.add_child(_right_wing)

	_top_crest = Node3D.new()
	_top_crest.name = "TopCrest"
	_rig.add_child(_top_crest)

	# 1. Grounded coastal masonry breakwater footing (y = 0.0 .. 0.14, width = 0.81, depth = 0.34)
	# Split into center + side masonry shoes so collapse separates naturally
	_add_box(_center_core, "FootWetCenter", Vector3(0.36, 0.044, 0.33), Vector3(0.0, 0.022, 0.0), mat_wet_foot)
	_add_box(_center_core, "PlinthCenter", Vector3(0.34, 0.105, 0.30), Vector3(0.0, 0.094, 0.0), _mat_stone)
	for side: float in [-1.0, 1.0]:
		var w_parent: Node3D = _left_wing if side < 0.0 else _right_wing
		var tag: String = "L" if side < 0.0 else "R"
		_add_box(w_parent, "FootWet_%s" % tag, Vector3(0.245, 0.044, 0.32), Vector3(side * 0.282, 0.022, 0.0), mat_wet_foot)
		_add_box(w_parent, "Plinth_%s" % tag, Vector3(0.235, 0.105, 0.29), Vector3(side * 0.278, 0.094, 0.0), _mat_stone)
		# Chunky corner sea-stone masonry quoins & brass mooring studs (keep x within ±0.405)
		_add_cyl(w_parent, "CornerQuoin_%s" % tag, 0.072, 0.082, 0.36, 8, Vector3(side * 0.323, 0.22, 0.0), _mat_enamel_deep)
		_add_cyl(w_parent, "CornerCap_%s" % tag, 0.068, 0.076, 0.044, 8, Vector3(side * 0.323, 0.415, 0.0), _mat_gold)
		_add_sph(w_parent, "CornerPearl_%s" % tag, 0.032, Vector3(side * 0.323, 0.452, 0.0), _mat_shell)

	# 2. Main arched sea-blue glazed enamel shield body (total width 0.78, depth 0.21..0.26)
	_add_box(_center_core, "EnamelWallCenter", Vector3(0.35, 0.34, 0.21), Vector3(0.0, 0.31, 0.005), _mat_enamel)
	_add_box(_center_core, "EnamelTrimLow", Vector3(0.36, 0.044, 0.26), Vector3(0.0, 0.155, 0.0), _mat_enamel_deep)
	for side: float in [-1.0, 1.0]:
		var w_parent: Node3D = _left_wing if side < 0.0 else _right_wing
		var tag: String = "L" if side < 0.0 else "R"
		_add_box(w_parent, "EnamelWall_%s" % tag, Vector3(0.21, 0.30, 0.19), Vector3(side * 0.23, 0.29, 0.01), _mat_enamel)
		_add_box(w_parent, "EnamelTrim_%s" % tag, Vector3(0.23, 0.044, 0.24), Vector3(side * 0.235, 0.155, 0.005), _mat_enamel_deep)

	# 3. Sculpted cream-ivory scallop-shell vertical ribs fanning cleanly under the golden coping arch
	var rib_mesh: ArrayMesh = _scallop_rib_mesh()
	var rib_specs: Array[Array] = [
		[-0.27, 0.420, -0.22, -1],
		[-0.18, 0.456, -0.14, -1],
		[-0.09, 0.478, -0.06, 0],
		[0.00, 0.488, 0.00, 0],
		[0.09, 0.478, 0.06, 0],
		[0.18, 0.456, 0.14, 1],
		[0.27, 0.420, 0.22, 1],
	]
	for i: int in range(rib_specs.size()):
		var spec: Array = rib_specs[i]
		var rx: float = float(spec[0])
		var rh: float = float(spec[1])
		var tilt_z: float = float(spec[2])
		var bucket: int = int(spec[3])
		var parent_n: Node3D = _left_wing if bucket < 0 else (_right_wing if bucket > 0 else _center_core)
		var rib_mi: MeshInstance3D = MeshInstance3D.new()
		rib_mi.name = "ScallopRib%d" % i
		rib_mi.mesh = rib_mesh
		rib_mi.material_override = _mat_shell
		var bow_z: float = -0.104 + absf(rx) * 0.12
		rib_mi.position = Vector3(rx, 0.135, bow_z)
		rib_mi.rotation = Vector3(-0.07, 0.0, tilt_z)
		rib_mi.scale = Vector3(0.95, rh - 0.135, 1.0)
		parent_n.add_child(rib_mi)
		if i == 0 or i == 6:
			_outer_rib_tips.append(rib_mi)

	# 4. Arched coping crest + golden scallop crown & luminous central pearl (top y = 0.595)
	_add_box(_top_crest, "CopingCenter", Vector3(0.32, 0.062, 0.26), Vector3(0.0, 0.505, 0.0), _mat_shell)
	_add_box(_top_crest, "CopingGoldBand", Vector3(0.34, 0.026, 0.28), Vector3(0.0, 0.472, 0.0), _mat_gold)
	for side: float in [-1.0, 1.0]:
		var w_parent: Node3D = _left_wing if side < 0.0 else _right_wing
		var tag: String = "L" if side < 0.0 else "R"
		_add_box(w_parent, "CopingWing_%s" % tag, Vector3(0.22, 0.052, 0.24),
			Vector3(side * 0.235, 0.455, 0.008), _mat_shell, Vector3(0.0, 0.0, -side * 0.24))
		_add_box(w_parent, "CopingGold_%s" % tag, Vector3(0.23, 0.022, 0.255),
			Vector3(side * 0.235, 0.428, 0.008), _mat_gold, Vector3(0.0, 0.0, -side * 0.24))

	# Golden crown shell cradle & lustrous central pearl at top (y_max = 0.594)
	_add_torus(_top_crest, "PearlCradle", 0.048, 0.072, Vector3(0.0, 0.538, -0.01), Vector3(1.15, 0.52, 1.0), _mat_gold)
	_pearl_node = _add_sph(_top_crest, "CenterPearl", 0.056, Vector3(0.0, 0.538, -0.01), _mat_pearl)

	# 5. Front (-Z) Nautical Escutcheon & Sculpted Burnished-Gold Anchor (zero face/eyes!)
	_anchor_node = Node3D.new()
	_anchor_node.name = "FrontAnchorEmblem"
	_anchor_node.position = Vector3(0.0, 0.305, -0.150)
	_center_core.add_child(_anchor_node)
	_add_cyl(_anchor_node, "ShieldBadge", 0.112, 0.104, 0.028, 8, Vector3(0.0, 0.0, 0.012), _mat_enamel_deep, Vector3(PI * 0.5, 0.0, 0.0))
	_add_torus(_anchor_node, "ShieldRim", 0.094, 0.114, Vector3(0.0, 0.0, -0.002), Vector3(1.0, 0.45, 1.0), _mat_gold, Vector3(PI * 0.5, 0.0, 0.0))
	# Golden nautical anchor (ring + stock + shank + curved fluke arms)
	_add_torus(_anchor_node, "AnchorRing", 0.016, 0.027, Vector3(0.0, 0.070, -0.012), Vector3(1.0, 0.55, 1.0), _mat_gold, Vector3(PI * 0.5, 0.0, 0.0))
	_add_box(_anchor_node, "AnchorStock", Vector3(0.088, 0.019, 0.018), Vector3(0.0, 0.040, -0.012), _mat_gold)
	_add_box(_anchor_node, "AnchorShank", Vector3(0.022, 0.128, 0.020), Vector3(0.0, -0.006, -0.012), _mat_gold)
	_add_box(_anchor_node, "AnchorCrown", Vector3(0.096, 0.022, 0.020), Vector3(0.0, -0.064, -0.012), _mat_gold)
	for side: float in [-1.0, 1.0]:
		var tag: String = "L" if side < 0.0 else "R"
		_add_box(_anchor_node, "AnchorFluke_%s" % tag, Vector3(0.022, 0.056, 0.020),
			Vector3(side * 0.052, -0.044, -0.012), _mat_gold, Vector3(0.0, 0.0, side * 0.52))

	# 6. Rear (+Z) Detailed Stone Counterfort Buttresses, Brass Tie-Bar & Glazed Medallion
	for bx: float in [-0.21, 0.0, 0.21]:
		var b_parent: Node3D = _left_wing if bx < -0.1 else (_right_wing if bx > 0.1 else _center_core)
		var bh: float = 0.26 if absf(bx) < 0.05 else 0.22
		_add_box(b_parent, "BackButtress_%.2f" % bx, Vector3(0.068, bh, 0.072),
			Vector3(bx, 0.13 + bh * 0.5, 0.106), _mat_stone, Vector3(-0.20, 0.0, 0.0))
		_add_box(b_parent, "BackBraceBolt_%.2f" % bx, Vector3(0.042, 0.042, 0.026),
			Vector3(bx, 0.34, 0.114), mat_brass_dark)
	_add_box(_center_core, "BackBrassBar", Vector3(0.54, 0.032, 0.026), Vector3(0.0, 0.34, 0.112), _mat_gold)
	_add_cyl(_center_core, "BackTealMedallion", 0.068, 0.068, 0.024, 8,
		Vector3(0.0, 0.34, 0.124), _mat_enamel_deep, Vector3(PI * 0.5, 0.0, 0.0))
	_add_sph(_center_core, "BackCenterRivet", 0.030, Vector3(0.0, 0.34, 0.134), _mat_gold)

	# 7. Damage Overlay Layer A (cracked tier <= 0.66) — dark jagged fissures on front & rear
	_crack_a = Node3D.new()
	_crack_a.name = "CrackLayerA"
	_crack_a.visible = false
	_center_core.add_child(_crack_a)
	_add_box(_crack_a, "CrackA1", Vector3(0.022, 0.20, 0.024), Vector3(-0.14, 0.36, -0.134), mat_crack, Vector3(0.0, 0.0, 0.38))
	_add_box(_crack_a, "CrackA2", Vector3(0.018, 0.14, 0.024), Vector3(-0.19, 0.24, -0.130), mat_crack, Vector3(0.0, 0.0, -0.45))
	_add_box(_crack_a, "CrackA3", Vector3(0.020, 0.18, 0.024), Vector3(0.16, 0.34, -0.132), mat_crack, Vector3(0.0, 0.0, -0.34))
	_add_box(_crack_a, "CrackABack", Vector3(0.022, 0.19, 0.024), Vector3(0.11, 0.31, 0.122), mat_crack, Vector3(0.0, 0.0, 0.32))

	# 8. Damage Overlay Layer B (heavily battered tier <= 0.33) — wide deep cross-fractures
	_crack_b = Node3D.new()
	_crack_b.name = "CrackLayerB"
	_crack_b.visible = false
	_center_core.add_child(_crack_b)
	_add_box(_crack_b, "CrackB1", Vector3(0.032, 0.26, 0.028), Vector3(0.06, 0.38, -0.138), mat_crack, Vector3(0.0, 0.0, 0.28))
	_add_box(_crack_b, "CrackB2", Vector3(0.028, 0.22, 0.028), Vector3(-0.08, 0.26, -0.138), mat_crack, Vector3(0.0, 0.0, -0.52))
	_add_box(_crack_b, "CrackB3", Vector3(0.18, 0.026, 0.028), Vector3(0.0, 0.44, -0.126), mat_crack, Vector3(0.0, 0.0, -0.12))
	_add_box(_crack_b, "CrackBTop", Vector3(0.034, 0.032, 0.25), Vector3(-0.05, 0.525, 0.0), mat_crack, Vector3(0.0, 0.25, 0.0))
	_add_box(_crack_b, "CrackBBack1", Vector3(0.028, 0.23, 0.028), Vector3(-0.12, 0.29, 0.124), mat_crack, Vector3(0.0, 0.0, -0.36))

	# 9. Small fallen stone & shell chips at the foot (strictly y >= 0, |z| <= 0.18 when visible!)
	_rubble_low = Node3D.new()
	_rubble_low.name = "FootChips"
	_rubble_low.visible = false
	_rig.add_child(_rubble_low)
	_add_box(_rubble_low, "Chip1", Vector3(0.064, 0.038, 0.052), Vector3(-0.25, 0.026, -0.145), _mat_shell, Vector3(0.08, 0.35, 0.10))
	_add_box(_rubble_low, "Chip2", Vector3(0.056, 0.034, 0.048), Vector3(0.24, 0.024, -0.142), _mat_enamel, Vector3(-0.06, -0.40, 0.09))
	_add_box(_rubble_low, "Chip3", Vector3(0.066, 0.038, 0.050), Vector3(-0.14, 0.025, 0.144), _mat_stone, Vector3(0.07, 0.45, -0.08))

	# 10. Pre-allocated shattering debris chunks (hidden until integrity == 0 collapse)
	var shard_specs: Array[Array] = [
		[Vector3(-0.24, 0.30, -0.06), Vector3(0.13, 0.11, 0.11), Vector3(-0.34, 0.38, -0.18), Vector3(3.4, 2.2, 4.1), _mat_shell],
		[Vector3(0.24, 0.32, -0.04), Vector3(0.13, 0.10, 0.11), Vector3(0.36, 0.42, -0.16), Vector3(-3.1, 2.6, -4.4), _mat_enamel],
		[Vector3(-0.08, 0.42, 0.04), Vector3(0.12, 0.10, 0.10), Vector3(-0.18, 0.50, 0.20), Vector3(4.2, -2.5, 3.0), _mat_shell],
		[Vector3(0.10, 0.40, 0.05), Vector3(0.11, 0.09, 0.10), Vector3(0.22, 0.46, 0.22), Vector3(-3.8, -2.8, -3.2), _mat_enamel_deep],
		[Vector3(0.0, 0.22, -0.09), Vector3(0.14, 0.09, 0.09), Vector3(0.05, 0.30, -0.26), Vector3(2.9, 3.5, -2.4), _mat_gold],
		[Vector3(-0.16, 0.16, 0.08), Vector3(0.14, 0.09, 0.11), Vector3(-0.26, 0.24, 0.18), Vector3(-2.6, 2.0, 3.6), _mat_stone],
	]
	for i: int in range(shard_specs.size()):
		var sp: Array = shard_specs[i]
		var start_p: Vector3 = sp[0] as Vector3
		var sz: Vector3 = sp[1] as Vector3
		var vel: Vector3 = sp[2] as Vector3
		var spin: Vector3 = sp[3] as Vector3
		var smat: StandardMaterial3D = sp[4] as StandardMaterial3D
		var sh: MeshInstance3D = _add_box(_rig, "CollapseShard%d" % i, sz, start_p, smat)
		sh.visible = false
		_shards.append(sh)
		_shard_start.append(start_p)
		_shard_vel.append(vel)
		_shard_spin.append(spin)
		_shard_base_scale.append(Vector3.ONE)


func _apply_tier(tier: int, reset_all: bool) -> void:
	if reset_all:
		_reset_rig_pose()
		_rig.visible = true
		for sh: MeshInstance3D in _shards:
			sh.visible = false
	_left_wing.visible = true
	_center_core.visible = true
	_right_wing.visible = true
	_top_crest.visible = true

	if tier == 3:
		# Intact crisp sea-shield
		_left_wing.position = Vector3.ZERO
		_left_wing.rotation = Vector3.ZERO
		_left_wing.scale = Vector3.ONE
		_right_wing.position = Vector3.ZERO
		_right_wing.rotation = Vector3.ZERO
		_right_wing.scale = Vector3.ONE
		_center_core.position = Vector3.ZERO
		_center_core.rotation = Vector3.ZERO
		_center_core.scale = Vector3.ONE
		_top_crest.position = Vector3.ZERO
		_top_crest.rotation = Vector3.ZERO
		_top_crest.scale = Vector3.ONE
		_anchor_node.rotation = Vector3.ZERO
		_pearl_node.visible = true
		_crack_a.visible = false
		_crack_b.visible = false
		_rubble_low.visible = false
		for tip: Node3D in _outer_rib_tips:
			tip.visible = true
	elif tier == 2:
		# Moderately damaged: cracks appear, outer wings tilt slightly, foot chips appear
		_left_wing.position = Vector3(-0.012, -0.012, 0.008)
		_left_wing.rotation = Vector3(0.03, 0.0, 0.068)
		_left_wing.scale = Vector3.ONE
		_right_wing.position = Vector3(0.012, -0.010, 0.006)
		_right_wing.rotation = Vector3(-0.02, 0.0, -0.062)
		_right_wing.scale = Vector3.ONE
		_center_core.position = Vector3.ZERO
		_center_core.rotation = Vector3(0.02, 0.0, 0.0)
		_center_core.scale = Vector3.ONE
		_top_crest.position = Vector3(0.0, -0.012, 0.008)
		_top_crest.rotation = Vector3(0.04, 0.0, -0.035)
		_top_crest.scale = Vector3.ONE
		_anchor_node.rotation = Vector3(0.0, 0.0, 0.09)
		_pearl_node.visible = true
		_crack_a.visible = true
		_crack_b.visible = false
		_rubble_low.visible = true
		for tip: Node3D in _outer_rib_tips:
			tip.visible = true
	else:
		# Heavily battered (tier == 1): deep fissures, sagging wings, missing outer scallop tips, askew anchor
		_left_wing.position = Vector3(-0.024, -0.036, 0.020)
		_left_wing.rotation = Vector3(0.07, -0.05, 0.145)
		_left_wing.scale = Vector3.ONE
		_right_wing.position = Vector3(0.024, -0.032, 0.018)
		_right_wing.rotation = Vector3(-0.06, 0.06, -0.135)
		_right_wing.scale = Vector3.ONE
		_center_core.position = Vector3(0.0, -0.022, 0.016)
		_center_core.rotation = Vector3(0.055, 0.0, -0.025)
		_center_core.scale = Vector3.ONE
		_top_crest.position = Vector3(0.012, -0.042, 0.024)
		_top_crest.rotation = Vector3(0.11, 0.04, -0.095)
		_top_crest.scale = Vector3.ONE
		_anchor_node.rotation = Vector3(0.0, 0.0, 0.22)
		_pearl_node.visible = false
		_crack_a.visible = true
		_crack_b.visible = true
		_rubble_low.visible = true
		for tip: Node3D in _outer_rib_tips:
			tip.visible = false

	_apply_material_state(tier)


func _apply_material_state(tier: int) -> void:
	if tier == 3:
		_mat_enamel.albedo_color = Color("#2488a0")
		_mat_enamel.roughness = 0.28
		_mat_enamel.emission_energy_multiplier = 0.13
		_mat_enamel_deep.albedo_color = Color("#155370")
		_mat_shell.albedo_color = Color("#ece1cb")
		_mat_stone.albedo_color = Color("#c0bab0")
		_mat_gold.albedo_color = Color("#ebb94c")
		_mat_pearl.albedo_color = Color("#fff3e2")
		_mat_pearl.emission_energy_multiplier = 0.36
	elif tier == 2:
		_mat_enamel.albedo_color = Color("#1f697d")
		_mat_enamel.roughness = 0.46
		_mat_enamel.emission_energy_multiplier = 0.03
		_mat_enamel_deep.albedo_color = Color("#113d52")
		_mat_shell.albedo_color = Color("#d8ceba")
		_mat_stone.albedo_color = Color("#9d9990")
		_mat_gold.albedo_color = Color("#c8983b")
		_mat_pearl.albedo_color = Color("#e6d8c4")
		_mat_pearl.emission_energy_multiplier = 0.14
	else:
		_mat_enamel.albedo_color = Color("#1c4d5c")
		_mat_enamel.roughness = 0.68
		_mat_enamel.emission_energy_multiplier = 0.0
		_mat_enamel_deep.albedo_color = Color("#102e3e")
		_mat_shell.albedo_color = Color("#afa695")
		_mat_stone.albedo_color = Color("#7a7772")
		_mat_gold.albedo_color = Color("#967432")
		_mat_pearl.albedo_color = Color("#aba094")
		_mat_pearl.emission_energy_multiplier = 0.0


func _begin_collapse() -> void:
	_pulse_t = 0.0
	_reset_rig_pose()
	_apply_material_state(1)
	_crack_a.visible = true
	_crack_b.visible = true
	_rubble_low.visible = true
	_pearl_node.visible = false
	for i: int in range(_shards.size()):
		var sh: MeshInstance3D = _shards[i]
		sh.visible = true
		sh.position = _shard_start[i]
		sh.rotation = Vector3.ZERO
		sh.scale = _shard_base_scale[i]
	_step_collapse(0.0)


func _step_collapse(u: float) -> void:
	# Smooth 0..1 collapse over 0.54s: main walls split outward & sink into road; shards tumble & vanish
	var sink_u: float = clampf((u - 0.10) / 0.90, 0.0, 1.0)
	var ease_in: float = sink_u * sink_u
	var s_wall: float = maxf(0.001, 1.0 - ease_in * 0.95)

	_left_wing.position = Vector3(-0.08 * u, -0.34 * ease_in, 0.04 * u)
	_left_wing.rotation = Vector3(0.28 * u, -0.18 * u, 0.62 * u)
	_left_wing.scale = Vector3(s_wall, s_wall, s_wall)

	_right_wing.position = Vector3(0.08 * u, -0.34 * ease_in, 0.04 * u)
	_right_wing.rotation = Vector3(-0.22 * u, 0.16 * u, -0.60 * u)
	_right_wing.scale = Vector3(s_wall, s_wall, s_wall)

	_center_core.position = Vector3(0.0, -0.40 * ease_in, 0.06 * u)
	_center_core.rotation = Vector3(0.42 * u, 0.0, -0.12 * u)
	_center_core.scale = Vector3(s_wall, s_wall, s_wall)

	_top_crest.position = Vector3(0.02 * u, -0.52 * ease_in + 0.06 * sin(minf(u * 2.5, 1.0) * PI), -0.05 * u)
	_top_crest.rotation = Vector3(-0.55 * u, 0.25 * u, 0.45 * u)
	_top_crest.scale = Vector3(s_wall, s_wall, s_wall)

	var t_sec: float = u * COLLAPSE_SECONDS
	var s_shard: float = maxf(0.001, 1.0 - clampf((u - 0.55) / 0.45, 0.0, 1.0))
	for i: int in range(_shards.size()):
		var sh: MeshInstance3D = _shards[i]
		var v: Vector3 = _shard_vel[i]
		var pos: Vector3 = _shard_start[i] + v * t_sec + Vector3(0.0, -1.95 * t_sec * t_sec, 0.0)
		pos.y = maxf(-0.08, pos.y - 0.12 * ease_in)
		sh.position = pos
		sh.rotation = _shard_spin[i] * t_sec
		sh.scale = Vector3(s_shard, s_shard, s_shard)

	if u >= 0.999:
		_rig.visible = false


static func _shadow_cyl_mesh() -> CylinderMesh:
	const KEY := "bulwark_shadow_cyl"
	if _mesh_cache.has(KEY):
		return _mesh_cache[KEY] as CylinderMesh
	var mat_shadow: StandardMaterial3D = StandardMaterial3D.new()
	mat_shadow.albedo_color = Color(0.06, 0.14, 0.22, 0.34)
	mat_shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_shadow.roughness = 1.0
	mat_shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = 0.41
	m.bottom_radius = 0.41
	m.height = 0.006
	m.radial_segments = 16
	m.material = mat_shadow
	_fin(m)
	_mesh_cache[KEY] = m
	return m


## Builds a shared cached sculpted tapered scallop-shell flute rib (y = 0 .. 1, depth convex toward -Z).
static func _scallop_rib_mesh() -> ArrayMesh:
	const KEY := "scallop_rib"
	if _mesh_cache.has(KEY):
		return _mesh_cache[KEY] as ArrayMesh
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 3-level tapered convex fluted rib (narrower near stone foot, wider & rounded near crest)
	var levels: Array[Array] = [
		[0.00, 0.028, 0.022],
		[0.52, 0.042, 0.036],
		[0.90, 0.046, 0.032],
		[1.00, 0.022, 0.012],
	]
	var rings: Array[Array] = []
	for row: Array in levels:
		var yv: float = float(row[0])
		var w: float = float(row[1])
		var d: float = float(row[2])
		rings.append([
			Vector3(-w, yv, 0.015),
			Vector3(-w * 0.65, yv, -d * 0.72),
			Vector3(0.0, yv, -d),
			Vector3(w * 0.65, yv, -d * 0.72),
			Vector3(w, yv, 0.015),
		])
	for r: int in range(rings.size() - 1):
		var a_ring: Array = rings[r]
		var b_ring: Array = rings[r + 1]
		for i: int in range(a_ring.size() - 1):
			var p00: Vector3 = a_ring[i] as Vector3
			var p01: Vector3 = a_ring[i + 1] as Vector3
			var p10: Vector3 = b_ring[i] as Vector3
			var p11: Vector3 = b_ring[i + 1] as Vector3
			var out_hint: Vector3 = Vector3((p00.x + p01.x) * 0.5, 0.0, -1.0).normalized()
			_tri_out(st, p00, p01, p11, out_hint)
			_tri_out(st, p00, p11, p10, out_hint)
	# Top cap
	var top_ring: Array = rings[rings.size() - 1]
	var top_c: Vector3 = Vector3(0.0, 1.01, -0.004)
	for i: int in range(top_ring.size() - 1):
		_tri_out(st, top_c, top_ring[i] as Vector3, top_ring[i + 1] as Vector3, Vector3.UP)

	st.index()
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.get_aabb()
	mesh.get_rid()
	_mesh_cache[KEY] = mesh
	return mesh


static func _tri_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, hint: Vector3) -> void:
	if (c - a).cross(b - a).dot(hint) < 0.0:
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)
	else:
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)


static func _make_mat(col: Color, rough: float, metallic: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metallic
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return m


static func _fin(mesh: PrimitiveMesh) -> PrimitiveMesh:
	mesh.get_aabb()
	mesh.get_rid()
	return mesh


static func _add_box(parent_n: Node3D, node_name: String, sz: Vector3, pos: Vector3,
		mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m: BoxMesh = BoxMesh.new()
	m.size = sz
	m.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _fin(m)
	mi.position = pos
	mi.rotation = rot
	parent_n.add_child(mi)
	return mi


static func _add_cyl(parent_n: Node3D, node_name: String, top_r: float, bot_r: float,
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
	parent_n.add_child(mi)
	return mi


static func _add_sph(parent_n: Node3D, node_name: String, r: float,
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
	parent_n.add_child(mi)
	return mi


static func _add_torus(parent_n: Node3D, node_name: String, inner_r: float, outer_r: float,
		pos: Vector3, scl: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m: TorusMesh = TorusMesh.new()
	m.inner_radius = inner_r
	m.outer_radius = outer_r
	m.rings = 16
	m.ring_segments = 8
	m.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _fin(m)
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	parent_n.add_child(mi)
	return mi
