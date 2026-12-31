extends Control
## Screen annotations are derived from the same world coordinates as targeting.
## Draw the two halves of an optical route independently, never across the gap.

const PrismMarks = preload("res://scripts/defense/prism_marks.gd")
const Trial = preload("res://scripts/defense/defense_trial.gd")
const GOLD: Color = Color("#ffce62")
const INK: Color = Color("#123648")
const MINT: Color = Color("#75ffe2")

var trial: Trial
var prism: PrismMarks
var camera: OrthoOrbitCamera
var selected: int = -1
var hide_guides: bool = false
var targeting: bool = false
var separate_labels: bool = false
var beacon: Vector3 = Vector3.INF
var core_center: Vector3 = Vector3.INF
var entrances: Array[Vector3] = []
var road_markers: Array[Vector3] = []
var hovered: int = -1
var sections: Array[Dictionary] = []
var junctions: Array[Vector3] = []
var _time: float = 0.0
var _beams: Array[Dictionary] = []
var _blasts: Array[Dictionary] = []
var _bursts: Array[Dictionary] = []
var _payouts: Array[Dictionary] = []
var _health_bar := _bar(false)
var _boss_bar := _bar(true)
var _pitch := 0.58


static func _bar(boss: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(INK, 0.88)
	box.border_color = Color(GOLD, 0.85) if boss else Color(INK, 0.95)
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	return box


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	trial.impact.connect(_on_impact)
	trial.blast.connect(_on_blast)
	trial.beam.connect(_on_beam)
	trial.changed.connect(_on_state)


func _on_state() -> void:
	if trial.phase == Trial.Phase.PLAN:
		if prism:
			prism.flashes.clear()
			prism.sparks.clear()
		_bursts.clear()
		_blasts.clear()
		_beams.clear()
		_payouts.clear()


func show_income(source: Vector3, amount: int) -> void:
	_payouts.append({"point": source, "amount": amount, "age": 0.0})


func _on_beam(start: Vector3, target: Vector3, lightning: bool) -> void:
	_beams.append({"a": start, "b": target, "age": 0.0, "duration": 0.42 if lightning else 0.18, "bolt": lightning})


func _on_blast(point: Vector3, radius: float) -> void:
	_blasts.append({"point": point, "radius": radius, "age": 0.0})


func _on_impact(point: Vector3, defeated: bool) -> void:
	_bursts.append({"point": point, "age": 0.0, "kill": defeated})


func _process(delta: float) -> void:
	_time += delta
	if prism:
		prism.tick(delta)
	for i: int in range(_beams.size() - 1, -1, -1):
		_beams[i].age += delta
		if _beams[i].age >= _beams[i].duration:
			_beams.remove_at(i)
	for i: int in range(_blasts.size() - 1, -1, -1):
		_blasts[i].age += delta
		if _blasts[i].age >= 0.42:
			_blasts.remove_at(i)
	for i: int in range(_bursts.size() - 1, -1, -1):
		_bursts[i].age += delta
		if _bursts[i].age >= 0.32:
			_bursts.remove_at(i)
	for i: int in range(_payouts.size() - 1, -1, -1):
		_payouts[i].age += delta
		if _payouts[i].age >= 0.86:
			_payouts.remove_at(i)
	queue_redraw()


func _project(point: Vector3) -> Vector2:
	return camera.project_world_to_screen(point)


func _draw() -> void:
	if camera == null:
		return
	# A world circle projects to an ellipse with this vertical ratio.
	_pitch = absf(camera.get_camera_3d().global_basis.z.y)
	if not hide_guides and not targeting and not camera.is_transitioning():
		if selected >= 0 and trial.gun_at(selected) != null:
			_range_preview()
		_route()
		_forks()
		_sites()
	_mortar_effects()
	_draw_magic()
	if prism:
		prism.draw_casts(self, camera)
	for enemy: Trial.Enemy in trial.enemies:
		if enemy.actor.inside_portal():
			continue
		var health: float = clampf(float(enemy.health) / enemy.max_health, 0.0, 1.0)
		var pos: Vector2 = _project(enemy.aim_point() + Vector3.UP * 0.67)
		var split: bool = enemy.committed or trial.nav.on_old_branch(enemy.actor)
		if split:
			var p: Vector2 = pos - Vector2(24, 0)
			draw_circle(p, 7.2, INK, true, -1, true)
			draw_colored_polygon([p + Vector2.UP * 5.4, p + Vector2.RIGHT * 4.4, p + Vector2.DOWN * 5.4, p + Vector2.LEFT * 4.4], GOLD)
			draw_circle(p, 1.6, Color.WHITE, true, -1, true)
		var is_boss: bool = enemy.kind == &"boss"
		var width: float = 28.0 if is_boss else 15.0
		var bar_h: float = 7.0 if is_boss else 5.0
		var tint: Color = Color("#89f0ff") if enemy.chilled > 0 else (Color("#ff6b6b") if is_boss else Color("#ff8874"))
		var bg_box := _boss_bar if is_boss else _health_bar
		draw_style_box(bg_box, Rect2(pos - Vector2(width + 1.5, bar_h * 0.5 + 1.0), Vector2(2.0 * width + 3.0, bar_h + 2.0)))
		var fill_w: float = maxf(2.0, width * 2.0 * health)
		draw_rect(Rect2(pos - Vector2(width, bar_h * 0.5), Vector2(fill_w, bar_h)), tint)
		draw_rect(Rect2(pos - Vector2(width, bar_h * 0.5), Vector2(fill_w, 1.6)), tint.lightened(0.42))
		if prism:
			prism.status(self, pos, enemy, width)
		if enemy.burn_ticks > 0:
			var flame := pos + Vector2(width + 7, -1)
			draw_circle(flame, 4.5, Color("#e94d28"), true, -1, true)
			draw_colored_polygon([flame + Vector2(-4, -1), flame + Vector2(1, -8), flame + Vector2(4, -1)], Color("#ff7936"))
			draw_circle(flame, 2.5, GOLD, true, -1, true)
		if is_boss:
			var crown: Vector2 = pos + Vector2(0, -bar_h - 3.5)
			draw_colored_polygon([crown + Vector2(-5, 3), crown + Vector2(-3, -3), crown + Vector2(0, 0), crown + Vector2(3, -3), crown + Vector2(5, 3)], GOLD)
	for burst: Dictionary in _bursts:
		var p: Vector2 = _project(burst.point)
		var t: float = burst.age / 0.32
		var radius: float = (28.0 if burst.kill else 13.0) * sqrt(t)
		for i: int in range(7):
			var dir: Vector2 = Vector2.RIGHT.rotated(i * TAU / 7.0)
			draw_line(p + dir * radius * 0.5, p + dir * radius, Color(GOLD, 1.0 - t), 3.0, true)
	for payout: Dictionary in _payouts:
		var t: float = payout.age / 0.86
		var p: Vector2 = _project(payout.point) - Vector2(0, 21 + 46 * (1.0 - (1.0 - t) ** 2))
		var alpha: float = 1.0 - smoothstep(0.5, 1.0, t)
		var font: Font = get_theme_default_font()
		var label: String = "+%d" % payout.amount
		draw_string_outline(font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 4, Color(INK, alpha))
		draw_string(font, p, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(GOLD, alpha))
		draw_circle(p - Vector2(9, 7), 6, Color(INK, alpha), true, -1, true)
		draw_circle(p - Vector2(9, 7), 5, Color(GOLD, alpha), true, -1, true)
		draw_circle(p - Vector2(10, 8), 2, Color(Color.WHITE, alpha), true, -1, true)


func _draw_magic() -> void:
	for beam: Dictionary in _beams:
		var start: Vector2 = _project(beam.a)
		var end: Vector2 = _project(beam.b)
		var opacity: float = 1.0 - pow(beam.age / beam.duration, 2.0)
		var glow: Color = Color("#c295ff") if beam.bolt else Color("#53deff")
		var line: PackedVector2Array = [start]
		if beam.bolt:
			for j: int in range(1, 14):
				line.append(start.lerp(end, j / 14.0) + Vector2.RIGHT * sin(j * 7.2 + floor(beam.age * 16) * 5.4) * 14)
		line.append(end)
		draw_polyline(line, Color(glow, opacity * 0.45), 16 if beam.bolt else 6, true)
		draw_polyline(line, Color(glow, opacity), 8 if beam.bolt else 3.4, true)
		draw_polyline(line, Color(Color.WHITE, opacity), 3 if beam.bolt else 1.5, true)
		if beam.bolt:
			for i: int in range(6):
				draw_line(end, end + Vector2.RIGHT.rotated(i * TAU / 6) * (24 - 9 * opacity), Color(glow, opacity), 2.2, true)
		else:
			_frost(start, end, beam.age / beam.duration, glow)


func _frost(start: Vector2, end: Vector2, t: float, tint: Color) -> void:
	var px := clampf(camera.get_pixels_per_world_unit(), 46.0, 108.0)
	var dir := start.direction_to(end)
	var alpha := 1.0 - smoothstep(0.46, 1.0, t)
	if start.distance_to(end) > 22.0:
		for i in 3:
			var u := clampf(t * 1.6 - 0.19 * i, 0.0, 1.0)
			if u > 0.0 and u < 1.0:
				_ice_shard(start.lerp(end, u), dir, px * 0.148, Color(tint, alpha))
	for i in 6:
		var ray := Vector2.UP.rotated(TAU * i / 6.0 + 0.32 * t)
		var center := end + ray * (0.108 + 0.24 * sqrt(t)) * px
		_ice_shard(center, ray, px * (0.13 - 0.055 * t), Color(tint, alpha))


func _ice_shard(center: Vector2, dir: Vector2, length_px: float, tint: Color) -> void:
	var point := dir * length_px
	var wing := point.orthogonal() * 0.41
	draw_colored_polygon([center + point, center + wing, center - point, center - wing], tint)
	draw_colored_polygon([center + point, center + wing, center - point], Color(Color.WHITE, tint.a))


func _mortar_effects() -> void:
	for shell: Trial.Shell in trial.shells:
		var t: float = shell.elapsed / Trial.Shell.FLIGHT
		var at: Vector2 = _project(shell.target)
		# Show the fixed landing point even if the target runs out of range.
		draw_set_transform(at, 0, Vector2(1, _pitch))
		var radius := (0.34 - t * 0.142) * camera.get_pixels_per_world_unit()
		draw_arc(Vector2.ZERO, radius, 0, TAU, 36, Color(GOLD, 0.74), 1.8, true)
		draw_set_transform(Vector2.ZERO)
	for wave: Dictionary in _blasts:
		var t: float = wave.age / 0.42
		var at: Vector2 = _project(wave.point)
		var span: float = wave.radius * camera.get_pixels_per_world_unit()
		var a: float = 1.0 - t
		var r: float = maxf(1, span * (1 - a * a))
		draw_set_transform(at, 0, Vector2(1, _pitch))
		draw_circle(Vector2.ZERO, r, Color(1, 0.38, 0.03, 0.35 * a), true, -1, true)
		draw_arc(Vector2.ZERO, r, 0, TAU, 64, Color(1, 0.64, 0.14, a), 1 + a * 4, true)
		draw_arc(Vector2.ZERO, r * 0.78, 0, TAU, 52, Color(1, 0.9, 0.53, a), 2, true)
		draw_set_transform(Vector2.ZERO)
		for j: int in range(11):
			var dir: Vector2 = Vector2.RIGHT.rotated(j * 2.4)
			dir.y *= _pitch
			var spark: Vector2 = at + dir * r * (0.56 + j % 3 * 0.22) - Vector2.DOWN * span * t * a * (1 + j % 4)
			draw_circle(spark, 1.0 + (j % 4 + 1) * a, Color(1, 0.79, 0.29, a), true, -1, true)


func _range_preview() -> void:
	var center: Vector3 = trial.positions[selected]
	var gun := trial.gun_at(selected)
	if prism and gun.half_width > 0.0:
		prism.preview(self, camera, center, gun)
		return
	var radius: float = gun.radius
	var outline: PackedVector2Array = []
	for i: int in range(96):
		var direction: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 96.0)
		outline.append(_project(center + direction * radius))
	draw_colored_polygon(outline, Color(MINT, 0.065))
	for i: int in range(0, 96, 2):
		draw_line(outline[i], outline[i + 1], Color(INK, 0.48), 3.8, true)
		draw_line(outline[i], outline[i + 1], Color(MINT, 0.96), 2.0, true)
	# Subtle four cardinal range jewels for instant visual depth calibration
	for c_idx: int in [0, 24, 48, 72]:
		draw_circle(outline[c_idx], 3.4, Color(INK, 0.65), true, -1, true)
		draw_circle(outline[c_idx], 2.0, GOLD, true, -1, true)


