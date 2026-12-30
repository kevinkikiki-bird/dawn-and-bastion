extends RefCounted
## Immutable geometry shared across islands. Only the first launch sculpts it.
const Sculpt = preload("res://scenes/main/piglet_mesh.gd")
# Palette (mochi peach calibrated for real game day & night lighting)
const SKIN_TOP := Color("#ffc8a4")
const SKIN_MID := Color("#ffb48e")
const SKIN_BELLY := Color("#ec8d80")
const SKIN_CHEEK := Color("#ffa890")
const HOOF_TIP := Color("#e67f78")
const SNOUT_FACE := Color("#f66078")
const SNOUT_RIM := Color("#ff8d9e")
const EAR_ROSE := Color("#eb3b7b")
const EAR_ROSE_DEEP := Color("#c92260")
const EAR_INNER_SOFT := Color("#ff8cb0")
const BLUSH_COL := Color("#ff6b8a")
const INK_COL := Color("#231822")
const SPEC_COL := Color("#ffffff")
const MOUTH_CAVITY := Color("#611936")
const TONGUE_COL := Color("#ff708d")

# Sculpted Body Proportions
const BODY_RX := 0.94
const BODY_RY := 0.695
const BODY_RZ := 0.625
const FACE_YAW := 0.74 # ~42.4 deg from +X toward +Z (3/4 view toward viewer)

var body: Mesh
var snout: Mesh
var nostril: Mesh
var eye: Mesh
var glint: Mesh
var cheek: Mesh
var smile: Mesh
var blink: Mesh
var mouth: Mesh
var tongue: Mesh
var ear: Mesh
var ear_rim: Mesh
var ear_inside: Mesh
var tail: Mesh
var leg: Mesh


func prepare() -> void:
	if body != null:
		return
	var mat_body := ShaderMaterial.new()
	mat_body.shader = preload("res://scenes/main/piglet_skin.gdshader")
	var mat_snout := Sculpt.tint(0.68, 0.34, SNOUT_FACE)
	var mat_ear_rose := Sculpt.tint(0.60, 0.35, EAR_ROSE)
	var mat_ear_soft := Sculpt.paint(EAR_INNER_SOFT, 0.78, 0.18)
	var mat_ink := Sculpt.paint(INK_COL, 0.22, 0.04)
	var mat_ink_matte := Sculpt.paint(INK_COL, 0.50, 0.06)
	var mat_spec := Sculpt.paint(SPEC_COL, 0.12, 0.85)
	var mat_blush := Sculpt.paint(BLUSH_COL, 0.84, 0.35)
	var mat_mouth := Sculpt.paint(MOUTH_CAVITY, 0.74, 0.08)
	var mat_tongue := Sculpt.paint(TONGUE_COL, 0.56, 0.24)

	body = _build_body_mesh(mat_body)
	snout = _build_superellipsoid_mesh(Vector3(0.268, 0.188, 0.168), 1.55, 26, 14, SNOUT_FACE, SNOUT_RIM, mat_snout)
	nostril = Sculpt.sphere(1.0, 14, 8, mat_ink_matte)
	eye = Sculpt.sphere(1.0, 18, 12, mat_ink)
	glint = Sculpt.sphere(1.0, 10, 6, mat_spec)
	cheek = Sculpt.sphere(1.0, 14, 8, mat_blush)
	smile = _build_eye_arc_mesh(true, mat_ink_matte)
	blink = _build_eye_arc_mesh(false, mat_ink_matte)
	mouth = _build_smile_cavity_mesh(0.145, 0.122, 0.078, mat_mouth)
	tongue = Sculpt.sphere(1.0, 14, 8, mat_tongue)
	ear = _build_ear_lobe_mesh(mat_body)
	ear_rim = _build_ear_rose_u_mesh(mat_ear_rose)
	ear_inside = _build_ear_inner_dish_mesh(mat_ear_soft)
	tail = _build_curly_tail_mesh(mat_body)
	leg = _build_leg_mesh(0.52, mat_body)


