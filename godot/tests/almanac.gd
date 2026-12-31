extends SceneTree
## UI checks independent of tower balance and save data.
## godot --headless --path godot --script res://tests/almanac.gd
const Campaign = preload("res://scripts/defense/campaign_trial.gd")
const Book = preload("res://ui/dawn/relic_book.gd")
const Dawn = preload("res://ui/dawn/dawn_choices.gd")
var book: Book = Book.new()
var dawn: Dawn = Dawn.new()
var picks: Array[int] = []
var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)


func _mouse(button: Button, down: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.get_global_rect().get_center()
	event.pressed = down
	root.push_input(event, true)


func _click(id: String) -> void:
	var button: Button = book.get_node(id) as Button
	_check(button.is_visible_in_tree(), "visible " + id)
	_mouse(button, true)
	_mouse(button, false)


func _layout(first: int, count: int) -> void:
	var occupied: Array[Rect2] = []
	for node: Node in book.get_children():
		if not node is Button or not node.visible:
			continue
		var rect: Rect2 = node.get_rect()
		_check(Rect2(Vector2.ZERO, book.size).encloses(rect), "in bounds " + str(node.name))
		for other: Rect2 in occupied:
			_check(not rect.intersects(other), "no button overlap " + str(node.name))
		occupied.append(rect)
	for i: int in range(Book.ORDER.size()):
		var tile: Button = book.get_node("Entry%d" % i) as Button
		_check(tile.visible == (i >= first and i < first + count), "visible range %d" % i)
	_check(book._next.visible == (book.page == 0), "page controls only for blessings")


func _browse(battle: Campaign) -> void:
	book.present(battle)
	_layout(0, 8)
	_click("PreviousPage")
	_check(book.current == 0 and book._previous.disabled, "first page boundary")
	var held_tile: Button = book.get_node("Entry3") as Button
	_mouse(held_tile, true)
	book.navigate(KEY_PAGEDOWN)
	_mouse(held_tile, false)
	_check(book.current == 8 and not held_tile.visible, "page turn cancels an old press")
	book.navigate(KEY_PAGEUP)
	_click("NextPage")
	_layout(8, 8)
	_check(book.current == 8 and book._next.disabled, "next page selects first item")
	for i: int in range(8, 16):
		_click("Entry%d" % i)
		_check(book.current == i, "click global entry %d" % i)
		book.navigate(KEY_1 + (i + 1) % 8)
		_check(book.current == 8 + (i + 1) % 8, "digit on second page")
	book.navigate(KEY_LEFT)
	_check(book.current == 7, "left across page")
	book.navigate(KEY_RIGHT)
	_check(book.current == 8, "right across page")
	book.navigate(KEY_UP)
	_check(book.current == 4, "up across page")
	book.navigate(KEY_DOWN)
	_check(book.current == 8, "down across page")
	_click("PreviousPage")
	book.navigate(KEY_UP)
	_check(book.current == 12, "up wraps to last row")
	book.navigate(KEY_PAGEUP)
	book.navigate(KEY_PAGEDOWN)
	_check(book.current == 8, "page keys")
	var held: InputEventKey = InputEventKey.new()
	held.keycode = KEY_LEFT
	held.pressed = true
	held.echo = true
	book._process(0.12)
	root.push_input(held, true)
	_check(book.current == 7, "held arrow turns page")
	book.select(15)
	book.select(-1)
	book.select(16)
	_check(book.current == 15 and book._tiles[15].visible, "direct selection and invalid indices")
	book.navigate(KEY_PAGEUP)
	_mouse(held_tile, true)
	book.navigate(KEY_V)
	_mouse(held_tile, false)
	_check(book.page == 1 and book.current == 0, "a held tile cannot select another category's entry")
	_layout(0, 8)
	book.navigate(KEY_4)
	book.navigate(KEY_DOWN)
	_check(book.current == 7, "both rows of the bestiary now have four creatures")
	book.navigate(KEY_8)
	_check(book.items[book.current] == &"nautilus", "last creature shortcut")
	_click("Category2")
	_layout(0, 4)
	_check(battle.boons.is_empty() and battle.gold == battle.stage.initial_gold, "read-only browsing")
	battle.boons.assign([&"vault", &"pearl"])
	book.present(battle)
	_check(book.current == 14 and book._state == "本局已生效", "latest gift opens on its own page")
	_layout(8, 8)


func _data() -> void:
	_check(Book.ORDER.size() == 16 and Campaign.BOONS.size() == 16, "all blessings")
	_check(Book.CREATURES.size() == 8 and Campaign.STATS.size() == 8, "all creatures")
	_check(Book.BUILDINGS.size() == 4 and Campaign.COSTS.size() == 4, "all buildings")
	var ids: Dictionary = {}
	for id: StringName in Book.ORDER + Book.CREATURES + Book.BUILDINGS:
		_check(not ids.has(id), "unique entry " + str(id))
		ids[id] = true
		if not Book.SLOTS.has(id):
			var texture: Texture2D = Book.ART.get(id)
			_check(texture != null and texture.get_size() == Vector2(512, 512)
				and texture.resource_path.ends_with("/%s.svg" % id), "dedicated art " + str(id))
		var data: Array = book._entry(id)
		if id in Book.CREATURES:
			var stats: Dictionary = Campaign.STATS[id]
			_check(data[1].contains("基础生命 %d" % stats.hp) and data[1].contains("护甲 %d" % stats.armor)
				and data[1].contains("星核伤害 %d" % stats.damage), "base stats " + str(id))
			if stats.has("resist"):
				_check(data[2].contains("%d%%" % roundi(stats.resist * 100.0)), "slow resistance " + str(id))
		elif id in Book.BUILDINGS:
			var kind: StringName = &"frost" if id == &"ice_tower" else id
			_check(data[1].contains("%d 金" % Campaign.COSTS[kind][0]), "building price " + str(id))
		else:
			_check(data == Campaign.BOONS[id], "shared description " + str(id))
	for number: int in Campaign.Stage.Data.LEVELS:
		var battle: Campaign = Campaign.new(number)
		book.present(battle)
		for id: StringName in Book.ORDER:
			_check((book._status(id) == "本关可抽取") == battle.allows_boon(id), "pool %d %s" % [number, id])
		for id: StringName in Book.CREATURES:
			_check((book._status(id) == "本岛出没") == battle.stage.has_enemy(id), "habitat %d %s" % [number, id])
		if number == Campaign.Stage.BUDGET:
			_check(book._status(&"farm") == "本模式禁用灵田", "budget mode excludes farms")
			_check(book._status(&"pierce") == "本模式不抽取赐福", "budget mode excludes blessings")
		battle.free()


func _choices(battle: Campaign) -> void:
	book.hide()
	dawn.picked.connect(func(index: int) -> void: picks.append(index))
	for count: int in [3, 2, 1]:
		battle.offers.assign(Book.ORDER.slice(-count))
		dawn.present(battle)
		var first: Button = dawn.get_node("Gift0") as Button
		var last: Button = dawn.get_node("Gift%d" % (count - 1)) as Button
		_check(is_equal_approx(first.position.x + last.position.x + last.size.x, dawn.size.x), "center remaining gifts")
		dawn._process(0.24)
		dawn.request_pick(0)
		_mouse(first, true)
		dawn._process(0.02)
		_mouse(first, false)
		_check(picks.is_empty(), "guard covers an early key and held press")
		_mouse(last, true)
		dawn.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		_mouse(last, false)
		_check(picks.is_empty(), "switching modes cannot claim a gift on a held press")
		_mouse(last, true)
		_mouse(last, false)
		_check(picks == [count - 1], "fresh press after reveal")
		picks.clear()
	battle.offers.clear()
	dawn.present(battle)
	_check(not dawn.visible, "no empty choices overlay")


func _run() -> void:
	root.add_child(book)
	root.add_child(dawn)
	await process_frame
	_data()
	var battle: Campaign = Campaign.new(Campaign.Stage.ENDLESS)
	_browse(battle)
	_choices(battle)
	battle.free()
	book.queue_free()
	dawn.queue_free()
	await process_frame
	print("Almanac: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
