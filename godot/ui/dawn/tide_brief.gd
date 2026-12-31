extends Control
## A non-interactive margin on the sea. It never takes placement clicks.
const Battle = preload("res://scripts/defense/campaign_trial.gd")
const Book = preload("res://ui/dawn/relic_book.gd")
const Hud = preload("res://scripts/defense/defense_hud.gd")
const NAMES: Dictionary = {
	&"slime": "史莱姆", &"goblin": "哥布林", &"golem": "巨像", &"bat": "飞蝠",
	&"boss": "领主", &"crab": "盾蟹", &"ray": "飞鳐", &"nautilus": "雾壳螺",
}
const IVORY = Hud.CREAM
const YELLOW = Hud.GOLD
const ICE = Hud.MINT
const GATE_COLORS: Array[Color] = [Color("#ffdd8d"), Color("#89f8e2"), Color("#ffbdc5"), Color("#dbcdff")]
var gates: Array[Dictionary] = []
var _battle: Battle
var _night: int = -1
var _quadrant: int = 0
var _shade := GradientTexture2D.new()
var _total: int = 0
var _height: int = 0


func _ready() -> void:
	name = "TideBrief"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shade.width = 256
	_shade.height = 256
	_shade.fill = GradientTexture2D.FILL_RADIAL
	_shade.fill_from = Vector2(0.02, 0.5)
	_shade.fill_to = Vector2(0.52, 0.5)
	_shade.gradient = Gradient.new()
	_shade.gradient.offsets = PackedFloat32Array([0.0, 0.48, 0.78, 1.0])
	_shade.gradient.colors = PackedColorArray([Color("#072d46c7"), Color("#07314aaa"), Color("#07314a48"), Color("#0c344700")])


func refresh(battle: Battle, quadrant: int, hidden: bool) -> void:
	_quadrant = quadrant
	if _battle != battle or _night != battle.night:
		_battle = battle
		_night = battle.night
		gates = battle.stage.forecast(battle.night)
		_total = 0
		_height = 40
		for lane: Dictionary in gates:
			if lane.is_empty():
				continue
			_height += 27 if gates.size() > 1 else 0
			for kind: StringName in lane:
				_total += lane[kind]
				_height += 38
	var relay := battle.stage.number == Battle.Stage.RELAY
	visible = not hidden and (battle.phase == Battle.Phase.PLAN or (relay and battle.phase == Battle.Phase.DEFEND))
	set_process(visible and relay and battle.phase == Battle.Phase.DEFEND)
	queue_redraw()


func _process(_delta: float) -> void:
	if is_visible_in_tree() and _battle != null and _battle.next_beacon() >= 0:
		queue_redraw()


func _label(x: float, baseline: float, caption: String, px: int, ink: Color) -> void:
	var at := Vector2(x, baseline)
	var font := get_theme_default_font()
	draw_string(font, at + Vector2.DOWN * 1.6, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#001426aa"))
	draw_string(font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


func draw_shade(hud: Control) -> void:
	if not visible or _battle == null:
		return
	var height := (_height if _battle.phase == Battle.Phase.PLAN else 0) + (119 if _battle.stage.number == Battle.Stage.RELAY else 0)
	hud.draw_texture_rect(_shade, Rect2(-15 - hud.offset_left, 43, 608 + 2 * hud.offset_left, height + 174), false)


func _draw() -> void:
	if _battle == null:
		return
	var plan := _battle.phase == Battle.Phase.PLAN
	var relay := _battle.stage.number == Battle.Stage.RELAY
	var y := 135.0
	if relay:
		_light_chain(y, plan)
		y += 119
	if not plan:
		return
	Hud._star(self, Vector2(40, y + 1), 6, YELLOW)
	_label(54, y + 7, "今夜来袭", 18, IVORY)
	_label(146, y + 7, "%d 只" % _total, 16, YELLOW)
	draw_line(Vector2(34, y + 21), Vector2(194, y + 21), Color(ICE, 0.38), 1.3, true)
	y += 29
	for i: int in range(gates.size()):
		var group: Dictionary = gates[i]
		if group.is_empty():
			continue
		if gates.size() > 1:
			var tint := GATE_COLORS[i]
			draw_circle(Vector2(40, y + 12), 3.0, tint, true, -1, true)
			_label(52, y + 17, _battle.stage.gate_name(i), 15, tint)
			y += 27
		for kind: StringName in group:
			draw_texture_rect(Book.ART[kind], Rect2(30, y - 2, 41, 41), false)
			var stats: Dictionary = Battle.STATS[kind]
			var tag: String = "空" if stats.get("air", false) else ("甲" if stats.armor > 0 else "")
			_label(77, y + 25, NAMES[kind], 16, YELLOW if kind == &"boss" else IVORY)
			if not tag.is_empty():
				_label(116, y + 24, tag, 13, Color("#94f5ff") if tag == "空" else Color("#ffc28a"))
			_label(146, y + 25, "× %d" % group[kind], 16, IVORY)
			y += 38


func _light_chain(y: float, plan: bool) -> void:
	var order := _battle.beacon_order()
	var lit := _battle.signals_lit
	var target := _battle.next_beacon()
	var heading := "信标接力" if target >= 0 else "信标已点亮"
	Hud._star(self, Vector2(40, y + 1), 6, YELLOW)
	_label(54, y + 7, heading, 18, YELLOW if target >= 0 else ICE)
	_label(158, y + 7, "%d/%d" % [lit, order.size()], 16, IVORY)
	for i: int in range(order.size()):
		var center := Vector2(50 + 45 * i, y + 42)
		var color := ICE if i < lit else (YELLOW if i == lit else IVORY)
		if i > 0:
			draw_line(center - Vector2(29, 0), center - Vector2(17, 0), Color(color, 0.66), 2.0, true)
		draw_circle(center, 16, color if i < lit else Color("#133348"), true, -1, true)
		draw_arc(center, 16, 0, TAU, 40, Color(color, 1.0 if i <= lit else 0.4), 1.6, true)
		if i < lit:
			draw_polyline([center + Vector2(-6, 0), center + Vector2(-1, 5), center + Vector2(7, -5)], Hud.INK, 3.4, true)
		else:
			_label(center.x - 10, center.y + 5, "Q%d" % order[i], 14, color)
		if i == lit and _battle.signal_time > 0:
			draw_arc(center, 20, -PI / 2, -PI / 2 + TAU * _battle.signal_time / Battle.SIGNAL_SECONDS, 48, YELLOW, 3.1, true)
	var hint := "按顺序点亮，每站停 %.1f 秒" % Battle.SIGNAL_SECONDS
	if not plan:
		if target == -1:
			hint = "守住星核，等待天亮"
		elif _quadrant == target:
			hint = "保持视角   %.1f / %.1f 秒" % [_battle.signal_time, Battle.SIGNAL_SECONDS]
		else:
			var turn := posmod(target - _quadrant, 4)
			var action: String = ["", "右转", "转两次", "左转"][turn] if OS.has_feature("mobile") else ["", "右转 E", "转两次", "左转 Q"][turn]
			hint = "%s   到达 Q%d" % [action, target]
	_label(34, y + 88, hint, 15, IVORY)
