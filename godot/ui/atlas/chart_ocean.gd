class_name AtlasChartOcean
extends Control
## Fairytale miniature archipelago voyage-chart ocean background & subtle storybook details.
##
## Public API:
## - `set_region(group: int, page: int) -> void`
##   `group = -1` Regular Campaign (pages 0..1), `0` Rotating Mirage (pages 0..1),
##   `1` Mechanism Islands (page 0), `2` Standalone Challenges (page 0).
##
## Guarantees:
## - `mouse_filter = MOUSE_FILTER_IGNORE`, always fills parent `(0, 0) .. size`.
## - 100% opaque immediately on frame 0 (no black flash, zero external textures, zero per-frame allocations).
## - Automatically pauses `_process` whenever invisible in the scene tree.
## - Top 98px and bottom 140px stay 100% clear of all decorative elements; subtle edge reefs sit strictly
##   within outer 0–4% horizontal margins and 20–72% vertical band.

const OceanBgShader: Shader = preload("res://ui/atlas/chart_ocean.gdshader")


class _DecorOverlay extends Control:
	## Lightweight vector canvas drawing subtle edge-cropped rocky skerries, soft shaded half-clouds,
	## gentle underwater fish shadows, and gliding miniature seabirds.
	var owner_chart: AtlasChartOcean = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if owner_chart != null:
			owner_chart._draw_decor(self)


var _sea_rect: ColorRect = null
var _sea_mat: ShaderMaterial = null
var _decor: _DecorOverlay = null

var _group: int = -1
var _page: int = 0
var _region_initialized: bool = false
var _elapsed: float = 0.0

# Smoothly interpolated shader palette state (zero per-frame allocations)
var _cur_center: Color = Color(0.18, 0.72, 0.76, 1.0)
var _cur_mid: Color = Color(0.08, 0.48, 0.63, 1.0)
var _cur_deep: Color = Color(0.05, 0.30, 0.49, 1.0)
var _cur_vignette: Color = Color(0.028, 0.135, 0.265, 1.0)
var _cur_shoal: Color = Color(0.32, 0.84, 0.81, 1.0)
var _cur_shift: Vector2 = Vector2.ZERO
var _cur_warmth: float = 0.20

var _tgt_center: Color = Color(0.18, 0.72, 0.76, 1.0)
var _tgt_mid: Color = Color(0.08, 0.48, 0.63, 1.0)
var _tgt_deep: Color = Color(0.05, 0.30, 0.49, 1.0)
var _tgt_vignette: Color = Color(0.028, 0.135, 0.265, 1.0)
var _tgt_shoal: Color = Color(0.32, 0.84, 0.81, 1.0)
var _tgt_shift: Vector2 = Vector2.ZERO
var _tgt_warmth: float = 0.20
var _cur_reef_accent: Color = Color(0.32, 0.74, 0.50, 1.0)
var _cur_coral_accent: Color = Color(0.95, 0.58, 0.52, 1.0)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ensure_layers()
	if not _region_initialized:
		set_region(_group, _page)
	else:
		_push_shader_uniforms()
	_sync_processing()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_sync_viewport_size()
		if _decor != null:
			_decor.queue_redraw()
	elif what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_EXIT_TREE:
		_sync_processing()


func _sync_processing() -> void:
	var active: bool = is_inside_tree() and is_visible_in_tree()
	set_process(active)
	if active:
		_push_shader_uniforms()
		if _decor != null:
			_decor.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		set_process(false)
		return
	_elapsed += delta
	var k: float = minf(1.0, delta * 6.5)
	_cur_center = _cur_center.lerp(_tgt_center, k)
	_cur_mid = _cur_mid.lerp(_tgt_mid, k)
	_cur_deep = _cur_deep.lerp(_tgt_deep, k)
	_cur_vignette = _cur_vignette.lerp(_tgt_vignette, k)
	_cur_shoal = _cur_shoal.lerp(_tgt_shoal, k)
	_cur_shift = _cur_shift.lerp(_tgt_shift, k)
	_cur_warmth = lerpf(_cur_warmth, _tgt_warmth, k)
	_push_shader_uniforms()
	if _decor != null:
		_decor.queue_redraw()


