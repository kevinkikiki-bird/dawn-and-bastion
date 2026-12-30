extends Node3D
## Foldable fairytale 8-petal Star-Island parachute parasol for slow-glide poses.
## Origin = tiny harness knot on the piglet's back, +Y up, +X right, +Z toward viewer.
## Root transform is owned exclusively by caller; all meshes disable shadow casting.

const Sculpt = preload("res://scenes/main/piglet_mesh.gd")
# Palette (alternating warm cream, sky-cyan & sakura-pink + golden star)
const PANEL_CREAM := Color("#ffe9bd")
const PANEL_CYAN := Color("#4ed6ec")
const PANEL_SAKURA := Color("#ff7ea8")
const PANEL_UNDERSIDE := Color("#ffe4c2")
const RIB_GOLD := Color("#ffca52")
const STAR_GOLD := Color("#ffd646")
const STAR_WARM := Color("#ffad32")
const CORD_CREAM := Color("#ffebc0")
const KNOT_ROSE := Color("#ff749e")

# Target Open Dimensions (open_to(1.0))
# Skirt hem y ≈ 0.94, outer width ≈ 3.04 (max radius ≈ 1.52 <= 1.60), star top y ≈ 1.86
const PANEL_COUNT := 8
const OPEN_CROWN_Y := 1.61
const OPEN_HEM_Y := 0.94
const OPEN_RADIUS := 1.48
const CORD_LOCAL_R := 1.22
const CORD_LOCAL_DROP := 0.655 # attaches cleanly inside the canopy rib underside

var _built: bool = false
var _rig_root: Node3D
var _knot_node: Node3D
var _canopy_dome: Node3D
var _star_finial: Node3D
var _panel_yaws: PackedFloat32Array = PackedFloat32Array()
var _cords: Array[Node3D] = []
var _cord_panel_indices: PackedInt32Array = PackedInt32Array([1, 3, 5, 7])


func _ready() -> void:
	_ensure_built()
	open_to(0.0)


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_build()


## Idempotent fold/unfold control in [0..1] (0 = fully folded away, 1 = full bloom).
## Never mutates `self.transform`.
func open_to(amount: float) -> void:
	_ensure_built()
	var a := clampf(amount, 0.0, 1.0)
	if a <= 0.001:
		_rig_root.visible = false
		_knot_node.scale = Vector3.ONE
		_canopy_dome.position = Vector3(0.0, 0.20, 0.0)
		_canopy_dome.scale = Vector3.ONE * 0.01
		_star_finial.position = Vector3(0.0, 0.25, 0.0)
		_star_finial.scale = Vector3.ONE * 0.01
		_star_finial.rotation = Vector3.ZERO
		for cord: Node3D in _cords:
			cord.visible = false
		return

	_rig_root.visible = true

	# Phase 1 (0..0.38): sleek closed pastel umbrella bud rises cleanly ABOVE the piglet's back
	# Phase 2 (0.20..1.0): radial XZ blooms wide while dome height relaxes from slender bud -> full parachute
	# Unified non-uniform bloom prevents adjacent scalloped petals from ever self-intersecting
	var pop_t := smoothstep(0.0, 0.24, a)
	var rise_t := smoothstep(0.0, 0.72, a)
	var bloom_t := smoothstep(0.18, 1.0, a)

	_knot_node.scale = Vector3.ONE * maxf(0.01, smoothstep(0.0, 0.16, a))

	var scale_xz := lerpf(0.16, 1.0, bloom_t) * lerpf(0.35, 1.0, pop_t)
	var scale_y := lerpf(0.45, 1.0, pop_t) * lerpf(1.16, 1.0, bloom_t)
	# Keep the skirt hem strictly above y >= 0.14 throughout opening so canopy never clips the piglet's back
	var drop_now := (OPEN_CROWN_Y - OPEN_HEM_Y) * scale_y
	var hem_y := lerpf(0.16, OPEN_HEM_Y, rise_t)
	var crown_y := hem_y + drop_now

	_canopy_dome.position = Vector3(0.0, crown_y, 0.0)
	_canopy_dome.scale = Vector3(scale_xz, scale_y, scale_xz)

	# Keep the golden star finial crisp & undistorted atop the rising crown (exact top y ≈ 1.86 at a = 1.0)
	var star_s := lerpf(0.48, 1.0, smoothstep(0.10, 0.82, a))
	_star_finial.position = Vector3(0.0, crown_y + 0.032 * scale_y, 0.0)
	_star_finial.scale = Vector3.ONE * star_s
	_star_finial.rotation = Vector3(0.0, (1.0 - bloom_t) * 0.90, 0.0)

	# Dynamically anchor all 4 suspension cords from back knot (0,0,0) to live dome rib undersides
	var anchor_r := CORD_LOCAL_R * scale_xz
	var anchor_y := crown_y - CORD_LOCAL_DROP * scale_y
	for ci: int in range(_cords.size()):
		var yaw := _panel_yaws[_cord_panel_indices[ci]]
		var target := Vector3(cos(yaw) * anchor_r, anchor_y, -sin(yaw) * anchor_r)
		var cord := _cords[ci]
		var dist := target.length()
		if dist < 0.02:
			cord.visible = false
			continue
		cord.visible = true
		cord.position = target * 0.5
		cord.basis = _basis_y_along(target / dist)
		cord.scale = Vector3(1.0, dist, 1.0)


