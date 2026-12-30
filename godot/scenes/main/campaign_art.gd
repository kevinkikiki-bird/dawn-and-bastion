class_name CampaignArt
extends Node3D
## Stage 1 Regular Campaign ("晨风浅滩" / Morning Breeze Shoal) diorama art & factories.
##
## Public API consumed by `res://scripts/defense/`:
## - `build(lane: Array[Vector3], pads: Array[Vector3]) -> void`: builds the lush octagonal
##   meadow island, yellow-white stone walkway, spawn gate, elevated Star Core sanctuary,
##   stylized turquoise sea, 9 golden-plus empty build pads (radius <= 0.42, top y = 0),
##   and warm day / glowing lantern night lighting.
## - `set_night(night: bool) -> void`: toggles warm coastal morning vs moonlit night + lanterns.
## - `make_building(kind: StringName, level: int) -> Node3D`: detached `&"farm"` / `&"arrow"` (Lv.1-3),
##   foot origin y = 0, radius <= 0.45, arrow tower emitter at y = 1.0.
## - `make_enemy(kind: StringName) -> Node3D`: detached `&"slime"`, `&"goblin"`, `&"golem"`,
##   foot origin y = 0, facing -Z, with procedural stride/bounce and smooth turning.

const OceanShader: Shader = preload("res://scenes/main/stylized_ocean.gdshader")
const OceanSdfHelper = preload("res://scenes/main/ocean_sdf.gd")
const MineBuilders = preload("res://scenes/main/campaign_mine_builders.gd")
const ExpeditionBuilders = preload("res://scenes/main/campaign_expedition_builders.gd")
const MirageBuilders = preload("res://scenes/main/campaign_mirage_builders.gd")
const ExpansionEnemies = preload("res://scenes/main/campaign_expansion_enemies.gd")
const VfxBuilders = preload("res://scenes/main/campaign_vfx_builders.gd")
const Legs = preload("res://scenes/main/short_legs.gd")
const Gale = preload("res://scenes/main/gale_tower.gd")
const StoneGuard = preload("res://scenes/main/stone_guard.gd")
const EnemyMotion = preload("res://scenes/main/enemy_motion.gd")
const NIGHT_TRANSITION_SEC: float = 0.48


var _templates: Dictionary = {}


class EnemyWalkAnimator extends Node3D:
	## Ground-locked procedural walk, hop, scuttle, flight & smooth corner-turn animator.
	## Tracks parent's world movement & facing without ever mutating the parent's transform.
	# Export node references so PackedScene resolves them against *each*
	# new skeleton, including the arrays of crab legs. Only art is shared.
	@export var style: StringName = &"goblin"
	var _legs: Legs
	@export var left_foot: Node3D = null
	@export var right_foot: Node3D = null
	@export var left_arm: Node3D = null
	@export var right_arm: Node3D = null
	@export var body_pivot: Node3D = null
	@export var head_pivot: Node3D = null
	@export var crab_legs_a: Array[Node3D] = []
	@export var crab_legs_b: Array[Node3D] = []
	@export var shadow_disc: Node3D = null
	@export var tail_tip: Node3D = null
	@export var cape_pivot: Node3D = null
	@export var halo_node: Node3D = null
	@export var pincer_lower_l: Node3D = null
	@export var pincer_lower_r: Node3D = null

	const MOTION_HOLD_SEC: float = 0.045

	var _initialized: bool = false
	var _initialized_yaw: bool = false
	var _last_pos: Vector3 = Vector3.ZERO
	var _last_speed: float = 0.0
	var _still_time: float = MOTION_HOLD_SEC
	var _dt_since_move: float = 0.0
	var _smoothed_yaw: float = 0.0
	var _smoothed_yaw_rate: float = 0.0
	var _phase: float = 0.0
	var _flight_phase: float = 0.0
	var _idle_time: float = 0.0
	var _move_blend: float = 0.0
	var _body_base_y: float = 0.0
	var _left_foot_base_y: float = 0.055
	var _right_foot_base_y: float = 0.055
	var _shadow_base_scale: Vector3 = Vector3.ONE
	var _cape_base_rot_x: float = 0.0
	var _pincer_l_base_x: float = 0.0
	var _pincer_r_base_x: float = 0.0

	func _ready() -> void:
		if style in [&"goblin", &"golem", &"boss"] and left_foot and right_foot and body_pivot:
			_legs = Legs.new(self, 0.043 if style == &"goblin" else 0.062)
			_legs.follow(body_pivot, left_foot, right_foot)
		if body_pivot != null:
			_body_base_y = body_pivot.position.y
		if left_foot != null:
			_left_foot_base_y = _safe_foot_base_y(left_foot)
			if style == &"goblin" or style == &"golem" or style == &"boss":
				left_foot.position.y = _left_foot_base_y
		if right_foot != null:
			_right_foot_base_y = _safe_foot_base_y(right_foot)
			if style == &"goblin" or style == &"golem" or style == &"boss":
				right_foot.position.y = _right_foot_base_y
		if shadow_disc != null:
			_shadow_base_scale = shadow_disc.scale
		if cape_pivot != null:
			_cape_base_rot_x = cape_pivot.rotation.x
		if pincer_lower_l != null:
			_pincer_l_base_x = pincer_lower_l.rotation.x
		if pincer_lower_r != null:
			_pincer_r_base_x = pincer_lower_r.rotation.x

	static func _safe_foot_base_y(foot: Node3D) -> float:
		var base_y: float = foot.position.y
		if foot is MeshInstance3D:
			var mi: MeshInstance3D = foot as MeshInstance3D
			if mi.mesh != null:
				var half_h: float = mi.mesh.get_aabb().size.y * 0.5 * absf(foot.scale.y)
				base_y = maxf(base_y, half_h)
		return base_y

	func _process(delta: float) -> void:
		var host: Node3D = get_parent() as Node3D
		if host == null:
			return
		# Cap delta so pause/resume never triggers a single-frame leg whip or jump.
		var eff_dt: float = minf(maxf(delta, 0.0), 0.05)
		_idle_time += eff_dt

		# Track logical actor position so optical-seam depth offsets on UnitVisual never inject fake jumps.
		var actor: Node3D = host.get_parent() as Node3D
		var track_node: Node3D = actor if actor != null else host
		var cur_pos: Vector3 = track_node.global_position
		var target_yaw: float = host.global_rotation.y

		if not _initialized:
			_initialized = true
			_last_pos = cur_pos
			_smoothed_yaw = target_yaw
			_still_time = MOTION_HOLD_SEC
			_dt_since_move = 0.0
			rotation.y = 0.0
			return

		var raw_dist: float = Vector2(cur_pos.x - _last_pos.x, cur_pos.z - _last_pos.z).length()
		_last_pos = cur_pos
		var in_portal: bool = host.scale.x < 0.85
		_dt_since_move = minf(_dt_since_move + eff_dt, 0.25)

		# Hold walk weight & speed across brief 120/144Hz render gaps between 60Hz physics steps,
		# while only advancing phase on actual displacement (or carried optical-seam jump).
		var step_dist: float = 0.0
		if in_portal:
			_still_time = MOTION_HOLD_SEC
			_dt_since_move = 0.0
			if raw_dist > 0.65:
				_smoothed_yaw = target_yaw
				_smoothed_yaw_rate = 0.0
		elif raw_dist > 0.65:
			step_dist = _last_speed * minf(_dt_since_move, 0.05)
			_still_time = 0.0
			_dt_since_move = 0.0
		elif raw_dist > 0.0004:
			step_dist = raw_dist
			var sample_dt: float = maxf(_dt_since_move, 0.004)
			var inst_speed: float = clampf(step_dist / sample_dt, 0.0, 5.5)
			_last_speed = lerpf(_last_speed, inst_speed, 1.0 - exp(-12.0 * sample_dt))
			_still_time = 0.0
			_dt_since_move = 0.0
		else:
			_still_time += eff_dt
			if _still_time > MOTION_HOLD_SEC:
				_last_speed = move_toward(_last_speed, 0.0, eff_dt * 4.0)

		var has_real_move: bool = step_dist > 0.0004 and not in_portal
		var is_moving: bool = (has_real_move or _still_time < MOTION_HOLD_SEC) and not in_portal
		_move_blend = move_toward(_move_blend, 1.0 if is_moving else 0.0, eff_dt * 10.0)

		if not _initialized_yaw and has_real_move:
			_initialized_yaw = true
			_smoothed_yaw = target_yaw
			_smoothed_yaw_rate = 0.0

		var prev_yaw: float = _smoothed_yaw
		var turn_speed: float = 9.0 if (style == &"golem" or style == &"crab" or style == &"boss") else 14.0
		_smoothed_yaw = lerp_angle(_smoothed_yaw, target_yaw, 1.0 - exp(-turn_speed * eff_dt))
		rotation.y = wrapf(_smoothed_yaw - target_yaw, -PI, PI)

		var raw_yaw_rate: float = clampf(wrapf(_smoothed_yaw - prev_yaw, -PI, PI) / maxf(eff_dt, 0.005), -8.0, 8.0)
		_smoothed_yaw_rate = lerpf(_smoothed_yaw_rate, raw_yaw_rate, 1.0 - exp(-13.0 * eff_dt))
		var heading_err: float = wrapf(target_yaw - _smoothed_yaw, -PI, PI)

		var clamped_step: float = minf(step_dist, 0.32)
		var freq: float = 10.8
		if style == &"slime":
			freq = 5.6
		elif style == &"golem":
			freq = 9.0
		elif style == &"boss":
			freq = 8.1
		elif style == &"crab":
			freq = 12.5
		if has_real_move:
			_phase = fposmod(_phase + clamped_step * freq, TAU)

		if style == &"slime":
			_animate_slime(_smoothed_yaw_rate)
		elif style == &"bat":
			var bat_step: float = clamped_step if has_real_move else 0.0
			_flight_phase = fposmod(_flight_phase + eff_dt * (4.8 if in_portal else 8.2) + bat_step * 3.2, TAU * 64.0)
			_animate_bat(_smoothed_yaw_rate)
		elif style == &"ray":
			var ray_step: float = clamped_step if has_real_move else 0.0
			_flight_phase = fposmod(_flight_phase + eff_dt * (2.2 if in_portal else 3.6) + ray_step * 1.6, TAU * 64.0)
			_animate_ray(_smoothed_yaw_rate)
		elif style == &"crab":
			_animate_crab(_smoothed_yaw_rate)
		elif style == &"boss":
			_animate_biped(_smoothed_yaw_rate, heading_err, 0.195, 0.064, 0.030, 0.055, 0.28, 0.14)
		elif style == &"golem":
			_animate_biped(_smoothed_yaw_rate, heading_err, 0.175, 0.058, 0.032, 0.060, 0.30, 0.14)
		else:
			_animate_biped(_smoothed_yaw_rate, heading_err, 0.145, 0.076, 0.044, 0.115, 0.50, 0.24)

	func _set_shadow_scale(factor: float) -> void:
		if shadow_disc != null:
			var s: float = clampf(factor, 0.68, 1.24)
			shadow_disc.scale = Vector3(_shadow_base_scale.x * s, _shadow_base_scale.y, _shadow_base_scale.z * s)

	func _animate_bat(yaw_rate: float) -> void:
		var w: Dictionary = EnemyMotion.eval_bat_wing(_flight_phase)
		var inner_z: float = float(w["inner_z"])
		var inner_y: float = float(w["inner_y"])
		var outer_z: float = float(w["outer_z"])
		if left_arm != null:
			left_arm.rotation.z = inner_z
			left_arm.rotation.y = inner_y
		if right_arm != null:
			right_arm.rotation.z = -inner_z
			right_arm.rotation.y = -inner_y
		if left_foot != null:
			left_foot.rotation.z = outer_z
		if right_foot != null:
			right_foot.rotation.z = -outer_z
		if body_pivot != null:
			body_pivot.position.y = _body_base_y + float(w["body_y"])
			body_pivot.rotation.x = -0.14 * _move_blend + float(w["body_pitch"])
			body_pivot.rotation.z = clampf(-yaw_rate * 0.065, -0.28, 0.28)
		_set_shadow_scale(float(w["shadow"]))

	func _animate_ray(yaw_rate: float) -> void:
		var t: float = _flight_phase
		var inner_flap: float = sin(t)
		var outer_wave: float = sin(t - 1.05)
		var inner_pitch: float = cos(t) * 0.085
		var outer_pitch: float = cos(t - 0.85) * 0.165
		if left_arm != null:
			left_arm.rotation.z = inner_flap * 0.34
			left_arm.rotation.x = inner_pitch
		if right_arm != null:
			right_arm.rotation.z = -inner_flap * 0.34
			right_arm.rotation.x = inner_pitch
		if left_foot != null:
			left_foot.rotation.z = outer_wave * 0.42
			left_foot.rotation.x = outer_pitch
		if right_foot != null:
			right_foot.rotation.z = -outer_wave * 0.42
			right_foot.rotation.x = outer_pitch
		var lift: float = sin(t - 0.55) * 0.060
		if body_pivot != null:
			body_pivot.position.y = _body_base_y + lift
			body_pivot.rotation.x = -0.09 * _move_blend + cos(t - 0.25) * 0.048
			body_pivot.rotation.z = clampf(-yaw_rate * 0.085, -0.34, 0.34)
		if head_pivot != null:
			head_pivot.rotation.y = sin(t * 0.85 - 0.50) * 0.17 + clampf(yaw_rate * 0.085, -0.32, 0.32)
			head_pivot.rotation.x = cos(t - 0.70) * 0.095
		if tail_tip != null:
			tail_tip.rotation.y = sin(t * 0.85 - 1.65) * 0.28 + clampf(yaw_rate * 0.14, -0.46, 0.46)
			tail_tip.rotation.x = cos(t - 1.60) * 0.15
		_set_shadow_scale(1.0 - lift * 1.35)

	func _animate_crab(yaw_rate: float) -> void:
		var idle_sway: float = sin(_idle_time * 3.0) * 0.036 * (1.0 - _move_blend)
		for leg: Node3D in crab_legs_a:
			if leg == null:
				continue
			var sgn: float = -1.0 if leg.position.x < 0.0 else 1.0
			var v: Vector2 = EnemyMotion.eval_crab_leg(_phase, _move_blend, sgn)
			leg.rotation.y = v.x
			leg.rotation.z = v.y
		for leg: Node3D in crab_legs_b:
			if leg == null:
				continue
			var sgn: float = -1.0 if leg.position.x < 0.0 else 1.0
			var v: Vector2 = EnemyMotion.eval_crab_leg(_phase + PI, _move_blend, sgn)
			leg.rotation.y = v.x
			leg.rotation.z = v.y
		if body_pivot != null:
			body_pivot.position.y = _body_base_y + absf(sin(_phase)) * 0.024 * _move_blend
			body_pivot.position.x = sin(_phase) * 0.026 * _move_blend
			body_pivot.rotation.z = cos(_phase) * 0.068 * _move_blend + idle_sway + clampf(-yaw_rate * 0.035, -0.16, 0.16)
			body_pivot.rotation.x = -0.055 * _move_blend
		var guard_l: float = sin(_phase + 0.35) * 0.16 * _move_blend + sin(_idle_time * 2.6) * 0.06
		var guard_r: float = sin(_phase + 0.35 + PI * 0.7) * 0.16 * _move_blend + sin(_idle_time * 2.6 + 1.2) * 0.06
		if left_arm != null:
			left_arm.rotation.y = guard_l
			left_arm.rotation.x = -0.06 - absf(sin(_phase)) * 0.11 * _move_blend
		if right_arm != null:
			right_arm.rotation.y = -guard_r
			right_arm.rotation.x = -0.06 - absf(cos(_phase)) * 0.11 * _move_blend
		# Crisp alternating lower-pincer snapping
		if pincer_lower_l != null:
			var snap_l: float = pow(maxf(0.0, sin(_phase + 0.6)), 2.0) * 0.30 * _move_blend + maxf(0.0, sin(_idle_time * 3.1)) * 0.10
			pincer_lower_l.rotation.x = _pincer_l_base_x - snap_l
		if pincer_lower_r != null:
			var snap_r: float = pow(maxf(0.0, sin(_phase + PI + 0.6)), 2.0) * 0.30 * _move_blend + maxf(0.0, sin(_idle_time * 3.1 + 1.5)) * 0.10
			pincer_lower_r.rotation.x = _pincer_r_base_x - snap_r

	func _animate_slime(yaw_rate: float) -> void:
		if body_pivot == null:
			return
		var h: Dictionary = EnemyMotion.eval_slime_hop(_phase, _idle_time, _move_blend)
		var hop_y: float = float(h["y"])
		body_pivot.position.y = _body_base_y + hop_y
		var sxz: float = float(h["sxz"])
		body_pivot.scale = Vector3(sxz, float(h["sy"]), sxz)
		body_pivot.rotation.x = float(h["pitch"])
		# Bank smoothly during mid-air hop while keeping sole flush on road when grounded
		var air_bank_k: float = clampf(hop_y / 0.10, 0.0, 1.0)
		body_pivot.rotation.z = clampf(-yaw_rate * 0.048, -0.22, 0.22) * air_bank_k
		_set_shadow_scale(float(h["shadow"]))

	func _animate_biped(yaw_rate: float, heading_err: float, stride_z: float,
			lift_y: float, bob_y: float, lean_x: float, arm_swing: float, pitch_amp: float) -> void:
		var lf: Vector3 = EnemyMotion.eval_biped_foot(_phase, _move_blend, stride_z, lift_y, pitch_amp)
		var rf: Vector3 = EnemyMotion.eval_biped_foot(_phase + PI, _move_blend, stride_z, lift_y, pitch_amp)

		if left_foot != null:
			left_foot.position.z = lf.x
			left_foot.position.y = _left_foot_base_y + lf.y
			left_foot.rotation.x = lf.z
		if right_foot != null:
			right_foot.position.z = rf.x
			right_foot.position.y = _right_foot_base_y + rf.y
			right_foot.rotation.x = rf.z

		var stride_norm: float = clampf(lf.x / maxf(stride_z, 0.01), -1.0, 1.0)
		var is_heavy: bool = (style == &"golem" or style == &"boss")
		if left_arm != null:
			# Contralateral swing: when left foot leads (-Z, stride_norm < 0), left arm swings back (< 0)
			left_arm.rotation.x = stride_norm * arm_swing
		if right_arm != null:
			if style == &"boss":
				# Commanding scepter march poise: held raised forward with dignified cadence
				right_arm.rotation.x = 0.18 * _move_blend - stride_norm * (arm_swing * 0.48)
			elif style == &"goblin":
				# Spear / pickaxe held ready forward without dipping tip into road
				right_arm.rotation.x = 0.14 * _move_blend - stride_norm * (arm_swing * 0.62)
			else:
				right_arm.rotation.x = -stride_norm * arm_swing

		if body_pivot != null:
			var pass_lift: float = absf(sin(_phase)) * bob_y * _move_blend
			var stomp_dip: float = -pow(maxf(0.0, cos(_phase * 2.0)), 3.0) * (0.018 if is_heavy else 0.008) * _move_blend
			var idle_b: float = sin(_idle_time * (2.5 if is_heavy else 3.2)) * 0.010 * (1.0 - _move_blend)
			body_pivot.position.y = _body_base_y + pass_lift + stomp_dip + idle_b
			body_pivot.rotation.x = -lean_x * _move_blend + cos(_phase * 2.0) * (0.028 if is_heavy else 0.020) * _move_blend
			var sway: float = cos(_phase) * (0.052 if is_heavy else 0.068) * _move_blend
			body_pivot.rotation.z = sway + clampf(-yaw_rate * 0.04, -0.20, 0.20)
			body_pivot.rotation.y = -stride_norm * (0.095 if is_heavy else 0.075) * _move_blend

		if _legs:
			_legs.follow(body_pivot, left_foot, right_foot)
		if head_pivot != null:
			head_pivot.rotation.y = clampf(heading_err * 0.50, -0.45, 0.45)
			head_pivot.rotation.x = (0.04 if is_heavy else 0.06) * _move_blend - cos(_phase * 2.0) * 0.018 * _move_blend

		if cape_pivot != null:
			# Negative X rotation lifts a hanging cape backward (+Z) clear of the torso
			var billow: float = 0.14 * _move_blend + sin(_phase * 2.0 - 0.6) * 0.07 * _move_blend + sin(_idle_time * 2.8) * 0.032
			cape_pivot.rotation.x = _cape_base_rot_x - billow
			cape_pivot.rotation.z = clampf(yaw_rate * 0.055, -0.22, 0.22)
		if halo_node != null:
			var hp: float = 1.0 + sin(_idle_time * 4.0) * 0.048
			halo_node.scale = Vector3(hp, hp, 0.35)
			halo_node.rotation.z = sin(_idle_time * 2.0) * 0.06


