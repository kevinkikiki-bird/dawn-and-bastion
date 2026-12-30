extends Node3D
## A cosmetic launch in the lagoon. The prop, rig and particles share one
## clock but never register a unit, alter the road or consume battle RNG.
signal sound(sample: AudioStreamWAV)

const Lagoon = preload("res://scripts/defense/pig_lagoon.gd")
const Piglet = preload("res://scenes/main/piglet_rig.gd")
const Props = preload("res://scenes/main/piglet_props.gd")
const Splash = preload("res://scenes/main/piglet_splash.gd")
const Flight = preload("res://scripts/defense/pig_flight.gd")
const Trick = Flight.Trick
const Parasol = preload("res://scenes/main/piglet_parasol.gd")
const Bubbles = preload("res://scenes/main/piglet_bubbles.gd")
const IGNITION := 1.10
const FLOAT_TIME := 2.48
const CUES: Array[AudioStreamWAV] = [
	preload("res://assets/pig/sniff.wav"),
	preload("res://assets/pig/spring.wav"),
	preload("res://assets/pig/splash.wav"),
	preload("res://assets/pig/oink.wav"),
]
const BARREL_ANGLE := -0.72
const WATER_LINE := 3.59

## Shared by the mounted islands, deliberately outside saves and combat RNG.
class Playlist:
	var model := Piglet.Model.new()
	var props := Props.new()
	var _next := 0

	func take() -> Trick:
		var result := _next
		_next = (_next + 1) % Trick.size()
		return result as Trick

var flying := false
var _playlist: Playlist
var _clock := 0.0
var _gun := Node3D.new()
var _barrel := Node3D.new()
var _pig := Piglet.new()
var _raft := Node3D.new()
var _effects := Splash.new()
var _start: Vector3
var _finish: Vector3
var _path := Flight.new()
var _parasol: Parasol
var _bubbles: Bubbles
var _land: float
var _cue_times: PackedFloat32Array
var _exit_distance: float
var _screen: Basis
var _lagoon: Lagoon


func _init(playlist := Playlist.new()) -> void:
	_playlist = playlist
	_pig.model = playlist.model


func _ready() -> void:
	hide()
	set_process(false)
	_gun.name = "Cannon"
	_barrel.name = "Barrel"
	_pig.name = "Piglet"
	_raft.name = "Lifebuoy"
	_effects.name = "Spray"
	add_child(_gun)
	_gun.add_child(_barrel)
	add_child(_raft)
	add_child(_pig)
	add_child(_effects)
	for part: MeshInstance3D in _pig.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var props := _playlist.props
	props.build_cannon(_gun, _barrel)
	props.build_float(_raft)
	_effects.build(props)


func duration() -> float:
	return _land + FLOAT_TIME


func launch(camera: OrthoOrbitCamera, water_level: float) -> bool:
	if flying:
		return false
	_clock = 0.0
	flying = true
	_frame_shot(camera, water_level, _playlist.take())
	_land = IGNITION + _path.seconds
	_cue_times = PackedFloat32Array([0.42, IGNITION - 0.05, _land, _land + 1.17])
	if _path.trick == Trick.PARASOL and _parasol == null:
		_parasol = Parasol.new()
		add_child(_parasol)
	if _path.trick == Trick.BUBBLE and _bubbles == null:
		_bubbles = Bubbles.new()
		add_child(_bubbles)
	if _bubbles != null:
		_bubbles.visible = _path.trick == Trick.BUBBLE
	show()
	set_process(true)
	_sample()
	if DisplayServer.get_name() == "headless":
		RenderingServer.force_draw(false)
	return true


