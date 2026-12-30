extends SceneTree
## Exercise the dike under mid-wave changes. Each run starts a single night
## with the island's normal opening budget, so this is not a win-rate test.
const Lab = preload("res://tests/breakwater_balance.gd").Lab
const Trial = Lab.Trial
const Dike = Lab.Campaign.Dike
const CASES := 180

var stage: Lab
var rng := RandomNumberGenerator.new()
var turns := 0
var transfers := 0
var switches := 0
var units := 0
var attackers := {}
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	rng.seed = 204191
	stage = Lab.new(Lab.Stage.BREAKWATER)
	stage.progress.preview = true
	root.add_child(stage)
	stage.battle.set_physics_process(false)
	await process_frame
	stage.camera.snap_duration_sec = 0.0
	stage.battle.changed.disconnect(stage._sync)
	for sample in CASES:
		if not _exercise(sample):
			printerr("Invalid traffic or unfinished wave in sample ", sample)
			failures += 1
		if sample % 10 == 9:
			await process_frame
	stage.queue_free()
	await process_frame
	if attackers.size() != 4 or transfers == 0 or turns == 0 or switches == 0:
		printerr("Insufficient coverage: ", attackers)
		failures += 1
	print("Dike traffic: %d cases, %d enemies, %d turns, %d transfers, %d speed changes, %d failures" %
			[CASES, units, turns, transfers, switches, failures])
	quit(int(failures > 0))


func _setup(pattern: int) -> bool:
	var battle := stage.battle
	var kit := battle.dike
	if pattern == 0:
		var sites := range(kit.first, kit.first + kit.tiles.size())
		for i in 5:
			var index := rng.randi_range(0, sites.size() - 1)
			if not battle.build(sites.pop_at(index), &"bulwark"):
				return false
		return true
	if pattern == 1:
		# Leave room in the budget for a new wall during battle.
		return battle.build(0, &"arrow") and battle.build(1, &"beacon") and battle.build(2, &"arrow")
	# One shield beyond the fork on each of the three branches.
	for point: Vector3 in [Vector3(4, 2, 1), Vector3(-4, 2, 1), Vector3(0, 0, -1.125)]:
		var slot := kit.tiles.find(point)
		if slot < 0 or not battle.build(kit.first + slot, &"bulwark"):
			return false
	return battle.build(0, &"arrow") and battle.build(1, &"beacon")


func _exercise(sample: int) -> bool:
	var battle := stage.battle
	var kit := battle.dike
	stage.camera.snap_to_quadrant(sample % 4)
	battle.reset()
	battle.night = 1 + sample % 3
	if not _setup(floori(sample / 3.0) % 3) or not battle.start():
		return false
	var period := rng.randi_range(25, 160)
	var seen := {}
	var passed := {}
	var health := {}
	var occupied := {}
	for tick in 4200:
		if tick > 0 and tick % period == 0:
			var next := (stage.camera.get_committed_quadrant() + rng.randi_range(1, 3)) % 4
			stage.camera.snap_to_quadrant(next)
			if stage.camera.get_committed_quadrant() != next:
				return false
			turns += 1
		if tick > 0 and tick % 147 == 0:
			battle.speedup = not battle.speedup
			switches += 1
		if tick % 95 == 20 and battle.gold >= Dike.WALL_PRICE:
			var slot := kit.first + rng.randi_range(0, kit.tiles.size() - 1)
			var cash := battle.gold
			var built := battle.build(slot, &"bulwark")
			if cash - battle.gold != (Dike.WALL_PRICE if built else 0):
				return false
		battle._physics_process(1.0 / 60.0)
		if battle.phase != Trial.Phase.DEFEND:
			return battle.core == 0 or battle.kills + battle.leaks == battle.total
		for site: int in kit.walls:
			var hp: int = kit.walls[site].hp
			if hp < 0 or hp > health.get(site, Dike.DURABILITY):
				return false
			health[site] = hp
		occupied.clear()
		for wall: Dike.Wall in kit.striking.values():
			if occupied.has(wall):
				return false
			occupied[wall] = true
		for enemy in battle.enemies:
			if not seen.has(enemy.id):
				units += 1
				seen[enemy.id] = true
			var actor := enemy.actor
			if not actor.global_position.is_finite() or (enemy.flying and kit._limits.has(enemy.id)):
				return false
			if actor.inside_portal() and not passed.has(enemy.id):
				transfers += 1
				passed[enemy.id] = true
			if kit.striking.has(enemy.id):
				if enemy.flying or actor.crossing:
					return false
				attackers[enemy.kind] = true
	return false
