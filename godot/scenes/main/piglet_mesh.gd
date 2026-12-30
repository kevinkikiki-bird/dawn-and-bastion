extends RefCounted
## Static helpers for the piglet and its parasol.

## Parallel-transport continuous 3D circular tube with hemispherical rounded end caps.
static func tube(pts: PackedVector3Array, rads: PackedFloat32Array,
		cols: PackedColorArray, radial_segs: int, mat: Material, caps := true) -> ArrayMesh:
	var n_pts := pts.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)

	var tangents: Array[Vector3] = []
	for i: int in range(n_pts):
		var t_vec: Vector3
		if i == 0:
			t_vec = pts[1] - pts[0]
		elif i == n_pts - 1:
			t_vec = pts[n_pts - 1] - pts[n_pts - 2]
		else:
			t_vec = pts[i + 1] - pts[i - 1]
		tangents.append(t_vec.normalized() if t_vec.length_squared() > 1e-8 else Vector3.RIGHT)

	var normals: Array[Vector3] = []
	var binormals: Array[Vector3] = []
	var t0 := tangents[0]
	var ref := Vector3.UP if absf(t0.dot(Vector3.UP)) < 0.92 else Vector3.FORWARD
	var n0 := ref.cross(t0).normalized()
	var b0 := t0.cross(n0).normalized()
	normals.append(n0)
	binormals.append(b0)
	for i: int in range(1, n_pts):
		var prev_t := tangents[i - 1]
		var curr_t := tangents[i]
		var axis := prev_t.cross(curr_t)
		var n_next := normals[i - 1]
		if axis.length_squared() > 1e-10:
			var angle := acos(clampf(prev_t.dot(curr_t), -1.0, 1.0))
			n_next = n_next.rotated(axis.normalized(), angle)
		n_next = (n_next - curr_t * n_next.dot(curr_t)).normalized()
		var b_next := curr_t.cross(n_next).normalized()
		normals.append(n_next)
		binormals.append(b_next)

	var rings: Array[Array] = []
	for i: int in range(n_pts):
		var row: Array[Vector3] = []
		var center := pts[i]
		var r := rads[i]
		var ni := normals[i]
		var bi := binormals[i]
		for j: int in range(radial_segs + 1):
			var a := float(j) / float(radial_segs) * TAU
			row.append(center + (ni * cos(a) + bi * sin(a)) * r)
		rings.append(row)

	for i: int in range(n_pts - 1):
		var c0 := cols[i]
		var c1 := cols[i + 1]
		for j: int in range(radial_segs):
			var p00: Vector3 = rings[i][j]
			var p01: Vector3 = rings[i][j + 1]
			var p10: Vector3 = rings[i + 1][j]
			var p11: Vector3 = rings[i + 1][j + 1]
			triangle(st, p00, c0, p10, c1, p11, c1)
			triangle(st, p00, c0, p11, c1, p01, c0)

	if caps:
		_add_tube_cap(st, pts[0], -tangents[0], normals[0], binormals[0], rads[0], cols[0], radial_segs, true)
		_add_tube_cap(st, pts[n_pts - 1], tangents[n_pts - 1], normals[n_pts - 1], binormals[n_pts - 1],
			rads[n_pts - 1], cols[n_pts - 1], radial_segs, false)

	st.index()
	st.generate_normals()
	var mesh := st.commit()
	mesh.get_rid()
	return mesh


static func _add_tube_cap(st: SurfaceTool, center: Vector3, out_dir: Vector3,
		nrm: Vector3, binrm: Vector3, radius: float, col: Color, segs: int, flip: bool) -> void:
	var mid_ring: Array[Vector3] = []
	var base_ring: Array[Vector3] = []
	var r_mid := radius * 0.7071
	var h_mid := radius * 0.7071
	var tip := center + out_dir * radius
	for j: int in range(segs + 1):
		var a := float(j) / float(segs) * TAU
		var radial := nrm * cos(a) + binrm * sin(a)
		base_ring.append(center + radial * radius)
		mid_ring.append(center + radial * r_mid + out_dir * h_mid)
	for j: int in range(segs):
		if flip:
			triangle(st, base_ring[j], col, base_ring[j + 1], col, mid_ring[j + 1], col)
			triangle(st, base_ring[j], col, mid_ring[j + 1], col, mid_ring[j], col)
			triangle(st, mid_ring[j], col, mid_ring[j + 1], col, tip, col)
		else:
			triangle(st, base_ring[j], col, mid_ring[j + 1], col, base_ring[j + 1], col)
			triangle(st, base_ring[j], col, mid_ring[j], col, mid_ring[j + 1], col)
			triangle(st, mid_ring[j], col, tip, col, mid_ring[j + 1], col)


# Low-level Helpers

static func triangle(st: SurfaceTool, p0: Vector3, c0: Color,
		p1: Vector3, c1: Color, p2: Vector3, c2: Color) -> void:
	st.set_color(c0)
	st.add_vertex(p0)
	st.set_color(c1)
	st.add_vertex(p1)
	st.set_color(c2)
	st.add_vertex(p2)


static func sphere(radius: float, segs: int, rings: int, mat: StandardMaterial3D) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = segs
	s.rings = rings
	s.material = mat
	s.get_rid()
	return s


static func paint(col: Color, rough: float, emit_energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit_energy
	return m


static func tint(rough: float, emit_energy: float, emit_tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emit_tint
		m.emission_energy_multiplier = emit_energy
	return m
