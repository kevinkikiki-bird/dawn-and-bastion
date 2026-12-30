extends Button
## The note lives alongside the two mode tabs, outside the rotating viewport.
const Score = preload("res://scripts/audio/island_score.gd")
const Hud = preload("res://scripts/defense/defense_hud.gd")
var _score: Score


func _init(score: Score) -> void:
	_score = score
	name = "Music"
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	mouse_force_pass_scroll_events = false
	flat = true
	size = Vector2(48, 48)
	position = Vector2(392, 3)
	for state: String in ["normal", "hover", "pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	pressed.connect(score.toggle)
	score.changed.connect(_refresh)


func _refresh() -> void:
	if _score.cue < 0:
		return
	var volume := "静音" if _score.muted else "%d%%" % (_score.level * 10)
	tooltip_text = "♪  %s  ·  %s\n点击或按 K 开关音乐，滚轮调音量" % [Score.TITLES[_score.cue], volume]
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_score.adjust(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			accept_event()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var color: Color = Hud.MINT if _score.cue == Score.Cue.DAWN else Hud.GOLD
	if _score.cue == Score.Cue.NIGHT:
		color = Color("#c8ccff")
	var hovered: bool = is_hovered()
	draw_circle(center, 20.5, Color("#113447", 0.52 if hovered else 0.28), true, -1, true)
	draw_arc(center, 20.0, 0.0, TAU, 36, Color(Hud.CREAM, 0.14 if not hovered else 0.24), 1.2, true)
	if not _score.muted:
		draw_arc(center, 20.0, -PI * 0.5, -PI * 0.5 + TAU * _score.level / 10.0, 40,
			Color(color, 0.96 if hovered else 0.45), 2.2 if hovered else 1.6, true)
	if _score.muted:
		color = Color("#adc1cb")
	var scale_factor: float = 0.88 if button_pressed else (1.06 if hovered else 1.0)
	draw_set_transform(center, 0, Vector2.ONE * scale_factor)
	draw_polyline([Vector2(-5, 9), Vector2(-5, -7), Vector2(9, -10), Vector2(9, 6)], color, 3, true)
	draw_line(Vector2(-5, -5), Vector2(9, -8), color, 3, true)
	for p: Vector2 in [Vector2(-8, 9), Vector2(6, 6)]:
		draw_circle(p, 4.5, color, true, -1, true)
	if _score.muted:
		draw_line(Vector2(-12, -12), Vector2(12, 12), Color("#183f54"), 6, true)
		draw_line(Vector2(-12, -12), Vector2(12, 12), Hud.CREAM, 2.4, true)
	else:
		Hud._star(self, Vector2(-12, -9), 4.0, Hud.CREAM)
