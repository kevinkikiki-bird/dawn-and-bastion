extends Control
## Painted compass and light-weight edge controls leave the center for the island.

signal rotate(direction: int)
signal deploy
signal action

const Art = preload("res://scripts/defense/island_icons.gd")
const Trial = preload("res://scripts/defense/defense_trial.gd")
const Layout = preload("res://scripts/defense/defense_layout.gd")
const INK: Color = Color("#244259")
const GLASS: Color = Color("#153e52ef")
const CREAM: Color = Color("#fff8df")
const MUTED: Color = Color("#c4e9e5")
const GOLD: Color = Color("#ffdb87")
const MINT: Color = Color("#a1edd7")
const RED: Color = Color("#ffa393")
enum ActionIcon { PLAY, STOP, NIGHT, FAST }

var trial: Trial
var selected: int = -1
var quadrant: int = 0
var coverage: int = 0
var preview: bool = false
var inspecting: bool = false
var _notice: String = ""
var _notice_left: float = 0.0
var _left: Button
var _right: Button
var _place: Button
var _main: Button
var _held: Button
var _fade: GradientTexture2D
var _bearing: float = 0.0
var _action_icon: ActionIcon = ActionIcon.PLAY


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade = GradientTexture2D.new()
	_fade.width = 4
	_fade.height = 256
	_fade.fill_to = Vector2.DOWN
	_fade.gradient = Gradient.new()
	_fade.gradient.offsets = PackedFloat32Array([0, 0.38, 0.78, 1.0])
	_fade.gradient.colors = PackedColorArray([Color("#0c2d40ec"), Color("#14394bd2"), Color("#143e4934"), Color("#0c333f00")])
	_left = _button("Left", "左" if OS.has_feature("mobile") else "Q", GLASS, CREAM)
	_right = _button("Right", "右" if OS.has_feature("mobile") else "E", GLASS, CREAM)
	_place = _button("Deploy", "部署箭塔", MINT, INK)
	_main = _button("Trial", "开始试守", GOLD, INK)
	_left.pressed.connect(func() -> void: rotate.emit(-1))
	_right.pressed.connect(func() -> void: rotate.emit(1))
	_place.pressed.connect(func() -> void: deploy.emit())
	_main.pressed.connect(func() -> void: action.emit())
	_left.draw.connect(_chevron.bind(_left, -1.0))
	_right.draw.connect(_chevron.bind(_right, 1.0))
	_main.draw.connect(_advance_icon)
	resized.connect(_arrange)
	_arrange()
	refresh()


func _style(fill: Color, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.corner_detail = 12
	style.shadow_color = Color("#01172450")
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 3)
	return style


func _button(id: String, caption: String, fill: Color, ink: Color) -> Button:
	var button: Button = Button.new()
	button.name = id
	button.focus_mode = FOCUS_NONE
	button.text = caption
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 18)
	var turn: bool = id in ["Left", "Right"]
	var go: bool = id == "Trial"
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var tint: Color = fill
		if state == "hover":
			tint = fill.lightened(0.12)
		elif state == "pressed":
			tint = fill.darkened(0.15)
		elif state == "disabled":
			tint = Color("#abd1d6")
		var style: StyleBoxFlat = _style(tint, 30)
		if turn:
			style.content_margin_left = 20 if id == "Left" else 0
			style.content_margin_right = 20 if id == "Right" else 0
			style.bg_color = Color(CREAM, 0.12 if state == "hover" else 0.0)
			style.shadow_size = 0
		else:
			style.border_width_top = 1 if state != "pressed" else 0
			style.border_width_bottom = 4 if state != "pressed" else 0
			style.border_color = tint.darkened(0.20)
			style.content_margin_bottom = 4
			style.shadow_size = 8
			style.shadow_color = Color("#031a2960")
		if go:
			style.content_margin_left = 32
		if state == "pressed":
			style.shadow_size = 0
		button.add_theme_stylebox_override(state, style)
		if state != "normal":
			button.add_theme_color_override("font_" + state + "_color", ink if state != "disabled" else Color("#426177"))
	button.add_theme_color_override("font_color", ink)
	_watch_press(button)
	button.button_down.connect(_scale_button.bind(button, 0.94))
	button.button_up.connect(_scale_button.bind(button, 1.0))
	add_child(button)
	return button


