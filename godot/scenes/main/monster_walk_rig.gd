class_name MonsterWalkRig
extends Node3D
## Ground-locked procedural walk & smooth corner-turning animator for practice-arena units.
##
## Attached as a child (`Rig`) inside `UnitVisual` so `route_unit.gd` retains full
## authority over `UnitVisual.global_position` (including optical-seam depth shift)
## and `UnitVisual.rotation.y` without interference.

const Legs = preload("res://scenes/main/short_legs.gd")
const Motion = preload("res://scenes/main/enemy_motion.gd")
const MOTION_HOLD_SEC: float = 0.045

@export var stride_frequency: float = 10.8
@export var turn_smooth_speed: float = 13.5
@export var foot_stride_z: float = 0.145
@export var foot_lift_y: float = 0.068
@export var torso_bob_y: float = 0.042

var _left_foot: Node3D = null
var _right_foot: Node3D = null
var _torso_pivot: Node3D = null
var _head_pivot: Node3D = null
var _crest_orb: Node3D = null
var _fin_l: Node3D
var _fin_r: Node3D
var _legs: Legs

var _initialized_pose: bool = false
var _initialized_heading: bool = false
var _last_actor_pos: Vector3 = Vector3.ZERO
var _last_step_speed: float = 0.0
var _still_time: float = MOTION_HOLD_SEC
var _dt_since_move: float = 0.0
var _walk_phase: float = 0.0
var _idle_time: float = 0.0
var _smoothed_yaw: float = 0.0
var _smoothed_yaw_rate: float = 0.0
var _move_blend: float = 0.0
var _left_foot_base_y: float = 0.052
var _right_foot_base_y: float = 0.052
var _torso_base_y: float = 0.14
var _crest_base_y: float = 0.30


func bind_parts(left_foot: Node3D, right_foot: Node3D, torso_pivot: Node3D, head_pivot: Node3D, crest_orb: Node3D) -> void:
	_left_foot = left_foot
	_right_foot = right_foot
	_torso_pivot = torso_pivot
	_head_pivot = head_pivot
	_crest_orb = crest_orb
	if _left_foot != null:
		_left_foot_base_y = _safe_foot_base_y(_left_foot)
		_left_foot.position.y = _left_foot_base_y
	if _right_foot != null:
		_right_foot_base_y = _safe_foot_base_y(_right_foot)
		_right_foot.position.y = _right_foot_base_y
	if _torso_pivot != null:
		_torso_base_y = _torso_pivot.position.y
		_fin_l = _torso_pivot.get_node_or_null("FinL")
		_fin_r = _torso_pivot.get_node_or_null("FinR")
	if _left_foot and _right_foot and _torso_pivot:
		_legs = Legs.new(self, 0.044)
		_legs.follow(_torso_pivot, _left_foot, _right_foot)
	if _crest_orb != null:
		_crest_base_y = _crest_orb.position.y


static func _safe_foot_base_y(foot: Node3D) -> float:
	var base_y: float = foot.position.y
	if foot is MeshInstance3D:
		var mi: MeshInstance3D = foot as MeshInstance3D
		if mi.mesh != null:
			var half_h: float = mi.mesh.get_aabb().size.y * 0.5 * absf(foot.scale.y)
			base_y = maxf(base_y, half_h)
	return base_y


