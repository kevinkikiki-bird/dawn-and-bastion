extends RefCounted
## Small painted storybook icons shared by both HUDs. No icon font or private glyphs.

const MILK: Color = Color("#fff9e6")
const INK: Color = Color("#244259")
const LEAF: Color = Color("#3fa87d")
const SUN: Color = Color("#ffd463")
const PEACH: Color = Color("#f9856a")

const OUTLINE: Color = Color("#4d2f22")
const GOLD_OUTLINE: Color = Color("#8f4f1f")
const GOLD_DEEP: Color = Color("#e3922c")
const GOLD_BRIGHT: Color = Color("#ffe07a")
const AZURE_DARK: Color = Color("#2b6f9e")
const AZURE_LIT: Color = Color("#54a6d8")
const CYAN_GLOW: Color = Color("#9beeff")
const CLOUD_LINE: Color = Color("#718fb2")
const CLOUD_SHADE: Color = Color("#c5d9ef")

const TREASURES_PATH: String = "res://ui/dawn/treasures.png"
const SUN_ATLAS_REGION: Rect2 = Rect2(1042.0, 526.0, 456.0, 438.0)

static var _treasures_tex: Texture2D = null
static var _treasures_loaded: bool = false


static func _get_treasures() -> Texture2D:
	if not _treasures_loaded:
		_treasures_loaded = true
		if ResourceLoader.exists(TREASURES_PATH):
			_treasures_tex = ResourceLoader.load(TREASURES_PATH) as Texture2D
	return _treasures_tex


static func dot(canvas: Control, p: Vector2, r: float, c: Color) -> void:
	canvas.draw_circle(p, r, c, true, -1, true)