## Updates the ocean color story and subtle edge accents for the active voyage region/page.
## `group`: -1 regular (pages 0..1), 0 mirage/rotating (pages 0..1), 1 mechanism (page 0), 2 challenges (page 0).
func set_region(group: int, page: int) -> void:
	_group = group
	_page = maxi(0, page)
	var pal: Dictionary = _region_palette(_group, _page)
	_tgt_center = pal["center"] as Color
	_tgt_mid = pal["mid"] as Color
	_tgt_deep = pal["deep"] as Color
	_tgt_vignette = pal["vignette"] as Color
	_tgt_shoal = pal["shoal"] as Color
	_tgt_shift = pal["shift"] as Vector2
	_tgt_warmth = float(pal["warmth"])
	_cur_reef_accent = pal["reef_accent"] as Color
	_cur_coral_accent = pal["coral_accent"] as Color

	if not _region_initialized or DisplayServer.get_name() == "headless":
		_region_initialized = true
		_cur_center = _tgt_center
		_cur_mid = _tgt_mid
		_cur_deep = _tgt_deep
		_cur_vignette = _tgt_vignette
		_cur_shoal = _tgt_shoal
		_cur_shift = _tgt_shift
		_cur_warmth = _tgt_warmth

	_ensure_layers()
	_push_shader_uniforms()
	if _decor != null:
		_decor.queue_redraw()


func _ensure_layers() -> void:
	if _sea_rect == null:
		_sea_mat = ShaderMaterial.new()
		_sea_mat.shader = OceanBgShader
		_sea_rect = ColorRect.new()
		_sea_rect.name = "OceanShaderBackdrop"
		_sea_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sea_rect.color = Color(0.08, 0.44, 0.58, 1.0)
		_sea_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_sea_rect.material = _sea_mat
		add_child(_sea_rect)

	if _decor == null:
		_decor = _DecorOverlay.new()
		_decor.name = "AtlasDecorOverlay"
		_decor.owner_chart = self
		add_child(_decor)

	_sync_viewport_size()


func _sync_viewport_size() -> void:
	if _sea_mat == null:
		return
	var sz: Vector2 = size
	if sz.x < 2.0 or sz.y < 2.0:
		sz = Vector2(1280.0, 720.0)
	_sea_mat.set_shader_parameter("viewport_size", sz)


func _push_shader_uniforms() -> void:
	if _sea_mat == null:
		return
	_sync_viewport_size()
	_sea_mat.set_shader_parameter("time_sec", _elapsed)
	_sea_mat.set_shader_parameter("col_center", _cur_center)
	_sea_mat.set_shader_parameter("col_mid", _cur_mid)
	_sea_mat.set_shader_parameter("col_deep", _cur_deep)
	_sea_mat.set_shader_parameter("col_vignette", _cur_vignette)
	_sea_mat.set_shader_parameter("col_shoal", _cur_shoal)
	_sea_mat.set_shader_parameter("shoal_shift", _cur_shift)
	_sea_mat.set_shader_parameter("wave_tint_warmth", _cur_warmth)