func _build() -> void:
	_rig_root = Node3D.new()
	_rig_root.name = "ParasolRigRoot"
	add_child(_rig_root)

	var mat_gold := Sculpt.paint(RIB_GOLD, 0.42, 0.24)
	var mat_star := Sculpt.tint(0.30, 0.36, STAR_GOLD)
	var mat_cord := Sculpt.paint(CORD_CREAM, 0.68, 0.24)
	var mat_knot := Sculpt.paint(KNOT_ROSE, 0.64, 0.20)

	# 1. Tiny unobtrusive golden-ribbon back harness knot at exact origin (0, 0, 0)
	_knot_node = Node3D.new()
	_knot_node.name = "BackHarnessKnot"
	_rig_root.add_child(_knot_node)
	_add_sphere(_knot_node, "KnotCenter", 0.086, Vector3.ZERO, Vector3(1.15, 0.76, 1.15), mat_gold)
	for side: int in [-1, 1]:
		_add_sphere(_knot_node, "BowLoop%d" % side, 0.064,
			Vector3(float(side) * 0.090, -0.012, 0.02),
			Vector3(1.22, 0.66, 0.76), mat_knot, Vector3(0.0, 0.0, -float(side) * 0.28))

	# 2. Unified 8-petal scalloped parachute dome (blooms smoothly with zero panel self-clipping)
	_canopy_dome = Node3D.new()
	_canopy_dome.name = "CanopyDome"
	_rig_root.add_child(_canopy_dome)

	_add_sphere(_canopy_dome, "CrownCap", 0.145, Vector3(0.0, 0.012, 0.0), Vector3(1.0, 0.48, 1.0), mat_gold)

	# Alternating sequence with zero adjacent duplicates; front (+Z) showcases Sakura, Sky-Cyan & Cream
	var palette: Array[Color] = [
		PANEL_CREAM, PANEL_SAKURA, PANEL_CYAN, PANEL_CREAM,
		PANEL_SAKURA, PANEL_CYAN, PANEL_CREAM, PANEL_SAKURA,
	]
	var panel_meshes: Dictionary = {}
	for col: Color in [PANEL_CREAM, PANEL_CYAN, PANEL_SAKURA]:
		var mat_panel := Sculpt.tint(0.72, 0.22, col.lerp(PANEL_UNDERSIDE, 0.30))
		panel_meshes[col] = _build_petal_gore_mesh(col, mat_panel)
	var rib_mesh := _build_rib_piping_mesh(mat_gold)
	var tip_bead_mesh := Sculpt.sphere(0.040, 10, 6, mat_gold)

	var sector_rad := TAU / float(PANEL_COUNT)
	for i: int in range(PANEL_COUNT):
		var yaw := (float(i) + 0.5) * sector_rad
		_panel_yaws.append(yaw)

		var sector := Node3D.new()
		sector.name = "PetalSector_%d" % i
		sector.rotation.y = yaw
		_canopy_dome.add_child(sector)

		var gore := MeshInstance3D.new()
		gore.name = "PetalGore"
		gore.mesh = panel_meshes[palette[i]]
		gore.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sector.add_child(gore)

		var rib := MeshInstance3D.new()
		rib.name = "RibPiping"
		rib.mesh = rib_mesh
		rib.rotation.y = sector_rad * 0.5
		rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sector.add_child(rib)

		var bead := MeshInstance3D.new()
		bead.name = "HemPearl"
		bead.mesh = tip_bead_mesh
		var edge_a := sector_rad * 0.5
		bead.position = Vector3(OPEN_RADIUS * cos(edge_a), -(OPEN_CROWN_Y - OPEN_HEM_Y) + 0.012, -OPEN_RADIUS * sin(edge_a))
		bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sector.add_child(bead)

	# 3. Crisp undistorted plump golden 5-pointed star finial (reaches exact top y ≈ 1.86)
	_star_finial = Node3D.new()
	_star_finial.name = "StarFinial"
	_rig_root.add_child(_star_finial)
	var star_mi := MeshInstance3D.new()
	star_mi.name = "GoldenStar"
	star_mi.mesh = _build_plump_star_mesh(0.114, 0.056, 0.044, mat_star)
	star_mi.position = Vector3(0.0, 0.104, 0.0) # 1.61 + 0.032 + 0.104 + 0.114 = 1.860!
	star_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_star_finial.add_child(star_mi)

	# 4. Four delicate suspension cords dynamically spanning back knot (0,0,0) -> hem anchors
	var cord_cyl := CylinderMesh.new()
	cord_cyl.top_radius = 0.019
	cord_cyl.bottom_radius = 0.016
	cord_cyl.height = 1.0
	cord_cyl.radial_segments = 8
	cord_cyl.material = mat_cord
	cord_cyl.get_rid()

	for ci: int in range(_cord_panel_indices.size()):
		var holder := Node3D.new()
		holder.name = "SuspensionCord_%d" % ci
		_rig_root.add_child(holder)

		var mi := MeshInstance3D.new()
		mi.name = "CordMesh"
		mi.mesh = cord_cyl
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
		_cords.append(holder)


