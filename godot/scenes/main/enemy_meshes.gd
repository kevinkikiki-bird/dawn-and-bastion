extends RefCounted
## Shared cached procedural ArrayMesh & material library for sculpted enemy details.
## Every mesh is built once per process, finalized via `get_rid()` for Godot 4.3 headless
## safety, and reused across all enemy instances so dense waves allocate zero extra meshes.

static var _cache: Dictionary = {}


# ── BAT SCULPTED TWO-SEGMENT WINGS ───────────────────────────────────────────

## Curved inner bat-wing membrane with concave trailing scallop bay.
## Local frame: shoulder at (0, 0, 0), wrist bone at (side * 0.215, 0.020, -0.085).
static func bat_wing_inner_membrane(side_sign: float, mat: Material) -> ArrayMesh:
	var key: String = "bat_inner_mem_%s" % ("L" if side_sign < 0.0 else "R")
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var s: float = side_sign
	var nu: int = 7
	var nv: int = 4
	var top_grid: Array[Array] = []
	var bot_grid: Array[Array] = []
	for iu: int in range(nu + 1):
		var u: float = float(iu) / float(nu)
		var lead: Vector3 = _bat_inner_lead(s, u)
		var trail: Vector3 = _bat_inner_trail(s, u)
		var top_row: Array[Vector3] = []
		var bot_row: Array[Vector3] = []
		for iv: int in range(nv + 1):
			var v: float = float(iv) / float(nv)
			var p: Vector3 = lead.lerp(trail, v)
			var camber: float = sin(v * PI) * 0.015 * (0.45 + 0.55 * sin(u * PI))
			var half_t: float = lerpf(0.0085, 0.0050, v)
			top_row.append(Vector3(p.x, p.y + camber + half_t, p.z))
			bot_row.append(Vector3(p.x, p.y + camber - half_t, p.z))
		top_grid.append(top_row)
		bot_grid.append(bot_row)
	var mesh: ArrayMesh = _commit_sheet(top_grid, bot_grid, mat)
	_cache[key] = mesh
	return mesh


## Curved leading arm spar + inner wrist finger rib for inner bat wing.
static func bat_wing_inner_bones(side_sign: float, mat: Material) -> ArrayMesh:
	var key: String = "bat_inner_bone_%s" % ("L" if side_sign < 0.0 else "R")
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var s: float = side_sign
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var lead_pts: PackedVector3Array = PackedVector3Array()
	var lead_rads: PackedFloat32Array = PackedFloat32Array()
	for iu: int in range(7):
		var u: float = float(iu) / 6.0
		lead_pts.append(_bat_inner_lead(s, u) + Vector3(0.0, 0.005, 0.0))
		lead_rads.append(lerpf(0.019, 0.014, u))
	_append_tube(st, lead_pts, lead_rads, 7)

	# Inner finger strut framing the trailing edge at the wrist joint
	var p0: Vector3 = _bat_inner_lead(s, 1.0)
	var p1: Vector3 = _bat_inner_trail(s, 1.0)
	var rib_pts: PackedVector3Array = PackedVector3Array([
		p0,
		p0.lerp(p1, 0.5) + Vector3(0.0, 0.009, 0.0),
		p1,
	])
	_append_tube(st, rib_pts, PackedFloat32Array([0.012, 0.009, 0.0055]), 6)

	var mesh: ArrayMesh = _finish_st(st)
	_cache[key] = mesh
	return mesh


## Curved outer bat-wing membrane with 2 distinct concave scallop lobes & pointed swept wingtip.
## Local frame: wrist hinge at (0, 0, 0), flush with inner wing wrist edge at u = 0!
static func bat_wing_outer_membrane(side_sign: float, mat: Material) -> ArrayMesh:
	var key: String = "bat_outer_mem_%s" % ("L" if side_sign < 0.0 else "R")
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var s: float = side_sign
	var nu: int = 10
	var nv: int = 4
	var top_grid: Array[Array] = []
	var bot_grid: Array[Array] = []
	for iu: int in range(nu + 1):
		var u: float = float(iu) / float(nu)
		var lead: Vector3 = _bat_outer_lead(s, u)
		var trail: Vector3 = _bat_outer_trail(s, u)
		var top_row: Array[Vector3] = []
		var bot_row: Array[Vector3] = []
		for iv: int in range(nv + 1):
			var v: float = float(iv) / float(nv)
			var p: Vector3 = lead.lerp(trail, v)
			var camber: float = sin(v * PI) * 0.013 * (1.0 - 0.65 * u)
			var half_t: float = lerpf(0.0080, 0.0042, v) * lerpf(1.0, 0.45, u)
			top_row.append(Vector3(p.x, p.y + camber + half_t, p.z))
			bot_row.append(Vector3(p.x, p.y + camber - half_t, p.z))
		top_grid.append(top_row)
		bot_grid.append(bot_row)
	var mesh: ArrayMesh = _commit_sheet(top_grid, bot_grid, mat)
	_cache[key] = mesh
	return mesh


