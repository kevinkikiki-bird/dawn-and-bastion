extends Node3D
## Kindling Beacon ("引火灯塔") — standalone original 3D coastal bronze hanging-lantern fire tower.
## - Sits on a fixed roadside tower pad (foot at y = 0.0, front facing -Z).
## - Dimensions: max XZ radius <= 0.43 (~0.39), height ~1.24 (1.15..1.28), flame center y = 0.91.
## - Open-sided gilded-plumage brazier & elevated sea-teal lantern canopy leave the 3D flame core
##   unobstructed from 35° isometric gameplay views in all quadrants; warm backlit copper-teal shaft
##   and 4-sided ruby lantern windows prevent dark/black shadow silhouettes day or night.
## - Contains NO `EmitterCrystal` or `MuzzlePoint` nodes so turret motion rigs never hijack it.
## - Continuous lively idle flicker in 3D sculpted flame + ember motes; `pulse()` triggers a crisp
##   ~0.22s bright ignition bloom when lighting arrows.
## - Never alters root transform; pauses automatically when hidden or parent-paused; zero
##   per-frame allocations and Godot 4.3 headless-safe.

const FLAME_CENTER_Y: float = 0.91
const PULSE_SECONDS: float = 0.22

static var _mesh_cache: Dictionary = {}

var _rig: Node3D
var _flame_outer: MeshInstance3D
var _flame_inner: MeshInstance3D
var _flame_heart: MeshInstance3D
var _flare_halo: Node3D
var _flare_ring: MeshInstance3D
var _plumes: Array[Node3D] = []
var _plume_base_rot: Array[Vector3] = []
var _sparks: Array[MeshInstance3D] = []
var _beacon_light: OmniLight3D

# Dedicated per-instance glowing materials for zero-allocation pulse brightening
var _mat_flame_outer: StandardMaterial3D
var _mat_flame_inner: StandardMaterial3D
var _mat_flame_heart: StandardMaterial3D
var _mat_crimson_glass: StandardMaterial3D
var _mat_flare: StandardMaterial3D

var _phase: float = 0.0
var _pulse_t: float = 0.0
var _built: bool = false


func _ready() -> void:
	if _built:
		return
	_built = true
	_build_model()


## Triggers an unmistakable ~0.22s radiant ignition flare when an arrow lights through the beacon.
func pulse() -> void:
	if not _built:
		return
	_pulse_t = PULSE_SECONDS


