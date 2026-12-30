extends "res://tests/modes.gd"
## Real modes, controls and streaming players with isolated preferences.
const Score = Modes.Score


func _settle() -> void:
	for i: int in range(96):
		if game.music.is_processing():
			game.music._process(DT)


func _expect(cue: int, quiet: bool, reason: String) -> void:
	_settle()
	var music: Score = game.music
	_check(music.cue == cue and music.subdued == quiet, reason)
	var level: float = music.level * 0.1 * (0.48 if quiet else 1.0)
	for i: int in range(music._players.size()):
		var player: AudioStreamPlayer = music._players[i]
		if i == cue and not music.muted:
			_check(player.has_stream_playback() and not player.stream_paused, "current cue " + reason)
			_check(is_equal_approx(db_to_linear(player.volume_db), level), "mix " + reason)
		else:
			_check(not player.has_stream_playback() or player.stream_paused, "inactive cue " + reason)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = Scene.instantiate() as Modes
	game.progress.preview = true
	root.add_child(game)
	game.music.output_enabled = true
	await process_frame
	await process_frame
	normal = game.active as Normal
	battle = normal.battle
	battle.set_physics_process(false)
	var music: Score = game.music
	for stream: AudioStreamOggVorbis in Score.TRACKS:
		_check(stream.loop and stream.loop_offset == 0 and stream.get_length() > 40, "full imported loop")
	_check(music._path.is_empty(), "preview isolated")
	_expect(Score.Cue.DAWN, false, "day")
	var button: Button = game._tabs[0].get_parent().get_node("Music") as Button
	var pos: Vector2 = button.get_global_rect().get_center()
	_click(pos)
	_check(music.muted and normal.selected < 0, "mute from the screen")
	_expect(Score.Cue.DAWN, false, "muted")
	_key(KEY_K)
	_check(not music.muted, "unmute from keyboard")
	var zoom: float = normal.camera.get_camera_3d().size
	var wheel := InputEventMouseButton.new()
	wheel.position = pos
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	root.push_input(wheel, true)
	_check(music.level == 7 and normal.camera.get_camera_3d().size == zoom, "wheel changes only music")
	_key(KEY_3)
	_key(KEY_ENTER)
	_key(KEY_8)
	_key(KEY_ENTER)
	_key(KEY_SPACE)
	_expect(Score.Cue.NIGHT, false, "night")
	var source: AudioStreamPlayback = music._players[Score.Cue.NIGHT].get_stream_playback()
	_key(KEY_SPACE)
	_key(KEY_B)
	_expect(Score.Cue.NIGHT, true, "book")
	_key(KEY_B)
	_key(KEY_TAB)
	music._process(0.48)
	var midway: Vector3 = music._mix
	_check(midway.y > 0 and midway.z > 0 and is_equal_approx(midway.length(), 1.0), "crossfade")
	_key(KEY_TAB)
	_check(music._mix == midway, "reversal keeps current gains")
	_expect(Score.Cue.NIGHT, false, "resume")
	_check(music._players[Score.Cue.NIGHT].get_stream_playback() == source, "speed and tab preserve playback")
	_key(KEY_TAB)
	_expect(Score.Cue.MIRAGE, false, "practice")
	_key(KEY_L)
	_expect(Score.Cue.MIRAGE, true, "map")
	_key(KEY_2)
	await process_frame
	_expect(Score.Cue.MIRAGE, false, "coral")
	_key(KEY_SPACE)
	_expect(Score.Cue.NIGHT, false, "event defense")
	_key(KEY_E)
	_expect(Score.Cue.NIGHT, false, "moving bridge")
	_key(KEY_TAB)
	_tick(2400)
	_check(not battle.offers.is_empty(), "dawn reward")
	_expect(Score.Cue.DAWN, true, "blessing")
	var file := "user://test-music-%s.cfg" % Time.get_ticks_usec()
	music.load_preferences(file)
	music.toggle()
	music.adjust(4)
	music.toggle()
	var reloaded := Score.new()
	reloaded.load_preferences(file)
	_check(reloaded.muted and reloaded.level == 4, "mute remembers previous volume")
	reloaded.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	source = null
	var leaving: Array[WeakRef] = []
	for player: AudioStreamPlayer in music._players:
		if player.has_stream_playback():
			leaving.append(weakref(player.get_stream_playback()))
	await music.finish_playback()
	_check(not leaving.is_empty() and leaving.all(func(ref: WeakRef) -> bool: return ref.get_ref() == null),
			"mixer releases active and paused streams before quit")
	game.queue_free()
	await process_frame
	print("Music: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
