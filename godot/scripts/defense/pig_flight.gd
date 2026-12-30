extends RefCounted
## One flight description shared by body motion and the wakes left behind it.
enum Trick { DASH, FLIP, PARASOL, BUBBLE }
const AIR_TIME := [2.16, 2.16, 2.93, 2.78]
const POP := 0.735
const OPEN := 0.37

var trick: Trick
var seconds: float
var _start: Vector3
var _finish: Vector3
var _arch: float
var _top: float


func plan(action: Trick, start: Vector3, finish: Vector3, top: float) -> void:
	trick = action
	seconds = AIR_TIME[trick]
	_start = start
	_finish = finish
	_top = top
	# Solve a constant-gravity parabola for two different endpoint heights.
	var reach := sqrt(top - start.y) + sqrt(top - finish.y)
	_arch = reach * reach


func position(t: float) -> Vector3:
	var pos := _start.lerp(_finish, t)
	if trick == Trick.PARASOL:
		# The rising arc loses speed when the canopy fills. Pendulum motion
		# tapers out just before reaching the lifebuoy.
		var fall := clampf((t - OPEN) / (1 - OPEN), 0, 1)
		var rise := minf(1.0, t / OPEN)
		pos.y = lerpf(_start.y, _top, rise * (2.0 - rise)) - (_top - _finish.y) * fall * fall * (2.0 - fall)
		pos.x = lerpf(_start.x, _finish.x, t + 0.108 * sin(PI * t)) + 0.42 * swing(t)
	elif trick == Trick.BUBBLE:
		# Float for a beat, then fall freely from the burst point. Horizontal
		# speed is continuous through the pop.
		pos.x = lerpf(_start.x, _finish.x, t + 0.052 * sin(TAU * t))
		var rise := minf(t / 0.44, 1.0)
		var drop := maxf((t - POP) / (1.0 - POP), 0.0)
		var sway := sin(3.0 * PI * t) * sin(PI * t) * (1.0 - smoothstep(0.59, POP, t))
		pos.y = lerpf(_start.y, _top, rise * (2.0 - rise)) + sway * 0.40 - (_top - _finish.y) * drop * drop
	else:
		pos.y += _arch * t * (1.0 - t)
	return pos


func swing(t: float) -> float:
	var u := clampf((t - 0.30) / 0.70, 0.0, 1.0)
	return sin(u * PI * 3) * sin(u * PI)