class SpinnerDecor extends Node3D:
	## Lightweight idle rotation for Lv.2 windmill blades or Lv.3 solar dial.
	var axis: Vector3 = Vector3.UP
	var speed: float = 1.4

	func _process(delta: float) -> void:
		rotate(axis, delta * speed)


var _built_root: Node3D = null
var _world_env: WorldEnvironment = null
var _sky_mat: ProceduralSkyMaterial = null
var _sun_light: DirectionalLight3D = null
var _fill_light: DirectionalLight3D = null
var _water_mat: ShaderMaterial = null
var _is_night: bool = false
var _is_mine_stage: bool = false
var _night_target: float = 0.0
var _night_blend: float = 0.0

# Animated landmarks & night-reactive lights
var _core_crystal: Node3D = null
var _core_ring_outer: Node3D = null
var _core_ring_inner: Node3D = null
var _core_beam: Node3D = null
var _core_base_y: float = 0.96
var _portal_veil: Node3D = null
var _portal_veils: Array[Node3D] = []
var _night_lights: Array[OmniLight3D] = []
var _night_light_energies: Array[float] = []
var _farm_cells: Array[Vector3] = []
var _prop_blockers: Array[Vector3] = []
var _relay_beacons: Array[Dictionary] = []
var _relay_order: Array = []
var _relay_lit: int = 0
var _gate_entries: Array[Dictionary] = []
var _gate_eye_initialized: bool = false
var _last_gate_eye: Vector3 = Vector3.ZERO
var _lantern_glow_mat: StandardMaterial3D = null
var _elapsed: float = 0.0

# Shared matte architectural, foliage, building & enemy materials
var _materials_ready: bool = false
var _mat_grass_a: StandardMaterial3D = null
var _mat_grass_b: StandardMaterial3D = null
var _mat_grass_c: StandardMaterial3D = null
var _mat_grass_rim: StandardMaterial3D = null
var _mat_cliff_sand: StandardMaterial3D = null
var _mat_beach_sand: StandardMaterial3D = null
var _mat_cliff_rock: StandardMaterial3D = null
var _mat_road_bed: StandardMaterial3D = null
var _mat_grout: StandardMaterial3D = null
var _mat_slab_a: StandardMaterial3D = null
var _mat_slab_b: StandardMaterial3D = null
var _mat_slab_c: StandardMaterial3D = null
var _mat_curb: StandardMaterial3D = null
var _mat_pad_stone: StandardMaterial3D = null
var _mat_pad_dish: StandardMaterial3D = null
var _mat_gold: StandardMaterial3D = null
var _mat_gold_soft: StandardMaterial3D = null
var _mat_timber: StandardMaterial3D = null
var _mat_timber_dark: StandardMaterial3D = null
var _mat_stone_light: StandardMaterial3D = null
var _mat_stone_mid: StandardMaterial3D = null
var _mat_terracotta: StandardMaterial3D = null
var _mat_foliage_a: StandardMaterial3D = null
var _mat_foliage_b: StandardMaterial3D = null
var _mat_foliage_c: StandardMaterial3D = null
var _mat_flower_cream: StandardMaterial3D = null
var _mat_flower_coral: StandardMaterial3D = null
var _mat_pebble_a: StandardMaterial3D = null
var _mat_pebble_b: StandardMaterial3D = null
var _mat_soil: StandardMaterial3D = null
var _mat_wheat: StandardMaterial3D = null
var _mat_sunflower: StandardMaterial3D = null
var _mat_core_crystal: StandardMaterial3D = null
var _mat_core_beam: StandardMaterial3D = null
var _mat_tower_crystal: StandardMaterial3D = null
var _mat_portal_veil: StandardMaterial3D = null
var _mat_shadow_disc: StandardMaterial3D = null


func _ready() -> void:
	_ensure_materials()


func _process(delta: float) -> void:
	_elapsed += delta
	if _core_crystal != null:
		_core_crystal.rotate_y(delta * 0.72)
		_core_crystal.position.y = _core_base_y + sin(_elapsed * 2.2) * 0.05
	if _core_ring_outer != null:
		_core_ring_outer.rotate_y(delta * 0.55)
		_core_ring_outer.rotate_x(delta * 0.22)
	if _core_ring_inner != null:
		_core_ring_inner.rotate_y(-delta * 0.85)
		_core_ring_inner.rotate_z(delta * 0.34)
	if _core_beam != null:
		var beam_pulse: float = 0.88 + sin(_elapsed * 4.2) * 0.14
		_core_beam.scale = Vector3(beam_pulse, 1.0, beam_pulse)
	if _gate_entries.is_empty():
		if _portal_veil != null:
			var pulse: float = 0.94 + sin(_elapsed * 2.7) * 0.06
			_portal_veil.scale = Vector3(1.0, pulse, pulse)
		for i: int in range(_portal_veils.size()):
			var pv: Node3D = _portal_veils[i]
			if pv != null and is_instance_valid(pv):
				var p_val: float = 0.94 + sin(_elapsed * 2.7 + float(i) * 1.4) * 0.06
				pv.scale = Vector3(1.0, p_val, p_val)
	else:
		_update_gate_arches(delta)

	if not is_equal_approx(_night_blend, _night_target):
		_night_blend = move_toward(_night_blend, _night_target, delta / NIGHT_TRANSITION_SEC)
		var smooth_t: float = _night_blend * _night_blend * (3.0 - 2.0 * _night_blend)
		_apply_night_blend(smooth_t)

	if not _relay_beacons.is_empty():
		_update_relay_beacons(delta)


## Builds the complete Morning Breeze Shoal island diorama around the provided `lane` and `pads`.
## Road surface and all empty build pad tops sit flush at y = 0.0.
func build(lane: Array[Vector3], pads: Array[Vector3]) -> void:
	_ensure_materials()
	if _built_root != null and is_instance_valid(_built_root):
		remove_child(_built_root)
		_built_root.queue_free()

	_is_mine_stage = false
	_night_lights.clear()
	_night_light_energies.clear()
	_core_crystal = null
	_core_ring_outer = null
	_core_ring_inner = null
	_core_beam = null
	_portal_veil = null
	_portal_veils.clear()
	_farm_cells.clear()
	_prop_blockers.clear()
	_relay_beacons.clear()
	_gate_entries.clear()
	_gate_eye_initialized = false

	_built_root = Node3D.new()
	_built_root.name = "MorningBreezeShoal"
	add_child(_built_root)

	var road_cells: Array[Vector2i] = _rasterize_lane_cells(lane)
	var road_set: Dictionary = {}
	for c: Vector2i in road_cells:
		road_set[c] = true

	var pad_set: Dictionary = {}
	for p: Vector3 in pads:
		pad_set[Vector2i(roundi(p.x), roundi(p.z))] = true

	var land_set: Dictionary = _compute_island_cells(road_cells, pads)

	_build_environment_and_lights()
	_build_sea_surface(land_set)
	_build_island_terrain(land_set, road_set)
	_build_stone_road(road_cells, road_set)
	_build_empty_pads(pads)
	_build_spawn_and_core_landmarks(lane)
	_build_roadside_lanterns(lane, road_set, pad_set)
	_build_meadow_flora_and_shore_props(land_set, road_set, pad_set)
	_compute_farm_cells(land_set, road_set, pad_set)

	_night_target = 1.0 if _is_night else 0.0
	_night_blend = _night_target
	_apply_night_blend(_night_blend)


## Builds Stage 2 Twin-Fork Quarry Bay ("双岔矿湾") diorama around `west`, `north`, and `pads`.
## Road surface and all 11 empty build pad tops sit flush at y = 0.0; Star Core altar sits offset SE
## toward (4.15, 0, 3.85) so all 11 pads and both mine gates remain 100% clear across Q0..Q3.
func build_mine(west: Array[Vector3], north: Array[Vector3], pads: Array[Vector3]) -> void:
	_ensure_materials()
	if _built_root != null and is_instance_valid(_built_root):
		remove_child(_built_root)
		_built_root.queue_free()

	_is_mine_stage = true
	_night_lights.clear()
	_night_light_energies.clear()
	_core_crystal = null
	_core_ring_outer = null
	_core_ring_inner = null
	_core_beam = null
	_portal_veil = null
	_portal_veils.clear()
	_farm_cells.clear()
	_prop_blockers.clear()
	_relay_beacons.clear()
	_gate_entries.clear()
	_gate_eye_initialized = false

	_built_root = Node3D.new()
	_built_root.name = "TwinForkQuarryBay"
	add_child(_built_root)

	var road_cells: Array[Vector2i] = []
	var road_set: Dictionary = {}
	for lane_arr: Array[Vector3] in [west, north]:
		for c: Vector2i in _rasterize_lane_cells(lane_arr):
			if not road_set.has(c):
				road_set[c] = true
				road_cells.append(c)

	var pad_set: Dictionary = {}
	for p: Vector3 in pads:
		pad_set[Vector2i(roundi(p.x), roundi(p.z))] = true

	var land_set: Dictionary = MineBuilders.compute_mine_island_cells(road_cells, pads)

	_build_environment_and_lights()
	_water_mat = MineBuilders.build_mine_sea(_built_root, land_set, _is_night)
	MineBuilders.build_mine_terrain(_built_root, land_set, road_set)
	MineBuilders.build_mine_road(_built_root, road_cells, road_set, _mat_timber, _mat_gold_soft)
	_build_empty_pads(pads)

	var lm_root: Node3D = Node3D.new()
	lm_root.name = "MineLandmarks"
	_built_root.add_child(lm_root)

	var nl_cb: Callable = Callable(self, "_add_night_light")
	var veil_w: Node3D = MineBuilders.build_mine_portal(lm_root, "WestMineGate", west,
		_mat_stone_mid, _mat_timber, _mat_timber_dark, _mat_gold, _mat_pad_dish,
		_mat_portal_veil, _lantern_glow_mat, nl_cb)
	if veil_w != null:
		_portal_veils.append(veil_w)
		_register_entrance_gate(veil_w.get_parent() as Node3D)
		_record_portal_blocker(west)
	var veil_n: Node3D = MineBuilders.build_mine_portal(lm_root, "NorthMineGate", north,
		_mat_stone_mid, _mat_timber, _mat_timber_dark, _mat_gold, _mat_pad_dish,
		_mat_portal_veil, _lantern_glow_mat, nl_cb)
	if veil_n != null:
		_portal_veils.append(veil_n)
		_register_entrance_gate(veil_n.get_parent() as Node3D)
		_record_portal_blocker(north)

	# Star Core Sanctuary at lane endpoint (3, 0, 3) with elevated altar offset SE (+1.15, 0, +0.85)
	var core_pos: Vector3 = Vector3(3.0, 0.0, 3.0)
	if not west.is_empty():
		core_pos = Vector3(west[west.size() - 1].x, 0.0, west[west.size() - 1].z)
	elif not north.is_empty():
		core_pos = Vector3(north[north.size() - 1].x, 0.0, north[north.size() - 1].z)
	_build_star_core_sanctuary_at(lm_root, core_pos, Vector3(1.15, 0.0, 0.85))

	var mine_blockers: Array[Vector3] = MineBuilders.build_mine_props_and_flora(_built_root, land_set, road_set, pad_set,
		_mat_timber, _mat_timber_dark, _mat_stone_mid, _mat_gold, _mat_gold_soft,
		_lantern_glow_mat, _mat_shadow_disc, nl_cb)
	for b: Vector3 in mine_blockers:
		_prop_blockers.append(b)
	_compute_farm_cells(land_set, road_set, pad_set)

	_night_target = 1.0 if _is_night else 0.0
	_night_blend = _night_target
	_apply_night_blend(_night_blend)


## Builds Expedition Stages 3 (Cloudcliff), 4 (Starfall Abyss), and Monument Event Stages
## 101 (Coral Echo Court), 102 (Amber Sky-Gallery), 103 (Jade Penrose Sanctum).
## Preserves `get_farm_cells()`, `set_night()`, multi-portals, shared Star Core, elevated pads,
## and open diagonal Penrose chasm (103).
func build_expedition(stage_id: int, lanes: Array, pads: Array[Vector3]) -> void:
	_ensure_materials()
	if _built_root != null and is_instance_valid(_built_root):
		remove_child(_built_root)
		_built_root.queue_free()

	_is_mine_stage = false
	_night_lights.clear()
	_night_light_energies.clear()
	_core_crystal = null
	_core_ring_outer = null
	_core_ring_inner = null
	_core_beam = null
	_portal_veil = null
	_portal_veils.clear()
	_farm_cells.clear()
	_prop_blockers.clear()
	_relay_beacons.clear()
	_gate_entries.clear()
	_gate_eye_initialized = false

	var theme: Dictionary = ExpeditionBuilders.get_stage_theme(stage_id)
	_built_root = Node3D.new()
	_built_root.name = str(theme["name"])
	add_child(_built_root)

	var road_heights: Dictionary = ExpeditionBuilders.rasterize_expedition_lanes(lanes)
	var road_set: Dictionary = {}
	for k: Variant in road_heights.keys():
		road_set[k as Vector2i] = true

	var pad_set: Dictionary = {}
	for p: Vector3 in pads:
		pad_set[Vector2i(roundi(p.x), roundi(p.z))] = true

	var land_set: Dictionary = ExpeditionBuilders.compute_expedition_land(stage_id, road_heights, pads)

	_build_environment_and_lights()
	_water_mat = ExpeditionBuilders.build_expedition_sea(_built_root, stage_id, land_set, theme, _is_night)
	ExpeditionBuilders.build_expedition_terrain(_built_root, land_set, road_heights, theme)
	ExpeditionBuilders.build_expedition_road(_built_root, stage_id, road_heights, theme, _mat_gold, lanes)
	ExpeditionBuilders.build_expedition_pads(_built_root, pads, theme, _mat_pad_stone, _mat_pad_dish, _mat_gold, _mat_gold_soft)

	var lm_root: Node3D = Node3D.new()
	lm_root.name = "ExpeditionLandmarks"
	_built_root.add_child(lm_root)

	var nl_cb: Callable = Callable(self, "_add_night_light")
	var seen_spawns: Dictionary = {}
	var core_pos: Vector3 = Vector3.ZERO
	var has_core: bool = false
	var gate_idx: int = 0
	for lane_var: Variant in lanes:
		var lane: Array = lane_var as Array
		if lane == null or lane.is_empty():
			continue
		var s0: Vector3 = lane[0] as Vector3
		var s1: Vector3 = (lane[1] as Vector3) if lane.size() >= 2 else (s0 + Vector3.RIGHT)
		var sc: Vector2i = Vector2i(roundi(s0.x), roundi(s0.z))
		if not seen_spawns.has(sc):
			seen_spawns[sc] = true
			var veil: Node3D = ExpeditionBuilders.build_expedition_portal(
				lm_root, "ExpeditionGate%d" % gate_idx, s0, s1, theme,
				_mat_gold, _mat_pad_dish, _mat_portal_veil, nl_cb)
			if veil != null:
				_portal_veils.append(veil)
				_register_entrance_gate(veil.get_parent() as Node3D)
			var fwd: Vector3 = Vector3(s1.x - s0.x, 0.0, s1.z - s0.z)
			if fwd.length_squared() > 0.001:
				fwd = fwd.normalized()
			else:
				fwd = Vector3.RIGHT
			var bp: Vector3 = s0 - fwd * 0.40
			_prop_blockers.append(Vector3(bp.x, bp.z, 0.56))
			gate_idx += 1
		if not has_core:
			core_pos = lane[lane.size() - 1] as Vector3
			has_core = true

	# Star Core Sanctuary: coastal offset for edge cores (101/102), elevated centered shrine for
	# central island cores (3, 4, 103) so surrounding pads & roads stay 100% unobstructed.
	if absf(core_pos.x) <= 1.2 and absf(core_pos.z) <= 1.2:
		_build_centered_star_core_at(lm_root, core_pos)
		# The next diagonal tile projects directly behind the crystal.
		# Keep its inlay clear without moving the receiving plinth.
		for pad: Vector3 in pads:
			if (pad - core_pos).abs().is_equal_approx(Vector3(1, 0, 1)):
				_core_base_y = 0.40
				for part: Node3D in [_core_crystal, _core_ring_outer, _core_ring_inner]:
					part.position.y = _core_base_y
					part.scale *= 0.70
				VfxBuilders.attach_compact_core_ground_glow(lm_root.get_node_or_null("StarCoreSanctuary") as Node3D)
				break
	elif stage_id == 102:
		_build_star_core_sanctuary_at(lm_root, core_pos, Vector3(1.15, 0.0, 0.85))
	else:
		_build_star_core_sanctuary_at(lm_root, core_pos, Vector3(1.15, 0.0, 0.0))

	var exp_blockers: Array[Vector3] = ExpeditionBuilders.build_expedition_props(
		_built_root, stage_id, land_set, road_heights, pad_set, theme,
		_mat_timber, _mat_timber_dark, _mat_gold, _mat_gold_soft,
		_lantern_glow_mat, _mat_shadow_disc, nl_cb)
	for b: Vector3 in exp_blockers:
		_prop_blockers.append(b)
	_compute_farm_cells(land_set, road_set, pad_set)

	_night_target = 1.0 if _is_night else 0.0
	_night_blend = _night_target
	_apply_night_blend(_night_blend)


