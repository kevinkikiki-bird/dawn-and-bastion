extends "res://scripts/defense/defense_hud.gd"

signal ice
signal glide
signal zap
signal surge
signal crank
signal secondary
signal blessing(index: int)
signal toggle_book
signal toggle_fields
signal toggle_map
signal advance

const Campaign = preload("res://scripts/defense/campaign_trial.gd")
const Dike = Campaign.Dike
const Brief = preload("res://ui/dawn/tide_brief.gd")
const Voyage = preload("res://ui/dawn/voyage.gd")
const Dawn = preload("res://ui/dawn/dawn_choices.gd")
const Book = preload("res://ui/dawn/relic_book.gd")
const BOOK_ICON = preload("res://ui/relics/book.svg")
const TRAY_WIDTH: float = 748.0
var _blocked := false
var light_sections: Array[Dictionary] = []
var _turn_targets := 0
var dike_links := Vector2i.ZERO
var brief := Brief.new()
var voyage: Voyage = Voyage.new()
var _ice: Button
var _zap: Button
var _surge: Button
var _crank: Button
var _glide: Button
var aiming: bool = false
var planting: bool = false
var _fields: Button
var _stages: Button
var _next: Button
var choices: Dawn
var book: Book = Book.new()
var battle: Campaign
var best_nights: int = 0
var _second: Button
var _guide: Button


func _ready() -> void:
	battle = trial as Campaign
	super()
	_second = _button("Secondary", "", Color("#ffce9e"), INK)
	_ice = _button("Ice", "", Color("#c4ecff"), INK)
	_ice.visibility_changed.connect(_arrange_build_buttons)
	_ice.pressed.connect(ice.emit)
	_ice.mouse_entered.connect(_mortar_range.bind(false))
	_ice.mouse_exited.connect(_mortar_range.bind(false))
	_ice.tooltip_text = "霜星魔塔  I"
	_ice.draw.connect(_offer_art.bind(_ice, false))
	_zap = _button("Lightning", "", Color("#e6c9ff"), INK)
	_zap.pressed.connect(zap.emit)
	_zap.tooltip_text = "星陨雷击  Z"
	_zap.draw.connect(_draw_mech_decor.bind(_zap, "Z", Color("#8a44d8")))
	_surge = _button("Overload", "", Color("#ffbc82"), INK)
	_surge.pressed.connect(surge.emit)
	_surge.tooltip_text = "X · 每夜选择一座满级塔，%d 秒内攻速变为 %d 倍" % [Campaign.OVERLOAD_SECONDS, Campaign.OVERLOAD_RATE]
	_surge.draw.connect(_draw_mech_decor.bind(_surge, "X", Color("#dc652c")))
	_crank = _button("Crank", "", Color("#bff6e2"), INK)
	_crank.pressed.connect(crank.emit)
	_crank.tooltip_text = "转桥分流  R"
	_crank.draw.connect(_draw_mech_decor.bind(_crank, "R", Color("#1e7e6c")))
	_glide = _button("Glide", "移动浮台", Color("#ffdc92"), INK)
	_glide.pressed.connect(glide.emit)
	_glide.tooltip_text = "移动选中的浮台  G"
	_glide.draw.connect(_draw_mech_decor.bind(_glide, "G", Color("#b86b18")))
	_second.mouse_entered.connect(_mortar_range.bind(true))
	_place.mouse_entered.connect(_mortar_range.bind(false))
	_place.mouse_exited.connect(_mortar_range.bind(false))
	_second.mouse_exited.connect(_mortar_range.bind(false))
	_fields = _button("Fields", "", Color("#e4f3ae"), INK)
	_fields.pressed.connect(toggle_fields.emit)
	_fields.draw.connect(_draw_field_button)
	_next = _button("Continue", "前往矿湾  ›", MINT, INK)
	_next.pressed.connect(advance.emit)
	_next.tooltip_text = "前往下一关  N"
	_stages = Button.new()
	_stages.name = "Stages"
	_stages.focus_mode = FOCUS_NONE
	_stages.flat = true
	_stages.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_stages.position = Vector2(101, 26)
	_stages.size = Vector2(192, 66)
	_stages.tooltip_text = "选择关卡  L"
	_stages.pressed.connect(toggle_map.emit)
	_stages.draw.connect(_draw_map_link)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		_stages.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_watch_press(_stages)
	add_child(_stages)
	_place.text = ""
	_place.draw.connect(_offer_art.bind(_place, true))
	_second.draw.connect(_offer_art.bind(_second, false))
	_second.pressed.connect(func() -> void: secondary.emit())
	_guide = Button.new()
	_guide.name = "Guide"
	_guide.flat = true
	_guide.focus_mode = FOCUS_NONE
	_guide.position = Vector2(295, 32)
	_guide.size = Vector2(96, 56)
	_guide.tooltip_text = "赐福、怪物与建筑  B"
	_guide.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_guide.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		_guide.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_guide.draw.connect(_draw_guide)
	_guide.pressed.connect(toggle_book.emit)
	_watch_press(_guide)
	add_child(_guide)
	add_child(brief)
	voyage.name = "Voyage"
	voyage.closed.connect(toggle_map.emit)
	add_child(voyage)
	book.name = "Book"
	book.closed.connect(toggle_book.emit)
	add_child(book)
	choices = Dawn.new()
	choices.name = "Choices"
	add_child(choices)
	choices.picked.connect(func(index: int) -> void: blessing.emit(index))
	for button: Button in [_place, _second, _fields, _ice]:
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_arrange()
	refresh()


