extends "res://ui/dawn/relic_display.gd"
## Read-only island guide. Keep current and EntryN relative to the full
## category, so opening a newly acquired blessing also turns to its page.
signal closed

const ModelView = preload("res://ui/dawn/model_preview.gd")
const ORDER: Array[StringName] = [
	&"pierce", &"vault", &"harvest", &"craft", &"shield", &"magma", &"frost", &"thunder",
	&"falcon", &"anchor", &"compass", &"ember", &"hourglass", &"orchard", &"pearl", &"prism",
]
const CREATURES: Array[StringName] = [&"slime", &"goblin", &"golem", &"bat", &"boss", &"crab", &"ray", &"nautilus"]
const BUILDINGS: Array[StringName] = [&"arrow", &"farm", &"mortar", &"ice_tower"]
const DIKE_BUILDINGS: Array[StringName] = [&"bulwark", &"beacon", &"arrow"]
const LIGHT_BUILDINGS: Array[StringName] = [&"spire", &"arrow", &"farm"]
const FACTS: Dictionary = {
	&"spire": ["棱光塔", "转动 90° 切换光带方向"],
	&"nautilus": ["雾壳螺", "雾壳减伤 70%，被棱光照亮后失效"],
	&"bulwark": ["潮盾礁", "拦住地面怪，飞蝠可以越过", "耐久归零后让路，天亮自动修复"],
	&"beacon": ["引火灯塔", "点燃穿过灯火的箭", "放在箭塔和道路之间，火力不叠加"],
	&"slime": ["暗影史莱姆", "常成群推进，适合用箭塔拦截"],
	&"goblin": ["哥布林劫掠者", "奔跑迅速，在弯道设防更有效"],
	&"golem": ["玄岩巨像兵", "重炮和霜星塔可穿透护甲"],
	&"bat": ["幽冥飞蝠", "飞向星核，重炮无法命中"],
	&"boss": ["烬灭领主", "尽早集中火力拦截"],
	&"crab": ["赤钳盾蟹", "地面重甲，推荐用重炮"],
	&"ray": ["星帆飞鳐", "飞行且耐打，重炮无法命中"],
	&"arrow": ["疾风箭塔", "对空与对地", "三级可同时射击两个目标"],
	&"farm": ["向阳灵田", "种在空地", "夜间产金，成熟后在破晓额外收获"],
	&"mortar": ["熔岩重炮", "对地群伤", "轰炸地面，范围伤害无视护甲"],
	&"ice_tower": ["霜星魔塔", "对空与对地", "每升一级，多减速一个目标"],
}
const TIERS: Dictionary = {&"mortar": 2, &"ice_tower": 3}
const TILE_SIZE: Vector2 = Vector2(145, 157)
const PAGE_SIZE: int = 8

var page: int = 0
var items: Array[StringName] = ORDER
var current: int = 0
var _battle: Campaign
var _owned: Array[StringName] = []
var _categories: Array[Button] = []
var _tiles: Array[Button] = []
var _previous: Button
var _next: Button
var _detail: Control
var _play: Button
var _variant: Button
var _inspect: Button
var _model: ModelView
var _motion := false
var _mine := false
var _tier := 1
var _close: Button
var _info: String
var _data: Array
var _state: String
var _since_change: float = 0.0


