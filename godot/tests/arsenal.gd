extends "res://tests/modes.gd"
## Exercise the actual weapon, projectile and portal views, including the
## transition frames when several things happen on one simulation tick.
const Head = preload("res://scripts/defense/tower_motion.gd")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1280, 720)
	game = Scene.instantiate() as Modes
	game.progress.preview = true
	root.add_child(game)
	await process_frame
	await _enter(4)
	for kind: StringName in [&"arrow", &"mortar", &"frost"]:
		await _weapon(kind)
		battle.reset()
		await process_frame
	await _farm()
	await _enter(108)
	await _crossing()
	await _intermission()
	game.queue_free()
	await process_frame
	await process_frame
	print("Arsenal: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _enter(id: int) -> void:
	game.change_stage(id)
	await process_frame
	await process_frame
	normal = game.active as Normal
	battle = normal.battle
	battle.set_physics_process(false)
	normal.camera.snap_duration_sec = 0
	_check(battle.stage.number == id, "entered test island %s" % id)


func _weapon(kind: StringName) -> void:
	battle.gold = 2000
	normal.select_site(0)
	for tier in range(1, 4):
		normal._build(kind)
		var tower: Node3D = normal.towers[0]
		var head := tower.get_node("FiringHead") as Head
		_check(battle.structure(0).level == tier, "%s tier %d" % [kind, tier])
		_check(tower.has_node("Overdrive") == (tier == 3), "upgrade preserves boost socket")
		normal._on_shot(0, tower.global_position + Vector3.RIGHT)
		var gem: Node3D = tower.get_node("EmitterCrystal")
		var muzzle: Node3D = tower.get_node("MuzzlePoint")
		var rest := gem.transform
		var start := muzzle.position
		_check(tower.scale.is_equal_approx(Vector3.ONE), "first shot completes construction")
		head._stroke(0.2)
		_check(not gem.transform.is_equal_approx(rest) and tower.basis.is_equal_approx(Basis.IDENTITY), "independent recoil")
		if kind == &"arrow":
			_check(head._strings.size() == 2 and -head.basis.z.dot(Vector3.RIGHT) > 0.99, "bow aims, base stays")
		if kind == &"mortar":
			var slide := muzzle.position - start
			_check(slide.x < -0.05 and slide.y < -0.05, "muzzle follows the bore")
		if kind == &"frost":
			_check(gem.position.y > rest.origin.y + 0.04, "frost crystal rises")
			if tier > 1:
				_check(not head._parts[0].transform.is_equal_approx(head._rests[0]), "petals open")
		head._stroke(1.0)
		_check(gem.transform.is_equal_approx(rest) and muzzle.position.is_equal_approx(start), "exact return")
	# Start a genuine night while the previous model is still queued for deletion.
	normal.select_site(-1)
	_key(KEY_SPACE)
	_tick(32)
	await process_frame
	await process_frame
	var projectiles := normal.projectiles
	var tower: Node3D = normal.towers[0]
	var head := tower.get_node("FiringHead") as Head
	var crystal: Node3D = tower.get_node("EmitterCrystal")
	_check(head._pulse.is_running(), "live shot")
	var volley: Trial.Shell
	match kind:
		&"arrow":
			_check(projectiles._arrows.size() == 1 and battle.arrows.size() == 1, "one arrow in flight")
			var arrow := battle.arrows[0]
			_check(projectiles._arrows[0].position.is_equal_approx(arrow.sample(arrow.elapsed)), "tip tracks live target")
		&"mortar":
			_check(projectiles._shells.size() == 1 and battle.shells.size() == 1, "one shell in flight")
			volley = battle.shells[0]
			_check(volley.start.distance_to(tower.global_position) > 0.99, "full-size shot origin")
		&"frost":
			_check(normal.board._beams.size() == 1 and battle.enemies[0].chilled > 0, "frost hits on first tick")
	_key(KEY_B)
	var paused := crystal.transform
	var stamp := head._pulse.get_total_elapsed_time()
	var night := normal.art._night_blend
	var core := normal.art._core_crystal.transform
	for i in 5:
		await process_frame
	_check(not projectiles.can_process() and not head.can_process() and not normal.board.can_process(), "overlay pause")
	_check(not normal.art.can_process() and night == normal.art._night_blend and core == normal.art._core_crystal.transform, "book freezes lighting and core")
	_check(paused == crystal.transform and head._pulse.get_total_elapsed_time() == stamp, "no hidden tween drift")
	_key(KEY_B)
	await process_frame
	await process_frame
	_check(normal.art.can_process(), "lighting resumes with the world")
	_check(projectiles.can_process() and head.can_process() and head._pulse.get_total_elapsed_time() > stamp, "resume")
	if kind == &"mortar":
		head._pulse.kill()
		head._delay = 1.0
		for side: float in [1.0, -1.0]:
			head.rotation.y = 3.10 * side
			head._look = -3.10 * side
			head._process(DT)
			_check(is_equal_approx(head.rotation.y, head._look), "heading settles across south")
	normal.select_site(0)
	normal._secondary()
	_check(not normal.towers.has(0), "sale during volley")
	if kind == &"arrow":
		battle._hit(battle.enemies[0], 99999)
		await process_frame
		await process_frame
		_check(battle.arrows.is_empty() and not projectiles._arrows[0].visible, "retired target clears arrow")
	if kind == &"mortar":
		_tick(18)
		await process_frame
		await process_frame
		var ball := projectiles._shells[0]
		_check(ball.visible and ball.position.is_equal_approx(volley.sample(volley.elapsed)), "shell survives sale")
		var trail := (ball.get_child(0) as MeshInstance3D).material_override as ShaderMaterial
		var path: PackedVector3Array = trail.get_shader_parameter("path")
		_check(path.size() == 9 and path[0].is_zero_approx(), "trail joins core")
		_check((ball.position + path[8]).is_equal_approx(volley.sample(volley.elapsed - 0.145)), "trail follows arc")
		_tick(24)
		await process_frame
		await process_frame
		_check(not ball.visible and battle.shells.is_empty(), "impact releases shell")


func _farm() -> void:
	var site := battle.positions.size()
	normal.select_site(site)
	for level in range(1, 4):
		normal.deploy()
		var farm: Node3D = normal.towers[site]
		_check(not farm.has_node("FiringHead"), "a farm has no weapon")
		_check(farm.has_node("SunflowerBed"), "model present at tier %d" % level)
	var farm: Node3D = normal.towers[site]
	var bed := farm.get_node("SunflowerBed") as Normal.SunflowerBed
	var crop := battle.structure(site)
	var expected := battle.farm_yield(crop, false)
	normal.action()
	var gold := battle.gold
	crop.timer = 3.0 * DT
	_tick(2)
	_check(bed._reap == 1.0 and battle.gold == gold, "no fake harvest")
	_tick(1)
	_check(bed._reap == 0.0 and battle.gold == gold + expected, "harvest coincides with payout")
	bed._process(0.27)
	_check(bed._grains[0].visible, "golden grains")
	_key(KEY_B)
	var age := bed._reap
	for i in 3:
		await process_frame
	_check(age == bed._reap, "book freezes harvest")
	_key(KEY_B)
	bed._process(1.0)
	for grain in bed._grains:
		_check(not grain.visible, "harvest settled")
	_check(battle.gold == gold + expected, "harvest animation gives no extra gold")


func _crossing() -> void:
	normal.camera.snap_to_quadrant(battle.stage.views[0])
	_key(KEY_SPACE)
	_tick(215)
	var first := battle.enemies[0].actor
	_key(KEY_E)
	_tick(65)
	var pair := normal.portals
	pair._process(0.2)
	_check(first.needs_portal and first.portal_progress > 0.0, "front group transfers")
	_check(pair._gates.size() == 2, "one pair for the crossing")
	for gate in pair._gates:
		var at := first.portal_exit if gate.outward else first.portal_entry
		_check(gate.visible and gate.position.is_equal_approx(at + pair.LIFT), "gate at correct lip")
		_check(gate.film.next_pass == gate.hint, "occluded edge guide")
	var pose := first.visual.scale
	_check(pose.x < pose.y and pose.z == pose.x, "subtle squeeze")
	var stamp := pair._clock
	var rig := first.visual.get_node("Rig") as Node3D
	_key(KEY_L)
	for i in 3:
		await process_frame
	_check(not pair.can_process() and pair._clock == stamp and first.visual.scale == pose, "chart freezes crossing")
	_check(not rig.can_process(), "creature motion pauses with board")
	_key(KEY_L)
	_check(rig.can_process(), "creature motion resumes with board")
	_tick(44)
	_check(first.visual.scale.is_equal_approx(Vector3.ONE), "emerges at normal size")
	_tick(250)
	pair._process(0.2)
	for gate in pair._gates:
		_check(not gate.visible, "fade after final traveler")
	var count := pair._gates.size()
	pair._mark(Vector3.ZERO, false, 0.32)
	pair._mark(Vector3.ZERO, false, 0.1)
	pair._mark(Vector3.ONE, true, 0.65)
	_check(pair._gates.size() == count, "coincident travelers share reusable pool")
	for gate in pair._gates:
		_check(is_equal_approx(gate.energy, 1.0), "strongest pulse wins")


func _intermission() -> void:
	# Last enemy gone just as the mobile pad starts moving. A choice keeps
	# both gameplay and scenery on that frame until the player returns.
	await _enter(102)
	_key(KEY_SPACE)
	_key(KEY_G)
	_tick(5)
	var fraction: float = battle.slide[0]
	_check(fraction > 0 and fraction < 1, "platform moving before dawn")
	battle.kills = battle.total
	battle._resolve()
	battle.set_physics_process(true)
	for i in 6:
		await process_frame
	_check(normal.ui.choices.visible and not battle.can_process() and not normal.art.can_process(), "blessing pauses whole island")
	_check(battle.slide[0] == fraction, "no movement behind blessings")
	normal.ui.choices._process(0.31)
	_key(KEY_1)
	for i in 4:
		await process_frame
	_check(not normal.ui.choices.visible and battle.can_process() and normal.art.can_process(), "choice restores world")
	_check(battle.slide[0] > fraction, "platform resumes")
	const Practice = preload("res://scripts/defense/defense_sandbox.gd")
	game.change_stage(Campaign.Stage.PRACTICE)
	await process_frame
	await process_frame
	var practice := game.active as Practice
	_key(KEY_L)
	var clock := practice.art._elapsed
	for i in 5:
		await process_frame
	_check(not practice.art.can_process() and practice.art._elapsed == clock, "practice chart freezes scenery")
	_key(KEY_L)
	await process_frame
	await process_frame
	_check(practice.art.can_process() and practice.art._elapsed > clock, "practice scenery resumes")