func _watch_press(button: Button) -> void:
	button.button_down.connect(func() -> void: _held = button)
	button.button_up.connect(func() -> void:
		if _held == button:
			_held = null)


func cancel_press() -> void:
	# Godot 4.3 can turn a held button into a click as its viewport is
	# hidden. Reset the pending click before changing what it would do.
	if _held == null:
		return
	var button := _held
	_held = null
	if not button.disabled:
		button.disabled = true
		button.disabled = false
	if button.has_meta("press"):
		_scale_button(button, 1.0)


func _scale_button(button: Button, factor: float) -> void:
	button.pivot_offset = button.size * 0.5
	if button.has_meta("press"):
		var previous: Tween = button.get_meta("press") as Tween
		if previous.is_valid():
			previous.kill()
	var tween: Tween = button.create_tween()
	button.set_meta("press", tween)
	tween.tween_property(button, "scale", Vector2.ONE * factor, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _chevron(button: Button, direction: float) -> void:
	var p: Vector2 = button.size * 0.5 + Vector2(direction * 13, 0)
	var color: Color = MINT if not button.disabled else Color(MUTED, 0.4)
	for y: int in [-1, 1]:
		Art.stroke(button, p + Vector2(direction * 3, 0), p + Vector2(-direction * 4, y * 7), color, 4)


func _advance_icon() -> void:
	var p: Vector2 = Vector2(32, _main.size.y * 0.5 - 2)
	if _action_icon == ActionIcon.NIGHT:
		Art.moon(_main, p, 13.8, INK)
	elif _action_icon == ActionIcon.STOP:
		var stop: StyleBoxFlat = _style(INK, 5)
		stop.shadow_size = 0
		_main.draw_style_box(stop, Rect2(p - Vector2(8, 8), Vector2(16, 16)))
	else:
		var count: int = 2 if _action_icon == ActionIcon.FAST else 1
		for i: int in range(count):
			var start: Vector2 = p + Vector2(i * 10 - (count - 1) * 5, 0)
			_main.draw_colored_polygon([start + Vector2(-5, -8), start + Vector2(6, 0), start + Vector2(-5, 8)], INK)
	# Subtle upper-rim sunlit highlight & sparkle flourish inside main CTA pill
	_main.draw_line(Vector2(26, 4), Vector2(_main.size.x - 26, 4), Color(CREAM, 0.52), 1.6, true)
	_star(_main, Vector2(_main.size.x - 19, 16), 4.8, CREAM)
	Art.dot(_main, Vector2(_main.size.x - 23, 23), 1.4, CREAM)


static func _key_badge(canvas: Control, center: Vector2, key_label: String, dark_bg: bool = true) -> void:
	if OS.has_feature("mobile"):
		return
	var font: Font = canvas.get_theme_default_font()
	var w: float = maxf(20.0, font.get_string_size(key_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 10.0)
	var h: float = 17.0
	var pill: StyleBoxFlat = StyleBoxFlat.new()
	pill.bg_color = Color("#133749", 0.72) if dark_bg else Color(CREAM, 0.78)
	pill.border_color = Color(CREAM, 0.35) if dark_bg else Color(INK, 0.28)
	pill.set_border_width_all(1)
	pill.set_corner_radius_all(6)
	canvas.draw_style_box(pill, Rect2(center - Vector2(w * 0.5, h * 0.5), Vector2(w, h)))
	canvas.draw_string(font, center + Vector2(-w * 0.5, 4.0), key_label,
		HORIZONTAL_ALIGNMENT_CENTER, w, 11, CREAM if dark_bg else INK)


func set_side_inset(inset: float) -> void:
	offset_left = inset
	offset_right = -inset
	queue_redraw()


func _arrange() -> void:
	if _main == null:
		return
	_left.position = Vector2(30, size.y - 81)
	_right.position = Vector2(174, size.y - 81)
	_main.position = Vector2(size.x - 226, size.y - 86)
	_place.position = Vector2(size.x * 0.5 + 77, size.y - 88)
	_left.size = Vector2(74, 48)
	_right.size = Vector2(74, 48)
	_main.size = Vector2(196, 59)
	_place.size = Vector2(162, 60)
	_left.tooltip_text = "向左旋转  Q"
	_right.tooltip_text = "向右旋转  E"
	queue_redraw()


func refresh() -> void:
	var planning: bool = trial.phase == Trial.Phase.PLAN
	_place.visible = planning and selected >= 0
	_place.disabled = preview or (selected not in trial.built and trial.built.size() >= Trial.SLOTS)
	_place.text = "撤回箭塔" if selected in trial.built else ("名额已满" if trial.built.size() == Trial.SLOTS else "部署箭塔")
	_main.disabled = preview
	_action_icon = ActionIcon.STOP if trial.phase == Trial.Phase.DEFEND else ActionIcon.PLAY
	_main.text = ["开始试守", "结束试守", "重新布防"][trial.phase]
	_main.tooltip_text = "空格键开始试守" if planning else "保留当前阵型，返回布防"
	queue_redraw()


func notify_player(message: String, duration: float = 2.0) -> void:
	_notice = message
	_notice_left = duration
	queue_redraw()


func set_bearing(yaw: float) -> void:
	if not is_equal_approx(_bearing, yaw):
		_bearing = yaw
		queue_redraw()


func _process(delta: float) -> void:
	if _notice_left > 0.0:
		_notice_left -= delta
		if _notice_left <= 0.0:
			queue_redraw()


func _text(where: Vector2, caption: String, font_size: int, color: Color,
		width: float = -1, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font: Font = get_theme_default_font()
	draw_string(font, where + Vector2(0, 2), caption, align, width, font_size, Color("#00111c75"))
	draw_string(font, where, caption, align, width, font_size, color)


func _draw() -> void:
	if _main == null:
		return
	_frame("旋转守路", "%s  ·  Q%d" % [Layout.ROADS[quadrant], quadrant], "star")
	_stat(0, "星核", str(trial.core_hp()), "core", MINT if trial.leaks == 0 else RED)
	_stat(1, "箭塔", "%d / %d" % [trial.built.size(), Trial.SLOTS], "tower", GOLD)
	_stat(2, "拦截", "%d / %d" % [trial.kills, Trial.COUNT], "bolt", CREAM)
	var message: String = _notice if _notice_left > 0 else ""
	if preview and not inspecting and message.is_empty():
		message = "松开后继续试守" if trial.phase == Trial.Phase.DEFEND else "落定后切换路线"
	_toast(message)
	_draw_tray()


func _frame(title: String, subtitle: String, emblem: String, badge: Texture2D = null) -> void:
	# Extend both fades across the sea behind the safe margins.
	var span := size.x + 2.0 * offset_left
	draw_texture_rect(_fade, Rect2(-offset_left, 0, span, 163), false)
	draw_set_transform(Vector2(-offset_left, size.y), PI)
	draw_texture_rect(_fade, Rect2(-span, 0, span, 148), false)
	draw_set_transform(Vector2.ZERO)
	var p: Vector2 = Vector2(65, 59)
	if badge != null:
		draw_texture_rect(badge, Rect2(p - Vector2(35, 35), Vector2(70, 70)), false)
	elif emblem == "sun":
		Art.sun(self, p)
	elif emblem == "moon":
		Art.moon(self, p, 21, GOLD)
		Art.cloud(self, p + Vector2(12, 16), CREAM)
	else:
		Art.star(self, p + Vector2(0, 3), 31, Color("#ea9252"))
		Art.star(self, p, 31, GOLD)
		Art.face(self, p + Vector2.DOWN)
	_star(self, p + Vector2(25, -18), 5.7, CREAM)
	Art.dot(self, p + Vector2(-23, 14), 2, MINT)
	_text(Vector2(108, 59), title, _title_size(title), CREAM)
	_text(Vector2(109, 84), subtitle, 16, MUTED)
	_compass()


func _title_size(title: String) -> int:
	return 22 if title.length() > 5 else 26


func _compass() -> void:
	var p: Vector2 = Vector2(139, size.y - 57)
	# Subtle marine astrolabe dial backing
	draw_circle(p, 25.0, Color("#0d2c3d", 0.52), true, -1, true)
	draw_arc(p, 24.5, 0, TAU, 64, Color(GOLD, 0.35), 1.4, true)
	draw_arc(p, 20.0, 0, TAU, 48, Color(MUTED, 0.34), 1.0, true)
	for i: int in range(4):
		var cp: Vector2 = p + Vector2.RIGHT.rotated(i * PI / 2.0) * 23.0
		draw_circle(cp, 2.8 if i == 3 else 2.2, GOLD if i == 3 else MINT, true, -1, true)
	var needle: Vector2 = Vector2.UP.rotated(-deg_to_rad(_bearing)) * 17.5
	var side: Vector2 = needle.orthogonal() * 0.28
	draw_colored_polygon([p - side, p + needle, p + side], GOLD)
	draw_colored_polygon([p - side, p - needle, p + side], Color(CREAM, 0.78))
	draw_circle(p, 3.2, INK, true, -1, true)
	draw_circle(p, 1.4, CREAM, true, -1, true)
	_text(Vector2(p.x - 16, p.y + 39), "Q%d" % quadrant, 11, Color(MUTED, 0.85), 32, HORIZONTAL_ALIGNMENT_CENTER)


static func _star(canvas: Control, center: Vector2, radius: float, color: Color) -> void:
	# The first and last frames of a sparkle can collapse to one pixel.
	if radius < 0.5:
		return
	var points: PackedVector2Array = []
	for n: int in range(8):
		points.append(center + Vector2.RIGHT.rotated(n * PI / 4.0) * radius * (1 if n % 2 == 0 else 0.29))
	canvas.draw_colored_polygon(points, color)


static func _icon(canvas: Control, kind: String, p: Vector2, c: Color) -> void:
	match kind:
		"coin":
			Art.coin(canvas, p, 13)
			_star(canvas, p + Vector2(10, -10), 5, CREAM)
		"core":
			var a: Vector2 = p - Vector2(0, 15)
			var b: Vector2 = p - Vector2(12, 2)
			var d: Vector2 = p + Vector2(12, -2)
			var e: Vector2 = p + Vector2(0, 15)
			# Crisp storybook outline around luminous Star Core gem
			canvas.draw_colored_polygon([a + Vector2(0, -1.6), b + Vector2(-1.8, 0), e + Vector2(0, 1.8), d + Vector2(1.8, 0)], Color("#143248"))
			canvas.draw_colored_polygon([a, b, e, d], c)
			canvas.draw_colored_polygon([b, p, e], c.darkened(0.24))
			canvas.draw_colored_polygon([a, b, p], c.lightened(0.62))
			canvas.draw_colored_polygon([d, p, e], c.darkened(0.40))
			_star(canvas, p + Vector2(9, -10), 4.6, CREAM)
		"tower":
			Art.turret(canvas, p)
		"farm":
			Art.farm(canvas, p)
		"bolt":
			var end: Vector2 = p + Vector2(10, -10)
			canvas.draw_line(p + Vector2(-9, 9), end, Color("#143248"), 5.2, true)
			canvas.draw_line(p + Vector2(-9, 9), end, c, 2.8, true)
			canvas.draw_colored_polygon([end, p + Vector2(7, 1), p - Vector2(1, 7)], c)
			canvas.draw_polyline([p + Vector2(-10, 1), p + Vector2(-10, 10), p + Vector2(-1, 10)], c, 2.5, true)
			_star(canvas, p + Vector2(-8, -8), 4.2, GOLD)
		_:
			Art.star(canvas, p + Vector2(0, 1.5), 17.5, Color("#b67a32"))
			Art.star(canvas, p, 16.5, c)
			_star(canvas, p + Vector2(12, -10), 5.0, GOLD)
			_star(canvas, p + Vector2(-9, 9), 3.8, c)


func _stat(slot: int, label: String, value: String, kind: String, tint: Color) -> void:
	var x: float = size.x - 368 + slot * 116
	_icon(self, kind, Vector2(x + 5, 60), tint)
	_text(Vector2(x + 28, 52), label, 13, MUTED)
	_text(Vector2(x + 28, 80), value, 23, RED if (kind == "core" and tint == RED) else CREAM)


func _toast(message: String) -> void:
	if message.is_empty():
		return
	var mid: float = size.x * 0.5
	var font: Font = get_theme_default_font()
	var w: float = clampf(font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 76.0, 260.0, 440.0)
	var box: StyleBoxFlat = _style(Color("#103246dc"), 21)
	box.border_color = Color(GOLD, 0.55)
	box.set_border_width_all(1)
	draw_style_box(box, Rect2(mid - w * 0.5, 95, w, 40))
	for s: float in [-1.0, 1.0]:
		_star(self, Vector2(mid + s * (w * 0.5 - 20.0), 115.0), 4.5, GOLD)
	_text(Vector2(mid - w * 0.5 + 16.0, 121.0), message, 16, GOLD, w - 32.0, HORIZONTAL_ALIGNMENT_CENTER)


func _tray(title: String, note: String, width: float, colored: Color = CREAM) -> void:
	var top: float = size.y - 99.0
	var left: float = (size.x - width) * 0.5
	var font: Font = get_theme_default_font()
	if _place.visible:
		var max_w: float = maxf(180.0, _place.position.x - left - 16.0)
		var t_px: int = 21
		while t_px > 16 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, t_px).x > max_w:
			t_px -= 1
		var n_px: int = 16
		while n_px > 12 and font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, n_px).x > max_w:
			n_px -= 1
		_text(Vector2(left, top + 34), title, t_px, colored)
		_text(Vector2(left, top + 62), note, n_px, MUTED)
	else:
		var mid: float = size.x * 0.5
		var px: int = 21
		var limit: float = minf(width, size.x - 880.0)
		while px > 15 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > limit:
			px -= 1
		var span: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2 + 20
		for direction: float in [-1.0, 1.0]:
			var p: Vector2 = Vector2(mid + direction * span, top + 28)
			_star(self, p, 5, GOLD)
			Art.dot(self, p + Vector2(direction * 12, 0), 2, CREAM)
		_text(Vector2(left, top + 36), title, px, colored, width, HORIZONTAL_ALIGNMENT_CENTER)
		_text(Vector2(left, top + 65), note, 16, MUTED, width, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_tray() -> void:
	var caption: String
	var note: String
	var color: Color = CREAM
	if trial.phase == Trial.Phase.REPORT:
		caption = "全部拦截" if trial.leaks == 0 else "试守结束   ·   漏过 %d 只" % trial.leaks
		note = "保留原有阵型，换个视角再试一次"
		color = MINT if trial.leaks == 0 else GOLD
	elif selected >= 0:
		var kind: String = "疾风箭塔" if selected in trial.built else "空台座"
		caption = "%d   %s  ·  %s" % [selected + 1, Layout.NAMES[selected], kind]
		note = "水平射程 %.1f 格   ·   路线覆盖 %d%%" % [Layout.RADIUS, coverage]
		if trial.phase == Trial.Phase.DEFEND:
			note += "    试守中"
	elif trial.phase == Trial.Phase.DEFEND:
		caption = "试守中   ·   已出发 %d / %d" % [trial.spawned, Trial.COUNT]
		note = "转动分流   ·   已过岔口的怪物沿原路前进"
		for enemy: Trial.Enemy in trial.enemies:
			if enemy.actor.needs_portal:
				note = "断桥传送   ·   从紫门落下，在原桥对岸的青门出来"
				break
	elif not trial.built.is_empty():
		caption = "已部署 %d 座箭塔   ·   合计覆盖 %d%%" % [trial.built.size(), coverage]
		note = "金点是箭塔能打到的路段，旋转岛屿比较路线"
	else:
		caption = "转动视角，让桥口对齐"
		note = "左右拖动转桥，上滑按住俯看石阶" if OS.has_feature("mobile") else "左右拖动或按 Q / E 转桥，上滑按住俯看石阶"
	if inspecting:
		caption = "俯看石阶"
		note = "松手回到原视角，路线保持不变"
	_tray(caption, note, 510, color)