func _process(delta: float) -> void:
	if not _built or delta <= 0.0 or not is_visible_in_tree():
		return
	var dt: float = minf(delta, 0.05)
	_phase = fposmod(_phase + dt * 3.9, TAU * 16.0)

	var flare: float = 0.0
	var flare_u: float = 0.0
	if _pulse_t > 0.0:
		_pulse_t = maxf(0.0, _pulse_t - dt)
		flare_u = 1.0 - (_pulse_t / PULSE_SECONDS) # 0 -> 1
		# Fast snap rise, smooth radiant decay over ~0.22s
		flare = sin(minf(flare_u * 2.5, 1.0) * PI * 0.5) * (1.0 - flare_u * flare_u)

	# 1. Organic dual-layer flowing 3D flame dance centered cleanly at y = 0.91
	var sway_x: float = sin(_phase * 1.15) * 0.09 + cos(_phase * 2.30) * 0.04
	var sway_z: float = cos(_phase * 1.35) * 0.08 + sin(_phase * 2.10) * 0.035
	var breathe: float = 0.5 + 0.5 * sin(_phase * 1.95)
	var boost: float = 1.0 + flare * 0.62

	_flame_outer.position = Vector3(0.0, FLAME_CENTER_Y + flare * 0.022, 0.0)
	_flame_outer.rotation = Vector3(sway_z, _phase * 0.58, sway_x)
	_flame_outer.scale = Vector3(
		(0.96 + 0.09 * (1.0 - breathe)) * (1.0 + flare * 0.52),
		(0.95 + 0.14 * breathe) * boost,
		(0.96 + 0.09 * (1.0 - breathe)) * (1.0 + flare * 0.52)
	)

	_flame_inner.position = Vector3(0.0, FLAME_CENTER_Y - 0.006 + flare * 0.018, 0.0)
	_flame_inner.rotation = Vector3(-sway_z * 0.8, -_phase * 0.88, -sway_x * 0.8)
	_flame_inner.scale = Vector3(
		(0.96 + 0.08 * breathe) * (1.0 + flare * 0.56),
		(0.94 + 0.15 * (1.0 - breathe)) * (1.0 + flare * 0.66),
		(0.96 + 0.08 * breathe) * (1.0 + flare * 0.56)
	)

	var heart_s: float = (0.95 + 0.12 * sin(_phase * 2.8)) * (1.0 + flare * 0.58)
	_flame_heart.position = Vector3(0.0, FLAME_CENTER_Y - 0.012, 0.0)
	_flame_heart.scale = Vector3(heart_s, heart_s * 1.22, heart_s)

	# 2. Golden brazier plumage flutter & vivid ruby lantern glow boost on ignition
	for i: int in range(_plumes.size()):
		var base_r: Vector3 = _plume_base_rot[i]
		var flutter: float = flare * 0.18 + sin(_phase * 0.8 + float(i) * 0.8) * 0.016
		_plumes[i].rotation = Vector3(base_r.x + flutter, base_r.y, base_r.z)

	_mat_flame_outer.emission_energy_multiplier = 0.72 + 0.16 * breathe + flare * 1.45
	_mat_flame_inner.emission_energy_multiplier = 1.25 + 0.22 * (1.0 - breathe) + flare * 1.75
	_mat_flame_heart.emission_energy_multiplier = 1.95 + flare * 2.15
	_mat_crimson_glass.emission_energy_multiplier = 0.86 + 0.14 * breathe + flare * 1.35
	_beacon_light.light_energy = 1.45 + 0.22 * breathe + flare * 2.55

	# 3. Bold expanding ignition bloom sunburst & golden ring clearly readable at 1280x720
	var halo_vis: bool = flare > 0.01
	_flare_halo.visible = halo_vis
	_flare_ring.visible = halo_vis
	if halo_vis:
		var hs: float = 0.65 + flare_u * 1.45
		_flare_halo.rotation.y = flare_u * 1.8
		_flare_halo.scale = Vector3(hs, hs, hs)
		var rs: float = 0.60 + flare_u * 1.65
		_flare_ring.scale = Vector3(rs, 0.48, rs)
		_mat_flare.albedo_color = Color(1.0, 0.86, 0.38, clampf((1.0 - flare_u) * 0.96, 0.0, 1.0))
		_mat_flare.emission_energy_multiplier = 1.6 + flare * 2.6

	# 4. Pre-allocated rising miniature amber ember motes cycling cleanly above brazier
	for i: int in range(_sparks.size()):
		var cyc: float = fposmod(_phase * 0.21 + float(i) * 0.25, 1.0)
		var ang: float = _phase * 0.48 + float(i) * (TAU / float(_sparks.size()))
		var rad: float = 0.075 + 0.068 * sin(cyc * PI) + flare * 0.06
		var sp: MeshInstance3D = _sparks[i]
		sp.position = Vector3(cos(ang) * rad, FLAME_CENTER_Y - 0.02 + cyc * 0.26, sin(ang) * rad)
		var ss: float = maxf(0.01, sin(cyc * PI) * (1.0 + flare * 0.72))
		sp.scale = Vector3(ss, ss * 1.40, ss)