func _ready() -> void:
	super()
	for i: int in range(3):
		var tab: Button = _item_button("Category%d" % i, Vector2(126, 42))
		tab.pressed.connect(set_page.bind(i))
		tab.draw.connect(_tab.bind(tab, i))
		tab.tooltip_text = "切换图鉴  V"
		_categories.append(tab)
	for i: int in range(ORDER.size()):
		var tile: Button = _item_button("Entry%d" % i, TILE_SIZE)
		tile.pressed.connect(select.bind(i))
		tile.draw.connect(_draw_entry.bind(tile, i))
		_tiles.append(tile)
	_previous = _turn_button("PreviousPage", -1)
	_next = _turn_button("NextPage", 1)
	_detail = Control.new()
	_detail.mouse_filter = MOUSE_FILTER_IGNORE
	_detail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_detail.size = Vector2(390, 380)
	_detail.draw.connect(_draw_detail)
	add_child(_detail)
	_inspect = _item_button("Inspect", Vector2(242, 210))
	_inspect.tooltip_text = "查看实机动作  M"
	_inspect.pressed.connect(_toggle_motion)
	_play = _item_button("Motion", Vector2(154, 54))
	_play.pressed.connect(_toggle_motion)
	_play.draw.connect(_draw_motion.bind(_play))
	_variant = _item_button("Variant", Vector2(162, 54))
	_variant.pressed.connect(_cycle_variant)
	_variant.draw.connect(_draw_motion.bind(_variant))
	visibility_changed.connect(_release_if_closed)
	_close = _item_button("Close", Vector2(190, 56))
	_close.draw.connect(_draw_close)
	_close.pressed.connect(closed.emit)
	resized.connect(_arrange)
	_arrange()


func _turn_button(id: String, direction: int) -> Button:
	var button: Button = _item_button(id, Vector2(98, 46))
	button.pressed.connect(_turn.bind(direction))
	button.draw.connect(_draw_turn.bind(button, direction))
	return button


func _first() -> int:
	return current - current % PAGE_SIZE


func _columns() -> int:
	return 2 if page == 2 else 4


func _arrange() -> void:
	_cancel_press()
	var mid: Vector2 = size * 0.5
	for i: int in range(_categories.size()):
		_categories[i].position = mid + Vector2(-189 + i * 126, -161)
	var columns: int = _columns()
	var first: int = _first()
	var count: int = mini(PAGE_SIZE, items.size() - first)
	for i: int in range(_tiles.size()):
		var slot: int = i - first
		var tile: Button = _tiles[i]
		tile.visible = slot >= 0 and slot < count
		if not tile.visible:
			continue
		var row: int = slot / columns
		var width: int = mini(columns, count - row * columns)
		var column: float = slot % columns - (width - 1) * 0.5
		tile.position = mid + Vector2(-305 + column * (180 if page == 2 else 153), -107 + 166 * row)
		tile.queue_redraw()
	_previous.visible = items.size() > PAGE_SIZE
	_next.visible = _previous.visible
	_previous.disabled = first == 0
	_next.disabled = first + PAGE_SIZE >= items.size()
	for button: Button in [_previous, _next]:
		button.mouse_default_cursor_shape = CURSOR_ARROW if button.disabled else CURSOR_POINTING_HAND
	_previous.position = mid + Vector2(-398, 260)
	_next.position = mid + Vector2(-222, 260)
	_detail.position = mid + Vector2(139, -118)
	_close.position = mid + Vector2(-95, 255)
	_arrange_preview()
	queue_redraw()


func present(battle: Campaign) -> void:
	_battle = battle
	_tier = 1
	_mine = battle.stage.number == Campaign.Stage.MINE
	_owned = battle.boons.duplicate()
	_info = battle.stage.title + "   ·   已获赐福 %d 项" % _owned.size()
	if battle.stage.number == Campaign.Stage.BUDGET:
		_info = battle.stage.title + "   ·   本模式禁用灵田和赐福"
	elif battle.dike:
		_info = battle.stage.title + "   ·   守堤建筑指南"
	elif battle.light:
		_info = battle.stage.title + "   ·   追光指南"
	if battle.phase == Hud.Trial.Phase.DEFEND:
		_info += "   ·   战斗已暂停"
	_age = 0.0
	show()
	set_page(2 if battle.dike or battle.light else 0)


func _blessings() -> Array[StringName]:
	return Campaign.Light.POOL if _battle and _battle.light else ORDER


func _buildings() -> Array[StringName]:
	if _battle and _battle.light:
		return LIGHT_BUILDINGS
	return DIKE_BUILDINGS if _battle and _battle.dike else BUILDINGS