## Arched outer leading bone + central radiating bat-finger rib for outer bat wing.
static func bat_wing_outer_bones(side_sign: float, mat: Material) -> ArrayMesh:
	var key: String = "bat_outer_bone_%s" % ("L" if side_sign < 0.0 else "R")
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var s: float = side_sign
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var lead_pts: PackedVector3Array = PackedVector3Array()
	var lead_rads: PackedFloat32Array = PackedFloat32Array()
	for iu: int in range(9):
		var u: float = float(iu) / 8.0
		lead_pts.append(_bat_outer_lead(s, u) + Vector3(0.0, 0.004, 0.0))
		lead_rads.append(lerpf(0.015, 0.0055, u))
	_append_tube(st, lead_pts, lead_rads, 7)

	# Middle finger rib radiating from wrist to the center scallop point (u = 0.50)
	var m0: Vector3 = _bat_outer_lead(s, 0.0)
	var m1: Vector3 = _bat_outer_trail(s, 0.50)
	var mid_pts: PackedVector3Array = PackedVector3Array([
		m0,
		m0.lerp(m1, 0.52) + Vector3(s * 0.012, 0.011, -0.010),
		m1,
	])
	_append_tube(st, mid_pts, PackedFloat32Array([0.011, 0.0085, 0.0050]), 6)

	var mesh: ArrayMesh = _finish_st(st)
	_cache[key] = mesh
	return mesh


static func _bat_inner_lead(s: float, u: float) -> Vector3:
	var x: float = s * (0.215 * u)
	var y: float = 0.020 * sin(u * PI * 0.65)
	var z: float = lerpf(-0.040, -0.085, u) - 0.020 * sin(u * PI)
	return Vector3(x, y, z)


static func _bat_inner_trail(s: float, u: float) -> Vector3:
	var x: float = s * (0.215 * u)
	var y: float = lerpf(-0.016, -0.004, u)
	var z: float = lerpf(0.098, 0.155, u) - 0.084 * sin(u * PI)
	return Vector3(x, y, z)


static func _bat_outer_lead(s: float, u: float) -> Vector3:
	# Slightly overlaps x = -s * 0.006 at u = 0 to seal the wrist hinge cleanly across all flap angles
	var x: float = s * lerpf(-0.006, 0.295, u)
	var y: float = 0.026 * sin(u * PI * 0.72)
	var z: float = lerpf(0.0, 0.028, u) - 0.056 * sin(u * PI)
	return Vector3(x, y, z)


static func _bat_outer_trail(s: float, u: float) -> Vector3:
	var x: float = s * lerpf(-0.006, 0.295, u)
	var y: float = lerpf(-0.024, 0.020, u)
	var z: float
	if u < 0.50:
		var q: float = u / 0.50
		z = lerpf(0.240, 0.195, q) - 0.074 * sin(q * PI)
	else:
		var q: float = (u - 0.50) / 0.50
		z = lerpf(0.195, 0.028, q) - 0.068 * sin(q * PI)
	return Vector3(x, y, z)


# ── EMBER LORD BOSS SCULPTED ARMOR, CROWN, HORNS & CURLED CAPE ───────────────

