extends SceneTree
## A repeatable placement experiment for Double Lantern Dike. Ordinary runs
## hold both arrow towers constant. --all tests all 45 pairs of tower pads.
## Use --route=0 (east), 1 (stairs) or 3 (west) to study one road.
const Island = preload("res://scripts/defense/campaign_sandbox.gd")
const Campaign = Island.Campaign
const Trial = Island.Trial

# Keep the real camera, stairs, paths and offset of the unit on both decks.
# No mesh is needed for the trajectory to follow the unit's visual center.
class Lab extends Island:
	func _model(enemy: Trial.Enemy) -> void:
		enemy.actor.visual = Node3D.new()
		enemy.actor.add_child(enemy.actor.visual)

var island: Lab
var battle: Campaign
var wall_runs := 0
var samples := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	island = Lab.new(Campaign.Stage.BREAKWATER)
	island.progress.preview = true
	root.add_child(island)
	battle = island.battle
	battle.set_physics_process(false)
	await process_frame
	island.camera.snap_duration_sec = 0.0
	# Disconnect battle UI only. In particular, leave nav and the callback
	# assigning the aim point connected.
	battle.changed.disconnect(island._sync)
	var all_pairs := OS.get_cmdline_user_args().has("--all")
	var routes := [0, 1, 3] # Q1 and Q2 share the middle road.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--route="):
			routes = [int(arg.get_slice("=", 1))]
	for q: int in routes:
		island.camera.snap_to_quadrant(q)
		if q not in [0, 1, 2, 3] or battle.nav.get_route().is_empty():
			failures += 1
			continue
		_test_lines()
		await _simulate(q, all_pairs)
	island.queue_free()
	await process_frame
	print("Breakwater balance: %d openings, %d queue trials, %d failures" % [samples, wall_runs, failures])
	quit(int(failures != 0))


## With no support fire the first wave fills the line behind each wall.
## Cover turns, the two approach edges and the high road shared by two views.
func _test_lines() -> void:
	var dike := battle.dike
	var route := battle.nav.get_route()
	for i in dike.tiles.size():
		var site := dike.first + i
		if not dike.on_route(site, route):
			continue
		battle.reset()
		wall_runs += 1
		if not battle.build(site, &"bulwark") or not battle.start():
			failures += 1
			continue
		var safe := true
		var queued := PackedVector3Array()
		for tick in 1800:
			battle._physics_process(1.0 / 60.0)
			if battle.phase != Trial.Phase.DEFEND or dike.walls[site].hp == 0:
				break
			safe = safe and dike.striking.size() <= 1
			queued.clear()
			for enemy in battle.enemies:
				if dike._limits.get(enemy.id, INF) > 0.00001:
					continue
				safe = safe and not enemy.actor.crossing
				var feet := enemy.actor.global_position
				for previous: Vector3 in queued:
					# At a right angle the chord can shrink to gap / sqrt(2).
					safe = safe and feet.distance_to(previous) >= Campaign.Dike.GAP * 0.70
				queued.append(feet)
		if not safe or dike.blows != 7 or dike.walls[site].hp != 0:
			printerr("Queue failure at ", dike.point(site))
			failures += 1


func _simulate(q: int, all_pairs: bool) -> void:
	var survived := 0
	var perfect := 0
	var trial_pair := {}
	var before := samples
	var best := -1
	var worst := 1 << 20
	var count := battle.positions.size()
	for a in count:
		for b in range(a + 1, count):
			if not all_pairs and (a != 0 or b != 2):
				continue
			for lamp in count:
				if lamp == a or lamp == b:
					continue
				for index in battle.dike.tiles.size():
					var wall := battle.dike.first + index
					battle.reset()
					if not (battle.build(a, &"arrow") and battle.build(b, &"arrow") and battle.build(lamp, &"beacon")
							and battle.build(wall, &"bulwark") and battle.start()):
						failures += 1
						continue
					for tick in 3600:
						battle._physics_process(1.0 / 60.0)
						if battle.phase != Trial.Phase.DEFEND:
							break
					if battle.phase == Trial.Phase.DEFEND:
						failures += 1
					samples += 1
					survived += int(battle.core > 0)
					perfect += int(battle.leaks == 0)
					worst = mini(worst, battle.core)
					best = maxi(best, battle.core)
					if a == 0 and b == 2 and battle.dike.point(wall) == Vector3(0, 0, -3) and lamp in [1, 3]:
						trial_pair[lamp] = battle.leaks
						print("Q%d   arrows=1,3   beacon=%d   shield=(0,0,-3)   leaks=%d   hp=%d" % [
							q, lamp + 1, battle.leaks, battle.core])
				await process_frame
			if all_pairs:
				print("Q%d   completed pair %d,%d   samples=%d" % [q, a + 1, b + 1, samples - before])
	var n := samples - before
	print("Q%d   n=%d   survived=%d   clean=%d   core=%d..%d" % [q, n, survived, perfect, worst, best])
	# Moving one lamp across the road should matter with the same money.
	# Fixed arrows 1 and 3 cover enough of the west road to survive with
	# as little as five core HP. Only the all-pairs study includes dead zones.
	if trial_pair.get(1, -1) != 0 or trial_pair.get(3, 0) <= 0:
		failures += 1
	if n != (5760 if all_pairs else 128) or best != battle.max_core or worst > (0 if all_pairs else 5):
		failures += 1
