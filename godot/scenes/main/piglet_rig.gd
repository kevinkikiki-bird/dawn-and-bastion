extends Node3D
## Original procedural 3D piglet character rig with idempotent pose controls.
## Coordinate convention: origin = body center, +X forward (screen right),
## +Y up, +Z toward viewer. Root transform is owned exclusively by caller.

# Public Pose Interface (all zero at neutral standing pose)
var stride: float = 0.0
var paddle: float = 0.0
var ears: float = 0.0
var blink: float = 0.0
var smile: float = 0.0
var tuck: float = 0.0
var wave: float = 0.0
var sniff: float = 0.0

const Model = preload("res://scenes/main/piglet_model.gd")
const FACE_YAW := Model.FACE_YAW
var model: Model
var _built: bool = false

# Internal Rig Pivots (root transform is never touched)
var _body_pivot: Node3D
var _snout_pivot: Node3D
var _nostril_l: Node3D
var _nostril_r: Node3D
var _mouth_pivot: Node3D

var _eye_near_open: Node3D
var _eye_far_open: Node3D
var _eye_near_smile: Node3D
var _eye_far_smile: Node3D
var _eye_near_blink: Node3D
var _eye_far_blink: Node3D
var _blush_near: Node3D
var _blush_far: Node3D

var _ear_near_pivot: Node3D
var _ear_far_pivot: Node3D
var _tail_pivot: Node3D

var _legs: Array[Node3D] = [] # Front pair first, near leg before far leg.

# Cached neutral rest transforms for strictly idempotent pose evaluation
var _snout_rest_pos: Vector3
var _snout_rest_rot: Vector3
var _mouth_rest_pos: Vector3
var _ear_near_rest_pos: Vector3
var _ear_near_rest_rot: Vector3
var _ear_far_rest_pos: Vector3
var _ear_far_rest_rot: Vector3
var _tail_rest_pos: Vector3
var _tail_rest_rot: Vector3
var _leg_rest_pos: Array[Vector3] = []
var _leg_rest_rot: Array[Vector3] = []


func _ready() -> void:
	_ensure_built()
	apply_pose()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_build()


