extends Control
## The dawn menu and its field guide use the same background, highlights
## and artwork. Only the menu is allowed to award a blessing.
const Campaign = preload("res://scripts/defense/campaign_trial.gd")
const Hud = preload("res://scripts/defense/defense_hud.gd")
const SKY = preload("res://ui/dawn/dawn_sky.gdshader")
const ATLAS = preload("res://ui/dawn/treasures.png")
const SLOTS: Dictionary = {&"pierce": 0, &"vault": 1, &"harvest": 2, &"craft": 3, &"shield": 4}
const LIGHTS: Array[Color] = [Color("#7be3ff"), Color("#ffce65"), Color("#ffbd77"), Color("#5cffcd"), Color("#c5a4ff")]
const ART: Dictionary = {
	&"spire": preload("res://ui/mines/prism_spire.svg"),
	&"nautilus": preload("res://ui/mines/nautilus.svg"),
	&"fog_bay": preload("res://ui/challenges/fog_bay.svg"),
	&"light_dock": preload("res://ui/challenges/light_dock.svg"),
	&"rainbow": preload("res://ui/challenges/rainbow.svg"),
	&"wide_lens": preload("res://ui/relics/wide_lens.svg"),
	&"afterglow": preload("res://ui/relics/afterglow.svg"),
	&"flywheel": preload("res://ui/relics/flywheel.svg"),
	&"breakwater": preload("res://ui/challenges/breakwater.svg"),
	&"beacon": preload("res://ui/mines/beacon.svg"),
	&"bulwark": preload("res://ui/mines/bulwark.svg"),
	&"budget": preload("res://ui/challenges/budget.svg"),
	&"relay": preload("res://ui/challenges/relay.svg"),
	&"tide": preload("res://ui/challenges/tide.svg"),
	&"ice_tower": preload("res://ui/mines/ice_tower.svg"),
	&"arrow": preload("res://ui/mines/arrow.svg"),
	&"farm": preload("res://ui/mines/farm.svg"),
	&"mortar": preload("res://ui/mines/mortar.svg"),
	&"slime": preload("res://ui/mines/slime.svg"),
	&"goblin": preload("res://ui/mines/goblin.svg"),
	&"golem": preload("res://ui/mines/golem.svg"),
	&"bat": preload("res://ui/mines/bat.svg"),
	&"boss": preload("res://ui/mines/boss.svg"),
	&"crab": preload("res://ui/mines/crab.svg"),
	&"ray": preload("res://ui/mines/ray.svg"),
	&"magma": preload("res://ui/relics/magma.svg"),
	&"frost": preload("res://ui/relics/frost.svg"),
	&"thunder": preload("res://ui/relics/thunder.svg"),
	&"falcon": preload("res://ui/relics/falcon.svg"),
	&"anchor": preload("res://ui/relics/anchor.svg"),
	&"compass": preload("res://ui/relics/compass.svg"),
	&"ember": preload("res://ui/relics/ember.svg"),
	&"hourglass": preload("res://ui/relics/hourglass.svg"),
	&"orchard": preload("res://ui/relics/orchard.svg"),
	&"pearl": preload("res://ui/relics/pearl.svg"),
	&"prism": preload("res://ui/relics/prism.svg"),
}
const GLOW: Dictionary = {
	&"spire": Color("#8affef"), &"nautilus": Color("#c3c0ff"),
	&"wide_lens": Color("#8decff"), &"afterglow": Color("#ffb763"), &"flywheel": Color("#a7ffe0"),
	&"bulwark": Color("#80e4fe"), &"beacon": Color("#ffac67"),
	&"arrow": Color("#82ecff"), &"farm": Color("#adf19b"), &"mortar": Color("#ff9670"), &"ice_tower": Color("#84e4ff"),
	&"slime": Color("#d2acff"), &"goblin": Color("#ffd099"), &"golem": Color("#a1e5ff"),
	&"bat": Color("#ffabdc"), &"boss": Color("#ff947c"), &"crab": Color("#ff9975"), &"ray": Color("#97caff"),
	&"magma": Color("#ff9163"), &"frost": Color("#76eaff"), &"thunder": Color("#deb2ff"),
	&"falcon": Color("#73f3df"), &"anchor": Color("#73beff"), &"compass": Color("#ffe091"), &"ember": Color("#ff996a"),
	&"hourglass": Color("#97ebff"), &"orchard": Color("#c3f291"), &"pearl": Color("#ffc4e0"), &"prism": Color("#c9adff"),
}
const WHITE: Color = Color("#fff9ec")
const GOLD: Color = Color("#ffda88")
const BODY: Color = Color("#d9eafa")
const INK: Color = Color("#0e2443")
var _glow: GradientTexture2D
var _age: float = 0.0
var _backdrop: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	_backdrop = _make_background()
	_backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	_backdrop.show_behind_parent = true
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_glow = GradientTexture2D.new()
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(0.5, 1)
	_glow.width = 192
	_glow.height = 192
	_glow.gradient = Gradient.new()
	_glow.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	_glow.gradient.colors = PackedColorArray([Color.WHITE, Color(Color.WHITE, 0.41), Color(Color.WHITE, 0)])


