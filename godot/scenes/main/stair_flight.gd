extends RefCounted
## One continuous stone stringer under the steps. All dimensions are in the
## horizontal plane, measured between the centres of the two flat landings.
const Stairs = preload("res://scenes/main/campaign_mirage_stairs.gd")
const JADE_SETBACK := 0.5
const LINK_SETBACK := 0.34
const LINK_STEPS := 9
const LINK_WIDTH := 0.86

var stone: StandardMaterial3D
var edge: StandardMaterial3D
var trim: StandardMaterial3D
var treads: Array[StandardMaterial3D]


func _init(base: StandardMaterial3D, side: StandardMaterial3D, rim: StandardMaterial3D,
		light: StandardMaterial3D, shade: StandardMaterial3D) -> void:
	stone = base
	edge = side
	trim = rim
	treads = [light, shade]


static func jade_steps(a: Vector3, b: Vector3) -> int:
	if a.x != b.x and a.z != b.z:
		return LINK_STEPS
	var height := absf(b.y - a.y)
	if height < 0.1:
		return 0
	# N treads have N+1 risers between square platforms. Keep the last
	# riser the same height as the first and never taller than 12 cm.
	return maxi(4, ceili(height / 0.12 - 0.0001) - 1)


static func jade_height(a: Vector3, b: Vector3, t: float) -> float:
	var count := jade_steps(a, b)
	var length := Vector2(b.x - a.x, b.z - a.z).length()
	var setback := LINK_SETBACK if a.x != b.x and a.z != b.z else JADE_SETBACK
	if count == 0 or length <= setback * 2.0:
		return lerpf(a.y, b.y, t)
	var u := (length * t - setback) / (length - setback * 2.0) * count
	# Only blend at the leading and trailing edges. The feet come to rest
	# on a real flat tread, including on the way down the east side.
	var joint := clampf(roundf(u), 0.0, count)
	var rise := joint + smoothstep(-0.32, 0.32, u - joint)
	return lerpf(a.y, b.y, rise / (count + 1.0))


func build(parent: Node3D, tag: String, a: Vector3, b: Vector3, count: int,
		width: float, setback: float, half_risers: bool = false) -> void:
	var run := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var length := run.length() - setback * 2.0
	var dy := b.y - a.y
	var root := Node3D.new()
	root.name = tag + "Stair"
	root.position = a + run.normalized() * setback
	root.rotation.y = atan2(run.x, run.z)
	parent.add_child(root)

	var depth := length / count
	var rise := dy / (count if half_risers else count + 1)
	var rim := 0.068
	var inset := width - 2.0 * rim
	var thick := 0.38 if half_risers else 0.43
	# Flat end cuts meet the vertical landing faces without rotated box
	# corners poking out. The underside has one uninterrupted silhouette.
	_band(root, "Vault", 0.0, length, dy, inset + 0.026, -thick, -0.154, stone)
	for sign_x: int in [-1, 1]:
		var x := sign_x * (width - rim) * 0.5
		var side := "East" if sign_x > 0 else "West"
		_band(root, side + "Fascia", x, length, dy, rim, -thick + 0.041, 0.036, edge)
		_band(root, side + "Coping", x, length, dy, rim + 0.012, 0.036, 0.072, trim)
		_band(root, side + "Foot", x, length, dy, rim + 0.008, -thick, -thick + 0.041, stone)

	# The stepped section sits wholly inside the two side cheeks. Its
	# underside must overlap the vault even at the higher end of each tread.
	var top := _tread(inset, depth, -signf(dy), treads[0])
	var alt := _tread(inset, depth, -signf(dy), treads[1])
	var riser := _box(Vector3(inset + 0.006, 0.256, depth), stone)
	for i: int in range(count):
		var y := (i + (0.5 if half_risers else 1.0)) * rise
		var z := (i + 0.5) * depth
		_place(root, "Riser_%d" % i, riser, Vector3(0, y - 0.158, z))
		_place(root, "%sTread_%d" % [tag, i], top if i % 2 == 0 else alt, Vector3(0, y - 0.016, z))


func _tread(inset: float, depth: float, front: float, material: Material) -> ArrayMesh:
	# A flush coloured nosing marks the edge even from behind. Combine
	# both stones so the origin stays exactly at the centre of the stride.
	var lip := minf(0.05, depth * 0.175)
	var slab := _box(Vector3(inset - 0.008, 0.032, depth - lip), material)
	var rim := _box(Vector3(inset - 0.008, 0.032, lip), edge)
	var mesh := ArrayMesh.new()
	for part: BoxMesh in [slab, rim]:
		var z := (depth - lip if part == rim else -lip) * front * 0.5
		var tool := SurfaceTool.new()
		tool.append_from(part, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0, z)))
		tool.set_material(part.material)
		tool.commit(mesh)
	return mesh


static func _box(size: Vector3, material: Material) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	mesh.get_rid()
	return mesh


static func _place(root: Node3D, tag: String, mesh: Mesh, at: Vector3) -> void:
	var part := MeshInstance3D.new()
	part.name = tag
	part.mesh = mesh
	part.position = at
	root.add_child(part)


static func _band(root: Node3D, tag: String, x: float, length: float, dy: float,
		width: float, low: float, high: float, material: StandardMaterial3D) -> void:
	var section := PackedVector2Array([Vector2(0, low), Vector2(length, dy + low),
		Vector2(length, dy + high), Vector2(0, high)])
	Stairs.add_zy_prism(root, tag, section, x - width * 0.5, x + width * 0.5, material)