func _process(delta: float) -> void:
	var visual: Node3D = get_parent() as Node3D
	if visual == null:
		return
	var actor: Node3D = visual.get_parent() as Node3D
	if actor == null:
		return

	# Cap delta so pause/resume or focus return never injects a single-frame leg whip.
	var eff_dt: float = minf(maxf(delta, 0.0), 0.05)
	_idle_time += eff_dt

	var actor_pos: Vector3 = actor.global_position
	var target_yaw: float = visual.rotation.y
	if not _initialized_pose:
		_initialized_pose = true
		_last_actor_pos = actor_pos
		_smoothed_yaw = target_yaw
		_still_time = MOTION_HOLD_SEC
		_dt_since_move = 0.0
		rotation.y = 0.0
		return

	var disp: Vector3 = actor_pos - _last_actor_pos
	_last_actor_pos = actor_pos
	var raw_dist: float = Vector2(disp.x, disp.z).length()
	var in_portal: bool = visual.scale.x < 0.85
	_dt_since_move = minf(_dt_since_move + eff_dt, 0.25)

	# Hold walk weight & speed across brief 120/144Hz render gaps between 60Hz physics steps;
	# carry steady stride across optical-seam level swaps and freeze cleanly inside portals.
	var step_dist: float = 0.0
	if in_portal:
		_still_time = MOTION_HOLD_SEC
		_dt_since_move = 0.0
		if raw_dist > 0.65:
			_smoothed_yaw = target_yaw
			_smoothed_yaw_rate = 0.0
	elif raw_dist > 0.65:
		step_dist = _last_step_speed * minf(_dt_since_move, 0.05)
		_still_time = 0.0
		_dt_since_move = 0.0
	elif raw_dist > 0.0004:
		step_dist = raw_dist
		var sample_dt: float = maxf(_dt_since_move, 0.004)
		var inst_speed: float = clampf(step_dist / sample_dt, 0.0, 5.5)
		_last_step_speed = lerpf(_last_step_speed, inst_speed, 1.0 - exp(-12.0 * sample_dt))
		_still_time = 0.0
		_dt_since_move = 0.0
	else:
		_still_time += eff_dt
		if _still_time > MOTION_HOLD_SEC:
			_last_step_speed = move_toward(_last_step_speed, 0.0, eff_dt * 4.0)

	var has_real_move: bool = step_dist > 0.0004 and not in_portal
	var is_moving: bool = (has_real_move or _still_time < MOTION_HOLD_SEC) and not in_portal
	_move_blend = move_toward(_move_blend, 1.0 if is_moving else 0.0, eff_dt * 10.0)

	# Snap cleanly to the initial movement direction on first step so spawn never spins,
	# then smoothly ease corners with frame-rate-independent turn banking.
	if not _initialized_heading and has_real_move:
		_initialized_heading = true
		_smoothed_yaw = target_yaw
		_smoothed_yaw_rate = 0.0

	var prev_yaw: float = _smoothed_yaw
	var turn_k: float = 1.0 - exp(-turn_smooth_speed * eff_dt)
	_smoothed_yaw = lerp_angle(_smoothed_yaw, target_yaw, turn_k)
	rotation.y = wrapf(_smoothed_yaw - target_yaw, -PI, PI)

	var raw_yaw_rate: float = clampf(wrapf(_smoothed_yaw - prev_yaw, -PI, PI) / maxf(eff_dt, 0.005), -8.0, 8.0)
	_smoothed_yaw_rate = lerpf(_smoothed_yaw_rate, raw_yaw_rate, 1.0 - exp(-14.0 * eff_dt))
	var heading_error: float = wrapf(target_yaw - _smoothed_yaw, -PI, PI)

	if has_real_move:
		_walk_phase = fposmod(_walk_phase + minf(step_dist, 0.32) * stride_frequency, TAU)

	# True -Z ground-locked stance + forward swing arc (zero moonwalking, zero road penetration!)
	var lf: Vector3 = Motion.eval_biped_foot(_walk_phase, _move_blend, foot_stride_z, foot_lift_y, 0.24)
	var rf: Vector3 = Motion.eval_biped_foot(_walk_phase + PI, _move_blend, foot_stride_z, foot_lift_y, 0.24)

	if _left_foot != null:
		_left_foot.position.z = lf.x
		_left_foot.position.y = _left_foot_base_y + lf.y
		_left_foot.rotation.x = lf.z
	if _right_foot != null:
		_right_foot.position.z = rf.x
		_right_foot.position.y = _right_foot_base_y + rf.y
		_right_foot.rotation.x = rf.z

	if _torso_pivot != null:
		# Double-frequency contact bob: lowest on heel-strike (0 / PI), highest at mid-stance pass
		var pass_lift: float = absf(sin(_walk_phase)) * torso_bob_y * _move_blend
		var idle_breathe: float = sin(_idle_time * 3.4) * 0.011 * (1.0 - _move_blend)
		_torso_pivot.position.y = _torso_base_y + pass_lift + idle_breathe
		_torso_pivot.rotation.x = -0.10 * _move_blend + cos(_walk_phase * 2.0) * 0.025 * _move_blend
		var sway_roll: float = cos(_walk_phase) * 0.060 * _move_blend
		var bank_roll: float = clampf(-_smoothed_yaw_rate * 0.042, -0.20, 0.20)
		_torso_pivot.rotation.z = sway_roll + bank_roll
		# Subtle shoulder counter-twist opposing the leading foot
		_torso_pivot.rotation.y = -(lf.x / maxf(foot_stride_z, 0.01)) * 0.085 * _move_blend

	if _legs:
		_legs.follow(_torso_pivot, _left_foot, _right_foot)
	if _fin_l and _fin_r:
		var swing := lf.x / maxf(foot_stride_z, 0.01) * 0.52
		_fin_l.rotation.x = swing
		_fin_r.rotation.x = -swing

	if _head_pivot != null:
		# Look eagerly into upcoming corners with subtle counter-pitch stabilization
		_head_pivot.rotation.y = clampf(heading_error * 0.55, -0.48, 0.48)
		_head_pivot.rotation.x = 0.06 * _move_blend - cos(_walk_phase * 2.0) * 0.02 * _move_blend

	if _crest_orb != null:
		_crest_orb.position.y = _crest_base_y + sin(_idle_time * 5.0 + _walk_phase * 0.5) * 0.020
		_crest_orb.rotation.z = 0.19 * sin(_idle_time * 3.2) + 0.14 * heading_error
