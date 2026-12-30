extends "res://tests/modes.gd"
## Exercise the same notifications sent by the Android activity. No real
## progress, music preferences or operating-system exit is involved.


func _back() -> void:
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _finger(point: Vector2, down: bool, canceled := false) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = point
	touch.pressed = down
	touch.canceled = canceled
	root.push_input(touch, true)


func _run() -> void:
	game = Scene.instantiate() as Modes
	game.progress.preview = true
	root.add_child(game)
	await process_frame
	normal = game.active as Normal
	battle = normal.battle
	normal._toggle_map()
	_back()
	_check(not normal.ui.voyage.visible and not paused, "Back closes chart")
	normal._toggle_book()
	_back()
	_check(not normal.ui.book.visible and not paused, "Back closes book")
	normal._toggle_fields()
	_back()
	_check(not normal.ui.planting and not paused, "Back cancels planting")
	normal.select_site(2)
	_back()
	_check(normal.selected == -1 and battle.structures.is_empty(), "Back does not buy a tower")
	normal.action()
	await physics_frame
	_back()
	var panel := game._pause_menu
	var time := battle._elapsed
	_check(paused and panel.visible and not normal.can_process(), "pause covers live wave")
	await physics_frame
	await physics_frame
	_check(battle._elapsed == time, "nothing advances while paused")
	_back()
	_check(not paused and not panel.visible, "Back resumes")
	await physics_frame
	_check(battle._elapsed > time, "wave continues")
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(paused and panel.visible, "background while defending")
	var at := panel._exit.get_global_rect().get_center()
	_mouse(at, true)
	_back()
	_mouse(at, false)
	_check(not paused and not panel._exiting, "release after dismiss never quits")
	_back()
	_click(panel._resume.get_global_rect().get_center())
	_check(not paused and not panel.visible, "resume button")
	game.switch_to(Modes.Mode.EVENT)
	game._practice_menu()
	_back()
	_check(not game._practice_map.visible and not paused, "Back in practice")
	game.change_stage(Campaign.Stage.BREAKWATER)
	normal = game.active as Normal
	normal._toggle_fields()
	_back()
	_check(not normal.ui.planting and not paused, "Back cancels road placement")
	game.change_stage(4)
	await process_frame
	normal = game.active as Normal
	battle = normal.battle
	battle.set_physics_process(false)
	_key(KEY_SPACE)
	_tick(75)
	_key(KEY_Z)
	var yaw := normal.camera.get_current_yaw_deg()
	var at_enemy := normal.camera.project_world_to_screen(battle.enemies.front().aim_point())
	_finger(at_enemy, true)
	_finger(at_enemy, false, true)
	_check(normal.ui.aiming and battle.zap_left == 0, "cancelled touch keeps charge")
	var start := Vector2(675, 350)
	_finger(start, true)
	var drag := InputEventScreenDrag.new()
	drag.relative = at_enemy - start
	drag.position = at_enemy
	root.push_input(drag, true)
	_check(normal._aim.is_equal_approx(battle.enemies.front().actor.global_position), "touch aim tracks movement")
	_check(normal.camera.get_current_yaw_deg() == yaw and battle.zap_left == 0, "aiming cannot turn the island")
	_finger(at_enemy, false)
	_check(battle.zap_left == 9 and battle.kills == 1 and not normal.ui.aiming, "drag release casts once")
	_check(normal.camera.is_processing_unhandled_input(), "camera re-enabled")
	game.queue_free()
	await process_frame
	print("Android navigation: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
