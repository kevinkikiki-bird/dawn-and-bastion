extends RefCounted
## Architectural Monument Valley staircase & skyway masonry geometry helpers for Mirage stages.
##
## Builds solid, closed, flat-shaded diagonal sloped stair carriages, continuous sloped side
## stringer beams, deduplicated corner terrace landings, and overhanging sunlit stone treads
## over shaded recessed risers — eliminating sawtooth undersides, hanging stringer teeth,
## zipper rails, and coplanar landing Z-fighting from every quadrant and intermediate angle.
##
## Invariants preserved:
## - Every `StepTread_%d` MeshInstance3D stays a centered BoxMesh whose top surface sits at the
##   exact `stair_surface_y` sample center `(0, dy * t_mid, run_start + t_mid * run_len)`.
## - Per-segment step count, DECK_WIDTH (0.86), DECK_HALF (0.43), and setback stay unchanged.
## - Self-contained & Godot 4.3 Forward Mobile + headless-safe (`get_rid()` / `get_aabb()`).


static func build_corner_landing(root: Node3D, node_name: String, pos: Vector3,
		deck_width: float, deck_thick: float, mats: Dictionary) -> void:
	var holder: Node3D = Node3D.new()
	holder.name = node_name
	holder.position = pos
	root.add_child(holder)

	var is_upper: bool = pos.y >= 1.2
	var body_mat: Material = mats["coral_main"] if is_upper else mats["coral_mid"]
	var cap_h: float = 0.026
	var body_w: float = deck_width - 0.016 # 0.844 -> crisp 8mm shadow overhang under the 0.860 cap
	var body_h: float = deck_thick - cap_h

	# Main structural terrace plinth (named DeckBody / DeckSoffit for consistent occluder checks)
	_add_box(holder, "DeckBody", Vector3(body_w, body_h, body_w),
		Vector3(0.0, -cap_h - body_h * 0.5, 0.0), body_mat)

	# Recessed deep-shaded soffit matching both flat DeckSoffit and sloped StairSoffit
	_add_box(holder, "DeckSoffit", Vector3(deck_width - 0.144, 0.110, deck_width - 0.144),
		Vector3(0.0, -deck_thick - 0.055, 0.0), mats["soffit_shadow"])

	# Crisp stone cornice cap flush at exact y = 0.0 (exact width = 0.860)
	_add_box(holder, "LandingCap", Vector3(deck_width, cap_h, deck_width),
		Vector3(0.0, -cap_h * 0.5, 0.0), mats["deck_rim"])

	# Subtle stepped inner framing border + central bright turn-terrace flagstone
	var tile_mat: Material = mats["ivory_a"] if is_upper else mats["slab_lo_a"]
	_add_box(holder, "LandingTrim", Vector3(deck_width - 0.10, 0.010, deck_width - 0.10),
		Vector3(0.0, 0.001, 0.0), mats["landing_border"])
	_add_box(holder, "LandingTile", Vector3(deck_width - 0.18, 0.014, deck_width - 0.18),
		Vector3(0.0, 0.003, 0.0), tile_mat)