func _route() -> void:
	var sites: Array[int] = trial.built
	# Resolve a prospective building once for this paint pass, not once
	# per road dot. Recompute on the next frame for moving platforms.
	var guns: Array[Trial.Gun] = []
	var sample := trial.gun_at(selected) if selected >= 0 else null
	if sample:
		sites = [selected]
		guns.append(sample)
	else:
		for site in sites:
			guns.append(trial.gun_at(site))
	# The dotted trail belongs to the pavement. Leave a clear silhouette
	# around each moving rig, including the near-side pose at the bridge.
	var silhouettes: Array[Rect2] = []
	var half_size: Vector2 = Vector2(0.26, 0.43) * camera.get_pixels_per_world_unit() + Vector2(4, 4)
	for enemy: Trial.Enemy in trial.enemies:
		silhouettes.append(Rect2(_project(enemy.aim_point()) - half_size, half_size * 2))
	for section: Dictionary in sections:
		var prefix: float = section.prefix
		var a: Vector3 = section.a
		var b: Vector3 = section.b
		var steps: int = maxi(1, roundi(a.distance_to(b) * 3.0))
		for i: int in range(steps):
			var t: float = (i + 0.5) / steps
			var world: Vector3 = trial.nav.walk_point(a, b, t)
			var pixel: Vector2 = _project(world + Vector3.UP * 0.04)
			if _behind_actor(pixel, silhouettes):
				continue
			var active: bool = false
			for index in sites.size():
				if trial.in_range(sites[index], world, guns[index]):
					active = true
					break
			var pulse: float = pow(maxf(0.0, cos((prefix + t * section.cost) * 1.75 - _time * 3.3)), 5.0)
			var radius: float = (3.3 if active and selected >= 0 else 1.35) + pulse * 1.25
			var color: Color = GOLD if active else Color("#fffbef")
			if not active:
				color.a = 0.36 + pulse * 0.52
			draw_circle(pixel, radius + 0.95, Color(INK, 0.62 if active else 0.22), true, -1, true)
			draw_circle(pixel, radius, color, true, -1, true)