func _build_model() -> void:
	_rig = Node3D.new()
	_rig.name = "BeaconRig"
	add_child(_rig)

	# Cached shadow disc (auto-hidden by model_preview.gd via *Shadow*, headless-safe)
	var sh_mi: MeshInstance3D = MeshInstance3D.new()
	sh_mi.name = "GroundShadow"
	sh_mi.mesh = _shadow_cyl_mesh()
	sh_mi.position = Vector3(0.0, 0.003, 0.0)
	_rig.add_child(sh_mi)

	# Bright, backlit-friendly glazed sea-teal, warm antique copper-bronze & cream limestone palette
	# (low metallic + gentle warm/teal self-lift so shadow sides NEVER go pitch-black in Q0 day/night!)
	var mat_stone: StandardMaterial3D = _make_mat(Color("#efe5d0"), 0.78, 0.02)
	var mat_copper: StandardMaterial3D = _make_emissive(Color("#b86e42"), Color("#6b3216"), 0.16, 0.48)
	mat_copper.metallic = 0.26
	var mat_copper_warm: StandardMaterial3D = _make_emissive(Color("#cf834c"), Color("#803f1c"), 0.18, 0.42)
	mat_copper_warm.metallic = 0.30
	var mat_bronze_foot: StandardMaterial3D = _make_emissive(Color("#5a3e30"), Color("#2c1a12"), 0.12, 0.56)
	mat_bronze_foot.metallic = 0.24
	var mat_teal_glaze: StandardMaterial3D = _make_emissive(Color("#2e989e"), Color("#1a6d78"), 0.18, 0.34)
	mat_teal_glaze.metallic = 0.14
	var mat_teal_dome: StandardMaterial3D = _make_emissive(Color("#3db4b8"), Color("#227f8a"), 0.20, 0.30)
	mat_teal_dome.metallic = 0.14
	var mat_gold: StandardMaterial3D = _make_emissive(Color("#f2c14e"), Color("#b87a1c"), 0.14, 0.32)
	mat_gold.metallic = 0.48
	var mat_ember_bed: StandardMaterial3D = _make_emissive(Color("#c4280a"), Color("#ff4c10"), 1.25, 0.32)

	_mat_crimson_glass = _make_emissive(Color("#eb4422"), Color("#ff6220"), 0.88, 0.16)
	_mat_crimson_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_crimson_glass.albedo_color.a = 0.86

	_mat_flame_outer = _make_emissive(Color("#f4440e"), Color("#e8420c"), 0.75, 0.18)
	_mat_flame_outer.vertex_color_use_as_albedo = true
	_mat_flame_outer.vertex_color_is_srgb = true

	_mat_flame_inner = _make_emissive(Color("#ffaa1c"), Color("#ff9818"), 1.30, 0.14)
	_mat_flame_inner.vertex_color_use_as_albedo = true
	_mat_flame_inner.vertex_color_is_srgb = true

	_mat_flame_heart = _make_emissive(Color("#fff6b4"), Color("#ffe674"), 2.10, 0.10)

	_mat_flare = StandardMaterial3D.new()
	_mat_flare.albedo_color = Color(1.0, 0.86, 0.38, 0.0)
	_mat_flare.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_flare.emission_enabled = true
	_mat_flare.emission = Color("#ffd44e")
	_mat_flare.emission_energy_multiplier = 2.0
	_mat_flare.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_flare.cull_mode = BaseMaterial3D.CULL_DISABLED

	# 1. Stepped octagonal coastal stone, glazed sea-teal & bronze plinth (y = 0.0 .. 0.24, max r = 0.39)
	_add_cyl(_rig, "PlinthFoot", 0.375, 0.390, 0.048, 8, Vector3(0.0, 0.024, 0.0), mat_bronze_foot, Vector3(0.0, PI / 8.0, 0.0))
	_add_cyl(_rig, "PlinthStone", 0.315, 0.355, 0.118, 8, Vector3(0.0, 0.106, 0.0), mat_stone, Vector3(0.0, PI / 8.0, 0.0))
	_add_cyl(_rig, "PlinthPatina", 0.275, 0.305, 0.054, 8, Vector3(0.0, 0.188, 0.0), mat_teal_glaze, Vector3(0.0, PI / 8.0, 0.0))
	_add_torus(_rig, "PlinthGoldRim", 0.242, 0.285, Vector3(0.0, 0.220, 0.0), Vector3(1.0, 0.46, 1.0), mat_gold)

	# 2. Luminous warm copper-and-teal lantern shaft with 4 vertical gilded pilasters & 4-sided ruby windows
	_add_cyl(_rig, "LanternShaft", 0.135, 0.190, 0.44, 8, Vector3(0.0, 0.44, 0.0), mat_copper)
	_add_cyl(_rig, "ShaftLowerTeal", 0.186, 0.202, 0.082, 8, Vector3(0.0, 0.265, 0.0), mat_teal_glaze)
	_add_torus(_rig, "ShaftWaistCollar", 0.155, 0.192, Vector3(0.0, 0.44, 0.0), Vector3(1.0, 0.46, 1.0), mat_gold)

	# 4 diagonal warm-copper & gold vertical pilasters (clear silhouette & crisp vertical highlights!)
	for i: int in range(4):
		var a: float = PI * 0.25 + float(i) * (PI * 0.5)
		var dir_x: float = sin(a)
		var dir_z: float = cos(a)
		_add_box(_rig, "CopperPilaster%d" % i, Vector3(0.048, 0.40, 0.078),
			Vector3(dir_x * 0.182, 0.43, dir_z * 0.182), mat_copper_warm, Vector3(0.0, a, 0.0))
		_add_box(_rig, "PilasterGoldTrim%d" % i, Vector3(0.026, 0.36, 0.034),
			Vector3(dir_x * 0.215, 0.43, dir_z * 0.215), mat_gold, Vector3(0.0, a, 0.0))
		_add_sph(_rig, "FootStud%d" % i, 0.042, Vector3(dir_x * 0.292, 0.185, dir_z * 0.292), mat_gold)

	# 4 cardinal vertical ruby-glass lantern windows (boldest on -Z front; keeps ALL angles luminous!)
	for i: int in range(4):
		var a: float = float(i) * (PI * 0.5)
		var is_front: bool = (i == 2) # sin(PI)=0, cos(PI)=-1 -> -Z front!
		var win_h: Node3D = Node3D.new()
		win_h.name = "ShaftLanternWin_%d" % i
		win_h.position = Vector3(sin(a) * 0.172, 0.455, cos(a) * 0.172)
		win_h.rotation.y = a
		_rig.add_child(win_h)
		var fw: float = 0.118 if is_front else 0.088
		var fh: float = 0.215 if is_front else 0.175
		_add_box(win_h, "WinFrame", Vector3(fw, fh, 0.028), Vector3.ZERO, mat_gold)
		_add_box(win_h, "WinPane", Vector3(fw - 0.036, fh - 0.040, 0.036), Vector3(0.0, 0.0, 0.005), _mat_crimson_glass)

	# 3. Glazed Teal Collar + Hammered Copper & Gilded-Plumage Fire Brazier (y = 0.65 .. 0.83)
	_add_cyl(_rig, "BrazierNeck", 0.168, 0.132, 0.078, 8, Vector3(0.0, 0.688, 0.0), mat_teal_glaze)
	_add_cyl(_rig, "BrazierBowl", 0.285, 0.168, 0.105, 8, Vector3(0.0, 0.768, 0.0), mat_copper_warm)
	_add_torus(_rig, "BrazierRim", 0.246, 0.292, Vector3(0.0, 0.812, 0.0), Vector3(1.0, 0.50, 1.0), mat_gold)
	_add_cyl(_rig, "CoalHearth", 0.232, 0.195, 0.038, 8, Vector3(0.0, 0.814, 0.0), mat_ember_bed)

	# 8 sculpted upturned golden feather-plumage petals cradling the fire bowl ("金翎火盆")
	var plume_mesh: ArrayMesh = _plume_fin_mesh()
	for i: int in range(8):
		var a: float = float(i) * (TAU / 8.0)
		var pivot: Node3D = Node3D.new()
		pivot.name = "GoldenPlume%d" % i
		pivot.position = Vector3(sin(a) * 0.268, 0.790, cos(a) * 0.268)
		var base_rot: Vector3 = Vector3(0.36, a, 0.0)
		pivot.rotation = base_rot
		_rig.add_child(pivot)
		var p_mi: MeshInstance3D = MeshInstance3D.new()
		p_mi.name = "PlumeBlade"
		p_mi.mesh = plume_mesh
		p_mi.material_override = mat_gold
		pivot.add_child(p_mi)
		_plumes.append(pivot)
		_plume_base_rot.append(base_rot)

	# 4. Wide-Open Airy Lantern Cage & Elevated Seamless Sea-Teal Crown Canopy (y = 0.82 .. 1.24)
	# Canopy raised to y = 1.135 with compact radius 0.21 so the 3D flame is 100% unobstructed at 35° Q0!
	for i: int in range(4):
		var a: float = PI * 0.25 + float(i) * (PI * 0.5)
		var dx: float = sin(a)
		var dz: float = cos(a)
		# Slender gilded diagonal lantern struts leaning cleanly INWARD from brazier rim into canopy eave
		_add_cyl(_rig, "LanternStrut%d" % i, 0.017, 0.022, 0.33, 6,
			Vector3(dx * 0.214, 0.975, dz * 0.214), mat_gold, Vector3(-dz * 0.14, 0.0, dx * 0.14))
		# Warm ruby-glass lower corner lanterns framing the hearth without hiding the flame
		_add_box(_rig, "CrimsonGlassCorner%d" % i, Vector3(0.068, 0.105, 0.022),
			Vector3(dx * 0.232, 0.875, dz * 0.232), _mat_crimson_glass, Vector3(0.0, a, 0.0))

	# Seamless glazed sea-teal & gold domed crown cap (NO dark center hole when viewed from above!)
	_add_torus(_rig, "HoodEaveRim", 0.175, 0.214, Vector3(0.0, 1.134, 0.0), Vector3(1.0, 0.48, 1.0), mat_gold)
	_add_cyl(_rig, "HoodLower", 0.132, 0.206, 0.048, 8, Vector3(0.0, 1.160, 0.0), mat_teal_glaze, Vector3(0.0, PI / 8.0, 0.0))
	_add_cyl(_rig, "HoodUpper", 0.028, 0.132, 0.036, 8, Vector3(0.0, 1.198, 0.0), mat_teal_dome, Vector3(0.0, PI / 8.0, 0.0))
	# 4 gleaming gold crown meridian ribs radiating smoothly across the teal dome into the finial
	for i: int in range(4):
		var a: float = PI * 0.25 + float(i) * (PI * 0.5)
		_add_box(_rig, "HoodRib%d" % i, Vector3(0.020, 0.018, 0.175),
			Vector3(sin(a) * 0.10, 1.178, cos(a) * 0.10), mat_gold, Vector3(0.32, a, 0.0))
	_add_sph(_rig, "HoodFinialOrb", 0.034, Vector3(0.0, 1.216, 0.0), mat_gold)
	_add_cyl(_rig, "HoodFinialSpire", 0.004, 0.016, 0.036, 6, Vector3(0.0, 1.232, 0.0), mat_gold)

	# 5. Bold Volumetric Sculpted 3D Flowing Flame Core centered at y = 0.91 (NO EmitterCrystal name!)
	_flame_outer = MeshInstance3D.new()
	_flame_outer.name = "LivingFlameOuter"
	_flame_outer.mesh = _flame_layer_mesh(true)
	_flame_outer.material_override = _mat_flame_outer
	_flame_outer.position = Vector3(0.0, FLAME_CENTER_Y, 0.0)
	_rig.add_child(_flame_outer)

	_flame_inner = MeshInstance3D.new()
	_flame_inner.name = "LivingFlameInner"
	_flame_inner.mesh = _flame_layer_mesh(false)
	_flame_inner.material_override = _mat_flame_inner
	_flame_inner.position = Vector3(0.0, FLAME_CENTER_Y - 0.006, 0.0)
	_rig.add_child(_flame_inner)

	_flame_heart = _add_sph(_rig, "FlameHeartCore", 0.072, Vector3(0.0, FLAME_CENTER_Y - 0.012, 0.0), _mat_flame_heart)
	_flame_heart.scale = Vector3(1.0, 1.28, 1.0)

	# Pre-allocated rising golden ember motes
	for i: int in range(4):
		var sp: MeshInstance3D = _add_sph(_rig, "EmberMote%d" % i, 0.022,
			Vector3(0.0, FLAME_CENTER_Y, 0.0), _mat_flame_heart)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sparks.append(sp)

	# Pre-allocated ignition burst sunburst & horizontal halo ring (bold during pulse() ~0.22s)
	_flare_halo = Node3D.new()
	_flare_halo.name = "IgnitionBloomStar"
	_flare_halo.position = Vector3(0.0, FLAME_CENTER_Y + 0.02, 0.0)
	_flare_halo.visible = false
	_rig.add_child(_flare_halo)
	for k: int in range(4):
		var ang: float = float(k) * (PI * 0.25)
		var ray: MeshInstance3D = _add_box(_flare_halo, "BloomRay%d" % k, Vector3(0.54, 0.038, 0.028),
			Vector3.ZERO, _mat_flare, Vector3(0.0, ang, 0.0))
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flare_ring = _add_torus(_rig, "IgnitionBloomRing", 0.195, 0.255,
		Vector3(0.0, FLAME_CENTER_Y + 0.01, 0.0), Vector3(1.0, 0.48, 1.0), _mat_flare)
	_flare_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flare_ring.visible = false

	# Warm local hearth light (vivid night & distant readability; shadowless for performance)
	_beacon_light = OmniLight3D.new()
	_beacon_light.name = "HearthGlowLight"
	_beacon_light.position = Vector3(0.0, FLAME_CENTER_Y + 0.04, 0.0)
	_beacon_light.light_color = Color(1.0, 0.58, 0.22, 1.0)
	_beacon_light.light_energy = 1.45
	_beacon_light.omni_range = 4.2
	_beacon_light.omni_attenuation = 1.45
	_beacon_light.shadow_enabled = false
	_rig.add_child(_beacon_light)