func set_page(index: int) -> void:
	if index < 0 or index >= _categories.size():
		return
	page = index
	items = [_blessings(), CREATURES, _buildings()][index]
	current = maxi(0, items.find(_owned.back())) if page == 0 and not _owned.is_empty() else 0
	for tab: Button in _categories:
		tab.queue_redraw()
	_arrange()
	_refresh_detail()


func _tab(tab: Button, index: int) -> void:
	var active: bool = (index == page)
	var hover: bool = tab.is_hovered()
	var ink: Color = Hud.MINT if active else (GOLD if hover else WHITE)
	if active or hover:
		var pill: StyleBoxFlat = StyleBoxFlat.new()
		pill.bg_color = Color("#194b5f", 0.65 if active else 0.32)
		pill.border_color = Color(ink, 0.72 if active else 0.35)
		pill.set_border_width_all(1 if not active else 2)
		pill.set_corner_radius_all(20)
		tab.draw_style_box(pill, Rect2(Vector2(2, 2), tab.size - Vector2(4, 4)))
	var counts: Array[int] = [_blessings().size(), CREATURES.size(), _buildings().size()]
	_text(tab, 27, "%s · %d" % [["赐福", "怪物", "建筑"][index], counts[index]], 18, ink)


func _turn(direction: int) -> void:
	select(_first() + direction * PAGE_SIZE)


func select(index: int) -> void:
	if index < 0 or index >= items.size() or index == current:
		return
	var first: int = _first()
	_tiles[current].queue_redraw()
	current = index
	if _first() != first:
		_arrange()
	_tiles[current].queue_redraw()
	_refresh_detail()


func _refresh_detail() -> void:
	var id: StringName = items[current]
	_data = _entry(id)
	_state = _status(id)
	_since_change = 0.0
	_preview()
	_detail.queue_redraw()


func _arrange_preview() -> void:
	var center := _detail.position + Vector2(195, 112)
	_inspect.position = center - _inspect.size * 0.5
	_inspect.visible = page != 0 and not _motion
	_play.visible = page != 0
	var can_change_tier := page == 2 and items[current] in BUILDINGS
	_variant.visible = _motion and (can_change_tier or (page == 1 and items[current] in ModelView.MINE_FRAME))
	var row := Vector2(center.x, _close.position.y + 28)
	_play.position = row - _play.size * 0.5 - Vector2(90 if _variant.visible else 0, 0)
	_variant.position = row - _variant.size * 0.5 + Vector2(86, 0)
	if _model:
		_model.position = center - ModelView.AREA * 0.5
	_play.tooltip_text = "查看原画  M" if _model else "查看实机动作  M"
	_variant.tooltip_text = "切换建筑等级  空格" if page == 2 else "切换原野或矿区造型  空格"
	_play.queue_redraw()
	_variant.queue_redraw()


func _cancel_press() -> void:
	super()
	if _model:
		_model.cancel_drag()


func _release_if_closed() -> void:
	if not visible:
		_motion = false
		_drop_model()


func _drop_model() -> void:
	if _model:
		_model.hide()
		_model.queue_free()
		_model = null


func _toggle_motion() -> void:
	if page != 0:
		_motion = not _motion
		_preview()


func _cycle_variant() -> void:
	if not _variant.visible:
		return
	if page == 2:
		_tier = _tier % 3 + 1
	else:
		_mine = not _mine
	_preview(true)


func _preview(keep_angle := false) -> void:
	if page == 0 or not _motion:
		_drop_model()
	else:
		if not _model:
			_model = ModelView.new()
			add_child(_model)
		var id := items[current]
		var kind := &"frost" if id == &"ice_tower" else id
		_model.display(kind, _tier, _mine and ModelView.MINE_FRAME.has(id), keep_angle)
	_arrange_preview()
	_detail.queue_redraw()