## Builds isolated optical-illusion stepped skyway Event Stage 104 ("珊瑚天阶" / Coral Sky-Steps)
## and any future mirage bridge island without altering Stages 1-4 or 101-103.
## `gaps` contains `[Vector3 low_mouth_A, Vector3 high_mouth_B]` pairs; zero solid road or bridge
## geometry ever spans a gap, and each mouth terminates flush at its exact endpoint (width ~0.86).
func build_mirage(id: int, lanes: Array, pads: Array[Vector3], gaps: Array) -> void:
	_ensure_materials()
	if _built_root != null and is_instance_valid(_built_root):
		remove_child(_built_root)
		_built_root.queue_free()

	_is_mine_stage = false
	_night_lights.clear()
	_night_light_energies.clear()
	_core_crystal = null
	_core_ring_outer = null
	_core_ring_inner = null
	_core_beam = null
	_portal_veil = null
	_portal_veils.clear()
	_farm_cells.clear()
	_prop_blockers.clear()
	_relay_beacons.clear()
	_gate_entries.clear()
	_gate_eye_initialized = false

	var pal: Dictionary = MirageBuilders.get_mirage_palette(id)
	_built_root = Node3D.new()
	_built_root.name = str(pal["name"])
	add_child(_built_root)

	_build_environment_and_lights()

	var shared_mats: Dictionary = {
		"gold": _mat_gold,
		"gold_soft": _mat_gold_soft,
		"pad_dish": _mat_pad_dish,
		"pad_stone": _mat_pad_stone,
		"portal_veil": _mat_portal_veil,
		"core_crystal": _mat_core_crystal,
		"lantern_glow": _lantern_glow_mat,
		"flower_cream": _mat_flower_cream,
		"flower_coral": _mat_flower_coral,
	}
	var res: Dictionary = MirageBuilders.build_mirage_island(
		_built_root, id, lanes, pads, gaps, _is_night,
		shared_mats, Callable(self, "_add_night_light"))

	_water_mat = res["water_mat"] as ShaderMaterial
	_farm_cells = res["farm_cells"] as Array[Vector3]
	_portal_veils = res["portal_veils"] as Array[Node3D]
	_core_crystal = res["core_crystal"] as Node3D
	_core_ring_outer = res["core_ring_outer"] as Node3D
	_core_ring_inner = res["core_ring_inner"] as Node3D
	_core_base_y = float(res["core_base_y"])
	# From Q1 in the gallery, and Q0 on the blossom island, the floating
	# crystal would project onto a lower flight. Leave the destination
	# where the lanes end and tether the ornament to that exact point.
	match id:
		105:
			_offset_skyway_core(Vector3(0.20, 2.05, 0.40))
		107:
			_offset_skyway_core(Vector3(-0.25, 1.95, -0.30))
	var rb_list: Variant = res.get("relay_beacons", [])
	if rb_list is Array:
		for item: Variant in rb_list as Array:
			if item is Dictionary:
				_relay_beacons.append(item as Dictionary)
	_apply_relay_visuals()

	_night_target = 1.0 if _is_night else 0.0
	_night_blend = _night_target
	_apply_night_blend(_night_blend)


func _offset_skyway_core(offset: Vector3) -> void:
	_core_base_y = offset.y
	for part: Node3D in [_core_crystal, _core_ring_outer, _core_ring_inner]:
		part.position = offset
	var shrine := _core_crystal.get_parent_node_3d()
	var start := Vector3.UP * 0.064
	var ray := offset - start
	_core_beam = _add_cylinder(shrine, "StarEnergyBeam", 0.022, 0.038, ray.length(), 8,
		start + ray * 0.5, _mat_core_beam)
	_core_beam.quaternion = Quaternion(Vector3.UP, ray.normalized())
	_add_cylinder(shrine, "ReceiverGlow", 0.105, 0.135, 0.026, 10, start, _mat_core_crystal)


## Updates visibility & smooth arch retraction for all non-mirage entrance portals relative
## to the camera eye vector (`camera.global_basis.z`), keeping each entrance's ground medallion,
## luminous lilac summoning sigil, outgoing arrow, stone feet, and lighting visible at all times.
func face_gates(eye: Vector3, settled: bool = true) -> void:
	if _gate_entries.is_empty() or not is_inside_tree() or eye.length_squared() < 0.0001:
		return
	var eye_n: Vector3 = eye.normalized()
	var is_headless: bool = DisplayServer.get_name() == "headless"
	var first_call: bool = not _gate_eye_initialized
	var jumped_angle: bool = _gate_eye_initialized and eye_n.dot(_last_gate_eye) < 0.85
	_gate_eye_initialized = true
	_last_gate_eye = eye_n

	for i: int in range(_gate_entries.size()):
		var entry: Dictionary = _gate_entries[i]
		var gate: Node3D = entry["gate"] as Node3D
		if gate == null or not is_instance_valid(gate) or not gate.is_inside_tree():
			continue
		var show_arch: bool = gate.global_basis.z.dot(eye_n) > 0.0 and gate.global_position.dot(eye_n) <= 0.0
		var target: float = 1.0 if show_arch else 0.0
		entry["target"] = target
		# Snap immediately on init, headless, instant quadrant jump, or settled snap hide so
		# hidden arches are guaranteed 100% cleared with zero residual occlusion once settled.
		if first_call or is_headless or (settled and (jumped_angle or target <= 0.0)):
			entry["blend"] = target
			_apply_gate_entry_blend(entry, i)


func _register_entrance_gate(gate: Node3D) -> void:
	if gate == null:
		return
	var tall_parts: Array[Dictionary] = []
	for child: Node in gate.get_children():
		if child is MeshInstance3D:
			var mi: MeshInstance3D = child as MeshInstance3D
			if mi.position.y > 0.12:
				tall_parts.append({
					"node": mi,
					"base_y": mi.position.y,
					"base_scale": mi.scale,
					"is_veil": mi.name == "PortalVeil",
				})
	VfxBuilders.attach_entrance_sigil(gate)
	_gate_entries.append({
		"gate": gate,
		"parts": tall_parts,
		"blend": 1.0,
		"target": 1.0,
	})


func _update_gate_arches(delta: float) -> void:
	for i: int in range(_gate_entries.size()):
		var entry: Dictionary = _gate_entries[i]
		var cur: float = float(entry["blend"])
		var tgt: float = float(entry["target"])
		if not is_equal_approx(cur, tgt):
			cur = move_toward(cur, tgt, delta * 9.5)
			entry["blend"] = cur
		_apply_gate_entry_blend(entry, i)


func _apply_gate_entry_blend(entry: Dictionary, gate_idx: int) -> void:
	var b: float = clampf(float(entry["blend"]), 0.0, 1.0)
	var smooth_b: float = b * b * (3.0 - 2.0 * b)
	var visible_now: bool = b > 0.02
	var veil_pulse: float = 0.94 + sin(_elapsed * 2.7 + float(gate_idx) * 1.4) * 0.06
	var parts: Array = entry["parts"] as Array
	for p_var: Variant in parts:
		var pd: Dictionary = p_var as Dictionary
		var mi: MeshInstance3D = pd["node"] as MeshInstance3D
		if mi == null or not is_instance_valid(mi):
			continue
		mi.visible = visible_now
		if not visible_now:
			continue
		var base_y: float = float(pd["base_y"])
		var base_scale: Vector3 = pd["base_scale"] as Vector3
		var is_veil: bool = bool(pd["is_veil"])
		# Tuck smoothly straight into the stone gate plinth (y = 0.16) as arch retracts
		mi.position.y = lerpf(0.16, base_y, smooth_b)
		var sy: float = maxf(0.02, smooth_b) * (veil_pulse if is_veil else 1.0)
		var sxz: float = lerpf(0.76, 1.0, smooth_b)
		mi.scale = Vector3(base_scale.x * sxz, base_scale.y * sy, base_scale.z * (veil_pulse if is_veil else sxz))


## Reusable stair ground-height sampler matching `build_mirage` step treads and flat half-width landings.
static func sample_stair_y(a: Vector3, b: Vector3, dist_along: float, half_width: float = 0.43) -> float:
	return MirageBuilders.stair_surface_y(a, b, dist_along, half_width)


## Updates the 4 cantilevered bridge-seam relay lanterns on Challenge Stage 202 ("潮汐接力").
## `order` lists bridge indices (0..3); entries `[0 .. lit-1]` glow steady mint-green,
## entry `order[lit]` (when `lit < order.size()`) glows warm gold with a gentle breathing pulse,
## and all remaining beacons stay muted silver-blue. Performs zero allocations per frame.
func set_relay_state(order: Array, lit: int) -> void:
	_relay_order = order.duplicate()
	_relay_lit = lit
	_apply_relay_visuals()


func _apply_relay_visuals() -> void:
	if _relay_beacons.is_empty():
		return
	var states: Array[StringName] = []
	for _i: int in range(_relay_beacons.size()):
		states.append(&"dim")
	var lit_count: int = clampi(_relay_lit, 0, _relay_order.size())
	for k: int in range(lit_count):
		var idx: int = int(_relay_order[k])
		if idx >= 0 and idx < states.size():
			states[idx] = &"lit"
	if lit_count < _relay_order.size():
		var target_idx: int = int(_relay_order[lit_count])
		if target_idx >= 0 and target_idx < states.size():
			states[target_idx] = &"target"

	var light_scale: float = lerpf(0.36, 1.45, _night_blend)
	for i: int in range(_relay_beacons.size()):
		var b: Dictionary = _relay_beacons[i]
		var st: StringName = states[i]
		b["state"] = st
		var orb: Node3D = b["orb"] as Node3D
		var ring: Node3D = b["ring"] as Node3D
		var orb_mat: StandardMaterial3D = b["orb_mat"] as StandardMaterial3D
		var ring_mat: StandardMaterial3D = b["ring_mat"] as StandardMaterial3D
		var light: OmniLight3D = b["light"] as OmniLight3D
		var base_y: float = float(b["base_y"])

		if st == &"lit":
			orb_mat.albedo_color = Color(0.42, 1.0, 0.78, 1.0)
			orb_mat.emission = Color(0.22, 0.96, 0.70, 1.0)
			orb_mat.emission_energy_multiplier = 1.65
			ring_mat.albedo_color = Color(0.68, 1.0, 0.86, 1.0)
			ring_mat.emission = Color(0.28, 0.92, 0.72, 1.0)
			ring_mat.emission_energy_multiplier = 0.85
			if orb != null and is_instance_valid(orb):
				orb.position.y = base_y + 0.015
				orb.scale = Vector3(1.08, 1.08, 1.08)
			if ring != null and is_instance_valid(ring):
				ring.scale = Vector3(1.05, 0.45, 1.05)
			if light != null and is_instance_valid(light):
				light.light_color = Color(0.32, 0.98, 0.76, 1.0)
				light.light_energy = 1.05 * light_scale
				light.visible = true
		elif st == &"target":
			orb_mat.albedo_color = Color(1.0, 0.90, 0.46, 1.0)
			orb_mat.emission = Color(1.0, 0.76, 0.22, 1.0)
			orb_mat.emission_energy_multiplier = 1.75
			ring_mat.albedo_color = Color(1.0, 0.86, 0.36, 1.0)
			ring_mat.emission = Color(1.0, 0.74, 0.18, 1.0)
			ring_mat.emission_energy_multiplier = 1.05
			if orb != null and is_instance_valid(orb):
				orb.position.y = base_y + 0.02
				orb.scale = Vector3(1.14, 1.14, 1.14)
			if ring != null and is_instance_valid(ring):
				ring.scale = Vector3(1.14, 0.48, 1.14)
			if light != null and is_instance_valid(light):
				light.light_color = Color(1.0, 0.80, 0.28, 1.0)
				light.light_energy = 1.35 * light_scale
				light.visible = true
		else:
			orb_mat.albedo_color = Color(0.68, 0.78, 0.84, 1.0)
			orb_mat.emission = Color(0.46, 0.62, 0.72, 1.0)
			orb_mat.emission_energy_multiplier = 0.18
			ring_mat.albedo_color = Color(0.74, 0.78, 0.80, 1.0)
			ring_mat.emission = Color(0.56, 0.66, 0.72, 1.0)
			ring_mat.emission_energy_multiplier = 0.12
			if orb != null and is_instance_valid(orb):
				orb.position.y = base_y
				orb.scale = Vector3(0.86, 0.86, 0.86)
			if ring != null and is_instance_valid(ring):
				ring.scale = Vector3(0.92, 0.42, 0.92)
			if light != null and is_instance_valid(light):
				light.light_energy = 0.0
				light.visible = false


func _update_relay_beacons(delta: float) -> void:
	var breath: float = 0.5 + 0.5 * sin(_elapsed * 3.0)
	var light_scale: float = lerpf(0.36, 1.45, _night_blend)
	for i: int in range(_relay_beacons.size()):
		var b: Dictionary = _relay_beacons[i]
		var st: StringName = b["state"] as StringName
		var orb: Node3D = b["orb"] as Node3D
		var ring: Node3D = b["ring"] as Node3D
		if orb == null or not is_instance_valid(orb):
			continue
		var base_y: float = float(b["base_y"])
		if st == &"target":
			orb.rotate_y(delta * 1.45)
			orb.position.y = base_y + 0.015 + sin(_elapsed * 3.0) * 0.032
			var sc: float = lerpf(1.04, 1.24, breath)
			orb.scale = Vector3(sc, sc, sc)
			if ring != null and is_instance_valid(ring):
				ring.rotate_y(-delta * 1.15)
				var rsc: float = lerpf(1.05, 1.22, breath)
				ring.scale = Vector3(rsc, 0.48, rsc)
			var orb_mat: StandardMaterial3D = b["orb_mat"] as StandardMaterial3D
			var ring_mat: StandardMaterial3D = b["ring_mat"] as StandardMaterial3D
			orb_mat.emission_energy_multiplier = lerpf(1.15, 2.35, breath)
			ring_mat.emission_energy_multiplier = lerpf(0.65, 1.45, breath)
			var light: OmniLight3D = b["light"] as OmniLight3D
			if light != null and is_instance_valid(light):
				light.light_energy = lerpf(0.85, 1.75, breath) * light_scale
		elif st == &"lit":
			orb.rotate_y(delta * 0.65)
			orb.position.y = base_y + 0.015 + sin(_elapsed * 1.8 + float(i)) * 0.012
			var light_l: OmniLight3D = b["light"] as OmniLight3D
			if light_l != null and is_instance_valid(light_l):
				light_l.light_energy = 1.05 * light_scale
		else:
			orb.rotate_y(delta * 0.22)


func _build_centered_star_core_at(lm_root: Node3D, core_pos: Vector3) -> void:
	var shrine: Node3D = Node3D.new()
	shrine.name = "StarCoreSanctuary"
	shrine.position = core_pos
	lm_root.add_child(shrine)
	_prop_blockers.append(Vector3(core_pos.x, core_pos.z, 0.50))

	_add_cylinder(shrine, "CorePlinth", 0.40, 0.44, 0.048, 8, Vector3(0.0, 0.022, 0.0), _mat_pad_dish)
	_add_torus(shrine, "CoreGoldRim", 0.34, 0.39, Vector3(0.0, 0.045, 0.0), Vector3(1.0, 0.42, 1.0), _mat_gold)
	_add_cylinder(shrine, "ReceiverGlow", 0.16, 0.19, 0.028, 12, Vector3(0.0, 0.04, 0.0), _mat_core_crystal)

	# Elevated crystal & astrolabe rings at y = +0.76 above road surface so the crystal stays
	# visually anchored directly over its own plinth without projecting onto adjacent pads in Q0..Q3.
	var outer_ring: MeshInstance3D = _add_torus(shrine, "AstrolabeOuter", 0.31, 0.345, Vector3(0.0, 0.76, 0.0), Vector3.ONE, _mat_gold)
	outer_ring.rotation = Vector3(deg_to_rad(60.0), 0.0, deg_to_rad(18.0))
	_core_ring_outer = outer_ring

	var inner_ring: MeshInstance3D = _add_torus(shrine, "AstrolabeInner", 0.215, 0.245, Vector3(0.0, 0.76, 0.0), Vector3.ONE, _mat_gold_soft)
	inner_ring.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(25.0), 0.0)
	_core_ring_inner = inner_ring

	var crystal: MeshInstance3D = _add_box(shrine, "StarCoreCrystal", Vector3(0.28, 0.42, 0.28),
		Vector3(0.0, 0.76, 0.0), _mat_core_crystal, Vector3(deg_to_rad(35.0), deg_to_rad(45.0), deg_to_rad(35.0)))
	_core_crystal = crystal
	_core_base_y = 0.76

	_add_night_light(shrine, Vector3(0.0, 0.90, 0.0), Color(0.38, 0.85, 1.0), 2.4, 5.8)


## Returns world centers `(int_x, 0, int_z)` of all open, obstacle-free land cells suitable for
## planting Sunlit Spirit Farms (radius <= 0.45) in the currently built stage (Stage 1 or Stage 2).
func get_farm_cells() -> Array[Vector3]:
	return _farm_cells.duplicate()


func _record_portal_blocker(lane: Array[Vector3]) -> void:
	if lane.is_empty():
		return
	var p: Vector3 = lane[0]
	var fwd: Vector3 = Vector3.RIGHT
	if lane.size() >= 2:
		var d: Vector3 = Vector3(lane[1].x - lane[0].x, 0.0, lane[1].z - lane[0].z)
		if d.length_squared() > 0.001:
			fwd = d.normalized()
	var back_pos: Vector3 = p - fwd * 0.40
	_prop_blockers.append(Vector3(back_pos.x, back_pos.z, 0.56))


func _compute_farm_cells(land_set: Dictionary, road_set: Dictionary, pad_set: Dictionary) -> void:
	_farm_cells.clear()
	var coords: Array[Vector2i] = []
	for cell_var: Variant in land_set.keys():
		var c: Vector2i = cell_var as Vector2i
		if road_set.has(c) or pad_set.has(c):
			continue
		var cx: float = float(c.x)
		var cz: float = float(c.y)
		var blocked: bool = false
		for b: Vector3 in _prop_blockers:
			var dx: float = cx - b.x
			var dz: float = cz - b.y
			var min_dist: float = 0.45 + b.z
			if dx * dx + dz * dz < min_dist * min_dist:
				blocked = true
				break
		if not blocked:
			coords.append(c)
	coords.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y if a.y != b.y else a.x < b.x
	)
	for c: Vector2i in coords:
		_farm_cells.append(Vector3(float(c.x), 0.0, float(c.y)))


## Switches between warm coastal morning light and cozy moonlit night with glowing lanterns.
## Transitions smoothly over ~0.48s during interactive GPU play and snaps cleanly in headless/detached mode.
func set_night(night: bool) -> void:
	_is_night = night
	_night_target = 1.0 if night else 0.0
	_ensure_materials()
	if DisplayServer.get_name() == "headless" or not is_inside_tree() or _built_root == null:
		_night_blend = _night_target
		_apply_night_blend(_night_blend)


