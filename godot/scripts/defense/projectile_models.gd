extends Node3D
## Render only. Slots are indexed by the current volley and never keep enemy
## or projectile references. A retired target cannot leave a model behind.
const Trial = preload("res://scripts/defense/defense_trial.gd")
const TRAIL = preload("res://scenes/main/shell_trail.gdshader")
const TAIL_STEPS := 8

var trial: Trial
var _arrows: Array[MeshInstance3D] = []
var _shells: Array[MeshInstance3D] = []
var _flames: Array[MeshInstance3D] = []
var _arrow_mesh: Mesh
var _shot_mesh: Mesh
var _strip: PlaneMesh
var _path := PackedVector3Array()


func _process(_delta: float) -> void:
	if trial.arrows.size() > _arrows.size() or trial.shells.size() > _shells.size():
		_grow()
	var burning := 0
	for i in _arrows.size():
		var shaft := _arrows[i]
		shaft.visible = i < trial.arrows.size()
		if not shaft.visible:
			continue
		var arrow := trial.arrows[i]
		var tip := arrow.sample(arrow.elapsed)
		var tail := arrow.sample(arrow.elapsed - 0.012)
		var dir := tip - tail
		if dir.is_zero_approx():
			dir = arrow.sample(0.012) - tip
		var aim := Basis(Quaternion(Vector3.UP, dir.normalized())) if not dir.is_zero_approx() else Basis.IDENTITY
		# Draw the shaft out through the bow instead of poking out behind it.
		var length_factor := clampf(tip.distance_to(arrow.start) / 0.52, 0.08, 1.0)
		shaft.transform = Transform3D(aim * Basis.from_scale(Vector3(1.0, length_factor, 1.0)), tip)
		if arrow.scorch > 0:
			if burning == _flames.size():
				var trail := _ribbon(self)
				trail.scale = Vector3.ONE * 0.65
				_flames.append(trail)
			# The lit section starts at the lamp. A screen-space glow would
			# bleed through the upper deck and disappear during a turn.
			var flame := _flames[burning]
			flame.show()
			flame.position = tip
			var span := minf(0.092, arrow.elapsed - arrow.ignition_time)
			for j in TAIL_STEPS + 1:
				_path[j] = (arrow.sample(arrow.elapsed - span * j / TAIL_STEPS) - tip) / flame.scale.x
			(flame.material_override as ShaderMaterial).set_shader_parameter("path", _path)
			burning += 1
	for i in range(burning, _flames.size()):
		_flames[i].hide()
	for i in _shells.size():
		var ball := _shells[i]
		ball.visible = i < trial.shells.size()
		if not ball.visible:
			continue
		var shell := trial.shells[i]
		ball.position = shell.sample(shell.elapsed)
		var tail := ball.get_child(0) as MeshInstance3D
		var span := minf(0.145, shell.elapsed)
		for j in TAIL_STEPS + 1:
			_path[j] = shell.sample(shell.elapsed - span * j / TAIL_STEPS) - ball.position
		(tail.material_override as ShaderMaterial).set_shader_parameter("path", _path)


func _grow() -> void:
	if trial.arrows.size() > _arrows.size() and _arrow_mesh == null:
		_arrow_mesh = _make_arrow()
	while _arrows.size() < trial.arrows.size():
		_arrows.append(_part(self, _arrow_mesh))
	if trial.shells.size() > _shells.size() and _shot_mesh == null:
		var fire := SphereMesh.new()
		fire.radius = 0.117
		fire.height = 2.0 * fire.radius
		fire.radial_segments = 14
		fire.rings = 7
		var heat := ShaderMaterial.new()
		heat.shader = preload("res://scenes/main/molten_core.gdshader")
		fire.material = heat
		fire.get_rid()
		_shot_mesh = fire
	while _shells.size() < trial.shells.size():
		var ball := _part(self, _shot_mesh)
		_ribbon(ball)
		_shells.append(ball)


func _ribbon(parent: Node3D) -> MeshInstance3D:
	if _strip == null:
		_path.resize(TAIL_STEPS + 1)
		_strip = PlaneMesh.new()
		_strip.subdivide_depth = TAIL_STEPS - 1
		_strip.get_rid()
	var ribbon := _part(parent, _strip)
	var fire := ShaderMaterial.new()
	fire.shader = TRAIL
	# Draw after transparent water without bypassing solid roofs.
	fire.render_priority = 3
	ribbon.material_override = fire
	ribbon.extra_cull_margin = 2.0
	return ribbon


static func _part(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


static func _make_arrow() -> Mesh:
	# Four faces along +Y. The bright tip, brass shaft and flared teal
	# fletching stay distinct even when the entire arrow is only 25 px long.
	var section: Array[Vector2] = [
		Vector2(0.0, 0.023), Vector2(0.092, -0.143), Vector2(0.027, -0.11),
		Vector2(0.027, -0.39), Vector2(0.075, -0.498), Vector2(0.0, -0.455)]
	var palette: Array[Color] = [Color("#fff9c9"), Color("#ce6828"), Color("#ffbf3b"),
		Color("#49ffe1"), Color("#0e6e79")]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in palette.size():
		for side in 4:
			var a := Vector3.RIGHT.rotated(Vector3.UP, PI * 0.5 * side)
			var b := a.rotated(Vector3.UP, PI * 0.5)
			var k := 0.78 if side % 2 else 1.0
			var p := section[i]
			var q := section[i + 1]
			var points := [Vector3.UP * p.y + a * p.x, Vector3.UP * p.y + b * p.x,
					Vector3.UP * q.y + a * q.x, Vector3.UP * q.y + b * q.x]
			for j: int in [0, 2, 1, 1, 2, 3]:
				tool.set_color(palette[i] * Color(k, k, k))
				tool.add_vertex(points[j])
	var enamel := StandardMaterial3D.new()
	enamel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	enamel.cull_mode = BaseMaterial3D.CULL_DISABLED
	enamel.vertex_color_use_as_albedo = true
	enamel.vertex_color_is_srgb = true
	tool.set_material(enamel)
	return tool.commit()