static func stroke(canvas: Control, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	canvas.draw_line(a, b, color, width, true)
	dot(canvas, a, width * 0.5, color)
	dot(canvas, b, width * 0.5, color)


static func _oval(canvas: Control, p: Vector2, rx: float, ry: float, color: Color,
		angle: float = 0.0, steps: int = 18) -> void:
	var pts: PackedVector2Array = []
	for i: int in range(steps):
		var a: float = float(i) * TAU / float(steps)
		var v: Vector2 = Vector2(cos(a) * rx, sin(a) * ry)
		if not is_zero_approx(angle):
			v = v.rotated(angle)
		pts.append(p + v)
	canvas.draw_colored_polygon(pts, color)


static func _sparkle(canvas: Control, p: Vector2, r: float, color: Color) -> void:
	var pts: PackedVector2Array = []
	for i: int in range(8):
		var rad: float = r if (i % 2 == 0) else r * 0.30
		pts.append(p + Vector2.RIGHT.rotated(float(i) * PI * 0.25) * rad)
	canvas.draw_colored_polygon(pts, color)


static func _crescent_polygon(p: Vector2, r: float) -> PackedVector2Array:
	var path: PackedVector2Array = []
	for i: int in range(29):
		path.append(p + Vector2.RIGHT.rotated(0.22 + float(i) * 4.28 / 28.0) * r)
	for i: int in range(21):
		path.append(p + Vector2(0.56, -0.56) * r + Vector2.RIGHT.rotated(3.62 - float(i) * 2.54 / 20.0) * r * 0.85)
	return path


static func star(canvas: Control, p: Vector2, r: float, color: Color) -> void:
	# Softly rounded five-point star with warm playful tilt.
	var points: PackedVector2Array = []
	for i: int in range(10):
		var a: Vector2 = Vector2.UP.rotated(float(i) * PI / 5.0 + 0.14)
		points.append(p + a * r * (1.0 if i % 2 == 0 else 0.60))
	var smooth: PackedVector2Array = []
	for i: int in range(points.size()):
		var a: Vector2 = points[i].lerp(points[i - 1], 0.30)
		var b: Vector2 = points[i].lerp(points[(i + 1) % 10], 0.30)
		for j: int in range(5):
			var t: float = float(j) / 4.0
			smooth.append(a.lerp(points[i], t).lerp(points[i].lerp(b, t), t))
	canvas.draw_colored_polygon(smooth, color)


static func face(canvas: Control, p: Vector2) -> void:
	# Cute storybook smiling face with glossy eye catchlights and rosy oval cheeks.
	for side: int in [-1, 1]:
		var eye: Vector2 = p + Vector2(float(side) * 5.2, -0.2)
		_oval(canvas, eye, 1.85, 2.25, OUTLINE, 0.0, 12)
		dot(canvas, eye + Vector2(-0.55, -0.75), 0.72, MILK)
		_oval(canvas, p + Vector2(float(side) * 8.4, 3.0), 2.7, 1.65, Color(PEACH, 0.85), 0.0, 12)
	canvas.draw_arc(p + Vector2(0.0, 0.9), 2.9, 0.25, PI - 0.25, 14, OUTLINE, 1.6, true)


static func sun(canvas: Control, p: Vector2) -> void:
	# Reuses the painted smiling sun + fluffy clouds from tile #6 of `treasures.png`.
	var tex: Texture2D = _get_treasures()
	if tex != null:
		var draw_size: Vector2 = Vector2(67.0, 64.4)
		var rect: Rect2 = Rect2(p - draw_size * 0.5 + Vector2(2.0, 2.0), draw_size)
		canvas.draw_texture_rect_region(tex, rect, SUN_ATLAS_REGION, Color.WHITE, false, true)
		return
	# Crisp vector fallback if texture is unavailable.
	for j: int in range(10):
		var ray: Vector2 = Vector2.RIGHT.rotated(float(j) * TAU / 10.0 + 0.22)
		var outer: float = 24.5 if j % 2 == 0 else 22.0
		stroke(canvas, p + ray * 18.0, p + ray * outer, GOLD_OUTLINE, 5.2)
		stroke(canvas, p + ray * 18.0, p + ray * outer, SUN, 3.2)
	dot(canvas, p, 17.5, GOLD_OUTLINE)
	dot(canvas, p + Vector2(0.0, 1.2), 16.0, GOLD_DEEP)
	dot(canvas, p, 15.6, SUN)
	canvas.draw_arc(p, 12.2, 3.5, 4.65, 16, MILK, 2.2, true)
	face(canvas, p + Vector2(0.0, 1.0))
	cloud(canvas, p + Vector2(10.0, 15.0), MILK)


static func cloud(canvas: Control, p: Vector2, color: Color) -> void:
	# Fluffy layered storybook cloud with soft sky-slate rim and creamy top puffs.
	var rim_c: Color = CLOUD_LINE
	var shade_c: Color = CLOUD_SHADE
	stroke(canvas, p - Vector2(10.5, -0.5), p + Vector2(11.5, -0.5), rim_c, 11.4)
	dot(canvas, p - Vector2(5.5, 2.2), 7.6, rim_c)
	dot(canvas, p + Vector2(4.2, -4.0), 8.8, rim_c)
	dot(canvas, p + Vector2(10.5, -0.2), 5.6, rim_c)

	stroke(canvas, p - Vector2(10.2, -0.5), p + Vector2(11.2, -0.5), shade_c, 9.0)
	dot(canvas, p - Vector2(5.5, 2.0), 6.4, shade_c)
	dot(canvas, p + Vector2(4.2, -3.8), 7.6, shade_c)
	dot(canvas, p + Vector2(10.2, -0.2), 4.6, shade_c)

	stroke(canvas, p - Vector2(9.2, 0.6), p + Vector2(10.0, 0.6), color, 6.8)
	dot(canvas, p - Vector2(5.5, 2.7), 5.8, color)
	dot(canvas, p + Vector2(4.0, -4.6), 6.8, color)
	dot(canvas, p + Vector2(9.8, -0.8), 4.0, color)
	canvas.draw_arc(p + Vector2(3.6, -4.6), 4.8, 3.3, 5.1, 12, MILK, 1.6, true)


static func moon(canvas: Control, p: Vector2, r: float, color: Color) -> void:
	var is_dark: bool = color.get_luminance() < 0.35
	if is_dark or r < 17.0:
		# High-contrast small button crescent (e.g., daytime "开始第 1 夜" gold pill):
		# crisp dark ink silhouette with subtle warm inner highlight & sparkling star.
		var outer: PackedVector2Array = _crescent_polygon(p, r)
		canvas.draw_colored_polygon(outer, color)
		canvas.draw_arc(p, r * 0.72, 2.35, 3.85, 14, Color(MILK, 0.32), maxf(1.2, r * 0.10), true)
		var sp: Vector2 = p + Vector2(0.56, -0.44) * r
		_sparkle(canvas, sp, r * 0.42, color)
		dot(canvas, p + Vector2(0.24, -0.78) * r, maxf(1.3, r * 0.11), color)
		return

	# Rich storybook golden night emblem crescent matching the smiling sun's warmth & charm.
	dot(canvas, p, r * 1.18, Color(GOLD_BRIGHT, 0.13))
	canvas.draw_colored_polygon(_crescent_polygon(p, r + 1.9), GOLD_OUTLINE)
	canvas.draw_colored_polygon(_crescent_polygon(p + Vector2(0.0, 0.9), r), GOLD_DEEP)
	canvas.draw_colored_polygon(_crescent_polygon(p, r - 0.6), color.lerp(GOLD_BRIGHT, 0.35))
	canvas.draw_arc(p, r * 0.74, 2.25, 4.05, 18, MILK, 2.2, true)

	# Cozy serene smiling face tucked on the plump left belly of the crescent.
	var fp: Vector2 = p + Vector2(-r * 0.38, r * 0.14)
	canvas.draw_arc(fp + Vector2(-2.2, -1.6), 2.2, PI + 0.35, TAU - 0.35, 10, OUTLINE, 1.5, true)
	_oval(canvas, fp + Vector2(-3.8, 1.8), 2.3, 1.4, Color(PEACH, 0.85), 0.0, 10)
	canvas.draw_arc(fp + Vector2(0.6, 1.4), 2.2, 0.35, PI - 0.25, 10, OUTLINE, 1.4, true)

	# Sparkling golden star & twinkle dot nestled inside the crescent curve.
	var star_pos: Vector2 = p + Vector2(0.54, -0.46) * r
	_sparkle(canvas, star_pos, r * 0.44 + 1.2, GOLD_OUTLINE)
	_sparkle(canvas, star_pos, r * 0.44, GOLD_BRIGHT)
	dot(canvas, star_pos, r * 0.11, MILK)
	dot(canvas, p + Vector2(0.18, -0.82) * r, 2.0, MILK)


static func turret(canvas: Control, p: Vector2) -> void:
	# Cute rounded storybook Starlight Arrow Tower; crisp cocoa outline reads cleanly
	# inside mint-green buttons, cream-yellow buttons, boon medals, and dark headers.
	_oval(canvas, p + Vector2(0.0, 14.5), 14.2, 4.2, Color(INK, 0.24), 0.0, 14)

	# 1. Rounded stone base pedestal (warm outline -> stone shadow -> cream highlight)
	stroke(canvas, p + Vector2(-10.0, 12.2), p + Vector2(10.0, 12.2), OUTLINE, 9.0)
	stroke(canvas, p + Vector2(-9.6, 12.2), p + Vector2(9.6, 12.2), Color("#c9aa82"), 6.2)
	stroke(canvas, p + Vector2(-8.6, 11.2), p + Vector2(7.0, 11.2), Color("#f2e4c8"), 3.4)

	# 2. Stout rounded watchtower masonry shaft
	stroke(canvas, p + Vector2(0.0, 0.5), p + Vector2(0.0, 8.8), OUTLINE, 20.6)
	stroke(canvas, p + Vector2(0.6, 0.8), p + Vector2(0.6, 8.5), Color("#d7b58a"), 17.2)
	stroke(canvas, p + Vector2(-1.4, 0.8), p + Vector2(-1.4, 8.2), Color("#faf0da"), 14.8)
	stroke(canvas, p + Vector2(-4.8, 1.2), p + Vector2(-4.8, 7.6), MILK, 3.2)

	# Warm golden waist trim collar
	stroke(canvas, p + Vector2(-8.6, 9.2), p + Vector2(8.6, 9.2), GOLD_OUTLINE, 4.4)
	stroke(canvas, p + Vector2(-8.2, 9.0), p + Vector2(8.2, 9.0), GOLD_BRIGHT, 2.4)

	# Cute arched embrasure window with glowing cyan arrow crystal reflection
	stroke(canvas, p + Vector2(0.0, 3.0), p + Vector2(0.0, 7.2), OUTLINE, 5.4)
	stroke(canvas, p + Vector2(0.0, 3.4), p + Vector2(0.0, 7.0), INK, 3.6)
	dot(canvas, p + Vector2(-0.6, 3.4), 1.25, CYAN_GLOW)

	# 3. Playful fluttering coral pennant behind spire tip
	var flag_out: PackedVector2Array = [
		p + Vector2(0.0, -21.2),
		p + Vector2(13.2, -17.4),
		p + Vector2(0.0, -13.0),
	]
	canvas.draw_colored_polygon(flag_out, OUTLINE)
	var flag_in: PackedVector2Array = [
		p + Vector2(1.4, -19.6),
		p + Vector2(10.6, -17.2),
		p + Vector2(1.4, -14.6),
	]
	canvas.draw_colored_polygon(flag_in, PEACH)
	stroke(canvas, p + Vector2(2.6, -18.2), p + Vector2(7.6, -17.3), Color("#ffbf9e"), 1.5)

	# Spire mast
	stroke(canvas, p + Vector2(0.0, -19.8), p + Vector2(0.0, -11.5), OUTLINE, 3.4)

	# 4. Plump rounded sapphire conical roof with warm golden eaves trim
	var roof_out: PackedVector2Array = [
		p + Vector2(-14.6, -1.2),
		p + Vector2(0.0, -14.8),
		p + Vector2(14.6, -1.2),
	]
	canvas.draw_colored_polygon(roof_out, OUTLINE)
	stroke(canvas, roof_out[0], roof_out[2], OUTLINE, 5.4)
	dot(canvas, roof_out[1], 2.2, OUTLINE)

	var roof_fill: PackedVector2Array = [
		p + Vector2(-12.2, -2.0),
		p + Vector2(0.0, -12.8),
		p + Vector2(12.2, -2.0),
	]
	canvas.draw_colored_polygon(roof_fill, AZURE_DARK)
	var roof_lit: PackedVector2Array = [
		p + Vector2(-11.8, -2.0),
		p + Vector2(0.0, -12.6),
		p + Vector2(1.6, -2.0),
	]
	canvas.draw_colored_polygon(roof_lit, AZURE_LIT)
	stroke(canvas, p + Vector2(-7.8, -4.4), p + Vector2(-1.8, -10.0), CYAN_GLOW, 2.0)

	# Golden scalloped eaves trim & star badge
	stroke(canvas, p + Vector2(-12.4, -1.4), p + Vector2(12.4, -1.4), GOLD_OUTLINE, 4.4)
	stroke(canvas, p + Vector2(-11.8, -1.7), p + Vector2(11.8, -1.7), GOLD_BRIGHT, 2.4)
	star(canvas, p + Vector2(0.0, -5.8), 4.6, GOLD_OUTLINE)
	star(canvas, p + Vector2(0.0, -6.0), 3.6, GOLD_BRIGHT)

	# Glowing starlight finial crystal on top
	dot(canvas, p + Vector2(0.0, -19.8), 3.2, OUTLINE)
	dot(canvas, p + Vector2(0.0, -19.8), 2.1, CYAN_GLOW)
	dot(canvas, p + Vector2(-0.6, -20.4), 0.9, MILK)


static func farm(canvas: Control, p: Vector2) -> void:
	# Cute rounded Sunlit Spirit Farm (planter + lush green leaves + golden wheat + cheerful
	# miniature sunflower); strong cocoa outline & rich greens pop inside cream-yellow buttons.
	_oval(canvas, p + Vector2(0.0, 14.2), 14.8, 4.0, Color(OUTLINE, 0.22), 0.0, 14)

	# 1. Lush rounded emerald sprout leaves fanning behind the wheat
	stroke(canvas, p + Vector2(-2.0, 4.0), p + Vector2(-12.2, -3.5), OUTLINE, 10.6)
	stroke(canvas, p + Vector2(-2.2, 3.6), p + Vector2(-11.8, -3.4), Color("#267c5f"), 7.8)
	stroke(canvas, p + Vector2(-4.2, 2.0), p + Vector2(-11.4, -3.8), LEAF, 4.6)

	stroke(canvas, p + Vector2(2.0, 3.0), p + Vector2(12.4, -4.5), OUTLINE, 10.8)
	stroke(canvas, p + Vector2(2.2, 2.6), p + Vector2(12.0, -4.4), Color("#2d8c6a"), 8.0)
	stroke(canvas, p + Vector2(4.2, 1.0), p + Vector2(11.8, -4.8), Color("#6fd27d"), 4.4)

	# 2. Plump golden wheat stalks rising gracefully from the soil
	for sx: float in [-5.6, 5.6]:
		var tilt: float = sx * 0.25
		stroke(canvas, p + Vector2(sx * 0.55, 6.0), p + Vector2(sx + tilt, -10.5), OUTLINE, 6.8)
		stroke(canvas, p + Vector2(sx * 0.55, 5.8), p + Vector2(sx + tilt, -10.4), GOLD_DEEP, 4.2)
		stroke(canvas, p + Vector2(sx * 0.65 - 0.5, 2.5), p + Vector2(sx + tilt - 0.5, -10.2), GOLD_BRIGHT, 2.2)

	# 3. Cheerful central miniature sunflower with warm orange-gold petals
	var fc: Vector2 = p + Vector2(0.0, -7.8)
	stroke(canvas, p + Vector2(0.0, 6.5), fc + Vector2(0.0, 3.5), OUTLINE, 5.2)
	stroke(canvas, p + Vector2(0.0, 6.2), fc + Vector2(0.0, 3.5), Color("#2f8e68"), 2.8)
	for j: int in range(8):
		var a: float = float(j) * TAU / 8.0 + 0.2
		var dir: Vector2 = Vector2.RIGHT.rotated(a)
		_oval(canvas, fc + dir * 6.0, 3.8, 2.7, OUTLINE, a, 10)
	for j: int in range(8):
		var a: float = float(j) * TAU / 8.0 + 0.2
		var dir: Vector2 = Vector2.RIGHT.rotated(a)
		_oval(canvas, fc + dir * 5.8, 2.9, 1.9, Color("#f29d27") if j % 2 == 0 else GOLD_BRIGHT, a, 10)
	dot(canvas, fc, 4.5, OUTLINE)
	dot(canvas, fc, 3.5, Color("#6e3b1e"))
	dot(canvas, fc + Vector2(-1.1, -1.1), 1.15, Color("#d48e54"))

	# 4. Rounded cozy wooden planter trough & rich soil rim at foot
	stroke(canvas, p + Vector2(-10.5, 11.2), p + Vector2(10.5, 11.2), OUTLINE, 11.2)
	stroke(canvas, p + Vector2(-10.0, 11.2), p + Vector2(10.0, 11.2), Color("#9d542f"), 8.4)
	stroke(canvas, p + Vector2(-12.2, 7.6), p + Vector2(12.2, 7.6), OUTLINE, 7.8)
	stroke(canvas, p + Vector2(-11.8, 7.6), p + Vector2(11.8, 7.6), Color("#ce7e44"), 5.0)
	stroke(canvas, p + Vector2(-10.8, 6.7), p + Vector2(9.6, 6.7), Color("#efb170"), 2.1)
	stroke(canvas, p + Vector2(-8.4, 5.2), p + Vector2(8.4, 5.2), Color("#59321b"), 2.8)

	# Tiny bright sunlit sprout sparkle
	_sparkle(canvas, p + Vector2(-11.5, -12.0), 3.6, MILK)


static func coin(canvas: Control, p: Vector2, r: float) -> void:
	# Polished golden coin with warm chestnut outline, bright rim gleam & embossed star.
	var rim_w: float = clampf(r * 0.17, 1.2, 2.2)
	dot(canvas, p + Vector2(0.0, r * 0.14), r + rim_w * 0.75, GOLD_OUTLINE)
	dot(canvas, p, r + rim_w * 0.65, GOLD_OUTLINE)
	dot(canvas, p + Vector2(0.0, r * 0.13), r * 0.96, Color("#c97324"))
	dot(canvas, p, r * 0.94, SUN)
	canvas.draw_arc(p, r * 0.74, 0.0, TAU, 32, GOLD_DEEP, maxf(1.1, r * 0.13), true)
	canvas.draw_arc(p, r * 0.74, PI * 0.95, 4.95, 16, MILK, maxf(1.1, r * 0.13), true)
	star(canvas, p, r * 0.62, Color("#c27020"))
	if r >= 10.0:
		star(canvas, p + Vector2(-0.5, -0.5), r * 0.44, GOLD_BRIGHT)
