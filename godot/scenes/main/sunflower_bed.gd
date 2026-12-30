extends Node3D
## Stems are rooted at soil height. Petals, kernel rows and leaves are
## baked into one mesh per swaying plant rather than one draw per seed.
const Plant = preload("res://scenes/main/painted_cluster.gd")
const SOIL := 0.108
const REAP_SECONDS := 0.76
static var _flower: ArrayMesh
static var _wheat: ArrayMesh
static var _pollen: SphereMesh

var _plants: Array[MeshInstance3D] = []
var _scales: Array[Vector3] = []
var _grains: Array[MeshInstance3D] = []
var _wind := 0.0
var _reap := 1.0


static func _sunflower() -> ArrayMesh:
	var plant := Plant.new()
	var head := Vector3.UP * 0.265
	plant.leaf(Vector3.ZERO, head, 0.017, Color("#47954b"))
	for side: float in [-1.0, 1.0]:
		var branch := Vector3.UP * (0.081 + side * 0.027)
		plant.leaf(branch, branch + Vector3(0.099 * side, 0.071, 0.023), 0.036, Color("#8cce48"))
	var tilt := Basis(Vector3.RIGHT, 0.52)
	for i in 9:
		var radial := tilt * Basis(Vector3.UP, TAU * i / 9.0)
		var shade := Color("#ffac26") if i % 2 else Color("#ffd537")
		plant.bud(head + radial.z * 0.081, Vector3(0.035, 0.027, 0.056), shade, radial)
	plant.bud(head, Vector3(0.077, 0.035, 0.077), Color("#ee8421"), tilt)
	plant.bud(head + tilt.y * 0.020, Vector3(0.063, 0.031, 0.063), Color("#73351b"), tilt)
	for i in 6:
		var radial := tilt * Basis(Vector3.UP, TAU * i / 6.0)
		plant.bud(head + radial.z * 0.036 + tilt.y * 0.044, Vector3.ONE * 0.009, Color("#ffbc38"))
	return plant.bake()


static func _ears() -> ArrayMesh:
	var plant := Plant.new()
	for i in 3:
		var root := Vector3(0.023 * (i - 1), 0.0, 0.016 if i == 1 else -0.016)
		var end := root + Vector3(root.x * 1.5, 0.206 if i == 1 else 0.161 + i * 0.012, root.z)
		plant.leaf(root, end, 0.013, Color("#ca912a"))
		plant.leaf(root, root + Vector3(root.x * 2.4, 0.113, -0.036), 0.026, Color("#99bb3f"))
		for j in 4:
			var tip := end + Vector3(0.016 * (1 if j % 2 else -1), 0.024 * j - 0.047, 0)
			var seed := Color("#ffc137") if (i + j) % 2 else Color("#ffdf6e")
			plant.leaf(tip, tip + Vector3(-tip.x * 0.28, 0.054, -0.004), 0.023, seed)
	return plant.bake()


func plant(level: int) -> void:
	if _flower == null:
		_flower = _sunflower()
		_wheat = _ears()
		_pollen = SphereMesh.new()
		_pollen.radius = 0.025
		_pollen.height = 0.072
		_pollen.radial_segments = 6
		_pollen.rings = 3
		var gold := StandardMaterial3D.new()
		gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gold.albedo_color = Color("#ffe580")
		_pollen.material = gold
		_pollen.get_rid()
	# Keep the barn, water pail and windmill corners free.
	_root(_flower, 0.122, 0.125, 0.67, 1.0)
	_root(_flower, -0.141, -0.127, -2.38, 0.82 if level == 1 else 0.90)
	if level >= 2:
		_root(_flower, -0.142, 0.139, -0.79, 0.80)
	if level == 3:
		_root(_flower, 0.135, -0.130, 2.41, 0.89)
	for i in 5:
		var dir := Vector2.from_angle(PI * 0.50 * i) * (0.16 if i < 4 else 0.0)
		_root(_wheat, dir.x, dir.y, -PI * 0.5 * i + 0.38, 0.66 + i * 0.038 + level * 0.052)
	for i in 5:
		var grain := MeshInstance3D.new()
		grain.mesh = _pollen
		grain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grain.hide()
		add_child(grain)
		_grains.append(grain)


func _root(mesh: Mesh, x: float, z: float, angle: float, factor: float) -> void:
	var stalk := MeshInstance3D.new()
	stalk.mesh = mesh
	stalk.position = Vector3(x, SOIL, z)
	stalk.rotation.y = angle
	stalk.scale = Vector3.ONE * factor
	add_child(stalk)
	_plants.append(stalk)
	_scales.append(stalk.scale)


func harvest() -> void:
	_reap = 0.0


func _process(delta: float) -> void:
	_wind = fposmod(_wind + delta * 1.86, TAU)
	var before := _reap
	_reap = minf(1.0, _reap + delta / REAP_SECONDS)
	for i in _plants.size():
		var stalk := _plants[i]
		var t := clampf(_reap * 1.55 - i * 0.043, 0.0, 1.0)
		var bend := sin(t * TAU) * sin(t * PI)
		stalk.rotation.z = sin(_wind + 1.37 * i) * 0.058 + 0.205 * bend
		stalk.scale.y = _scales[i].y * (1.0 - 0.24 * bend)
	if before >= 1.0:
		return
	for i in _grains.size():
		var t := clampf((_reap - 0.06 * i) / 0.75, 0.0, 1.0)
		var grain := _grains[i]
		grain.visible = t > 0 and t < 1
		if grain.visible:
			var radius := 0.13 + 0.14 * t
			var a := TAU * i / _grains.size() + t
			grain.position = Vector3(cos(a) * radius, 0.34 + 0.72 * t - 0.26 * t * t, sin(a) * radius)
			grain.scale = Vector3.ONE * maxf(0.01, sin(PI * t))
			grain.rotation.z = sin(3.0 * a) * 0.78
