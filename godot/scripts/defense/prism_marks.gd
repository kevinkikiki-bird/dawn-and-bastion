extends RefCounted
## The luminous floor strip is the aiming footprint. The shot itself leaves
## the lens at muzzle height and refracts up or down to each struck traveler.
const Trial = preload("res://scripts/defense/defense_trial.gd")
const Light = preload("res://scripts/defense/prism_light.gd")
const LIGHT := Color("#ffda71")
const PEARL := Color("#fffbed")
const COOL := Color("#75fff3")
const INK := Color("#102947")
const FADE := 0.24

var flashes: Array[Dictionary] = []
var sparks: Array[Dictionary] = []


func cast(start: Vector3, span: Vector3, targets: PackedVector3Array) -> void:
	flashes.append({"start": start, "span": span, "targets": targets, "age": 0.0})


func spark(at: Vector3) -> void:
	sparks.append({"at": at, "age": 0.0})


func tick(dt: float) -> void:
	for i in range(sparks.size() - 1, -1, -1):
		sparks[i].age += dt
		if sparks[i].age >= 0.42:
			sparks.remove_at(i)
	for i in range(flashes.size() - 1, -1, -1):
		flashes[i].age += dt
		if flashes[i].age >= FADE:
			flashes.remove_at(i)


# The gameplay footprint is never shortened. Stop the decorative
# continuation where it would shine behind the tabs or bottom controls.
static func _limit(base: Vector2, end: Vector2, height: float) -> float:
	if end.y < 99.0 and end.y < base.y:
		return clampf((base.y - 99.0) / (base.y - end.y), 0.0, 1.0)
	if end.y > height - 107.0 and end.y > base.y:
		return clampf((height - 107.0 - base.y) / (end.y - base.y), 0.0, 1.0)
	return 1.0


func preview(canvas: Control, camera: OrthoOrbitCamera, origin: Vector3, gun: Trial.Gun) -> void:
	var axis := Light.axis(camera.get_committed_quadrant())
	var side := axis.cross(Vector3.UP) * gun.half_width
	var point := origin + Vector3.UP * 0.045
	for signum: float in [-1.0, 1.0]:
		var span: Vector3 = axis * signum * gun.radius
		var a := camera.project_world_to_screen(point + side)
		var b := camera.project_world_to_screen(point - side)
		var c := camera.project_world_to_screen(point + span - side)
		var d := camera.project_world_to_screen(point + span + side)
		var amount := minf(_limit(a, d, canvas.size.y), _limit(b, c, canvas.size.y))
		if amount < 0.01:
			continue
		c = b.lerp(c, amount)
		d = a.lerp(d, amount)
		var strip := PackedVector2Array([a, b, c, d])
		var base := Color(LIGHT, 0.185)
		var end := base if amount == 1.0 else Color(LIGHT, 0.0)
		canvas.draw_polygon(strip, PackedColorArray([base, base, end, end]))
		for edge in [[a, d], [b, c]]:
			canvas.draw_dashed_line(edge[0], edge[1], Color(INK, 0.6), 3.6, 7.5)
			canvas.draw_dashed_line(edge[0], edge[1], Color(LIGHT, 0.96), 1.8, 7.5)
		if amount < 1.0:
			continue
		var tip := (c + d) * 0.5
		var dir := (d - a).normalized()
		var bar := dir.orthogonal() * 5.0
		canvas.draw_line(c, d, Color(LIGHT, 0.7), 2.0, true)
		canvas.draw_colored_polygon([tip + dir * 5, tip - dir * 4 + bar, tip - dir * 4 - bar], PEARL)


func draw_casts(canvas: Control, camera: OrthoOrbitCamera) -> void:
	for flare in sparks:
		var spot := camera.project_world_to_screen(flare.at)
		var u := float(flare.age) / 0.42
		for i in 4:
			var ray := Vector2.from_angle((i + 0.5) * PI * 0.5)
			var vertex := spot + ray * (7.0 + 26.0 * u)
			var cross_bar := ray.orthogonal() * 3.8 * (1.0 - u)
			canvas.draw_colored_polygon([vertex - ray * 7.0, vertex + cross_bar,
					vertex + ray * 10.0, vertex - cross_bar], Color(COOL, 1.0 - u))
		canvas.draw_arc(spot, 5.0 + 18.0 * u, 0, TAU, 32, Color(PEARL, 1.0 - u), 2.1, true)
	for beam in flashes:
		var intensity := 1.0 - float(beam.age) / FADE
		var start: Vector3 = beam.start
		var span: Vector3 = beam.span
		var axis := span.normalized()
		var a := camera.project_world_to_screen(start - span)
		var b := camera.project_world_to_screen(start + span)
		var center := camera.project_world_to_screen(start)
		a = center.lerp(a, _limit(center, a, canvas.size.y))
		b = center.lerp(b, _limit(center, b, canvas.size.y))
		if a.distance_squared_to(b) > 1.0:
			var line := PackedVector2Array([a, a.lerp(b, 0.14), a.lerp(b, 0.86), b])
			_streak(canvas, line, Color(COOL, intensity * 0.22), 13.0 * intensity)
			_streak(canvas, line, Color(LIGHT, intensity * 0.86), 5.0 * intensity)
			_streak(canvas, line, Color(PEARL, intensity), 2.1)
		for point: Vector3 in beam.targets:
			var along := start + axis * axis.dot(point - start)
			var end := camera.project_world_to_screen(point)
			canvas.draw_line(camera.project_world_to_screen(along), end, Color(PEARL, intensity), 1.7, true)
			canvas.draw_arc(end, 16.0 - intensity * 12.0, 0, TAU, 22, Color(LIGHT, intensity), 2, true)


func _streak(canvas: Control, line: PackedVector2Array, color: Color, width: float) -> void:
	var clear := Color(color, 0.0)
	canvas.draw_polyline_colors(line, PackedColorArray([clear, color, color, clear]), maxf(width, 0.2), true)


func status(canvas: Control, pos: Vector2, enemy: Trial.Enemy, width: float) -> void:
	var p := pos + Vector2.RIGHT * (width + 8.0)
	if enemy.exposure > 0.0:
		canvas.draw_circle(p, 6, INK, true, -1, true)
		canvas.draw_arc(p, 5.5, -PI * 0.5, -PI * 0.5 + TAU * minf(1, enemy.exposure / maxf(enemy.exposure_span, Light.LIT_SECONDS)), 18, LIGHT, 1.8, true)
		canvas.draw_colored_polygon([p + Vector2.UP * 4, p + Vector2.RIGHT * 2.6, p + Vector2.DOWN * 4, p + Vector2.LEFT * 2.6], PEARL)
	elif enemy.kind == &"nautilus":
		var shell := PackedVector2Array([p + Vector2(-5, -4), p + Vector2(5, -4),
			p + Vector2(4, 2), p + Vector2(0, 6), p + Vector2(-4, 2), p + Vector2(-5, -4)])
		canvas.draw_colored_polygon(shell, INK)
		canvas.draw_polyline(shell, Color("#d2d6ff"), 1.6, true)
