extends CanvasLayer
## System Back is a reversible action. Exiting a run requires a separate tap.
signal leave

const Hud = preload("res://scripts/defense/defense_hud.gd")
var _exit: Button
var _resume: Button
var _exiting := false


func _ready() -> void:
	layer = 20
	process_mode = PROCESS_MODE_ALWAYS
	hide()
	var shade := ColorRect.new()
	shade.color = Color("#021d30cd")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := Control.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	shade.add_child(center)
	_label(center, "守岛暂停中", -117, 36, Hud.CREAM)
	_label(center, "通关星级和无尽纪录会保留，退出后本局阵型会清空。", -50, 19, Hud.MUTED)
	_exit = _button(center, "退出游戏", -215, Color("#24526a"), Hud.CREAM)
	_resume = _button(center, "继续守岛", 15, Hud.MINT, Hud.INK)
	_exit.pressed.connect(_quit)
	_resume.pressed.connect(resume)


func _label(parent: Node, caption: String, y: int, height: int, ink: Color) -> void:
	var label := Label.new()
	label.text = caption
	label.position = Vector2(-335, y)
	label.size = Vector2(670, 54)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", height)
	label.add_theme_color_override("font_color", ink)
	parent.add_child(label)


func _button(parent: Node, caption: String, x: int, color: Color, ink: Color) -> Button:
	var button := Button.new()
	button.position = Vector2(x, 38)
	button.size = Vector2(200, 65)
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 22)
	for state: String in ["normal", "hover", "pressed"]:
		var bg := StyleBoxFlat.new()
		bg.bg_color = color.darkened(0.12) if state == "pressed" else color
		bg.set_corner_radius_all(33)
		bg.corner_detail = 14
		bg.border_width_bottom = 1 if state == "pressed" else 4
		bg.border_color = color.darkened(0.3)
		button.add_theme_stylebox_override(state, bg)
		button.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", ink)
	parent.add_child(button)
	return button


func present() -> void:
	if visible:
		return
	get_tree().paused = true
	show()


func resume() -> void:
	if not visible or _exiting:
		return
	_disarm()
	hide()
	get_tree().paused = false


func _quit() -> void:
	if not _exiting and visible:
		_exiting = true
		leave.emit()


func _disarm() -> void:
	for button: Button in [_exit, _resume]:
		if button and button.button_pressed:
			button.disabled = true
			button.disabled = false


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_disarm()


func _input(event: InputEvent) -> void:
	if visible and event.is_canceled():
		_disarm()