## Evaluates a point on the sculpted mochi piglet body for unit sphere direction `n`.
static func body_point(n: Vector3) -> Vector3:
	var x := n.x * BODY_RX
	var y := n.y * BODY_RY
	var z := n.z * BODY_RZ

	# Soft arched back dome peaking slightly behind center (-0.10)
	var back_arch := exp(-pow((n.x + 0.10) * 1.25, 2.0))
	if n.y > 0.0:
		y += 0.052 * back_arch * pow(n.y, 1.30)

	# Cushioned plump belly with subtle soft lower contour between the legs
	if n.y < 0.0:
		var mid := exp(-pow(n.x * 1.25, 2.0))
		y += 0.025 * pow(-n.y, 2.2)
		z *= 1.0 + 0.042 * mid * (-n.y)

	# Chubby 3/4 cheeks on the front-viewer quadrant
	var face_dir := Vector3(cos(FACE_YAW), -0.06, sin(FACE_YAW)).normalized()
	var face_dot := maxf(0.0, n.dot(face_dir))
	var cheek_puff := pow(face_dot, 2.4) * (1.0 - absf(n.y) * 0.65)
	x += face_dir.x * 0.032 * cheek_puff
	z += face_dir.z * 0.032 * cheek_puff

	# Full rounded rump on the -X tail side
	if n.x < 0.0:
		var rump := pow(-n.x, 1.8)
		y += 0.020 * rump * (1.0 - absf(n.y))
		x -= 0.018 * rump * (1.0 - n.y * n.y)

	return Vector3(x, y, z)


static func body_normal(n: Vector3) -> Vector3:
	var eps := 0.015
	var up := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
	var t1 := n.cross(up).normalized()
	var t2 := n.cross(t1).normalized()
	var p0 := body_point(n)
	var p1 := body_point((n + t1 * eps).normalized())
	var p2 := body_point((n + t2 * eps).normalized())
	var nrm := (p1 - p0).cross(p2 - p0).normalized()
	return nrm if nrm.dot(n) >= 0.0 else -nrm


func _build_body_mesh(mat: Material) -> ArrayMesh:
	var seg_u := 40
	var seg_v := 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)

	for iv: int in range(seg_v + 1):
		var v := float(iv) / float(seg_v)
		var phi := v * PI
		var sp := sin(phi)
		var cp := cos(phi)
		for iu in seg_u:
			var u := float(iu) / float(seg_u)
			var theta := u * TAU
			var n := Vector3(cos(theta) * sp, cp, sin(theta) * sp)
			var p := body_point(n)
			var col := SKIN_MID
			if n.y >= 0.0:
				col = SKIN_MID.lerp(SKIN_TOP, smoothstep(0.0, 0.85, n.y))
			else:
				col = SKIN_MID.lerp(SKIN_BELLY, smoothstep(0.06, 0.88, -n.y))
			var fd := maxf(0.0, n.dot(Vector3(cos(FACE_YAW), -0.14, sin(FACE_YAW)).normalized()))
			col = col.lerp(SKIN_CHEEK, pow(fd, 3.0) * 0.25)
			st.set_color(col)
			st.add_vertex(p)
	return _close_rings(st, seg_u, seg_v)


func _build_superellipsoid_mesh(radii: Vector3, power: float, seg_u: int, seg_v: int,
		col_front: Color, col_rim: Color, mat: StandardMaterial3D) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var exp_p := 2.0 / power
	for iv: int in range(seg_v + 1):
		var phi := float(iv) / float(seg_v) * PI - PI * 0.5
		var sp := sin(phi)
		var cp := cos(phi)
		for iu in seg_u:
			var theta := float(iu) / float(seg_u) * TAU
			var st_u := sin(theta)
			var ct_u := cos(theta)
			var px := radii.x * _spow(cp, exp_p) * _spow(ct_u, exp_p)
			var py := radii.y * _spow(sp, exp_p)
			var pz := radii.z * _spow(cp, exp_p) * _spow(st_u, exp_p)
			var front_t := clampf(pz / maxf(0.001, radii.z), 0.0, 1.0)
			var col := col_rim.lerp(col_front, smoothstep(0.15, 0.85, front_t))
			st.set_color(col)
			st.add_vertex(Vector3(px, py, pz))
	return _close_rings(st, seg_u, seg_v, true)


## Smooth continuous 3D curved eye arc tube (upward ◠ for smile, downward ⌣ for blink).
func _build_eye_arc_mesh(upward: bool, mat: StandardMaterial3D) -> ArrayMesh:
	var pts := PackedVector3Array()
	var rads := PackedFloat32Array()
	var cols := PackedColorArray()
	var steps := 14
	var span_x := 0.100 if upward else 0.095
	var arch_y := 0.052 if upward else -0.040
	for i: int in range(steps + 1):
		var u := float(i) / float(steps)
		var s := u * 2.0 - 1.0
		var x := s * span_x
		var y := arch_y * (1.0 - s * s) - arch_y * 0.35
		var z := -0.015 * s * s
		pts.append(Vector3(x, y, z))
		var taper := 0.72 + 0.28 * sin(u * PI)
		rads.append((0.027 if upward else 0.025) * taper)
		cols.append(INK_COL)
	return Sculpt.tube(pts, rads, cols, 10, mat)


