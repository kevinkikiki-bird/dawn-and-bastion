extends RefCounted
## One continuous displacement in chart widths. Keep it independent of the
## window size so a rotation or a change in the safe area preserves the view.
const FRICTION := 6.5
const MAX_SPEED := 2.8
const STOP_DELAY := 85000

var fraction := 0.0
var velocity := 0.0
var _target := -1.0
var _sample_time := 0


func moving() -> bool:
	return _target >= 0.0 or velocity != 0.0


func stop() -> void:
	_target = -1.0
	velocity = 0.0
	_sample_time = Time.get_ticks_usec()


func jump(to: float) -> void:
	stop()
	fraction = clampf(to, 0.0, 1.0)


func glide(to: float) -> void:
	stop()
	_target = clampf(to, 0.0, 1.0)


func drag(by: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := clampf((now - _sample_time) * 0.000001, 1.0 / 144.0, 0.15)
	_sample_time = now
	var speed := clampf(by / dt, -MAX_SPEED, MAX_SPEED)
	# A direction reversal should immediately release the previous momentum.
	velocity = speed if velocity * speed <= 0 else lerpf(velocity, speed, 0.52)
	fraction = clampf(fraction + by, 0.0, 1.0)
	if fraction == 0.0 or fraction == 1.0:
		velocity = 0.0


func release() -> void:
	if Time.get_ticks_usec() - _sample_time > STOP_DELAY:
		velocity = 0.0


func advance(dt: float) -> void:
	if _target >= 0.0:
		fraction = lerpf(fraction, _target, 1.0 - exp(-16.0 * dt))
		if absf(fraction - _target) < 0.0004:
			jump(_target)
	elif velocity != 0.0:
		# Integrate exponential deceleration exactly even if frames are uneven.
		var decay := exp(-FRICTION * dt)
		fraction = clampf(fraction + velocity * (1.0 - decay) / FRICTION, 0.0, 1.0)
		velocity *= decay
		if fraction == 0.0 or fraction == 1.0 or absf(velocity) < 0.009:
			velocity = 0.0
