extends "res://ui/dawn/relic_display.gd"
## Floating treasures. Artwork and input share the same button, so the
## illustrated item, its name, the two effects and key hint are all clickable.
signal picked(index: int)

const ITEM_SIZE: Vector2 = Vector2(302, 384)
const REVEAL_GUARD: float = 0.25
var _buttons: Array[Button] = []
var _info: String
var _upcoming: Dictionary = {}
var _offers: Array[StringName] = []
var _focus: Array[float] = [0.0, 0.0, 0.0]


func _ready() -> void:
	super()
	for i: int in range(3):
		var button: Button = _item_button("Gift%d" % i, ITEM_SIZE)
		button.draw.connect(_draw_item.bind(button, i))
		button.pressed.connect(request_pick.bind(i))
		_buttons.append(button)
	resized.connect(_arrange)
	_arrange()


func _arrange() -> void:
	_cancel_press()
	# Late in an endless run, only one or two unclaimed gifts may remain.
	var middle: float = (_offers.size() - 1) * 0.5
	for i: int in range(_buttons.size()):
		_buttons[i].position = size * 0.5 + Vector2((i - middle) * 330 - ITEM_SIZE.x * 0.5, -146)
	queue_redraw()


func present(battle: Campaign) -> void:
	if battle.offers.is_empty():
		hide()
		_offers.clear()
		_upcoming.clear()
		return
	if visible and _offers == battle.offers:
		return
	_age = 0.0
	_info = "第 %d 夜守卫成功，收获 %d 金币" % [battle.night - 1, battle.dawn_income]
	_offers = battle.offers.duplicate()
	# Refresh once at dawn. Forecast the real next wave, merging duplicate
	# species from consecutive groups and from different entrances.
	_upcoming.clear()
	for lane: Dictionary in battle.stage.forecast(battle.night):
		for kind: StringName in lane:
			_upcoming[kind] = _upcoming.get(kind, 0) + lane[kind]
	for i: int in range(_buttons.size()):
		_focus[i] = 0.0
		# A press that started during the reveal must not select on release.
		_buttons[i].disabled = true
		_buttons[i].visible = i < _offers.size()
	_arrange()
	show()


func request_pick(index: int) -> void:
	if visible and index >= 0 and index < _offers.size() and not _buttons[index].disabled:
		picked.emit(index)


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	for i: int in range(_buttons.size()):
		var button: Button = _buttons[i]
		if button.disabled and _age >= REVEAL_GUARD:
			button.disabled = false
		_focus[i] = move_toward(_focus[i], 1.0 if button.is_hovered() else 0.0, delta * 6.0)
		button.queue_redraw()
	queue_redraw()


func _draw() -> void:
	if _offers.is_empty():
		return
	_sky("破晓赐福", _info)
	var mid: Vector2 = size * 0.5
	var x := mid.x - (68.0 + 91.0 * _upcoming.size()) * 0.5
	var row := mid.y + 268.0
	var font := get_theme_default_font()
	draw_string(font, Vector2(x, row + 6), "下一夜", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GOLD)
	x += 73.0
	for kind: StringName in _upcoming:
		_item(self, Vector2(x + 18, row), 42, kind)
		draw_string(font, Vector2(x + 42, row + 6), "× %d" % _upcoming[kind], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, WHITE)
		x += 91.0
	for side: int in [-1, 1]:
		var tail: Vector2 = mid + Vector2(side * 133, 319)
		Hud._star(self, tail, 5, GOLD)
		draw_line(tail + Vector2(side * 10, 0), tail + Vector2(side * 58, 0), Color(GOLD, 0.48), 1, true)
	var invitation: String = "收下宝物，迎接下一夜" if _offers.size() == 1 else "选一件宝物，带进下一夜"
	_text(self, mid.y + 325, invitation, 17, BODY)


func _draw_item(button: Button, index: int) -> void:
	if index >= _offers.size():
		return
	var id: StringName = _offers[index]
	var data: Array = Campaign.blessing(id)
	var glow: Color = _tint(id)
	var hover: float = _focus[index]
	var pop: float = smoothstep(0.0, 0.32, _age - 0.075 * index)
	var phase: float = _age * 2.0 + index * 1.65
	var center: Vector2 = Vector2(button.size.x * 0.5, 106)
	var foot: Vector2 = Vector2(center.x, 195)
	# Subtle luminous starlight halo card rim on hover (airy, never opaque murky glass!)
	if hover > 0.02:
		var halo: StyleBoxFlat = StyleBoxFlat.new()
		halo.bg_color = Color(glow, 0.08 * hover)
		halo.border_color = Color(glow, 0.46 * hover)
		halo.set_border_width_all(2)
		halo.set_corner_radius_all(28)
		button.draw_style_box(halo, Rect2(Vector2(10, 8), button.size - Vector2(20, 14)))
	_shine(button, center, Vector2(167, 161), Color(glow, 0.24 + 0.22 * hover))
	_shine(button, foot, Vector2(122, 20), Color(glow, 0.58 + 0.24 * hover))
	_orbit(button, foot, 74 + 8 * hover, 0.0, TAU, Color(glow, 0.55))
	_orbit(button, foot, 86 + 8 * hover, phase, 1.84, Color(WHITE, 0.54))
	for n: int in range(9):
		var t: float = fposmod(n * 0.317 + 0.36 * _age, 1.0)
		var p: Vector2 = foot + Vector2(sin(phase * 0.2 + n * 4.2) * (58 + 67 * t), -182 * t)
		var strength: float = sin(PI * t)
		Hud._star(button, p, (n % 4 + 3.5) * strength, Color(glow.lightened(0.45), strength * 0.9))
	var lift: float = 3.6 * sin(phase) - 9 * hover + (1.0 - pop) * 18
	var pressed: bool = button.button_pressed
	var span: float = (193.0 + 16 * hover - (19 if pressed else 0)) * (0.82 + 0.18 * pop)
	_item(button, center + Vector2(0, lift), span, id, pop)
	# Blessings unlocked beyond the first island share the advanced badge.
	var req_tier: int = Campaign.REQUIREMENTS.get(id, 1)
	var prism := Campaign.Light.BOONS.has(id)
	if req_tier > 1 or prism:
		var tag_w: float = 84.0
		var tag_box: StyleBoxFlat = StyleBoxFlat.new()
		tag_box.bg_color = Color(INK.lerp(glow, 0.16), 0.93)
		tag_box.border_color = Color(glow, 0.60)
		tag_box.set_border_width_all(1)
		tag_box.set_corner_radius_all(10)
		button.draw_style_box(tag_box, Rect2(center.x - tag_w * 0.5, 211, tag_w, 21))
		button.draw_string(get_theme_default_font(), Vector2(center.x - tag_w * 0.5, 226), "追光赐福" if prism else "进阶赐福",
			HORIZONTAL_ALIGNMENT_CENTER, tag_w, 13, glow.lightened(0.62))
	_text(button, 259, data[0], 26, WHITE.lerp(glow, 0.28 + hover * 0.58))
	_text(button, 292, data[1], 18, BODY)
	_text(button, 319, data[2], 18, BODY)
	var key: Vector2 = Vector2(center.x, 358)
	button.draw_circle(key, 15.5, Color(glow, 0.14 + hover * 0.22), true, -1, true)
	button.draw_arc(key, 15.5, 0, TAU, 40, Color(glow, 0.60 + hover * 0.36), 1.5, true)
	_text(button, 364, str(index + 1), 16, WHITE)