func _draw_guide() -> void:
	var hover: bool = _guide.is_hovered()
	if hover:
		var glow: StyleBoxFlat = StyleBoxFlat.new()
		glow.bg_color = Color(CREAM, 0.12)
		glow.set_corner_radius_all(18)
		_guide.draw_style_box(glow, Rect2(Vector2(-2, 4), _guide.size + Vector2(4, -8)))
	var width: int = 35 if _guide.button_pressed else (45 if hover else 41)
	var center: Vector2 = Vector2(23, 28)
	_guide.draw_texture_rect(BOOK_ICON, Rect2(center - Vector2.ONE * width * 0.5, Vector2.ONE * width), false)
	_guide.draw_string(get_theme_default_font(), Vector2(47, 34), "图鉴", HORIZONTAL_ALIGNMENT_LEFT,
			-1, 17, GOLD if hover else CREAM)


func _process(delta: float) -> void:
	super(delta)
	if battle and battle.light and not in_overlay():
		var targets := battle.turn_targets()
		if targets != _turn_targets:
			_turn_targets = targets
			queue_redraw()
	# A placement can become blocked (or free again) between two shots.
	if battle and battle.dike and battle.phase == Trial.Phase.DEFEND and _place.visible \
			and battle.is_wall_site(selected) and not battle.structure(selected):
		var busy := battle.dike.occupied(selected, battle.enemies)
		if busy != _blocked:
			_blocked = busy
			refresh()
	# Only the two short progress strokes need a redraw between whole seconds.
	if _zap.visible and battle.zap_left > 0:
		_zap.queue_redraw()
	if _surge.visible and battle.overload_left > 0:
		_surge.queue_redraw()


func _draw_mech_decor(button: Button, key_txt: String, accent: Color) -> void:
	button.draw_line(Vector2(22, 4), Vector2(button.size.x - 22, 4), Color(CREAM, 0.52), 1.5, true)
	_key_badge(button, Vector2(button.size.x - 19, 14), key_txt, true)
	if button == _surge and battle != null and battle.overload_left > 0:
		var remaining := battle.overload_left / Campaign.OVERLOAD_SECONDS
		button.draw_line(Vector2(20, button.size.y - 7), Vector2(20 + (button.size.x - 40) * remaining, button.size.y - 7), accent, 3.0, true)
	if button == _zap and battle != null and battle.zap_left > 0:
		var max_cd: float = battle.zap_cooldown()
		var frac: float = clampf(1.0 - battle.zap_left / max_cd, 0.0, 1.0)
		button.draw_line(Vector2(20, button.size.y - 7), Vector2(20 + (button.size.x - 40) * frac, button.size.y - 7), accent, 3.0, true)


func set_side_inset(inset: float) -> void:
	super.set_side_inset(inset)
	voyage.extend_background(inset)
	book.extend_background(inset)
	choices.extend_background(inset)


func _arrange() -> void:
	super()
	if _second == null:
		return
	var center: Vector2 = size * 0.5
	_arrange_build_buttons()
	_fields.position = Vector2(size.x - 170, center.y - 30) if battle and battle.dike else Vector2(263, size.y - 84)
	_fields.size = Vector2(142, 56)
	_next.position = Vector2(size.x - 411, size.y - 86)
	_next.size = Vector2(168, 59)
	for button: Button in [_crank, _glide, _zap, _surge]:
		button.size = Vector2(146, 51)
		button.add_theme_font_size_override("font_size", 16)
	_crank.position = Vector2(size.x - 170, center.y - 96)
	_glide.position = Vector2(size.x - 170, center.y - 30)
	_surge.position = _glide.position
	_zap.position = Vector2(size.x - 170, center.y + 36)


func _arrange_build_buttons() -> void:
	# Reclaim the third slot for the upgrade comparison once a tower is built.
	var three := _ice.visible
	var start := Vector2(size.x * 0.5 - (76 if three else 26), size.y - 90)
	var buttons: Array[Button] = [_place, _second, _ice]
	for i: int in range(buttons.size()):
		buttons[i].size = Vector2(148 if three else 158, 65)
		buttons[i].position = start + Vector2(i * (157 if three else 172), 0)


func _draw_map_link() -> void:
	var hover: bool = _stages.is_hovered()
	var ink: Color = GOLD if hover else MINT
	var x: float = 16 + _title_size(battle.stage.title) * battle.stage.title.length()
	if hover:
		var glow: StyleBoxFlat = StyleBoxFlat.new()
		glow.bg_color = Color(CREAM, 0.10)
		glow.set_corner_radius_all(16)
		_stages.draw_style_box(glow, Rect2(Vector2(-2, 4), Vector2(x + 46.0, 56.0)))
	_stages.draw_string(get_theme_default_font(), Vector2(x, 28), "海图", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, ink)
	_stages.draw_polyline([Vector2(x + 31, 20), Vector2(x + 36, 25), Vector2(x + 41, 20)], ink, 2.0, true)


func _draw_field_button() -> void:
	var text: String = "取消选地" if planting else "种田  %d/%d" % [battle.farm_count(), battle.stage.farm_limit]
	if battle.dike:
		text = "取消选址" if planting else "放潮盾礁"
	_fields.draw_line(Vector2(20, 4), Vector2(_fields.size.x - 20, 4), Color(CREAM, 0.55), 1.5, true)
	_art(_fields, &"bulwark" if battle.dike else &"farm", Vector2(28, 26))
	_fields.draw_string(get_theme_default_font(), Vector2(52, 32), text, HORIZONTAL_ALIGNMENT_LEFT, 74, 16, INK)
	_key_badge(_fields, Vector2(_fields.size.x - 17, 14), "F", true)


func _mortar_range(over: bool) -> void:
	if battle.light:
		battle.preview_kind = &"arrow" if _place.visible and _place.is_hovered() and not OS.has_feature("mobile") else &"spire"
		return
	battle.preview_kind = &"arrow"
	if _ice.visible and _ice.is_hovered():
		battle.preview_kind = &"frost"
	elif over and _second.visible and battle.has_mortar() and selected >= 0 and not battle.is_field(selected) and battle.structure(selected) == null:
		battle.preview_kind = &"mortar"


