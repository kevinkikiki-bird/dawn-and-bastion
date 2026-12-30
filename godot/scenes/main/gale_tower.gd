extends RefCounted
## The openings follow the taper of the octagonal tower. Each tier shares one
## coloured facade mesh. The two recurved limbs turn independently of the roof.
const OAK := Color("#753330")
const BRONZE := Color("#b95421")
const BRASS := Color("#f69320")
const GOLD := Color("#ffe087")
const LIGHT := Color("#fff5c2")
const NAVY := Color("#153453")
const BLUE := Color("#266fa0")
const TEAL := Color("#37ddcb")
const TIP := Vector3(0.362, 0.047, 0.137)
static var _fronts: Dictionary = {}
static var _bows: Dictionary = {}
static var _flags: Dictionary = {}


static func dress(root: Node3D, tier: int, bottom: float, top: float) -> void:
	if not _fronts.has(tier):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var slope := (bottom - top) * cos(PI / 8.0) / 0.56
		var radius := (bottom + top) * 0.5 * cos(PI / 8.0)
		for i in 4:
			var turn := Basis(Vector3.UP, i * PI * 0.5)
			var face := Transform3D(turn * Basis(Vector3.RIGHT, -atan(slope)),
					turn * Vector3(0, 0.45, radius))
			if i == 2:
				_door(st, face, tier)
			else:
				_window(st, face, tier)
		_fronts[tier] = _build(st)
	var facade := MeshInstance3D.new()
	facade.name = "Lintels"
	facade.mesh = _fronts[tier]
	root.add_child(facade)
	if tier > 1:
		var pennant := MeshInstance3D.new()
		pennant.name = "Pennant"
		pennant.mesh = _pennant(tier)
		root.add_child(pennant)


static func _pennant(tier: int) -> ArrayMesh:
	if _flags.has(tier):
		return _flags[tier]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face := Transform3D(Basis.IDENTITY, Vector3(0.062, 0, 0.273))
	var top := 1.112 if tier == 2 else 1.152
	_bar(st, face, 0, (top + 0.83) * 0.5, 0.017, top - 0.83, -0.009, 0.009, BRONZE)
	_gem(st, face, top - 0.006, 0.015, 0.014, GOLD)
	var left := face.origin + Vector3.UP * (top - 0.022)
	var bottom := left - Vector3.UP * 0.084
	for i in range(1, 9):
		var t := float(i) / 8.0
		var edge := Vector3((0.14 if tier == 2 else 0.18) * t, 0.014 * sin(t * TAU), 0.012 * sin(t * TAU))
		var high := face.origin + Vector3.UP * (top - 0.022) + edge
		var low := high - Vector3.UP * (0.084 - 0.076 * t)
		var tint := LIGHT if i == 2 else Color("#ff554e")
		_quad(st, left, bottom, low, high, tint)
		_quad(st, left, high, low, bottom, tint.darkened(0.1))
		left = high
		bottom = low
	_flags[tier] = _build(st)
	return _flags[tier]


static func _window(st: SurfaceTool, face: Transform3D, tier: int) -> void:
	var trim := OAK if tier == 1 else BRONZE
	_prism(st, face, _arch(0.063, -0.094, 0.060), -0.012, 0.017, trim)
	_prism(st, face, _arch(0.044, -0.079, 0.057), 0.016, 0.019, NAVY)
	_prism(st, face, _arch(0.031, -0.061, 0.053), 0.018, 0.021, GOLD)
	_bar(st, face, 0, 0.023, 0.088, 0.016, 0.018, 0.029, trim)
	_bar(st, face, 0, -0.096, 0.15, 0.026, -0.01, 0.037, BRASS if tier > 1 else OAK)
	if tier > 1:
		_gem(st, face, 0.139, 0.026, 0.036, GOLD)