func _forks() -> void:
	if junctions.is_empty() or trial.phase == Trial.Phase.REPORT:
		return
	for road: Dictionary in sections:
		if road.a not in junctions:
			continue
		var p: Vector2 = _project(road.a)
		var direction: Vector2 = p.direction_to(_project(road.b))
		var radius: float = 14.0 + sin(_time * 3.4) * 1.4
		draw_set_transform(p, 0, Vector2(1, _pitch))
		draw_arc(Vector2.ZERO, radius, 0, TAU, 32, INK, 5.5, true)
		draw_arc(Vector2.ZERO, radius, 0, TAU, 32, GOLD, 3.0, true)
		draw_set_transform(Vector2.ZERO)
		var arrow: Vector2 = p + direction * (radius + 9)
		var points: PackedVector2Array = [arrow - direction.rotated(0.78) * 8, arrow, arrow - direction.rotated(-0.78) * 8]
		draw_polyline(points, INK, 5.5, true)
		draw_polyline(points, GOLD, 3.0, true)
		if selected >= 0 or trial.phase != Trial.Phase.PLAN:
			continue
		# Place the caption away from numbered pads and their plinths.
		for offset: Vector2 in [Vector2(-64, -56), Vector2(64, -56), Vector2(-64, 51), Vector2(64, 51)]:
			var label: Vector2 = p + offset
			if beacon.is_finite():
				var light := _project(beacon) + Vector2.UP * 42
				if (label + Vector2.UP * 12).distance_to(light) < 44 or Geometry2D.get_closest_point_to_segment(light, p, label).distance_to(light) < 22:
					continue
			var clear: bool = true
			for site: Vector3 in trial.positions:
				var gap: Vector2 = label - _project(site)
				if absf(gap.x) < 38 and gap.y > -23 and gap.y < 55:
					clear = false
					break
			if not clear:
				continue
			var line: PackedVector2Array = [p + offset.normalized() * 12, label - Vector2(offset.x * 0.28, 0), label + Vector2(offset.x * 0.28, 0)]
			draw_polyline(line, Color(INK, 0.78), 3.5, true)
			draw_polyline(line, GOLD, 1.5, true)
			var at: Vector2 = label - Vector2(16, 5)
			draw_string_outline(get_theme_default_font(), at, "岔口", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, INK)
			draw_string(get_theme_default_font(), at, "岔口", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GOLD)
			break