func _apply_night_blend(t: float) -> void:
	var k: float = clampf(t, 0.0, 1.0)
	if _sky_mat != null:
		_sky_mat.sky_top_color = Color(0.14, 0.44, 0.60, 1.0).lerp(Color(0.03, 0.07, 0.16, 1.0), k)
		_sky_mat.sky_horizon_color = Color(0.56, 0.78, 0.76, 1.0).lerp(Color(0.08, 0.17, 0.30, 1.0), k)
		_sky_mat.ground_bottom_color = Color(0.04, 0.18, 0.28, 1.0).lerp(Color(0.02, 0.05, 0.11, 1.0), k)
		_sky_mat.ground_horizon_color = Color(0.14, 0.38, 0.46, 1.0).lerp(Color(0.05, 0.12, 0.22, 1.0), k)

	if _world_env != null and _world_env.environment != null:
		var env: Environment = _world_env.environment
		env.ambient_light_color = Color(0.56, 0.74, 0.85, 1.0).lerp(Color(0.24, 0.38, 0.58, 1.0), k)
		env.ambient_light_energy = lerpf(0.26, 0.28, k)
		env.tonemap_exposure = lerpf(0.86, 0.86, k)

	if _sun_light != null:
		_sun_light.light_color = Color(1.0, 0.90, 0.72, 1.0).lerp(Color(0.56, 0.75, 1.0, 1.0), k)
		_sun_light.light_energy = lerpf(1.12, 0.46, k)
		_sun_light.shadow_opacity = lerpf(0.72, 0.56, k)
		_sun_light.rotation_degrees = Vector3(-44.0, -52.0, 0.0).lerp(Vector3(-48.0, -34.0, 0.0), k)

	if _fill_light != null:
		_fill_light.light_color = Color(0.46, 0.72, 0.84, 1.0).lerp(Color(0.24, 0.42, 0.68, 1.0), k)
		_fill_light.light_energy = lerpf(0.20, 0.16, k)

	if _water_mat != null:
		_water_mat.set_shader_parameter("night_mix", k)

	if _lantern_glow_mat != null:
		_lantern_glow_mat.albedo_color = Color(0.92, 0.78, 0.48, 1.0).lerp(Color(1.0, 0.84, 0.44, 1.0), k)
		_lantern_glow_mat.emission = Color(0.95, 0.70, 0.26, 1.0).lerp(Color(1.0, 0.68, 0.22, 1.0), k)
		_lantern_glow_mat.emission_energy_multiplier = lerpf(0.22, 2.2, k)

	var light_k: float = smoothstep(0.12, 0.92, k)
	for i: int in range(_night_lights.size()):
		var light: OmniLight3D = _night_lights[i]
		if light != null and is_instance_valid(light):
			var peak_e: float = _night_light_energies[i] if i < _night_light_energies.size() else 1.8
			light.light_energy = peak_e * light_k
			light.visible = light_k > 0.005

	if not _relay_beacons.is_empty():
		var relay_scale: float = lerpf(0.36, 1.45, k)
		for b: Dictionary in _relay_beacons:
			var st: StringName = b["state"] as StringName
			var rl: OmniLight3D = b["light"] as OmniLight3D
			if rl != null and is_instance_valid(rl):
				if st == &"lit":
					rl.light_energy = 1.05 * relay_scale
				elif st == &"target":
					rl.light_energy = 1.35 * relay_scale


## Returns a detached building Node3D with origin at foot center (y = 0), radius <= 0.45.
## Supports `&"farm"` (Sunlit Spirit Farm, Lv.1..3), `&"arrow"` (Gale Arrow Tower, Lv.1..3, muzzle y = 1.0),
## `&"mortar"` (Lava Mortar, Lv.1..3, facing -Z, `MuzzlePoint` at (0, 0.95, -0.34)),
## and `&"frost"` (Frost Star Tower, Lv.1..3, `EmitterCrystal` + `MuzzlePoint` at (0, 1.0, 0)).
func make_building(kind: StringName, level: int) -> Node3D:
	_ensure_materials()
	var lv: int = clampi(level, 1, 3)
	if kind == &"farm":
		return _build_farm_model(lv)
	var tower: Node3D
	var resolved_kind: StringName = &"arrow"
	if kind == &"mortar":
		tower = MineBuilders.build_mortar_model(lv, _mat_stone_light, _mat_terracotta, _mat_gold, _mat_gold_soft, _mat_shadow_disc)
		resolved_kind = &"mortar"
	elif kind == &"frost":
		tower = ExpeditionBuilders.build_frost_tower_model(lv, _mat_gold, _mat_gold_soft, _mat_shadow_disc)
		resolved_kind = &"frost"
	else:
		tower = _build_arrow_tower_model(lv)
	if lv == 3:
		VfxBuilders.attach_lv3_overdrive_vfx(tower, resolved_kind)
	return tower


## Returns a detached enemy Node3D with origin at foot center (y = 0), facing -Z,
## equipped with procedural walk/bounce/flap/scuttle & smooth corner-turning animation.
## Supports `&"slime"`, `&"goblin"`, `&"golem"`, `&"bat"` (hovering at y = 0.95),
## `&"boss"` (~1.08 tall), `&"crab"` (heavy-armored 8-leg crab), and `&"ray"` (hovering at y = 0.95).
func make_enemy(kind: StringName, mine: bool = _is_mine_stage) -> Node3D:
	# Retain the rigid meshes, not a hidden actor. Each spawn has its own
	# transforms, limbs, animator clock and optional underpass materials.
	var key := _model_key(kind, mine)
	if _templates.has(key):
		return (_templates[key] as PackedScene).instantiate() as Node3D
	var model := _build_enemy(kind, mine)
	for part: Node in model.find_children("*", "", true, false):
		part.owner = model
	var scene := PackedScene.new()
	if scene.pack(model) == OK:
		_templates[key] = scene
	return model


func _model_key(kind: StringName, mine: bool) -> StringName:
	return StringName("mine_" + String(kind)) if mine else kind


func prepare_enemy(kind: StringName) -> void:
	if not _templates.has(_model_key(kind, _is_mine_stage)):
		make_enemy(kind).free()


func _build_enemy(kind: StringName, mine: bool) -> Node3D:
	_ensure_materials()
	if kind == &"crab":
		var crab_root: Node3D = Node3D.new()
		crab_root.name = "EnemyCrab"
		var crab_anim: EnemyWalkAnimator = EnemyWalkAnimator.new()
		crab_anim.name = "Rig"
		crab_anim.style = &"crab"
		crab_root.add_child(crab_anim)
		ExpansionEnemies.build_crab_model(crab_anim, _mat_gold, _mat_gold_soft, _mat_shadow_disc)
		return crab_root
	if kind == &"ray":
		var ray_root: Node3D = Node3D.new()
		ray_root.name = "EnemyRay"
		var ray_anim: EnemyWalkAnimator = EnemyWalkAnimator.new()
		ray_anim.name = "Rig"
		ray_anim.style = &"ray"
		ray_root.add_child(ray_anim)
		ExpansionEnemies.build_ray_model(ray_anim, _mat_gold, _mat_shadow_disc)
		return ray_root
	if kind == &"bat":
		var bat_root: Node3D = Node3D.new()
		bat_root.name = "EnemyBat"
		var bat_anim: EnemyWalkAnimator = EnemyWalkAnimator.new()
		bat_anim.name = "Rig"
		bat_anim.style = &"bat"
		bat_root.add_child(bat_anim)
		ExpeditionBuilders.build_bat_model(bat_anim, _mat_gold, _mat_shadow_disc)
		return bat_root
	if kind == &"boss":
		var boss_root: Node3D = Node3D.new()
		boss_root.name = "EnemyBoss"
		var boss_anim: EnemyWalkAnimator = EnemyWalkAnimator.new()
		boss_anim.name = "Rig"
		boss_anim.style = &"boss"
		boss_root.add_child(boss_anim)
		ExpeditionBuilders.build_boss_model(boss_anim, _mat_gold, _mat_shadow_disc)
		return boss_root
	if mine:
		return _build_mine_enemy_model(kind)
	if kind == &"slime":
		return _build_slime_model()
	if kind == &"golem":
		var body := _build_golem_model()
		StoneGuard.dress(body)
		return body
	return _build_goblin_model()


func _build_mine_enemy_model(kind: StringName) -> Node3D:
	var root: Node3D = Node3D.new()
	var anim: EnemyWalkAnimator = EnemyWalkAnimator.new()
	anim.name = "Rig"
	root.add_child(anim)
	if kind == &"slime":
		root.name = "MineEnemySlime"
		anim.style = &"slime"
		MineBuilders.build_mine_slime(anim, _mat_shadow_disc)
	elif kind == &"golem":
		root.name = "MineEnemyGolem"
		anim.style = &"golem"
		MineBuilders.build_mine_golem(anim, _mat_gold, _mat_shadow_disc)
		StoneGuard.dress(anim)
	else:
		root.name = "MineEnemyGoblin"
		anim.style = &"goblin"
		MineBuilders.build_mine_goblin(anim, _mat_timber_dark, _mat_gold, _mat_shadow_disc)
	return root


func _rasterize_lane_cells(lane: Array[Vector3]) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var seen: Dictionary = {}
	if lane.is_empty():
		return cells
	for i: int in range(lane.size() - 1):
		var a: Vector2i = Vector2i(roundi(lane[i].x), roundi(lane[i].z))
		var b: Vector2i = Vector2i(roundi(lane[i + 1].x), roundi(lane[i + 1].z))
		var dx: int = signi(b.x - a.x)
		var dy: int = signi(b.y - a.y)
		var steps: int = maxi(absi(b.x - a.x), absi(b.y - a.y))
		var cur: Vector2i = a
		for _s: int in range(steps + 1):
			if not seen.has(cur):
				seen[cur] = true
				cells.append(cur)
			if cur == b:
				break
			cur += Vector2i(dx, dy)
	if cells.is_empty():
		var first: Vector2i = Vector2i(roundi(lane[0].x), roundi(lane[0].z))
		cells.append(first)
	return cells


func _compute_island_cells(road_cells: Array[Vector2i], pads: Array[Vector3]) -> Dictionary:
	# Canonical Morning Breeze Shoal chamfered octagon (`gx, gy in 0..10`, `abs(x) + abs(z) <= 7`).
	var land: Dictionary = {}
	for iz: int in range(-5, 6):
		for ix: int in range(-5, 6):
			if absi(ix) + absi(iz) <= 7:
				land[Vector2i(ix, iz)] = true

	# Always guarantee every passed road cell, pad cell, and immediate orthogonal neighbor has ground.
	for c: Vector2i in road_cells:
		land[c] = true
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			land[c + dir] = true
	for p: Vector3 in pads:
		var pc: Vector2i = Vector2i(roundi(p.x), roundi(p.z))
		land[pc] = true
	return land


func _build_environment_and_lights() -> void:
	_sky_mat = ProceduralSkyMaterial.new()
	var sky: Sky = Sky.new()
	sky.sky_material = _sky_mat

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	_world_env.environment = env
	_built_root.add_child(_world_env)

	# Oblique cross-light (~97 deg from Q0 camera) casts soft short grounded shadows
	# across Q0..Q3 with warm sunlit faces and cool luminous shadow sides.
	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "SunLight"
	_sun_light.rotation_degrees = Vector3(-44.0, -52.0, 0.0)
	_sun_light.shadow_enabled = true
	_sun_light.shadow_blur = 1.6
	_sun_light.shadow_bias = 0.02
	_sun_light.shadow_normal_bias = 0.32
	_sun_light.shadow_opacity = 0.72
	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun_light.directional_shadow_max_distance = 34.0
	_built_root.add_child(_sun_light)

	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "SkyFillLight"
	_fill_light.rotation_degrees = Vector3(-24.0, 128.0, 0.0)
	_fill_light.shadow_enabled = false
	_built_root.add_child(_fill_light)


func _build_sea_surface(land_set: Dictionary) -> void:
	# Bake smooth shoreline SDF matching the rounded coastal bluffs, sandy beaches & shoal rocks
	var sdf_boxes: Array[Rect2] = []
	var sdf_circles: Array[Vector3] = [
		Vector3(-5.8, -3.5, 0.45),
		Vector3(5.6, -3.8, 0.45),
		Vector3(-5.7, 3.6, 0.45),
		Vector3(5.8, 3.2, 0.45),
		Vector3(-1.2, 5.9, 0.45),
	]
	for cell_var: Variant in land_set.keys():
		var c: Vector2i = cell_var as Vector2i
		var is_edge: bool = false
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not land_set.has(c + dir):
				is_edge = true
				break
		if is_edge:
			sdf_circles.append(Vector3(float(c.x), float(c.y), 0.78))
		else:
			sdf_boxes.append(Rect2(float(c.x) - 0.52, float(c.y) - 0.52, 1.04, 1.04))
	var coast_tex: ImageTexture = OceanSdfHelper.bake(sdf_boxes, sdf_circles, 16.0, 8.0, 128)

	_water_mat = ShaderMaterial.new()
	_water_mat.shader = OceanShader
	_water_mat.set_shader_parameter("coast_sdf", coast_tex)
	_water_mat.set_shader_parameter("sdf_bounds_half", 16.0)
	_water_mat.set_shader_parameter("sdf_max_dist", 8.0)
	_water_mat.set_shader_parameter("use_coast_sdf", 1.0)
	_water_mat.set_shader_parameter("island_center", Vector2(0.0, 0.0))
	_water_mat.set_shader_parameter("deep_radius", 11.2)
	_water_mat.set_shader_parameter("night_mix", 1.0 if _is_night else 0.0)
	_water_mat.set_shader_parameter("day_shallow", Color(0.28, 0.79, 0.69, 1.0))
	_water_mat.set_shader_parameter("day_shoal_mid", Color(0.17, 0.63, 0.65, 1.0))
	_water_mat.set_shader_parameter("day_mid", Color(0.115, 0.49, 0.60, 1.0))
	_water_mat.set_shader_parameter("day_deep", Color(0.095, 0.396, 0.541, 1.0))
	_water_mat.set_shader_parameter("day_edge", Color(0.071, 0.298, 0.447, 1.0))
	# Warm lantern & cool Star Core coastal reflections at night (xyz = world pos, w = reach)
	_water_mat.set_shader_parameter("warm_glow_0", Vector4(-4.8, -1.35, -0.4, 3.6))
	_water_mat.set_shader_parameter("warm_glow_1", Vector4(-2.8, -1.35, -4.4, 3.4))
	_water_mat.set_shader_parameter("warm_glow_2", Vector4(3.9, -1.35, 4.2, 3.6))
	_water_mat.set_shader_parameter("warm_glow_3", Vector4(4.0, -1.35, -2.0, 3.4))
	_water_mat.set_shader_parameter("cool_glow_0", Vector4(4.8, -1.35, 0.0, 4.0))

	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(68.0, 68.0)
	plane.subdivide_width = 56
	plane.subdivide_depth = 56
	plane.material = _water_mat

	var sea_node: MeshInstance3D = MeshInstance3D.new()
	sea_node.name = "ShoalSea"
	sea_node.mesh = _finalize_mesh(plane)
	sea_node.position = Vector3(0.0, -1.35, 0.0)
	_built_root.add_child(sea_node)


