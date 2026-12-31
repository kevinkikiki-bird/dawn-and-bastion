class_name AtlasChartOcean
extends Control
## Fairytale miniature archipelago voyage-chart ocean background & subtle storybook details.
##
## Public API:
## - `set_region(group: int, page: int) -> void`
##   `group = -1` Regular Campaign (pages 0..1), `0` Rotating Mirage (pages 0..1),
##   `1` Mechanism Islands (page 0), `2` Standalone Challenges (page 0).
## - `set_pan(fraction: float) -> void`
##   Continuous 0..1 pan progress between near-sea (0) and far-sea (1), active on groups -1, 0 and 2.
##   Safe to call every frame during touch/mouse dragging in both landscape and route chart views.
##
## Guarantees:
## - `mouse_filter = MOUSE_FILTER_IGNORE`, always fills parent `(0, 0) .. size` (and extended margins).
## - 100% opaque immediately on frame 0 (no black flash, zero external textures, zero per-frame allocations).
## - Automatically pauses `_process` whenever invisible in the scene tree.
## - Top 98px and bottom 140px stay 100% clear of all decorative elements; subtle edge reefs sit strictly
##   within outer 0–4% horizontal margins and 20–72% vertical band.

const OceanBgShader: Shader = preload("res://ui/atlas/chart_ocean.gdshader")

const _FISH_ANCHORS: Array[Vector2] = [
	Vector2(0.22, 0.26),
	Vector2(0.76, 0.69),
]
const _CLOUD_PTS: Array[Vector2] = [
	Vector2(-0.22, -0.78), Vector2(0.06, -0.84), Vector2(0.28, -0.72),
	Vector2(0.42, -0.46), Vector2(0.62, -0.50), Vector2(0.80, -0.36),
	Vector2(0.94, -0.14), Vector2(1.00, 0.10), Vector2(0.92, 0.32),
	Vector2(0.72, 0.44), Vector2(0.38, 0.48), Vector2(0.04, 0.46),
	Vector2(-0.22, 0.42),
]
const _CLOUD_CREST_PTS: Array[Vector2] = [
	Vector2(-0.22, -0.76), Vector2(0.06, -0.82), Vector2(0.28, -0.70),
	Vector2(0.42, -0.44), Vector2(0.62, -0.48), Vector2(0.80, -0.34),
	Vector2(0.90, -0.12), Vector2(0.64, 0.04), Vector2(0.26, 0.06),
	Vector2(-0.22, 0.02),
]
const _DISTANT_CLOUD_PTS: Array[Vector2] = [
	Vector2(-1.00, 0.16), Vector2(-0.82, -0.20), Vector2(-0.52, -0.54),
	Vector2(-0.18, -0.72), Vector2(0.14, -0.60), Vector2(0.42, -0.46),
	Vector2(0.74, -0.24), Vector2(0.96, 0.08), Vector2(0.84, 0.36),
	Vector2(0.36, 0.46), Vector2(-0.32, 0.46), Vector2(-0.86, 0.38),
]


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
var _pan_t: float = 0.0
var _pan_target: float = 0.0
var _pan_direct: bool = false
var _group_blend: float = 1.0

# Cached near-sea (page 0) and far-sea (page 1) endpoint palettes for active group (zero allocs in set_pan)
var _p0_center: Color = Color(0.18, 0.72, 0.76, 1.0)
var _p0_mid: Color = Color(0.08, 0.48, 0.63, 1.0)
var _p0_deep: Color = Color(0.05, 0.30, 0.49, 1.0)
var _p0_vignette: Color = Color(0.028, 0.135, 0.265, 1.0)
var _p0_shoal: Color = Color(0.32, 0.84, 0.81, 1.0)
var _p0_shift: Vector2 = Vector2.ZERO
var _p0_warmth: float = 0.26
var _p0_reef_accent: Color = Color(0.32, 0.74, 0.50, 1.0)
var _p0_coral_accent: Color = Color(0.95, 0.58, 0.52, 1.0)

