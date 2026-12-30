extends RefCounted
## Lightweight procedural 3D VFX builders for `CampaignArt`:
## 1. Ground-hugging luminous pale-lilac Summoning Sigil + outgoing road arrow for all
##    non-mirage entrances (radius <= 0.35, height <= 0.08, gently animated, zero text).
## 2. Soft subtle ground-hugging aura for compact centered Star Cores (preserving y = 0.40 & scale).
## 3. Default-hidden `Overdrive` Node3D VFX attached to Lv.3 `&"arrow"`, `&"mortar"`, and `&"frost"`
##    towers (warm gold / fiery orange rotating crystal wings, ember aura & sparks, radius <= 0.44,
##    zero mutation to original tower materials, auto-pauses `_process` while hidden).
##
## Self-contained and Godot 4.3 headless-safe (`_fin()` on every PrimitiveMesh).


class SigilAnimator extends Node3D:
	## Gentle idle loop for ground entrance summoning sigil (slow rune rotation + forward arrow pulse).
	var rune_ring: Node3D = null
	var arrow_front: Node3D = null
	var arrow_back: Node3D = null
	var pulse_mat: StandardMaterial3D = null
	var arrow_mat: StandardMaterial3D = null
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		if rune_ring != null:
			rune_ring.rotate_y(delta * 0.55)
		var wave: float = 0.5 + 0.5 * sin(_t * 2.6)
		if pulse_mat != null:
			pulse_mat.emission_energy_multiplier = lerpf(0.85, 1.38, wave)
		var arrow_wave: float = 0.5 + 0.5 * sin(_t * 3.4)
		if arrow_mat != null:
			arrow_mat.emission_energy_multiplier = lerpf(1.05, 1.75, arrow_wave)
		if arrow_front != null:
			arrow_front.position.z = 0.245 + sin(_t * 3.4) * 0.014
		if arrow_back != null:
			arrow_back.position.z = 0.135 + sin(_t * 3.4 - 0.85) * 0.012


class CompactCoreGlowAnimator extends Node3D:
	## Subtle slow breathing for the compact centered Star Core ground aura ring.
	var halo_ring: Node3D = null
	var glow_mat: StandardMaterial3D = null
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		var wave: float = 0.5 + 0.5 * sin(_t * 2.1)
		if glow_mat != null:
			glow_mat.emission_energy_multiplier = lerpf(0.55, 0.92, wave)
		if halo_ring != null:
			halo_ring.rotate_y(delta * 0.28)


class OverdriveRig extends Node3D:
	## Lightweight warm-gold / fiery-orange overdrive energy rig for Lv.3 towers.
	## Default hidden; automatically disables `_process` while hidden in the tree.
	var ring_a: Node3D = null
	var ring_b: Node3D = null
	var core_aura: Node3D = null
	var spark_orbit: Node3D = null
	var sparks: Array[Node3D] = []
	var spark_base_y: PackedFloat32Array = PackedFloat32Array()
	var aura_mat: StandardMaterial3D = null
	var wing_mat: StandardMaterial3D = null
	var light: OmniLight3D = null
	var _t: float = 0.0

	func _ready() -> void:
		_sync_active()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_EXIT_TREE:
			_sync_active()

	func _sync_active() -> void:
		var active: bool = is_inside_tree() and is_visible_in_tree()
		set_process(active)
		if light != null:
			light.visible = active

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			set_process(false)
			return
		_t += delta
		var pulse: float = 0.5 + 0.5 * sin(_t * 6.4)
		if ring_a != null:
			ring_a.rotate_y(delta * 3.6)
		if ring_b != null:
			ring_b.rotate_y(-delta * 2.9)
		if core_aura != null:
			core_aura.rotate_y(delta * 2.2)
			var cs: float = lerpf(0.94, 1.14, pulse)
			core_aura.scale = Vector3(cs, cs, cs)
		if spark_orbit != null:
			spark_orbit.rotate_y(delta * 1.9)
		for i: int in range(sparks.size()):
			var sp: Node3D = sparks[i]
			if sp == null:
				continue
			var cyc: float = fposmod(_t * 0.95 + float(i) * 0.25, 1.0)
			sp.position.y = spark_base_y[i] + cyc * 0.26
			var s_sc: float = sin(cyc * PI) * 1.15
			sp.scale = Vector3(s_sc, s_sc, s_sc)
		if aura_mat != null:
			aura_mat.emission_energy_multiplier = lerpf(1.45, 2.25, pulse)
		if wing_mat != null:
			wing_mat.emission_energy_multiplier = lerpf(1.25, 1.95, pulse)
		if light != null:
			light.light_energy = lerpf(1.25, 1.95, pulse)


