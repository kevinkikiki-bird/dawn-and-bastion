extends Node3D
## The large bubble grows from the snout and carries the piglet. Tiny pearls
## stay behind at the pop point instead of following it back down.
const FILM = preload("res://scenes/main/piglet_bubble.gdshader")
const Flight = preload("res://scripts/defense/pig_flight.gd")
const POP := Flight.POP
var _large := MeshInstance3D.new()
var _tiny: Array[MeshInstance3D] = []


func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = FILM
	mat.render_priority = 2
	_large.mesh = _sphere(mat, 64)
	_large.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_large)
	var pearl := _sphere(mat, 20)
	for i in 11:
		var node := MeshInstance3D.new()
		node.mesh = pearl
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_tiny.append(node)


func _sphere(material: Material, segments: int) -> SphereMesh:
	var shp := SphereMesh.new()
	shp.radius = 1
	shp.height = 2
	shp.radial_segments = segments
	shp.rings = segments / 2
	shp.material = material
	shp.get_rid()
	return shp


func float_along(t: float, landed: float, center: Vector3, nose: Vector3, burst: Vector3, screen: Basis) -> void:
	var follow_up := smoothstep(0.55, 1.25, landed)
	var rise := smoothstep(0.92, 1.98, landed)
	_large.visible = (t > 0.045 and t < POP) or (landed > 0.55 and landed < 1.98)
	if _large.visible:
		var s := smoothstep(0.045, 0.27, t)
		var r := s * (1.82 + 0.054 * sin(37 * t))
		var at := nose.lerp(center, s)
		if landed > 0:
			r = 0.49 * follow_up * (1 - smoothstep(1.86, 1.98, landed))
			at = nose + screen * Vector3(0.32 * follow_up - 2.02 * rise, 0.18 * follow_up + 1.87 * rise, 0.12)
		_large.position = at
		_large.scale = Vector3.ONE * maxf(0.003, r)

	for i in _tiny.size():
		var particle := _tiny[i]
		var local := (t - POP) / (0.17 + 0.035 * (i % 3))
		particle.visible = local >= 0.0 and local < 1.0
		if particle.visible:
			var angle := TAU * i / _tiny.size()
			var spoke := Vector3(cos(angle), sin(angle), 0)
			particle.position = burst + screen * (spoke * (1.60 + local * 1.82) + Vector3.UP * local * 0.79)
			particle.scale = Vector3.ONE * maxf(0.002, (0.13 + i % 4 * 0.075) * (1.0 - local * local))
