extends Node3D
## Prism Spire ("棱光塔") — standalone original 3D coastal astronomical optical-refraction tower.
## - Single-tier brass observatory / double-headed optical telescope cradling a vertical lake-blue
##   prism crystal that splits gilded light symmetrically along local ±X (rotatable to world ±X / ±Z).
## - Foot at y = 0.0; max XZ radius <= 0.45 (~0.425); max height <= 1.18 (~1.145).
## - Direct child `MuzzlePoint` (Node3D) at Vector3(0.0, 0.88, 0.0).
## - Distinct silhouette from Arrow Tower & Frost Tower: open brass azimuth yoke + wide horizontal
##   double-headed gilded telescope barrels + vertical lake-blue faceted prism crystal.
## - Public API:
##   - `set_axis(along_x: bool, instant: bool = false) -> void`
##   - `pulse() -> void`
## - Never alters root transform; cached shared meshes (Godot 4.3 headless-safe); zero CPU cost
##   when hidden or parent-paused; zero per-frame allocations.

const MUZZLE_Y: float = 0.88
const PULSE_SECONDS: float = 0.26
const TURN_SPEED: float = 11.5

static var _mesh_cache: Dictionary = {}

var _rig: Node3D
var _head_pivot: Node3D
var _crystal_pivot: Node3D
var _barrel_group: Node3D
var _gimbal_ring: MeshInstance3D
var _flare_l: MeshInstance3D
var _flare_r: MeshInstance3D
var _prism_light: OmniLight3D

# Dedicated per-instance dynamic materials so pulse glow never leaks between towers
var _mat_crystal: StandardMaterial3D
var _mat_crystal_heart: StandardMaterial3D
var _mat_lens_gold: StandardMaterial3D
var _mat_flare: StandardMaterial3D

var _along_x: bool = true
var _head_yaw: float = 0.0
var _target_yaw: float = 0.0
var _phase: float = 0.0
var _pulse_t: float = 0.0
var _built: bool = false


func _ready() -> void:
	_ensure_built()
	_sync_processing()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_EXIT_TREE:
		_sync_processing()


func _sync_processing() -> void:
	var active: bool = _built and is_inside_tree() and is_visible_in_tree()
	set_process(active)


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_build_model()
	_target_yaw = _compute_target_yaw(_along_x)
	_head_yaw = _target_yaw
	_head_pivot.rotation.y = _head_yaw


func _compute_target_yaw(along_x: bool) -> float:
	var world_target: float = 0.0 if along_x else (PI * 0.5)
	if is_inside_tree():
		var parent_yaw: float = global_rotation.y
		return wrapf(world_target - parent_yaw, -PI, PI)
	return world_target


## Directs the twin gilded telescope barrels along world ±X (`along_x = true`) or world ±Z (`false`).
## When `instant = true` (or running headless / hidden), snaps immediately without lag.
func set_axis(along_x: bool, instant: bool = false) -> void:
	_along_x = along_x
	if not _built:
		return
	_target_yaw = _compute_target_yaw(along_x)
	if instant or not is_visible_in_tree() or DisplayServer.get_name() == "headless":
		_head_yaw = _target_yaw
		_head_pivot.rotation.y = _head_yaw


## Triggers a crisp ~0.26s firing luminescence surge across the lake-blue crystal & twin gold lenses.
func pulse() -> void:
	if not _built:
		return
	_pulse_t = PULSE_SECONDS
	if DisplayServer.get_name() == "headless":
		_apply_glow(0.85, 0.25)