func _build_island_terrain(land_set: Dictionary, road_set: Dictionary) -> void:
	var terrain_root: Node3D = Node3D.new()
	terrain_root.name = "IslandTerrain"
	_built_root.add_child(terrain_root)

	# Interior flat meadow tiles (top flush at y = -0.02)
	var grass_mesh_a: BoxMesh = BoxMesh.new()
	grass_mesh_a.size = Vector3(1.0, 0.24, 1.0)
	grass_mesh_a.material = _mat_grass_a
	_finalize_mesh(grass_mesh_a)

	var grass_mesh_b: BoxMesh = BoxMesh.new()
	grass_mesh_b.size = Vector3(1.0, 0.24, 1.0)
	grass_mesh_b.material = _mat_grass_b
	_finalize_mesh(grass_mesh_b)

	var grass_mesh_c: BoxMesh = BoxMesh.new()
	grass_mesh_c.size = Vector3(1.0, 0.24, 1.0)
	grass_mesh_c.material = _mat_grass_c
	_finalize_mesh(grass_mesh_c)

	# Rounded pillowed meadow cushions for perimeter cells (smoothly merging scalloped headland)
	var round_grass_a: CylinderMesh = CylinderMesh.new()
	round_grass_a.top_radius = 0.72
	round_grass_a.bottom_radius = 0.76
	round_grass_a.height = 0.24
	round_grass_a.radial_segments = 14
	round_grass_a.material = _mat_grass_a
	_finalize_mesh(round_grass_a)

	var round_grass_b: CylinderMesh = CylinderMesh.new()
	round_grass_b.top_radius = 0.72
	round_grass_b.bottom_radius = 0.76
	round_grass_b.height = 0.24
	round_grass_b.radial_segments = 14
	round_grass_b.material = _mat_grass_b
	_finalize_mesh(round_grass_b)

	var round_grass_c: CylinderMesh = CylinderMesh.new()
	round_grass_c.top_radius = 0.72
	round_grass_c.bottom_radius = 0.76
	round_grass_c.height = 0.24
	round_grass_c.radial_segments = 14
	round_grass_c.material = _mat_grass_c
	_finalize_mesh(round_grass_c)

	# Plush overhanging coastal turf lip (rounded cushion collar)
	var grass_rim_mesh: CylinderMesh = CylinderMesh.new()
	grass_rim_mesh.top_radius = 0.77
	grass_rim_mesh.bottom_radius = 0.72
	grass_rim_mesh.height = 0.11
	grass_rim_mesh.radial_segments = 14
	grass_rim_mesh.material = _mat_grass_rim
	_finalize_mesh(grass_rim_mesh)

	var road_bed_mesh: BoxMesh = BoxMesh.new()
	road_bed_mesh.size = Vector3(1.0, 0.24, 1.0)
	road_bed_mesh.material = _mat_road_bed
	_finalize_mesh(road_bed_mesh)

	# Softly rounded warm sandstone bluffs, curved golden sand beaches & shoal aprons
	var cliff_mesh: CylinderMesh = CylinderMesh.new()
	cliff_mesh.top_radius = 0.70
	cliff_mesh.bottom_radius = 0.74
	cliff_mesh.height = 0.64
	cliff_mesh.radial_segments = 12
	cliff_mesh.material = _mat_cliff_sand
	_finalize_mesh(cliff_mesh)

	var rock_base_mesh: CylinderMesh = CylinderMesh.new()
	rock_base_mesh.top_radius = 0.69
	rock_base_mesh.bottom_radius = 0.73
	rock_base_mesh.height = 0.72
	rock_base_mesh.radial_segments = 12
	rock_base_mesh.material = _mat_cliff_rock
	_finalize_mesh(rock_base_mesh)

	var beach_upper_mesh: CylinderMesh = CylinderMesh.new()
	beach_upper_mesh.top_radius = 0.82
	beach_upper_mesh.bottom_radius = 0.94
	beach_upper_mesh.height = 0.26
	beach_upper_mesh.radial_segments = 14
	beach_upper_mesh.material = _mat_beach_sand
	_finalize_mesh(beach_upper_mesh)

	var sand_shelf_mesh: CylinderMesh = CylinderMesh.new()
	sand_shelf_mesh.top_radius = 0.95
	sand_shelf_mesh.bottom_radius = 1.08
	sand_shelf_mesh.height = 0.18
	sand_shelf_mesh.radial_segments = 14
	sand_shelf_mesh.material = _mat_cliff_sand
	_finalize_mesh(sand_shelf_mesh)

	# Shared smooth pale-gold & warm-cream beach pebbles for softening the sandy shoreline
	var pebble_a_mesh: SphereMesh = SphereMesh.new()
	pebble_a_mesh.radius = 0.11
	pebble_a_mesh.height = 0.11
	pebble_a_mesh.radial_segments = 8
	pebble_a_mesh.rings = 4
	pebble_a_mesh.material = _mat_pebble_a
	_finalize_mesh(pebble_a_mesh)

	var pebble_b_mesh: SphereMesh = SphereMesh.new()
	pebble_b_mesh.radius = 0.085
	pebble_b_mesh.height = 0.085
	pebble_b_mesh.radial_segments = 8
	pebble_b_mesh.rings = 4
	pebble_b_mesh.material = _mat_pebble_b
	_finalize_mesh(pebble_b_mesh)

	for cell_var: Variant in land_set.keys():
		var c: Vector2i = cell_var as Vector2i
		var is_road: bool = road_set.has(c)
		var is_edge: bool = false
		var out_vec: Vector2 = Vector2.ZERO
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not land_set.has(c + dir):
				is_edge = true
				out_vec += Vector2(float(dir.x), float(dir.y))

		var h: int = posmod(c.x * 7 + c.y * 13 + c.x * c.y * 3, 5)
		var z_layer_eps: float = float(posmod(c.x * 3 + c.y * 5, 5)) * 0.0012
		var top_mi: MeshInstance3D = MeshInstance3D.new()
		top_mi.name = "Tile_%d_%d" % [c.x, c.y]
		if is_road:
			top_mi.mesh = road_bed_mesh
			top_mi.position = Vector3(float(c.x), -0.14, float(c.y))
		elif is_edge:
			# Rounded pillowed headland cushion (micro-staggered by <=5mm to prevent coplanar z-fighting)
			if h == 0:
				top_mi.mesh = round_grass_c
			elif h <= 2:
				top_mi.mesh = round_grass_a
			else:
				top_mi.mesh = round_grass_b
			top_mi.position = Vector3(float(c.x), -0.143 - z_layer_eps, float(c.y))
			top_mi.rotation.y = float(h) * 0.45
		else:
			if h == 0:
				top_mi.mesh = grass_mesh_c
			elif h <= 2:
				top_mi.mesh = grass_mesh_a
			else:
				top_mi.mesh = grass_mesh_b
			top_mi.position = Vector3(float(c.x), -0.14, float(c.y))
		terrain_root.add_child(top_mi)

		if is_edge:
			if not is_road:
				var rim_mi: MeshInstance3D = MeshInstance3D.new()
				rim_mi.name = "TurfRim_%d_%d" % [c.x, c.y]
				rim_mi.mesh = grass_rim_mesh
				rim_mi.position = Vector3(float(c.x), -0.25 - z_layer_eps, float(c.y))
				terrain_root.add_child(rim_mi)

			var cliff_mi: MeshInstance3D = MeshInstance3D.new()
			cliff_mi.name = "Cliff_%d_%d" % [c.x, c.y]
			cliff_mi.mesh = cliff_mesh
			cliff_mi.position = Vector3(float(c.x), -0.58 - z_layer_eps, float(c.y))
			cliff_mi.rotation.y = float(h) * 0.5
			terrain_root.add_child(cliff_mi)

			var rock_mi: MeshInstance3D = MeshInstance3D.new()
			rock_mi.name = "Rock_%d_%d" % [c.x, c.y]
			rock_mi.mesh = rock_base_mesh
			rock_mi.position = Vector3(float(c.x), -1.22 - z_layer_eps, float(c.y))
			terrain_root.add_child(rock_mi)

			var beach_mi: MeshInstance3D = MeshInstance3D.new()
			beach_mi.name = "BeachStep_%d_%d" % [c.x, c.y]
			beach_mi.mesh = beach_upper_mesh
			beach_mi.position = Vector3(float(c.x), -1.16 - z_layer_eps, float(c.y))
			terrain_root.add_child(beach_mi)

			var shelf_mi: MeshInstance3D = MeshInstance3D.new()
			shelf_mi.name = "ShoalRim_%d_%d" % [c.x, c.y]
			shelf_mi.mesh = sand_shelf_mesh
			shelf_mi.position = Vector3(float(c.x), -1.35 - z_layer_eps, float(c.y))
			terrain_root.add_child(shelf_mi)

			# Scatter smooth pale-gold beach pebbles along alternating golden sand shores
			if out_vec.length_squared() > 0.01 and (posmod(c.x * 5 + c.y * 11, 3) != 0):
				var out_n: Vector2 = out_vec.normalized()
				var tan_n: Vector2 = Vector2(-out_n.y, out_n.x)
				var pb1: MeshInstance3D = MeshInstance3D.new()
				pb1.name = "BeachPebbleA_%d_%d" % [c.x, c.y]
				pb1.mesh = pebble_a_mesh
				pb1.position = Vector3(float(c.x) + out_n.x * 0.72 + tan_n.x * 0.16, -1.03, float(c.y) + out_n.y * 0.72 + tan_n.y * 0.16)
				pb1.scale = Vector3(1.25, 0.52, 0.95)
				pb1.rotation.y = float(h) * 1.1
				terrain_root.add_child(pb1)

				var pb2: MeshInstance3D = MeshInstance3D.new()
				pb2.name = "BeachPebbleB_%d_%d" % [c.x, c.y]
				pb2.mesh = pebble_b_mesh
				pb2.position = Vector3(float(c.x) + out_n.x * 0.80 - tan_n.x * 0.18, -1.07, float(c.y) + out_n.y * 0.80 - tan_n.y * 0.18)
				pb2.scale = Vector3(1.15, 0.50, 0.88)
				pb2.rotation.y = float(h) * 1.7 + 0.6
				terrain_root.add_child(pb2)

	# Solid rounded interior under-core so no cracks ever appear between rounded coastal skirts
	_add_cylinder(terrain_root, "IslandUnderCore", 4.75, 5.15, 1.25, 16, Vector3(0.0, -0.88, 0.0), _mat_cliff_rock)


func _build_stone_road(road_cells: Array[Vector2i], road_set: Dictionary) -> void:
	var road_root: Node3D = Node3D.new()
	road_root.name = "StoneRoad"
	_built_root.add_child(road_root)

	# Continuous warm-oat mortar / grout underlay (top at y = -0.024) so fine cobblestone seams
	# never expose green grass or dark holes underneath.
	var grout_mesh: BoxMesh = BoxMesh.new()
	grout_mesh.size = Vector3(0.98, 0.056, 0.98)
	grout_mesh.material = _mat_grout
	_finalize_mesh(grout_mesh)

	# Three warm creamy rounded paving stone meshes (bevelled 10-sided cushions, top flush at y = 0.0)
	var stone_a: CylinderMesh = CylinderMesh.new()
	stone_a.top_radius = 0.195
	stone_a.bottom_radius = 0.228
	stone_a.height = 0.032
	stone_a.radial_segments = 10
	stone_a.material = _mat_slab_a
	_finalize_mesh(stone_a)

	var stone_b: CylinderMesh = CylinderMesh.new()
	stone_b.top_radius = 0.188
	stone_b.bottom_radius = 0.220
	stone_b.height = 0.032
	stone_b.radial_segments = 10
	stone_b.material = _mat_slab_b
	_finalize_mesh(stone_b)

	var stone_c: CylinderMesh = CylinderMesh.new()
	stone_c.top_radius = 0.182
	stone_c.bottom_radius = 0.214
	stone_c.height = 0.032
	stone_c.radial_segments = 10
	stone_c.material = _mat_slab_c
	_finalize_mesh(stone_c)

	# Tiny rounded accent pebble nestled inside the cobblestone seam for handcrafted charm
	var seam_pebble: CylinderMesh = CylinderMesh.new()
	seam_pebble.top_radius = 0.072
	seam_pebble.bottom_radius = 0.092
	seam_pebble.height = 0.026
	seam_pebble.radial_segments = 8
	seam_pebble.material = _mat_slab_b
	_finalize_mesh(seam_pebble)

	# Soft rounded edging stones replacing sharp rectangular curbs along exposed road borders
	var edge_cobble: CylinderMesh = CylinderMesh.new()
	edge_cobble.top_radius = 0.060
	edge_cobble.bottom_radius = 0.078
	edge_cobble.height = 0.042
	edge_cobble.radial_segments = 8
	edge_cobble.material = _mat_curb
	_finalize_mesh(edge_cobble)

	var cobble_meshes: Array[CylinderMesh] = [stone_a, stone_b, stone_c]
	var stone_offsets: Array[Vector2] = [
		Vector2(-0.225, -0.225),
		Vector2(0.225, -0.215),
		Vector2(-0.215, 0.225),
		Vector2(0.225, 0.220),
	]
	var edge_t: PackedFloat32Array = PackedFloat32Array([-0.31, 0.0, 0.31])

	for i: int in range(road_cells.size()):
		var c: Vector2i = road_cells[i]
		var cx: float = float(c.x)
		var cz: float = float(c.y)

		var grout_mi: MeshInstance3D = MeshInstance3D.new()
		grout_mi.name = "RoadGrout_%d" % i
		grout_mi.mesh = grout_mesh
		grout_mi.position = Vector3(cx, -0.052, cz)
		road_root.add_child(grout_mi)

		# Four independent rounded creamy paving stones per cell with crisp warm grout seams
		for s: int in range(4):
			var h_idx: int = posmod(i * 5 + s * 3 + c.x * 7 + c.y * 11, 9)
			var st_mi: MeshInstance3D = MeshInstance3D.new()
			st_mi.name = "Cobble_%d_%d" % [i, s]
			st_mi.mesh = cobble_meshes[h_idx % 3]
			var off: Vector2 = stone_offsets[s]
			var jx: float = sin(float(i * 13 + s * 7)) * 0.018
			var jz: float = cos(float(i * 17 + s * 5)) * 0.018
			# Top of each paving stone sits cleanly at y = 0.0 (center -0.016, height 0.032)
			st_mi.position = Vector3(cx + off.x + jx, -0.016, cz + off.y + jz)
			var sx: float = 1.06 + (0.07 if (h_idx % 2 == 0) else -0.04)
			var sz: float = 1.04 + (-0.04 if (h_idx % 2 == 0) else 0.06)
			st_mi.scale = Vector3(sx, 1.0, sz)
			st_mi.rotation.y = sin(float(h_idx) * 1.9) * 0.14
			road_root.add_child(st_mi)

		# Small warm rounded center-seam stone on alternating cells
		if i % 2 == 0:
			var mid_mi: MeshInstance3D = MeshInstance3D.new()
			mid_mi.name = "CobbleMid_%d" % i
			mid_mi.mesh = seam_pebble
			mid_mi.position = Vector3(cx + sin(float(i)) * 0.02, -0.015, cz + cos(float(i)) * 0.02)
			mid_mi.scale = Vector3(1.15, 1.0, 0.92)
			road_root.add_child(mid_mi)

		# Soft rounded border cobbles along edges not connected to another road cell
		if not road_set.has(c + Vector2i(0, -1)):
			for k: int in range(edge_t.size()):
				var cn: MeshInstance3D = MeshInstance3D.new()
				cn.mesh = edge_cobble
				cn.position = Vector3(cx + edge_t[k], -0.008, cz - 0.455)
				cn.scale = Vector3(1.85, 1.0, 0.85)
				road_root.add_child(cn)
		if not road_set.has(c + Vector2i(0, 1)):
			for k: int in range(edge_t.size()):
				var cs: MeshInstance3D = MeshInstance3D.new()
				cs.mesh = edge_cobble
				cs.position = Vector3(cx + edge_t[k], -0.008, cz + 0.455)
				cs.scale = Vector3(1.85, 1.0, 0.85)
				road_root.add_child(cs)
		if not road_set.has(c + Vector2i(-1, 0)):
			for k: int in range(edge_t.size()):
				var cw: MeshInstance3D = MeshInstance3D.new()
				cw.mesh = edge_cobble
				cw.position = Vector3(cx - 0.455, -0.008, cz + edge_t[k])
				cw.scale = Vector3(0.85, 1.0, 1.85)
				road_root.add_child(cw)
		if not road_set.has(c + Vector2i(1, 0)):
			for k: int in range(edge_t.size()):
				var ce: MeshInstance3D = MeshInstance3D.new()
				ce.mesh = edge_cobble
				ce.position = Vector3(cx + 0.455, -0.008, cz + edge_t[k])
				ce.scale = Vector3(0.85, 1.0, 1.85)
				road_root.add_child(ce)


func _build_empty_pads(pads: Array[Vector3]) -> void:
	var pads_root: Node3D = Node3D.new()
	pads_root.name = "BuildPads"
	_built_root.add_child(pads_root)

	# Shared pad meshes: top surface at y = 0.0, max radius 0.415 (<= 0.42), crisp golden '+'
	var outer_mesh: CylinderMesh = CylinderMesh.new()
	outer_mesh.top_radius = 0.395
	outer_mesh.bottom_radius = 0.415
	outer_mesh.height = 0.08
	outer_mesh.radial_segments = 8
	outer_mesh.material = _mat_pad_stone
	_finalize_mesh(outer_mesh)

	var dish_mesh: CylinderMesh = CylinderMesh.new()
	dish_mesh.top_radius = 0.305
	dish_mesh.bottom_radius = 0.305
	dish_mesh.height = 0.012
	dish_mesh.radial_segments = 8
	dish_mesh.material = _mat_pad_dish
	_finalize_mesh(dish_mesh)

	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.295
	ring_mesh.outer_radius = 0.335
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 8
	ring_mesh.material = _mat_gold
	_finalize_mesh(ring_mesh)

	var plus_x_mesh: BoxMesh = BoxMesh.new()
	plus_x_mesh.size = Vector3(0.24, 0.016, 0.056)
	plus_x_mesh.material = _mat_gold
	_finalize_mesh(plus_x_mesh)

	var plus_z_mesh: BoxMesh = BoxMesh.new()
	plus_z_mesh.size = Vector3(0.056, 0.016, 0.24)
	plus_z_mesh.material = _mat_gold
	_finalize_mesh(plus_z_mesh)

	for i: int in range(pads.size()):
		var pad_pos: Vector3 = pads[i]
		var holder: Node3D = Node3D.new()
		holder.name = "Pad%d" % (i + 1)
		holder.position = Vector3(pad_pos.x, 0.0, pad_pos.z)
		pads_root.add_child(holder)

		var outer_mi: MeshInstance3D = MeshInstance3D.new()
		outer_mi.name = "PadRim"
		outer_mi.mesh = outer_mesh
		outer_mi.position = Vector3(0.0, -0.04, 0.0)
		outer_mi.rotation.y = PI / 8.0
		holder.add_child(outer_mi)

		var dish_mi: MeshInstance3D = MeshInstance3D.new()
		dish_mi.name = "PadDish"
		dish_mi.mesh = dish_mesh
		dish_mi.position = Vector3(0.0, -0.002, 0.0)
		dish_mi.rotation.y = PI / 8.0
		holder.add_child(dish_mi)

		var ring_mi: MeshInstance3D = MeshInstance3D.new()
		ring_mi.name = "GoldRing"
		ring_mi.mesh = ring_mesh
		ring_mi.position = Vector3(0.0, -0.001, 0.0)
		ring_mi.scale = Vector3(1.0, 0.38, 1.0)
		holder.add_child(ring_mi)

		var px_mi: MeshInstance3D = MeshInstance3D.new()
		px_mi.name = "GoldPlusX"
		px_mi.mesh = plus_x_mesh
		px_mi.position = Vector3(0.0, 0.008, 0.0)
		holder.add_child(px_mi)

		var pz_mi: MeshInstance3D = MeshInstance3D.new()
		pz_mi.name = "GoldPlusZ"
		pz_mi.mesh = plus_z_mesh
		pz_mi.position = Vector3(0.0, 0.008, 0.0)
		holder.add_child(pz_mi)


func _build_spawn_and_core_landmarks(lane: Array[Vector3]) -> void:
	if lane.is_empty():
		return
	var lm_root: Node3D = Node3D.new()
	lm_root.name = "Landmarks"
	_built_root.add_child(lm_root)

	# 1. Spawn Entrance Gate at lane[0], oriented along initial exit direction
	var spawn_pos: Vector3 = Vector3(lane[0].x, 0.0, lane[0].z)
	var fwd_dir: Vector3 = Vector3.RIGHT
	if lane.size() >= 2:
		var raw_dir: Vector3 = Vector3(lane[1].x - lane[0].x, 0.0, lane[1].z - lane[0].z)
		if raw_dir.length_squared() > 0.001:
			fwd_dir = raw_dir.normalized()
	var right_dir: Vector3 = Vector3.UP.cross(fwd_dir).normalized()

	var gate: Node3D = Node3D.new()
	gate.name = "SpawnGate"
	gate.transform = Transform3D(Basis(right_dir, Vector3.UP, fwd_dir), spawn_pos)
	lm_root.add_child(gate)

	_add_cylinder(gate, "SpawnMedallion", 0.34, 0.37, 0.02, 16, Vector3(0.0, 0.006, 0.0), _mat_pad_dish)
	_add_torus(gate, "SpawnRing", 0.28, 0.32, Vector3(0.0, 0.012, 0.0), Vector3(1.0, 0.35, 1.0), _mat_gold_soft)

	for side: float in [-1.0, 1.0]:
		var tag: String = "L" if side < 0.0 else "R"
		var sx: float = side * 0.43
		_add_box(gate, "GateBase_%s" % tag, Vector3(0.18, 0.16, 0.18), Vector3(sx, 0.08, -0.40), _mat_stone_mid)
		_add_cylinder(gate, "GatePillar_%s" % tag, 0.068, 0.078, 1.08, 8, Vector3(sx, 0.70, -0.40), _mat_stone_light)
		_add_box(gate, "GateCap_%s" % tag, Vector3(0.17, 0.09, 0.17), Vector3(sx, 1.28, -0.40), _mat_timber)

	_add_box(gate, "GateLintel", Vector3(1.12, 0.14, 0.20), Vector3(0.0, 1.39, -0.40), _mat_stone_light)
	_add_box(gate, "GateRoof", Vector3(0.88, 0.09, 0.14), Vector3(0.0, 1.50, -0.40), _mat_terracotta)
	_add_box(gate, "GateCrest", Vector3(0.11, 0.11, 0.11), Vector3(0.0, 1.62, -0.40), _mat_gold, Vector3(0.0, 0.0, deg_to_rad(45.0)))

	# Subtle violet rift veil at rear edge (z = -0.43) keeping walking clearance 100% open
	var veil_mesh: BoxMesh = BoxMesh.new()
	veil_mesh.size = Vector3(0.68, 1.12, 0.035)
	veil_mesh.material = _mat_portal_veil
	var veil_mi: MeshInstance3D = MeshInstance3D.new()
	veil_mi.name = "PortalVeil"
	veil_mi.mesh = _finalize_mesh(veil_mesh)
	veil_mi.position = Vector3(0.0, 0.64, -0.43)
	gate.add_child(veil_mi)
	_portal_veil = veil_mi

	# Warm gate lantern light for night
	_add_night_light(gate, Vector3(0.0, 1.24, -0.22), Color(0.85, 0.62, 1.0), 1.4, 3.8)
	_register_entrance_gate(gate)
	_record_portal_blocker(lane)

	# 2. Star Core Sanctuary: flush receiver medallion at lane[-1], while the elevated altar,
	# crystal, and astrolabe rings sit offset outward onto the open east edge (+1.15, 0, 0)
	# linked back by a luminous energy conduit so Pads 7 & 8 stay 100% unobstructed in Q0..Q3.
	var core_pos: Vector3 = Vector3(lane[lane.size() - 1].x, 0.0, lane[lane.size() - 1].z)
	var outward_dir: Vector3 = Vector3(core_pos.x, 0.0, core_pos.z)
	if outward_dir.length_squared() < 0.01:
		outward_dir = Vector3.RIGHT
	else:
		outward_dir = Vector3(signf(core_pos.x), 0.0, 0.0) if absf(core_pos.x) >= absf(core_pos.z) else Vector3(0.0, 0.0, signf(core_pos.z))
	_build_star_core_sanctuary_at(lm_root, core_pos, outward_dir * 1.15)


