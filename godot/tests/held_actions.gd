extends "res://tests/modes.gd"
## Godot 4.3 can synthesize a click when hiding a pressed Control.
## Exercise the real root window, SubViewports and touch-to-mouse emulation.
var _touch: bool
var _source: String


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1280, 720)
	for touch: bool in [false, true]:
		_touch = touch
		_source = "touch" if touch else "mouse"
		game = Scene.instantiate() as Modes
		game.progress.preview = true
		root.add_child(game)
		await process_frame
		await _overlays()
		await _charts()
		await _enter(Campaign.Stage.ENDLESS)
		_actions()
		await _enter(Campaign.Stage.BUDGET)
		_dawn()
		if _touch:
			await _after_gesture()
		game.queue_free()
		await process_frame
	print("Held actions: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))


func _enter(id: int) -> void:
	game.change_stage(id)
	await process_frame
	normal = game.active as Normal
	battle = normal.battle
	battle.set_physics_process(false)


func _press(at: Vector2, down: bool, cancel: bool = false, finger: int = 0) -> void:
	if _touch:
		var event := InputEventScreenTouch.new()
		event.index = finger
		event.window_id = root.get_window_id()
		event.position = root.get_final_transform() * at
		event.pressed = down
		event.canceled = cancel
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	else:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.canceled = cancel
		root.push_input(event, true)


func _drag_to(at: Vector2, finger := 0) -> void:
	var motion := InputEventScreenDrag.new()
	motion.index = finger
	motion.window_id = root.get_window_id()
	motion.position = root.get_final_transform() * at
	Input.parse_input_event(motion)
	Input.flush_buffered_events()


func _tap_action(button: Button) -> void:
	var at := button.get_global_rect().get_center()
	_press(at, true)
	_press(at, false)


# The camera receives input before its parent and consumes the end of
# a gesture. The next finger must be able to press a button immediately.
func _after_gesture() -> void:
	await _enter(Campaign.Stage.RAINBOW)
	await process_frame
	var cam := normal.camera
	cam.snap_duration_sec = 0.0
	var p := normal.get_viewport().get_visible_rect().size * 0.5
	_press(p, true)
	_drag_to(p + Vector2.UP * 185.0)
	_check(cam.is_inspecting_stairs(), "touch enters stair view")
	_press(p + Vector2.UP * 185.0, false)
	_check(normal._touches.is_empty(), "stair release reaches board")
	_tap_action(normal.ui._right)
	_check(cam.get_committed_quadrant() == 1, "first tap rotates after lift")
	_press(p, true)
	_drag_to(p + Vector2.LEFT * 195.0)
	_press(p + Vector2.LEFT * 195.0, false)
	_check(normal._touches.is_empty(), "horizontal release reaches board")
	var before := cam.get_committed_quadrant()
	_tap_action(normal.ui._left)
	_check(cam.get_committed_quadrant() == posmod(before - 1, 4), "first tap after a swipe")
	_press(p, true)
	_press(p + Vector2(90, 0), true, false, 1)
	_drag_to(p + Vector2(125, 0), 1)
	_press(p, false)
	_check(normal._touches.size() == 1 and normal._touches.has(1), "another finger is still down")
	_press(p + Vector2(125, 0), false, false, 1)
	_check(normal._touches.is_empty(), "last pinch release, nonzero finger")
	cam.snap_to_quadrant(0)
	var pad := cam.project_world_to_screen(battle.positions[8])
	_press(pad, true, false, 2)
	_press(pad, false, false, 2)
	_check(normal.selected == 8, "different touch index can select a pad")
	_tap_action(normal.ui._second)
	_check(battle.structure(8) != null, "build on first tap")
	_press(p, true)
	_drag_to(p + Vector2.RIGHT * 210.0)
	_press(p + Vector2.RIGHT * 210.0, false)
	_tap_action(normal.ui._main)
	_check(battle.phase == Trial.Phase.DEFEND, "first tap starts night after rotation")


func _hold(button: Button) -> Vector2:
	var at := button.get_global_rect().get_center()
	_press(at, true)
	_check(button.button_pressed, "%s really pressed %s" % [_source, button.name])
	return at


func _overlays() -> void:
	await _enter(Campaign.Stage.SHOAL)
	for code: int in [KEY_L, KEY_B, KEY_NONE]:
		var at := _hold(game._tabs[1])
		if code != KEY_NONE:
			_key(code)
		_press(at, false, code == KEY_NONE)
		_check(game.active == normal, _source + " no mode switch from canceled tab")
		if code != KEY_NONE:
			_key(code)
	_key(KEY_B)
	var book := normal.ui.book
	var entry := _hold(book._tiles[1])
	_press(entry, false, true)
	_check(book.current == 0 and book.visible, _source + " canceled guide tap")
	_key(KEY_B)
	for code: int in [KEY_3, KEY_ENTER, KEY_ENTER, KEY_SPACE]:
		_key(code)
	_tick(3600)
	normal.ui.choices._process(0.31)
	var gift := _hold(normal.ui.choices._buttons[1])
	_press(gift, false, true)
	_check(normal.ui.choices.visible and battle.boons.is_empty(), _source + " canceled gift tap")
	_key(KEY_1)


func _charts() -> void:
	var campaign := game.active
	_key(KEY_L)
	var story := game._chart()
	_key(KEY_TAB)
	await process_frame
	var practice := game.active
	_key(KEY_L)
	var event := game._chart()
	for chart: Modes.Voyage in [event, story]:
		var at := _hold(chart._buttons[1])
		_press(at, false, true)
		_check(story.visible and event.visible and game._chart() == chart, _source + " canceled island tap")
		at = _hold(chart._buttons[1])
		_key(KEY_TAB)
		_press(at, false)
		await process_frame
		_check(game.active == (campaign if chart == event else practice) and story.visible and event.visible,
				_source + " a held island cannot travel from either chart on Tab")
	_key(KEY_L)
	var start := _hold(practice.hud._main)
	_key(KEY_L)
	_press(start, false)
	_check(event.visible and practice.trial.phase == Trial.Phase.PLAN, _source + " no hidden practice launch")
	_key(KEY_L)
	_key(KEY_TAB)
	var slot := _hold(story._buttons[1])
	_key(KEY_3)
	await process_frame
	var next := game.active
	_key(KEY_L)
	_press(slot, false)
	_check(next != campaign and game.active == next and game._chart().visible and not story.visible,
			_source + " opening a new chart cannot complete the last island's gesture")
	_key(KEY_L)


func _state() -> Array:
	return [battle.gold, battle.built.duplicate(), battle.phase, battle.speedup, battle.overload_site]


func _interrupt(button: Button) -> void:
	var emitted: Array[int] = []
	var observe := func() -> void: emitted.append(1)
	button.pressed.connect(observe)
	for command: String in ["2", "L", "B", "Tab", "window", "application", "cancel"]:
		_key(KEY_1)
		emitted.clear()
		var label := "%s %s interrupted by %s" % [_source, button.name, command]
		var before := _state()
		var at := _hold(button)
		match command:
			"window": normal.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			"application": root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			"cancel": pass
			_: _key(OS.find_keycode_from_string(command))
		_check(_state() == before and emitted.is_empty(), label + " before release")
		match command:
			"2": _check(normal.selected == 1, label + " changed site")
			"L", "B":
				_check(normal.ui.in_overlay(), label + " opened overlay")
				_key(KEY_ESCAPE)
			"Tab":
				_check(game.active != normal, label + " switched board")
				_key(KEY_TAB)
		_press(at, false, command == "cancel")
		_check(_state() == before and emitted.is_empty(), label + " after release")
	button.pressed.disconnect(observe)


func _actions() -> void:
	# Fixture for testing a switch between two simultaneously eligible towers.
	battle.gold = 1000
	_interrupt(normal.ui._stages)
	_interrupt(normal.ui._guide)
	_interrupt(normal.ui._place)
	_interrupt(normal.ui._ice)
	_interrupt(normal.ui._second)
	_interrupt(normal.ui._main)
	if _touch:
		var held := _hold(normal.ui._place)
		_press(Vector2(480, 300), true, false, 1)
		_press(Vector2(480, 300), false, false, 1)
		_press(held, false)
		_check(battle.built.is_empty(), "second finger cancels deployment")
	var at := _hold(normal.ui._place)
	_key(KEY_ENTER)
	_press(at, false)
	_check(battle.structure(0) != null and battle.structure(0).level == 1, _source + " Enter only buys once")
	_key(KEY_2)
	at = _hold(normal.ui._place)
	_press(at, false)
	_check(battle.built == [0, 1], _source + " fresh deployment still works")
	_interrupt(normal.ui._second)
	for key: Key in [KEY_1, KEY_2]:
		_key(key)
		_key(KEY_ENTER)
		_key(KEY_ENTER)
	at = _hold(normal.ui._main)
	_key(KEY_SPACE)
	_press(at, false)
	_check(battle.phase == Trial.Phase.DEFEND and not battle.speedup, _source + " Space only starts the night")
	_interrupt(normal.ui._surge)
	var gold := battle.gold
	at = _hold(normal.ui._surge)
	_tick(42)
	_press(at, false)
	_check(battle.overload_site == 0 and gold - battle.gold == Campaign.OVERLOAD_PRICE,
			_source + " normal refresh while held allows one paid activation")


func _dawn() -> void:
	# The same visible button changes from adjusting speed to starting a new
	# night. Budget mode has no intervening blessing overlay or key press.
	_key(KEY_4)
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	_key(KEY_5)
	_key(KEY_I)
	_key(KEY_ENTER)
	_key(KEY_SPACE)
	var at := _hold(normal.ui._main)
	_tick(3600)
	_check(battle.night == 2 and battle.phase == Trial.Phase.PLAN, _source + " dawn during press")
	_press(at, false)
	_check(battle.phase == Trial.Phase.PLAN, _source + " no automatic second night")
	at = _hold(normal.ui._main)
	_press(at, false)
	_check(battle.phase == Trial.Phase.DEFEND, _source + " explicit second night")