## Strictly idempotent, zero-accumulation pose update from public float fields.
func apply_pose() -> void:
	_ensure_built()

	var pad := clampf(paddle, 0.0, 1.0)
	var ear_ctrl := clampf(ears, -1.0, 1.0)
	var blk := clampf(blink, 0.0, 1.0)
	var sml := clampf(smile, 0.0, 1.0)
	var tck := clampf(tuck, 0.0, 1.0)
	var wav := clampf(wave, 0.0, 1.0)
	var snf := clampf(sniff, -1.0, 1.0)

	var phase_a := sin(stride)
	var phase_b := sin(stride + PI)
	var ear_lag := sin(stride - 0.85) * pad
	var tail_lag := sin(stride - 1.35) * pad
	var body_sway := sin(stride * 2.0) * pad

	var wave_raise := smoothstep(0.0, 0.35, wav)
	var wave_swing := clampf((wav - 0.25) / 0.75, 0.0, 1.0)

	# 1. Whole-Body Breath, Nod, Squash & Joy Lean
	# All facial features ride directly on `_body_pivot` so eyes, snout, blush,
	# mouth and folded ears stay locked flush on the sculpted head even during
	# upward pitches and full 360-degree flips.
	_body_pivot.position = Vector3(
		snf * 0.014 - tck * 0.020,
		snf * 0.026 + sml * 0.020 - tck * 0.024 + body_sway * 0.022 + wave_raise * 0.020,
		wave_raise * 0.012
	)
	_body_pivot.rotation = Vector3(
		-snf * 0.065 + phase_a * 0.045 * pad - (0.03 + (wave_swing - 0.5) * 0.05) * wave_raise,
		phase_a * 0.040 * pad - wave_raise * 0.045,
		snf * 0.070 + sml * 0.042 - tck * 0.040 + phase_a * 0.028 * pad + (0.04 + (wave_swing - 0.5) * 0.06) * wave_raise
	)
	var sq_x := 1.0 - tck * 0.045 + snf * 0.018 + body_sway * 0.014
	var sq_y := 1.0 + tck * 0.038 + snf * 0.020 - body_sway * 0.016 + sml * 0.016
	var sq_z := 1.0 + tck * 0.044 + sml * 0.012
	_body_pivot.scale = Vector3(sq_x, sq_y, sq_z)

	# ── 2. Snout Sniff / Scrunch & Nostril Flare (deeply rooted inside face) ─
	var snout_fwd := Vector3(cos(FACE_YAW), 0.12, sin(FACE_YAW)).normalized()
	_snout_pivot.position = _snout_rest_pos + snout_fwd * (snf * 0.044) + Vector3(0.0, sml * 0.022 + snf * 0.016, 0.0)
	_snout_pivot.rotation = _snout_rest_rot + Vector3(-snf * 0.13 - sml * 0.05, 0.0, snf * 0.05)
	_snout_pivot.scale = Vector3(
		1.0 - snf * 0.065 + sml * 0.040,
		1.0 - snf * 0.055 + sml * 0.030,
		1.0 + snf * 0.14
	)

	var nos_s := 1.0 + snf * 0.16
	_nostril_l.scale = Vector3(nos_s, 1.0 + snf * 0.10, 1.0)
	_nostril_r.scale = Vector3(nos_s, 1.0 + snf * 0.10, 1.0)

	# ── 3. Eyes: Strictly Mutually Exclusive States (ZERO 0.3..0.6 overlap!) ─
	# Below 0.48 -> ONLY open glossy bean eyes (gently squashing 0.25..0.48).
	# At/above 0.48 -> ONLY ONE curved arc (BlinkArc if blk >= 0.48 else SmileArc).
	var eye_close := maxf(blk, sml)
	var show_open := eye_close < 0.48
	var show_blink := (not show_open) and (blk >= 0.48 or blk >= sml)
	var show_smile := (not show_open) and (not show_blink)

	var squash_t := clampf((eye_close - 0.24) / 0.24, 0.0, 1.0)
	var open_sy := lerpf(1.0, 0.22, squash_t)
	var open_sx := lerpf(1.0, 1.12, squash_t)
	for eye_open: Node3D in [_eye_near_open, _eye_far_open]:
		eye_open.visible = show_open
		eye_open.scale = Vector3(open_sx, open_sy, 1.0) if show_open else Vector3.ONE

	var smile_pop := smoothstep(0.48, 0.88, sml)
	for eye_sm: Node3D in [_eye_near_smile, _eye_far_smile]:
		eye_sm.visible = show_smile
		var sc_sm := lerpf(0.84, 1.08, smile_pop) if show_smile else 1.0
		eye_sm.scale = Vector3(sc_sm, sc_sm, 1.0)

	var blink_pop := smoothstep(0.48, 0.85, blk)
	for eye_bl: Node3D in [_eye_near_blink, _eye_far_blink]:
		eye_bl.visible = show_blink
		var sc_bl := lerpf(0.84, 1.06, blink_pop) if show_blink else 1.0
		eye_bl.scale = Vector3(sc_bl, sc_bl, 1.0)

	# Rosy cheeks subtly plump during smile / wave
	var blush_s := 1.0 + sml * 0.22 + wave_raise * 0.08
	_blush_near.scale = Vector3(blush_s, blush_s * 0.92, 1.0)
	_blush_far.scale = Vector3(blush_s, blush_s * 0.92, 1.0)

	# Open joyful mouth beneath snout (strictly hidden at neutral smile = 0)
	var mouth_w := smoothstep(0.22, 0.92, sml)
	_mouth_pivot.visible = mouth_w > 0.01
	_mouth_pivot.position = _mouth_rest_pos + Vector3(0.0, 0.010 * mouth_w, 0.006 * mouth_w)
	_mouth_pivot.scale = Vector3(lerpf(0.48, 1.0, mouth_w), lerpf(0.30, 1.0, mouth_w), 1.0) if _mouth_pivot.visible else Vector3.ONE

	# 4. Soft Rounded U-Folded Ears (-1 swept sleekly back, +1 perked up)
	var ear_perk := clampf(ear_ctrl + sml * 0.14 + snf * 0.10, -1.05, 1.05)
	var back_pin := maxf(0.0, -ear_perk)
	var up_perk := maxf(0.0, ear_perk)
	var near_flap := ear_lag * 0.20 + wave_raise * 0.08
	var far_flap := sin(stride - 1.05) * pad * 0.20 + wave_raise * 0.06

	_ear_near_pivot.position = _ear_near_rest_pos + Vector3(-0.046 * back_pin, 0.026 * up_perk - 0.010 * back_pin, 0.024 * back_pin)
	_ear_near_pivot.rotation = _ear_near_rest_rot + Vector3(
		-0.26 * up_perk + 0.06 * back_pin - near_flap * 0.42,
		-0.16 * up_perk + 0.16 * back_pin + near_flap * 0.18,
		0.22 * up_perk - 0.40 * back_pin + near_flap * 0.50
	)

	_ear_far_pivot.position = _ear_far_rest_pos + Vector3(-0.050 * back_pin, 0.030 * up_perk + 0.012 * back_pin, -0.008 * back_pin)
	_ear_far_pivot.rotation = _ear_far_rest_rot + Vector3(
		-0.22 * up_perk + 0.05 * back_pin - far_flap * 0.38,
		0.14 * up_perk - 0.14 * back_pin - far_flap * 0.16,
		0.24 * up_perk - 0.38 * back_pin + far_flap * 0.50
	)

	# 5. Continuous Curly Tail (Phase-Delayed Bounce, Happy Wag, Tuck)
	var wag := sin(stride * 2.0 - 1.1) * pad * 0.28 + (wave_swing - 0.5) * 0.26 * wave_raise
	_tail_pivot.position = _tail_rest_pos + Vector3(tck * 0.042, -tck * 0.032 + sml * 0.024, 0.0)
	_tail_pivot.rotation = _tail_rest_rot + Vector3(
		wag * 0.65,
		wag + tail_lag * 0.24,
		-tck * 0.36 + sml * 0.24 + tail_lag * 0.36 + wave_raise * 0.16
	)

	# 6. Four Stubby Legs (Paddle, Tuck, and Priority Side-Up Near Wave)

	for i: int in range(4):
		var leg := _legs[i]
		var rest_p := _leg_rest_pos[i]
		var rest_r := _leg_rest_rot[i]
		var ph := phase_a if i == 0 or i == 3 else phase_b
		var sx := 1.0 if i < 2 else -1.0
		var sz := 1.0 if i % 2 == 0 else -1.0

		# Tuck curls all four hooves snugly under the belly into a round ball
		var tuck_pos := Vector3(-sx * 0.090 * tck, 0.185 * tck, -sz * 0.095 * tck)
		var tuck_rot := Vector3(-sz * 0.22 * tck, 0.0, -sx * 0.88 * tck)

		# Energetic alternating front/back paddle stretch (clear in silhouette)
		var eff_pad := pad * (1.0 - tck * 0.70)
		var pad_pos := Vector3(ph * 0.070 * eff_pad, maxf(0.0, ph * sx) * 0.040 * eff_pad, sz * 0.018 * eff_pad)
		var pad_rot := Vector3(sz * (0.12 + ph * 0.14) * eff_pad, 0.0, ph * 0.76 * eff_pad)

		var final_pos := rest_p + tuck_pos + pad_pos
		var final_rot := rest_r + tuck_rot + pad_rot
		var final_scale := Vector3(1.0, 1.0 - tck * 0.14, 1.0)

		# Wave outward from the near shoulder to keep the snout visible.
		if i == 0 and wav > 0.0001:
			var w_blend := clampf(wav * 2.0, 0.0, 1.0)
			var wave_pos := rest_p + Vector3(
				-0.26 * wave_raise - 0.07 * wave_swing,
				0.09 * wave_raise + 0.05 * wave_swing,
				0.24 * wave_raise + 0.04 * wave_swing
			)
			var wave_rot := Vector3(
				lerpf(0.0, -1.62, wave_raise) - 0.44 * wave_swing,
				0.10 * wave_raise,
				lerpf(0.0, -0.56, wave_raise) - 0.52 * wave_swing
			)
			var wave_scale := Vector3(0.98, 1.0 + 0.08 * wave_raise, 0.98)
			final_pos = final_pos.lerp(wave_pos, w_blend)
			final_rot = final_rot.lerp(wave_rot, w_blend)
			final_scale = final_scale.lerp(wave_scale, w_blend)

		leg.position = final_pos
		leg.rotation = final_rot
		leg.scale = final_scale


