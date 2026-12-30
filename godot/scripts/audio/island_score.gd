extends Node
## One score for the entire run. Inactive islands never own audio players.
signal changed

enum Cue { DAWN, MIRAGE, NIGHT }
const TRACKS: Array[AudioStreamOggVorbis] = [
	preload("res://assets/music/dawn.ogg"),
	preload("res://assets/music/mirage.ogg"),
	preload("res://assets/music/night.ogg"),
]
const TITLES: Array[String] = ["晨风微光", "潮汐回廊", "守夜星火"]
const FADE_SECONDS: float = 1.35
const PREFERENCES: String = "user://island_music.cfg"
var cue: int = -1
var subdued: bool = false
var level: int = 6
var muted: bool = false
var output_enabled: bool = true
var _path: String = ""
var _players: Array[AudioStreamPlayer] = []
var _foley: AudioStreamPlayer
var _mix: Vector3 = Vector3.ZERO
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _progress: float = 1.0
var _gain: float = 0.0


func _ready() -> void:
	_foley = AudioStreamPlayer.new()
	_foley.name = "Foley"
	add_child(_foley)
	for i: int in range(TRACKS.size()):
		var player := AudioStreamPlayer.new()
		player.name = Cue.keys()[i]
		player.volume_db = -80.0
		player.stream = TRACKS[i]
		add_child(player)
		_players.append(player)
	set_process(false)


func play_effect(sample: AudioStreamWAV) -> void:
	if muted or not output_enabled:
		return
	_foley.stream = sample
	_foley.volume_db = linear_to_db(maxf(0.0001, _gain))
	_foley.play()


func stop_effect() -> void:
	_foley.stop()


func _exit_tree() -> void:
	shut_down()


func shut_down() -> void:
	output_enabled = false
	stop_effect()
	set_process(false)
	for player: AudioStreamPlayer in _players:
		player.stop()


func finish_playback() -> void:
	# Scene time can jump ahead of the mixer. Observe its last references
	# without holding the streams alive, and bound the wait for a stalled driver.
	var pending: Array[WeakRef] = []
	for player: AudioStreamPlayer in _players + [_foley]:
		if player.has_stream_playback():
			pending.append(weakref(player.get_stream_playback()))
	shut_down()
	var deadline: int = Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < deadline and pending.any(func(ref: WeakRef) -> bool: return ref.get_ref() != null):
		await get_tree().process_frame


func load_preferences(path: String) -> void:
	_path = path
	var file := ConfigFile.new()
	if path.is_empty() or file.load(path) != OK:
		return
	var volume: Variant = file.get_value("music", "level", level)
	var silent: Variant = file.get_value("music", "muted", muted)
	if volume is int:
		level = clampi(volume, 1, 10)
	if silent is bool:
		muted = silent
	changed.emit()
	set_process(true)


func toggle() -> void:
	muted = not muted
	_save()


func adjust(steps: int) -> void:
	var value: int = clampi((0 if muted else level) + steps, 0, 10)
	muted = value == 0
	if not muted:
		level = value
	_save()


func _save() -> void:
	set_process(true)
	changed.emit()
	if _path.is_empty():
		return
	var file := ConfigFile.new()
	file.set_value("music", "level", level)
	file.set_value("music", "muted", muted)
	if file.save(_path) != OK:
		push_warning("音乐偏好未能保存，本次仍然有效。")


func play_for(next: Cue, quiet: bool) -> void:
	if next == cue and quiet == subdued:
		return
	subdued = quiet
	if next != cue:
		# A fast reversal starts at the current gains, even mid-crossfade.
		_from = _mix
		_to = Vector3.ZERO
		_to[next] = 1.0
		_progress = 1.0 if cue < 0 else 0.0
		cue = next
		changed.emit()
	set_process(true)


func _process(delta: float) -> void:
	_progress = minf(1.0, _progress + delta / FADE_SECONDS)
	_mix = _from.lerp(_to, _progress).normalized()
	var goal: float = 0.0 if muted else level * 0.1 * (0.48 if subdued else 1.0)
	_gain = move_toward(_gain, goal, delta * (4.0 if muted else 1.5))
	if _progress == 1.0 and _gain == goal:
		set_process(false)
	if not output_enabled:
		return
	if _foley.playing:
		_foley.volume_db = linear_to_db(maxf(0.0001, _gain))
		if muted and _gain == 0:
			stop_effect()
	for i: int in range(_players.size()):
		var player: AudioStreamPlayer = _players[i]
		var weight: float = _gain * _mix[i]
		player.volume_db = linear_to_db(maxf(0.0001, weight))
		if weight <= 0.0:
			if player.has_stream_playback():
				player.stream_paused = true
		elif player.stream_paused:
			player.stream_paused = false
		elif not player.has_stream_playback():
			player.play()