func _build_star_core_sanctuary_at(lm_root: Node3D, core_pos: Vector3, altar_offset: Vector3) -> void:
	var shrine: Node3D = Node3D.new()
	shrine.name = "StarCoreSanctuary"
	shrine.position = core_pos
	lm_root.add_child(shrine)

	# Endpoint receiver medallion flush on the road destination (y = 0)
	_add_cylinder(shrine, "CorePlinth", 0.39, 0.43, 0.036, 8, Vector3(0.0, 0.014, 0.0), _mat_pad_dish)
	_add_torus(shrine, "CoreGoldRim", 0.33, 0.38, Vector3(0.0, 0.032, 0.0), Vector3(1.0, 0.4, 1.0), _mat_gold)
	_add_cylinder(shrine, "ReceiverGlow", 0.14, 0.17, 0.025, 12, Vector3(0.0, 0.028, 0.0), _mat_core_crystal)

	# Ground energy channel bar oriented directly from endpoint receiver to outer altar
	var flat_off: Vector3 = Vector3(altar_offset.x, 0.0, altar_offset.z)
	var channel_len: float = maxf(0.2, flat_off.length() - 0.56)
	var channel_mid: Vector3 = flat_off * 0.5 + Vector3(0.0, 0.012, 0.0)
	var channel_yaw: float = atan2(-flat_off.z, flat_off.x)
	_add_box(shrine, "ConduitChannel", Vector3(channel_len, 0.02, 0.10), channel_mid, _mat_gold_soft, Vector3(0.0, channel_yaw, 0.0))

	# Sculpted outer coastal altar pedestal at core_pos + altar_offset
	var altar: Node3D = Node3D.new()
	altar.name = "CoreAltar"
	altar.position = altar_offset
	shrine.add_child(altar)
	var altar_world: Vector3 = core_pos + altar_offset
	_prop_blockers.append(Vector3(altar_world.x, altar_world.z, 0.54))
	_prop_blockers.append(Vector3(core_pos.x + flat_off.x * 0.5, core_pos.z + flat_off.z * 0.5, 0.25))

	_add_cylinder(altar, "AltarBase", 0.35, 0.41, 0.22, 8, Vector3(0.0, 0.11, 0.0), _mat_stone_light, Vector3(0.0, PI / 8.0, 0.0))
	_add_cylinder(altar, "AltarPedestal", 0.26, 0.32, 0.22, 8, Vector3(0.0, 0.32, 0.0), _mat_pad_dish, Vector3(0.0, PI / 8.0, 0.0))
	_add_torus(altar, "AltarGoldCollar", 0.24, 0.29, Vector3(0.0, 0.43, 0.0), Vector3(1.0, 0.45, 1.0), _mat_gold)
	for i: int in range(4):
		var a: float = float(i) * (PI * 0.5) + PI * 0.25
		_add_box(altar, "AltarStud%d" % i, Vector3(0.055, 0.08, 0.055), Vector3(cos(a) * 0.35, 0.24, sin(a) * 0.35), _mat_gold)

	var outer_ring: MeshInstance3D = _add_torus(altar, "AstrolabeOuter", 0.31, 0.345, Vector3(0.0, 0.96, 0.0), Vector3.ONE, _mat_gold)
	outer_ring.rotation = Vector3(deg_to_rad(60.0), 0.0, deg_to_rad(18.0))
	_core_ring_outer = outer_ring

	var inner_ring: MeshInstance3D = _add_torus(altar, "AstrolabeInner", 0.22, 0.248, Vector3(0.0, 0.96, 0.0), Vector3.ONE, _mat_gold_soft)
	inner_ring.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(25.0), 0.0)
	_core_ring_inner = inner_ring

	var crystal: MeshInstance3D = _add_box(altar, "StarCoreCrystal", Vector3(0.28, 0.44, 0.28),
		Vector3(0.0, 0.96, 0.0), _mat_core_crystal, Vector3(deg_to_rad(35.0), deg_to_rad(45.0), deg_to_rad(35.0)))
	_core_crystal = crystal
	_core_base_y = 0.96

	# Slanted luminous energy beam linking the elevated crystal directly back to the road endpoint
	var beam_start: Vector3 = altar_offset + Vector3(0.0, 0.90, 0.0)
	var beam_end: Vector3 = Vector3(0.0, 0.05, 0.0)
	var beam_vec: Vector3 = beam_end - beam_start
	var beam_len: float = beam_vec.length()
	var beam_dir: Vector3 = beam_vec.normalized()
	var beam_up: Vector3 = beam_dir
	var beam_ref: Vector3 = Vector3.FORWARD if absf(beam_up.z) < 0.9 else Vector3.RIGHT
	var beam_right: Vector3 = beam_up.cross(beam_ref).normalized()
	var beam_fwd: Vector3 = beam_right.cross(beam_up).normalized()

	var beam_mesh: CylinderMesh = CylinderMesh.new()
	beam_mesh.top_radius = 0.036
	beam_mesh.bottom_radius = 0.052
	beam_mesh.height = beam_len
	beam_mesh.radial_segments = 8
	beam_mesh.material = _mat_core_beam
	var beam_mi: MeshInstance3D = MeshInstance3D.new()
	beam_mi.name = "StarEnergyBeam"
	beam_mi.mesh = _finalize_mesh(beam_mesh)
	beam_mi.transform = Transform3D(Basis(beam_right, beam_up, beam_fwd), (beam_start + beam_end) * 0.5)
	shrine.add_child(beam_mi)
	_core_beam = beam_mi

	_add_night_light(altar, Vector3(0.0, 1.02, 0.0), Color(0.38, 0.85, 1.0), 2.3, 5.4)
	_add_night_light(shrine, Vector3(0.0, 0.35, 0.0), Color(0.38, 0.85, 1.0), 1.1, 3.0)


func _build_roadside_lanterns(lane: Array[Vector3], road_set: Dictionary, pad_set: Dictionary) -> void:
	var lamps_root: Node3D = Node3D.new()
	lamps_root.name = "NightLanterns"
	_built_root.add_child(lamps_root)

	# Place slim coastal wooden-and-gold lanterns beside key bends (strictly off road, pad & altar tiles)
	var candidate_spots: Array[Vector3] = [
		Vector3(-2.65, 0.0, 0.65),
		Vector3(-2.65, 0.0, -3.65),
		Vector3(1.65, 0.0, -3.65),
		Vector3(0.35, 0.0, 1.65),
		Vector3(3.65, 0.0, 3.65),
		Vector3(3.65, 0.0, -1.55),
	]
	if lane.size() >= 2:
		var spawn_side: Vector3 = Vector3(lane[0].x, 0.0, lane[0].z) + Vector3(0.0, 0.0, -0.72)
		candidate_spots.append(spawn_side)

	var placed: int = 0
	for pos: Vector3 in candidate_spots:
		var cell: Vector2i = Vector2i(roundi(pos.x), roundi(pos.z))
		if road_set.has(cell) or pad_set.has(cell):
			continue
		if absi(cell.x) + absi(cell.y) > 7:
			continue
		var lamp: Node3D = Node3D.new()
		lamp.name = "PathLantern%d" % placed
		lamp.position = pos
		lamp.rotation.y = float(placed) * 1.15
		lamps_root.add_child(lamp)

		# Playful cozy crook-neck coastal lantern post with hanging glowing orb & witch-hat cap
		_add_cylinder(lamp, "GroundShadow", 0.13, 0.13, 0.006, 10, Vector3(0.0, 0.005, 0.0), _mat_shadow_disc)
		_add_sphere(lamp, "LampBasePebble", 0.088, Vector3(0.0, 0.036, 0.0), _mat_stone_mid)
		_add_cylinder(lamp, "LampPost", 0.025, 0.036, 0.60, 7, Vector3(0.0, 0.33, 0.0), _mat_timber_dark, Vector3(0.0, 0.0, deg_to_rad(-4.0)))
		# Cute wooden crook arm overhanging the glowing teardrop lantern
		_add_cylinder(lamp, "LampArm", 0.018, 0.022, 0.18, 6, Vector3(0.065, 0.62, 0.0), _mat_timber, Vector3(0.0, 0.0, deg_to_rad(78.0)))
		_add_sphere(lamp, "LampArmKnob", 0.026, Vector3(-0.025, 0.64, 0.0), _mat_gold_soft)
		_add_cylinder(lamp, "LampHook", 0.010, 0.010, 0.06, 6, Vector3(0.13, 0.585, 0.0), _mat_gold_soft)
		_add_sphere(lamp, "LampGlowOrb", 0.072, Vector3(0.13, 0.505, 0.0), _lantern_glow_mat)
		_add_cylinder(lamp, "LampCap", 0.018, 0.105, 0.065, 8, Vector3(0.13, 0.57, 0.0), _mat_timber_dark)
		_add_sphere(lamp, "LampCapFinial", 0.022, Vector3(0.13, 0.612, 0.0), _mat_gold)
		_add_night_light(lamp, Vector3(0.13, 0.52, 0.0), Color(1.0, 0.72, 0.30), 1.85, 4.4)
		_prop_blockers.append(Vector3(pos.x, pos.z, 0.16))
		placed += 1


func _build_meadow_flora_and_shore_props(land_set: Dictionary, road_set: Dictionary, pad_set: Dictionary) -> void:
	var flora_root: Node3D = Node3D.new()
	flora_root.name = "MeadowFlora"
	_built_root.add_child(flora_root)

	# Stylized coastal pines & playful puff-cloud trees strictly on empty perimeter grass cells
	# (never on roads, pads, east Star Core altar, or blocking central sightlines).
	var tree_candidates: Array[Vector2i] = [
		Vector2i(-4, -2),
		Vector2i(-3, -4),
		Vector2i(-1, -5),
		Vector2i(2, -4),
		Vector2i(3, -3),
		Vector2i(4, -2),
		Vector2i(-4, 2),
		Vector2i(-3, 4),
		Vector2i(-1, 5),
		Vector2i(2, 5),
		Vector2i(4, 3),
		Vector2i(5, -1),
	]
	var tree_idx: int = 0
	for tc: Vector2i in tree_candidates:
		if not land_set.has(tc) or road_set.has(tc) or pad_set.has(tc):
			continue
		var clear_of_pads: bool = true
		for pad_var: Variant in pad_set.keys():
			var pc: Vector2i = pad_var as Vector2i
			if pc == tc:
				clear_of_pads = false
				break
		if not clear_of_pads:
			continue

		var tree: Node3D = Node3D.new()
		tree.name = "CoastalTree%d" % tree_idx
		# Slight deterministic offset within cell for organic diorama feel
		var ox: float = sin(float(tree_idx) * 2.3) * 0.14
		var oz: float = cos(float(tree_idx) * 1.9) * 0.14
		tree.position = Vector3(float(tc.x) + ox, 0.0, float(tc.y) + oz)
		tree.rotation.y = float(tree_idx) * 1.15
		flora_root.add_child(tree)
		_prop_blockers.append(Vector3(tree.position.x, tree.position.z, 0.32))

		var leaf_mat: StandardMaterial3D = _mat_foliage_a if (tree_idx % 2 == 0) else _mat_foliage_b
		var lean: float = deg_to_rad(5.5 if (tree_idx % 2 == 0) else -4.5)
		# Subtle contact shadow disc anchoring every tree onto the meadow
		_add_cylinder(tree, "GroundShadow", 0.25, 0.25, 0.008, 12, Vector3(0.0, 0.006, 0.0), _mat_shadow_disc)
		if tree_idx % 3 == 0:
			# Plump cozy storybook pine with bouncy rounded tiers & cute tip bobble
			_add_cylinder(tree, "Trunk", 0.052, 0.075, 0.28, 7, Vector3(0.0, 0.13, 0.0), _mat_timber_dark, Vector3(0.0, 0.0, lean * 0.6))
			_add_cylinder(tree, "CanopyLow", 0.08, 0.29, 0.30, 9, Vector3(0.0, 0.36, 0.0), leaf_mat)
			_add_cylinder(tree, "CanopyMid", 0.06, 0.22, 0.26, 9, Vector3(0.015, 0.56, 0.0), _mat_foliage_b)
			_add_sphere(tree, "CanopyBobble", 0.085, Vector3(0.025, 0.72, 0.0), _mat_foliage_c)
		else:
			# Playful puff-cloud coastal tree with triple bouncy foliage puffs & tiny blossom buds
			_add_cylinder(tree, "Trunk", 0.048, 0.068, 0.28, 7, Vector3(0.0, 0.13, 0.0), _mat_timber, Vector3(0.0, 0.0, lean))
			_add_sphere(tree, "CrownMain", 0.215, Vector3(0.02, 0.42, 0.0), leaf_mat)
			_add_sphere(tree, "CrownPuffA", 0.155, Vector3(0.14, 0.34, 0.08), _mat_foliage_b)
			_add_sphere(tree, "CrownPuffB", 0.135, Vector3(-0.12, 0.37, -0.09), _mat_foliage_c)
			if tree_idx % 2 == 1:
				_add_sphere(tree, "CrownBlossomA", 0.032, Vector3(0.11, 0.47, 0.12), _mat_flower_cream)
				_add_sphere(tree, "CrownBlossomB", 0.028, Vector3(-0.08, 0.46, 0.10), _mat_flower_coral)
		tree_idx += 1

	# Shared low-poly meshes for clustered round bushes & tiny meadow daisies (zero draw bloat)
	var bush_big_mesh: SphereMesh = SphereMesh.new()
	bush_big_mesh.radius = 0.115
	bush_big_mesh.height = 0.19
	bush_big_mesh.radial_segments = 10
	bush_big_mesh.rings = 5
	bush_big_mesh.material = _mat_foliage_b
	_finalize_mesh(bush_big_mesh)

	var bush_mid_mesh: SphereMesh = SphereMesh.new()
	bush_mid_mesh.radius = 0.088
	bush_mid_mesh.height = 0.145
	bush_mid_mesh.radial_segments = 8
	bush_mid_mesh.rings = 4
	bush_mid_mesh.material = _mat_foliage_a
	_finalize_mesh(bush_mid_mesh)

	var bush_bright_mesh: SphereMesh = SphereMesh.new()
	bush_bright_mesh.radius = 0.072
	bush_bright_mesh.height = 0.12
	bush_bright_mesh.radial_segments = 8
	bush_bright_mesh.rings = 4
	bush_bright_mesh.material = _mat_foliage_c
	_finalize_mesh(bush_bright_mesh)

	var daisy_center_mesh: SphereMesh = SphereMesh.new()
	daisy_center_mesh.radius = 0.024
	daisy_center_mesh.height = 0.020
	daisy_center_mesh.radial_segments = 6
	daisy_center_mesh.rings = 3
	daisy_center_mesh.material = _mat_sunflower
	_finalize_mesh(daisy_center_mesh)

	var daisy_petal_mesh: SphereMesh = SphereMesh.new()
	daisy_petal_mesh.radius = 0.022
	daisy_petal_mesh.height = 0.016
	daisy_petal_mesh.radial_segments = 6
	daisy_petal_mesh.rings = 3
	daisy_petal_mesh.material = _mat_flower_cream
	_finalize_mesh(daisy_petal_mesh)

	var coral_petal_mesh: SphereMesh = SphereMesh.new()
	coral_petal_mesh.radius = 0.022
	coral_petal_mesh.height = 0.016
	coral_petal_mesh.radial_segments = 6
	coral_petal_mesh.rings = 3
	coral_petal_mesh.material = _mat_flower_coral
	_finalize_mesh(coral_petal_mesh)

	# Cozy clustered round bushes & scattered miniature daisies tucked along outer rim
	# (leaving broad interior meadow tiles clear for Sunlit Spirit Farm placement)
	var tuft_cells: Array[Vector2i] = [
		Vector2i(-5, -1), Vector2i(-5, 0), Vector2i(-5, 1),
		Vector2i(-2, -5), Vector2i(0, -5), Vector2i(2, -5),
		Vector2i(5, 1), Vector2i(4, 2),
		Vector2i(-2, 5), Vector2i(0, 5), Vector2i(1, 5), Vector2i(3, 4),
	]
	for i: int in range(tuft_cells.size()):
		var c: Vector2i = tuft_cells[i]
		if not land_set.has(c) or road_set.has(c) or pad_set.has(c) or c == Vector2i(4, 0):
			continue
		var tuft: Node3D = Node3D.new()
		tuft.name = "MeadowTuft%d" % i
		var ox: float = sin(float(i) * 3.1) * 0.22
		var oz: float = cos(float(i) * 2.7) * 0.22
		tuft.position = Vector3(float(c.x) + ox, 0.0, float(c.y) + oz)
		tuft.rotation.y = float(i) * 0.95
		flora_root.add_child(tuft)
		_prop_blockers.append(Vector3(tuft.position.x, tuft.position.z, 0.24))

		# Three plump clustered mini round shrubs
		var b1: MeshInstance3D = MeshInstance3D.new()
		b1.mesh = bush_big_mesh
		b1.position = Vector3(0.0, 0.068, 0.0)
		tuft.add_child(b1)

		var b2: MeshInstance3D = MeshInstance3D.new()
		b2.mesh = bush_mid_mesh
		b2.position = Vector3(0.10, 0.052, 0.055)
		tuft.add_child(b2)

		var b3: MeshInstance3D = MeshInstance3D.new()
		b3.mesh = bush_bright_mesh
		b3.position = Vector3(-0.085, 0.048, 0.065)
		tuft.add_child(b3)

		# Delicate scattered little daisies (golden center + 4 tiny cream/coral petals)
		if i % 2 == 0:
			var petal_m: SphereMesh = daisy_petal_mesh if (i % 6 != 4) else coral_petal_mesh
			for d: int in range(2):
				var dx: float = 0.16 if d == 0 else -0.15
				var dz: float = -0.11 if d == 0 else 0.14
				var center_mi: MeshInstance3D = MeshInstance3D.new()
				center_mi.mesh = daisy_center_mesh
				center_mi.position = Vector3(dx, 0.022, dz)
				tuft.add_child(center_mi)
				for p_idx: int in range(4):
					var ang: float = float(p_idx) * (PI * 0.5) + float(d) * 0.4
					var p_mi: MeshInstance3D = MeshInstance3D.new()
					p_mi.mesh = petal_m
					p_mi.position = Vector3(dx + cos(ang) * 0.026, 0.016, dz + sin(ang) * 0.026)
					tuft.add_child(p_mi)

	# Smooth rounded coastal boulders & beach pebbles down in the shallow turquoise water
	var shore_rocks: Array[Vector3] = [
		Vector3(-5.8, -1.25, -3.5),
		Vector3(5.6, -1.26, -3.8),
		Vector3(-5.7, -1.26, 3.6),
		Vector3(5.8, -1.25, 3.2),
		Vector3(-1.2, -1.26, 5.9),
	]
	for i: int in range(shore_rocks.size()):
		var rp: Vector3 = shore_rocks[i]
		var rock_a: MeshInstance3D = _add_sphere(flora_root, "ShoalRock%d" % i, 0.36, rp + Vector3(0.0, -0.02, 0.0), _mat_cliff_rock)
		rock_a.scale = Vector3(1.18, 0.72, 1.02)
		rock_a.rotation.y = float(i) * 0.9
		var rock_b: MeshInstance3D = _add_sphere(flora_root, "ShoalRockSub%d" % i, 0.21, rp + Vector3(0.32, -0.07, 0.18), _mat_pebble_a)
		rock_b.scale = Vector3(1.22, 0.58, 0.95)