## Heroic tapered, chamfered-octagon obsidian breastplate (replaces boxy cube chest).
## Spans local y = 0.02..0.50 inside BossTorsoPivot.
static func boss_cuirass_mesh(mat: Material) -> ArrayMesh:
	const KEY := "boss_cuirass"
	if _cache.has(KEY):
		return _cache[KEY] as ArrayMesh
	# [y, half_x, half_z, chamfer_ratio, front_keel_extra]
	var profile: Array[Array] = [
		[0.015, 0.175, 0.125, 0.68, 0.005],
		[0.085, 0.195, 0.140, 0.70, 0.012],
		[0.210, 0.222, 0.158, 0.72, 0.024],
		[0.375, 0.248, 0.175, 0.74, 0.028],
		[0.465, 0.230, 0.160, 0.70, 0.016],
		[0.505, 0.180, 0.130, 0.66, 0.005],
	]
	var mesh: ArrayMesh = _build_chamfer_loft(profile, mat)
	_cache[KEY] = mesh
	return mesh


## Beveled gilded war-belt wrapping the boss cuirass waist (y = 0.045..0.128).
static func boss_belt_mesh(mat: Material) -> ArrayMesh:
	const KEY := "boss_belt"
	if _cache.has(KEY):
		return _cache[KEY] as ArrayMesh
	var profile: Array[Array] = [
		[0.045, 0.205, 0.148, 0.70, 0.014],
		[0.062, 0.224, 0.162, 0.72, 0.022],
		[0.110, 0.228, 0.166, 0.72, 0.024],
		[0.128, 0.210, 0.152, 0.70, 0.015],
	]
	var mesh: ArrayMesh = _build_chamfer_loft(profile, mat)
	_cache[KEY] = mesh
	return mesh


## Sculpted domed royal shoulder pauldron dome (centered at shoulder pivot).
static func boss_pauldron_mesh(side_sign: float, mat: Material) -> ArrayMesh:
	var key: String = "boss_pauldron_%s" % ("L" if side_sign < 0.0 else "R")
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var s: float = side_sign
	var nu: int = 8
	var nv: int = 7
	var top_grid: Array[Array] = []
	var bot_grid: Array[Array] = []
	for iu: int in range(nu + 1):
		var u: float = float(iu) / float(nu)
		var ang: float = lerpf(-0.18, PI * 0.68, u)
		var top_row: Array[Vector3] = []
		var bot_row: Array[Vector3] = []
		for iv: int in range(nv + 1):
			var v: float = float(iv) / float(nv)
			var z_ang: float = lerpf(-PI * 0.44, PI * 0.44, v)
			var cz: float = cos(z_ang)
			var sz: float = sin(z_ang)
			# Rounded domed arch curving outward & down over the arm, flared cleanly at lower outer rim
			var flare: float = 1.0 + 0.14 * u * u
			var r_arch: float = 0.135 * flare
			var x_out: float = s * (sin(ang) * r_arch * (0.72 + 0.28 * cz))
			var y_arch: float = cos(ang) * 0.115 * (0.78 + 0.22 * cz)
			var z_pos: float = sz * 0.158 * (0.86 + 0.14 * sin(u * PI))
			var nrm: Vector3 = Vector3(s * sin(ang), cos(ang), sz * 0.55).normalized()
			top_row.append(Vector3(x_out, y_arch, z_pos) + nrm * 0.016)
			bot_row.append(Vector3(x_out, y_arch, z_pos) - nrm * 0.012)
		top_grid.append(top_row)
		bot_grid.append(bot_row)
	var mesh: ArrayMesh = _commit_sheet(top_grid, bot_grid, mat)
	_cache[key] = mesh
	return mesh


## Golden curved ridge & outer rim trim hugging the domed pauldron.
static func boss_pauldron_trim_mesh(side_sign: float, mat: Material) -> ArrayMesh:
	var key: String = "boss_pauldron_trim_%s" % ("L" if side_sign < 0.0 else "R")
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var s: float = side_sign
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	# Central arched golden shoulder crest
	var crest_pts: PackedVector3Array = PackedVector3Array()
	var crest_rads: PackedFloat32Array = PackedFloat32Array()
	for iu: int in range(7):
		var u: float = float(iu) / 6.0
		var ang: float = lerpf(-0.14, PI * 0.68, u)
		var r_arch: float = 0.135 * (1.0 + 0.14 * u * u) + 0.018
		crest_pts.append(Vector3(s * sin(ang) * r_arch, cos(ang) * 0.132, 0.0))
		crest_rads.append(lerpf(0.022, 0.017, u))
	_append_tube(st, crest_pts, crest_rads, 6)

	# Lower outer rim gold border curve
	var rim_pts: PackedVector3Array = PackedVector3Array()
	var rim_rads: PackedFloat32Array = PackedFloat32Array()
	var ang_b: float = PI * 0.67
	var r_b: float = 0.135 * 1.14 + 0.014
	for iv: int in range(7):
		var v: float = float(iv) / 6.0
		var z_ang: float = lerpf(-PI * 0.43, PI * 0.43, v)
		var cz: float = cos(z_ang)
		var sz: float = sin(z_ang)
		rim_pts.append(Vector3(s * sin(ang_b) * r_b * (0.72 + 0.28 * cz), cos(ang_b) * 0.118 * (0.78 + 0.22 * cz), sz * 0.156))
		rim_rads.append(0.016)
	_append_tube(st, rim_pts, rim_rads, 6)

	var mesh: ArrayMesh = _finish_st(st)
	_cache[key] = mesh
	return mesh