static func _eval_gore_point(u: float, v: float, thickness_offset: float) -> Vector3:
	var half_sector := (TAU / float(PANEL_COUNT)) * 0.5
	var ang := v * half_sector
	var center_puff := 1.0 - v * v

	var drop_total := OPEN_CROWN_Y - OPEN_HEM_Y # 0.67
	var scallop_r := OPEN_RADIUS * (0.955 + 0.045 * (1.0 - center_puff * 0.65))
	var r := scallop_r * sin(u * PI * 0.50) * (1.0 + 0.030 * center_puff * sin(u * PI))
	var y := -drop_total * pow(u, 1.62) + 0.050 * center_puff * sin(u * PI)
	y += 0.042 * center_puff * pow(u, 3.0)

	var out_n := Vector3(cos(ang) * 0.62 * u, 1.0 - 0.35 * u * u, -sin(ang) * 0.62 * u).normalized()
	return Vector3(r * cos(ang), y, -r * sin(ang)) + out_n * thickness_offset


func _build_petal_gore_mesh(top_col: Color, mat: StandardMaterial3D) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var nu := 10
	var nv := 8
	var half_thick := 0.020

	var top_grid: Array[Array] = []
	var bot_grid: Array[Array] = []
	var hem_col := top_col.lerp(Color.WHITE, 0.10)
	var bot_col := top_col.lerp(PANEL_UNDERSIDE, 0.52)

	for iu: int in range(nu + 1):
		var u := float(iu) / float(nu)
		var col_t := top_col.lerp(hem_col, smoothstep(0.55, 1.0, u))
		var col_b := bot_col.lerp(PANEL_UNDERSIDE, 0.35 * (1.0 - u))
		var t_row: Array[Dictionary] = []
		var b_row: Array[Dictionary] = []
		for iv: int in range(nv + 1):
			var v := lerpf(-1.0, 1.0, float(iv) / float(nv))
			var th := half_thick * lerpf(0.75, 1.15, u)
			t_row.append({"p": _eval_gore_point(u, v, th), "c": col_t})
			b_row.append({"p": _eval_gore_point(u, v, -th), "c": col_b})
		top_grid.append(t_row)
		bot_grid.append(b_row)

	for iu: int in range(nu):
		for iv: int in range(nv):
			var ta: Dictionary = top_grid[iu][iv]
			var tb: Dictionary = top_grid[iu + 1][iv]
			var tc: Dictionary = top_grid[iu + 1][iv + 1]
			var td: Dictionary = top_grid[iu][iv + 1]
			if iu > 0:
				Sculpt.triangle(st, ta["p"], ta["c"], td["p"], td["c"], tc["p"], tc["c"])
			Sculpt.triangle(st, ta["p"], ta["c"], tc["p"], tc["c"], tb["p"], tb["c"])

			var ba: Dictionary = bot_grid[iu][iv]
			var bb: Dictionary = bot_grid[iu + 1][iv]
			var bc: Dictionary = bot_grid[iu + 1][iv + 1]
			var bd: Dictionary = bot_grid[iu][iv + 1]
			if iu > 0:
				Sculpt.triangle(st, ba["p"], ba["c"], bc["p"], bc["c"], bd["p"], bd["c"])
			Sculpt.triangle(st, ba["p"], ba["c"], bb["p"], bb["c"], bc["p"], bc["c"])

	# Close soft rounded bottom hem lip
	for iv: int in range(nv):
		var t0: Dictionary = top_grid[nu][iv]
		var t1: Dictionary = top_grid[nu][iv + 1]
		var b0: Dictionary = bot_grid[nu][iv]
		var b1: Dictionary = bot_grid[nu][iv + 1]
		Sculpt.triangle(st, t0["p"], t0["c"], t1["p"], t1["c"], b1["p"], b1["c"])
		Sculpt.triangle(st, t0["p"], t0["c"], b1["p"], b1["c"], b0["p"], b0["c"])

	st.index()
	st.generate_normals()
	var mesh := st.commit()
	mesh.get_rid()
	return mesh