func _frame_shot(camera: OrthoOrbitCamera, water_level: float, trick: Trick) -> void:
	# Compose once, in the island's 3D world. A later turn or zoom does not
	# teleport the pig. Use the actual lens pitch, including raised stair views.
	var lens := camera.get_camera_3d()
	var width := camera.get_viewport().get_visible_rect().size.x / camera.get_pixels_per_world_unit()
	# A tightly zoomed 4:3 frame has less coast to spare than a phone.
	var fit := clampf((width - 16.0) / 6.0 + 0.52, 0.52, 1.0)
	var unit := lens.size / 12.6 * fit
	var center := camera.global_position
	center.y = water_level
	if _lagoon == null:
		_lagoon = Lagoon.new()
		_lagoon.survey(get_parent(), center)
	global_transform = Transform3D(camera.global_basis.scaled(Vector3.ONE * unit), center)
	var pitch := asin(lens.global_basis.z.y)
	_screen = Basis(Vector3.RIGHT, -pitch)
	_effects.align_to(_screen)
	var half_width := width / (2 * unit)
	var line := WATER_LINE / fit
	var depth := (line - (camera.global_position.y - water_level) * cos(pitch) / unit) / sin(pitch)
	_gun.position = _lagoon.anchor(global_transform, half_width, depth, sin(pitch), false, fit)
	_start = _gun.position + Vector3.UP * 0.75 + Vector3.UP.rotated(Vector3.BACK, BARREL_ANGLE) * (Props.MOUTH + 0.35)
	_finish = _lagoon.anchor(global_transform, half_width, depth, sin(pitch), true, fit) + Vector3.UP * 0.63
	_exit_distance = half_width - _finish.x + 2.38
	# The parasol needs extra headroom. Keep the pig below the tabs and
	# leave enough clear water below the last skill button for the float.
	var height: float = [2.92, 2.78, 1.22, 2.36][trick]
	var midpoint := (_start.z + _finish.z) * 0.5
	_path.plan(trick, _start, _finish, (line + height + (midpoint - depth) * sin(pitch)) / cos(pitch))


func _process(delta: float) -> void:
	if not flying:
		return
	var previous := _clock
	_clock += delta
	if _clock >= duration():
		set_process(false)
		flying = false
		hide()
		return
	for i in _cue_times.size():
		_cue(previous, _cue_times[i], CUES[i])
	if _path.trick == Trick.BUBBLE:
		_cue(previous, IGNITION + _path.seconds * Flight.POP - 0.05, CUES[1])
	_sample()


func _cue(previous: float, time: float, sample: AudioStreamWAV) -> void:
	if previous < time and _clock >= time and _clock - time < 0.16:
		sound.emit(sample)


func _sample() -> void:
	var age := _clock - IGNITION
	var t := clampf(age / _path.seconds, 0.0, 1.0)
	var landed := maxf(_clock - _land, 0)
	var dip := _beat(0.77, 1.015, IGNITION)
	_cannon(age, dip)
	_float(t, landed)
	_pose(age, t, landed, dip)
	_effects.contact(_gun, _raft, age)
	_effects.launch_cloud(_start - Vector3.UP * 0.21, age)
	_effects.trail(age / _path.seconds, _path)
	_effects.water(Vector3(_finish.x, 0, _finish.z), _clock - _land, _impact())
	_effects.landing(_path.trick, _pig.position, landed)
	if _parasol != null:
		_canopy(t)
	if _path.trick == Trick.BUBBLE:
		var nose := _pig.transform * Vector3(0.82, 0, 0.55)
		_bubbles.float_along(t, landed, _pig.position, nose, _path.position(Flight.POP), _screen)


func _canopy(t: float) -> void:
	_parasol.visible = _path.trick == Trick.PARASOL and t > 0.19 and t < 0.99
	if not _parasol.visible:
		return
	var release := smoothstep(0.78, 0.99, t)
	var amount := smoothstep(0.19, Flight.OPEN, t) * (1.0 - release)
	var lift := _screen * Vector3(-1.98, 1.08, 0) * release
	_parasol.position = _pig.transform * Vector3(-0.21, 0.548, -0.075) + lift
	_parasol.basis = _screen * Basis(Vector3.BACK, 0.22 * _path.swing(t) + 0.88 * release) * Basis(Vector3.RIGHT, 0.24)
	_parasol.scale = Vector3.ONE * maxf(0.002, 1.105 * smoothstep(0.19, 0.29, t) * (1.0 - release))
	_parasol.open_to(amount)


func _impact() -> float:
	return 0.54 if _path.trick == Trick.PARASOL else 1.0


