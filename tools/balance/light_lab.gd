extends SceneTree
## Scripted openings and complete playthroughs at 60 Hz. A formation is
## one test case, not an estimate of how often people win.
const Island = preload("res://scripts/defense/campaign_sandbox.gd")
const Battle = Island.Campaign
const Stage = Battle.Stage
const DT := 1.0 / 60.0
# Positive slots buy/upgrade arrows, negative slots build a prism, zero
# buys the first real, empty farm plot. Wait until dawn to spend again.
const PLANS := {
	205: [-1, 3, 4, -2, 4, 4, -6],
	206: [-9, 4, 5, 0, 5, 5, -10, 4, 4, 6, 3, 2, 7],
	207: [-9, -8, 10, 0, 10, 10, 3, 3, 3, 7, 7, 7, 6, 6, 6],
}


# Keep the production view, route heights, camera, gates and visual
# offset at optical seams without having to draw thousands of models.
class Lab extends Island:
	func _model(enemy: Trial.Enemy) -> void:
		enemy.actor.visual = Node3D.new()
		enemy.actor.add_child(enemy.actor.visual)


var island: Lab
var t: Battle
var cam: OrthoOrbitCamera
var samples := 0
var failures := 0
var log_file: FileAccess


func _initialize() -> void:
	call_deferred("_run")


func mount(id: int) -> void:
	island = Lab.new(id)
	island.progress.preview = true
	root.add_child(island)
	t = island.battle
	t.set_physics_process(false)
	cam = island.camera
	cam.snap_duration_sec = 0.0
	t.changed.disconnect(island._sync)


func turn(q: int) -> void:
	if q != cam.get_committed_quadrant():
		cam.snap_to_quadrant(q)
	if cam.get_committed_quadrant() != q or t.nav.get_route().is_empty():
		printerr("Invalid orientation ", t.stage.number, " Q", q)
		failures += 1


func night(turn_tick: int = -1, direction: int = 1) -> void:
	if not t.start():
		failures += 1
		return
	for tick in 3600:
		if tick == turn_tick:
			turn(posmod(cam.get_committed_quadrant() + direction, 4))
		t._physics_process(DT)
		if t.phase != Battle.Phase.DEFEND:
			samples += 1
			return
	failures += 1


## L is a lens, A/U/X are tier 1/2/3 arrows. Enumerate equal towers
## in increasing slot order, without counting permutations as new plans.
func placements(pattern: String, slots: Array[int], result: Array[Array]) -> void:
	var i := slots.size()
	if i == pattern.length():
		result.append(slots.duplicate())
		return
	var start := slots[i - 1] + 1 if i and pattern[i - 1] == pattern[i] else 0
	for slot in range(start, t.positions.size()):
		if slot in slots:
			continue
		slots.append(slot)
		placements(pattern, slots, result)
		slots.pop_back()


func openings(q: int, turn_tick: int, pattern: String) -> void:
	var won := 0
	var clean := 0
	var begin := samples
	var best := PackedInt32Array()
	var best_damage := 999
	var options: Array[Array] = []
	placements(pattern, [], options)
	turn(q)
	for i in options.size():
		t.reset()
		if q != cam.get_committed_quadrant():
			turn(q)
		var slots := PackedInt32Array()
		for index in pattern.length():
			var slot: int = options[i][index]
			slots.append(slot + 1)
			var kind := &"spire" if pattern[index] == "L" else &"arrow"
			var tiers := maxi(1, "AUX".find(pattern[index]) + 1)
			for tier in tiers:
				if not t.build(slot, kind):
					printerr("Cannot afford ", pattern, " at ", slots)
					failures += 1
					return
		night(turn_tick)
		var lost := t.max_core - t.core
		won += int(t.core > 0)
		clean += int(t.leaks == 0)
		if lost < best_damage:
			best_damage = lost
			best = slots
		if log_file:
			log_file.store_csv_line(PackedStringArray([t.stage.number, q, turn_tick, int(pattern == "AAA"),
					slots[0], slots[1], slots[2], t.core, t.leaks, t.light.opened, t.light.best]))
		if i % 24 == 23:
			await process_frame
	print("%d Q%d turn=%4d %s %3d/%d survive, %3d clean, first best %s (-%d)" % [
			t.stage.number, q, turn_tick, pattern, won, samples - begin, clean, best, best_damage])


## On the default route, test all formations leaving too little for
## another weapon. Each unused coin may instead go toward a farm.
func budget(prefix: String, start: int, left: int) -> void:
	var arrow: Array = Battle.COSTS[&"arrow"]
	var costs := [Battle.Light.PRICE, arrow[0] + arrow[1] + arrow[2], arrow[0] + arrow[1], arrow[0]]
	if left < mini(arrow[0], Battle.Light.PRICE):
		await openings(0, -1, prefix)
		return
	for i in range(start, costs.size()):
		if costs[i] <= left:
			await budget(prefix + "LXUA"[i], i, left - costs[i])