func _build_farm_model(lv: int) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "SunlitFarmLv%d" % lv

	# Cozy bevelled miniature farmstead terrace (strictly radius <= 0.44, foot origin y = 0)
	var base_w: float = 0.56 if lv == 1 else (0.58 if lv == 2 else 0.60)
	var rim_mat: StandardMaterial3D = _mat_timber if lv == 1 else (_mat_stone_light if lv == 2 else _mat_gold_soft)
	_add_cylinder(root, "GroundShadow", 0.39, 0.39, 0.006, 12, Vector3(0.0, 0.004, 0.0), _mat_shadow_disc)
	_add_box(root, "PlanterFrame", Vector3(base_w, 0.095, base_w), Vector3(0.0, 0.048, 0.0), rim_mat)
	_add_box(root, "PlanterBaseLip", Vector3(base_w + 0.022, 0.036, base_w + 0.022), Vector3(0.0, 0.018, 0.0), _mat_timber_dark)
	_add_box(root, "SoilBed", Vector3(base_w - 0.10, 0.085, base_w - 0.10), Vector3(0.0, 0.064, 0.0), _mat_soil)

	var bed := preload("res://scenes/main/sunflower_bed.gd").new()
	bed.name = "SunflowerBed"
	bed.plant(lv)
	root.add_child(bed)

	if lv == 1:
		# Cozy miniature red-roofed grain barn & wooden water pail
		_add_box(root, "MiniBarnBody", Vector3(0.16, 0.16, 0.16), Vector3(-0.16, 0.17, 0.16), _mat_stone_light)
		_add_cylinder(root, "MiniBarnRoof", 0.02, 0.135, 0.11, 4, Vector3(-0.16, 0.295, 0.16), _mat_terracotta, Vector3(0.0, PI * 0.25, 0.0))
		_add_box(root, "BarnDoor", Vector3(0.066, 0.104, 0.018), Vector3(-0.16, 0.156, 0.240), _mat_timber_dark)
		_add_box(root, "BarnWindow", Vector3(0.012, 0.062, 0.060), Vector3(-0.079, 0.185, 0.16), _mat_gold_soft)
		_add_box(root, "RoofSpine", Vector3(0.033, 0.032, 0.14), Vector3(-0.16, 0.326, 0.16), _mat_terracotta)
		_add_cylinder(root, "WaterPail", 0.058, 0.048, 0.10, 8, Vector3(0.18, 0.14, -0.17), _mat_timber_dark)
		_add_cylinder(root, "PailWater", 0.045, 0.045, 0.008, 8, Vector3(0.18, 0.192, -0.17), _make_matte_mat(Color("#61cacf"), 0.32))
	elif lv == 2:
		# Charming corner coastal windmill tower with terracotta cap & spinning canvas sails
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_add_box(root, "CornerCap_%d_%d" % [int(sx), int(sz)], Vector3(0.072, 0.115, 0.072),
					Vector3(sx * 0.27, 0.06, sz * 0.27), _mat_gold_soft)
		_add_cylinder(root, "MillTower", 0.068, 0.102, 0.44, 8, Vector3(0.19, 0.31, -0.19), _mat_stone_light)
		_add_cylinder(root, "MillCap", 0.022, 0.095, 0.11, 8, Vector3(0.19, 0.57, -0.19), _mat_terracotta)
		var rotor: SpinnerDecor = SpinnerDecor.new()
		rotor.name = "WindmillBlades"
		rotor.axis = Vector3(0.0, 0.0, 1.0)
		rotor.speed = 2.2
		rotor.position = Vector3(0.19, 0.50, -0.10)
		root.add_child(rotor)
		for i in 4:
			var angle := i * PI * 0.5
			var arm := Vector3.UP.rotated(Vector3.BACK, angle)
			_add_box(rotor, "Spar%d" % i, Vector3(0.021, 0.15, 0.014), arm * 0.075, _mat_timber_dark, Vector3(0, 0, angle))
			_add_box(rotor, "Sail%d" % i, Vector3(0.056, 0.112, 0.017), arm * 0.105 + Vector3.BACK * 0.009, _mat_flower_cream, Vector3(0, 0, angle))
			_add_box(rotor, "SailTip%d" % i, Vector3(0.056, 0.025, 0.017), arm * 0.14 + Vector3.BACK * 0.011, _mat_terracotta, Vector3(0, 0, angle))
		_add_sphere(rotor, "Hub", 0.032, Vector3.ZERO, _mat_gold)
	else:
		# Lv.3 Grand Solar Spirit Pavilion floating above golden harvest with spinning sun wheel
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var corner := Vector3(sx * 0.257, 0.095, sz * 0.257)
				_add_cylinder(root, "GoldPillar_%d_%d" % [int(sx), int(sz)], 0.036, 0.050, 0.15, 8, corner, _mat_gold_soft)
				_add_sphere(root, "GoldStud_%d_%d" % [int(sx), int(sz)], 0.044, corner + Vector3.UP * 0.067, _mat_gold)
		_add_torus(root, "SolarHalo", 0.20, 0.245, Vector3(0.0, 0.54, 0.0), Vector3(1.0, 0.48, 1.0), _mat_gold)
		var sun_orb: SpinnerDecor = SpinnerDecor.new()
		sun_orb.name = "SolarDialOrb"
		sun_orb.axis = Vector3.UP
		sun_orb.speed = 1.6
		sun_orb.position = Vector3(0.0, 0.69, 0.0)
		root.add_child(sun_orb)
		_add_sphere(sun_orb, "SunPearl", 0.095, Vector3.ZERO, _mat_sunflower)
		_add_sphere(sun_orb, "OrbitBead", 0.030, Vector3(0.153, 0.0, 0.0), _mat_flower_cream)
		_add_sphere(sun_orb, "OrbitTwin", 0.026, Vector3(-0.153, 0.0, 0.0), _mat_flower_cream)
		_add_torus(sun_orb, "SunOrbitRing", 0.14, 0.165, Vector3.ZERO, Vector3(1.0, 0.45, 1.0), _mat_gold)

	return root


func _build_arrow_tower_model(lv: int) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "GaleArrowTowerLv%d" % lv

	var mat_sapphire: StandardMaterial3D = _make_matte_mat(Color(0.20, 0.52, 0.78, 1.0), 0.74)
	var mat_sapphire_lit: StandardMaterial3D = _make_matte_mat(Color(0.32, 0.68, 0.90, 1.0), 0.70)
	var mat_cream_wall: StandardMaterial3D = _make_matte_mat(Color(0.93, 0.88, 0.78, 1.0), 0.84)

	var base_r: float = 0.35 if lv == 1 else (0.39 if lv == 2 else 0.43)
	var shaft_top_r: float = 0.20 if lv == 1 else (0.22 if lv == 2 else 0.24)
	var shaft_bot_r: float = 0.26 if lv == 1 else (0.29 if lv == 2 else 0.32)

	# Octagonal limestone base plinth & golden waist trim (y = 0 .. 0.17, radius <= 0.43)
	_add_cylinder(root, "GroundShadow", base_r + 0.02, base_r + 0.02, 0.006, 12, Vector3(0.0, 0.004, 0.0), _mat_shadow_disc)
	_add_cylinder(root, "BasePlinth", base_r - 0.04, base_r, 0.14, 8, Vector3(0.0, 0.07, 0.0), _mat_stone_light, Vector3(0.0, PI / 8.0, 0.0))
	_add_cylinder(root, "BaseBand", base_r - 0.05, base_r - 0.03, 0.048, 8, Vector3(0.0, 0.155, 0.0), _mat_timber if lv == 1 else _mat_gold, Vector3(0.0, PI / 8.0, 0.0))

	# Main tapered cream-stone watchtower shaft (y = 0.17 .. 0.72) + arched embrasure windows
	var shaft_mat: StandardMaterial3D = mat_cream_wall if lv >= 2 else _mat_stone_light
	_add_cylinder(root, "TowerShaft", shaft_top_r, shaft_bot_r, 0.56, 8, Vector3(0.0, 0.45, 0.0), shaft_mat, Vector3(0.0, PI / 8.0, 0.0))
	Gale.dress(root, lv, shaft_bot_r, shaft_top_r)

	if lv == 1:
		# Cozy timber framing + cute compact sapphire eaves collar below y = 1.0 crystal
		for i: int in range(4):
			var a: float = float(i) * (PI * 0.5) + PI * 0.25
			_add_box(root, "TimberStrut%d" % i, Vector3(0.055, 0.48, 0.065), Vector3(sin(a) * 0.22, 0.42, cos(a) * 0.22), _mat_timber, Vector3(0.0, a, 0.0))
		_add_cylinder(root, "ParapetDeck", 0.30, 0.24, 0.10, 8, Vector3(0.0, 0.76, 0.0), _mat_timber_dark, Vector3(0.0, PI / 8.0, 0.0))
		_add_cylinder(root, "SapphireRoofEave", 0.17, 0.33, 0.15, 8, Vector3(0.0, 0.87, 0.0), mat_sapphire, Vector3(0.0, PI / 8.0, 0.0))
		_add_torus(root, "RoofGoldTrim", 0.27, 0.32, Vector3(0.0, 0.80, 0.0), Vector3(1.0, 0.48, 1.0), _mat_gold_soft)
	elif lv == 2:
		# Terracotta buttresses + rich sapphire turret eaves + playful fluttering coral pennant
		for i: int in range(4):
			var a: float = float(i) * (PI * 0.5) + PI * 0.25
			_add_box(root, "StoneButtress%d" % i, Vector3(0.072, 0.50, 0.095), Vector3(sin(a) * 0.25, 0.42, cos(a) * 0.25), _mat_terracotta, Vector3(0.0, a, 0.0))
		_add_cylinder(root, "BelfryCrown", 0.33, 0.24, 0.11, 8, Vector3(0.0, 0.76, 0.0), _mat_pad_dish, Vector3(0.0, PI / 8.0, 0.0))
		_add_cylinder(root, "SapphireEaveLv2", 0.19, 0.36, 0.16, 8, Vector3(0.0, 0.875, 0.0), mat_sapphire_lit, Vector3(0.0, PI / 8.0, 0.0))
		_add_torus(root, "CrownGoldRing", 0.29, 0.35, Vector3(0.0, 0.81, 0.0), Vector3(1.0, 0.52, 1.0), _mat_gold)
		for i: int in range(4):
			var a: float = float(i) * (PI * 0.5) + PI * 0.25
			_add_cylinder(root, "TurretFin%d" % i, 0.018, 0.032, 0.125, 6, Vector3(sin(a) * 0.23, 0.907, cos(a) * 0.23), _mat_gold)
	else:
		# Lv.3 Apex Dual-Volley Star-Gale Spire: gilded ribs + royal sapphire crown + twin bow limbs
		for i: int in range(4):
			var a: float = float(i) * (PI * 0.5) + PI * 0.25
			_add_box(root, "ApexButtress%d" % i, Vector3(0.082, 0.54, 0.11), Vector3(sin(a) * 0.27, 0.43, cos(a) * 0.27), _mat_terracotta, Vector3(0.0, a, 0.0))
			_add_box(root, "ApexGoldTrim%d" % i, Vector3(0.04, 0.44, 0.04), Vector3(sin(a) * 0.325, 0.41, cos(a) * 0.325), _mat_gold, Vector3(0.0, a, 0.0))
		_add_cylinder(root, "ApexCrown", 0.36, 0.26, 0.12, 8, Vector3(0.0, 0.77, 0.0), _mat_pad_dish, Vector3(0.0, PI / 8.0, 0.0))
		_add_cylinder(root, "SapphireCrownLv3", 0.21, 0.38, 0.16, 8, Vector3(0.0, 0.88, 0.0), mat_sapphire_lit, Vector3(0.0, PI / 8.0, 0.0))
		_add_torus(root, "ApexGoldRing", 0.32, 0.38, Vector3(0.0, 0.82, 0.0), Vector3(1.0, 0.55, 1.0), _mat_gold)
		_add_torus(root, "StarHaloLv3", 0.22, 0.255, Vector3(0.0, 0.957, 0.0), Vector3(1.0, 0.45, 1.0), _mat_gold)
		for i: int in range(4):
			var a: float = float(i) * (PI * 0.5) + PI * 0.25
			_add_cylinder(root, "ApexSpireFin%d" % i, 0.02, 0.038, 0.152, 6, Vector3(sin(a) * 0.25, 0.91, cos(a) * 0.25), _mat_gold)

	# Radiant emitter crystal centered strictly at y = 1.0 (matches firing height 1.0)
	var crystal_sz: float = 0.145 if lv == 1 else (0.17 if lv == 2 else 0.195)
	_add_box(root, "EmitterCrystal", Vector3(crystal_sz, crystal_sz, crystal_sz), Vector3(0.0, 1.0, 0.0),
		_mat_tower_crystal, Vector3(deg_to_rad(45.0), deg_to_rad(45.0), 0.0))

	var muzzle: Marker3D = Marker3D.new()
	muzzle.name = "MuzzlePoint"
	muzzle.position = Vector3(0.0, 1.0, 0.0)
	root.add_child(muzzle)

	return root


func _build_slime_model() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "EnemySlime"

	var anim: EnemyWalkAnimator = EnemyWalkAnimator.new()
	anim.name = "Rig"
	anim.style = &"slime"
	# Keep the compact landing pose legible above a high stair cheek.
	# The sole stays at the origin and the actor's path and size are untouched.
	anim.scale = Vector3.ONE * 1.1
	root.add_child(anim)

	var shadow_disc: MeshInstance3D = _add_cylinder(anim, "ShadowDisc", 0.23, 0.24, 0.016, 14, Vector3(0.0, 0.01, 0.0), _mat_shadow_disc)

	# Anchor BodyPivot at y = 0.0 so squash & stretch always pivots cleanly on the road sole!
	var body_pivot: Node3D = Node3D.new()
	body_pivot.name = "BodyPivot"
	body_pivot.position = Vector3(0.0, 0.0, 0.0)
	anim.add_child(body_pivot)

	var mat_violet: StandardMaterial3D = _make_matte_mat(Color(0.56, 0.26, 0.94, 0.88), 0.26)
	mat_violet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mat_core: StandardMaterial3D = _make_emissive_mat(Color(0.84, 0.74, 1.0, 1.0), Color(0.72, 0.54, 1.0, 1.0), 0.95, 0.24)
	var mat_eye: StandardMaterial3D = _make_emissive_mat(Color(1.0, 0.95, 0.70, 1.0), Color(1.0, 0.82, 0.32, 1.0), 1.05, 0.22)
	var mat_glint: StandardMaterial3D = _make_emissive_mat(Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 0.98, 0.92, 1.0), 0.70, 0.16)
	var mat_cheek := _make_matte_mat(Color("#ff92b7"), 0.65)
	var iris := _make_matte_mat(Color("#2d124d"), 0.24)

	var dome: MeshInstance3D = _add_sphere(body_pivot, "SlimeDome", 0.22, Vector3(0.0, 0.195, 0.0), mat_violet)
	dome.scale = Vector3(1.14, 0.88, 1.14)
	# Luminous star-jelly core glowing inside + bouncing top bubble, bright catchlights & rosy cheeks
	_add_box(body_pivot, "InnerStarCore", Vector3(0.11, 0.11, 0.11), Vector3(0.0, 0.195, 0.01), mat_core, Vector3(0.7, 0.7, 0.0))
	_add_sphere(body_pivot, "SlimeCrown", 0.088, Vector3(0.0, 0.375, 0.02), mat_core)
	for dir: float in [-1.0, 1.0]:
		var side := "L" if dir < 0 else "R"
		var eye := Vector3(dir * 0.087, 0.251, -0.215)
		_add_sphere(body_pivot, "Eye" + side, 0.044, eye, mat_eye)
		_add_sphere(body_pivot, "Iris" + side, 0.032, eye + Vector3(dir * 0.003, 0.007, -0.023), iris)
		_add_sphere(body_pivot, "EyeGlint" + side, 0.012, eye + Vector3(-0.006, 0.024, -0.048), mat_glint)
		_add_sphere(body_pivot, "Cheek" + side, 0.026, Vector3(0.143 * dir, 0.210, -0.20), mat_cheek)
	_add_sphere(body_pivot, "Pout", 0.021, Vector3(0, 0.207, -0.241), iris)

	anim.body_pivot = body_pivot
	anim.shadow_disc = shadow_disc
	return root