func _build() -> void:
	if model == null:
		model = Model.new()
	model.prepare()

	_body_pivot = Node3D.new()
	_body_pivot.name = "BodyPivot"
	add_child(_body_pivot)

	# 1. Unified sculpted mochi body
	var body_mi := MeshInstance3D.new()
	body_mi.name = "MochiBody"
	body_mi.mesh = model.body
	_body_pivot.add_child(body_mi)

	# 2. Facial features attached directly to `_body_pivot` for zero-gap cohesion
	_build_snout()
	_build_eyes_and_blush()
	_build_smile_mouth()

	# 3. Soft rounded U-shaped folded ears with berry-rose inner lining
	_build_ears()

	# 4. Continuous 3D swept corkscrew curly tail
	_build_tail()

	# 5. Four continuous sculpted stubby legs smoothly blended into body
	_build_legs()

static func _basis_from_normal(out_n: Vector3, world_up: Vector3 = Vector3.UP) -> Basis:
	var z_axis := out_n.normalized()
	var ref_up := world_up if absf(z_axis.dot(world_up)) < 0.96 else Vector3.RIGHT
	var x_axis := ref_up.cross(z_axis).normalized()
	var y_axis := z_axis.cross(x_axis).normalized()
	return Basis(x_axis, y_axis, z_axis)