func in_overlay() -> bool:
	return book.visible or voyage.visible or not battle.offers.is_empty()


func refresh() -> void:
	if _second == null:
		return
	var playing: bool = trial.phase == Trial.Phase.DEFEND
	var modal: bool = in_overlay()
	brief.refresh(battle, quadrant, modal or ((planting or aiming) and not playing))
	var can_edit: bool = not modal and battle.can_build() and selected >= 0
	var building: Campaign.Building = battle.structure(selected)
	var field: bool = battle.is_field(selected)
	var road := battle.is_wall_site(selected)
	_blocked = road and building == null and battle.dike.occupied(selected, battle.enemies)
	_main.text = "开始第 %d 夜" % battle.night
	_action_icon = ActionIcon.NIGHT
	_main.tooltip_text = "空格入夜"
	if playing:
		_action_icon = ActionIcon.PLAY if battle.speedup else ActionIcon.FAST
		_main.text = "返回 1 倍速" if battle.speedup else "加速至 2 倍"
		_main.tooltip_text = "空格切换倍速"
	elif battle.phase == Trial.Phase.REPORT:
		_action_icon = ActionIcon.PLAY
		_main.text = "重新挑战"
		_main.tooltip_text = "空格重新开始" + battle.stage.title
	_main.disabled = preview or modal
	_next.visible = not modal and battle.stars > 0 and battle.stage.has_next()
	_next.text = "前往矿湾  ›" if battle.stage.number == 1 else "下一关  ›"
	_crank.visible = not modal and battle.stage.forks > 0 and battle.can_build()
	_glide.visible = not modal and not battle.stage.rails.is_empty() and battle.can_build()
	_zap.visible = not modal and playing and battle.stage.armory >= 4
	_crank.text = "切换 · " + ("近路" if battle.branch == 0 else "长廊")
	if battle.stage.number == Campaign.Stage.JADE:
		_crank.text = "切换 · " + ("天桥" if battle.branch == 0 else "近路")
	_zap.text = "取消雷击" if aiming else ("雷击  %d 秒" % ceili(battle.zap_left) if battle.zap_left > 0 else "星陨雷击")
	_zap.disabled = battle.zap_left > 0 or preview
	_surge.visible = not modal and playing and battle.stage.number == Campaign.Stage.ENDLESS \
			and (battle.is_max_tower(selected) or battle.overload_left > 0)
	if _surge.visible:
		_surge.disabled = preview or aiming or not battle.can_overload(selected)
		var active := battle.overload_left > 0
		var face := _surge.get_theme_stylebox("disabled") as StyleBoxFlat
		face.bg_color = Color("#ffe5ad") if active else Color("#abd1d6")
		face.border_color = face.bg_color.darkened(0.2)
		_surge.text = "过载 %d 金" % Campaign.OVERLOAD_PRICE
		if active:
			_surge.text = "%d 号过载  %d 秒" % [battle.overload_site + 1, ceili(battle.overload_left)]
		elif battle.overload_site >= 0:
			_surge.text = "今夜已用"
	_crank.disabled = preview
	_glide.disabled = preview
	_ice.visible = can_edit and not field and building == null and battle.stage.armory >= 3
	_ice.disabled = preview or battle.gold < Campaign.COSTS[&"frost"][0]
	_ice.queue_redraw()
	_next.disabled = preview
	_guide.disabled = preview
	_guide.visible = not modal
	_stages.disabled = preview
	_stages.visible = not modal
	_fields.visible = (battle.stage.farm_limit > 0 or battle.dike != null) and not modal and battle.can_build() and (selected < 0 or battle.dike != null) and not aiming
	_fields.disabled = preview or (not battle.dike and battle.farm_count() >= battle.stage.farm_limit)
	_fields.tooltip_text = "出售后可以换地方种" if _fields.disabled else "查看可种植的空地  F"
	if battle.dike:
		_fields.tooltip_text = "查看可放盾的直路  F"
	_fields.queue_redraw()
	_place.visible = can_edit
	_second.visible = can_edit and (building != null or field or battle.has_mortar() or battle.dike != null or battle.light != null)
	_mortar_range(_second.is_hovered())
	if can_edit:
		var kind: StringName = building.kind if building != null else (&"farm" if field else &"arrow")
		if road:
			kind = &"bulwark"
		var cost: int = battle.price(selected, kind)
		_place.disabled = preview or cost < 0 or battle.gold < cost
		_second.disabled = preview or (building == null and not field and battle.gold < battle.price(selected, &"mortar"))
		_place.tooltip_text = "回车升级" if building != null else ("确认种植  F" if field else "回车建箭塔")
		if building != null:
			_second.tooltip_text = "白昼出售全额返还" if battle.stage.number == Campaign.Stage.BUDGET else "按投入的 75% 出售"
		else:
			_second.tooltip_text = "重新选地" if field else "熔岩重炮  M"
		if battle.dike:
			if building == null:
				_place.tooltip_text = "确认放盾  F 或回车" if road else "回车建箭塔"
				_second.tooltip_text = "重选直路" if road else "建引火灯塔  T"
				_second.disabled = preview or (not road and battle.gold < Dike.LAMP_PRICE)
			else:
				if road and battle.dike.walls[selected].hp == 0:
					_place.tooltip_text = "已破损，天亮后自动修复"
				elif building.kind in Dike.SUPPORT:
					_place.tooltip_text = "已部署，无需升级"
				_second.disabled = preview or (road and playing)
				_second.tooltip_text = "白昼可全额收回" if road or not playing else "按投入的 75% 出售"
		if battle.light:
			if building == null and not field:
				_second.tooltip_text = "建棱光塔  T"
				_second.disabled = preview or battle.gold < Campaign.Light.PRICE
			elif building:
				_second.tooltip_text = "白昼出售全额返还" if not playing else "按投入的 75% 出售"
				if building.kind == &"spire":
					_place.tooltip_text = "转动视角即可换向"
		if battle.overload_left > 0 and battle.overload_site == selected:
			_second.disabled = true
			_second.tooltip_text = "过载结束后可出售"
		_place.queue_redraw()
		_second.queue_redraw()
	_left.visible = not modal
	_right.visible = not modal
	_main.visible = not modal
	choices.present(battle)
	queue_redraw()