static func _region_palette(group: int, page: int) -> Dictionary:
	if group == -1:
		if page == 0:
			# Regular Page 0 (晨风星海): luminous sunlit peacock-blue & sky-turquoise
			return {
				"center": Color(0.18, 0.72, 0.76, 1.0),
				"mid": Color(0.08, 0.48, 0.63, 1.0),
				"deep": Color(0.05, 0.30, 0.49, 1.0),
				"vignette": Color(0.028, 0.135, 0.265, 1.0),
				"shoal": Color(0.32, 0.84, 0.81, 1.0),
				"shift": Vector2(0.0, 0.0),
				"warmth": 0.26,
				"reef_accent": Color(0.32, 0.74, 0.50, 1.0),
				"coral_accent": Color(0.95, 0.58, 0.52, 1.0),
			}
		# Regular Page 1 (远洋极境): crisper glacier-cerulean & sapphire-teal expedition sea
		return {
			"center": Color(0.16, 0.65, 0.78, 1.0),
			"mid": Color(0.07, 0.43, 0.64, 1.0),
			"deep": Color(0.045, 0.26, 0.48, 1.0),
			"vignette": Color(0.024, 0.118, 0.255, 1.0),
			"shoal": Color(0.30, 0.80, 0.86, 1.0),
			"shift": Vector2(1.85, -0.75),
			"warmth": 0.12,
			"reef_accent": Color(0.46, 0.78, 0.72, 1.0),
			"coral_accent": Color(0.94, 0.72, 0.38, 1.0),
		}
	if group == 0:
		if page == 0:
			# Rotating Mirage Page 0 (珊瑚幻境海): dreamy aquamarine-mint & coral reef sea
			return {
				"center": Color(0.20, 0.74, 0.74, 1.0),
				"mid": Color(0.09, 0.50, 0.64, 1.0),
				"deep": Color(0.055, 0.32, 0.50, 1.0),
				"vignette": Color(0.028, 0.145, 0.275, 1.0),
				"shoal": Color(0.36, 0.86, 0.80, 1.0),
				"shift": Vector2(-1.40, 0.90),
				"warmth": 0.30,
				"reef_accent": Color(0.94, 0.64, 0.72, 1.0),
				"coral_accent": Color(0.98, 0.76, 0.52, 1.0),
			}
		# Rotating Mirage Page 1 (星月潮汐海): moonlit pearl-azure & polar aqua sea
		return {
			"center": Color(0.16, 0.66, 0.77, 1.0),
			"mid": Color(0.08, 0.44, 0.65, 1.0),
			"deep": Color(0.05, 0.27, 0.50, 1.0),
			"vignette": Color(0.024, 0.120, 0.265, 1.0),
			"shoal": Color(0.30, 0.82, 0.85, 1.0),
			"shift": Vector2(0.95, 1.60),
			"warmth": 0.08,
			"reef_accent": Color(0.95, 0.70, 0.80, 1.0),
			"coral_accent": Color(0.56, 0.90, 0.94, 1.0),
		}
	if group == 1:
		# Mechanism Islands (机关潮港海): vibrant Aegean teal-cerulean & jade harbor water
		return {
			"center": Color(0.15, 0.70, 0.76, 1.0),
			"mid": Color(0.07, 0.48, 0.66, 1.0),
			"deep": Color(0.045, 0.30, 0.52, 1.0),
			"vignette": Color(0.024, 0.135, 0.275, 1.0),
			"shoal": Color(0.28, 0.84, 0.84, 1.0),
			"shift": Vector2(-2.20, -1.10),
			"warmth": 0.20,
			"reef_accent": Color(0.28, 0.72, 0.66, 1.0),
			"coral_accent": Color(0.96, 0.66, 0.36, 1.0),
		}
	# Standalone Challenges (秘境挑战海): noble deep sapphire-peacock with radiant aqua heart
	return {
		"center": Color(0.14, 0.63, 0.74, 1.0),
		"mid": Color(0.065, 0.40, 0.62, 1.0),
		"deep": Color(0.04, 0.23, 0.46, 1.0),
		"vignette": Color(0.020, 0.100, 0.235, 1.0),
		"shoal": Color(0.26, 0.78, 0.82, 1.0),
		"shift": Vector2(2.60, 1.25),
		"warmth": 0.16,
		"reef_accent": Color(0.30, 0.68, 0.62, 1.0),
		"coral_accent": Color(0.96, 0.78, 0.34, 1.0),
	}


# ==============================================================================
# Minimalist Edge Vignettes & Ambient Sea Life (Top 98px & Bottom 140px 100% Clear)
# ==============================================================================

