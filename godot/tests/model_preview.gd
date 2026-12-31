extends "res://tests/modes.gd"
## Drive the real guide, including focus loss, a second touch and the dormant
## world behind it. Also check the rendered alpha bounds when a GPU is present.
const Viewer = preload("res://ui/dawn/model_preview.gd")
var _book: Book
var _models := 0
var _images := 0


func _run() -> void:
	game = Scene.instantiate() as Modes
	game.progress.preview = true
	root.add_child(game)
	await process_frame
	await process_frame
	normal = game.active as Normal
	battle = normal.battle
	_book = normal.ui.book
	_key(KEY_SPACE)
	await physics_frame
	_key(KEY_B)
	var started := battle._elapsed
	var coins := battle.gold
	var count := battle.spawned
	_key(KEY_M)
	_check(_book.visible and _book._model == null, "no 3D viewport for blessings")
	_key(KEY_V)
	_check(_book._inspect.visible and _book._model == null, "guide defaults to original illustrations")
	_button("Book/Inspect")
	var view := _book._model
	_check(view != null and view._world.own_world_3d and view._world.find_world_3d() != null, "inspect opens a separate viewport")
	if view == null:
		quit(1)
		return
	_check(view._world.find_world_3d() != normal.get_world_3d(), "viewer owns an isolated world")
	await process_frame
	await process_frame
	await _controls(view)
	_key(KEY_1)
	for i in Book.CREATURES.size():
		_key(KEY_1 + i)
		var id := Book.CREATURES[i]
		_check(_book.current == i and _book._variant.visible == (i < 3), "skin control for " + id)
		await _inspect(view, id)
		if i < 3:
			var angle := view._yaw
			_button("Book/Variant")
			_check(_book._mine and view._yaw == angle, "same side for the alternate skin")
			await _inspect(view, "mine_" + id)
			_key(KEY_SPACE)
			_check(not _book._mine, "space returns to the standard skin")
	_key(KEY_V)
	for i in Book.BUILDINGS.size():
		_key(KEY_1 + i)
		var id := Book.BUILDINGS[i]
		for level in range(1, 4):
			_check(_book._tier == level and _book._variant.visible, "shown building tier")
			await _inspect(view, id + str(level))
			_key(KEY_SPACE)
		_check(_book._tier == 1, "level 3 wraps to 1")
	_check(battle._elapsed == started and battle.spawned == count and battle.gold == coins, "paused simulation")
	_check(battle.phase == Trial.Phase.DEFEND and not battle.speedup and battle.structures.is_empty(),
			"no construction or speed change under the model")
	_check(normal.hud.quadrant == 0 and _models == 23, "complete catalogue without turning the island")
	_button("Book/Motion")
	await process_frame
	_check(_book._model == null and not is_instance_valid(view), "art mode releases its render target")
	_key(KEY_M)
	_key(KEY_V)
	_check(_book.page == 0 and _book._model == null, "no leftover preview on blessings")
	_key(KEY_V)
	_check(_book._model != null, "motion remains selected while browsing")
	_key(KEY_ESCAPE)
	await process_frame
	await physics_frame
	await physics_frame
	_check(_book._model == null and battle._elapsed > started, "escape resumes combat")
	_key(KEY_B)
	_key(KEY_V)
	_check(_book._model == null, "reopening defaults to illustration")
	_key(KEY_M)
	_key(KEY_B)
	await process_frame
	_check(not _book.visible and _book._model == null and _book.find_children("*", "SubViewport", true, false).is_empty(),
			"closing releases the preview")
	game.queue_free()
	await process_frame
	await process_frame
	print("MODEL PREVIEW: %d models, %d rendered views, %d checks, %d failures" % [_models, _images, checks, failures])
	quit(1 if failures else 0)


func _touch(index: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = pos
	e.pressed = down
	root.push_input(e, true)


func _drag(index: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = pos
	e.relative = Vector2(-37, 0)
	root.push_input(e, true)


func _controls(view: Viewer) -> void:
	var center := view.get_global_rect().get_center()
	var angle := view._yaw
	_mouse(center, true)
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.relative = Vector2(54, 15)
	e.position = center + e.relative
	root.push_input(e, true)
	_mouse(e.position, false)
	_check(view._press == Viewer.NONE and view._yaw != angle, "mouse drag")
	angle = view._yaw
	_touch(0, center, true)
	_touch(1, center, true)
	_drag(1, center - Vector2(37, 0))
	_touch(1, center, false)
	_check(view._yaw == angle and view._press == 0, "second finger does not steal turn")
	_drag(0, center - Vector2(37, 0))
	_check(view._yaw != angle, "touch rotates")
	_touch(0, center, false)
	_mouse(center, true)
	_key(KEY_TAB)
	await process_frame
	var stopped := view._track.position
	await process_frame
	await process_frame
	_check(not view.can_process() and view._press == Viewer.NONE and view._track.position == stopped,
			"switching modes cancels press and freezes preview")
	_mouse(center, false)
	_key(KEY_TAB)
	await process_frame
	_check(_book._model == view and view.can_process(), "original viewer restored")
	_mouse(center, true)
	_key(KEY_RIGHT)
	_mouse(center, false)
	_check(_book.current == 1 and view._press == Viewer.NONE, "switching selection cancels stale drag")


func _inspect(view: Viewer, label: String) -> void:
	_models += 1
	var z := view._track.position.z
	await process_frame
	await process_frame
	_check(view == _book._model and view._model.is_visible_in_tree() and view._track.get_child_count() == 2,
			"one camera and one current model for " + label)
	if label == "nautilus":
		var shell := view._model as Viewer.Nautilus
		var phase := shell._phase
		var unveiled := shell._exposed
		view._until_action = 0.0
		await process_frame
		_check(shell._phase > phase and shell._exposed != unveiled and view._weapon == null,
				"the shell crawls in place and opens to show its core")
	elif _book.page == 1:
		_check(view._track.position.z < z and view._weapon == null, "walk cycle for " + label)
	else:
		view._until_action = 0.0
		await process_frame
		if label.begins_with("farm"):
			_check(view._field != null and view._field._reap < 1.0 and view._camera.position.z > 0, "farm front and harvest")
		else:
			_check(view._weapon._trial == null and view._weapon._pulse != null and view._camera.position.z < 0,
					"turret animates without a combat target")
	if DisplayServer.get_name() == "headless":
		return
	var angle := view._yaw
	for i in 4:
		view._yaw = angle + PI * 0.5 * i
		view._aim()
		await process_frame
		RenderingServer.force_draw(false)
		var size := view._world.size
		var occupied := view._world.get_texture().get_image().get_used_rect()
		_check(occupied.size.y > 90 and occupied.size.x > 95 and Rect2i(Vector2i.ZERO, size).grow(-5).encloses(occupied),
				"visible with margins %s side %d: %s" % [label, i, occupied])
		_images += 1
	view._yaw = angle
	view._aim()
