extends RefCounted
## Toy cannon, candy-striped float and the little moving pieces of the splash.
## Static shapes can travel with the playlist. Each wake has its own alpha.
const BLUE := Color("#206080")
const DEEP := Color("#133451")
const BRASS := Color("#ffb341")
const LEMON := Color("#ffe581")
const CREAM := Color("#fff3cd")
const ROSE := Color("#f55076")
const PEACH := Color("#ffad90")
const FOAM := Color("#d6fffa")
const WATER := Color("#41dbf9")
const MOUTH := 1.32
var _float_mesh: ArrayMesh
var _balls: Dictionary = {}
var _paints: Dictionary = {}


func _paint(color: Color) -> StandardMaterial3D:
	if not _paints.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.44
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 0.58 if color in [LEMON, WATER, FOAM] else 0.32
		_paints[color] = mat
	return _paints[color]


func piece(parent: Node3D, mesh: Mesh, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func ball(parent: Node3D, tone: Color, at: Vector3 = Vector3.ZERO, size: Vector3 = Vector3.ONE) -> MeshInstance3D:
	if not _balls.has(tone):
		var sphere := SphereMesh.new()
		sphere.radius = 1
		sphere.height = 2
		var drop := tone == WATER or tone == FOAM or tone == CREAM
		sphere.radial_segments = 12 if drop else 20
		sphere.rings = 6 if drop else 10
		sphere.material = _paint(tone)
		_balls[tone] = sphere
	var node := piece(parent, _balls[tone], at)
	node.scale = size
	return node


func _disc(parent: Node3D, y: float, lo: float, hi: float, height: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = hi
	mesh.bottom_radius = lo
	mesh.height = height
	mesh.radial_segments = 36
	mesh.material = _paint(color)
	return piece(parent, mesh, Vector3.UP * y)


func ring(parent: Node3D, y: float, radius: float, tube: float, color: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - tube
	mesh.outer_radius = radius + tube
	mesh.rings = 48
	mesh.ring_segments = 12
	mesh.material = _paint(color)
	return piece(parent, mesh, Vector3.UP * y)


## Tapered foam arcs sit above the transparent ocean. Animate their material
## alpha directly, as instance transparency depends on the renderer.
func ripple(parent: Node3D) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = FOAM
	mat.render_priority = 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	for k in 6:
		var begin := k * TAU / 6.0
		var span := (0.54 + 0.18 * (k % 3))
		for j in 12:
			var a := _wake_point(begin, span, j, -1)
			var b := _wake_point(begin, span, j, 1)
			var c := _wake_point(begin, span, j + 1, -1)
			var d := _wake_point(begin, span, j + 1, 1)
			for pt: Vector3 in [a, b, c, b, d, c]:
				st.add_vertex(pt)
	return piece(parent, st.commit())


func _wake_point(begin: float, span: float, step: int, side: int) -> Vector3:
	var t := step / 12.0
	var theta := begin + span * t
	return Vector3(cos(theta), 0, sin(theta)) * (1.0 + side * sin(t * PI) * 0.022)


func build_cannon(hull: Node3D, barrel: Node3D) -> void:
	# The rounded hull stays afloat as the hinged muzzle compresses.
	ring(hull, 0.17, 0.73, 0.27, BLUE)
	_disc(hull, 0.26, 0.86, 0.78, 0.29, DEEP)
	ring(hull, 0.355, 0.83, 0.058, BRASS)
	_disc(hull, 0.45, 0.76, 0.58, 0.19, ROSE)
	ball(hull, BLUE, Vector3(0, 0.62, 0), Vector3(0.69, 0.48, 0.55))
	for z: float in [-0.54, 0.54]:
		var plate := _disc(hull, 0.75, 0.39, 0.39, 0.20, BRASS)
		plate.position.z = z
		plate.rotation.x = PI * 0.5
		ball(hull, ROSE, Vector3(0, 0.75, z * 1.15), Vector3(0.325, 0.325, 0.105))
	# A snout-shaped wind-up key on the near side.
	ball(hull, PEACH, Vector3(0, 0.78, 0.73), Vector3(0.26, 0.19, 0.103))
	for side: float in [-1, 1]:
		ball(hull, DEEP, Vector3(side * 0.095, 0.785, 0.824), Vector3(0.042, 0.072, 0.021))
	_disc(barrel, 0.53, 0.47, 0.56, 1.07, BLUE)
	ring(barrel, 0.47, 0.48, 0.055, DEEP)
	_disc(barrel, 0.725, 0.531, 0.55, 0.19, ROSE)
	ring(barrel, 0.625, 0.525, 0.028, BRASS)
	ring(barrel, 0.825, 0.541, 0.028, BRASS)
	_disc(barrel, 1.12, 0.55, 0.683, 0.27, BRASS)
	ring(barrel, 1.10, 0.60, 0.052, BRASS)
	_disc(barrel, 1.267, 0.60, 0.58, 0.056, DEEP)
	ring(barrel, MOUTH, 0.617, 0.092, LEMON)


## A smooth circular tube. Stripes share the exact boundary positions and
## normals of their neighbours, with no second surface to flicker or stick out.
func build_float(raft: Node3D) -> void:
	if not _float_mesh:
		_float_mesh = _striped_tube()
	piece(raft, _float_mesh)
	ring(raft, -0.035, 1.251, 0.024, LEMON)
	for side: float in [-1, 1]:
		ball(raft, BRASS, Vector3(0.63 * side, 0.055, 1.065), Vector3(0.097, 0.096, 0.086))


func _striped_tube() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	const AROUND := 80
	const SIDES := 18
	for stripe: bool in [false, true]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(_paint(CREAM if stripe else ROSE))
		var first := 0
		for quarter in 4:
			var start := quarter * (AROUND / 4) + (0 if stripe else 6)
			var count := 6 if stripe else AROUND / 4 - 6
			for step in count + 1:
				var angle := TAU * (start + step) / AROUND
				for j in SIDES:
					_float_vertex(st, angle, TAU * j / SIDES)
					if step == count:
						continue
					var a := first + step * SIDES + j
					var b := first + step * SIDES + (j + 1) % SIDES
					st.add_index(a)
					st.add_index(a + SIDES)
					st.add_index(b + SIDES)
					st.add_index(a)
					st.add_index(b + SIDES)
					st.add_index(b)
			first += (count + 1) * SIDES
		st.commit(mesh)
	return mesh


func _float_vertex(st: SurfaceTool, angle: float, arc: float) -> void:
	var spoke := Vector3(cos(angle), 0, sin(angle))
	var normal := spoke * cos(arc) + Vector3.UP * sin(arc)
	st.set_normal(normal)
	st.add_vertex(spoke * 0.98 + normal * 0.28)


## Small, convex-faced decals in the camera plane. Each outline is triangulated
## from an interior point so the heart's notch stays crisp at small sizes.
func token(color: Color, heart: bool = false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_paint(color))
	var count := 48 if heart else 8
	for i in count:
		var a := _outline(i, count, heart)
		var b := _outline(i + 1, count, heart)
		st.set_normal(a.normalized() * 0.6 + Vector3.BACK * 0.8)
		st.add_vertex(a)
		st.set_normal(b.normalized() * 0.6 + Vector3.BACK * 0.8)
		st.add_vertex(b)
		st.set_normal(Vector3.BACK)
		st.add_vertex(Vector3(0, 0, 0.34))
	st.index()
	return st.commit()


func _outline(i: int, count: int, heart: bool) -> Vector3:
	var a := TAU * i / count
	if heart:
		var s := sin(a)
		var y := (13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) / 16.0
		return Vector3(s * s * s, y + 0.12, 0)
	return Vector3(sin(a), cos(a), 0) * (1.0 if i % 2 == 0 else 0.33)