## Beveled, subtly domed overlord war-helm (local y = 0.0..0.245 inside HeadPivot).
static func boss_helm_mesh(mat: Material) -> ArrayMesh:
	const KEY := "boss_helm"
	if _cache.has(KEY):
		return _cache[KEY] as ArrayMesh
	var profile: Array[Array] = [
		[0.000, 0.112, 0.112, 0.68, 0.010],
		[0.055, 0.134, 0.130, 0.72, 0.016],
		[0.148, 0.140, 0.136, 0.72, 0.020],
		[0.212, 0.128, 0.126, 0.68, 0.012],
		[0.245, 0.088, 0.088, 0.62, 0.004],
	]
	var mesh: ArrayMesh = _build_chamfer_loft(profile, mat)
	_cache[KEY] = mesh
	return mesh


## Regal 5-spire golden overlord crown circlet (sits cleanly atop helm, peak at y = 0.355 -> total 1.075).
static func boss_crown_mesh(mat: Material) -> ArrayMesh:
	const KEY := "boss_crown"
	if _cache.has(KEY):
		return _cache[KEY] as ArrayMesh
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var segs: int = 20
	var y_bot: float = 0.188
	var r_in: float = 0.114
	var r_out_bot: float = 0.142
	var r_out_top: float = 0.156

	var ring_ib: Array[Vector3] = []
	var ring_ob: Array[Vector3] = []
	var ring_it: Array[Vector3] = []
	var ring_ot: Array[Vector3] = []

	for i: int in range(segs):
		var a: float = float(i) / float(segs) * TAU
		# Angle 0 = front (-Z): dir = (sin(a), 0, -cos(a))
		var dir: Vector3 = Vector3(sin(a), 0.0, -cos(a))
		# 5 regal Gothic crown spires: tall center front (0), twin mid (±48 deg), twin side (±108 deg)
		var y_top: float = 0.242
		var d_front: float = absf(wrapf(a, -PI, PI))
		var d_mid: float = minf(absf(wrapf(a - 0.84, -PI, PI)), absf(wrapf(a + 0.84, -PI, PI)))
		var d_side: float = minf(absf(wrapf(a - 1.88, -PI, PI)), absf(wrapf(a + 1.88, -PI, PI)))
		y_top += maxf(0.0, 1.0 - d_front / 0.42) * 0.115
		y_top += maxf(0.0, 1.0 - d_mid / 0.34) * 0.068
		y_top += maxf(0.0, 1.0 - d_side / 0.34) * 0.045
		var flare: float = 1.0 + (y_top - 0.242) * 0.48
		ring_ib.append(Vector3(dir.x * r_in, y_bot, dir.z * r_in))
		ring_ob.append(Vector3(dir.x * r_out_bot, y_bot, dir.z * r_out_bot))
		ring_it.append(Vector3(dir.x * (r_in * flare), y_top, dir.z * (r_in * flare)))
		ring_ot.append(Vector3(dir.x * (r_out_top * flare), y_top, dir.z * (r_out_top * flare)))

	for i: int in range(segs):
		var j: int = (i + 1) % segs
		var out_dir: Vector3 = ((ring_ob[i] + ring_ob[j]) * 0.5)
		out_dir.y = 0.0
		out_dir = out_dir.normalized()
		_quad_out(st, ring_ob[i], ring_ob[j], ring_ot[j], ring_ot[i], out_dir)
		_quad_out(st, ring_ib[i], ring_it[i], ring_it[j], ring_ib[j], -out_dir)
		_quad_out(st, ring_it[i], ring_ot[i], ring_ot[j], ring_it[j], Vector3.UP)
		_quad_out(st, ring_ib[i], ring_ib[j], ring_ob[j], ring_ob[i], Vector3.DOWN)

	var mesh: ArrayMesh = _finish_st(st)
	_cache[KEY] = mesh
	return mesh