func _process(delta: float) -> void:
	if not _built or delta <= 0.0 or not is_visible_in_tree():
		set_process(false)
		return
	var dt: float = minf(delta, 0.05)
	_phase = fposmod(_phase + dt * 2.4, TAU * 16.0)

	# 1. Smoothly rotate optical head along shortest arc toward target world axis (±X / ±Z)
	var target: float = _compute_target_yaw(_along_x)
	_target_yaw = target
	var diff: float = wrapf(_target_yaw - _head_yaw, -PI, PI)
	if absf(diff) > 0.001:
		var step: float = minf(1.0, dt * TURN_SPEED)
		_head_yaw = wrapf(_head_yaw + diff * step, -PI, PI)
		if absf(wrapf(_target_yaw - _head_yaw, -PI, PI)) < 0.004:
			_head_yaw = _target_yaw
		_head_pivot.rotation.y = _head_yaw

	# 2. Firing pulse envelope (fast luminous flash + smooth decay over ~0.26s)
	var flare: float = 0.0
	var flare_u: float = 0.0
	if _pulse_t > 0.0:
		_pulse_t = maxf(0.0, _pulse_t - dt)
		flare_u = 1.0 - (_pulse_t / PULSE_SECONDS)
		flare = sin(minf(flare_u * 2.8, 1.0) * PI * 0.5) * (1.0 - flare_u * flare_u)

	# 3. Gentle idle refraction shimmer on vertical lake-blue crystal & brass gimbal ring
	var breathe: float = 0.5 + 0.5 * sin(_phase * 1.4)
	_crystal_pivot.rotation.y = _phase * 0.55 + flare * 0.35
	_crystal_pivot.position.y = 0.865 + sin(_phase * 1.8) * 0.009 + flare * 0.012
	var c_scale: float = 1.0 + flare * 0.14
	_crystal_pivot.scale = Vector3(c_scale, 1.0 + flare * 0.08, c_scale)

	# Tiny crisp axial recoil shiver on dual brass telescope barrels during firing pulse
	var kick: float = sin(flare_u * PI) * flare
	_barrel_group.scale = Vector3(1.0 + kick * 0.055, 1.0 - kick * 0.035, 1.0 - kick * 0.035)
	_gimbal_ring.rotation.z = sin(_phase * 0.9) * 0.05 + kick * 0.10

	_apply_glow(flare, flare_u, breathe)


func _apply_glow(flare: float, flare_u: float, breathe: float = 0.5) -> void:
	_mat_crystal.emission_energy_multiplier = 0.16 + 0.08 * breathe + flare * 1.25
	_mat_crystal_heart.emission_energy_multiplier = 0.55 + 0.18 * breathe + flare * 1.85
	_mat_lens_gold.emission_energy_multiplier = 0.28 + 0.10 * (1.0 - breathe) + flare * 1.95
	_prism_light.light_energy = 0.22 + 0.08 * breathe + flare * 1.85

	var show_flare: bool = flare > 0.01
	_flare_l.visible = show_flare
	_flare_r.visible = show_flare
	if show_flare:
		var fs: float = 0.62 + flare_u * 0.72
		var f_col: Color = Color(1.0, 0.92, 0.56, clampf((1.0 - flare_u) * 0.92, 0.0, 1.0))
		_mat_flare.albedo_color = f_col
		_mat_flare.emission_energy_multiplier = 1.8 + flare * 2.4
		_flare_l.scale = Vector3(0.45, fs, fs)
		_flare_r.scale = Vector3(0.45, fs, fs)