# ==============================================================================
# 1. Ground Summoning Sigil + Outgoing Road Arrow (Non-Mirage Entrances)
# ==============================================================================

## Attaches a clear, luminous pale-lilac ground summoning circle and outgoing (+Z) road arrow
## directly to `gate`. Strictly radius <= 0.35, max height <= 0.08, zero text.
static func attach_entrance_sigil(gate: Node3D) -> Node3D:
	var sigil: SigilAnimator = SigilAnimator.new()
	sigil.name = "SummonSigil"
	sigil.position = Vector3.ZERO
	gate.add_child(sigil)

	var mat_pool: StandardMaterial3D = _emissive_alpha(
		Color(0.76, 0.58, 1.0, 0.34), Color(0.68, 0.44, 1.0, 1.0), 0.72, 0.28)
	var mat_ring: StandardMaterial3D = _emissive_alpha(
		Color(0.88, 0.74, 1.0, 0.88), Color(0.78, 0.54, 1.0, 1.0), 1.15, 0.20)
	var mat_rune: StandardMaterial3D = _emissive_alpha(
		Color(0.92, 0.82, 1.0, 0.82), Color(0.82, 0.62, 1.0, 1.0), 1.05, 0.22)
	var mat_arrow: StandardMaterial3D = _emissive_alpha(
		Color(0.98, 0.92, 1.0, 0.96), Color(0.86, 0.66, 1.0, 1.0), 1.45, 0.16)

	# Translucent lilac summoning pool sitting cleanly on medallion surface (y = 0.019, r = 0.26)
	_add_cyl(sigil, "SigilPool", 0.255, 0.265, 0.008, 18, Vector3(0.0, 0.019, 0.0), mat_pool)

	# Crisp outer summoning circle (outer radius 0.335 <= 0.35, top y <= 0.030)
	_add_torus(sigil, "SigilOuterRing", 0.295, 0.335, Vector3(0.0, 0.024, 0.0),
		Vector3(1.0, 0.18, 1.0), mat_ring)

	# Rotating inner geometric rune ring (two crossed slender squares forming an 8-point star, r <= 0.24)
	var rune_pivot: Node3D = Node3D.new()
	rune_pivot.name = "RuneRingPivot"
	rune_pivot.position = Vector3(0.0, 0.028, 0.0)
	sigil.add_child(rune_pivot)
	_add_torus(rune_pivot, "InnerRing", 0.195, 0.220, Vector3.ZERO, Vector3(1.0, 0.16, 1.0), mat_rune)
	for k: int in range(4):
		var a: float = float(k) * (PI * 0.5)
		_add_box(rune_pivot, "RuneTick%d" % k, Vector3(0.042, 0.009, 0.072),
			Vector3(sin(a) * 0.245, 0.002, cos(a) * 0.245), mat_rune, Vector3(0.0, a, 0.0))

	# Crisp twin outgoing chevron arrows pointing strictly along +Z (down the road!)
	# Front chevron tip sits at z = 0.325 (strictly within radius <= 0.35, top y = 0.044 <= 0.08)
	var arrow_front: Node3D = Node3D.new()
	arrow_front.name = "ArrowFront"
	arrow_front.position = Vector3(0.0, 0.036, 0.245)
	sigil.add_child(arrow_front)
	_add_box(arrow_front, "ChevL", Vector3(0.115, 0.014, 0.034),
		Vector3(-0.038, 0.0, -0.018), mat_arrow, Vector3(0.0, deg_to_rad(-42.0), 0.0))
	_add_box(arrow_front, "ChevR", Vector3(0.115, 0.014, 0.034),
		Vector3(0.038, 0.0, -0.018), mat_arrow, Vector3(0.0, deg_to_rad(42.0), 0.0))

	var arrow_back: Node3D = Node3D.new()
	arrow_back.name = "ArrowBack"
	arrow_back.position = Vector3(0.0, 0.034, 0.135)
	sigil.add_child(arrow_back)
	_add_box(arrow_back, "SubChevL", Vector3(0.085, 0.012, 0.026),
		Vector3(-0.028, 0.0, -0.012), mat_rune, Vector3(0.0, deg_to_rad(-42.0), 0.0))
	_add_box(arrow_back, "SubChevR", Vector3(0.085, 0.012, 0.026),
		Vector3(0.028, 0.0, -0.012), mat_rune, Vector3(0.0, deg_to_rad(42.0), 0.0))

	sigil.rune_ring = rune_pivot
	sigil.arrow_front = arrow_front
	sigil.arrow_back = arrow_back
	sigil.pulse_mat = mat_ring
	sigil.arrow_mat = mat_arrow
	return sigil


