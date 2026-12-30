extends RefCounted
## Expansion 3D enemy model builders for `CampaignArt`:
## - Crimson Shield Crab (`&"crab"` / 赤钳盾蟹): heavy-armored ground crab, facing -Z,
##   foot origin y = 0, with domed crimson carapace, golden shield crest & visor,
##   stalked glowing eyes, raised armored pincers, and 8 articulated scuttling legs.
## - Starlight Manta Ray (`&"ray"` / 星帆飞鳐): celestial flying manta ray, facing -Z,
##   ground shadow at y = 0, hovering body at local y = 0.95 (matching `bat`),
##   with two-segment undulating star-sail wings and a trailing star-lantern whip tail.


## Builds 赤钳盾蟹 (`&"crab"`): origin at foot y = 0, facing -Z.
## Dimensions: width ~0.72 across leg tips, height ~0.46 to stalked eye tops, length ~0.58.
## Mesh count: 40 MeshInstance3D nodes sharing 14 finalized PrimitiveMesh resources.
static func build_crab_model(anim: Node3D, mat_gold: StandardMaterial3D,
		mat_gold_soft: StandardMaterial3D, mat_shadow_disc: StandardMaterial3D) -> void:
	var shadow_disc: MeshInstance3D = _add_cyl(anim, "ShadowDisc", 0.33, 0.34, 0.016, 16, Vector3(0.0, 0.012, 0.0), mat_shadow_disc)

	var mat_shell_bright: StandardMaterial3D = _armor(Color(0.894, 0.239, 0.200, 1.0), 0.42, 0.08)
	var mat_shell_deep: StandardMaterial3D = _armor(Color(0.659, 0.133, 0.141, 1.0), 0.48, 0.08)
	var mat_claw: StandardMaterial3D = _armor(Color(0.933, 0.286, 0.212, 1.0), 0.38, 0.08)
	var mat_leg: StandardMaterial3D = _armor(Color(0.784, 0.196, 0.157, 1.0), 0.52, 0.05)
	var mat_eye: StandardMaterial3D = _emissive(
		Color(1.0, 0.86, 0.30, 1.0), Color(1.0, 0.72, 0.16, 1.0), 1.20, 0.20
	)
	var mat_pupil: StandardMaterial3D = _matte(Color(0.14, 0.09, 0.08, 1.0), 0.20)

	var body_pivot: Node3D = Node3D.new()
	body_pivot.name = "CrabBodyPivot"
	body_pivot.position = Vector3(0.0, 0.16, 0.0)
	anim.add_child(body_pivot)

	# Wide domed crimson-vermilion shield carapace + layered deeper-crimson side/lower armor plates
	var carapace_dome: MeshInstance3D = _add_sph(
		body_pivot, "CarapaceDome", 0.20, 14, 8, Vector3(0.0, 0.085, 0.015), mat_shell_bright
	)
	carapace_dome.scale = Vector3(1.18, 0.76, 0.96)

	var carapace_lower: MeshInstance3D = _add_cyl(
		body_pivot, "CarapaceLowerPlates", 0.215, 0.245, 0.095, 8,
		Vector3(0.0, 0.028, 0.02), mat_shell_deep, Vector3(0.0, deg_to_rad(22.5), 0.0)
	)
	carapace_lower.scale = Vector3(1.14, 1.0, 0.92)

	# Gleaming golden perimeter rim band + bold hexagonal dorsal shield crest + scalloped brow visor (-Z)
	_add_torus(
		body_pivot, "CarapaceGoldRim", 0.195, 0.232,
		Vector3(0.0, 0.072, 0.02), Vector3(1.15, 0.85, 0.94), mat_gold
	)

	var shield_crest: MeshInstance3D = _add_cyl(
		body_pivot, "ShieldCrest", 0.072, 0.095, 0.048, 6,
		Vector3(0.0, 0.225, 0.025), mat_gold, Vector3(deg_to_rad(5.0), 0.0, 0.0)
	)
	shield_crest.scale = Vector3(0.92, 1.0, 1.32)

	var brow_visor: MeshInstance3D = _add_cyl(
		body_pivot, "BrowVisor", 0.125, 0.142, 0.036, 6,
		Vector3(0.0, 0.168, -0.145), mat_gold, Vector3(deg_to_rad(-24.0), 0.0, 0.0)
	)
	brow_visor.scale = Vector3(1.12, 1.0, 0.56)

	# Cute sturdy stalked golden-amber glowing eyes with dark glossy pupils peeking over the visor (-Z)
	var eye_stalk_mesh: CylinderMesh = _cyl_mesh(0.024, 0.028, 0.075, 8, mat_claw)
	var eye_orb_mesh: SphereMesh = _sph_mesh(0.044, 12, 6, mat_eye)
	var pupil_mesh: SphereMesh = _sph_mesh(0.020, 8, 5, mat_pupil)

	_add_mesh(
		body_pivot, "EyeStalkL", eye_stalk_mesh,
		Vector3(-0.072, 0.215, -0.162), Vector3(deg_to_rad(-16.0), 0.0, deg_to_rad(10.0))
	)
	_add_mesh(
		body_pivot, "EyeStalkR", eye_stalk_mesh,
		Vector3(0.072, 0.215, -0.162), Vector3(deg_to_rad(-16.0), 0.0, deg_to_rad(-10.0))
	)
	_add_mesh(body_pivot, "EyeOrbL", eye_orb_mesh, Vector3(-0.078, 0.254, -0.178))
	_add_mesh(body_pivot, "EyeOrbR", eye_orb_mesh, Vector3(0.078, 0.254, -0.178))
	_add_mesh(body_pivot, "EyePupilL", pupil_mesh, Vector3(-0.078, 0.256, -0.214))
	_add_mesh(body_pivot, "EyePupilR", pupil_mesh, Vector3(0.078, 0.256, -0.214))

	# Twin chunky raised armored pincers pointing forward (-Z) with articulated lower snapping claws
	var pincer_guard_mesh: CylinderMesh = _cyl_mesh(0.068, 0.060, 0.048, 8, mat_gold)
	var pincer_upper_mesh: SphereMesh = _sph_mesh(0.082, 12, 6, mat_claw)
	var pincer_lower_mesh: CylinderMesh = _cyl_mesh(0.018, 0.052, 0.135, 7, mat_shell_deep)

	var left_pincer: Node3D = Node3D.new()
	left_pincer.name = "LeftPincerPivot"
	left_pincer.position = Vector3(-0.23, 0.06, -0.14)
	body_pivot.add_child(left_pincer)
	var pincer_lower_l: Node3D = _build_crab_pincer_parts(
		left_pincer, "L", -1.0, pincer_guard_mesh, pincer_upper_mesh, pincer_lower_mesh
	)

	var right_pincer: Node3D = Node3D.new()
	right_pincer.name = "RightPincerPivot"
	right_pincer.position = Vector3(0.23, 0.06, -0.14)
	body_pivot.add_child(right_pincer)
	var pincer_lower_r: Node3D = _build_crab_pincer_parts(
		right_pincer, "R", 1.0, pincer_guard_mesh, pincer_upper_mesh, pincer_lower_mesh
	)

	# 8 articulated scuttling legs (4 left, 4 right) mounted directly on anim at y = 0.16
	var femur_base_len: float = 0.105
	var tibia_base_len: float = 0.180
	var femur_mesh: CylinderMesh = _cyl_mesh(0.024, 0.028, femur_base_len, 6, mat_leg)
	var knee_mesh: SphereMesh = _sph_mesh(0.026, 8, 5, mat_gold_soft)
	var claw_foot_mesh: CylinderMesh = _cyl_mesh(0.009, 0.027, tibia_base_len, 6, mat_shell_deep)

	var z_offsets: PackedFloat32Array = PackedFloat32Array([-0.14, -0.04, 0.06, 0.16])
	var z_fans: PackedFloat32Array = PackedFloat32Array([-0.65, -0.20, 0.25, 0.75])
	var left_legs: Array[Node3D] = []
	var right_legs: Array[Node3D] = []

	for idx: int in range(4):
		var z_off: float = z_offsets[idx]
		var z_fan: float = z_fans[idx]
		var leg_l: Node3D = _build_crab_leg(
			anim, "CrabLeg_L%d" % idx, -1.0, z_off, z_fan,
			femur_mesh, femur_base_len, knee_mesh, claw_foot_mesh, tibia_base_len
		)
		left_legs.append(leg_l)
		var leg_r: Node3D = _build_crab_leg(
			anim, "CrabLeg_R%d" % idx, 1.0, z_off, z_fan,
			femur_mesh, femur_base_len, knee_mesh, claw_foot_mesh, tibia_base_len
		)
		right_legs.append(leg_r)

	var legs_a: Array[Node3D] = [left_legs[0], left_legs[2], right_legs[1], right_legs[3]]
	var legs_b: Array[Node3D] = [left_legs[1], left_legs[3], right_legs[0], right_legs[2]]

	anim.set("body_pivot", body_pivot)
	anim.set("left_arm", left_pincer)
	anim.set("right_arm", right_pincer)
	anim.set("crab_legs_a", legs_a)
	anim.set("crab_legs_b", legs_b)
	anim.set("pincer_lower_l", pincer_lower_l)
	anim.set("pincer_lower_r", pincer_lower_r)
	anim.set("shadow_disc", shadow_disc)