func _draw() -> void:
	if _second == null or in_overlay():
		return
	var playing: bool = trial.phase == Trial.Phase.DEFEND
	var period: String = "夜战" if playing else "白昼"
	var subtitle: String = battle.stage.title_at(battle.night)
	if not battle.stage.gaps.is_empty():
		subtitle = "%s  ·  %s" % [period, battle.stage.routes[quadrant]]
	elif subtitle.length() <= 7:
		subtitle = "%s  ·  %s" % [period, subtitle]
	brief.draw_shade(self)
	var badge: Texture2D = Book.ART[Voyage.ICONS[battle.stage.number]] if battle.stage.number in Campaign.Stage.CHALLENGE else null
	_frame(battle.stage.title, subtitle, "moon" if playing else "sun", badge)
	_stat(0, "金币", str(battle.gold), "coin", GOLD)
	_stat(1, "耐久", str(battle.core), "core", MINT if battle.core >= 50 else RED)
	if battle.stage.number == Campaign.Stage.ENDLESS:
		_stat(2, "夜次", "%d / ∞" % battle.night, "star", CREAM)
	else:
		_stat(2, "夜次", "%d / %d" % [battle.night, battle.stage.waves.size()], "star", CREAM)
	if battle.stage.number == Campaign.Stage.ENDLESS and playing:
		_text(Vector2(35, 126), "最佳纪录   %d 夜" % best_nights, 17, GOLD)
		_text(Vector2(35, 154), "今夜赏金   %d / %d" % [battle.night_bounty, Campaign.Stage.Tide.BOUNTY], 16, CREAM)
		if battle.overload_site >= 0 and battle.overload_left <= 0:
			_text(Vector2(35, 182), "过载已用", 16, MUTED)
		elif battle.overload_site < 0 and battle.built.any(battle.is_max_tower):
			_text(Vector2(35, 182), "点满级塔过载" if OS.has_feature("mobile") else "选满级塔过载  ·  X", 16, MINT)
	if battle.light and playing:
		_text(Vector2(35, 129), "破壳   %d 只" % battle.light.opened, 17, GOLD)
		_text(Vector2(35, 157), "单束最多   %d 只" % battle.light.best, 17, MINT)
		_text(Vector2(35, 185), "折射   %d 次" % battle.light.crosses, 17, CREAM)
		if _turn_targets > 0 and not preview:
			_draw_prism_turn()
	if battle.dike and playing:
		_text(Vector2(35, 129), "点燃  %d 支" % battle.dike.fires, 17, GOLD)
		_text(Vector2(35, 157), "挡住  %d 击" % battle.dike.blows, 17, MINT)
	if _notice_left > 0:
		_toast(_notice)
	_draw_tray()


# The cue sits directly over the two actions that can trigger it. It
# remains part of the HUD painting and never intercepts a swipe or tap.
func _draw_prism_turn() -> void:
	var ink := GOLD if _turn_targets >= 2 else MINT
	var center := Vector2(139, size.y - 57)
	var y := size.y - 101.0
	var text := "转向可折射  ·  %d 只" % _turn_targets
	_text(Vector2(24, y), text, 18, ink, 230, HORIZONTAL_ALIGNMENT_CENTER)
	for angle: float in [0.0, PI]:
		draw_arc(center, 31.0, angle - 0.83, angle + 0.83, 22, Color(ink, 0.85), 2.1, true)
		_star(self, center + Vector2.from_angle(angle) * 38, 4.5, ink)


func bridge_label() -> String:
	if battle.stage.number == Campaign.Stage.CORAL:
		return "高台长廊" if battle.branch == 0 else "星渠共鸣"
	return "底层近路" if battle.branch == 0 else "天桥折射"