func _behind_actor(point: Vector2, silhouettes: Array[Rect2]) -> bool:
	for rect: Rect2 in silhouettes:
		if rect.has_point(point):
			return true
	return false


## A high rail can project onto a lower fixed tower. Keep a separate
## clickable number for both. The rail destination uses the same spacing.
func marker_positions() -> PackedVector2Array:
	var px := camera.get_pixels_per_world_unit()
	var down: Vector2 = Vector2.DOWN * (px * 0.33 + 8)
	var reserved: Array[Rect2] = []
	if core_center.is_finite():
		reserved.append(Rect2(_project(core_center), Vector2.ZERO).grow(px * 0.37 + 12.0))
	for entry: Vector3 in entrances:
		reserved.append(Rect2(_project(entry), Vector2.ZERO).grow(px * 0.35 + 12.0))
	for spot: Vector3 in road_markers:
		reserved.append(Rect2(_project(spot), Vector2.ZERO).grow(22.0))
	# A raised lens on the near plinth can project directly below a
	# farther plinth. Reserve its silhouette for the live labels and taps.
	if prism:
		for site in trial.built:
			var foot := _project(trial.positions[site])
			var top := _project(trial.positions[site] + Vector3.UP * 1.14)
			var margin := px * 0.39 + 12.0
			reserved.append(Rect2(top - Vector2(margin, 13.0),
					Vector2(2.0 * margin, foot.y - top.y + 25.0)))
	var anchors: PackedVector2Array = []
	for point: Vector3 in trial.positions:
		anchors.append(_project(point))
	var labels: PackedVector2Array = []
	for center: Vector2 in anchors:
		var marker: Vector2 = center + down
		if separate_labels:
			marker = clear_marker(marker, anchors, labels, reserved)
		labels.append(marker)
	return labels