var _p1_center: Color = Color(0.16, 0.65, 0.78, 1.0)
var _p1_mid: Color = Color(0.07, 0.43, 0.64, 1.0)
var _p1_deep: Color = Color(0.045, 0.26, 0.48, 1.0)
var _p1_vignette: Color = Color(0.024, 0.118, 0.255, 1.0)
var _p1_shoal: Color = Color(0.30, 0.80, 0.86, 1.0)
var _p1_shift: Vector2 = Vector2(1.85, -0.75)
var _p1_warmth: float = 0.12
var _p1_reef_accent: Color = Color(0.46, 0.78, 0.72, 1.0)
var _p1_coral_accent: Color = Color(0.94, 0.72, 0.38, 1.0)

# Smoothly interpolated shader palette state (zero per-frame allocations)
var _cur_center: Color = Color(0.18, 0.72, 0.76, 1.0)
var _cur_mid: Color = Color(0.08, 0.48, 0.63, 1.0)
var _cur_deep: Color = Color(0.05, 0.30, 0.49, 1.0)
var _cur_vignette: Color = Color(0.028, 0.135, 0.265, 1.0)
var _cur_shoal: Color = Color(0.32, 0.84, 0.81, 1.0)
var _cur_shift: Vector2 = Vector2.ZERO
var _cur_warmth: float = 0.26

var _tgt_center: Color = Color(0.18, 0.72, 0.76, 1.0)
var _tgt_mid: Color = Color(0.08, 0.48, 0.63, 1.0)
var _tgt_deep: Color = Color(0.05, 0.30, 0.49, 1.0)
var _tgt_vignette: Color = Color(0.028, 0.135, 0.265, 1.0)
var _tgt_shoal: Color = Color(0.32, 0.84, 0.81, 1.0)
var _tgt_shift: Vector2 = Vector2.ZERO
var _tgt_warmth: float = 0.26
var _cur_reef_accent: Color = Color(0.32, 0.74, 0.50, 1.0)
var _cur_coral_accent: Color = Color(0.95, 0.58, 0.52, 1.0)

# Reusable scratch polygon buffers so _draw_decor performs zero heap allocations per frame
var _fish_buf: PackedVector2Array = PackedVector2Array()
var _lagoon_buf: PackedVector2Array = PackedVector2Array()
var _foam_buf: PackedVector2Array = PackedVector2Array()
var _rock6_buf: PackedVector2Array = PackedVector2Array()
var _rock5_buf: PackedVector2Array = PackedVector2Array()
var _cloud_buf: PackedVector2Array = PackedVector2Array()
var _cloud_shade_buf: PackedVector2Array = PackedVector2Array()
var _cloud_crest_buf: PackedVector2Array = PackedVector2Array()
var _distant_cloud_buf: PackedVector2Array = PackedVector2Array()
var _bird_buf: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fish_buf.resize(8)
	_lagoon_buf.resize(6)
	_foam_buf.resize(3)
	_rock6_buf.resize(6)
	_rock5_buf.resize(5)
	_cloud_buf.resize(_CLOUD_PTS.size())
	_cloud_shade_buf.resize(_CLOUD_PTS.size())
	_cloud_crest_buf.resize(_CLOUD_CREST_PTS.size())
	_distant_cloud_buf.resize(_DISTANT_CLOUD_PTS.size())
	_bird_buf.resize(12)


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


func _supports_pan() -> bool:
	return _group in [-1, 0, 2]


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		set_process(false)
		return
	_elapsed += delta
	var k: float = minf(1.0, delta * 9.5)
	if not _pan_direct:
		_pan_t = lerpf(_pan_t, _pan_target, minf(1.0, delta * 6.5))
	if _group_blend < 1.0:
		_group_blend = minf(1.0, _group_blend + delta * 3.6)
		_cur_center = _cur_center.lerp(_tgt_center, k)
		_cur_mid = _cur_mid.lerp(_tgt_mid, k)
		_cur_deep = _cur_deep.lerp(_tgt_deep, k)
		_cur_vignette = _cur_vignette.lerp(_tgt_vignette, k)
		_cur_shoal = _cur_shoal.lerp(_tgt_shoal, k)
		_cur_shift = _cur_shift.lerp(_tgt_shift, k)
		_cur_warmth = lerpf(_cur_warmth, _tgt_warmth, k)
		if _group_blend >= 1.0:
			_snap_current_to_targets()
	elif not _pan_direct:
		var pk: float = minf(1.0, delta * 6.5)
		_cur_center = _cur_center.lerp(_tgt_center, pk)
		_cur_mid = _cur_mid.lerp(_tgt_mid, pk)
		_cur_deep = _cur_deep.lerp(_tgt_deep, pk)
		_cur_vignette = _cur_vignette.lerp(_tgt_vignette, pk)
		_cur_shoal = _cur_shoal.lerp(_tgt_shoal, pk)
		_cur_shift = _cur_shift.lerp(_tgt_shift, pk)
		_cur_warmth = lerpf(_cur_warmth, _tgt_warmth, pk)
	_push_shader_uniforms()
	if _decor != null:
		_decor.queue_redraw()