func _draw_tray() -> void:
	var title: String
	var hint: String
	var mine: bool = battle.has_mortar()
	if battle.light and battle.phase != Trial.Phase.REPORT and not planting:
		var structure := battle.structure(selected)
		if selected < 0 or (not battle.is_field(selected) and (not structure or structure.kind == &"spire")):
			_light_tray()
			return
	if battle.dike and battle.phase != Trial.Phase.REPORT and not inspecting:
		_dike_tray()
		return
	if battle.phase == Trial.Phase.REPORT:
		title = "守住了%s   " % battle.stage.title + "★".repeat(battle.stars) if battle.stars > 0 else "星核失守"
		if battle.stars:
			hint = "守住 %d 夜   ·   耐久 %d / %d" % [battle.stage.waves.size(), battle.core, battle.max_core]
			if battle.stage.number == 4:
				hint = "解锁萤灯苇湾，进入第二片海域"
			elif battle.stage.number < 4:
				hint = ["解锁双岔矿湾与熔岩重炮", "解锁云崖飞渡与霜星魔塔", "解锁终焉星渊与星陨雷击"][battle.stage.number - 1]
		elif battle.light:
			hint = _light_retry_tip()
		elif battle.dike:
			hint = "把灯塔放在箭塔和路面之间，试试转向中湾石阶"
		elif battle.relay_missed:
			title = "接力中断   ·   第 %d 夜还差 %d 座信标" % [battle.night, battle.beacon_order().size() - battle.signals_lit]
			hint = "清完敌人前按顺序转到指定视角，每站停 %.1f 秒" % Campaign.SIGNAL_SECONDS
		elif battle.stage.number == Campaign.Stage.ENDLESS:
			title = "本次守住 %d 夜   ·   最佳纪录 %d 夜" % [battle.cleared_nights, best_nights]
			hint = "第 %d 夜星核失守，重新挑战可调整布防" % battle.night
		elif battle.stage.number == Campaign.Stage.BUDGET:
			hint = "白昼可全额回收，按下一夜的敌情重新布防"
		else:
			hint = "在交汇口放重炮，后段用箭塔补漏" if mine else "试试在弯道部署箭塔，空地种灵田"
	elif aiming:
		title = "选择雷击落点"
		hint = "点按或拖动瞄准，松手落雷   ·   半径 2.2 格" if OS.has_feature("mobile") else "半径 2.2 格，敌人受到伤害并减速"
	elif selected >= 0:
		var building: Campaign.Building = battle.structure(selected)
		if building == null and battle.is_field(selected):
			title = "向阳灵田   ·   %d / %d 块" % [battle.farm_count(), battle.stage.farm_limit]
			var sample := battle.preview_building(selected, &"farm")
			hint = "每 %.1f 秒 +%d 金，满 5 秒破晓 +%d" % [Campaign.FARM_PERIOD[0], battle.farm_yield(sample, false), battle.farm_yield(sample, true)]
			if battle.farm_count() >= battle.stage.farm_limit:
				hint = "灵田已满，出售后可换址"
		elif building == null:
			title = "%d 号台座   ·   部署防御塔" % (selected + 1)
			hint = "箭塔速射，重炮群伤，霜星减速" if battle.stage.armory >= 3 else ("箭塔速射，重炮群伤" if mine else "金色台座建箭塔，空地种灵田")
			if battle.high_ground(selected):
				hint = "高台加成   ·   射程 +20%  伤害 +15%"
			elif battle.near_channel(selected):
				hint = "星渠共鸣时攻速提高 25%"
		else:
			var caption: String = {&"farm": "向阳灵田", &"frost": "霜星魔塔", &"mortar": "熔岩重炮", &"arrow": "疾风箭塔"}[building.kind]
			title = "%s   ·   %d 级" % [caption, building.level]
			title += " → %d 级" % (building.level + 1) if building.level < 3 else "  已满级"
			hint = _building_hint(building)
			if battle.stage.number == Campaign.Stage.ENDLESS and battle.is_max_tower(selected):
				if battle.overload_site < 0:
					hint = "每夜仅一座塔可过载，%d 秒内 %d 倍攻速" % [Campaign.OVERLOAD_SECONDS, Campaign.OVERLOAD_RATE]
				elif battle.overload_left > 0 and selected == battle.overload_site:
					hint = "%d 倍攻速   ·   过载结束后可出售" % Campaign.OVERLOAD_RATE
	elif planting:
		title = "点选嫩芽标记的空地"
		hint = "每块 35 金，夜间种满 5 秒才有破晓收成"
	elif battle.phase == Trial.Phase.DEFEND:
		title = "第 %d 夜   ·   出发 %d / %d     拦截 %d     漏过 %d" % [battle.night, battle.spawned, battle.total, battle.kills, battle.leaks]
		hint = "夜间阵型锁定，白昼可免费重布" if battle.stage.number == Campaign.Stage.BUDGET else "夜间仍可建造和升级"
	elif battle.structures.is_empty():
		title = "守住西北两路的交汇口" if mine else "选择路边的金色台座"
		hint = "在 5 号台座试试熔岩重炮，空地可种田" if mine else "台座建箭塔，点空地种田。旋转不改变路线"
	else:
		var counts := {&"arrow": 0, &"mortar": 0, &"frost": 0}
		for site: int in battle.built:
			counts[battle.structure(site).kind] += 1
		title = "箭塔 %d 座" % counts[&"arrow"]
		if mine:
			title += "   ·   重炮 %d 座" % counts[&"mortar"]
		title += "   ·   灵田 %d 块" % battle.farm_count()
		hint = "点选建筑可升级或出售，准备好后入夜"
	if not aiming and not planting and selected < 0 and battle.can_build():
		if battle.stage.armory >= 3 and battle.phase == Trial.Phase.PLAN:
			title = _scout() if battle.stage.forks > 0 else "第 %d 夜   ·   %s" % [battle.night, battle.stage.title_at(battle.night)]
			hint = {3: "飞蝠直扑星核，箭塔与霜星塔可以防空", 4: "三路来袭，入夜后可用雷击支援",
					101: "转桥切换长廊和星渠，沿渠攻速与产金提高", 102: "点击青色箭头，连塔带台移向高地",
					103: "转桥分流，接通天桥让高台额外弹射",
					104: "左右转桥，错开时改走石阶。上滑按住俯看",
					105: "转到对面接通另一侧，途中经过中庭石阶",
					106: "东、北、南三桥可接通，西侧石阶最远",
					5: "赤钳盾蟹身披厚甲，试试重炮和霜星塔",
					6: "西路最短，先守汇合口，再留意空袭",
					7: "飞鳐直扑星核，记得给两翼补上防空",
					8: "四门来袭，给重甲留重炮，给空中留箭塔",
					107: "转动视角，试着把两队分到樱树两侧",
					108: "飞蝠会越过长阶，守住星核附近的空路" if battle.night == 1 else "先走长阶，转到西南两桥可抄近路",
					109: "四面皆可接桥，向北绕行能争取时间",
					110: "西北、东南交替来袭，移动浮台支援",
					201: "共 %d 金，白昼全额回收，夜战锁阵，无额外收入" % battle.stage.initial_gold,
					202: "入夜后按顺序接通各桥，清完敌人前点亮全部信标",
					203: "每五夜迎战领主   ·   夜间选满级塔开启过载" if battle.night == 1 else "每五夜领主来袭   ·   每夜赏金上限 %d   ·   纪录 %d 夜" % [Campaign.Stage.Tide.BOUNTY, best_nights]}.get(battle.stage.number, "")
		if not battle.stage.gaps.is_empty() and battle.phase == Trial.Phase.DEFEND:
			hint = "转动视角分流，过岔口的前队保留原路"
			for enemy: Trial.Enemy in battle.enemies:
				if enemy.actor.needs_portal:
					hint = "断桥传送   ·   前队将从原桥对岸出来"
					break
		if battle.stage.number == Campaign.Stage.RELAY and battle.phase == Trial.Phase.DEFEND:
			hint = "信标全部点亮，守住星核即可" if battle.next_beacon() < 0 else "对齐亮起的桥口，按左侧的顺序传递灯火"
		if battle.stage.forks > 0:
			title = bridge_label() + "   ·   " + title if battle.phase == Trial.Phase.PLAN else title
			if battle.phase == Trial.Phase.DEFEND:
				hint = bridge_label() + "   ·   点击转桥或转动视角分流"
	if inspecting:
		title = "俯看石阶"
		hint = "松手回到原视角，路线保持不变"
	_tray(title, hint, TRAY_WIDTH if _place.visible else 648)


