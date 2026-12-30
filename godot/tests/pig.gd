extends "res://tests/modes.gd"
## The same production trigger, presentation clock and mixer as a real game.
## This script never opens player progress or sound preferences.
const Launcher = preload("res://scripts/defense/pig_launcher.gd")
const Trick = Launcher.Trick
const Stage = Modes.Stage
var sounds: Array[AudioStreamWAV] = []


func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = Scene.instantiate() as Modes
	game.progress.preview = true
	root.add_child(game)
	await process_frame
	await process_frame
	normal = game.active as Normal
	battle = normal.battle
	_check(normal.launcher == null, "no meshes before the first launch")
	await _pause_and_audio()
	_repeat()
	await _travel()
	await game.music.finish_playback()
	game.queue_free()
	await process_frame
	print("Pig: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _pause_and_audio() -> void:
	game.music.output_enabled = true
	game.music._process(1.0)
	for i in 3:
		_click(Vector2(65, 61))
	var p := normal.launcher
	_check(p != null and p._path.trick == Trick.DASH, "three taps start the first trick")
	p._process(0.43)
	var foley := game.music._foley
	_check(foley.playing and foley.stream == Launcher.CUES[0], "audible sniff")
	_key(KEY_K)
	game.music._process(0.4)
	_check(not foley.playing and game.music.muted, "muting fades an active effect")
	p._process(0.64)
	_check(not foley.playing, "a muted launch stays silent")
	_key(KEY_K)
	game.music._process(0.6)
	for key: Key in [KEY_B, KEY_L, KEY_TAB]:
		var time := p._clock
		var at := p._pig.transform
		_key(key)
		await process_frame
		await process_frame
		_check(not p.can_process() and p._clock == time and p._pig.transform == at, "freeze %s" % key)
		if key != KEY_TAB:
			_key(KEY_P)
			_check(not p.visible, "no launch underneath a modal")
		_key(key)
		await process_frame
		await process_frame
		_check(game.active == normal and p.can_process() and p._clock > time and p.visible, "resume %s" % key)
	var origin := p.global_transform
	var target := p._finish
	normal.camera.snap_duration_sec = 0
	normal.camera.step_quadrant(1)
	normal.camera.set_ortho_size(normal.camera.max_ortho_size)
	_check(p.global_transform == origin and p._finish == target, "a rotation cannot retarget the shot")
	normal.camera.snap_to_quadrant(0)
	normal.camera.set_ortho_size(normal.camera.default_ortho_size)
	p._process(p._land - p._clock + 0.01)
	_check(foley.playing and foley.stream == Launcher.CUES[2], "water contact cue")
	_key(KEY_TAB)
	_check(not foley.playing, "a hidden island cannot keep playing effects")
	_key(KEY_TAB)
	p._process(4.0)
	await game.music.finish_playback()


func _record(sample: AudioStreamWAV) -> void:
	sounds.append(sample)


func _repeat() -> void:
	var p := normal.launcher
	p.sound.connect(_record)
	var warmed := 0
	var poses: Dictionary = {}
	for i in 12:
		var trick := (i + 1) % 4
		var fps: int = [30, 60, 120][i / 4]
		var start := Time.get_ticks_usec()
		_key(KEY_P)
		var cost := Time.get_ticks_usec() - start
		if i < 4:
			print("  Trick %d start %d us" % [trick, cost])
		_check(p == normal.launcher and p.flying and p._path.trick == trick, "advance once per successful launch")
		_key(KEY_P)
		_check(p._path.trick == trick, "do not skip or queue a duplicate")
		sounds.clear()
		var mid := Launcher.IGNITION + 0.5 * p._path.seconds
		var valid_pose := true
		for stop: float in [0.55, mid, p._land + 0.08, p._land + 1.24, p.duration() + 0.04]:
			while p.flying and p._clock < stop - 0.000001:
				p._process(minf(1.0 / fps, stop - p._clock))
				valid_pose = valid_pose and p._pig.transform.is_finite() and p._pig.basis.determinant() > 0
			if stop == mid:
				_check(p._pig.visible and not p._gun.visible and p._pig.position.is_equal_approx(p._path.position(0.5)), "airborne")
				_check((p._pig.basis.y.dot(p._screen.y) < 0) == (trick == Trick.FLIP), "only flip turns upside down")
				_check((p._parasol != null and p._parasol.visible) == (trick == Trick.PARASOL), "canopy isolation")
				_check((p._bubbles != null and p._bubbles._large.is_visible_in_tree()) == (trick == Trick.BUBBLE), "bubble isolation")
				if poses.has(trick):
					_check(p._pig.transform.is_equal_approx(poses[trick]), "same pose at %d FPS" % fps)
				poses[trick] = p._pig.transform
			elif stop == p._land + 0.08:
				_check(p._pig.blink > 0.95 and p._raft.visible and p._pig.position.y < p._finish.y, "cushioned landing")
			elif stop == p._land + 1.24:
				_check(p._pig.paddle == 0 and p._pig.position.distance_to(p._raft.position) < 0.65, "seated on float")
		_check(valid_pose and not p.flying and not p.visible and not p.is_processing(), "idle after exit")
		var expected := Launcher.CUES.duplicate()
		if trick == Trick.BUBBLE:
			expected.insert(2, Launcher.CUES[1])
		_check(sounds == expected, "one cue per beat at %d FPS" % fps)
		var count := p.find_children("*", "", true, false).size()
		if i == 3:
			warmed = count
		if i > 3:
			_check(count == warmed, "reuse rig, float, props and all particles")
	_check(battle.gold == 135 and battle.core == 100 and battle.built.is_empty(), "no cost or damage")
	p.sound.disconnect(_record)


func _travel() -> void:
	var index := 1
	var body := normal.launcher._pig.model.body
	for id: int in Stage.NORMAL + Stage.EVENTS:
		game.change_stage(id)
		await process_frame
		var view := game.active
		var revision := view.nav.get_path_version()
		var enemies := view.trial.enemies.size()
		_key(KEY_P)
		var p := view.launcher
		_check(p != null and p._path.trick == index % 4, "the next trick follows you to island %d" % id)
		if p != null:
			_check(p._pig.model.body == body, "share the same sculpt on island %d" % id)
			p._process(0.48)
			if id == Stage.PRACTICE:
				_key(KEY_L)
				await process_frame
				_check(not p.can_process() and not p.visible and is_equal_approx(p._clock, 0.48), "practice chart pause")
				_key(KEY_L)
			p._process(p.duration())
			_check(view.trial.enemies.size() == enemies and view.nav.get_path_version() == revision, "no route or enemy changes on %d" % id)
			_shoreline(id, p, view.camera, view.water_level)
		index += 1


func _shoreline(id: int, p: Launcher, camera: OrthoOrbitCamera, water: float) -> void:
	camera.snap_duration_sec = 0
	for zoom: float in [camera.min_ortho_size, camera.default_ortho_size]:
		camera.set_ortho_size(zoom)
		for q in 4:
			camera.snap_to_quadrant(q)
			p._frame_shot(camera, water, Trick.DASH)
			var label := "island %d Q%d zoom %.1f" % [id, q, zoom]
			for pos: Vector3 in [p._gun.position, p._finish]:
				var center := p.to_global(pos)
				var radius := 0.96 if pos == p._gun.position else 1.28
				var distance := p._lagoon._clearance(p._lagoon._shore, Vector2(center.x, center.z))
				_check(distance >= radius * p.global_basis.x.length(), "water clearance " + label)
