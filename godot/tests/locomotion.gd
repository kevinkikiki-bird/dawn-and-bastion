extends SceneTree
## Render and simulation rates can differ. Replay exactly 60 displacement
## ticks at different display rates using the real model hierarchies.
const Art = preload("res://scenes/main/campaign_art.gd")
const PracticeArt = preload("res://scenes/main/defense_sandbox_art.gd")
const BIPEDS := [&"goblin", &"boss", &"golem", &"practice"]
const KINDS := [&"slime", &"goblin", &"golem", &"boss", &"bat", &"crab", &"ray", &"practice"]
var art := Art.new()
var practice := PracticeArt.new()
var checks := 0
var failures := 0
var worst_slip := 0.0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, tag: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + tag)


func _run() -> void:
	for mine in [false, true]:
		art._is_mine_stage = mine
		for kind: StringName in KINDS:
			if mine and kind not in [&"slime", &"goblin", &"golem"]:
				continue
			if kind != &"practice":
				_peers(kind)
			for speed in [1.25, 2.50]:
				var reference := _sample(kind, 60, speed)
				for hz in [30, 120, 144]:
					var phase := _sample(kind, hz, speed)
					_check(absf(angle_difference(phase, reference)) < 0.0005, "%s %d Hz phase" % [kind, hz])
	art.free()
	practice.free()
	await process_frame
	print("Locomotion: %d checks, %d failures, worst planted slip %.5f" % [checks, failures, worst_slip])
	quit(0 if failures == 0 else 1)


func _peers(kind: StringName) -> void:
	art.prepare_enemy(kind)
	var first := art.make_enemy(kind)
	var second := art.make_enemy(kind)
	var a := first.get_node("Rig") as Art.EnemyWalkAnimator
	var b := second.get_node("Rig") as Art.EnemyWalkAnimator
	_check(a.style == kind and a.style == b.style, "%s template style" % kind)
	var ok := true
	for part in [b.left_foot, b.right_foot, b.body_pivot, b.head_pivot, b.left_arm, b.right_arm,
			b.tail_tip, b.shadow_disc, b.cape_pivot, b.pincer_lower_l, b.pincer_lower_r] + b.crab_legs_a + b.crab_legs_b:
		if part != null:
			ok = ok and b.is_ancestor_of(part)
	_check(ok and b.body_pivot != null, "%s independent joints" % kind)
	_check(a.shadow_disc != null and a.shadow_disc != b.shadow_disc, "%s independent shadow" % kind)
	var mesh := a.find_children("*", "MeshInstance3D", true, false).back() as MeshInstance3D
	var peer := b.get_node(a.get_path_to(mesh)) as MeshInstance3D
	_check(mesh != peer and mesh.mesh == peer.mesh, "%s shares geometry only" % kind)
	var pose := peer.transform
	mesh.position.x += 1.0
	_check(peer.transform == pose, "%s motion stays local" % kind)
	first.free()
	second.free()


func _sample(kind: StringName, hz: int, speed: float) -> float:
	var tag := "%s%s %d Hz %.2f" % ["mine " if art._is_mine_stage else "", kind, hz, speed]
	var actor := Node3D.new()
	root.add_child(actor)
	if kind == &"practice":
		practice._on_unit_spawned(actor)
	else:
		actor.add_child(art.make_enemy(kind))
	var visual := actor.get_child(0) as Node3D
	var rig := visual.get_node("Rig") as Node3D
	var model := rig as Art.EnemyWalkAnimator
	var scout := rig as MonsterWalkRig
	var foot := model.left_foot if model else scout._left_foot
	RenderingServer.force_draw(false)
	var delta := 1.0 / hz
	var low := INF
	var high := -INF
	var slip := 0.0
	var last_foot := Vector3.ZERO
	var last_down := false
	var stance_samples := 0
	var planted := true
	var moving := true
	var pose := visual.transform
	var base := foot.position.y if foot != null else 0.0
	var initial := true
	for i in hz + 1:
		actor.position.z = -floorf(i * 60.0 / hz) * speed / 60.0
		rig._process(delta)
		if i <= hz / 5.0:
			continue
		var blend := model._move_blend if model else scout._move_blend
		moving = moving and blend > 0.95
		var sample := 0.0
		if kind in BIPEDS:
			var foot_pos := foot.global_position
			sample = foot.position.y - base
			var down := absf(sample) < 0.0001
			planted = planted and sample >= -0.0001
			if down and last_down and not initial:
				slip = maxf(slip, absf(foot_pos.z - last_foot.z))
				stance_samples += 1
			last_foot = foot_pos
			last_down = down
		elif kind == &"crab":
			sample = model.crab_legs_a[0].rotation.y
		elif kind == &"slime":
			sample = model.body_pivot.position.y
		else:
			sample = model.left_arm.rotation.z
		initial = false
		low = minf(low, sample)
		high = maxf(high, sample)
	_check(moving, tag + " uninterrupted stride")
	_check(high - low > (0.13 if kind == &"slime" else 0.04), tag + " motion amplitude")
	if kind in BIPEDS:
		worst_slip = maxf(worst_slip, slip)
		_check(stance_samples >= 2 and planted and slip < 0.002, tag + " foot contact")
	_check(visual.transform == pose, tag + " root untouched")
	var phase := model._phase if model else scout._walk_phase
	visual.scale = Vector3.ONE * 0.32
	actor.position += Vector3(3, 2, 3)
	rig._process(delta)
	_check(phase == (model._phase if model else scout._walk_phase), tag + " warp is not a step")
	visual.scale = Vector3.ONE
	for i in ceili(hz * 0.3):
		rig._process(delta)
	_check((model._move_blend if model else scout._move_blend) < 0.01, tag + " settled")
	actor.free()
	return phase