func _light_retry_tip() -> String:
	if battle.stage.number == Campaign.Stage.LIGHT_DOCK:
		if battle.night == 1:
			return "首夜只走北门，试试在 9 号放棱光塔，4、5 号放箭塔"
		if battle.night == 2:
			return "第二夜改走南门，开战前先把 9 号浮台移到南路"
		return "两门同时来袭，让两座浮台各照一条路，再补箭塔防空"
	if battle.light.opened == 0:
		return "没照破雾壳。点台座看金色光带，沿来袭方向布塔"
	if battle.stage.number == Campaign.Stage.RAINBOW:
		return "先让前队走长阶，再转向接桥。前队会留在原路上"
	if &"wide_lens" in battle.boons:
		return "用广角镜守弯道，试试 1、2 号棱光塔配 4 号箭塔"
	if battle.night > 1 and battle.light.crosses == 0:
		return "本夜没有折射。让前队过弯，罗盘亮起时转向再照"
	return "白昼卖塔全额返还。试试把箭塔移到光带附近"


func _bay_tip(playing: bool) -> String:
	if not playing and battle.structure(1) == null and battle.gold >= Campaign.Light.PRICE:
		return "试试在 2 号补棱光塔，照亮弯道" if quadrant % 2 == 0 else "在 2 号补棱光塔，转动 90° 也能照到弯道"
	if &"wide_lens" in battle.boons:
		return "广角镜能照到相邻一排，也可以守住同一方向"
	if playing and battle.light.crosses > 0:
		return "折射成功   ·   每只敌人只能触发一次"
	if &"afterglow" in battle.boons:
		return "余晖保留 4.6 秒   ·   等前队过弯，罗盘亮起时再转"
	if &"flywheel" in battle.boons:
		return "飞轮加快照射   ·   等怪群聚到弯道再转向"
	return "等前队过弯，看到罗盘提示时转向可触发折射"


