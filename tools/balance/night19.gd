extends "res://tests/modes.gd"
## A late-game, playable example. Replays legitimate purchases, choices and
## strikes from one recorded trial, then lets the player handle night 19.
## Use -- --preview=203. Options --hold and --burst verify the two endings.

class Loading extends CanvasLayer:
	var injecting := false

	func _ready() -> void:
		layer = 99
		var sea := preload("res://ui/atlas/chart_ocean.gd").new()
		add_child(sea)
		sea.set_region(2, 0)
		var title := Label.new()
		sea.add_child(title)
		title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 31)
		title.add_theme_color_override("font_color", Color("fff6d5"))
		title.add_theme_color_override("font_outline_color", Color("103650"))
		title.add_theme_constant_override("outline_size", 6)
		title.text = "无尽浪潮   ·   正在重演前 18 夜"
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _input(_event: InputEvent) -> void:
		if not injecting:
			get_viewport().set_input_as_handled()


var loading := Loading.new()
var plan: Dictionary
var pulse := false
var verify := false


func _key(code: Key) -> void:
	loading.injecting = true
	super._key(code)
	loading.injecting = false


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--preview=203" not in args:
		printerr("Run in isolated preview mode with -- --preview=203")
		loading.free()
		quit(2)
		return
	verify = "--hold" in args or "--burst" in args
	pulse = "--burst" in args
	var path: String = get_script().resource_path.get_base_dir().path_join("night19.json")
	plan = JSON.parse_string(FileAccess.get_file_as_string(path))
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1280, 720)
	if change_scene_to_file("res://scenes/main/modes.tscn") != OK:
		loading.free()
		quit(2)
		return
	await process_frame
	root.add_child(loading)
	await process_frame
	game = current_scene as Modes
	normal = game.active as Normal
	battle = normal.battle
	battle.set_physics_process(false)
	_check(game.progress.preview and game.progress._path.is_empty(), "isolated progress")
	_check(battle.stage.number == 203, "endless only")
	seed(int(plan.game_seed))
	for row: Dictionary in plan.nights:
		if failures:
			break
		await _night(row)
	print("Night 19   checks=%d failures=%d cleared=%d" % [checks, failures, battle.cleared_nights])
	loading.queue_free()
	if failures or verify:
		await process_frame
		quit(int(failures > 0))
		return
	battle.set_physics_process(true)
	normal.select_site(int(plan.surge.site) - 1)
	normal.hud.notify_player("第 19 夜交给你了   ·   入夜后按 9 选重炮，按 X 过载", 6.0)


func _order(order: Dictionary) -> void:
	var site := int(order.site) - 1
	normal.select_site(site)
	var before := battle.gold
	if order.tier == 1 and order.kind == "frost":
		_key(KEY_I)
	elif order.tier == 1 and order.kind == "mortar":
		_key(KEY_M)
	else:
		_key(KEY_ENTER)
	_check(before - battle.gold == order.cost, "purchase #%s tick %s" % [order.site, order.tick])


func _night(row: Dictionary) -> void:
	var n := int(row.night)
	var last := n == int(plan.target_night)
	_check(battle.night == n and battle.gold == row.purse, "purse at %d" % n)
	if row.boon != "":
		var pick := battle.offers.find(StringName(row.boon))
		if pick < 0:
			print("offers ", battle.offers, " expected ", row.offers)
			_check(false, "blessing at %d" % n)
			return
		normal.ui.choices._process(0.31)
		_key(KEY_1 + pick)
	var orders: Array = row.orders.duplicate()
	var strikes: Array = row.strikes.duplicate()
	while not orders.is_empty() and orders[0].tick == 0:
		_order(orders.pop_front())
	_check(battle.gold == row.gold_ready and battle.core == row.core_ready, "before night %d" % n)
	if failures:
		return
	if last and not verify:
		_check(battle.cleared_nights == 18 and battle.night == 19 and battle.gold == 1280
			and battle.core == 52 and battle.max_core == 170, "playable handover")
		return
	_key(KEY_SPACE)
	_check(battle.phase == Trial.Phase.DEFEND, "launch")
	var clock := 0
	while battle.phase == Trial.Phase.DEFEND and clock < 7200 and not failures:
		clock += 1
		while not orders.is_empty() and orders[0].tick == clock:
			_order(orders.pop_front())
		if not strikes.is_empty() and strikes[0].tick == clock:
			var point: Dictionary = strikes.pop_front()
			_check(battle.strike(Vector3(point.x, point.y, point.z)), "strike at %d" % clock)
		if last and clock == plan.surge.tick:
			var site := int(plan.surge.site) - 1
			_key(KEY_1 + site)
			_check(normal.selected == site and battle.can_overload(site), "select tower")
			var before := battle.gold
			if pulse:
				_key(KEY_X)
			_check(battle.gold == before - (Campaign.OVERLOAD_PRICE if pulse else 0), "paid")
		battle._physics_process(DT)
	_check(orders.is_empty() and strikes.is_empty(), "all scheduled inputs")
	if last and pulse:
		_check(battle.kills == 43 and battle.leaks == 0 and battle.core == 61
			and clock == 1396 and battle.cleared_nights == 19, "hold the line")
	else:
		_check(battle.gold == row.gold_end and battle.core == row.core_end
			and clock == row.ticks and battle.leaks == row.leaks, "match night %d" % n)
	if last:
		print("tick=%d kills=%d leaks=%d hp=%d/%d gold=%d" % [
			clock, battle.kills, battle.leaks, battle.core, battle.max_core, battle.gold])
	await process_frame