func _build_snout() -> void:
	var dir := Vector3(cos(FACE_YAW), -0.13, sin(FACE_YAW)).normalized()
	var surf := Model.body_point(dir)
	var out_n := Model.body_normal(dir)

	_snout_pivot = Node3D.new()
	_snout_pivot.name = "SnoutPivot"
	_snout_pivot.position = surf + out_n * 0.044
	_snout_pivot.basis = _basis_from_normal(out_n)
	_body_pivot.add_child(_snout_pivot)

	_snout_rest_pos = _snout_pivot.position
	_snout_rest_rot = _snout_pivot.rotation

	var snout_mi := MeshInstance3D.new()
	snout_mi.name = "SnoutPillow"
	snout_mi.mesh = model.snout
	_snout_pivot.add_child(snout_mi)

	for side: int in [-1, 1]:
		var holder := Node3D.new()
		holder.name = "NostrilL" if side < 0 else "NostrilR"
		holder.position = Vector3(float(side) * 0.088, 0.008, 0.152)
		holder.rotation = Vector3(0.0, float(side) * 0.14, -float(side) * 0.08)
		_snout_pivot.add_child(holder)

		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = model.nostril
		mi.scale = Vector3(0.045, 0.072, 0.032)
		holder.add_child(mi)

		if side < 0:
			_nostril_l = holder
		else:
			_nostril_r = holder