static func clear_marker(origin: Vector2, anchors: PackedVector2Array, labels: PackedVector2Array,
		reserved: Array[Rect2] = []) -> Vector2:
	for offset: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP,
			Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1),
			Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -2)]:
		var p: Vector2 = origin + offset * 34.0
		var free: bool = true
		for area: Rect2 in reserved:
			if area.has_point(p):
				free = false
				break
		if not free:
			continue
		for other: Vector2 in anchors:
			if other.distance_to(p) < 19:
				free = false
				break
		if free:
			for other: Vector2 in labels:
				if other.distance_to(p) < 25:
					free = false
					break
		if free:
			return p
	return origin


func _sites() -> void:
	var px: float = camera.get_pixels_per_world_unit()
	var labels: PackedVector2Array = marker_positions()
	for i: int in range(trial.positions.size()):
		var center: Vector2 = _project(trial.positions[i])
		var focused: bool = i == selected or i == hovered
		if focused:
			var pulse_s: float = 0.60 + (sin(_time * 4.2) * 0.03 if i == selected else 0.0)
			var ring: PackedVector2Array = []
			for j: int in range(49):
				var offset: Vector2 = Vector2.RIGHT.rotated(j * TAU / 48.0)
				ring.append(center + offset * Vector2(1.0, _pitch) * px * pulse_s)
			draw_polyline(ring, Color(INK, 0.68), 5.2, true)
			draw_polyline(ring, GOLD if i == selected else MINT, 2.8, true)
		if trial.phase != Trial.Phase.PLAN and not focused:
			continue
		var marker: Vector2 = labels[i]
		if absf(marker.x - center.x) > 1:
			draw_line(center, marker, Color(INK, 0.72), 2, true)
		draw_circle(marker + Vector2.DOWN * 2.0, 12.0, Color(INK, 0.46), true, -1, true)
		var fill: Color = GOLD if focused else Color("#fff7df")
		draw_colored_polygon([marker + Vector2(-5.5, -8), marker + Vector2(0, -15.5), marker + Vector2(5.5, -8)], Color(INK, 0.65))
		draw_colored_polygon([marker + Vector2(-4.5, -8), marker + Vector2(0, -14.2), marker + Vector2(4.5, -8)], fill)
		draw_circle(marker, 11.4, Color(INK, 0.65), true, -1, true)
		draw_circle(marker, 10.2, fill, true, -1, true)
		draw_string(get_theme_default_font(), marker + Vector2(-10, 5), str(i + 1),
				HORIZONTAL_ALIGNMENT_CENTER, 20, 14, INK)