func _draw_motion(button: Button) -> void:
	var hover := button.is_hovered() or button.button_pressed
	var color := GOLD if hover else Hud.MINT
	var label := "看原画" if _motion else "看动作"
	if button == _variant:
		label = "矿区造型" if _mine else "原野造型"
		if page == 2:
			label = "第 %d 级" % _tier
	var y := 29.0 if button.button_pressed else 27.0
	var c := Vector2(button.size.x * 0.5 - 44, y)
	if button == _play and not _motion:
		button.draw_circle(c, 12, color, true, -1, true)
		button.draw_colored_polygon([c + Vector2(-3, -6), c + Vector2(6, 0), c + Vector2(-3, 6)], INK)
	elif button == _play:
		button.draw_rect(Rect2(c - Vector2(11, 9), Vector2(22, 18)), color, false, 2, true)
		button.draw_circle(c + Vector2(4, -4), 2.1, color, true, -1, true)
		button.draw_polyline([c + Vector2(-10, 5), c + Vector2(-4, -2), c + Vector2(1, 4),
				c + Vector2(5, 1), c + Vector2(10, 6)], color, 2, true)
	else:
		for sign_x in [-1, 1]:
			button.draw_polyline([c + Vector2(-10, -4) * sign_x, c + Vector2(10, -4) * sign_x,
					c + Vector2(5, -9) * sign_x], color, 2.4, true)
	button.draw_string(get_theme_default_font(), Vector2(c.x + 21, y + 7), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 19, color if hover else WHITE)


func navigate(code: int) -> void:
	_cancel_press()
	match code:
		KEY_B, KEY_ESCAPE: closed.emit()
		KEY_M: _toggle_motion()
		KEY_SPACE: _cycle_variant()
		KEY_V: set_page((page + 1) % _categories.size())
		KEY_PAGEUP: _turn(-1)
		KEY_PAGEDOWN: _turn(1)
		KEY_LEFT: select(posmod(current - 1, items.size()))
		KEY_RIGHT: select((current + 1) % items.size())
		KEY_UP, KEY_DOWN:
			var columns: int = _columns()
			var rows: int = ceili(float(items.size()) / columns)
			var row: int = posmod(current / columns + (1 if code == KEY_DOWN else -1), rows)
			select(mini(row * columns + current % columns, items.size() - 1))
		_:
			if code >= KEY_1 and code <= KEY_8:
				select(_first() + code - KEY_1)


func _unhandled_input(event: InputEvent) -> void:
	# The campaign routes single presses. Only repeat arrows while browsing.
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or not event.echo:
		return
	var code: int = event.physical_keycode if event.physical_keycode else event.keycode
	if code in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		if _since_change >= 0.10:
			navigate(code)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if visible:
		_age += delta
		_since_change += delta
		_detail.queue_redraw()
		queue_redraw()


func _draw() -> void:
	_sky("海岛图鉴", _info)
	var middle: Vector2 = size * 0.5 + Vector2(105, 43)
	for sign_y: int in [-1, 1]:
		draw_line(middle + Vector2(0, sign_y * 12), middle + Vector2(0, sign_y * 134), Color(WHITE, 0.21), 1.1, true)
	Hud._star(self, middle, 7, GOLD)
	var keys: String = "方向键或数字 1–%d 浏览" % mini(items.size(), PAGE_SIZE)
	if _next.visible:
		var counter: String = "%d / %d" % [_first() / PAGE_SIZE + 1, ceili(float(items.size()) / PAGE_SIZE)]
		draw_string(get_theme_default_font(), _previous.position + Vector2(_previous.size.x, 29), counter,
			HORIZONTAL_ALIGNMENT_CENTER, _next.position.x - _previous.position.x - _previous.size.x, 18, WHITE)
		keys += "   ·   PgUp / PgDn 翻页"
	if _play.visible:
		keys += "   ·   M 看原画   ·   拖动旋转" if _model else "   ·   M 看动作"
		if _variant.visible:
			keys += "   ·   空格切等级" if page == 2 else "   ·   空格换造型"
	if OS.has_feature("mobile"):
		keys = "点上方标签切换分类   ·   点图标查看详情"
		if _next.visible:
			keys += "   ·   点箭头翻页"
		if _play.visible:
			keys += "   ·   拖动模型旋转" if _model else "   ·   点「看动作」查看模型"
	else:
		keys += "   ·   V 切换分类   ·   B / Esc 返回"
	_text(self, size.y - 22.0, keys, 16 if OS.has_feature("mobile") else 14, Color("#a7d6df", 0.85))