## Sweeping curved fiery demon horn (tapered 5-point arch tube).
static func boss_horn_mesh(side_sign: float, mat: Material) -> ArrayMesh:
	var key: String = "boss_horn_%s" % ("L" if side_sign < 0.0 else "R")
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var s: float = side_sign
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var pts: PackedVector3Array = PackedVector3Array([
		Vector3(s * 0.115, 0.185, 0.005),
		Vector3(s * 0.185, 0.215, 0.000),
		Vector3(s * 0.245, 0.268, -0.015),
		Vector3(s * 0.268, 0.335, -0.032),
		Vector3(s * 0.252, 0.378, -0.044),
	])
	var rads: PackedFloat32Array = PackedFloat32Array([0.046, 0.038, 0.028, 0.017, 0.006])
	_append_tube(st, pts, rads, 8)
	var mesh: ArrayMesh = _finish_st(st)
	_cache[key] = mesh
	return mesh


## Flowing draped crimson overlord cape with 3 soft cloth folds & outward-curled lower hem.
## Local frame: CapePivot at top shoulder hinge (0, 0.48, 0.19), hanging along -Y.
static func boss_cape_mesh(mat: Material) -> ArrayMesh:
	const KEY := "boss_cape"
	if _cache.has(KEY):
		return _cache[KEY] as ArrayMesh
	var mesh: ArrayMesh = _build_cape_surface(0.0, 0.90, 0.022, mat)
	_cache[KEY] = mesh
	return mesh


## Contoured golden lower trim strip following the exact curled wavy cape hem.
static func boss_cape_hem_mesh(mat: Material) -> ArrayMesh:
	const KEY := "boss_cape_hem"
	if _cache.has(KEY):
		return _cache[KEY] as ArrayMesh
	var mesh: ArrayMesh = _build_cape_surface(0.86, 1.00, 0.027, mat)
	_cache[KEY] = mesh
	return mesh


static func _build_cape_surface(v_start: float, v_end: float, half_t: float, mat: Material) -> ArrayMesh:
	var nu: int = 10
	var nv: int = 6
	var back_grid: Array[Array] = []
	var front_grid: Array[Array] = []
	for iu: int in range(nu + 1):
		var u: float = float(iu) / float(nu)
		var ux: float = u * 2.0 - 1.0 # -1 .. +1 across width
		var back_row: Array[Vector3] = []
		var front_row: Array[Vector3] = []
		for iv: int in range(nv + 1):
			var v: float = lerpf(v_start, v_end, float(iv) / float(nv))
			var half_w: float = lerpf(0.205, 0.305, pow(v, 0.88))
			var x: float = ux * half_w
			# Slight arched royal cape bottom cut + outward-curled upturned hem at v -> 1!
			var y: float = -v * 0.515 - (1.0 - ux * ux) * 0.028 * v + pow(v, 4.0) * 0.028
			var drape_curve: float = 0.022 + 0.030 * (1.0 - ux * ux) * (0.35 + 0.65 * v)
			var folds: float = cos(ux * PI * 2.0) * 0.018 * v
			var hem_curl: float = pow(v, 3.0) * 0.088
			var z: float = drape_curve + folds + hem_curl
			back_row.append(Vector3(x, y, z + half_t))
			front_row.append(Vector3(x, y, z - half_t))
		back_grid.append(back_row)
		front_grid.append(front_row)
	return _commit_sheet(back_grid, front_grid, mat, Vector3(0.0, 0.0, 1.0))


## Beveled armored sabaton boot with exact AABB y in [-0.080, +0.080] (min_y = 0.0000 preserved!).
static func boss_boot_mesh(mat: Material) -> ArrayMesh:
	const KEY := "boss_boot"
	if _cache.has(KEY):
		return _cache[KEY] as ArrayMesh
	var profile: Array[Array] = [
		[-0.080, 0.080, 0.105, 0.72, 0.014],
		[-0.045, 0.082, 0.106, 0.74, 0.018],
		[0.025, 0.076, 0.095, 0.72, 0.010],
		[0.080, 0.070, 0.084, 0.70, 0.004],
	]
	var mesh: ArrayMesh = _build_chamfer_loft(profile, mat)
	_cache[KEY] = mesh
	return mesh