func _cache_group_palettes(group: int) -> void:
	var p0: Dictionary = _region_palette(group, 0)
	_p0_center = p0["center"] as Color
	_p0_mid = p0["mid"] as Color
	_p0_deep = p0["deep"] as Color
	_p0_vignette = p0["vignette"] as Color
	_p0_shoal = p0["shoal"] as Color
	_p0_shift = p0["shift"] as Vector2
	_p0_warmth = float(p0["warmth"])
	_p0_reef_accent = p0["reef_accent"] as Color
	_p0_coral_accent = p0["coral_accent"] as Color

	if group in [-1, 0, 2]:
		var p1: Dictionary = _region_palette(group, 1)
		_p1_center = p1["center"] as Color
		_p1_mid = p1["mid"] as Color
		_p1_deep = p1["deep"] as Color
		_p1_vignette = p1["vignette"] as Color
		_p1_shoal = p1["shoal"] as Color
		_p1_shift = p1["shift"] as Vector2
		_p1_warmth = float(p1["warmth"])
		_p1_reef_accent = p1["reef_accent"] as Color
		_p1_coral_accent = p1["coral_accent"] as Color
	else:
		_p1_center = _p0_center
		_p1_mid = _p0_mid
		_p1_deep = _p0_deep
		_p1_vignette = _p0_vignette
		_p1_shoal = _p0_shoal
		_p1_shift = _p0_shift
		_p1_warmth = _p0_warmth
		_p1_reef_accent = _p0_reef_accent
		_p1_coral_accent = _p0_coral_accent


func _apply_pan_targets(t: float) -> void:
	_tgt_center = _p0_center.lerp(_p1_center, t)
	_tgt_mid = _p0_mid.lerp(_p1_mid, t)
	_tgt_deep = _p0_deep.lerp(_p1_deep, t)
	_tgt_vignette = _p0_vignette.lerp(_p1_vignette, t)
	_tgt_shoal = _p0_shoal.lerp(_p1_shoal, t)
	_tgt_shift = _p0_shift.lerp(_p1_shift, t)
	_tgt_warmth = lerpf(_p0_warmth, _p1_warmth, t)
	_cur_reef_accent = _p0_reef_accent.lerp(_p1_reef_accent, t)
	_cur_coral_accent = _p0_coral_accent.lerp(_p1_coral_accent, t)


func _snap_current_to_targets() -> void:
	_cur_center = _tgt_center
	_cur_mid = _tgt_mid
	_cur_deep = _tgt_deep
	_cur_vignette = _tgt_vignette
	_cur_shoal = _tgt_shoal
	_cur_shift = _tgt_shift
	_cur_warmth = _tgt_warmth


## Updates the ocean color story and subtle edge accents for the active voyage region/page.
## `group`: -1 regular (pages 0..1), 0 mirage/rotating (pages 0..1), 1 mechanism (page 0), 2 challenges (pages 0..1).
func set_region(group: int, page: int) -> void:
	var group_changed: bool = (not _region_initialized) or (_group != group)
	_group = group
	_page = maxi(0, page)
	_cache_group_palettes(_group)
	_pan_direct = false
	_pan_target = clampf(float(_page), 0.0, 1.0) if _supports_pan() else 0.0
	_apply_pan_targets(_pan_target)

	if not _region_initialized or DisplayServer.get_name() == "headless":
		_region_initialized = true
		_group_blend = 1.0
		_pan_t = _pan_target
		_snap_current_to_targets()
	elif group_changed:
		_group_blend = 0.0
		_pan_t = _pan_target

	_ensure_layers()
	_push_shader_uniforms()
	if _decor != null:
		_decor.queue_redraw()