func _build_rib_piping_mesh(mat: StandardMaterial3D) -> ArrayMesh:
	var pts := PackedVector3Array()
	var rads := PackedFloat32Array()
	var cols := PackedColorArray()
	var steps := 10
	var drop_total := OPEN_CROWN_Y - OPEN_HEM_Y
	for i: int in range(steps + 1):
		var u := float(i) / float(steps)
		var r := OPEN_RADIUS * sin(u * PI * 0.50)
		var y := -drop_total * pow(u, 1.62) + 0.016
		pts.append(Vector3(r, y, 0.0))
		rads.append(lerpf(0.022, 0.026, u))
		cols.append(RIB_GOLD)
	return Sculpt.tube(pts, rads, cols, 8, mat, false)


func _build_plump_star_mesh(outer_r: float, inner_r: float, half_depth: float, mat: StandardMaterial3D) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var ring: Array[Vector3] = []
	for i: int in range(10):
		var a := PI * 0.5 - float(i) * (TAU / 10.0)
		var r := outer_r if (i % 2 == 0) else inner_r
		ring.append(Vector3(cos(a) * r, sin(a) * r, 0.0))

	var apex_f := Vector3(0.0, 0.0, half_depth)
	var apex_b := Vector3(0.0, 0.0, -half_depth)
	for i: int in range(10):
		var j := (i + 1) % 10
		var c0 := STAR_GOLD if (i % 2 == 0) else STAR_WARM
		var c1 := STAR_GOLD if (j % 2 == 0) else STAR_WARM
		Sculpt.triangle(st, apex_f, STAR_GOLD, ring[i], c0, ring[j], c1)
		Sculpt.triangle(st, apex_b, STAR_WARM, ring[j], c1, ring[i], c0)

	st.index()
	st.generate_normals()
	var mesh := st.commit()
	mesh.get_rid()
	return mesh


static func _basis_y_along(y_dir: Vector3) -> Basis:
	var y_axis := y_dir.normalized()
	var ref := Vector3.RIGHT if absf(y_axis.dot(Vector3.RIGHT)) < 0.95 else Vector3.FORWARD
	var z_axis := ref.cross(y_axis).normalized()
	var x_axis := y_axis.cross(z_axis).normalized()
	return Basis(x_axis, y_axis, z_axis)


static func _add_sphere(parent: Node3D, node_name: String, radius: float,
		pos: Vector3, sc: Vector3, mat: StandardMaterial3D, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = Sculpt.sphere(radius, 12, 8, mat)
	mi.position = pos
	mi.scale = sc
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