static func _shadow_cyl_mesh() -> CylinderMesh:
	const KEY := "beacon_shadow_cyl"
	if _mesh_cache.has(KEY):
		return _mesh_cache[KEY] as CylinderMesh
	var mat_shadow: StandardMaterial3D = StandardMaterial3D.new()
	mat_shadow.albedo_color = Color(0.06, 0.10, 0.18, 0.34)
	mat_shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_shadow.roughness = 1.0
	mat_shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = 0.40
	m.bottom_radius = 0.40
	m.height = 0.006
	m.radial_segments = 16
	m.material = mat_shadow
	_fin(m)
	_mesh_cache[KEY] = m
	return m


## Shared cached golden feather-plumage petal (`y = 0 .. 0.16`, curved outward & tapered).
static func _plume_fin_mesh() -> ArrayMesh:
	const KEY := "beacon_plume"
	if _mesh_cache.has(KEY):
		return _mesh_cache[KEY] as ArrayMesh
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var p_bl: Vector3 = Vector3(-0.044, 0.0, 0.0)
	var p_br: Vector3 = Vector3(0.044, 0.0, 0.0)
	var p_bm: Vector3 = Vector3(0.0, 0.0, 0.020)
	var p_ml: Vector3 = Vector3(-0.056, 0.075, 0.024)
	var p_mr: Vector3 = Vector3(0.056, 0.075, 0.024)
	var p_mm: Vector3 = Vector3(0.0, 0.082, 0.044)
	var p_tip: Vector3 = Vector3(0.0, 0.162, 0.054)

	_tri_out(st, p_bl, p_bm, p_mm, Vector3(0.0, 0.0, 1.0))
	_tri_out(st, p_bl, p_mm, p_ml, Vector3(0.0, 0.0, 1.0))
	_tri_out(st, p_bm, p_br, p_mr, Vector3(0.0, 0.0, 1.0))
	_tri_out(st, p_bm, p_mr, p_mm, Vector3(0.0, 0.0, 1.0))
	_tri_out(st, p_ml, p_mm, p_tip, Vector3(0.0, 0.2, 1.0))
	_tri_out(st, p_mm, p_mr, p_tip, Vector3(0.0, 0.2, 1.0))
	_tri_out(st, p_bl, p_ml, p_mr, Vector3(0.0, 0.0, -1.0))
	_tri_out(st, p_bl, p_mr, p_br, Vector3(0.0, 0.0, -1.0))
	_tri_out(st, p_ml, p_tip, p_mr, Vector3(0.0, 0.2, -1.0))

	st.index()
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.get_aabb()
	mesh.get_rid()
	_mesh_cache[KEY] = mesh
	return mesh