func _build_goblin_model() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "EnemyGoblin"

	var anim: EnemyWalkAnimator = EnemyWalkAnimator.new()
	anim.name = "Rig"
	anim.style = &"goblin"
	root.add_child(anim)

	var shadow_disc: MeshInstance3D = _add_cylinder(anim, "ShadowDisc", 0.21, 0.22, 0.016, 14, Vector3(0.0, 0.01, 0.0), _mat_shadow_disc)

	var mat_boot: StandardMaterial3D = _make_matte_mat(Color(0.24, 0.16, 0.14, 1.0), 0.84)
	var mat_tunic: StandardMaterial3D = _make_matte_mat(Color(0.88, 0.22, 0.22, 1.0), 0.70)
	var mat_skin: StandardMaterial3D = _make_matte_mat(Color(0.46, 0.72, 0.30, 1.0), 0.72)
	var mat_eye: StandardMaterial3D = _make_emissive_mat(Color(1.0, 0.86, 0.36, 1.0), Color(1.0, 0.66, 0.18, 1.0), 1.0, 0.25)
	var mat_pupil: StandardMaterial3D = _make_matte_mat(Color(0.14, 0.10, 0.08, 1.0), 0.25)
	var mat_blade: StandardMaterial3D = _make_matte_mat(Color(0.90, 0.93, 0.96, 1.0), 0.34)

	# Foot sole flush on road (radius 0.062 * 0.72 = 0.0446 -> center y = 0.046)
	var left_foot: MeshInstance3D = _add_sphere(anim, "LeftFoot", 0.062, Vector3(-0.085, 0.046, 0.0), mat_boot)
	left_foot.scale = Vector3(0.85, 0.72, 1.25)
	var right_foot: MeshInstance3D = _add_sphere(anim, "RightFoot", 0.062, Vector3(0.085, 0.046, 0.0), mat_boot)
	right_foot.scale = Vector3(0.85, 0.72, 1.25)

	var body_pivot: Node3D = Node3D.new()
	body_pivot.name = "TorsoPivot"
	body_pivot.position = Vector3(0.0, 0.14, 0.0)
	anim.add_child(body_pivot)

	_add_cylinder(body_pivot, "Tunic", 0.118, 0.18, 0.30, 8, Vector3(0.0, 0.15, 0.0), mat_tunic)
	_add_torus(body_pivot, "Belt", 0.14, 0.175, Vector3(0.0, 0.06, 0.0), Vector3(1.0, 0.45, 1.0), _mat_gold)
	# Playful fluttering crimson scarf tail (+Z)
	_add_box(body_pivot, "ScarfTail", Vector3(0.11, 0.18, 0.04), Vector3(0.0, 0.22, 0.15), mat_tunic, Vector3(deg_to_rad(28.0), 0.0, 0.0))

	var left_arm: Node3D = Node3D.new()
	left_arm.name = "LeftArm"
	left_arm.position = Vector3(-0.16, 0.24, 0.0)
	body_pivot.add_child(left_arm)
	_add_cylinder(left_arm, "ArmMesh", 0.036, 0.042, 0.20, 6, Vector3(0.0, -0.09, 0.0), mat_skin)

	var right_arm: Node3D = Node3D.new()
	right_arm.name = "RightArm"
	right_arm.position = Vector3(0.16, 0.24, 0.0)
	body_pivot.add_child(right_arm)
	_add_cylinder(right_arm, "ArmMesh", 0.036, 0.042, 0.20, 6, Vector3(0.0, -0.09, 0.0), mat_skin)
	_add_sphere(left_arm, "Glove", 0.050, Vector3(0, -0.169, -0.006), mat_boot)
	_add_sphere(right_arm, "Grip", 0.050, Vector3(0.018, -0.103, 0), mat_boot)
	# Forged spear pointing forward (-Z) with golden collar
	_add_cylinder(right_arm, "SpearShaft", 0.016, 0.018, 0.48, 6, Vector3(0.02, -0.11, -0.14), _mat_timber_dark, Vector3(deg_to_rad(82.0), 0.0, 0.0))
	_add_sphere(right_arm, "SpearCollar", 0.028, Vector3(0.02, -0.09, -0.34), _mat_gold)
	_add_cylinder(right_arm, "SpearTip", 0.005, 0.046, 0.15, 4, Vector3(0.02, -0.08, -0.41), mat_blade, Vector3(deg_to_rad(-98.0), 0.0, 0.0))

	var head_pivot: Node3D = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 0.31, 0.0)
	body_pivot.add_child(head_pivot)

	_add_sphere(head_pivot, "Head", 0.128, Vector3(0.0, 0.09, 0.0), mat_skin)
	_add_cylinder(head_pivot, "Hood", 0.028, 0.153, 0.174, 12, Vector3(0.0, 0.220, 0.034), mat_tunic, Vector3(deg_to_rad(16.0), 0.0, 0.0))
	_add_torus(head_pivot, "HoodTrim", 0.124, 0.152, Vector3(0.0, 0.145, 0.004), Vector3(1.0, 0.62, 1.0), _mat_gold).rotation.x = 0.19
	_add_sphere(head_pivot, "HoodBell", 0.042, Vector3(0.0, 0.302, 0.059), _mat_gold)
	# Pointed ears sweeping back
	_add_cylinder(head_pivot, "EarL", 0.01, 0.038, 0.16, 5, Vector3(-0.145, 0.10, 0.04), mat_skin, Vector3(deg_to_rad(25.0), 0.0, deg_to_rad(68.0)))
	_add_cylinder(head_pivot, "EarR", 0.01, 0.038, 0.16, 5, Vector3(0.145, 0.10, 0.04), mat_skin, Vector3(deg_to_rad(25.0), 0.0, deg_to_rad(-68.0)))
	# Fierce glowing eyes with crisp dark pupils & cheeky rounded goblin nose (-Z)
	for dir: float in [-1.0, 1.0]:
		var side := "L" if dir < 0 else "R"
		var eye := Vector3(0.055 * dir, 0.104, -0.112)
		_add_sphere(head_pivot, "Eye" + side, 0.037, eye, mat_eye)
		_add_sphere(head_pivot, "Pupil" + side, 0.023, eye + Vector3(0.002 * dir, 0.006, -0.024), mat_pupil)
		_add_sphere(head_pivot, "Glint" + side, 0.008, eye + Vector3(-0.005, 0.017, -0.042), _mat_flower_cream)
	_add_sphere(head_pivot, "Nose", 0.025, Vector3(0.0, 0.072, -0.130), mat_skin)

	anim.left_foot = left_foot
	anim.right_foot = right_foot
	anim.left_arm = left_arm
	anim.right_arm = right_arm
	anim.body_pivot = body_pivot
	anim.head_pivot = head_pivot
	anim.shadow_disc = shadow_disc
	return root


func _build_golem_model() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "EnemyGolem"

	var anim: EnemyWalkAnimator = EnemyWalkAnimator.new()
	anim.name = "Rig"
	anim.style = &"golem"
	root.add_child(anim)

	var shadow_disc: MeshInstance3D = _add_cylinder(anim, "ShadowDisc", 0.31, 0.32, 0.018, 14, Vector3(0.0, 0.01, 0.0), _mat_shadow_disc)

	var mat_slate: StandardMaterial3D = _make_matte_mat(Color(0.32, 0.39, 0.48, 1.0), 0.82)
	var mat_armor: StandardMaterial3D = _make_matte_mat(Color(0.20, 0.26, 0.34, 1.0), 0.78)
	var mat_rune: StandardMaterial3D = _make_emissive_mat(Color(0.28, 0.86, 1.0, 1.0), Color(0.18, 0.78, 1.0, 1.0), 1.18, 0.22)
	var mat_visor_core: StandardMaterial3D = _make_emissive_mat(Color(0.84, 0.99, 1.0, 1.0), Color(0.65, 0.96, 1.0, 1.0), 1.45, 0.16)

	var left_foot: MeshInstance3D = _add_box(anim, "LeftFoot", Vector3(0.14, 0.14, 0.18), Vector3(-0.13, 0.07, 0.0), mat_armor)
	var right_foot: MeshInstance3D = _add_box(anim, "RightFoot", Vector3(0.14, 0.14, 0.18), Vector3(0.13, 0.07, 0.0), mat_armor)

	var body_pivot: Node3D = Node3D.new()
	body_pivot.name = "TorsoPivot"
	body_pivot.position = Vector3(0.0, 0.18, 0.0)
	anim.add_child(body_pivot)

	_add_box(body_pivot, "TorsoCore", Vector3(0.42, 0.44, 0.30), Vector3(0.0, 0.25, 0.0), mat_slate)
	_add_box(body_pivot, "ShoulderL", Vector3(0.17, 0.17, 0.27), Vector3(-0.24, 0.42, 0.0), mat_armor)
	_add_box(body_pivot, "ShoulderR", Vector3(0.17, 0.17, 0.27), Vector3(0.24, 0.42, 0.0), mat_armor)
	_add_box(body_pivot, "ShoulderTrimL", Vector3(0.19, 0.045, 0.29), Vector3(-0.24, 0.50, 0.0), _mat_gold_soft)
	_add_box(body_pivot, "ShoulderTrimR", Vector3(0.19, 0.045, 0.29), Vector3(0.24, 0.50, 0.0), _mat_gold_soft)
	# Glowing sky-cyan rune core on chest (-Z) & sculpted back rune crystal (+Z)
	_add_box(body_pivot, "ChestRune", Vector3(0.15, 0.15, 0.045), Vector3(0.0, 0.27, -0.158), mat_rune, Vector3(0.0, 0.0, deg_to_rad(45.0)))
	_add_cylinder(body_pivot, "BackCrystal", 0.015, 0.068, 0.24, 6, Vector3(0.0, 0.44, 0.14), mat_rune, Vector3(deg_to_rad(28.0), 0.0, 0.0))

	var left_arm: Node3D = Node3D.new()
	left_arm.name = "LeftArm"
	left_arm.position = Vector3(-0.29, 0.36, 0.0)
	body_pivot.add_child(left_arm)
	_add_box(left_arm, "GauntletL", Vector3(0.13, 0.36, 0.15), Vector3(0.0, -0.16, 0.0), mat_slate)
	_add_box(left_arm, "WristL", Vector3(0.15, 0.055, 0.17), Vector3(0.0, -0.27, 0.0), mat_rune)

	var right_arm: Node3D = Node3D.new()
	right_arm.name = "RightArm"
	right_arm.position = Vector3(0.29, 0.36, 0.0)
	body_pivot.add_child(right_arm)
	_add_box(right_arm, "GauntletR", Vector3(0.13, 0.36, 0.15), Vector3(0.0, -0.16, 0.0), mat_slate)
	_add_box(right_arm, "WristR", Vector3(0.15, 0.055, 0.17), Vector3(0.0, -0.27, 0.0), mat_rune)

	var head_pivot: Node3D = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 0.49, 0.0)
	body_pivot.add_child(head_pivot)

	_add_box(head_pivot, "MonolithHelm", Vector3(0.24, 0.22, 0.22), Vector3(0.0, 0.11, 0.0), mat_armor)
	_add_box(head_pivot, "HelmCrest", Vector3(0.07, 0.08, 0.24), Vector3(0.0, 0.23, 0.0), mat_slate)
	_add_box(head_pivot, "HelmBrow", Vector3(0.25, 0.032, 0.045), Vector3(0.0, 0.168, -0.105), _mat_gold_soft)
	# Glowing cyan visor slit & crisp twin eye sparks facing -Z
	_add_box(head_pivot, "VisorSlit", Vector3(0.18, 0.052, 0.032), Vector3(0.0, 0.12, -0.115), mat_rune)
	_add_box(head_pivot, "VisorEyeL", Vector3(0.042, 0.030, 0.022), Vector3(-0.046, 0.12, -0.126), mat_visor_core)
	_add_box(head_pivot, "VisorEyeR", Vector3(0.042, 0.030, 0.022), Vector3(0.046, 0.12, -0.126), mat_visor_core)

	anim.left_foot = left_foot
	anim.right_foot = right_foot
	anim.left_arm = left_arm
	anim.right_arm = right_arm
	anim.body_pivot = body_pivot
	anim.head_pivot = head_pivot
	anim.shadow_disc = shadow_disc
	return root


func _add_night_light(parent_node: Node3D, pos: Vector3, col: Color, energy: float, light_range: float) -> OmniLight3D:
	var omni: OmniLight3D = OmniLight3D.new()
	omni.position = pos
	omni.light_color = col
	omni.light_energy = energy if _is_night else 0.0
	omni.omni_range = light_range
	omni.omni_attenuation = 1.6
	omni.shadow_enabled = false
	omni.visible = _is_night
	parent_node.add_child(omni)
	_night_lights.append(omni)
	_night_light_energies.append(energy)
	return omni


func _ensure_materials() -> void:
	if _materials_ready:
		return
	_materials_ready = true

	_mat_grass_a = _make_matte_mat(Color(0.32, 0.58, 0.29, 1.0), 0.90)
	_mat_grass_b = _make_matte_mat(Color(0.30, 0.555, 0.275, 1.0), 0.92)
	_mat_grass_c = _make_matte_mat(Color(0.34, 0.60, 0.31, 1.0), 0.89)
	_mat_grass_rim = _make_matte_mat(Color(0.26, 0.49, 0.25, 1.0), 0.92)
	_mat_cliff_sand = _make_matte_mat(Color(0.71, 0.60, 0.44, 1.0), 0.92)
	_mat_beach_sand = _make_matte_mat(Color(0.85, 0.76, 0.58, 1.0), 0.90)
	_mat_cliff_rock = _make_matte_mat(Color(0.35, 0.43, 0.46, 1.0), 0.94)
	_mat_road_bed = _make_matte_mat(Color(0.70, 0.62, 0.49, 1.0), 0.92)
	_mat_grout = _make_matte_mat(Color(0.68, 0.60, 0.48, 1.0), 0.94)
	_mat_slab_a = _make_matte_mat(Color(0.92, 0.87, 0.77, 1.0), 0.88)
	_mat_slab_b = _make_matte_mat(Color(0.88, 0.82, 0.71, 1.0), 0.89)
	_mat_slab_c = _make_matte_mat(Color(0.84, 0.77, 0.65, 1.0), 0.90)
	_mat_curb = _make_matte_mat(Color(0.76, 0.69, 0.57, 1.0), 0.90)
	_mat_pad_stone = _make_matte_mat(Color(0.77, 0.71, 0.61, 1.0), 0.88)
	_mat_pad_dish = _make_matte_mat(Color(0.16, 0.34, 0.42, 1.0), 0.86)
	_mat_timber = _make_matte_mat(Color(0.56, 0.37, 0.22, 1.0), 0.86)
	_mat_timber_dark = _make_matte_mat(Color(0.36, 0.23, 0.14, 1.0), 0.88)
	_mat_stone_light = _make_matte_mat(Color(0.81, 0.76, 0.67, 1.0), 0.88)
	_mat_stone_mid = _make_matte_mat(Color(0.66, 0.62, 0.56, 1.0), 0.90)
	_mat_terracotta = _make_matte_mat(Color(0.82, 0.39, 0.33, 1.0), 0.84)
	_mat_foliage_a = _make_matte_mat(Color(0.22, 0.50, 0.27, 1.0), 0.88)
	_mat_foliage_b = _make_matte_mat(Color(0.31, 0.61, 0.31, 1.0), 0.86)
	_mat_foliage_c = _make_matte_mat(Color(0.41, 0.68, 0.34, 1.0), 0.85)
	_mat_flower_cream = _make_matte_mat(Color(0.98, 0.96, 0.88, 1.0), 0.82)
	_mat_flower_coral = _make_matte_mat(Color(0.95, 0.60, 0.56, 1.0), 0.82)
	_mat_pebble_a = _make_matte_mat(Color(0.89, 0.82, 0.68, 1.0), 0.88)
	_mat_pebble_b = _make_matte_mat(Color(0.75, 0.70, 0.62, 1.0), 0.90)
	_mat_soil = _make_matte_mat(Color(0.36, 0.24, 0.15, 1.0), 0.94)
	_mat_wheat = _make_matte_mat(Color(0.89, 0.72, 0.25, 1.0), 0.82)
	_mat_sunflower = _make_emissive_mat(Color(0.98, 0.80, 0.20, 1.0), Color(0.95, 0.68, 0.12, 1.0), 0.18, 0.76)

	_mat_gold = StandardMaterial3D.new()
	_mat_gold.albedo_color = Color(0.98, 0.75, 0.20, 1.0)
	_mat_gold.metallic = 0.36
	_mat_gold.roughness = 0.42
	_mat_gold.emission_enabled = true
	_mat_gold.emission = Color(0.96, 0.68, 0.14, 1.0)
	_mat_gold.emission_energy_multiplier = 0.32

	_mat_gold_soft = StandardMaterial3D.new()
	_mat_gold_soft.albedo_color = Color(0.78, 0.60, 0.26, 1.0)
	_mat_gold_soft.metallic = 0.28
	_mat_gold_soft.roughness = 0.52

	_mat_core_crystal = _make_emissive_mat(Color(0.14, 0.78, 0.98, 1.0), Color(0.12, 0.72, 0.98, 1.0), 0.96, 0.26)
	_mat_core_beam = _make_emissive_mat(Color(0.45, 0.92, 1.0, 0.72), Color(0.28, 0.82, 1.0, 1.0), 1.15, 0.22)
	_mat_core_beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_tower_crystal = _make_emissive_mat(Color(0.16, 0.84, 1.0, 1.0), Color(0.14, 0.78, 1.0, 1.0), 1.02, 0.24)

	_mat_portal_veil = StandardMaterial3D.new()
	_mat_portal_veil.albedo_color = Color(0.22, 0.18, 0.50, 0.82)
	_mat_portal_veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_portal_veil.roughness = 0.46
	_mat_portal_veil.emission_enabled = true
	_mat_portal_veil.emission = Color(0.42, 0.30, 0.88, 1.0)
	_mat_portal_veil.emission_energy_multiplier = 0.65

	_lantern_glow_mat = StandardMaterial3D.new()
	_lantern_glow_mat.albedo_color = Color(0.92, 0.78, 0.48, 1.0)
	_lantern_glow_mat.roughness = 0.35
	_lantern_glow_mat.emission_enabled = true
	_lantern_glow_mat.emission = Color(0.95, 0.70, 0.26, 1.0)
	_lantern_glow_mat.emission_energy_multiplier = 0.22

	_mat_shadow_disc = _make_matte_mat(Color(0.10, 0.12, 0.18, 0.64), 0.95)
	_mat_shadow_disc.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


func _make_matte_mat(col: Color, rough: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return mat


func _make_emissive_mat(col: Color, emit_col: Color, emit_energy: float, rough: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = _make_matte_mat(col, rough)
	mat.emission_enabled = true
	mat.emission = emit_col
	mat.emission_energy_multiplier = emit_energy
	return mat


func _finalize_mesh(mesh: PrimitiveMesh) -> PrimitiveMesh:
	mesh.get_aabb()
	mesh.get_rid()
	return mesh


func _add_box(parent_node: Node3D, node_name: String, box_size: Vector3, pos: Vector3,
		mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	mesh.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _finalize_mesh(mesh)
	mi.position = pos
	mi.rotation = rot
	parent_node.add_child(mi)
	return mi


func _add_cylinder(parent_node: Node3D, node_name: String, top_r: float, bot_r: float,
		h: float, segs: int, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = h
	mesh.radial_segments = segs
	mesh.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _finalize_mesh(mesh)
	mi.position = pos
	mi.rotation = rot
	parent_node.add_child(mi)
	return mi


func _add_sphere(parent_node: Node3D, node_name: String, rad: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = rad
	mesh.height = rad * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	mesh.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _finalize_mesh(mesh)
	mi.position = pos
	parent_node.add_child(mi)
	return mi


func _add_torus(parent_node: Node3D, node_name: String, inner_r: float, outer_r: float,
		pos: Vector3, scl: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: TorusMesh = TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = 18
	mesh.ring_segments = 8
	mesh.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _finalize_mesh(mesh)
	mi.position = pos
	mi.scale = scl
	parent_node.add_child(mi)
	return mi