## For each control pair, keep the seed, purchase queue and gift policy
## fixed. Change only how the player uses the lens, bridge or cargo lifts.
func playthrough(label: String, initial: int, when: int, direction: int, lifts: int, lens: int = 1) -> void:
	var id := t.stage.number
	seed(1234)
	t.reset()
	var orders: Array = PLANS[id].duplicate()
	var results := PackedStringArray()
	var crosses := 0
	var kills := 0
	for i in t.stage.waves.size():
		if t.phase == Battle.Phase.REPORT:
			break
		turn(0 if i == 0 else initial)
		if i > 0 and i <= lifts:
			if t.move_platform(7 + i) != 7 + i:
				failures += 1
				return
			for tick in 60:
				t._physics_process(DT)
		while not orders.is_empty():
			var order: int = orders[0]
			var site := absi(order) - 1 if order else t.positions.size()
			var kind := &"farm" if order == 0 else (&"spire" if order < 0 else &"arrow")
			var price := t.price(site, kind)
			if price > t.gold:
				break
			if price < 0 or not t.build(site, kind):
				failures += 1
				return
			orders.pop_front()
		var ready := t.gold
		night(when * 60 if i > 0 else -1, direction)
		results.append("%d/%d/%d" % [t.core, t.light.crosses, ready])
		crosses += t.light.crosses
		kills += t.kills
		if not t.offers.is_empty():
			if not t.choose(lens if i == 0 else maxi(0, t.offers.find(&"pierce"))):
				failures += 1
				return
	if t.phase != Battle.Phase.REPORT:
		failures += 1
	print("%d %s: %d stars, %d kills, %d crosses; core/crosses/pre-wave gold: %s" % [
			id, label, t.stars, kills, crosses, " ".join(results)])


func routes(id: int) -> void:
	playthrough("fixed", 0, -1, 1, 0)
	match id:
		Stage.FOG_BAY:
			playthrough("early", 0, 6, 1, 0)
			playthrough("turn", 0, 11, 1, 0)
			playthrough("wide-fixed", 0, -1, 1, 0, 0)
			playthrough("wheel", 0, 14, 1, 0, 2)
		Stage.LIGHT_DOCK:
			playthrough("one-lift", 0, -1, 1, 1)
			playthrough("both-lifts", 0, -1, 1, 2)
			playthrough("turn-and-lifts", 0, 11, 1, 2)
		Stage.RAINBOW:
			playthrough("stairs", 3, 12, 1, 0)
			playthrough("early-bridge", 3, 10, -1, 0)
			playthrough("west-bridge", 3, 14, -1, 0)


## Same purchases and initial camera as the route comparisons. The
## variable is the time of the first turn each night after night one.
func timing(id: int) -> void:
	for lens in 3:
		var name: StringName = Battle.Light.POOL[lens]
		if id == Stage.LIGHT_DOCK:
			for lifts in [1, 2]:
				playthrough("%s-lifts-%d" % [name, lifts], 0, -1, 1, lifts, lens)
		else:
			var bay := id == Stage.FOG_BAY
			for second in range(7, 21):
				playthrough("%s-%02ds" % [name, second], 0 if bay else 3, second, 1 if bay else -1, 0, lens)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var mode := ""
	var chosen := 0
	var csv := ""
	for arg in OS.get_cmdline_user_args():
		if mode.is_empty() and arg in ["--budget", "--routes", "--timing", "--all"]:
			mode = arg
		elif chosen == 0 and arg.begins_with("--id=") and arg.trim_prefix("--id=").is_valid_int():
			chosen = int(arg.get_slice("=", 1))
			if chosen == 0:
				failures += 1
		elif csv.is_empty() and arg.begins_with("--csv=") and arg.length() > 6:
			csv = arg.trim_prefix("--csv=")
		else:
			failures += 1
	if failures > 0 or (chosen and chosen not in Stage.LIGHT_ISLES) or (csv and mode not in ["", "--all"]):
		printerr("Use [--id=205|206|207] with --budget, --routes, --timing or [--all] [--csv=output.csv]")
		quit(2)
		return
	if csv:
		if not csv.ends_with(".csv") or FileAccess.file_exists(csv):
			printerr("Choose a new file with the .csv extension.")
			quit(2)
			return
		log_file = FileAccess.open(csv, FileAccess.WRITE)
		if not log_file:
			printerr("Cannot open CSV file: ", FileAccess.get_open_error())
			quit(2)
			return
		log_file.store_line("stage,start,turn_tick,arrows_only,slot,a,b,core,leaks,opened,best")
	for id in Stage.LIGHT_ISLES:
		if chosen != 0 and chosen != id:
			continue
		mount(id)
		await process_frame
		if mode == "--timing":
			timing(id)
		elif mode == "--routes":
			routes(id)
		elif mode == "--budget":
			await budget("", 0, t.stage.initial_gold)
		else:
			await openings(0, -1, "AAA")
			await openings(0, -1, "LAA")
			if mode == "--all":
				for q in range(1, 2 if t.stage.gaps.is_empty() else 4):
					await openings(q, -1, "LAA")
				await openings(0, 390, "LAA")
		island.queue_free()
		await process_frame
	if log_file:
		log_file.close()
	print("Light lab: ", samples, " nights, ", failures, " failures")
	quit(int(failures != 0 or samples == 0))