func _light_tray() -> void:
	var title := ""
	var hint := ""
	if inspecting:
		title = "俯看道路"
		hint = "松手回到原视角，光带与路线保持不变"
	elif selected >= 0:
		var placed := battle.structure(selected) != null
		var amber := &"afterglow" in battle.boons
		if not placed and battle.preview_kind == &"arrow":
			title = "%d 号台座  ·  疾风箭塔" % (selected + 1)
			hint = "照亮后箭伤 +%d%%，在光带附近布防" % Campaign.Light.arrow_bonus(amber)
		else:
			var gun := battle.gun_at(selected)
			var center := battle.positions[selected]
			var length := Campaign.Light.covered_length(gun, battle.light_axis(), center, light_sections)
			var dock := battle.stage.number == Campaign.Stage.LIGHT_DOCK
			title = ("棱光塔  ·  今夜覆盖 %.1f 格" if dock else "棱光塔  ·  覆盖 %.1f 格路面") % length
			# Only the fixed roads can compare the next view without
			# implicitly promising a route that disappears on a bridge turn.
			if battle.stage.gaps.is_empty():
				var other := Campaign.Light.covered_length(gun, Campaign.Light.axis(quadrant + 1), center, light_sections)
				hint = "转动 90° 后覆盖 %.1f 格" % other
				var platform := dock and selected >= battle.stage.pads.size()
				if length < 0.1 and platform and battle.night <= 2 and (center.z < 0.0) != (battle.night == 1):
					hint = "今夜只守%s，点青色箭头把塔移过去" % battle.stage.gate_name(battle.night - 1)
				elif length < 0.1 and other < 0.1:
					hint = "两个方向都照不到今夜路线，建议换位"
				elif platform:
					var side := "北路" if center.z < 0.0 else "南路"
					hint = "%s浮台   ·   %s" % [side, hint]
			elif length < 0.1:
				hint = "光带未照到路面，试试转桥或换位"
			elif battle.high_ground(selected):
				hint = "高台加成   ·   射程 +20%  伤害 +15%"
			else:
				hint = "照亮 %.1f 秒，箭伤 +%d%%" % [Campaign.Light.duration(amber), Campaign.Light.arrow_bonus(amber)]
	elif battle.phase == Trial.Phase.DEFEND:
		title = "第 %d 夜   ·   来袭 %d/%d   ·   漏过 %d" % [
				battle.night, battle.spawned, battle.total, battle.leaks]
		hint = "趁金光未灭转向再照，每只可折射一次，伤害 +%d" % Campaign.Light.REFRACTION
		if battle.stage.number == Campaign.Stage.FOG_BAY and battle.night > 1:
			hint = _bay_tip(true)
		elif battle.stage.number == Campaign.Stage.RAINBOW:
			hint = "转桥换光，趁亮再照可折射。前队走原路"
		elif battle.stage.number == Campaign.Stage.LIGHT_DOCK:
			hint = "点青色箭头调动浮台，转动视角换光向"
			if battle.night < 3:
				hint = "今夜只守%s   ·   点青色箭头调动浮台" % battle.stage.gate_name(battle.night - 1)
	else:
		title = "棱光破雾   ·   箭塔追击"
		hint = "先在 1 号建棱光塔，转动 90° 可换向" if quadrant % 2 == 0 else "试试 2 号棱光塔，转动 90° 可换向"
		if battle.stage.number == Campaign.Stage.LIGHT_DOCK:
			hint = "先在 9 号建棱光塔，浮台能调往另一条路" if quadrant % 2 == 0 else "转动 90°，让浮台的光带沿长路照射"
		elif battle.stage.number == Campaign.Stage.RAINBOW:
			hint = ["9 号高台可照到长阶，转动同时换光和接桥", "7 号高台沿东桥照射，转向同时改路", "在 2 号建棱光塔，照亮前往西桥的敌人", "3 号对准入口，转动 90° 可照向另一排"][quadrant]
		if not battle.built.is_empty():
			var count := 0
			for site in battle.built:
				if battle.structure(site).kind == &"spire":
					count += 1
			title = "棱光塔 %d 座   ·   箭塔 %d 座" % [count, battle.built.size() - count]
			if count:
				hint = "雾壳减伤 70%，照亮后再用箭塔追击"
				if battle.night > 1:
					hint = "白昼出售全额返还，按来敌方向调整光带"
		if battle.stage.number == Campaign.Stage.FOG_BAY and battle.night > 1:
			hint = _bay_tip(false)
		if battle.stage.number == Campaign.Stage.LIGHT_DOCK:
			if battle.night == 1:
				hint = "今夜只守北门   ·   9 号浮台建棱光塔，4 或 5 号建箭塔" if quadrant % 2 == 0 else "今夜只守北门   ·   转动 90° 让光带沿北路照射"
			elif battle.night == 2:
				hint = "今夜只守南门   ·   点青色箭头调 9 号浮台去南路" if not battle.to_high[0] else "9 号已调往南路   ·   白天卖塔全额返还"
			elif battle.night >= 3:
				hint = "南北门同时来袭，建议两座浮台各守一路"
	_tray(title, hint, TRAY_WIDTH if _place.visible else 648)


func _dike_tray() -> void:
	var title := ""
	var hint := ""
	var active := battle.phase == Trial.Phase.DEFEND
	var structure := battle.structure(selected)
	if planting:
		title = "选择直路上的盾标   ·   %d 金" % Dike.WALL_PRICE
		hint = "薄荷色是当前路线，蓝色可预布。桥口和岔口留空"
	elif selected >= 0:
		if battle.is_wall_site(selected):
			title = "潮盾礁  ·  路面拦截"
			hint = "挡地面怪，破损后天亮自动修复"
			if structure:
				var health: int = battle.dike.walls[selected].hp
				title = "潮盾礁  ·  耐久 %d / %d" % [health, Dike.DURABILITY]
				hint = "挡住地面怪，白昼可全额收回"
				if health <= 0:
					hint = "已破损，天亮后自动修复"
			if _blocked:
				hint = "这里有地面怪，等它离开再放盾"
			elif (not structure or battle.dike.walls[selected].hp > 0) and not battle.dike.on_route(selected, battle.nav.get_route()):
				hint = "转到%s，后队就会经过这里" % battle.dike.road_name(selected, battle.stage)
		elif not structure:
			title = "%d 号台座   ·   建塔" % (selected + 1)
			hint = "箭塔远射，灯塔点燃穿过灯火的箭"
			if dike_links.x > 0:
				hint = "此处建灯塔，可点燃 %d 座箭塔的箭" % dike_links.x
			elif dike_links.y > 0:
				hint = "此处建箭塔，可借已有灯塔点火"
			elif not battle.built.is_empty():
				hint = "灯塔放在箭塔和路面之间，更容易点燃箭矢"
		elif structure.kind == &"beacon":
			title = "引火灯塔  ·  穿火点燃"
			hint = "命中 +%d，再灼烧 2 秒。灯火不叠加" % Dike.FIRE_BONUS
		else:
			title = "疾风箭塔  ·  %d 级" % structure.level
			hint = _building_hint(structure)
	elif active:
		title = "第 %d 夜   ·   击退 %d   漏过 %d   待出 %d" % [
				battle.night, battle.kills, battle.leaks, battle.total - battle.spawned]
		hint = "转向中湾石阶，给箭塔多争取一点时间" if quadrant in battle.stage.views else "守住石阶，转回两侧可让后队分流"
		if battle.night == 2:
			hint = "飞蝠直飞星核，记得在中路留箭塔"
	elif battle.built.is_empty():
		title = "先在 1 号台座建箭塔"
		hint = "再在 2 号建引火灯塔，让箭穿过灯火"
	elif battle.dike.lamps.is_empty():
		title = "把引火灯塔放在箭塔与路面之间"
		hint = "选中空台座，等箭路变橙再建灯塔"
	elif battle.dike.walls.is_empty():
		title = "点「放潮盾礁」选一段直路"
		hint = "试试北门和岔口之间，让怪物停在火力内"
	else:
		title = "箭塔 %d   ·   灯塔 %d   ·   潮盾礁 %d" % [
			battle.built.size(), battle.dike.lamps.size(), battle.dike.walls.size()]
		hint = ["试试转向中湾石阶，给箭塔多争取一点时间", "飞蝠会越过盾，提前在中路布防", "重甲怪耐打，把箭引过灯火"][battle.night - 1]
	_tray(title, hint, TRAY_WIDTH if _place.visible else 648)


