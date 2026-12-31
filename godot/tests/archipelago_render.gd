extends "res://tests/modes_render.gd"
## Cover the remaining islands. The first island and bridge practice are
## exercised in modes_render.gd. Read an actual root viewport on each GPU.
func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Omit --headless to exercise the ocean shader")
		quit(2)
		return
	if not OS.get_cmdline_user_args().is_empty():
		output = OS.get_cmdline_user_args()[0]
	game = Scene.instantiate() as Modes
	game.progress.preview = true
	root.add_child(game)
	await process_frame
	for id: int in [2, 3, 4, 5, 6, 7, 8, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 201, 202, 203, 204, 205, 206, 207]:
		if id == 101:
			game.switch_to(Modes.Mode.EVENT)
		game.change_stage(id)
		await process_frame
		var view: Normal = game.active as Normal
		_check(view.battle.stage.number == id, "visit %d" % id)
		_check(view.get_viewport().msaa_3d == root.msaa_3d, "project MSAA")
		# Right-hand lightning and rail controls cover the ocean probe strip.
		# Hide the HUD only, leaving the shader and actual root surface intact.
		view.hud.hide()
		var day: Vector3 = await _views("day%d" % id)
		view.action()
		await create_timer(0.62).timeout
		var night: Vector3 = await _views("night%d" % id)
		_check(day.y - night.y > 0.12, "night water darker than day on %d" % id)
	game.queue_free()
	await process_frame
	print("Archipelago ocean: %d frames, %d checks, %d failures" % [frames, checks, failures])
	quit(int(failures != 0))
