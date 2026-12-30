extends "res://tests/modes.gd"
## Verify the advance wave report, the dawn menu and labels on the real boards.
const Stage = Campaign.Stage


func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = Scene.instantiate() as Modes
	game.progress.preview = true
	root.add_child(game)
	await process_frame
	for id: int in Stage.NORMAL + Stage.EVENTS:
		if id == Stage.PRACTICE:
			continue
		game.change_stage(id)
		await process_frame
		normal = game.active as Normal
		battle = normal.battle
		normal.camera.snap_duration_sec = 0.0
		_gates()
		var last := 25 if id == Stage.ENDLESS else battle.stage.waves.size()
		for night: int in range(1, last + 1):
			_wave(night)
	game.queue_free()
	await process_frame
	print("Forecast: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))


func _gates() -> void:
	var cam := normal.camera
	for zoom: float in [cam.default_ortho_size, cam.min_ortho_size, cam.max_ortho_size]:
		cam.set_ortho_size(zoom)
		for q: int in range(4):
			cam.snap_to_quadrant(q)
			var markers := normal.board.marker_positions()
			var core := cam.project_world_to_screen(normal.art._core_crystal.global_position)
			var px := cam.get_pixels_per_world_unit()
			for i: int in range(markers.size()):
				var slot := "%d Q%d %.1f #%d" % [battle.stage.number, q, zoom, i + 1]
				var m := markers[i]
				_check(m.distance_to(core) >= 11.0 + px * 0.32, "number clears crystal " + slot)
				_check(normal.pick_site(m) == i, "number selects tower " + slot)
				for entry: int in range(battle.stage.entrances()):
					var gate := cam.project_world_to_screen(battle.stage.lanes[entry][0])
					_check(m.distance_to(gate) >= 11.0 + px * 0.35, "number clears summoning circle " + slot)
				for j: int in range(i):
					_check(markers[j].distance_to(m) >= 25.0, "distinct tower numbers " + slot)
			if battle.stage.entrances() <= 1:
				continue
			var flags := normal.rig.gate_flags(normal.board, battle)
			_check(flags.size() == battle.stage.entrances(), "one label per entrance")
			for i: int in range(flags.size()):
				var tag := "%d Q%d %.1f %s" % [battle.stage.number, q, zoom, battle.stage.gate_name(i)]
				var base := cam.project_world_to_screen(battle.stage.lanes[i][0])
				var label := flags[i]
				_check(label.distance_to(base) < 112 and label.distance_to(base) > 32, "entrance pointer " + tag)
				_check(Rect2(Vector2(200, 99), normal.board.size - Vector2(228, 209)).has_point(label), "inside board " + tag)
				for prior: int in range(i):
					_check(label.distance_to(flags[prior]) > 30, "distinct flags " + tag)
				for m: Vector2 in markers:
					_check(absf(m.x - label.x) >= 32 or absf(m.y - label.y) >= 24, "label clears tower number " + tag)
				for pos: Vector3 in battle.positions:
					var p := cam.project_world_to_screen(pos)
					_check(absf(p.x - label.x) >= 34 or absf(p.y - label.y) >= 24, "label clears pad " + tag)


func _wave(night: int) -> void:
	battle.night = night
	normal._sync()
	var groups := battle.stage.wave_at(night)
	var expected: Dictionary = {}
	var per_entrance: Array[Dictionary] = []
	for lane: int in range(battle.stage.entrances()):
		per_entrance.append({})
	for group: Array in groups:
		var kind: StringName = group[0]
		expected[kind] = expected.get(kind, 0) + group[1]
		var gate: Dictionary = per_entrance[group[3]]
		gate[kind] = gate.get(kind, 0) + group[1]
	var info := "%d night %d" % [battle.stage.number, night]
	_check(normal.ui.brief.gates == per_entrance, "forecast by entrance " + info)
	if night > 1 and battle.stage.number != Stage.BUDGET:
		battle.offers.assign([&"shield"])
		normal._sync()
		_check(normal.ui.choices._upcoming == expected, "dawn totals " + info)
		battle.offers.clear()
		normal._sync()
		_check(normal.ui.choices._upcoming.is_empty(), "cleared forecast " + info)