func _build_model() -> void:
	# Direct child MuzzlePoint strictly at (0, 0.88, 0) per contract
	var muzzle := Node3D.new()
	muzzle.name = "MuzzlePoint"
	muzzle.position = Vector3(0.0, MUZZLE_Y, 0.0)
	add_child(muzzle)

	_rig = Node3D.new()
	_rig.name = "PrismRig"
	add_child(_rig)

	# Cached soft ground shadow disc (auto-hidden in Almanac via *Shadow*)
	var sh_mi := MeshInstance3D.new()
	sh_mi.name = "GroundShadow"
	sh_mi.mesh = _shadow_cyl_mesh()
	sh_mi.position = Vector3(0.0, 0.003, 0.0)
	_rig.add_child(sh_mi)

	# Rich sculpted coastal observatory palette: warm cream stone, deep navy-slate,
	# dark peacock-teal enamel, burnished antique brass & high-contrast faceted sapphire-lake crystal.
	var mat_marble: StandardMaterial3D = _make_emissive(Color("#e6dcc8"), Color("#544c3e"), 0.04, 0.72)
	var mat_navy_slate: StandardMaterial3D = _make_emissive(Color("#1b3b61"), Color("#102947"), 0.09, 0.38)
	mat_navy_slate.metallic = 0.22
	var mat_teal_enamel: StandardMaterial3D = _make_emissive(Color("#166f8a"), Color("#0d4d63"), 0.10, 0.28)
	mat_teal_enamel.metallic = 0.24
	var mat_brass: StandardMaterial3D = _make_emissive(Color("#c48625"), Color("#6e430b"), 0.06, 0.28)
	mat_brass.metallic = 0.58
	var mat_brass_bright: StandardMaterial3D = _make_emissive(Color("#e8b33c"), Color("#8c5c10"), 0.07, 0.22)
	mat_brass_bright.metallic = 0.60
	var mat_brass_dark: StandardMaterial3D = _make_emissive(Color("#5c3818"), Color("#2e1a08"), 0.04, 0.40)
	mat_brass_dark.metallic = 0.50

	_mat_crystal = _make_emissive(Color("#ffffff"), Color("#1589bd"), 0.18, 0.12)
	_mat_crystal.vertex_color_use_as_albedo = true
	_mat_crystal.vertex_color_is_srgb = true
	_mat_crystal.metallic = 0.14

	_mat_crystal_heart = _make_emissive(Color("#9ef2ff"), Color("#42d9f5"), 0.60, 0.10)

	_mat_lens_gold = _make_emissive(Color("#e89c24"), Color("#d47b12"), 0.30, 0.14)
	_mat_lens_gold.metallic = 0.28
	var mat_lens_glint: StandardMaterial3D = _make_emissive(Color("#fff4c4"), Color("#ffe082"), 0.65, 0.10)

	_mat_flare = StandardMaterial3D.new()
	_mat_flare.albedo_color = Color(1.0, 0.92, 0.56, 0.0)
	_mat_flare.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_flare.emission_enabled = true
	_mat_flare.emission = Color("#ffe070")
	_mat_flare.emission_energy_multiplier = 2.0
	_mat_flare.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_flare.cull_mode = BaseMaterial3D.CULL_DISABLED

	# ── 1. Circular Observatory Pedestal & Compass Azimuth Base (y = 0.0 .. 0.34, max r = 0.37) ──
	_add_cyl(_rig, "BaseFoot", 0.355, 0.370, 0.044, 12, Vector3(0.0, 0.022, 0.0), mat_navy_slate)
	_add_cyl(_rig, "BaseDrum", 0.305, 0.340, 0.125, 12, Vector3(0.0, 0.106, 0.0), mat_marble)
	_add_cyl(_rig, "BaseDomeStep", 0.245, 0.285, 0.078, 12, Vector3(0.0, 0.206, 0.0), mat_navy_slate)
	_add_torus(_rig, "AzimuthDialRim", 0.228, 0.278, Vector3(0.0, 0.246, 0.0), Vector3(1.0, 0.44, 1.0), mat_brass_bright)
	_add_cyl(_rig, "TurntableNeck", 0.165, 0.210, 0.088, 12, Vector3(0.0, 0.292, 0.0), mat_teal_enamel)
	_add_torus(_rig, "GearCollar", 0.148, 0.184, Vector3(0.0, 0.336, 0.0), Vector3(1.0, 0.50, 1.0), mat_brass)

	# 4 angled brass observatory buttress legs & compass cardinal rivets (distinct from square towers)
	for i: int in range(4):
		var a: float = PI * 0.25 + float(i) * (PI * 0.5)
		var dx: float = sin(a)
		var dz: float = cos(a)
		_add_box(_rig, "TripodRib%d" % i, Vector3(0.048, 0.205, 0.076),
			Vector3(dx * 0.268, 0.135, dz * 0.268), mat_brass, Vector3(-0.34, a, 0.0))
		_add_sph(_rig, "CompassRivet%d" % i, 0.028, Vector3(dx * 0.295, 0.238, dz * 0.295), mat_brass_bright)

	# ── 2. Rotating Brass Observatory Yoke & Twin Double-Headed Telescope Head ──
	_head_pivot = Node3D.new()
	_head_pivot.name = "OpticalHead"
	_rig.add_child(_head_pivot)

	# Turntable plate & lower pedestal cup beneath the prism crystal
	_add_cyl(_head_pivot, "YokeBasePlate", 0.185, 0.195, 0.046, 12, Vector3(0.0, 0.365, 0.0), mat_brass_dark)
	_add_cyl(_head_pivot, "CrystalSeat", 0.105, 0.140, 0.074, 8, Vector3(0.0, 0.422, 0.0), mat_brass_bright)
	_add_cyl(_head_pivot, "CrossBar", 0.056, 0.056, 0.36, 8, Vector3(0.0, 0.405, 0.0), mat_brass, Vector3(PI * 0.5, 0.0, 0.0))

	# Two slender curved brass yoke arms on local ±Z (leaving local ±X optical beamline 100% open!)
	for side_z: float in [-1.0, 1.0]:
		var tag: String = "N" if side_z < 0.0 else "S"
		_add_box(_head_pivot, "YokeArmLow_%s" % tag, Vector3(0.074, 0.24, 0.056),
			Vector3(0.0, 0.515, side_z * 0.175), mat_brass, Vector3(side_z * 0.16, 0.0, 0.0))
		_add_box(_head_pivot, "YokeArmHigh_%s" % tag, Vector3(0.068, 0.265, 0.052),
			Vector3(0.0, 0.755, side_z * 0.188), mat_brass_bright, Vector3(-side_z * 0.08, 0.0, 0.0))
		# Brass trunnion bearing hub at y = 0.88 holding the horizontal telescope housing
		_add_cyl(_head_pivot, "TrunnionHub_%s" % tag, 0.064, 0.064, 0.046, 10,
			Vector3(0.0, MUZZLE_Y, side_z * 0.188), mat_brass_bright, Vector3(PI * 0.5, 0.0, 0.0))
		_add_sph(_head_pivot, "TrunnionCap_%s" % tag, 0.036, Vector3(0.0, MUZZLE_Y, side_z * 0.214), mat_teal_enamel)

	# Delicate vertical brass astrolabe meridian arc framing the central prism (aligned in ZY plane -> clears ±X!)
	_gimbal_ring = _add_torus(_head_pivot, "MeridianRing", 0.205, 0.232,
		Vector3(0.0, 0.865, 0.0), Vector3(0.85, 1.0, 1.0), mat_brass_bright, Vector3(0.0, 0.0, PI * 0.5))

	# ── 3. Twin Gilded Double-Headed Refracting Telescope Barrels along local ±X (r_max = 0.422 <= 0.45!) ──
	_barrel_group = Node3D.new()
	_barrel_group.name = "DualTelescope"
	_barrel_group.position = Vector3(0.0, MUZZLE_Y, 0.0)
	_head_pivot.add_child(_barrel_group)

	# Central open optical collar ring around the vertical crystal
	_add_torus(_barrel_group, "OpticalHubRing", 0.138, 0.172, Vector3.ZERO, Vector3(1.0, 0.55, 1.0), mat_brass)

	for side_x: float in [-1.0, 1.0]:
		var tag: String = "L" if side_x < 0.0 else "R"
		var b_rot := Vector3(0.0, 0.0, -side_x * PI * 0.5)
		# Inner stepped telescope tube (deep teal-navy enamel wrapped in gleaming brass bands)
		_add_cyl(_barrel_group, "TubeInner_%s" % tag, 0.095, 0.074, 0.135, 12,
			Vector3(side_x * 0.205, 0.0, 0.0), mat_teal_enamel, b_rot)
		# Outer flared gilded brass reflector bell (reaches x = ±0.392, radial max <= 0.415 <= 0.45!)
		_add_cyl(_barrel_group, "BrassBell_%s" % tag, 0.132, 0.098, 0.118, 12,
			Vector3(side_x * 0.324, 0.0, 0.0), mat_brass_bright, b_rot)
		# Stepped brass focusing collar rings & dark antique-bronze shadow recess
		_add_torus(_barrel_group, "BarrelBandMid_%s" % tag, 0.084, 0.114,
			Vector3(side_x * 0.264, 0.0, 0.0), Vector3(1.0, 0.58, 1.0), mat_brass_dark, b_rot)
		_add_torus(_barrel_group, "BarrelBandInner_%s" % tag, 0.072, 0.096,
			Vector3(side_x * 0.165, 0.0, 0.0), Vector3(1.0, 0.55, 1.0), mat_brass_dark, b_rot)
		_add_torus(_barrel_group, "ApertureRecess_%s" % tag, 0.106, 0.130,
			Vector3(side_x * 0.368, 0.0, 0.0), Vector3(1.0, 0.65, 1.0), mat_brass_dark, b_rot)
		_add_torus(_barrel_group, "ApertureRim_%s" % tag, 0.115, 0.142,
			Vector3(side_x * 0.382, 0.0, 0.0), Vector3(1.0, 0.55, 1.0), mat_brass_bright, b_rot)
		# Domed warm-amber condensing mirror lens with crisp upper specular highlight bead
		var lens_mi := _add_sph(_barrel_group, "GoldLens_%s" % tag, 0.108,
			Vector3(side_x * 0.370, 0.0, 0.0), _mat_lens_gold)
		lens_mi.scale = Vector3(0.32, 1.0, 1.0)
		var glint_mi := _add_sph(_barrel_group, "LensGlint_%s" % tag, 0.032,
			Vector3(side_x * 0.394, 0.036, 0.024), mat_lens_glint)
		glint_mi.scale = Vector3(0.45, 0.85, 0.85)
		# Tiny central brass sight-vane on top of each barrel for astronomical character
		_add_box(_barrel_group, "SightFin_%s" % tag, Vector3(0.105, 0.042, 0.022),
			Vector3(side_x * 0.298, 0.122, 0.0), mat_brass_dark)

	# Pre-allocated twin firing glint halos right at both ±X apertures (kept within r <= 0.43)
	_flare_l = _add_torus(_barrel_group, "ApertureFlareL", 0.088, 0.150,
		Vector3(-0.394, 0.0, 0.0), Vector3(0.45, 1.0, 1.0), _mat_flare, Vector3(0.0, 0.0, PI * 0.5))
	_flare_l.visible = false
	_flare_r = _add_torus(_barrel_group, "ApertureFlareR", 0.088, 0.150,
		Vector3(0.394, 0.0, 0.0), Vector3(0.45, 1.0, 1.0), _mat_flare, Vector3(0.0, 0.0, -PI * 0.5))
	_flare_r.visible = false

	# ── 4. Vertical Lake-Blue Refracting Prism Crystal (y = 0.54 .. 1.145 <= 1.18!) ──
	_crystal_pivot = Node3D.new()
	_crystal_pivot.name = "PrismCrystal"
	_crystal_pivot.position = Vector3(0.0, 0.865, 0.0)
	_head_pivot.add_child(_crystal_pivot)

	var prism_mi := MeshInstance3D.new()
	prism_mi.name = "LakeBluePrism"
	prism_mi.mesh = _lake_prism_mesh()
	prism_mi.material_override = _mat_crystal
	prism_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crystal_pivot.add_child(prism_mi)

	# Delicate antique-bronze crown & waist bezel filigree framing the faceted lake-blue crystal
	_add_torus(_crystal_pivot, "CrystalWaistBand", 0.110, 0.128, Vector3.ZERO, Vector3(1.0, 0.42, 1.0), mat_brass_dark)
	_add_cyl(_crystal_pivot, "CrystalTopCap", 0.020, 0.056, 0.058, 6, Vector3(0.0, 0.228, 0.0), mat_brass_bright)
	_add_cyl(_crystal_pivot, "CrystalBotCap", 0.054, 0.018, 0.058, 6, Vector3(0.0, -0.242, 0.0), mat_brass_dark)

	# Luminous cyan-white vertical refraction core needle (internal, off in idle so facets stay crisp)
	var heart_mi := _add_cyl(_crystal_pivot, "PrismHeart", 0.032, 0.032, 0.16, 6, Vector3.ZERO, _mat_crystal_heart)
	heart_mi.visible = false

	# Slender gilded crown finial capping the meridian ring at y = 1.142 (strictly <= 1.18)
	_add_sph(_head_pivot, "CrownOrb", 0.036, Vector3(0.0, 1.110, 0.0), mat_brass_bright)

	# Subtle balanced optical glow (gentle at idle so facets keep contrast; surges during pulse())
	_prism_light = OmniLight3D.new()
	_prism_light.name = "PrismGlow"
	_prism_light.position = Vector3(0.0, MUZZLE_Y, 0.0)
	_prism_light.light_color = Color("#8eeeff")
	_prism_light.light_energy = 0.24
	_prism_light.omni_range = 2.2
	_prism_light.omni_attenuation = 1.6
	_prism_light.shadow_enabled = false
	_rig.add_child(_prism_light)