func _build_eyes_and_blush() -> void:

	var near_yaw := FACE_YAW + 0.39 # ~65 deg (left of snout)
	var far_yaw := FACE_YAW - 0.36  # ~22 deg (right of snout)

	for idx: int in range(2):
		var is_near := idx == 0
		var yaw := near_yaw if is_near else far_yaw
		var dir := Vector3(cos(yaw), 0.245, sin(yaw)).normalized()
		var surf := Model.body_point(dir)
		var out_n := Model.body_normal(dir)

		var socket := Node3D.new()
		socket.name = "EyeNearSocket" if is_near else "EyeFarSocket"
		socket.position = surf - out_n * 0.008
		socket.basis = _basis_from_normal(out_n)
		_body_pivot.add_child(socket)

		var open_node := Node3D.new()
		open_node.name = "OpenEye"
		socket.add_child(open_node)

		var bean := MeshInstance3D.new()
		bean.name = "Bean"
		bean.mesh = model.eye
		bean.scale = Vector3(0.078, 0.094, 0.056) if is_near else Vector3(0.074, 0.090, 0.056)
		open_node.add_child(bean)

		var spec_a := MeshInstance3D.new()
		spec_a.name = "SparkleMain"
		spec_a.mesh = model.glint
		spec_a.position = Vector3(-0.024, 0.032, 0.050)
		spec_a.scale = Vector3(0.025, 0.027, 0.015)
		open_node.add_child(spec_a)

		var spec_b := MeshInstance3D.new()
		spec_b.name = "SparkleSub"
		spec_b.mesh = model.glint
		spec_b.position = Vector3(0.020, -0.026, 0.050)
		spec_b.scale = Vector3(0.012, 0.013, 0.010)
		open_node.add_child(spec_b)

		var sm_node := Node3D.new()
		sm_node.name = "SmileArc"
		sm_node.position = Vector3(0.0, 0.006, 0.014)
		sm_node.visible = false
		socket.add_child(sm_node)
		var sm_mi := MeshInstance3D.new()
		sm_mi.mesh = model.smile
		sm_node.add_child(sm_mi)

		var bl_node := Node3D.new()
		bl_node.name = "BlinkArc"
		bl_node.position = Vector3(0.0, -0.002, 0.014)
		bl_node.visible = false
		socket.add_child(bl_node)
		var bl_mi := MeshInstance3D.new()
		bl_mi.mesh = model.blink
		bl_node.add_child(bl_mi)

		if is_near:
			_eye_near_open = open_node
			_eye_near_smile = sm_node
			_eye_near_blink = bl_node
		else:
			_eye_far_open = open_node
			_eye_far_smile = sm_node
			_eye_far_blink = bl_node

		var b_yaw := (near_yaw + 0.16) if is_near else (far_yaw - 0.13)
		var b_dir := Vector3(cos(b_yaw), 0.008, sin(b_yaw)).normalized()
		var b_surf := Model.body_point(b_dir)
		var b_n := Model.body_normal(b_dir)
		var blush := Node3D.new()
		blush.name = "BlushNear" if is_near else "BlushFar"
		blush.position = b_surf - b_n * 0.010
		blush.basis = _basis_from_normal(b_n)
		_body_pivot.add_child(blush)

		var b_mi := MeshInstance3D.new()
		b_mi.mesh = model.cheek
		b_mi.scale = Vector3(0.118, 0.068, 0.024)
		blush.add_child(b_mi)
		if is_near:
			_blush_near = blush
		else:
			_blush_far = blush


func _build_smile_mouth() -> void:
	var dir := Vector3(cos(FACE_YAW), -0.44, sin(FACE_YAW)).normalized()
	var surf := Model.body_point(dir)
	var out_n := Model.body_normal(dir)

	_mouth_pivot = Node3D.new()
	_mouth_pivot.name = "SmileMouthPivot"
	_mouth_pivot.position = surf - out_n * 0.006
	_mouth_pivot.basis = _basis_from_normal(out_n)
	_mouth_pivot.visible = false
	_body_pivot.add_child(_mouth_pivot)
	_mouth_rest_pos = _mouth_pivot.position

	var cav := MeshInstance3D.new()
	cav.name = "MouthCavity"
	cav.mesh = model.mouth
	_mouth_pivot.add_child(cav)

	var tongue := MeshInstance3D.new()
	tongue.name = "MouthTongue"
	tongue.mesh = model.tongue
	tongue.position = Vector3(0.0, -0.046, 0.038)
	tongue.scale = Vector3(0.088, 0.054, 0.036)
	_mouth_pivot.add_child(tongue)