# ==============================================================================
# 2. Compact Centered Star Core Soft Ground Aura
# ==============================================================================

## Adds a soft, subtle ground-hugging luminous cyan-gold ring around a compact Star Core
## without altering its y = 0.40 crystal height or 0.70 scale avoidance, and without glare/large discs.
static func attach_compact_core_ground_glow(shrine: Node3D) -> void:
	if shrine == null:
		return
	var anim: CompactCoreGlowAnimator = CompactCoreGlowAnimator.new()
	anim.name = "CompactCoreGroundGlow"
	shrine.add_child(anim)

	var mat_halo: StandardMaterial3D = _emissive_alpha(
		Color(0.42, 0.90, 1.0, 0.46), Color(0.26, 0.82, 1.0, 1.0), 0.75, 0.34)
	var mat_tick: StandardMaterial3D = _emissive_alpha(
		Color(0.95, 0.86, 0.56, 0.62), Color(0.88, 0.74, 0.34, 1.0), 0.65, 0.32)

	# Delicate slim ring right outside CorePlinth (r = 0.415..0.475, y = 0.022, height ~0.012)
	var halo: MeshInstance3D = _add_torus(anim, "SoftGroundHalo", 0.415, 0.475,
		Vector3(0.0, 0.022, 0.0), Vector3(1.0, 0.16, 1.0), mat_halo)
	# Four tiny subtle cardinal light-ticks hugging the plinth rim (zero sightline glare)
	for i: int in range(4):
		var ang: float = float(i) * (PI * 0.5)
		_add_box(halo, "GlowTick%d" % i, Vector3(0.044, 0.010, 0.056),
			Vector3(sin(ang) * 0.455, 0.002, cos(ang) * 0.455), mat_tick, Vector3(0.0, ang, 0.0))

	anim.halo_ring = halo
	anim.glow_mat = mat_halo


# ==============================================================================
# 3. Lv.3 Tower `Overdrive` Hidden Energy VFX (`arrow`, `mortar`, `frost`)
# ==============================================================================

