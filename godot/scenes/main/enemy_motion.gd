extends RefCounted
## Pure deterministic procedural locomotion math shared by campaign & practice enemies.
## Coordinate convention: foot origin at y = 0, forward = -Z, backward = +Z, up = +Y.
## Guarantees zero global RNG, C0 continuity across phase wrap, and zero road penetration.


## Ground-locked bipedal foot cycle for -Z forward motion.
## Returns Vector3(local_z_offset, y_lift_above_base, toe_pitch_x):
## - Stance half [0..PI): foot stays planted (y_lift = 0, flat sole) sweeping linearly -stride_z -> +stride_z.
## - Swing half [PI..TAU): foot lifts cleanly (y_lift >= 0) and arcs smoothly +stride_z -> -stride_z (-Z forward!).
static func eval_biped_foot(phase: float, blend: float, stride_z: float,
		lift_y: float, pitch_amp: float = 0.22) -> Vector3:
	if blend <= 0.0001:
		return Vector3.ZERO
	var p: float = fposmod(phase, TAU)
	var z_off: float
	var y_lift: float
	var toe_pitch: float
	if p < PI:
		var u: float = p / PI
		z_off = lerpf(-stride_z, stride_z, u)
		y_lift = 0.0
		toe_pitch = 0.0
	else:
		var u: float = (p - PI) / PI
		var s: float = u * u * (3.0 - 2.0 * u)
		var arc: float = sin(u * PI)
		z_off = lerpf(stride_z, -stride_z, s)
		y_lift = pow(maxf(0.0, arc), 0.85) * lift_y
		# Positive rotation.x lifts the front (-Z) toe upward; smoothly zero at lift-off & heel-strike.
		toe_pitch = arc * pitch_amp * (1.0 - 0.35 * u)
	return Vector3(z_off * blend, y_lift * blend, toe_pitch * blend)


## 4-beat C0-continuous squishy jelly slime hop cycle:
## anticipation squash -> spring launch -> parabolic arc -> impact squash & elastic rebound.
## Expects `BodyPivot` anchored at y = 0 so scaling and mid-air pitch never push the sole below y = 0.
static func eval_slime_hop(phase: float, idle_time: float, blend: float) -> Dictionary:
	var u: float = fposmod(phase, PI) / PI
	var hop_y: float = 0.0
	var hop_sy: float = 1.0
	var hop_pitch: float = 0.0

	if u < 0.16:
		# Beat 1a: Anticipation compression flat on the road (1.00 -> 0.74)
		var q: float = u / 0.16
		hop_sy = 1.0 - 0.26 * sin(q * PI * 0.5)
	elif u < 0.24:
		# Beat 1b: Elastic spring extension pushing off the road (0.74 -> 1.22)
		var q: float = (u - 0.16) / 0.08
		var se: float = q * q * (3.0 - 2.0 * q)
		hop_sy = lerpf(0.74, 1.22, se)
	elif u < 0.76:
		# Beat 2-3: Airborne parabolic arc (stretched launch -> plump apex -> pre-land stretch)
		var s: float = (u - 0.24) / 0.52
		var arc: float = 4.0 * s * (1.0 - s)
		hop_y = arc * 0.19
		hop_sy = lerpf(1.22, 1.02, sin(s * PI))
		hop_pitch = sin(s * PI) * lerpf(-0.17, 0.11, s)
	elif u < 0.86:
		# Beat 4a: Juicy landing impact squash flat on the road (1.22 -> 0.73)
		var r: float = (u - 0.76) / 0.10
		var si: float = r * r * (3.0 - 2.0 * r)
		hop_sy = lerpf(1.22, 0.73, si)
	else:
		# Beat 4b: Elastic jelly rebound back to neutral (0.73 -> 1.00)
		var r: float = (u - 0.86) / 0.14
		hop_sy = lerpf(0.73, 1.00, sin(r * PI * 0.5))

	var idle_sy: float = 1.0 + sin(idle_time * 3.4) * 0.045
	var sy: float = lerpf(idle_sy, hop_sy, blend)
	var sxz: float = 1.0 / sqrt(maxf(0.62, sy))
	var cur_y: float = hop_y * blend
	var air_k: float = clampf(cur_y / 0.19, 0.0, 1.0)
	return {
		"y": cur_y,
		"sy": sy,
		"sxz": sxz,
		"pitch": hop_pitch * blend,
		"shadow": sxz * lerpf(1.0, 0.76, air_k),
	}


## Asymmetric organic 2-segment bat flap: fast powerful downstroke + soft tucked-wrist upstroke + glide cadence.
static func eval_bat_wing(flight_phase: float) -> Dictionary:
	# Skew phase so downstroke is crisper/faster than recovery upstroke
	var q: float = flight_phase + 0.34 * sin(flight_phase)
	var cadence: float = 0.84 + 0.16 * sin(flight_phase * 0.31)
	var stroke: float = sin(q) * cadence
	# Outer wing wrist lags behind inner wing, feathering/tucking softly downward on recovery upstroke
	var outer_lag: float = sin(q - 0.88) * cadence
	var tuck_extra: float = maxf(0.0, -stroke) * 0.22
	# Body rises with slight lag after each power downstroke
	var lift: float = sin(flight_phase - 0.80) * 0.068 * cadence
	var pitch: float = cos(q) * 0.075 * cadence
	return {
		"inner_z": stroke * 0.54,
		"inner_y": -maxf(0.0, stroke) * 0.13 + maxf(0.0, -stroke) * 0.07,
		"outer_z": outer_lag * 0.34 + tuck_extra,
		"body_y": lift,
		"body_pitch": pitch,
		"shadow": 1.0 - lift * 1.4,
	}


## Ground-locked 8-leg crustacean scuttle for -Z forward motion.
## `side_sign`: -1.0 for left legs (-X), +1.0 for right legs (+X).
## Returns Vector2(rot_y, rot_z) where stance sweeps backward (+Z) on the road and swing lifts & sweeps forward (-Z).
static func eval_crab_leg(phase: float, blend: float, side_sign: float) -> Vector2:
	if blend <= 0.0001:
		return Vector2.ZERO
	var p: float = fposmod(phase, TAU)
	var sweep: float
	var lift: float
	if p < PI:
		# Stance: planted on road, pushing backward toward +Z
		var u: float = p / PI
		sweep = lerpf(0.32, -0.32, u)
		lift = 0.0
	else:
		# Swing: lifted cleanly off road, reaching forward toward -Z
		var u: float = (p - PI) / PI
		var s: float = u * u * (3.0 - 2.0 * u)
		sweep = lerpf(-0.32, 0.32, s)
		lift = pow(maxf(0.0, sin(u * PI)), 0.85) * 0.34
	# Right (+1): +rot_y swings +X toward -Z (forward); Left (-1): -rot_y swings -X toward -Z (forward).
	# Right (+1): +rot_z lifts +X upward; Left (-1): -rot_z lifts -X upward.
	return Vector2(side_sign * sweep * blend, side_sign * lift * blend)
