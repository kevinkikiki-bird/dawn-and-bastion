extends "res://tests/modes.gd"
## Compare the same camera exposure with and without a small real monster.
## Fill all pads first, including the ones a player cannot yet afford.
const Boards = preload("res://tests/stairs.gd")
var sweep := OS.get_cmdline_user_args().has("--sweep")
var night := OS.get_cmdline_user_args().has("--night")
var samples := 0
var lowest := 225


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("stairs_render requires a graphics device")
		quit(2)
		return
	game = Scene.instantiate() as Modes
	game.progress.preview = true
	root.add_child(game)
	await process_frame
	game.switch_to(Modes.Mode.EVENT)
	for id: int in Boards.LEVELS:
		if night and id == 100:
			continue # The practice island has no night cycle.
		game.change_stage(id)
		await process_frame
		await process_frame
		await _island(id, game.active)
	var expected_steps := 136 if night else 152
	_check(samples == expected_steps * (24 if sweep else 4), "every tread in all requested views")
	game.queue_free()
	await process_frame
	print("Step visibility: %d views, minimum %d changed pixels, %d checks, %d failures" %
		[samples, lowest, checks, failures])
	quit(int(failures != 0))


func _island(id: int, view: Modes.View) -> void:
	var cam := view.camera
	view.nav.set_physics_process(false)
	view.trial.set_physics_process(false)
	cam.snap_duration_sec = 0.0
	if night:
		view.action()
		await create_timer(CampaignArt.NIGHT_TRANSITION_SEC + 0.05).timeout
		_check(view.trial.phase == Trial.Phase.DEFEND and is_equal_approx((view as Normal).art._night_blend, 1.0),
			"night lighting settled on %d" % id)
	# Isolate the 3D model. A floating health bar, star or number doesn't
	# count as proof that the enemy itself was visible behind the bridge.
	view.get_node("Interface").hide()
	var viewport := view.get_viewport()
	viewport.msaa_2d = Viewport.MSAA_DISABLED
	for i: int in range(view.trial.positions.size()):
		var tower: Node3D = view.art.make_tower() if id == 100 else view.art.make_building(&"arrow", 3)
		# Include the articulated bow; hold the same pose for the two exposures.
		view._install(i, tower)
		var rise: Tween = tower.get_meta(&"rise")
		rise.custom_step(1.0)
		tower.get_node("FiringHead").set_process(false)
	var steps := view.find_children("*Tread_*", "MeshInstance3D", true, false)
	var actor := view.nav.get_unit(view.nav.spawn_unit())
	if id != 100:
		var enemy := Trial.Enemy.new()
		enemy.actor = actor
		(view as Normal)._model(enemy)
	for angle: int in range(0, 360, 15) if sweep else [45, 135, 225, 315]:
		cam.snap_to_quadrant(cam.yaw_deg_to_nearest_quadrant(angle))
		if not is_equal_approx(cam.get_current_yaw_deg(), angle):
			cam._set_tween_yaw_deg(angle)
		if id == 103:
			(view as Normal).rig.span.show()
		actor.hide()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var background := viewport.get_texture().get_image()
		var scale := Vector2(background.get_size()) / viewport.get_visible_rect().size
		actor.show()
		for step: MeshInstance3D in steps:
			actor.global_position = step.global_position + Vector3.UP * step.get_aabb().size.y * 0.5
			await process_frame
			await RenderingServer.frame_post_draw
			var frame := viewport.get_texture().get_image()
			var center := actor.global_position + Vector3.UP * (0.5 if id == 100 else 0.4)
			var at := cam.project_world_to_screen(center) * scale
			var changed := _sample(background, frame, at, scale.y)
			lowest = mini(lowest, changed)
			samples += 1
			_check(changed >= 70, "%d at %d degrees, %s at %s has %d/225 visible samples" %
				[id, angle, step.name, actor.global_position, changed])


func _sample(background: Image, frame: Image, at: Vector2, scale: float) -> int:
	var score := 0
	for x: int in range(-7, 8):
		for y: int in range(-7, 8):
			var p := Vector2i(at + Vector2(x, y) * scale)
			var diff := frame.get_pixelv(p) - background.get_pixelv(p)
			if Vector3(diff.r, diff.g, diff.b).length_squared() > 0.0144:
				score += 1
	return score
