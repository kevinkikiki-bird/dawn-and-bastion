extends "res://tests/modes.gd"
## Compare browsing identical islands with desktop and phone retention.
const Stage = Campaign.Stage


func _run() -> void:
	var baseline := get_node_count()
	for trim: bool in [false, true]:
		game = Scene.instantiate() as Modes
		game.progress.preview = true
		game._trim_idle_islands = trim
		root.add_child(game)
		await process_frame
		for id: int in Stage.NORMAL.slice(1) + Stage.EVENTS:
			_key(KEY_L)
			_check(game._chart().visible, "chart before %d" % id)
			game._chart().travel.emit(id)
			await process_frame
			_check(game.active == game._islands[id], "arrive at %d" % id)
			_check(game._panels.size() == game._islands.size(), "release panel %d" % id)
			if trim:
				_check(game._islands.size() <= 2, "bound idle islands %d" % id)
		print("Trim %s: %d boards, %d nodes, %d MiB static" % [trim, game._islands.size(),
				get_node_count() - baseline, OS.get_static_memory_usage() / 1048576.0])
		_check(game._islands.size() == (2 if trim else 23), "all destinations visited")
		if trim:
			await _resume_islands()
		game.queue_free()
		await process_frame
		_check(get_node_count() == baseline, "release all island nodes")
	print("Island cache: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))


func _resume_islands() -> void:
	_check(game._practice_link == null and game._practice_map == null, "release practice controls")
	var last := game.active
	_key(KEY_TAB)
	_key(KEY_TAB)
	_check(game.active == last, "both tabs stay ready")
	game.change_stage(Stage.PRACTICE)
	await process_frame
	_check(game._practice_link != null and game._practice_map != null, "rebuild practice")
	var practice := game.active
	_key(KEY_2)
	_key(KEY_ENTER)
	_key(KEY_ESCAPE)
	await _round_trip(Stage.PRACTICE)
	_check(game.active == practice and practice.trial.built.has(1), "practice towers")
	game.change_stage(Stage.BREAKWATER)
	await process_frame
	_key(KEY_F)
	await _round_trip(Stage.BREAKWATER)
	_key(KEY_F)
	_key(KEY_B)
	await _round_trip(Stage.BREAKWATER)
	_key(KEY_B)
	_key(KEY_P)
	await _round_trip(Stage.BREAKWATER)
	_check(game.active.launcher.flying, "pig in flight")
	game.change_stage(Stage.MIRAGE)
	await process_frame
	_key(KEY_E)
	await _round_trip(Stage.MIRAGE)
	_check(game.active.camera.is_transitioning(), "resume camera turn")
	game.change_stage(Stage.GALLERY)
	await process_frame
	var zoom := game.active.camera.get_ortho_size() * 0.95
	game.active.camera.set_ortho_size(zoom)
	await _round_trip(Stage.GALLERY)
	_check(is_equal_approx(game.active.camera.get_ortho_size(), zoom), "preserve zoom")
	game.change_stage(Stage.JADE)
	await process_frame
	_key(KEY_G)
	await _round_trip(Stage.JADE)
	_check(not (game.active as Normal).battle.to_high[0], "moving platform")
	game.change_stage(Stage.CORAL)
	await process_frame
	_key(KEY_R)
	await _round_trip(Stage.CORAL)
	_check((game.active as Normal).battle.branch != (game.active as Normal).battle.stage.initial, "changed bridge")
	game.change_stage(Stage.SHOAL)
	await process_frame
	normal = game.active as Normal
	battle = normal.battle
	battle.set_physics_process(false)
	_key(KEY_3)
	await _round_trip(Stage.SHOAL)
	_key(KEY_ENTER)
	normal._secondary()
	_check(normal.selected < 0 and battle.structures.is_empty() and battle.gold < battle.stage.initial_gold, "sold final tower")
	await _round_trip(Stage.SHOAL)
	_key(KEY_SPACE)
	_tick(10)
	await _round_trip(Stage.SHOAL)
	_tick(2400)
	_check(battle.phase == Trial.Phase.REPORT, "lost night")
	await _round_trip(Stage.SHOAL)
	_key(KEY_SPACE)
	_key(KEY_3)
	_key(KEY_ENTER)
	_key(KEY_SPACE)
	_tick(2400)
	_check(normal.ui.choices.visible and not battle.offers.is_empty(), "dawn choices")
	await _round_trip(Stage.SHOAL)
	_check(battle.choose(0) and battle.sell(2), "clear last tower after dawn")
	await _round_trip(Stage.SHOAL)


func _round_trip(id: int) -> void:
	var saved := game.active
	game.change_stage(Stage.MINE if id in Stage.NORMAL else Stage.ENDLESS)
	await process_frame
	_check(is_instance_valid(saved) and not saved.trial.can_process(), "keep paused %d" % id)
	game.change_stage(id)
	await process_frame
	_check(saved == game.active, "return to %d" % id)