## Shared cached bold multi-tongued twisted 3D flame envelope (centered around y = 0.0).
static func _flame_layer_mesh(outer: bool) -> ArrayMesh:
	var key: String = "beacon_flame_outer_v2" if outer else "beacon_flame_inner_v2"
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segs: int = 10
	var r_scale: float = 1.24 if outer else 0.84
	var h_scale: float = 1.18 if outer else 0.94
	var twist_k: float = 0.85 if outer else -1.15
	# Profile rows: [y_offset, base_radius, tongue_amp, vertex_color]
	var rows: Array[Array] = [
		[-0.086 * h_scale, 0.048 * r_scale, 0.00, Color("#ba1e06") if outer else Color("#f24c0a")],
		[-0.036 * h_scale, 0.122 * r_scale, 0.15, Color("#f03a0a") if outer else Color("#ff8214")],
		[0.022 * h_scale, 0.108 * r_scale, 0.24, Color("#ff7416") if outer else Color("#ffb624")],
		[0.084 * h_scale, 0.064 * r_scale, 0.28, Color("#ffb226") if outer else Color("#ffe058")],
		[0.138 * h_scale, 0.024 * r_scale, 0.18, Color("#ffe052") if outer else Color("#fff8b0")],
	]
	var rings: Array[Array] = []
	var cols: Array[Color] = []
	for r_idx: int in range(rows.size()):
		var row: Array = rows[r_idx]
		var yv: float = float(row[0])
		var rad: float = float(row[1])
		var amp: float = float(row[2])
		var twist: float = float(r_idx) * 0.24 * twist_k
		var ring: Array[Vector3] = []
		for i: int in range(segs):
			var a: float = float(i) * (TAU / float(segs)) + twist
			var lobe: float = 1.0 + amp * sin(float(i) * 3.0 * (TAU / float(segs)))
			ring.append(Vector3(cos(a) * rad * lobe, yv, sin(a) * rad * lobe))
		rings.append(ring)
		cols.append(row[3] as Color)

	var p_bot: Vector3 = Vector3(0.0, -0.100 * h_scale, 0.0)
	var p_top: Vector3 = Vector3(0.0, 0.172 * h_scale, 0.0)
	var c_bot: Color = cols[0]
	var c_top: Color = Color("#ffef84") if outer else Color("#fffce6")

	for i: int in range(segs):
		var j: int = (i + 1) % segs
		_tri_col(st, p_bot, c_bot, rings[0][i] as Vector3, c_bot, rings[0][j] as Vector3, c_bot, Vector3.DOWN)
	for r: int in range(rings.size() - 1):
		var c0: Color = cols[r]
		var c1: Color = cols[r + 1]
		for i: int in range(segs):
			var j: int = (i + 1) % segs
			var p00: Vector3 = rings[r][i] as Vector3
			var p01: Vector3 = rings[r][j] as Vector3
			var p10: Vector3 = rings[r + 1][i] as Vector3
			var p11: Vector3 = rings[r + 1][j] as Vector3
			var out_h: Vector3 = Vector3((p00.x + p01.x) * 0.5, 0.0, (p00.z + p01.z) * 0.5).normalized()
			_tri_col(st, p00, c0, p01, c0, p11, c1, out_h)
			_tri_col(st, p00, c0, p11, c1, p10, c1, out_h)
	var last_r: Array = rings[rings.size() - 1]
	var c_last: Color = cols[cols.size() - 1]
	for i: int in range(segs):
		var j: int = (i + 1) % segs
		_tri_col(st, p_top, c_top, last_r[i] as Vector3, c_last, last_r[j] as Vector3, c_last, Vector3.UP)

	st.index()
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.get_aabb()
	mesh.get_rid()
	_mesh_cache[key] = mesh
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


static func _tri_col(st: SurfaceTool, a: Vector3, ca: Color, b: Vector3, cb: Color,
		c: Vector3, cc: Color, hint: Vector3) -> void:
	if (c - a).cross(b - a).dot(hint) < 0.0:
		st.set_color(ca); st.add_vertex(a)
		st.set_color(cc); st.add_vertex(c)
		st.set_color(cb); st.add_vertex(b)
	else:
		st.set_color(ca); st.add_vertex(a)
		st.set_color(cb); st.add_vertex(b)
		st.set_color(cc); st.add_vertex(c)


static func _make_mat(col: Color, rough: float, metallic: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metallic
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return m


static func _make_emissive(col: Color, emit_col: Color, energy: float, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = _make_mat(col, rough, 0.04)
	m.emission_enabled = true
	m.emission = emit_col
	m.emission_energy_multiplier = energy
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