## Builds 星帆飞鳐 (`&"ray"`): flying celestial starlight manta ray, facing -Z,
## ground shadow at y = 0, body centered at local y = 0.95 (matching `bat`).
## Dimensions: wingspan ~0.92, length ~0.88 (head fins to tail lantern), hover height y = 0.95.
## Mesh count: 30 MeshInstance3D nodes sharing 21 finalized PrimitiveMesh resources.
static func build_ray_model(anim: Node3D, mat_gold: StandardMaterial3D,
		mat_shadow_disc: StandardMaterial3D) -> void:
	var shadow_disc: MeshInstance3D = _add_cyl(anim, "ShadowDisc", 0.23, 0.24, 0.016, 16, Vector3(0.0, 0.012, 0.0), mat_shadow_disc)

	var mat_cobalt: StandardMaterial3D = _armor(Color(0.157, 0.322, 0.722, 1.0), 0.40, 0.08)
	var mat_indigo: StandardMaterial3D = _armor(Color(0.114, 0.216, 0.522, 1.0), 0.46, 0.08)
	var mat_belly: StandardMaterial3D = _matte(Color(0.95, 0.93, 0.80, 1.0), 0.58)
	var mat_wingtip: StandardMaterial3D = _emissive(
		Color(0.322, 0.894, 1.0, 0.88), Color(0.28, 0.86, 1.0, 1.0), 0.90, 0.22
	)
	mat_wingtip.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mat_star_spot: StandardMaterial3D = _emissive(
		Color(1.0, 0.96, 0.76, 1.0), Color(1.0, 0.88, 0.42, 1.0), 1.15, 0.20
	)
	var mat_eye: StandardMaterial3D = _emissive(
		Color(1.0, 0.92, 0.45, 1.0), Color(1.0, 0.76, 0.18, 1.0), 1.30, 0.18
	)
	var mat_lantern: StandardMaterial3D = _emissive(
		Color(1.0, 0.94, 0.62, 1.0), Color(1.0, 0.68, 0.18, 1.0), 1.65, 0.16
	)

	var body_pivot: Node3D = Node3D.new()
	body_pivot.name = "RayBodyPivot"
	body_pivot.position = Vector3(0.0, 0.95, 0.0)
	anim.add_child(body_pivot)

	# Sleek diamond-flattened cobalt-indigo torso, pale cream belly, dorsal ridge & golden star-crest spine
	var torso: MeshInstance3D = _add_sph(
		body_pivot, "RayTorso", 0.16, 12, 6, Vector3(0.0, 0.01, 0.0), mat_cobalt
	)
	torso.scale = Vector3(1.12, 0.42, 1.52)

	var belly: MeshInstance3D = _add_sph(
		body_pivot, "RayBelly", 0.145, 10, 5, Vector3(0.0, -0.028, -0.01), mat_belly
	)
	belly.scale = Vector3(1.02, 0.34, 1.38)

	var head_crown: MeshInstance3D = _add_cyl(
		body_pivot, "RayHeadCrown", 0.075, 0.115, 0.045, 6,
		Vector3(0.0, 0.045, -0.055), mat_indigo
	)
	head_crown.scale = Vector3(1.05, 1.0, 1.35)

	_add_box(
		body_pivot, "DorsalSpine", Vector3(0.036, 0.026, 0.34),
		Vector3(0.0, 0.066, 0.035), mat_gold, Vector3(deg_to_rad(-4.0), 0.0, 0.0)
	)
	_add_box(
		body_pivot, "ForeheadCrest", Vector3(0.052, 0.024, 0.052),
		Vector3(0.0, 0.072, -0.145), mat_gold, Vector3(deg_to_rad(10.0), deg_to_rad(45.0), 0.0)
	)

	# Twin curved cream-gold cephalic manta head fins & luminous golden eyes (-Z)
	var head_fin_mesh: CylinderMesh = _cyl_mesh(0.008, 0.034, 0.155, 6, mat_belly)
	var eye_mesh: SphereMesh = _sph_mesh(0.032, 10, 6, mat_eye)

	var fin_l: MeshInstance3D = _add_mesh(
		body_pivot, "HeadFinL", head_fin_mesh,
		Vector3(-0.088, 0.006, -0.245), Vector3(deg_to_rad(-82.0), deg_to_rad(20.0), 0.0)
	)
	fin_l.scale = Vector3(0.82, 1.0, 0.55)
	var fin_r: MeshInstance3D = _add_mesh(
		body_pivot, "HeadFinR", head_fin_mesh,
		Vector3(0.088, 0.006, -0.245), Vector3(deg_to_rad(-82.0), deg_to_rad(-20.0), 0.0)
	)
	fin_r.scale = Vector3(0.82, 1.0, 0.55)

	_add_mesh(body_pivot, "EyeL", eye_mesh, Vector3(-0.085, 0.042, -0.165))
	_add_mesh(body_pivot, "EyeR", eye_mesh, Vector3(0.085, 0.042, -0.165))

	# Shared wing segment meshes for symmetric two-segment undulating manta sails
	var inner_panel_mesh: BoxMesh = _box_mesh(Vector3(0.24, 0.026, 0.22), mat_cobalt)
	var inner_trail_mesh: BoxMesh = _box_mesh(Vector3(0.19, 0.022, 0.13), mat_indigo)
	var inner_rib_mesh: BoxMesh = _box_mesh(Vector3(0.24, 0.016, 0.024), mat_gold)
	var star_spot_mesh: BoxMesh = _box_mesh(Vector3(0.044, 0.012, 0.044), mat_star_spot)
	var star_dot_mesh: SphereMesh = _sph_mesh(0.018, 8, 5, mat_star_spot)
	var outer_tip_mesh: CylinderMesh = _cyl_mesh(0.008, 0.112, 0.145, 4, mat_wingtip)
	var outer_rib_mesh: BoxMesh = _box_mesh(Vector3(0.115, 0.012, 0.018), mat_star_spot)

	var left_wing_inner: Node3D = Node3D.new()
	left_wing_inner.name = "LeftWingInner"
	left_wing_inner.position = Vector3(-0.13, 0.0, 0.0)
	body_pivot.add_child(left_wing_inner)

	var left_wing_outer: Node3D = Node3D.new()
	left_wing_outer.name = "LeftWingOuter"
	left_wing_outer.position = Vector3(-0.24, 0.0, 0.02)
	left_wing_inner.add_child(left_wing_outer)

	_build_ray_wing_parts(
		left_wing_inner, left_wing_outer, "L", -1.0,
		inner_panel_mesh, inner_trail_mesh, inner_rib_mesh,
		star_spot_mesh, star_dot_mesh, outer_tip_mesh, outer_rib_mesh
	)

	var right_wing_inner: Node3D = Node3D.new()
	right_wing_inner.name = "RightWingInner"
	right_wing_inner.position = Vector3(0.13, 0.0, 0.0)
	body_pivot.add_child(right_wing_inner)

	var right_wing_outer: Node3D = Node3D.new()
	right_wing_outer.name = "RightWingOuter"
	right_wing_outer.position = Vector3(0.24, 0.0, 0.02)
	right_wing_inner.add_child(right_wing_outer)

	_build_ray_wing_parts(
		right_wing_inner, right_wing_outer, "R", 1.0,
		inner_panel_mesh, inner_trail_mesh, inner_rib_mesh,
		star_spot_mesh, star_dot_mesh, outer_tip_mesh, outer_rib_mesh
	)

	# Two-segment trailing whip tail (+Z) ending in a warm glowing golden-amber star-lantern orb
	var tail_pivot: Node3D = Node3D.new()
	tail_pivot.name = "TailPivot"
	tail_pivot.position = Vector3(0.0, -0.01, 0.22)
	body_pivot.add_child(tail_pivot)

	_add_cyl(
		tail_pivot, "TailSegBase", 0.018, 0.032, 0.14, 8,
		Vector3(0.0, -0.006, 0.062), mat_indigo, Vector3(deg_to_rad(96.0), 0.0, 0.0)
	)

	var tail_tip: Node3D = Node3D.new()
	tail_tip.name = "TailTipPivot"
	tail_tip.position = Vector3(0.0, -0.012, 0.132)
	tail_pivot.add_child(tail_tip)

	_add_cyl(
		tail_tip, "TailSegTip", 0.010, 0.018, 0.145, 8,
		Vector3(0.0, 0.008, 0.063), mat_wingtip, Vector3(deg_to_rad(82.0), 0.0, 0.0)
	)
	_add_sph(tail_tip, "LanternOrb", 0.052, 12, 6, Vector3(0.0, 0.018, 0.153), mat_lantern)
	_add_cyl(
		tail_tip, "LanternCapTop", 0.016, 0.044, 0.022, 8,
		Vector3(0.0, 0.072, 0.153), mat_gold
	)
	_add_cyl(
		tail_tip, "LanternCapBot", 0.042, 0.014, 0.020, 8,
		Vector3(0.0, -0.036, 0.153), mat_gold
	)
	_add_torus(
		tail_tip, "LanternCradleRing", 0.050, 0.060,
		Vector3(0.0, 0.018, 0.153), Vector3.ONE, mat_gold
	)

	anim.set("body_pivot", body_pivot)
	anim.set("left_arm", left_wing_inner)
	anim.set("right_arm", right_wing_inner)
	anim.set("left_foot", left_wing_outer)
	anim.set("right_foot", right_wing_outer)
	anim.set("head_pivot", tail_pivot)
	anim.set("tail_tip", tail_tip)
	anim.set("shadow_disc", shadow_disc)