static func build_stair_flight(root: Node3D, seg_name: String, a: Vector3, b: Vector3,
		dir: Vector3, horiz_len: float, deck_width: float, deck_half: float,
		deck_thick: float, max_step_rise: float, mats: Dictionary) -> void:
	var holder: Node3D = Node3D.new()
	holder.name = seg_name
	var right_vec: Vector3 = Vector3.UP.cross(dir).normalized()
	holder.transform = Transform3D(Basis(right_vec, Vector3.UP, dir), a)
	root.add_child(holder)

	var dy: float = b.y - a.y
	var setback: float = deck_half if horiz_len > deck_width + 0.20 else horiz_len * 0.32
	var run_start: float = setback
	var run_end: float = horiz_len - setback
	var run_len: float = maxf(0.20, run_end - run_start)

	var step_count: int = maxi(2, ceili(absf(dy) / max_step_rise))
	var step_depth: float = run_len / float(step_count)
	var step_rise: float = absf(dy) / float(step_count)
	var dir_sign: float = 1.0 if dy >= 0.0 else -1.0

	# 1. Monolithic smooth sloped carriage waist (zero underside sawtooth, vertical flush ends)
	var waist_top_off: float = -0.5 * step_rise - 0.014
	var waist_profile: PackedVector2Array = PackedVector2Array([
		Vector2(run_start, -deck_thick),
		Vector2(run_end, dy - deck_thick),
		Vector2(run_end, dy + waist_top_off),
		Vector2(run_start, waist_top_off),
	])
	add_zy_prism(holder, "StairWaist", waist_profile, -0.362, 0.362, mats["coral_mid"])

	# 2. Continuous sloped recessed soffit molding seamlessly linking both landing soffits
	var soffit_profile: PackedVector2Array = PackedVector2Array([
		Vector2(run_start, -deck_thick - 0.110),
		Vector2(run_end, dy - deck_thick - 0.110),
		Vector2(run_end, dy - deck_thick + 0.012),
		Vector2(run_start, -deck_thick + 0.012),
	])
	add_zy_prism(holder, "StairSoffit", soffit_profile, -0.330, 0.330, mats["soffit_shadow"])

	# 3. Continuous smooth sloped side stringer beams + coping rail + recessed side stripe
	#    `h_rail` sits cleanly 0.022 above every step nosing & identically above both landings.
	var h_rail: float = 0.5 * step_rise + 0.022
	var cheek_profile: PackedVector2Array = PackedVector2Array([
		Vector2(run_start, -deck_thick),
		Vector2(run_end, dy - deck_thick),
		Vector2(run_end, dy + h_rail),
		Vector2(run_start, h_rail),
	])
	var rail_profile: PackedVector2Array = PackedVector2Array([
		Vector2(run_start, h_rail - 0.004),
		Vector2(run_end, dy + h_rail - 0.004),
		Vector2(run_end, dy + h_rail + 0.028),
		Vector2(run_start, h_rail + 0.028),
	])
	var stripe_pad: float = minf(0.022, run_len * 0.06)
	var s_t0: float = stripe_pad / run_len
	var s_t1: float = 1.0 - s_t0
	var stripe_profile: PackedVector2Array = PackedVector2Array([
		Vector2(run_start + stripe_pad, dy * s_t0 - deck_thick + 0.075),
		Vector2(run_end - stripe_pad, dy * s_t1 - deck_thick + 0.075),
		Vector2(run_end - stripe_pad, dy * s_t1 - deck_thick + 0.135),
		Vector2(run_start + stripe_pad, dy * s_t0 - deck_thick + 0.135),
	])

	for side: float in [-1.0, 1.0]:
		var tag: String = "L" if side < 0.0 else "R"
		var x_in: float = 0.362 if side > 0.0 else -0.426
		var x_out: float = 0.426 if side > 0.0 else -0.362
		add_zy_prism(holder, "StringerBeam_%s" % tag, cheek_profile, x_in, x_out, mats["stringer_cheek"])

		var rx_in: float = 0.357 if side > 0.0 else -0.432
		var rx_out: float = 0.432 if side > 0.0 else -0.357
		add_zy_prism(holder, "StringerRail_%s" % tag, rail_profile, rx_in, rx_out, mats["stringer_cap"])

		var sx_in: float = 0.424 if side > 0.0 else -0.431
		var sx_out: float = 0.431 if side > 0.0 else -0.424
		add_zy_prism(holder, "StringerStripe_%s" % tag, stripe_profile, sx_in, sx_out, mats["soffit_shadow"])

	# 4. Crisp landing-to-stair threshold border bars & final high-landing shaded riser accent
	_add_box(holder, "ThresholdStart", Vector3(0.716, 0.012, 0.044),
		Vector3(0.0, 0.004, run_start - 0.022), mats["tread_nosing"])
	_add_box(holder, "ThresholdEnd", Vector3(0.716, 0.012, 0.044),
		Vector3(0.0, dy + 0.004, run_end + 0.022), mats["tread_nosing"])

	var final_riser_h: float = 0.5 * step_rise + 0.04
	var high_z: float = (run_end - 0.005) if dy > 0.0 else (run_start + 0.005)
	var high_y: float = dy if dy > 0.0 else 0.0
	_add_box(holder, "FinalRiserFace", Vector3(0.716, final_riser_h, 0.016),
		Vector3(0.0, high_y - 0.026 - final_riser_h * 0.5, high_z), mats["stair_riser"])

	# 5. Shaded recessed risers, sunlit overhanging treads & flush front nosing edge lines
	#    (readable even from back-facing Q3 views where vertical risers face away!).
	var tread_h: float = 0.030
	var tread_w: float = 0.720 # +-0.360, clean 2mm gap inside stringers at +-0.362
	var riser_w: float = 0.716 # +-0.358, strictly inside stringers
	var riser_depth: float = maxf(0.032, step_depth - 0.004)
	var riser_h: float = step_rise + 0.072 # stays > 0.15 above smooth diagonal underside
	var nosing_d: float = clampf(step_depth * 0.18, 0.026, 0.044)
	var tread_ext_half: float = (step_depth + 0.016) * 0.5

	for i: int in range(step_count):
		var t_mid: float = (float(i) + 0.5) / float(step_count)
		var zc: float = run_start + t_mid * run_len
		var y_top: float = dy * t_mid
		var tread_mat: Material = mats["stair_tread_a"] if (i % 2 == 0) else mats["stair_tread_b"]

		# Shaded vertical riser block recessed cleanly behind the tread nosing lip
		var riser_z: float = zc + dir_sign * 0.006
		_add_box(holder, "StepRiser_%d" % i,
			Vector3(riser_w, riser_h, riser_depth),
			Vector3(0.0, y_top - tread_h + 0.002 - riser_h * 0.5, riser_z),
			mats["stair_riser"])

		# Exact centered sunlit overhanging stone tread (top surface dead-on y_top at zc)
		_add_box(holder, "StepTread_%d" % i,
			Vector3(tread_w, tread_h, step_depth + 0.016),
			Vector3(0.0, y_top - tread_h * 0.5, zc),
			tread_mat)

		# Delicate chiseled stone nosing inlay along the front drop-off edge (always visible in Q0..Q3)
		var nosing_z: float = zc - dir_sign * (tread_ext_half - nosing_d * 0.5)
		_add_box(holder, "StepNosing_%d" % i,
			Vector3(tread_w - 0.008, 0.005, nosing_d),
			Vector3(0.0, y_top - 0.001, nosing_z),
			mats["tread_nosing"])