func _draw_turn(button: Button, direction: int) -> void:
	var ink: Color = GOLD if button.is_hovered() else Hud.MINT
	if button.disabled:
		ink = Color(BODY, 0.48)
	var pill: StyleBoxFlat = StyleBoxFlat.new()
	pill.bg_color = Color(ink, 0.04 if button.disabled else (0.23 if button.button_pressed else 0.12))
	pill.border_color = Color(ink, 0.16 if button.disabled else 0.66)
	pill.set_border_width_all(1)
	pill.set_corner_radius_all(20)
	button.draw_style_box(pill, Rect2(Vector2(1, 3), button.size - Vector2(2, 6)))
	var offset: Vector2 = Vector2(0, 2 if button.button_pressed else 0)
	var p: Vector2 = button.size * 0.5 + offset + Vector2(direction * 30, 0)
	button.draw_polyline([p + Vector2(0, -6), p + Vector2(direction * 6, 0), p + Vector2(0, 6)], ink, 2.2, true)
	button.draw_string(get_theme_default_font(), offset + Vector2(-direction * 8, 29),
		"上一页" if direction < 0 else "下一页", HORIZONTAL_ALIGNMENT_CENTER, button.size.x, 17, ink)


func _entry(id: StringName) -> Array:
	if Campaign.BOONS.has(id) or Campaign.Light.BOONS.has(id):
		return Campaign.blessing(id)
	var facts: Array = FACTS[id]
	if Campaign.STATS.has(id):
		var stats: Dictionary = Campaign.STATS[id]
		var numbers: String = "基础生命 %d  ·  护甲 %d  ·  星核伤害 %d" % [stats.hp, stats.armor, stats.damage]
		var tip: String = facts[1]
		if stats.has("resist"):
			tip = "减速抗性 %d%%  ·  %s" % [roundi(stats.resist * 100.0), tip]
		return [facts[0], numbers, tip]
	if id == &"spire":
		var amber := &"afterglow" in _owned
		return [facts[0], "%d 金   ·   %s" % [Campaign.Light.PRICE, facts[1]],
				"照亮 %.1f 秒，箭塔对亮目标伤害 +%d%%" % [
						Campaign.Light.duration(amber), Campaign.Light.arrow_bonus(amber)]]
	if id in Campaign.Dike.SUPPORT:
		var cost := Campaign.Dike.WALL_PRICE if id == &"bulwark" else Campaign.Dike.LAMP_PRICE
		return [facts[0], "%d 金   ·   %s" % [cost, facts[1]], facts[2]]
	# The tower and its namesake blessing have distinct artwork.
	var kind: StringName = &"frost" if id == &"ice_tower" else id
	return [facts[0], "建造 %d 金   ·   %s" % [Campaign.COSTS[kind][0], facts[1]], facts[2]]


func _status(id: StringName) -> String:
	var stage: Campaign.Stage = _battle.stage
	if Campaign.BOONS.has(id) or Campaign.Light.BOONS.has(id):
		if id in _owned:
			return "本局已生效"
		if _battle.dike or stage.number == Campaign.Stage.BUDGET:
			return "本模式不抽取赐福"
		if _battle.allows_boon(id):
			return "本关可抽取"
		var tier: int = Campaign.REQUIREMENTS.get(id, 1)
		return "第 %d 关解锁 · 仅供预览" % tier if stage.armory < tier else "本关不可抽取"
	if Campaign.STATS.has(id):
		return "本岛出没" if stage.has_enemy(id) else "其他海岛出没"
	if id == &"spire":
		return "趁亮换向再照   ·   每只追加一次 %d 伤害" % Campaign.Light.REFRACTION
	if id == &"bulwark":
		return "放在直路上   ·   耐久 %d" % Campaign.Dike.DURABILITY
	if id == &"beacon":
		return "建在台座上   ·   命中 +%d，灼烧 2 秒" % Campaign.Dike.FIRE_BONUS
	if id == &"farm":
		return "本关最多 %d 块" % stage.farm_limit if stage.farm_limit > 0 else "本模式禁用灵田"
	var tier: int = TIERS.get(id, 1)
	if stage.armory < tier:
		return "第 %d 关解锁 · 仅供预览" % tier
	return "仅限白昼建造" if stage.number == Campaign.Stage.BUDGET else "本关可建造"