static func _door(st: SurfaceTool, face: Transform3D, tier: int) -> void:
	_prism(st, face, _arch(0.100, -0.273, -0.035), -0.012, 0.025, OAK)
	_prism(st, face, _arch(0.085, -0.268, -0.035), 0.023, 0.030, BRASS if tier == 1 else GOLD)
	_prism(st, face, _arch(0.072, -0.267, -0.035), 0.028, 0.032, NAVY)
	_bar(st, face, 0, -0.18, 0.124, 0.17, 0.031, 0.036, BLUE)
	_bar(st, face, 0, -0.18, 0.010, 0.17, 0.035, 0.039, NAVY)
	_gem(st, face.translated_local(Vector3(0, 0, 0.035)), -0.047, 0.037, 0.041, TEAL)
	_bar(st, face, 0, -0.263, 0.205, 0.033, -0.007, 0.065, BRONZE)
	for i in tier:
		var offset := 0.064 * (i - (tier - 1) * 0.5)
		var at := face.translated_local(Vector3(offset, 0, 0))
		_gem(st, at, 0.138, 0.032, 0.054, BRONZE)
		_gem(st, at.translated_local(Vector3(0, 0, 0.020)), 0.138, 0.021, 0.038, LIGHT)


static func _gem(st: SurfaceTool, face: Transform3D, y: float, w: float, h: float, tint: Color) -> void:
	_prism(st, face, [Vector2(-w, y), Vector2(0, y - h), Vector2(w, y), Vector2(0, y + h)], -0.003, 0.023, tint)


static func _bar(st: SurfaceTool, face: Transform3D, x: float, y: float,
		w: float, h: float, base: float, end: float, tint: Color) -> void:
	var p := Vector2(x - w * 0.5, y - h * 0.5)
	_prism(st, face, [p, p + Vector2(w, 0), p + Vector2(w, h), p + Vector2(0, h)], base, end, tint)


static func _arch(radius: float, bottom: float, spring: float) -> PackedVector2Array:
	var points := PackedVector2Array([Vector2(-radius, bottom), Vector2(radius, bottom)])
	for i in 9:
		points.append(Vector2(0, spring) + Vector2.from_angle(i * PI / 8.0) * radius)
	return points


static func _prism(st: SurfaceTool, frame: Transform3D, shape: PackedVector2Array,
		base: float, end: float, tint: Color) -> void:
	var origin := frame * Vector3(shape[0].x, shape[0].y, end)
	for i in shape.size():
		var p := shape[i]
		var q := shape[(i + 1) % shape.size()]
		var a := frame * Vector3(p.x, p.y, end)
		var b := frame * Vector3(q.x, q.y, end)
		var shift := frame.basis.z * (base - end)
		if i > 0 and i < shape.size() - 1:
			_tri(st, origin, a, b, tint)
		_quad(st, a, a + shift, b + shift, b, tint.darkened(0.18))


static func limb(side: float) -> ArrayMesh:
	if _bows.has(side):
		return _bows[side]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := PackedVector3Array()
	# A raised ridge, cool lacquer, dark back and a gilt edge make the
	# silhouette readable against either a sunlit roof or the night sky.
	var band: Array[Color] = [LIGHT, BRASS, NAVY, BLUE, TEAL, GOLD]
	for i in 15:
		var t := i / 14.0
		var path := Vector3.ZERO.bezier_interpolate(Vector3(0.16, 0.01, -0.10),
				Vector3(0.265, 0.101, 0.155), TIP, t)
		path.x *= side
		var h := 0.035 - 0.020 * t + 0.020 * sin(PI * t)
		var d := 0.034 - 0.019 * t
		var ring := PackedVector3Array()
		for p: Vector2 in [Vector2(0.73, -1), Vector2(-0.84, -1), Vector2(-1, 0),
				Vector2(-0.60, 1), Vector2(0.35, 1), Vector2(1, -0.1)]:
			ring.append(path + Vector3(0, p.x * h, p.y * d))
		if i > 0:
			for j in ring.size():
				var k := (j + 1) % ring.size()
				var tint := band[j] if i > 2 and i < 13 else BRASS
				if side < 0:
					_quad(st, last[j], last[k], ring[k], ring[j], tint)
				else:
					_quad(st, last[j], ring[j], ring[k], last[k], tint)
		last = ring
	for i in range(1, last.size() - 1):
		_tri(st, last[0], last[i] if side < 0 else last[i + 1], last[i + 1] if side < 0 else last[i], GOLD)
	_bows[side] = _build(st)
	return _bows[side]


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_tri(st, a, b, c, tint)
	_tri(st, a, c, d, tint)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	st.set_normal((b - a).cross(c - a).normalized())
	st.set_color(tint)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)


static func _build(st: SurfaceTool) -> ArrayMesh:
	st.index()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.52
	st.set_material(material)
	return st.commit()