# ── Cached Geometry Builders (Godot 4.3 headless-safe via static cache + get_rid()) ──

static func _make_emissive(albedo: Color, glow: Color, energy: float, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = rough
	mat.emission_enabled = true
	mat.emission = glow
	mat.emission_energy_multiplier = energy
	return mat


static func _shadow_cyl_mesh() -> CylinderMesh:
	var key: String = "prism_shadow_cyl"
	if not _mesh_cache.has(key):
		var c := CylinderMesh.new()
		c.top_radius = 0.40
		c.bottom_radius = 0.40
		c.height = 0.004
		c.radial_segments = 16
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.03, 0.09, 0.14, 0.28)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.roughness = 1.0
		c.material = m
		c.get_rid()
		_mesh_cache[key] = c
	return _mesh_cache[key] as CylinderMesh


## Custom vertical hexagonal faceted lake-blue prism crystal (local y in [-0.275 .. +0.258], r = 0.114).
## Uses outward-facing CCW winding (viewed from outside) with crisp flat facet normals & sapphire-to-aqua shading.
static func _lake_prism_mesh() -> ArrayMesh:
	var key: String = "prism_crystal_v3"
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides: int = 6
	var r_waist: float = 0.122
	var r_shoulder: float = 0.098
	var y_tip_top: float = 0.258
	var y_sh_top: float = 0.118
	var y_sh_bot: float = -0.125
	var y_tip_bot: float = -0.275

	# Crisp sapphire-to-aqua facet palette with distinct alternating light/shadow planes
	var col_top_bright := Color("#a8f4ff")
	var col_top_mid := Color("#36cbe8")
	var col_body_a := Color("#1ca8dc")
	var col_body_b := Color("#0f6fa8")
	var col_lo_a := Color("#0c5b94")
	var col_lo_b := Color("#073c6e")
	var col_bot_a := Color("#083766")
	var col_bot_b := Color("#04224a")

	var p_top := Vector3(0.0, y_tip_top, 0.0)
	var p_bot := Vector3(0.0, y_tip_bot, 0.0)

	for i: int in range(sides):
		# Decreasing angle gives outward-facing normals for (a0 -> a1 -> down) in Godot's right-handed space
		var a0: float = -float(i) * (TAU / float(sides))
		var a1: float = -float(i + 1) * (TAU / float(sides))
		var even: bool = (i % 2 == 0)

		var u0 := Vector3(cos(a0) * r_shoulder, y_sh_top, sin(a0) * r_shoulder)
		var u1 := Vector3(cos(a1) * r_shoulder, y_sh_top, sin(a1) * r_shoulder)
		var m0 := Vector3(cos(a0) * r_waist, 0.0, sin(a0) * r_waist)
		var m1 := Vector3(cos(a1) * r_waist, 0.0, sin(a1) * r_waist)
		var b0 := Vector3(cos(a0) * r_shoulder, y_sh_bot, sin(a0) * r_shoulder)
		var b1 := Vector3(cos(a1) * r_shoulder, y_sh_bot, sin(a1) * r_shoulder)

		# Outward-facing facets (CCW from outside; flat normals computed per triangle!)
		_flat_tri(st, p_top, u1, u0, col_top_bright if even else col_top_mid)
		_flat_quad(st, u0, u1, m1, m0, col_body_a if even else col_body_b)
		_flat_quad(st, m0, m1, b1, b0, col_lo_a if even else col_lo_b)
		_flat_tri(st, b0, b1, p_bot, col_bot_a if even else col_bot_b)

	var mesh: ArrayMesh = st.commit()
	mesh.get_rid()
	_mesh_cache[key] = mesh
	return mesh