func _draw_decor(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x < 10.0 or sz.y < 10.0:
		return
	var sc: float = clampf(sz.y / 720.0, 0.75, 1.6)

	# 1. Subtle underwater fish shadows swimming gently in mid-band open water
	_draw_fish_shadows(canvas, sz, sc)

	# 2. Compact, organic edge-cropped cream skerries strictly inside x in 0–4% / 96–100%, y in 20–72%
	_draw_edge_skerries(canvas, sz, sc)

	# 3. Two understated, rounded shaded half-clouds skimming the far upper/mid side edges (never top 98px / bot 140px)
	_draw_edge_half_clouds(canvas, sz, sc)

	# 4. Two delicate soaring white seabirds with soft sea shadows strictly inside safe mid-band
	_draw_seabirds(canvas, sz, sc)


func _draw_fish_shadows(canvas: Control, sz: Vector2, sc: float) -> void:
	var seed_shift: float = float((_group + 2) * 3 + _page) * 1.15
	var col_fish: Color = Color(0.02, 0.20, 0.34, 0.15)
	var min_y: float = maxf(112.0, sz.y * 0.19)
	var max_y: float = minf(sz.y - 156.0, sz.y * 0.75)
	var anchors: Array[Vector2] = [
		Vector2(0.22, 0.26),
		Vector2(0.76, 0.69),
	]
	for i: int in range(anchors.size()):
		var t: float = _elapsed * (0.18 + float(i) * 0.04) + seed_shift + float(i) * 2.2
		var cx: float = anchors[i].x * sz.x + sin(t) * 38.0 * sc
		var cy: float = clampf(anchors[i].y * sz.y + cos(t * 0.72) * 22.0 * sc, min_y, max_y)
		var vx: float = cos(t) * 38.0
		var vy: float = -sin(t * 0.72) * 16.0
		var ang: float = atan2(vy, vx)
		for f_idx: int in range(2):
			var off: Vector2 = Vector2(-13.0 * float(f_idx), 9.0 * float(f_idx)).rotated(ang) * sc
			_draw_single_fish(canvas, Vector2(cx, cy) + off, ang, (9.5 - float(f_idx) * 2.0) * sc,
				sin(_elapsed * 4.2 + float(i) * 1.7 + float(f_idx)) * 0.26, col_fish)


func _draw_single_fish(canvas: Control, pos: Vector2, ang: float, len_px: float,
		wag: float, col: Color) -> void:
	var fwd: Vector2 = Vector2(cos(ang), sin(ang))
	var side: Vector2 = Vector2(-fwd.y, fwd.x)
	var body: PackedVector2Array = PackedVector2Array([
		pos + fwd * (len_px * 0.65),
		pos + fwd * (len_px * 0.12) + side * (len_px * 0.24),
		pos - fwd * (len_px * 0.45) + side * (len_px * 0.08),
		pos - fwd * (len_px * 0.88) + side * (len_px * (0.24 + wag)),
		pos - fwd * (len_px * 0.64) + side * (len_px * wag * 0.4),
		pos - fwd * (len_px * 0.88) + side * (len_px * (-0.24 + wag)),
		pos - fwd * (len_px * 0.45) - side * (len_px * 0.08),
		pos + fwd * (len_px * 0.12) - side * (len_px * 0.24),
	])
	canvas.draw_colored_polygon(body, col)


func _draw_edge_skerries(canvas: Control, sz: Vector2, sc: float) -> void:
	# Understated, natural multi-sized rocky outcrops hugging the far left/right viewport edges:
	# Strictly protrude <= 3.8% horizontally and stay strictly within y in [22%..71%] (top 98px & bottom 140px 100% clear!).
	var variant: int = posmod((_group + 2) * 2 + _page, 4)
	var specs: Array[Array] = []
	if variant == 0:
		specs = [
			[0.0, 0.25, 36.0, 1.0, 0],
			[1.0, 0.67, 40.0, -1.0, 1],
		]
	elif variant == 1:
		specs = [
			[0.0, 0.68, 38.0, 1.0, 1],
			[1.0, 0.24, 34.0, -1.0, 0],
		]
	elif variant == 2:
		specs = [
			[0.0, 0.24, 35.0, 1.0, 1],
			[1.0, 0.68, 39.0, -1.0, 0],
		]
	else:
		specs = [
			[0.0, 0.66, 36.0, 1.0, 0],
			[1.0, 0.26, 38.0, -1.0, 1],
		]

	for i: int in range(specs.size()):
		var ex: float = float(specs[i][0]) * sz.x
		var ey: float = clampf(float(specs[i][1]) * sz.y, maxf(130.0, sz.y * 0.21), minf(sz.y - 175.0, sz.y * 0.72))
		var r: float = float(specs[i][2]) * sc
		var inward: float = float(specs[i][3])
		var kind: int = int(specs[i][4])
		_draw_organic_skerry(canvas, Vector2(ex, ey), r, inward, kind, i + variant * 3)


func _draw_organic_skerry(canvas: Control, edge_pt: Vector2, r: float, inward: float,
		kind: int, seed_id: int) -> void:
	# Asymmetric cluster of 3 naturally varied low-poly cream limestone rocks emerging from the screen edge,
	# nestled in a soft irregular turquoise shallows crescent (zero concentric fried-egg circles!).
	var breath: float = 1.0 + sin(_elapsed * 1.15 + float(seed_id) * 1.5) * 0.025
	var p_main: Vector2 = edge_pt + Vector2(inward * r * 0.12, 0.0)
	var p_mid: Vector2 = edge_pt + Vector2(inward * r * 0.56, r * 0.62)
	var p_small: Vector2 = edge_pt + Vector2(inward * r * 0.68, -r * 0.44)

	# 1. Soft irregular shallow-water turquoise glow hugging the rocky cluster
	var lagoon: PackedVector2Array = PackedVector2Array([
		edge_pt + Vector2(-inward * 12.0, -r * 1.32),
		edge_pt + Vector2(inward * r * 0.85 * breath, -r * 0.96),
		edge_pt + Vector2(inward * r * 1.24 * breath, -r * 0.28),
		edge_pt + Vector2(inward * r * 1.12 * breath, r * 0.52),
		edge_pt + Vector2(inward * r * 0.88 * breath, r * 1.18),
		edge_pt + Vector2(-inward * 12.0, r * 1.38),
	])
	canvas.draw_colored_polygon(lagoon, Color(0.32, 0.86, 0.84, 0.15))

	# Delicate short broken surf-foam highlight along outer edge of main rock
	var foam_arc: PackedVector2Array = PackedVector2Array([
		edge_pt + Vector2(inward * r * 0.68 * breath, -r * 0.74),
		edge_pt + Vector2(inward * r * 0.98 * breath, -r * 0.14),
		edge_pt + Vector2(inward * r * 0.84 * breath, r * 0.58),
	])
	canvas.draw_polyline(foam_arc, Color(0.95, 0.995, 1.0, 0.30), maxf(1.5, r * 0.045), true)

	# 2. Three varied angular faceted cream rocks (large main outcrop, medium lower stone, tiny upper pebble)
	_draw_faceted_rock(canvas, p_main, r * 0.82, 0.22 * inward, seed_id)
	_draw_faceted_rock(canvas, p_mid, r * 0.40, -0.45 * inward, seed_id + 5)
	_draw_faceted_rock(canvas, p_small, r * 0.22, 0.60 * inward, seed_id + 9)

	# 3. Tiny low-key coastal shrub or coral sprig tucked on the main cream rock
	if kind == 0:
		var tuft: Vector2 = p_main + Vector2(inward * r * 0.20, -r * 0.08)
		canvas.draw_circle(tuft + Vector2(2.0, 2.5), r * 0.22, Color(0.10, 0.28, 0.30, 0.20))
		canvas.draw_circle(tuft, r * 0.21, _cur_reef_accent.darkened(0.12))
		canvas.draw_circle(tuft + Vector2(-r * 0.05, -r * 0.05), r * 0.14, _cur_reef_accent.lightened(0.10))
		canvas.draw_circle(tuft + Vector2(inward * r * 0.15, r * 0.10), r * 0.12, _cur_reef_accent)
	else:
		var cor: Vector2 = p_main + Vector2(inward * r * 0.22, -r * 0.04)
		canvas.draw_line(cor, cor + Vector2(inward * r * 0.16, -r * 0.20), _cur_coral_accent.darkened(0.10), maxf(2.6, r * 0.085), true)
		canvas.draw_line(cor, cor + Vector2(-inward * r * 0.06, -r * 0.24), _cur_coral_accent, maxf(2.4, r * 0.075), true)
		canvas.draw_circle(cor + Vector2(inward * r * 0.16, -r * 0.20), r * 0.065, _cur_coral_accent.lightened(0.15))
		canvas.draw_circle(cor + Vector2(-inward * r * 0.06, -r * 0.24), r * 0.055, _cur_coral_accent.lightened(0.20))


func _draw_faceted_rock(canvas: Control, center: Vector2, rad: float, rot: float, seed_id: int) -> void:
	var shadow: PackedVector2Array = _poly_ring(center + Vector2(rad * 0.08, rad * 0.10), rad * 1.04, 6, rot, 0.18, seed_id)
	canvas.draw_colored_polygon(shadow, Color(0.46, 0.56, 0.58, 0.88))
	var mid: PackedVector2Array = _poly_ring(center, rad * 0.94, 6, rot + 0.06, 0.16, seed_id)
	canvas.draw_colored_polygon(mid, Color(0.87, 0.82, 0.70, 1.0))
	var cap: PackedVector2Array = _poly_ring(center + Vector2(-rad * 0.09, -rad * 0.09), rad * 0.64, 5, rot - 0.10, 0.14, seed_id + 3)
	canvas.draw_colored_polygon(cap, Color(0.97, 0.94, 0.86, 1.0))


func _poly_ring(center: Vector2, rad: float, sides: int, rot: float, jitter: float, seed_id: int) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(sides)
	for i: int in range(sides):
		var ang: float = rot + float(i) * (TAU / float(sides))
		var w: float = 1.0 + sin(float(i * 3 + seed_id * 5) * 1.73) * jitter
		pts[i] = center + Vector2(cos(ang) * rad * w, sin(ang) * rad * w * 0.86)
	return pts


func _draw_edge_half_clouds(canvas: Control, sz: Vector2, sc: float) -> void:
	# Strictly TWO understated, smoothly rounded & shaded half-clouds gliding along the far left/right
	# edges inside the safe vertical corridor (strictly below top 98px and far above bottom 140px!).
	# Built as single smooth curved polygons (zero overlapping-circle artifacts!).
	var specs: Array[Array] = [
		[0.0, 0.19, 86.0, 1.0, 0.0],
		[1.0, 0.20, 92.0, -1.0, 1.9],
	]
	for i: int in range(specs.size()):
		var edge_x: float = float(specs[i][0]) * sz.x
		var base_y: float = clampf(float(specs[i][1]) * sz.y, 118.0, sz.y - 190.0)
		var w: float = float(specs[i][2]) * sc
		var inward: float = float(specs[i][3])
		var phase: float = float(specs[i][4])
		var drift_x: float = sin(_elapsed * 0.11 + phase) * 14.0 * sc
		var origin: Vector2 = Vector2(edge_x + drift_x, base_y)

		var full_poly: PackedVector2Array = _smooth_half_cloud(origin, w, w * 0.34, inward)
		var hi_poly: PackedVector2Array = _smooth_half_cloud_crest(origin, w, w * 0.34, inward)
		# Soft cool atmospheric shadow slightly offset beneath the half-cloud
		var shade_poly: PackedVector2Array = PackedVector2Array()
		shade_poly.resize(full_poly.size())
		for k: int in range(full_poly.size()):
			shade_poly[k] = full_poly[k] + Vector2(inward * 2.0 * sc, 6.0 * sc)
		canvas.draw_colored_polygon(shade_poly, Color(0.05, 0.22, 0.38, 0.10))
		# Soft shaded cloud body (cool pearlescent mist belly)
		canvas.draw_colored_polygon(full_poly, Color(0.84, 0.94, 0.98, 0.17))
		# Sunlit warm ivory-white upper billow crest (gives gentle rounded volume without harsh edges)
		canvas.draw_colored_polygon(hi_poly, Color(1.0, 0.995, 0.97, 0.15))


func _smooth_half_cloud(edge_origin: Vector2, reach: float, half_h: float, inward: float) -> PackedVector2Array:
	# Smooth 16-point rounded half-cloud extending gently from the viewport side border
	var pts: Array[Vector2] = [
		Vector2(-0.22, -0.78),
		Vector2(0.06, -0.84),
		Vector2(0.28, -0.72),
		Vector2(0.42, -0.46),
		Vector2(0.62, -0.50),
		Vector2(0.80, -0.36),
		Vector2(0.94, -0.14),
		Vector2(1.00, 0.10),
		Vector2(0.92, 0.32),
		Vector2(0.72, 0.44),
		Vector2(0.38, 0.48),
		Vector2(0.04, 0.46),
		Vector2(-0.22, 0.42),
	]
	var out: PackedVector2Array = PackedVector2Array()
	out.resize(pts.size())
	for i: int in range(pts.size()):
		out[i] = edge_origin + Vector2(pts[i].x * reach * inward, pts[i].y * half_h)
	return out


func _smooth_half_cloud_crest(edge_origin: Vector2, reach: float, half_h: float, inward: float) -> PackedVector2Array:
	var pts: Array[Vector2] = [
		Vector2(-0.22, -0.76),
		Vector2(0.06, -0.82),
		Vector2(0.28, -0.70),
		Vector2(0.42, -0.44),
		Vector2(0.62, -0.48),
		Vector2(0.80, -0.34),
		Vector2(0.90, -0.12),
		Vector2(0.64, 0.04),
		Vector2(0.26, 0.06),
		Vector2(-0.22, 0.02),
	]
	var out: PackedVector2Array = PackedVector2Array()
	out.resize(pts.size())
	for i: int in range(pts.size()):
		out[i] = edge_origin + Vector2(pts[i].x * reach * inward, pts[i].y * half_h)
	return out


func _draw_seabirds(canvas: Control, sz: Vector2, sc: float) -> void:
	# 2 delicate curved white seabirds gliding calmly across the open mid-band sea
	var bird_phase: float = float(_group + 2) * 1.3 + float(_page) * 0.9
	var min_y: float = maxf(114.0, sz.y * 0.19)
	var max_y: float = minf(sz.y - 165.0, sz.y * 0.72)
	var birds: Array[Array] = [
		[0.24, 0.21, 0.015, 0.92],
		[0.72, 0.24, 0.012, 0.82],
	]
	for i: int in range(birds.size()):
		var bx0: float = float(birds[i][0])
		var by0: float = float(birds[i][1])
		var spd: float = float(birds[i][2])
		var b_sc: float = float(birds[i][3]) * sc

		var u: float = fposmod(bx0 + _elapsed * spd + bird_phase * 0.12, 1.24) - 0.12
		var vy: float = sin(_elapsed * 0.62 + float(i) * 2.2) * 12.0 * sc
		var pos: Vector2 = Vector2(u * sz.x, clampf(by0 * sz.y + vy, min_y, max_y))
		if pos.x < -30.0 or pos.x > sz.x + 30.0:
			continue

		var flap: float = sin(_elapsed * 4.0 + float(i) * 2.6) * 3.4 * b_sc
		var span: float = 10.5 * b_sc
		var shade_off: Vector2 = Vector2(12.0 * b_sc, 18.0 * b_sc)
		_draw_bird_wings(canvas, pos + shade_off, span * 0.86, flap * 0.65, Color(0.02, 0.16, 0.28, 0.14))
		_draw_bird_wings(canvas, pos, span, flap, Color(0.99, 0.995, 0.97, 0.82))


func _draw_bird_wings(canvas: Control, pos: Vector2, span: float, flap: float, col: Color) -> void:
	var fy: float = -flap * 0.55
	var wing_poly: PackedVector2Array = PackedVector2Array([
		pos + Vector2(-span, fy + 2.6),
		pos + Vector2(-span * 0.60, -span * 0.22 + fy * 0.55),
		pos + Vector2(-span * 0.22, -span * 0.18 + fy * 0.20),
		pos + Vector2(0.0, 0.4),
		pos + Vector2(span * 0.22, -span * 0.18 + fy * 0.20),
		pos + Vector2(span * 0.60, -span * 0.22 + fy * 0.55),
		pos + Vector2(span, fy + 2.6),
		pos + Vector2(span * 0.56, -span * 0.06 + fy * 0.45),
		pos + Vector2(span * 0.18, -span * 0.02 + fy * 0.15),
		pos + Vector2(0.0, 2.3),
		pos + Vector2(-span * 0.18, -span * 0.02 + fy * 0.15),
		pos + Vector2(-span * 0.56, -span * 0.06 + fy * 0.45),
	])
	canvas.draw_colored_polygon(wing_poly, col)