func _change_text(value: float, after: float) -> String:
	var label: String = String.num(value, 2)
	return label if is_equal_approx(value, after) else label + "→" + String.num(after, 2)


func _building_hint(current: Campaign.Building) -> String:
	var after := current
	if current.level < 3:
		after = battle.preview_building(current.site, current.kind, current.level + 1)
	if current.kind == &"farm":
		var cycle := "%d 金 / %.1f 秒" % [battle.farm_yield(current, false), Campaign.FARM_PERIOD[current.level - 1]]
		if current != after:
			cycle += " → %d 金 / %.1f 秒" % [battle.farm_yield(after, false), Campaign.FARM_PERIOD[after.level - 1]]
		return "%s · 满5秒破晓 %s 金" % [cycle, _change_text(battle.farm_yield(current, true), battle.farm_yield(after, true))]
	var gun := current.gun
	var next := after.gun
	var reach := "射程 " + _change_text(gun.radius, next.radius)
	var targets := "目标 " + _change_text(gun.arrows, next.arrows)
	if current.kind == &"frost":
		var chill := _change_text(roundi(100 * (1 - gun.chill)), roundi(100 * (1 - next.chill)))
		return "%s · 减速 %s%% · %s" % [reach, chill, targets]
	var impact := "溅射 " + _change_text(gun.splash, next.splash) if current.kind == &"mortar" else targets
	return "%s · 伤害 %s · %s" % [reach, _change_text(gun.damage, next.damage), impact]


func _scout() -> String:
	var seen: Array[StringName] = []
	var names: PackedStringArray = []
	for group: Array in battle.stage.wave_at(battle.night):
		if group[0] not in seen:
			seen.append(group[0])
			names.append(Brief.NAMES[group[0]])
	return "、".join(names)


func _art(button: Button, kind: StringName, p: Vector2) -> void:
	var icon: StringName = &"ice_tower" if kind == &"frost" else kind
	button.draw_texture_rect(Book.ART[icon], Rect2(p - Vector2.ONE * 25, Vector2.ONE * 50), false)


func _offer_art(button: Button, primary: bool) -> void:
	if selected < 0 or battle == null:
		return
	var building: Campaign.Building = battle.structure(selected)
	var field: bool = battle.is_field(selected)
	var kind: StringName = building.kind if building != null else (&"farm" if field else (&"arrow" if primary else &"mortar"))
	if button == _ice:
		kind = &"frost"
	if battle.dike and building == null:
		kind = &"bulwark" if battle.is_wall_site(selected) else (&"arrow" if primary else &"beacon")
	if battle.light and not primary and not field and not building:
		kind = &"spire"
	var caption: String = {&"spire": "棱光塔", &"bulwark": "放潮盾礁", &"beacon": "引火灯塔", &"frost": "霜星魔塔", &"arrow": "疾风箭塔", &"mortar": "熔岩重炮", &"farm": "确认种植"}[kind]
	var cost: int = battle.price(selected, kind)
	var amount: String = str(cost)
	if building != null:
		caption = "升级" if primary else "出售"
		amount = str(cost) if primary else "+%d" % battle.refund(selected)
		if primary and cost < 0:
			caption = "已满级"
			amount = ""
		if kind in Dike.SUPPORT or kind == &"spire":
			if primary:
				caption = "已部署"
				if kind == &"bulwark" and battle.dike.walls[selected].hp <= 0:
					caption = "已破损"
			elif kind == &"bulwark" and battle.phase == Trial.Phase.DEFEND:
				caption = "白昼可售"
				amount = ""
	elif kind == &"bulwark" and (not primary or cost < 0):
		caption = "重选路段" if not primary else "已有来敌"
		amount = ""
	elif field and (not primary or cost < 0):
		caption = "换块空地" if not primary else "已种满"
		amount = ""
	var p: Vector2 = Vector2(32, 31)
	if building != null and not primary:
		Art.coin(button, p - Vector2(3, 4), 13)
		Art.coin(button, p + Vector2(6, 6), 11)
	else:
		_art(button, kind, p)
	var font: Font = get_theme_default_font()
	var color: Color = Color("#426177") if button.disabled else INK
	button.draw_line(Vector2(22, 4), Vector2(button.size.x - 22, 4), Color(CREAM, 0.50), 1.5, true)
	button.draw_string(font, Vector2(56, 36 if amount.is_empty() else 29), caption, HORIZONTAL_ALIGNMENT_LEFT, 85, 16, color)
	if not amount.is_empty():
		Art.coin(button, Vector2(69, 43), 7.5)
		button.draw_string(font, Vector2(83, 49), amount, HORIZONTAL_ALIGNMENT_LEFT, 66, 16, color)
	# Subtle shortcut badge tucked cleanly in upper-right corner of build pill
	if button == _ice:
		_key_badge(button, Vector2(button.size.x - 15, 12), "I", true)
	elif kind in [&"beacon", &"spire"] and building == null:
		_key_badge(button, Vector2(button.size.x - 15, 12), "T", true)
	elif not primary and building == null and not field and not battle.dike:
		_key_badge(button, Vector2(button.size.x - 15, 12), "M", true)
	elif primary and not amount.is_empty():
		_key_badge(button, Vector2(button.size.x - 15, 12), "F" if (field or kind == &"bulwark") and building == null else "↵", true)