static func _flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n: Vector3 = (b - a).cross(c - a).normalized()
	st.set_normal(n)
	st.set_color(col); st.add_vertex(a)
	st.set_color(col); st.add_vertex(b)
	st.set_color(col); st.add_vertex(c)


static func _flat_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_flat_tri(st, a, b, c, col)
	_flat_tri(st, a, c, d, col)


static func _cached_box(sz: Vector3) -> BoxMesh:
	var key: String = "b_%d_%d_%d" % [roundi(sz.x * 1000.0), roundi(sz.y * 1000.0), roundi(sz.z * 1000.0)]
	if not _mesh_cache.has(key):
		var m := BoxMesh.new()
		m.size = sz
		m.get_rid()
		_mesh_cache[key] = m
	return _mesh_cache[key] as BoxMesh


static func _cached_cyl(rt: float, rb: float, h: float, segs: int) -> CylinderMesh:
	var key: String = "c_%d_%d_%d_%d" % [roundi(rt * 1000.0), roundi(rb * 1000.0), roundi(h * 1000.0), segs]
	if not _mesh_cache.has(key):
		var m := CylinderMesh.new()
		m.top_radius = rt
		m.bottom_radius = rb
		m.height = h
		m.radial_segments = segs
		m.get_rid()
		_mesh_cache[key] = m
	return _mesh_cache[key] as CylinderMesh


static func _cached_sph(r: float) -> SphereMesh:
	var key: String = "s_%d" % roundi(r * 1000.0)
	if not _mesh_cache.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = 14
		m.rings = 8
		m.get_rid()
		_mesh_cache[key] = m
	return _mesh_cache[key] as SphereMesh


static func _cached_torus(ri: float, ro: float) -> TorusMesh:
	var key: String = "t_%d_%d" % [roundi(ri * 1000.0), roundi(ro * 1000.0)]
	if not _mesh_cache.has(key):
		var m := TorusMesh.new()
		m.inner_radius = ri
		m.outer_radius = ro
		m.rings = 20
		m.ring_segments = 8
		m.get_rid()
		_mesh_cache[key] = m
	return _mesh_cache[key] as TorusMesh


func _add_box(parent: Node3D, n: String, sz: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = _cached_box(sz)
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, n: String, rt: float, rb: float, h: float, segs: int, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = _cached_cyl(rt, rb, h, segs)
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_sph(parent: Node3D, n: String, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = _cached_sph(r)
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_torus(parent: Node3D, n: String, ri: float, ro: float, pos: Vector3, scl: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = _cached_torus(ri, ro)
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