static func _build_crab_pincer_parts(pivot: Node3D, side_tag: String, side_sign: float,
		guard_mesh: CylinderMesh, upper_mesh: SphereMesh, lower_mesh: CylinderMesh) -> Node3D:
	_add_mesh(
		pivot, "PincerGuard%s" % side_tag, guard_mesh,
		Vector3(side_sign * 0.025, 0.015, -0.042),
		Vector3(deg_to_rad(-72.0), deg_to_rad(-side_sign * 18.0), 0.0)
	)
	var upper: MeshInstance3D = _add_mesh(
		pivot, "PincerUpper%s" % side_tag, upper_mesh,
		Vector3(side_sign * 0.042, 0.052, -0.112),
		Vector3(deg_to_rad(-12.0), deg_to_rad(side_sign * 22.0), deg_to_rad(-side_sign * 14.0))
	)
	upper.scale = Vector3(0.86, 0.78, 1.24)
	var lower_pivot: Node3D = Node3D.new()
	lower_pivot.name = "PincerLowerPivot%s" % side_tag
	lower_pivot.position = Vector3(-side_sign * 0.004, 0.014, -0.056)
	pivot.add_child(lower_pivot)
	_add_mesh(
		lower_pivot, "PincerLower%s" % side_tag, lower_mesh,
		Vector3(-side_sign * 0.008, -0.006, -0.052),
		Vector3(deg_to_rad(-82.0), deg_to_rad(side_sign * 28.0), 0.0)
	)
	return lower_pivot