func _build_ears() -> void:
	# Fold the U-shaped flaps outwards to leave both eyes clear.
	var specs: Array[Dictionary] = [
		{
			"name": "EarNearPivot",
			"yaw": FACE_YAW + 0.68, # ~81 deg (viewer-side crown above near eye)
			"elev": 0.78,
			"tilt": Vector3(0.24, 0.12, 0.26), # gentle outward-left drape
			"scale": Vector3(1.02, 1.04, 0.96),
			"near": true,
		},
		{
			"name": "EarFarPivot",
			"yaw": FACE_YAW - 0.56, # ~10 deg (upper-right brow silhouette)
			"elev": 0.79,
			"tilt": Vector3(0.22, -0.10, -0.24), # gentle outward-right drape
			"scale": Vector3(0.94, 0.96, 0.94),
			"near": false,
		},
	]


	for s: Dictionary in specs:
		var yaw: float = s["yaw"]
		var elev: float = s["elev"]
		var c_el := cos(elev)
		var dir := Vector3(cos(yaw) * c_el, sin(elev), sin(yaw) * c_el).normalized()
		var surf := Model.body_point(dir)
		var out_n := Model.body_normal(dir)

		var pivot := Node3D.new()
		pivot.name = s["name"]
		pivot.position = surf - out_n * 0.058
		var face_hint := Vector3(cos(yaw), 0.16, sin(yaw)).normalized()
		pivot.basis = _basis_from_normal(face_hint, Vector3.UP)
		pivot.rotate_object_local(Vector3.RIGHT, (s["tilt"] as Vector3).x)
		pivot.rotate_object_local(Vector3.UP, (s["tilt"] as Vector3).y)
		pivot.rotate_object_local(Vector3.BACK, (s["tilt"] as Vector3).z)
		pivot.scale = s["scale"]
		_body_pivot.add_child(pivot)

		var outer_mi := MeshInstance3D.new()
		outer_mi.name = "EarOuterFlap"
		outer_mi.mesh = model.ear
		pivot.add_child(outer_mi)

		var dish_mi := MeshInstance3D.new()
		dish_mi.name = "EarInnerDish"
		dish_mi.mesh = model.ear_inside
		pivot.add_child(dish_mi)

		var inner_mi := MeshInstance3D.new()
		inner_mi.name = "EarRoseFold"
		inner_mi.mesh = model.ear_rim
		pivot.add_child(inner_mi)

		if bool(s["near"]):
			_ear_near_pivot = pivot
			_ear_near_rest_pos = pivot.position
			_ear_near_rest_rot = pivot.rotation
		else:
			_ear_far_pivot = pivot
			_ear_far_rest_pos = pivot.position
			_ear_far_rest_rot = pivot.rotation


func _build_tail() -> void:
	var dir := Vector3(-0.96, 0.27, 0.04).normalized()
	var surf := Model.body_point(dir)

	_tail_pivot = Node3D.new()
	_tail_pivot.name = "CurlyTailPivot"
	_tail_pivot.position = surf + Vector3(0.06, 0.0, 0.0)
	_body_pivot.add_child(_tail_pivot)
	_tail_rest_pos = _tail_pivot.position
	_tail_rest_rot = _tail_pivot.rotation

	var tail_mi := MeshInstance3D.new()
	tail_mi.name = "CurlyTailTube"
	tail_mi.mesh = model.tail
	_tail_pivot.add_child(tail_mi)


func _build_legs() -> void:
	# Pivot seated deeper inside lower torso (y = -0.29, length = 0.52 -> static sole y = -0.81)
	# with flared soft upper thigh so leg-body junction stays seamless across all swings
	var placements: Array[Dictionary] = [
		{"name": "LegFrontNear", "pos": Vector3(0.39, -0.29, 0.30), "rot": Vector3(-0.04, 0.0, 0.05)},
		{"name": "LegFrontFar",  "pos": Vector3(0.50, -0.29, -0.26), "rot": Vector3(0.05, 0.0, 0.06)},
		{"name": "LegBackNear",  "pos": Vector3(-0.48, -0.29, 0.28), "rot": Vector3(-0.04, 0.0, -0.05)},
		{"name": "LegBackFar",   "pos": Vector3(-0.36, -0.29, -0.25), "rot": Vector3(0.06, 0.0, -0.04)},
	]
	for p: Dictionary in placements:
		var pivot := Node3D.new()
		pivot.name = p["name"]
		pivot.position = p["pos"]
		pivot.rotation = p["rot"]
		_body_pivot.add_child(pivot)
		_leg_rest_pos.append(p["pos"])
		_leg_rest_rot.append(p["rot"])

		var mi := MeshInstance3D.new()
		mi.name = "LegMesh"
		mi.mesh = model.leg
		pivot.add_child(mi)
		_legs.append(pivot)