func _cannon(age: float, dip: float) -> void:
	_gun.visible = age < 1.02
	if not _gun.visible:
		return
	var emerge := smoothstep(0.0, 0.29, _clock)
	var sink := smoothstep(0.48, 1.02, age)
	var kick := maxf(0, age)
	var recoil := sin(kick * 19) * exp(-7 * kick)
	_gun.scale = Vector3.ONE * maxf(0.002, emerge * (1.0 - sink))
	_gun.position.y = -0.42 * (1.0 - emerge) - 0.23 * sink + 0.082 * _beat(0.22, 0.36, 0.55) - 0.10 * dip - recoil * 0.25
	_barrel.rotation.z = BARREL_ANGLE - 0.09 * recoil + 0.065 * dip
	_barrel.position = Vector3.UP * 0.75 - _barrel.basis.y * (0.57 * recoil + 0.20 * dip)


func _float(t: float, landed: float) -> void:
	_raft.visible = t > 0.635
	if not _raft.visible:
		return
	var rise := smoothstep(0.635, 0.875, t)
	var swell := _bounce(landed)
	var drift := _drift(landed)
	var rock := sin(landed * 9.8) * exp(-landed * 2.9)
	_raft.position = Vector3(_finish.x + drift, 0.20 - 0.15 * swell, _finish.z)
	_raft.position.y += 0.041 * sin(landed * 5) + 0.075 * sin((1.0 - t) * 24) * rise
	_raft.rotation = Vector3(0.07 * rock, -0.23 - 0.15 * landed, -0.28 * rock + drift * 0.038)
	_raft.scale = Vector3.ONE * maxf(0.002, rise * (1.0 + 0.10 * swell))


func _pose(age: float, t: float, landed: float, dip: float) -> void:
	# Curl the feet during the turn, open on the way down and stop swimming
	# on contact. The leg and ear phase is continuous through every beat.
	var air := smoothstep(0.0, 0.13, t) * (1.0 - smoothstep(0.76, 1.0, t))
	var flip := _path.trick == Trick.FLIP
	var slow := _path.trick == Trick.PARASOL
	var bubble := _path.trick == Trick.BUBBLE
	var roll := _beat(IGNITION + 0.53, IGNITION + 1.09, IGNITION + 1.65) if flip else 0.0
	var brace := 0.28 * smoothstep(0.86, 1.0, t) + 0.72 * smoothstep(0.0, 0.09, landed)
	var joy := _beat(_land + 0.45, _land + 0.81, _land + 1.90)
	var salute := smoothstep(0.57, 0.83, landed) * (1.0 - smoothstep(1.61, 1.88, landed))
	if flip or bubble:
		salute = 0
	if bubble:
		joy = _beat(_land + 1.23, _land + 1.57, _land + 2.04)
	var sniff := _beat(0.37, 0.49, 0.59) + _beat(0.57, 0.69, 0.81)
	var speed: float = [14.1, 13.3, 7.6, 9.1][_path.trick]
	_pig.stride = age * speed + 0.7 * sin(t * TAU)
	_pig.paddle = air * (1.0 - 0.88 * roll) * (0.51 if slow or bubble else 1.0) + _hop(landed) * 0.68
	_pig.ears = 0.72 * sniff - 0.77 * dip - 0.94 * _beat(0.99, 1.26, 1.92)
	_pig.ears += 0.57 * air - 0.69 * roll - 0.78 * _bounce(landed) + 0.38 * sin(landed * 10.5) * salute
	_pig.blink = maxf(_beat(0.92, 1.025, 1.22), _beat(_land - 0.14, _land + 0.08, _land + 0.32))
	if bubble:
		var pop := IGNITION + _path.seconds * Flight.POP
		_pig.blink = maxf(_pig.blink, _beat(pop - 0.06, pop + 0.04, pop + 0.20))
	_pig.smile = maxf(_beat(1.90, 2.17 if not slow else 2.44, 2.82 if slow else 2.46), joy)
	_pig.tuck = maxf(0.68 * (1.0 - smoothstep(0.0, 0.11, t)), maxf(0.26 * roll, brace * (0.74 - 0.25 * joy)))
	_pig.tuck *= 1.0 - _hop(landed)
	_pig.wave = salute * (0.76 + 0.24 * sin((landed - 0.73) * 14.0))
	_pig.sniff = sniff - dip + 0.24 * sin(_clock * 8.2) + 0.28 * joy
	var breeze := smoothstep(1.64, 2.18, landed)
	_pig.ears -= 0.75 * breeze
	_pig.sniff += 0.35 * breeze
	_pig.apply_pose()
	_place_pig(t, landed, dip, roll, salute)