static func _build_crab_leg(anim: Node3D, leg_name: String, side_sign: float,
		z_off: float, z_fan: float, femur_mesh: CylinderMesh, femur_base_len: float,
		knee_mesh: SphereMesh, claw_foot_mesh: CylinderMesh, tibia_base_len: float) -> Node3D:
	var leg_pivot: Node3D = Node3D.new()
	leg_pivot.name = leg_name
	leg_pivot.position = Vector3(side_sign * 0.23, 0.16, z_off)
	anim.add_child(leg_pivot)

	var knee_pos: Vector3 = Vector3(side_sign * 0.088, 0.032, z_fan * 0.045)
	var foot_tip: Vector3 = Vector3(side_sign * 0.132, -0.140, z_fan * 0.085)

	var femur_vec: Vector3 = knee_pos
	var femur_len: float = femur_vec.length()
	var femur_q: Quaternion = Quaternion(Vector3.UP, femur_vec.normalized())
	var femur_mi: MeshInstance3D = _add_mesh(
		leg_pivot, "Femur", femur_mesh, femur_vec * 0.5, femur_q.get_euler()
	)
	femur_mi.scale = Vector3(1.0, (femur_len + 0.015) / femur_base_len, 1.0)

	_add_mesh(leg_pivot, "KneeStud", knee_mesh, knee_pos)

	var tibia_vec: Vector3 = foot_tip - knee_pos
	var tibia_len: float = tibia_vec.length()
	var tibia_q: Quaternion = Quaternion(Vector3.UP, tibia_vec.normalized())
	var tibia_mi: MeshInstance3D = _add_mesh(
		leg_pivot, "ClawFoot", claw_foot_mesh,
		(knee_pos + foot_tip) * 0.5, tibia_q.get_euler()
	)
	tibia_mi.scale = Vector3(1.0, tibia_len / tibia_base_len, 1.0)

	return leg_pivot