## Sets continuous horizontal pan progress `fraction` in 0..1 (0 = near-sea, 1 = far-sea).
## Active only on multi-page groups (-1 and 0); single-page groups remain anchored at 0.
## Safe to invoke every frame during continuous touch/mouse scrolling with zero allocations.
func set_pan(fraction: float) -> void:
	if not _region_initialized:
		_cache_group_palettes(_group)
		_region_initialized = true
		_group_blend = 1.0
		_ensure_layers()

	if not _supports_pan():
		_pan_t = 0.0
		_pan_target = 0.0
		_pan_direct = true
		_apply_pan_targets(0.0)
		if _group_blend >= 1.0 or DisplayServer.get_name() == "headless":
			_snap_current_to_targets()
		_push_shader_uniforms()
		if _decor != null:
			_decor.queue_redraw()
		return

	var clamped: float = clampf(fraction, 0.0, 1.0)
	_pan_direct = true
	_pan_t = clamped
	_pan_target = clamped
	_page = 1 if clamped >= 0.5 else 0
	_apply_pan_targets(clamped)
	if _group_blend >= 1.0 or DisplayServer.get_name() == "headless":
		_snap_current_to_targets()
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
	var active_pan: float = _pan_t if _supports_pan() else 0.0
	_sea_mat.set_shader_parameter("time_sec", _elapsed)
	_sea_mat.set_shader_parameter("pan_offset", active_pan * 0.52)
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
	if page == 1:
		# A brighter turquoise current leads the ship to the lens trials.
		return {
			"center": Color("#33c6c5"), "mid": Color("#1b82a4"),
			"deep": Color("#164581"), "vignette": Color("#092346"),
			"shoal": Color("#82e3d2"), "shift": Vector2(3.3, 1.72),
			"warmth": 0.30, "reef_accent": Color("#42bfa4"),
			"coral_accent": Color("#f6bf52"),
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
	var pan: float = _pan_t if _supports_pan() else 0.0

	# 1. Subtle underwater fish shadows swimming gently with restrained deep-sea parallax
	_draw_fish_shadows(canvas, sz, sc, pan)

	# 2. Compact, organic edge-cropped cream skerries strictly inside x in 0–4% / 96–100%, y in 20–72%
	_draw_edge_skerries(canvas, sz, sc, pan)

	# 3. Understated rounded shaded half-clouds + distant high mist wisp gliding with gentle parallax
	_draw_edge_half_clouds(canvas, sz, sc, pan)

	# 4. Two delicate soaring white seabirds with soft sea shadows strictly inside safe mid-band
	_draw_seabirds(canvas, sz, sc, pan)


func _draw_fish_shadows(canvas: Control, sz: Vector2, sc: float, pan: float) -> void:
	var seed_shift: float = float(_group + 2) * 3.45
	var col_fish: Color = Color(0.02, 0.20, 0.34, 0.15)
	var min_y: float = maxf(112.0, sz.y * 0.19)
	var max_y: float = minf(sz.y - 156.0, sz.y * 0.75)
	for i: int in range(_FISH_ANCHORS.size()):
		var anchor: Vector2 = _FISH_ANCHORS[i]
		var t: float = _elapsed * (0.18 + float(i) * 0.04) + seed_shift + float(i) * 2.2
		var base_u: float = fposmod(anchor.x - pan * (0.18 + float(i) * 0.04) + 0.08, 1.16) - 0.08
		var cx: float = base_u * sz.x + sin(t) * 38.0 * sc
		var cy: float = clampf(anchor.y * sz.y + cos(t * 0.72) * 22.0 * sc, min_y, max_y)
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
	_fish_buf[0] = pos + fwd * (len_px * 0.65)
	_fish_buf[1] = pos + fwd * (len_px * 0.12) + side * (len_px * 0.24)
	_fish_buf[2] = pos - fwd * (len_px * 0.45) + side * (len_px * 0.08)
	_fish_buf[3] = pos - fwd * (len_px * 0.88) + side * (len_px * (0.24 + wag))
	_fish_buf[4] = pos - fwd * (len_px * 0.64) + side * (len_px * wag * 0.4)
	_fish_buf[5] = pos - fwd * (len_px * 0.88) + side * (len_px * (-0.24 + wag))
	_fish_buf[6] = pos - fwd * (len_px * 0.45) - side * (len_px * 0.08)
	_fish_buf[7] = pos + fwd * (len_px * 0.12) - side * (len_px * 0.24)
	canvas.draw_colored_polygon(_fish_buf, col)


func _draw_edge_skerries(canvas: Control, sz: Vector2, sc: float, pan: float) -> void:
	# Compact rocky outcrops strictly along outer 0–4% / 96–100% horizontal borders and y in [21%..72%].
	# During continuous near-to-far sea pan on groups -1 and 0, near-sea skerries glide smoothly out
	# beyond the frame edge while far-sea skerries glide gently in, keeping open ocean clear in mid-pan.
	var y_lo: float = maxf(130.0, sz.y * 0.21)
	var y_hi: float = minf(sz.y - 175.0, sz.y * 0.72)

	if not _supports_pan():
		var variant: int = posmod((_group + 2) * 2, 4)
		if variant == 2:
			_draw_organic_skerry(canvas, Vector2(0.0, clampf(0.24 * sz.y, y_lo, y_hi)), 35.0 * sc, 1.0, 1, variant * 3)
			_draw_organic_skerry(canvas, Vector2(sz.x, clampf(0.68 * sz.y, y_lo, y_hi)), 39.0 * sc, -1.0, 0, variant * 3 + 1)
		else:
			_draw_organic_skerry(canvas, Vector2(0.0, clampf(0.66 * sz.y, y_lo, y_hi)), 36.0 * sc, 1.0, 0, variant * 3)
			_draw_organic_skerry(canvas, Vector2(sz.x, clampf(0.26 * sz.y, y_lo, y_hi)), 38.0 * sc, -1.0, 1, variant * 3 + 1)
		return

	var base_var: int = 0 if _group == -1 else 2
	var near_out: float = smoothstep(0.0, 0.44, pan)
	var far_in: float = smoothstep(0.56, 1.0, pan)

	# Near-sea skerries (page 0): sit cleanly at pan=0, recede gently behind the frame border as pan rises
	if near_out < 0.999:
		var r_nl: float = (36.0 if base_var == 0 else 35.0) * sc
		var r_nr: float = (40.0 if base_var == 0 else 39.0) * sc
		var y_nl: float = clampf((0.25 if base_var == 0 else 0.24) * sz.y, y_lo, y_hi)
		var y_nr: float = clampf((0.67 if base_var == 0 else 0.68) * sz.y, y_lo, y_hi)
		var k_nl: int = 0 if base_var == 0 else 1
		var k_nr: int = 1 if base_var == 0 else 0
		_draw_organic_skerry(canvas, Vector2(-near_out * r_nl * 1.55, y_nl), r_nl, 1.0, k_nl, base_var * 3)
		_draw_organic_skerry(canvas, Vector2(sz.x + near_out * r_nr * 1.55, y_nr), r_nr, -1.0, k_nr, base_var * 3 + 1)

	# Far-sea skerries (page 1): emerge gently from the frame borders as pan approaches 1
	if far_in > 0.001:
		var hide_f: float = 1.0 - far_in
		var f_var: int = base_var + 1
		var r_fl: float = (38.0 if base_var == 0 else 36.0) * sc
		var r_fr: float = (34.0 if base_var == 0 else 38.0) * sc
		var y_fl: float = clampf((0.68 if base_var == 0 else 0.66) * sz.y, y_lo, y_hi)
		var y_fr: float = clampf((0.24 if base_var == 0 else 0.26) * sz.y, y_lo, y_hi)
		var k_fl: int = 1 if base_var == 0 else 0
		var k_fr: int = 0 if base_var == 0 else 1
		_draw_organic_skerry(canvas, Vector2(-hide_f * r_fl * 1.55, y_fl), r_fl, 1.0, k_fl, f_var * 3)
		_draw_organic_skerry(canvas, Vector2(sz.x + hide_f * r_fr * 1.55, y_fr), r_fr, -1.0, k_fr, f_var * 3 + 1)


func _draw_organic_skerry(canvas: Control, edge_pt: Vector2, r: float, inward: float,
		kind: int, seed_id: int) -> void:
	var breath: float = 1.0 + sin(_elapsed * 1.15 + float(seed_id) * 1.5) * 0.025
	var p_main: Vector2 = edge_pt + Vector2(inward * r * 0.12, 0.0)
	var p_mid: Vector2 = edge_pt + Vector2(inward * r * 0.56, r * 0.62)
	var p_small: Vector2 = edge_pt + Vector2(inward * r * 0.68, -r * 0.44)

	# 1. Soft irregular shallow-water turquoise glow hugging the rocky cluster
	_lagoon_buf[0] = edge_pt + Vector2(-inward * 12.0, -r * 1.32)
	_lagoon_buf[1] = edge_pt + Vector2(inward * r * 0.85 * breath, -r * 0.96)
	_lagoon_buf[2] = edge_pt + Vector2(inward * r * 1.24 * breath, -r * 0.28)
	_lagoon_buf[3] = edge_pt + Vector2(inward * r * 1.12 * breath, r * 0.52)
	_lagoon_buf[4] = edge_pt + Vector2(inward * r * 0.88 * breath, r * 1.18)
	_lagoon_buf[5] = edge_pt + Vector2(-inward * 12.0, r * 1.38)
	canvas.draw_colored_polygon(_lagoon_buf, Color(0.32, 0.86, 0.84, 0.15))

	# Delicate short broken surf-foam highlight along outer edge of main rock
	_foam_buf[0] = edge_pt + Vector2(inward * r * 0.68 * breath, -r * 0.74)
	_foam_buf[1] = edge_pt + Vector2(inward * r * 0.98 * breath, -r * 0.14)
	_foam_buf[2] = edge_pt + Vector2(inward * r * 0.84 * breath, r * 0.58)
	canvas.draw_polyline(_foam_buf, Color(0.95, 0.995, 1.0, 0.30), maxf(1.5, r * 0.045), true)

	# 2. Three varied angular faceted cream rocks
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
	_fill_poly_ring(_rock6_buf, center + Vector2(rad * 0.08, rad * 0.10), rad * 1.04, rot, 0.18, seed_id)
	canvas.draw_colored_polygon(_rock6_buf, Color(0.46, 0.56, 0.58, 0.88))
	_fill_poly_ring(_rock6_buf, center, rad * 0.94, rot + 0.06, 0.16, seed_id)
	canvas.draw_colored_polygon(_rock6_buf, Color(0.87, 0.82, 0.70, 1.0))
	_fill_poly_ring(_rock5_buf, center + Vector2(-rad * 0.09, -rad * 0.09), rad * 0.64, rot - 0.10, 0.14, seed_id + 3)
	canvas.draw_colored_polygon(_rock5_buf, Color(0.97, 0.94, 0.86, 1.0))


func _fill_poly_ring(buf: PackedVector2Array, center: Vector2, rad: float, rot: float, jitter: float, seed_id: int) -> void:
	var sides: int = buf.size()
	var step: float = TAU / float(sides)
	for i: int in range(sides):
		var ang: float = rot + float(i) * step
		var w: float = 1.0 + sin(float(i * 3 + seed_id * 5) * 1.73) * jitter
		buf[i] = center + Vector2(cos(ang) * rad * w, sin(ang) * rad * w * 0.86)


func _draw_edge_half_clouds(canvas: Control, sz: Vector2, sc: float, pan: float) -> void:
	# Understated rounded shaded half-clouds along far left/right edges (strictly below top 98px and
	# far above bottom 140px). Gentle horizontal parallax shift adds airy depth without crossing islands.
	var base_y_l: float = clampf(0.19 * sz.y, 118.0, sz.y - 190.0)
	var base_y_r: float = clampf(0.20 * sz.y, 118.0, sz.y - 190.0)
	var pan_px_l: float = -pan * 34.0 * sc
	var pan_px_r: float = (1.0 - pan) * 28.0 * sc
	_draw_single_half_cloud(canvas, Vector2(sin(_elapsed * 0.11) * 14.0 * sc + pan_px_l, base_y_l), 86.0 * sc, 1.0, sc)
	_draw_single_half_cloud(canvas, Vector2(sz.x + sin(_elapsed * 0.11 + 1.9) * 14.0 * sc + pan_px_r, base_y_r), 92.0 * sc, -1.0, sc)

	# One ultra-light distant high mist cloud gliding gently across the upper open corridor during pan
	if _supports_pan():
		var wisp_u: float = fposmod(0.62 - pan * 0.28 + _elapsed * 0.0025 + float(_group + 2) * 0.19, 1.24) - 0.12
		var wisp_pos: Vector2 = Vector2(wisp_u * sz.x, clampf(0.185 * sz.y, 118.0, sz.y - 210.0))
		var rx: float = 54.0 * sc
		var ry: float = 19.0 * sc
		for i: int in range(_DISTANT_CLOUD_PTS.size()):
			var pt: Vector2 = _DISTANT_CLOUD_PTS[i]
			_distant_cloud_buf[i] = wisp_pos + Vector2(pt.x * rx, pt.y * ry)
		canvas.draw_colored_polygon(_distant_cloud_buf, Color(0.92, 0.98, 1.0, 0.10))


func _draw_single_half_cloud(canvas: Control, origin: Vector2, reach: float, inward: float, sc: float) -> void:
	var half_h: float = reach * 0.34
	var shade_off: Vector2 = Vector2(inward * 2.0 * sc, 6.0 * sc)
	for i: int in range(_CLOUD_PTS.size()):
		var pt: Vector2 = _CLOUD_PTS[i]
		var world_p: Vector2 = origin + Vector2(pt.x * reach * inward, pt.y * half_h)
		_cloud_buf[i] = world_p
		_cloud_shade_buf[i] = world_p + shade_off
	for i: int in range(_CLOUD_CREST_PTS.size()):
		var pt: Vector2 = _CLOUD_CREST_PTS[i]
		_cloud_crest_buf[i] = origin + Vector2(pt.x * reach * inward, pt.y * half_h)
	canvas.draw_colored_polygon(_cloud_shade_buf, Color(0.05, 0.22, 0.38, 0.10))
	canvas.draw_colored_polygon(_cloud_buf, Color(0.84, 0.94, 0.98, 0.17))
	canvas.draw_colored_polygon(_cloud_crest_buf, Color(1.0, 0.995, 0.97, 0.15))


func _draw_seabirds(canvas: Control, sz: Vector2, sc: float, pan: float) -> void:
	# 2 delicate curved white seabirds gliding calmly across the open mid-band sea with restrained parallax
	var bird_phase: float = float(_group + 2) * 1.3
	var min_y: float = maxf(114.0, sz.y * 0.19)
	var max_y: float = minf(sz.y - 165.0, sz.y * 0.72)
	for i: int in range(2):
		var bx0: float = 0.24 if i == 0 else 0.72
		var by0: float = 0.21 if i == 0 else 0.24
		var spd: float = 0.015 if i == 0 else 0.012
		var b_sc: float = (0.92 if i == 0 else 0.82) * sc
		var u: float = fposmod(bx0 + _elapsed * spd - pan * (0.24 + float(i) * 0.04) + bird_phase * 0.12, 1.24) - 0.12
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
	_bird_buf[0] = pos + Vector2(-span, fy + 2.6)
	_bird_buf[1] = pos + Vector2(-span * 0.60, -span * 0.22 + fy * 0.55)
	_bird_buf[2] = pos + Vector2(-span * 0.22, -span * 0.18 + fy * 0.20)
	_bird_buf[3] = pos + Vector2(0.0, 0.4)
	_bird_buf[4] = pos + Vector2(span * 0.22, -span * 0.18 + fy * 0.20)
	_bird_buf[5] = pos + Vector2(span * 0.60, -span * 0.22 + fy * 0.55)
	_bird_buf[6] = pos + Vector2(span, fy + 2.6)
	_bird_buf[7] = pos + Vector2(span * 0.56, -span * 0.06 + fy * 0.45)
	_bird_buf[8] = pos + Vector2(span * 0.18, -span * 0.02 + fy * 0.15)
	_bird_buf[9] = pos + Vector2(0.0, 2.3)
	_bird_buf[10] = pos + Vector2(-span * 0.18, -span * 0.02 + fy * 0.15)
	_bird_buf[11] = pos + Vector2(-span * 0.56, -span * 0.06 + fy * 0.45)
	canvas.draw_colored_polygon(_bird_buf, col)