## Continuous D-shaped open happy mouth cavity with outward CW normals.
func _build_smile_cavity_mesh(half_w: float, height: float, depth: float, mat: StandardMaterial3D) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var segs := 18
	var ring_front := PackedVector3Array()
	var ring_back := PackedVector3Array()
	for i: int in range(segs):
		var u := float(i) / float(segs)
		var px: float
		var py: float
		if u < 0.35:
			var t := u / 0.35
			px = lerpf(-half_w, half_w, t)
			py = 0.022 - 0.012 * sin(t * PI)
		else:
			var t := (u - 0.35) / 0.65
			var a := t * PI
			px = cos(a) * half_w
			py = 0.022 - sin(a) * height
		var z_curve := -0.018 * (px * px) / maxf(0.001, half_w * half_w)
		ring_front.append(Vector3(px, py, depth * 0.48 + z_curve))
		ring_back.append(Vector3(px * 0.90, py * 0.90, -depth * 0.52 + z_curve))

	var ctr_f := Vector3(0.0, -height * 0.26, depth * 0.56)
	var ctr_b := Vector3(0.0, -height * 0.26, -depth * 0.52)
	for i: int in range(segs):
		var j := (i + 1) % segs
		var f0 := ring_front[i]
		var f1 := ring_front[j]
		var b0 := ring_back[i]
		var b1 := ring_back[j]
		_tri_plain(st, ctr_f, f0, f1)
		_tri_plain(st, ctr_b, b1, b0)
		_tri_plain(st, f0, b1, f1)
		_tri_plain(st, f0, b0, b1)

	st.index()
	st.generate_normals()
	var mesh := st.commit()
	mesh.get_rid()
	return mesh


## Continuous sculpted broad U-shaped folded mochi ear cushion (soft rounded U, no peak).
func _build_ear_lobe_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var seg_u := 24
	var seg_v := 14

	for iv: int in range(seg_v + 1):
		var v := float(iv) / float(seg_v)
		var phi := v * PI
		var sp := sin(phi)
		var cp := cos(phi)
		for iu in seg_u:
			var u := float(iu) / float(seg_u)
			var theta := u * TAU
			var nx := cos(theta) * sp
			var ny := cp
			var nz := sin(theta) * sp

			var rx := 0.162 * (1.0 - 0.08 * maxf(0.0, -ny))
			var ry := 0.150
			var rz := 0.062
			var px := nx * rx
			var py := ny * ry + 0.010
			var fold_z := 0.092 + 0.032 * (1.0 - ny * ny) - 0.022 * nx * nx
			var pz := nz * rz + fold_z - 0.052 * maxf(0.0, ny)

			var col := SKIN_TOP.lerp(SKIN_MID, smoothstep(-0.2, 0.8, -ny) * 0.55)
			if nz > 0.25 and ny < 0.45:
				col = col.lerp(EAR_INNER_SOFT, clampf((nz - 0.25) * 0.45, 0.0, 0.30))
			st.set_color(col)
			st.add_vertex(Vector3(px, py, pz))
	return _close_rings(st, seg_u, seg_v)


## Soft inner ear cushion nested flush on the front face of the rounded U-lobe.
func _build_ear_inner_dish_mesh(mat: StandardMaterial3D) -> ArrayMesh:
	var s := Sculpt.sphere(1.0, 14, 10, mat)
	var st := SurfaceTool.new()
	st.append_from(s, 0, Transform3D(Basis.from_scale(Vector3(0.118, 0.104, 0.028)), Vector3(0.0, -0.014, 0.130)))
	st.set_material(mat)
	var mesh := st.commit()
	mesh.get_rid()
	return mesh


## Continuous smooth rounded berry-rose U-curve rim hugging the folded ear lobe (soft U arc).
func _build_ear_rose_u_mesh(mat: StandardMaterial3D) -> ArrayMesh:
	var pts := PackedVector3Array()
	var rads := PackedFloat32Array()
	var cols := PackedColorArray()
	var steps := 26
	for i: int in range(steps + 1):
		var u := float(i) / float(steps)
		var ang := lerpf(-PI * 0.56, PI * 0.56, u)
		var ca := cos(ang)
		var sa := sin(ang)
		var x := 0.152 * sa
		var y := -0.144 * ca + 0.016
		var z := 0.138 + 0.022 * ca - 0.018 * sa * sa
		pts.append(Vector3(x, y, z))
		var end_taper := 0.84 + 0.16 * sin(u * PI)
		rads.append(0.042 * end_taper)
		cols.append(EAR_ROSE_DEEP.lerp(EAR_ROSE, 0.35 + 0.65 * sin(u * PI)))
	return Sculpt.tube(pts, rads, cols, 12, mat)