static func _build_ray_wing_parts(inner_pivot: Node3D, outer_pivot: Node3D, side_tag: String,
		side_sign: float, inner_panel_mesh: BoxMesh, inner_trail_mesh: BoxMesh,
		inner_rib_mesh: BoxMesh, star_spot_mesh: BoxMesh, star_dot_mesh: SphereMesh,
		outer_tip_mesh: CylinderMesh, outer_rib_mesh: BoxMesh) -> void:
	_add_mesh(
		inner_pivot, "WingInnerPanel%s" % side_tag, inner_panel_mesh,
		Vector3(side_sign * 0.105, 0.0, 0.005),
		Vector3(0.0, deg_to_rad(-side_sign * 14.0), 0.0)
	)
	_add_mesh(
		inner_pivot, "WingInnerTrail%s" % side_tag, inner_trail_mesh,
		Vector3(side_sign * 0.082, -0.002, 0.105),
		Vector3(0.0, deg_to_rad(side_sign * 20.0), 0.0)
	)
	_add_mesh(
		inner_pivot, "WingRib%s" % side_tag, inner_rib_mesh,
		Vector3(side_sign * 0.112, 0.015, -0.088),
		Vector3(0.0, deg_to_rad(-side_sign * 18.0), 0.0)
	)
	_add_mesh(
		inner_pivot, "WingStarSpot%s" % side_tag, star_spot_mesh,
		Vector3(side_sign * 0.115, 0.015, 0.018),
		Vector3(0.0, deg_to_rad(45.0), 0.0)
	)
	_add_mesh(
		inner_pivot, "WingStarDot%s" % side_tag, star_dot_mesh,
		Vector3(side_sign * 0.175, 0.015, 0.058)
	)

	var outer_tip: MeshInstance3D = _add_mesh(
		outer_pivot, "WingOuterTip%s" % side_tag, outer_tip_mesh,
		Vector3(side_sign * 0.022, 0.004, 0.008),
		Vector3(0.0, deg_to_rad(-side_sign * 14.0), deg_to_rad(-side_sign * 86.0))
	)
	outer_tip.scale = Vector3(0.15, 1.0, 1.05)
	_add_mesh(
		outer_pivot, "WingTipRib%s" % side_tag, outer_rib_mesh,
		Vector3(side_sign * 0.032, 0.015, -0.028),
		Vector3(0.0, deg_to_rad(-side_sign * 43.0), 0.0)
	)