func _place_pig(t: float, landed: float, dip: float, roll: float, salute: float) -> void:
	var peek := smoothstep(0.18, 0.38, _clock)
	var bounce := _bounce(landed)
	var burst := _beat(IGNITION, IGNITION + 0.105, IGNITION + 0.35)
	var squish := dip * 0.19 - burst * 0.17 + 0.33 * bounce
	var size := (0.78 + 0.54 * smoothstep(0, 0.17, t) + 0.14 * sin(PI * t) - 0.16 * smoothstep(0.77, 1.0, t)) * peek
	if _path.trick == Trick.PARASOL:
		size *= 1.0 - 0.11 * sin(t * PI)
	_pig.visible = peek > 0.01
	if t <= 0.0:
		_pig.position = _gun.transform * (_barrel.position + _barrel.basis.y * (Props.MOUTH + 0.35 * peek - 0.20 * dip))
	elif t < 1.0:
		_pig.position = _path.position(t)
	else:
		_pig.position = _finish + Vector3(_drift(landed), -0.42 * bounce + 0.041 * sin(landed * 5.0) + 0.70 * _hop(landed) + 0.13 * salute, 0)
	# Roll about the view normal so the eyes remain visible all the way
	# around. Squash on impact has a compensating width to conserve volume.
	var angle := 0.45 + 0.13 * burst - 0.093 * dip - 0.93 * smoothstep(0.10, 0.88, t)
	angle += 0.48 * smoothstep(0.87, 1.0, t) + 0.21 * sin(landed * 10.0) * exp(-landed * 2.55)
	angle += 0.076 * sin((landed - 0.74) * 14.0) * salute
	if _path.trick == Trick.FLIP:
		angle -= TAU * smoothstep(0.245, 0.755, t)
		angle += _hop(landed) * 0.18
	elif _path.trick == Trick.PARASOL:
		angle = lerpf(angle, -0.24 * _path.swing(t), smoothstep(0.18, Flight.OPEN, t) * (1.0 - smoothstep(0.87, 1.0, t)))
	elif _path.trick == Trick.BUBBLE:
		angle += 0.38 * sin(3.0 * PI * t) * sin(t * PI)
	angle += 0.17 * smoothstep(1.73, 2.19, landed)
	var look := -0.12 - 0.21 * sin(t * PI) - 0.13 * roll - 0.42 * salute
	_pig.basis = _screen * Basis(Vector3.BACK, angle) * Basis(Vector3.RIGHT, 0.245 - 0.12 * sin(PI * t)) * Basis(Vector3.UP, look)
	var width := 1.0 / sqrt(1.0 - squish)
	_pig.scale = Vector3(width, 1.0 - squish, width) * maxf(0.002, size)


func _drift(age: float) -> float:
	# Catch some of the forward momentum, then paddle off-screen.
	var glide := maxf(0.0, (age - 1.70) / (FLOAT_TIME - 1.70))
	return 0.24 * (1.0 - exp(-age * 5.0)) + _exit_distance * glide * glide


func _hop(age: float) -> float:
	if _path.trick != Trick.FLIP:
		return 0.0
	var t := clampf((age - 0.14) / 0.72, 0.0, 1.0)
	return 4.0 * t * (1.0 - t)


func _bounce(age: float) -> float:
	var secondary := maxf(0.0, age - 0.86) if _path.trick == Trick.FLIP else 0.0
	return sin(age * 14.0) * exp(-3.75 * age) * _impact() + 0.58 * sin(secondary * 16) * exp(-5.0 * secondary)


func _beat(start: float, peak: float, end: float) -> float:
	return smoothstep(start, peak, _clock) * (1.0 - smoothstep(peak, end, _clock))