func _draw_entry(tile: Button, index: int) -> void:
	if index >= items.size():
		return
	var id: StringName = items[index]
	var tint: Color = _tint(id)
	var focused: bool = current == index
	var p: Vector2 = Vector2(TILE_SIZE.x * 0.5, 59)
	if focused or tile.is_hovered():
		_shine(tile, p, Vector2(86, 86), Color(tint, 0.58 if focused else 0.29))
	if focused:
		tile.draw_arc(p, 60, -1.1, 3.8, 86, Color(tint, 0.75), 1.6, true)
		Hud._star(tile, p + Vector2(0, -60), 6, WHITE)
	_item(tile, p, 92 if tile.button_pressed else (115 if focused else 101), id)
	if id in _owned:
		var tick: Vector2 = p + Vector2(43, 32)
		tile.draw_circle(tick, 12, Hud.MINT, true, -1, true)
		tile.draw_polyline([tick + Vector2(-5, 0), tick + Vector2(-1, 4), tick + Vector2(6, -4)], INK, 2.8, true)
	_text(tile, 145, _entry(id)[0], 19, tint.lightened(0.38) if focused else WHITE)


func _draw_detail() -> void:
	var id: StringName = items[current]
	var tint: Color = _tint(id)
	var center: Vector2 = Vector2(_detail.size.x * 0.5, 103)
	var foot: Vector2 = center + Vector2(0, 88 if _model else 99)
	_shine(_detail, center, Vector2(175, 148), Color(tint, 0.32))
	_shine(_detail, foot, Vector2(132, 25), Color(tint, 0.61))
	_orbit(_detail, foot, 83, 0, TAU, Color(tint, 0.70))
	_orbit(_detail, foot, 95, _age * 1.6, 2, Color(WHITE, 0.8))
	if not _model:
		var lift: float = sin(_age * 2.3) * 4.5
		_item(_detail, center + Vector2.DOWN * lift, 186 + smoothstep(0, 0.18, _since_change) * 17, id)
	_text(_detail, 251, _data[0], 29, WHITE)
	var pill_w: float = maxf(130.0, get_theme_default_font().get_string_size(_state, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 28.0)
	var pill_c: Color = Hud.MINT if id in _owned else tint
	var badge: StyleBoxFlat = StyleBoxFlat.new()
	badge.bg_color = Color(pill_c, 0.18)
	badge.border_color = Color(pill_c, 0.58)
	badge.set_border_width_all(1)
	badge.set_corner_radius_all(12)
	_detail.draw_style_box(badge, Rect2((_detail.size.x - pill_w) * 0.5, 265, pill_w, 26))
	_text(_detail, 283, _state, 15, pill_c.lightened(0.35))
	_text(_detail, 323, _data[1], 19, WHITE)
	_text(_detail, 354, _data[2], 18, BODY)


func _draw_close() -> void:
	var plate: StyleBoxFlat = StyleBoxFlat.new()
	plate.bg_color = GOLD.lightened(0.14) if _close.is_hovered() else GOLD
	plate.set_corner_radius_all(28)
	plate.border_width_bottom = 0 if _close.button_pressed else 4
	plate.border_color = Color("#df9a52")
	_close.draw_style_box(plate, Rect2(Vector2.ZERO, _close.size))
	_close.draw_string(get_theme_default_font(), Vector2(0, 34), "返回海岛", HORIZONTAL_ALIGNMENT_CENTER, _close.size.x, 19, INK)