## Attaches a default-hidden child Node3D named `Overdrive` onto a Lv.3 defense tower.
## Never mutates any existing material on `tower`; stays strictly within radius <= 0.44 and
## native tower height; preserves `MuzzlePoint` and `EmitterCrystal`.
static func attach_lv3_overdrive_vfx(tower: Node3D, kind: StringName) -> void:
	if tower == null:
		return
	var rig: OverdriveRig = OverdriveRig.new()
	rig.name = "Overdrive"
	rig.visible = false
	tower.add_child(rig)

	var mat_gold_energy: StandardMaterial3D = _emissive_alpha(
		Color(1.0, 0.90, 0.46, 0.94), Color(1.0, 0.76, 0.18, 1.0), 1.85, 0.14)
	var mat_orange_wing: StandardMaterial3D = _emissive_alpha(
		Color(1.0, 0.44, 0.10, 0.94), Color(1.0, 0.36, 0.06, 1.0), 1.85, 0.16)
	var mat_spark: StandardMaterial3D = _emissive_alpha(
		Color(1.0, 0.96, 0.74, 0.96), Color(1.0, 0.80, 0.24, 1.0), 2.15, 0.14)
	var mat_collar: StandardMaterial3D = _emissive_alpha(
		Color(1.0, 0.56, 0.14, 0.72), Color(1.0, 0.44, 0.08, 1.0), 1.45, 0.20)

	# Tailor anchor, radii, and tilt per Lv.3 tower silhouette (true vertex radius strictly <= 0.44!)
	var emitter_pos: Vector3 = Vector3(0.0, 0.99, 0.0)
	var emitter_rot: Vector3 = Vector3.ZERO
	var wing_r_a: float = 0.33
	var wing_r_b: float = 0.27
	var waist_y: float = 0.78
	var waist_r: float = 0.40
	var spark_min_y: float = 0.66
	var spark_r: float = 0.35

	if kind == &"mortar":
		# Coaxially hug the pitched -44 deg mortar barrel mouth while staying strictly within r <= 0.43
		emitter_pos = Vector3(0.0, 0.86, -0.22)
		emitter_rot = Vector3(deg_to_rad(-44.0), 0.0, 0.0)
		wing_r_a = 0.24
		wing_r_b = 0.20
		waist_y = 0.35
		waist_r = 0.40
		spark_min_y = 0.48
		spark_r = 0.33
	elif kind == &"frost":
		emitter_pos = Vector3(0.0, 1.00, 0.0)
		wing_r_a = 0.34
		wing_r_b = 0.28
		waist_y = 0.84
		waist_r = 0.39
		spark_min_y = 0.68
		spark_r = 0.36

	var emitter_hub: Node3D = Node3D.new()
	emitter_hub.name = "EmitterEnergyHub"
	emitter_hub.position = emitter_pos
	emitter_hub.rotation = emitter_rot
	rig.add_child(emitter_hub)

	# 1. Outer tilted counter-rotating crystal wing ring A (2 twin short energy arcs + crystal tips)
	var ring_a_tilt: Node3D = Node3D.new()
	ring_a_tilt.name = "RingATilt"
	ring_a_tilt.rotation = Vector3(deg_to_rad(22.0), 0.0, deg_to_rad(14.0))
	emitter_hub.add_child(ring_a_tilt)

	var ring_a: Node3D = Node3D.new()
	ring_a.name = "RingA"
	ring_a_tilt.add_child(ring_a)
	_build_crystal_wing_pair(ring_a, wing_r_a, mat_gold_energy, mat_orange_wing)

	# 2. Inner counter-rotating crystal wing ring B (orthogonal tilt for rich 3D volume)
	var ring_b_tilt: Node3D = Node3D.new()
	ring_b_tilt.name = "RingBTilt"
	ring_b_tilt.rotation = Vector3(deg_to_rad(-24.0), deg_to_rad(45.0), deg_to_rad(-16.0))
	emitter_hub.add_child(ring_b_tilt)

	var ring_b: Node3D = Node3D.new()
	ring_b.name = "RingB"
	ring_b_tilt.add_child(ring_b)
	_build_crystal_wing_pair(ring_b, wing_r_b, mat_orange_wing, mat_gold_energy)

	# 3. Pulsing warm-gold inner crystal core aura cradling the emitter without hiding it
	var core_aura: Node3D = Node3D.new()
	core_aura.name = "CoreAura"
	emitter_hub.add_child(core_aura)
	_add_torus(core_aura, "AuraBand", wing_r_b * 0.64, wing_r_b * 0.78,
		Vector3.ZERO, Vector3(1.0, 0.36, 1.0), mat_gold_energy)

	# 4. Subtle warm energy collar at the tower's architectural waist (r <= 0.42)
	_add_torus(rig, "WaistOverdriveRing", waist_r - 0.035, waist_r,
		Vector3(0.0, waist_y, 0.0), Vector3(1.0, 0.32, 1.0), mat_collar)

	# 5. Four lightweight rising golden energy sparks orbiting around the upper tower
	var spark_orbit: Node3D = Node3D.new()
	spark_orbit.name = "SparkOrbit"
	rig.add_child(spark_orbit)
	var sparks: Array[Node3D] = []
	var base_ys: PackedFloat32Array = PackedFloat32Array()
	var spark_mesh: BoxMesh = _box_mesh(Vector3(0.052, 0.068, 0.052), mat_spark)
	for i: int in range(4):
		var ang: float = float(i) * (PI * 0.5) + PI * 0.25
		var sp: MeshInstance3D = MeshInstance3D.new()
		sp.name = "EnergySpark%d" % i
		sp.mesh = spark_mesh
		sp.position = Vector3(cos(ang) * spark_r, spark_min_y, sin(ang) * spark_r)
		sp.rotation = Vector3(deg_to_rad(35.0), ang, deg_to_rad(45.0))
		spark_orbit.add_child(sp)
		sparks.append(sp)
		base_ys.append(spark_min_y)

	# 6. Soft warm-gold local OmniLight3D (only enabled while Overdrive.visible == true)
	var omni: OmniLight3D = OmniLight3D.new()
	omni.name = "OverdriveLight"
	omni.position = emitter_pos + Vector3(0.0, 0.05, 0.0)
	omni.light_color = Color(1.0, 0.74, 0.24, 1.0)
	omni.light_energy = 1.6
	omni.omni_range = 2.6
	omni.omni_attenuation = 1.7
	omni.shadow_enabled = false
	omni.visible = false
	rig.add_child(omni)

	rig.ring_a = ring_a
	rig.ring_b = ring_b
	rig.core_aura = core_aura
	rig.spark_orbit = spark_orbit
	rig.sparks = sparks
	rig.spark_base_y = base_ys
	rig.aura_mat = mat_gold_energy
	rig.wing_mat = mat_orange_wing
	rig.light = omni