func extend_background(inset: float) -> void:
	_backdrop.offset_left = -inset
	_backdrop.offset_right = inset


func _make_background() -> Control:
	var sky := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = SKY
	sky.material = mat
	return sky


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_canceled():
		_cancel_press()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_press()


func _cancel_press() -> void:
	# Godot 4.3 can emit pressed when hiding a held button or disabling
	# viewport input. Do not award a gift just because the player pressed Tab.
	for child: Node in get_children():
		if child is Button and child.button_pressed and not child.disabled:
			child.disabled = true
			child.disabled = false


func _item_button(id: String, bounds: Vector2) -> Button:
	var button: Button = Button.new()
	button.name = id
	button.focus_mode = FOCUS_NONE
	button.size = bounds
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_child(button)
	return button


func _text(canvas: Control, y: float, text: String, height: int, color: Color) -> void:
	var font: Font = get_theme_default_font()
	var at: Vector2 = Vector2(0, y)
	canvas.draw_string(font, at + Vector2(0, 2), text, HORIZONTAL_ALIGNMENT_CENTER, canvas.size.x, height, Color(INK, 0.56))
	canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, canvas.size.x, height, color)


func _sky(title: String, info: String) -> void:
	var mid: Vector2 = size * 0.5
	# Drifting fireflies sit between the island and the item silhouettes.
	for n: int in range(66):
		var seed_x: float = fposmod(0.19 + n * 0.618, 1.0)
		var seed_y: float = fposmod(n * 0.1932 - _age * 0.019, 1.0)
		var alpha: float = 0.25 + 0.22 * sin(3.1 * _age + n)
		var p := _backdrop.position + Vector2(seed_x, seed_y) * _backdrop.size
		if seed_y < 0.15 or (absf(p.x - mid.x) < 465 and p.y > mid.y + 70 and p.y < mid.y + 314):
			continue
		if n % 3 == 0:
			Hud._star(self, p, 4.7, Color(GOLD, alpha))
		else:
			draw_circle(p, 1.7, Color(WHITE, alpha), true, -1, true)
	_text(self, mid.y - 203, title, 43, WHITE)
	_text(self, mid.y - 166, info, 18, GOLD)
	for side: int in [-1, 1]:
		var start: Vector2 = mid + Vector2(side * 117, -220)
		Hud._star(self, start, 9, GOLD)
		Hud._star(self, start + Vector2(side * 14, -10), 4.5, WHITE)
		draw_line(start + Vector2(side * 15, 0), start + Vector2(side * 85, 0), Color(GOLD, 0.43), 1, true)


func _shine(canvas: Control, p: Vector2, radius: Vector2, tint: Color) -> void:
	canvas.draw_texture_rect(_glow, Rect2(p - radius, radius * 2.0), false, tint)


func _orbit(canvas: Control, foot: Vector2, radius: float, phase: float, length: float, color: Color) -> void:
	var path: PackedVector2Array = []
	for i: int in range(81):
		path.append(foot + Vector2.RIGHT.rotated(phase + length * i / 80.0) * Vector2(radius, 0.135 * radius))
	canvas.draw_polyline(path, color, 1.25, true)


func _tint(id: StringName) -> Color:
	if SLOTS.has(id):
		return LIGHTS[SLOTS[id]]
	return GLOW.get(id, GOLD)


func _item(canvas: Control, center: Vector2, span: float, id: StringName, alpha: float = 1.0) -> void:
	var ink: Color = Color(Color.WHITE, alpha)
	if ART.has(id):
		var rect: Rect2 = Rect2(center - Vector2.ONE * span * 0.5, Vector2.ONE * span)
		canvas.draw_texture_rect(ART[id], rect, false, ink)
		return
	# The last cell is the island's sun, a neutral fallback for unillustrated gifts.
	var slot: int = SLOTS.get(id, 5)
	if slot == 4:
		span *= 1.08
	var target: Rect2 = Rect2(center - Vector2.ONE * span * 0.5, Vector2.ONE * span)
	var uv: Rect2 = Rect2((slot % 3) * 512, 512 if slot >= 3 else 0, 512, 512)
	# The wing tips of the shield extend three pixels beyond their cell.
	if slot == 3:
		uv.size.x -= 10
	if slot == 4:
		uv.position.x -= 5
		uv.size.x += 5
	canvas.draw_texture_rect_region(ATLAS, target, uv, ink)