## Builds a closed, flat-shaded 3D prism by extruding a 2D (z, y) polygon from `x_min` to `x_max`.
## Automatically enforces outward-facing normals (Godot 4 CW front-face winding) on every face.
static func add_zy_prism(parent: Node3D, node_name: String, profile_zy: PackedVector2Array,
		x_min: float, x_max: float, mat: Material) -> MeshInstance3D:
	var poly: PackedVector2Array = _ensure_ccw_2d(profile_zy)
	var n_pts: int = poly.size()
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()

	# Triangulate flat X-end caps (works cleanly for both convex & concave 2D profiles)
	var cap_tris: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
	var tri_count: int = cap_tris.size() / 3
	for t: int in range(tri_count):
		var a2: Vector2 = poly[cap_tris[t * 3]]
		var b2: Vector2 = poly[cap_tris[t * 3 + 1]]
		var c2: Vector2 = poly[cap_tris[t * 3 + 2]]
		# +X cap (normal = +X)
		_push_tri(verts, norms,
			Vector3(x_max, a2.y, a2.x),
			Vector3(x_max, b2.y, b2.x),
			Vector3(x_max, c2.y, c2.x),
			Vector3.RIGHT)
		# -X cap (normal = -X)
		_push_tri(verts, norms,
			Vector3(x_min, a2.y, a2.x),
			Vector3(x_min, c2.y, c2.x),
			Vector3(x_min, b2.y, b2.x),
			Vector3.LEFT)

	# Flat-shaded perimeter quads around every edge of the 2D (z, y) profile
	for i: int in range(n_pts):
		var p0: Vector2 = poly[i]
		var p1: Vector2 = poly[(i + 1) % n_pts]
		var edge: Vector2 = p1 - p0
		if edge.length_squared() < 1e-8:
			continue
		# For CCW 2D polygon in (z, y), outward edge normal is (+edge.y, -edge.x) in (z, y) -> (0, -edge.x, +edge.y)
		var out_n: Vector3 = Vector3(0.0, -edge.x, edge.y).normalized()
		var v00: Vector3 = Vector3(x_min, p0.y, p0.x)
		var v10: Vector3 = Vector3(x_max, p0.y, p0.x)
		var v11: Vector3 = Vector3(x_max, p1.y, p1.x)
		var v01: Vector3 = Vector3(x_min, p1.y, p1.x)
		_push_tri(verts, norms, v00, v10, v11, out_n)
		_push_tri(verts, norms, v00, v11, v01, out_n)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms

	var arr_mesh: ArrayMesh = ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	arr_mesh.surface_set_material(0, mat)
	arr_mesh.get_aabb()
	arr_mesh.get_rid()

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = arr_mesh
	parent.add_child(mi)
	return mi


static func _ensure_ccw_2d(pts: PackedVector2Array) -> PackedVector2Array:
	var area2: float = 0.0
	var count: int = pts.size()
	for i: int in range(count):
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[(i + 1) % count]
		area2 += p.x * q.y - q.x * p.y
	if area2 >= 0.0:
		return pts
	var rev: PackedVector2Array = PackedVector2Array()
	rev.resize(count)
	for i: int in range(count):
		rev[i] = pts[count - 1 - i]
	return rev


static func _push_tri(verts: PackedVector3Array, norms: PackedVector3Array,
		v0: Vector3, v1: Vector3, v2: Vector3, outward_n: Vector3) -> void:
	# Godot 4 PRIMITIVE_TRIANGLES front face satisfies (v1 - v0).cross(v2 - v0).dot(n) < 0.
	if (v1 - v0).cross(v2 - v0).dot(outward_n) > 0.0:
		verts.append(v0)
		verts.append(v2)
		verts.append(v1)
	else:
		verts.append(v0)
		verts.append(v1)
		verts.append(v2)
	norms.append(outward_n)
	norms.append(outward_n)
	norms.append(outward_n)


static func _add_box(parent_node: Node3D, node_name: String, sz: Vector3,
		pos: Vector3, mat: Material) -> MeshInstance3D:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	bm.material = mat
	bm.get_mesh_arrays()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = bm
	mi.position = pos
	parent_node.add_child(mi)
	return mi