static func _build_crystal_wing_pair(parent_node: Node3D, rad: float,
		mat_blade: StandardMaterial3D, mat_tip: StandardMaterial3D) -> void:
	# Two opposite sculpted short energy wing-arcs + tiny faceted crystal tips (lightweight: 6 meshes)
	for side: float in [-1.0, 1.0]:
		var tag: String = "A" if side > 0.0 else "B"
		# Curved 2-segment arc wing hugging radius `rad`
		_add_box(parent_node, "WingArc1_%s" % tag,
			Vector3(0.048, 0.056, rad * 0.64),
			Vector3(side * rad, 0.0, side * rad * 0.12), mat_blade,
			Vector3(0.0, deg_to_rad(-16.0), side * deg_to_rad(14.0)))
		_add_box(parent_node, "WingArc2_%s" % tag,
			Vector3(0.036, 0.044, rad * 0.46),
			Vector3(side * rad * 0.88, 0.030, -side * rad * 0.32), mat_tip,
			Vector3(0.0, deg_to_rad(28.0), side * deg_to_rad(22.0)))
		_add_cyl(parent_node, "WingCrystal_%s" % tag, 0.010, 0.038, 0.125, 5,
			Vector3(side * rad * 0.95, 0.018, side * rad * 0.36), mat_tip,
			Vector3(side * deg_to_rad(72.0), 0.0, -side * deg_to_rad(16.0)))


# ==============================================================================
# Headless-Safe Helpers (`_fin()` on every PrimitiveMesh)
# ==============================================================================

static func _fin(mesh: PrimitiveMesh) -> PrimitiveMesh:
	mesh.get_aabb()
	mesh.get_rid()
	return mesh


static func _emissive_alpha(col: Color, emit_col: Color, energy: float, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = 0.0
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.emission_enabled = true
	m.emission = emit_col
	m.emission_energy_multiplier = energy
	if col.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func _box_mesh(sz: Vector3, mat: Material) -> BoxMesh:
	var m: BoxMesh = BoxMesh.new()
	m.size = sz
	m.material = mat
	return _fin(m) as BoxMesh


static func _add_box(p: Node3D, nm: String, sz: Vector3, pos: Vector3, mat: Material,
		rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm
	mi.mesh = _box_mesh(sz, mat)
	mi.position = pos
	mi.rotation = rot
	p.add_child(mi)
	return mi


static func _add_cyl(p: Node3D, nm: String, top_r: float, bot_r: float, h: float, segs: int,
		pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	m.radial_segments = segs
	m.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm
	mi.mesh = _fin(m)
	mi.position = pos
	mi.rotation = rot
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