## Continuous 3D helical corkscrew piglet tail tube (zero beads, plump & readable at 90 px).
func _build_curly_tail_mesh(mat: Material) -> ArrayMesh:
	var pts := PackedVector3Array()
	var rads := PackedFloat32Array()
	var cols := PackedColorArray()
	var steps := 44

	for i: int in range(steps + 1):
		var t := float(i) / float(steps)
		var p: Vector3
		if t < 0.22:
			var s := t / 0.22
			p = Vector3(
				lerpf(0.06, -0.140, s),
				lerpf(-0.02, 0.075, smoothstep(0.0, 1.0, s)),
				lerpf(0.0, 0.032, s)
			)
		else:
			var s := (t - 0.22) / 0.78
			var ang := lerpf(-0.45, TAU + 0.65, s)
			var loop_r := lerpf(0.118, 0.090, s)
			var cx := lerpf(-0.195, -0.275, s)
			var cy := lerpf(0.125, 0.150, s)
			var cz := 0.032 + 0.068 * sin(s * PI * 1.15) - 0.040 * s
			p = Vector3(cx + cos(ang) * loop_r, cy + sin(ang) * loop_r, cz)
			if s > 0.80:
				var flick := smoothstep(0.80, 1.0, s)
				p += Vector3(-0.068 * flick, 0.046 * flick, 0.014 * flick)

		pts.append(p)
		rads.append(lerpf(0.064, 0.040, pow(t, 0.82)))
		cols.append(SKIN_MID.lerp(SKIN_TOP, 0.25 + 0.50 * t))

	return Sculpt.tube(pts, rads, cols, 12, mat)


## Continuous smooth sculpted stubby piglet leg with soft flared hip & cushioned rosy trotter tip.
func _build_leg_mesh(length: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var seg_u := 18
	var seg_v := 16

	for iv: int in range(seg_v + 1):
		var v := float(iv) / float(seg_v)
		var y: float
		var rx: float
		var rz: float
		var x_shift := 0.0
		if v < 0.20:
			# Generous rounded upper shoulder/hip dome hidden inside lower body
			var a := (v / 0.20) * (PI * 0.5)
			y = 0.11 * cos(a)
			rx = 0.192 * sin(a)
			rz = 0.180 * sin(a)
		elif v < 0.82:
			# Smooth flared transition from soft thigh/shoulder down into stubby ankle
			var s := (v - 0.20) / 0.62
			y = -s * (length - 0.068)
			var r := lerpf(0.192, 0.130, pow(s, 0.62))
			r += 0.008 * sin(s * PI)
			rx = r
			rz = r * 0.94
			x_shift = 0.010 * s
		else:
			# Cushioned rounded trotter sole reaching y = -length
			var a := ((v - 0.82) / 0.18) * (PI * 0.5)
			y = -(length - 0.068) - 0.068 * sin(a)
			rx = 0.130 * cos(a)
			rz = 0.122 * cos(a)
			x_shift = 0.010

		# Seamless peach color matching lower body -> soft rosy coral trotter tip
		var col := SKIN_MID.lerp(HOOF_TIP, smoothstep(0.66, 0.94, v))

		for iu in seg_u:
			var th := float(iu) / float(seg_u) * TAU
			var px := cos(th) * rx + x_shift
			var pz := sin(th) * rz
			st.set_color(col)
			st.add_vertex(Vector3(px, y, pz))
	return _close_rings(st, seg_u, seg_v)


static func _spow(v: float, e: float) -> float:
	return signf(v) * pow(absf(v), e)


static func _tri_plain(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3) -> void:
	st.add_vertex(p0)
	st.add_vertex(p1)
	st.add_vertex(p2)


# Join rings by index. Use a shared pole at each end and wrap the last
# vertex back to the first so normals are continuous across the seam.
static func _close_rings(st: SurfaceTool, sides: int, rows: int, reverse := false) -> ArrayMesh:
	for row in rows:
		for side in sides:
			var next := (side + 1) % sides
			var a := row * sides + (0 if row == 0 else side)
			var b := (row + 1) * sides + side
			var c := (row + 1) * sides + (0 if row == rows - 1 else next)
			var d := row * sides + next
			if row < rows - 1:
				st.add_index(a)
				st.add_index(c if reverse else b)
				st.add_index(b if reverse else c)
			if row > 0:
				st.add_index(a)
				st.add_index(d if reverse else c)
				st.add_index(c if reverse else d)
	st.generate_normals()
	var mesh := st.commit()
	mesh.get_rid()
	return mesh