static func _fin(mesh: PrimitiveMesh) -> PrimitiveMesh:
	mesh.get_aabb()
	mesh.get_rid()
	return mesh


static func _matte(col: Color, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = 0.0
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return m


static func _armor(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = _matte(col, rough)
	m.metallic = metal
	return m


static func _emissive(col: Color, emit_col: Color, energy: float, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = _matte(col, rough)
	m.emission_enabled = true
	m.emission = emit_col
	m.emission_energy_multiplier = energy
	return m


static func _box_mesh(sz: Vector3, mat: Material) -> BoxMesh:
	var m: BoxMesh = BoxMesh.new()
	m.size = sz
	m.material = mat
	return _fin(m) as BoxMesh


static func _cyl_mesh(top_r: float, bot_r: float, h: float, segs: int, mat: Material) -> CylinderMesh:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = h
	m.radial_segments = segs
	m.material = mat
	return _fin(m) as CylinderMesh


static func _sph_mesh(r: float, segs: int, rings: int, mat: Material) -> SphereMesh:
	var m: SphereMesh = SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = rings
	m.material = mat
	return _fin(m) as SphereMesh


static func _torus_mesh(inner_r: float, outer_r: float, mat: Material) -> TorusMesh:
	var m: TorusMesh = TorusMesh.new()
	m.inner_radius = inner_r
	m.outer_radius = outer_r
	m.rings = 18
	m.ring_segments = 8
	m.material = mat
	return _fin(m) as TorusMesh


static func _add_mesh(p: Node3D, nm: String, mesh: Mesh, pos: Vector3,
		rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	p.add_child(mi)
	return mi


static func _add_box(p: Node3D, nm: String, sz: Vector3, pos: Vector3,
		mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _add_mesh(p, nm, _box_mesh(sz, mat), pos, rot)


static func _add_cyl(p: Node3D, nm: String, top_r: float, bot_r: float, h: float, segs: int,
		pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _add_mesh(p, nm, _cyl_mesh(top_r, bot_r, h, segs, mat), pos, rot)


static func _add_sph(p: Node3D, nm: String, r: float, segs: int, rings: int,
		pos: Vector3, mat: Material) -> MeshInstance3D:
	return _add_mesh(p, nm, _sph_mesh(r, segs, rings, mat), pos)


static func _add_torus(p: Node3D, nm: String, inner_r: float, outer_r: float,
		pos: Vector3, scl: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = _add_mesh(p, nm, _torus_mesh(inner_r, outer_r, mat), pos)
	mi.scale = scl
	return mi