## Chamfered armored gauntlet sleeve for boss arms (local y = -0.34..+0.02).
static func boss_gauntlet_mesh(mat: Material) -> ArrayMesh:
	const KEY := "boss_gauntlet"
	if _cache.has(KEY):
		return _cache[KEY] as ArrayMesh
	var profile: Array[Array] = [
		[-0.350, 0.062, 0.070, 0.68, 0.004],
		[-0.270, 0.076, 0.084, 0.72, 0.006],
		[-0.080, 0.070, 0.078, 0.72, 0.004],
		[0.020, 0.062, 0.070, 0.68, 0.002],
	]
	var mesh: ArrayMesh = _build_chamfer_loft(profile, mat)
	_cache[KEY] = mesh
	return mesh


# ── SHARED WATER-TIGHT MESH BUILDERS ─────────────────────────────────────────

static func _build_chamfer_loft(profile: Array[Array], mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var rings: Array[Array] = []
	for row: Array in profile:
		var y: float = float(row[0])
		var hx: float = float(row[1])
		var hz: float = float(row[2])
		var ch: float = float(row[3])
		var keel: float = float(row[4])
		# 8-vertex chamfered octagon ring (smooth beveled armor corners + optional front breastplate keel)
		var ring: Array[Vector3] = [
			Vector3(0.0, y, -hz - keel),
			Vector3(hx * ch, y, -hz),
			Vector3(hx, y, -hz * ch),
			Vector3(hx, y, hz * ch),
			Vector3(hx * ch, y, hz),
			Vector3(-hx * ch, y, hz),
			Vector3(-hx, y, hz * ch),
			Vector3(-hx, y, -hz * ch),
			Vector3(-hx * ch, y, -hz),
		]
		rings.append(ring)

	var n_pts: int = rings[0].size()
	for r: int in range(rings.size() - 1):
		for i: int in range(n_pts):
			var j: int = (i + 1) % n_pts
			var p00: Vector3 = rings[r][i]
			var p01: Vector3 = rings[r][j]
			var p10: Vector3 = rings[r + 1][i]
			var p11: Vector3 = rings[r + 1][j]
			var out_v: Vector3 = (p00 + p01 + p10 + p11) * 0.25
			out_v.y = 0.0
			_quad_out(st, p00, p01, p11, p10, out_v.normalized())

	# Bottom & top flat end-caps
	var bot_ring: Array = rings[0]
	var bot_c: Vector3 = Vector3(0.0, float(profile[0][0]), 0.0)
	var top_ring: Array = rings[rings.size() - 1]
	var top_c: Vector3 = Vector3(0.0, float(profile[profile.size() - 1][0]), 0.0)
	for i: int in range(n_pts):
		var j: int = (i + 1) % n_pts
		_tri_out(st, bot_c, bot_ring[i], bot_ring[j], Vector3.DOWN)
		_tri_out(st, top_c, top_ring[i], top_ring[j], Vector3.UP)

	return _finish_st(st)


static func _commit_sheet(top_grid: Array[Array], bot_grid: Array[Array],
		mat: Material, top_hint: Vector3 = Vector3.UP) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var nu: int = top_grid.size() - 1
	var nv: int = top_grid[0].size() - 1
	for iu: int in range(nu):
		for iv: int in range(nv):
			var t00: Vector3 = top_grid[iu][iv]
			var t10: Vector3 = top_grid[iu + 1][iv]
			var t11: Vector3 = top_grid[iu + 1][iv + 1]
			var t01: Vector3 = top_grid[iu][iv + 1]
			var b00: Vector3 = bot_grid[iu][iv]
			var b10: Vector3 = bot_grid[iu + 1][iv]
			var b11: Vector3 = bot_grid[iu + 1][iv + 1]
			var b01: Vector3 = bot_grid[iu][iv + 1]
			var local_out: Vector3 = (t00 + t11 - b00 - b11)
			if local_out.length_squared() < 1e-8:
				local_out = top_hint
			_quad_out(st, t00, t10, t11, t01, local_out)
			_quad_out(st, b00, b01, b11, b10, -local_out)
	# Seal 4 perimeter edges so geometry is completely watertight
	for iu: int in range(nu):
		var t0: Vector3 = top_grid[iu][0]
		var t1: Vector3 = top_grid[iu + 1][0]
		var b0: Vector3 = bot_grid[iu][0]
		var b1: Vector3 = bot_grid[iu + 1][0]
		_quad_out(st, t0, b0, b1, t1, (t0 - top_grid[iu][1]))

		var e0: Vector3 = top_grid[iu][nv]
		var e1: Vector3 = top_grid[iu + 1][nv]
		var eb0: Vector3 = bot_grid[iu][nv]
		var eb1: Vector3 = bot_grid[iu + 1][nv]
		_quad_out(st, e0, e1, eb1, eb0, (e0 - top_grid[iu][nv - 1]))
	for iv: int in range(nv):
		var t0: Vector3 = top_grid[0][iv]
		var t1: Vector3 = top_grid[0][iv + 1]
		var b0: Vector3 = bot_grid[0][iv]
		var b1: Vector3 = bot_grid[0][iv + 1]
		_quad_out(st, t0, t1, b1, b0, (t0 - top_grid[1][iv]))

		var e0: Vector3 = top_grid[nu][iv]
		var e1: Vector3 = top_grid[nu][iv + 1]
		var eb0: Vector3 = bot_grid[nu][iv]
		var eb1: Vector3 = bot_grid[nu][iv + 1]
		_quad_out(st, e0, eb0, eb1, e1, (e0 - top_grid[nu - 1][iv]))
	return _finish_st(st)


static func _append_tube(st: SurfaceTool, pts: PackedVector3Array,
		rads: PackedFloat32Array, segs: int) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var tangents: Array[Vector3] = []
	for i: int in range(n):
		var tv: Vector3 = (pts[1] - pts[0]) if i == 0 else ((pts[n - 1] - pts[n - 2]) if i == n - 1 else (pts[i + 1] - pts[i - 1]))
		tangents.append(tv.normalized() if tv.length_squared() > 1e-8 else Vector3.RIGHT)
	var ref: Vector3 = Vector3.UP if absf(tangents[0].dot(Vector3.UP)) < 0.90 else Vector3.FORWARD
	var nrm: Vector3 = ref.cross(tangents[0]).normalized()
	var binrm: Vector3 = tangents[0].cross(nrm).normalized()
	var rings: Array[Array] = []
	for i: int in range(n):
		if i > 0:
			var axis: Vector3 = tangents[i - 1].cross(tangents[i])
			if axis.length_squared() > 1e-10:
				var ang: float = acos(clampf(tangents[i - 1].dot(tangents[i]), -1.0, 1.0))
				nrm = nrm.rotated(axis.normalized(), ang)
			nrm = (nrm - tangents[i] * nrm.dot(tangents[i])).normalized()
			binrm = tangents[i].cross(nrm).normalized()
		var row: Array[Vector3] = []
		var r: float = rads[i]
		for j: int in range(segs):
			var a: float = float(j) / float(segs) * TAU
			row.append(pts[i] + (nrm * cos(a) + binrm * sin(a)) * r)
		rings.append(row)
	for i: int in range(n - 1):
		for j: int in range(segs):
			var k: int = (j + 1) % segs
			var p00: Vector3 = rings[i][j]
			var p01: Vector3 = rings[i][k]
			var p10: Vector3 = rings[i + 1][j]
			var p11: Vector3 = rings[i + 1][k]
			var out_v: Vector3 = (p00 + p01) * 0.5 - pts[i]
			_quad_out(st, p00, p10, p11, p01, out_v)
	# Cap start & tip
	for j: int in range(segs):
		var k: int = (j + 1) % segs
		_tri_out(st, pts[0], rings[0][j], rings[0][k], -tangents[0])
		_tri_out(st, pts[n - 1], rings[n - 1][j], rings[n - 1][k], tangents[n - 1])


static func _tri_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out_hint: Vector3) -> void:
	if (c - a).cross(b - a).dot(out_hint) < 0.0:
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)
	else:
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)


static func _quad_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out_hint: Vector3) -> void:
	_tri_out(st, a, b, c, out_hint)
	_tri_out(st, a, c, d, out_hint)


static func _finish_st(st: SurfaceTool) -> ArrayMesh:
	st.index()
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.get_aabb()
	mesh.get_rid()
	return mesh
