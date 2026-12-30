extends SceneTree
## Headless policy comparisons, not a player win-rate estimator.
## godot --headless --path godot -s res://tests/balance_lab.gd -- --out=/tmp/lab.jsonl
## See tools/balance/README.md for the policies, sampling and metric definitions.
const Battle = preload("res://scripts/defense/campaign_trial.gd")
const Nav = preload("res://scripts/navigation/navigation_controller.gd")
const Camera = preload("res://scenes/camera/ortho_orbit_camera.tscn")
const Rig = preload("res://scripts/defense/island_mechanisms.gd")
const DT := 1.0 / 60.0
const PRESETS := {"quick": 1, "small": 4, "full": 12}
const POLICIES := ["opening", "arrow", "spread", "mixed", "frost", "rush", "active"]
const BIAS := [0.0, 0.18, 0.37, 0.64]

class Island extends Node3D:
	var stage: Battle.Stage

	func get_static_graph_definition() -> Dictionary:
		return stage.graph_definition()


# Observe outcomes at the game's settlement hooks. An escaped actor has
# already left nav, so its progress is recorded directly as 100%.
class Trial extends Battle:
	var advances: Array[float] = []
	var boss_advance: float
	var bounties: int
	var combat_income: int
	var harvest: int
	var settlement: int
	var escaped: Dictionary
	var hp_spawned: int
	var lost_hp: int

	func begin_sample() -> void:
		advances.clear()
		boss_advance = 0.0
		bounties = 0
		combat_income = 0
		harvest = 0
		settlement = 0
		escaped = {}
		hp_spawned = 0
		lost_hp = 0

	func _on_defeat(enemy: Enemy) -> void:
		var distance: float = nav.get_route_cost(stage.route_index(enemy.lane, branch, enemy.flying))
		var fraction: float = clampf(1.0 - nav.remaining_cost(enemy.id) / distance, 0, 1)
		advances.append(fraction)
		if enemy.kind == &"boss":
			boss_advance = maxf(boss_advance, fraction)
		var before: int = gold
		super(enemy)
		bounties += gold - before

	func _on_leak(enemy: Enemy) -> void:
		advances.append(1.0)
		if enemy.kind == &"boss":
			boss_advance = 1.0
		escaped[enemy.kind] = escaped.get(enemy.kind, 0) + 1
		var before: int = core
		super(enemy)
		lost_hp += before - core

	func _dawn() -> void:
		for building: Building in structures.values():
			if building.kind == &"farm":
				# Older campaigns pay every field at dawn. New ones gate the
				# payment on time worked, even for a short, clean wave.
				if has_method("mature_harvest"):
					harvest += int(call("mature_harvest", building))
				else:
					harvest += farm_yield(building, true)
		var before: int = gold
		super()
		settlement = gold - before


var t: Trial
var levels: Array[int] = []
var policies: Array = POLICIES.duplicate()
var seeds: Array[int] = []
var output: FileAccess
var policy: String
var view: int = 0
var bias: Array[float] = []
var roads: Dictionary = {}
var weights: Dictionary = {}
var actions: Array[Dictionary] = []
var failed: bool = false
var rules_hash: String
var policy_hash: String


func _initialize() -> void:
	call_deferred("_run")


func _options() -> bool:
	# A standalone experiment may supply its own levels and policy variants.
	if levels.is_empty():
		for level: int in Battle.Stage.Data.LEVELS:
			if level < 200:
				levels.append(level)
		levels.sort()
	var options := {}
	for arg: String in OS.get_cmdline_user_args():
		var parts := arg.split("=", true, 1)
		if parts.size() != 2 or parts[1].is_empty() or parts[0] in options or parts[0] not in [
				"--preset", "--levels", "--strategies", "--seeds", "--out"]:
			return false
		options[parts[0]] = parts[1]
	var preset: String = options.get("--preset", "quick")
	if preset not in PRESETS:
		return false
	if options.has("--levels"):
		var available := levels.duplicate()
		levels.clear()
		for value: String in options["--levels"].split(","):
			if not value.is_valid_int() or int(value) not in available or int(value) in levels:
				return false
			levels.append(int(value))
	if options.has("--strategies"):
		var available := policies.duplicate()
		policies.clear()
		for name: String in options["--strategies"].split(","):
			if name not in available or name in policies:
				return false
			policies.append(name)
	if options.has("--seeds"):
		for value: String in options["--seeds"].split(","):
			if not value.is_valid_int() or int(value) < 0 or int(value) > 2147483647 or int(value) in seeds:
				return false
			seeds.append(int(value))
	else:
		seeds.assign(range(PRESETS[preset]))
	var path: String = options.get("--out", "user://balance_lab.jsonl")
	if not path.ends_with(".jsonl"):
		return false
	output = FileAccess.open(path, FileAccess.WRITE)
	if output == null:
		printerr("Cannot write ", path, " (", error_string(FileAccess.get_open_error()), ")")
		return false
	print("Scripted campaigns: ", levels.size() * policies.size() * seeds.size(), " -> ", output.get_path_absolute())
	return true


func _run() -> void:
	if not _options():
		printerr("Use -- --preset=quick|small|full --levels=1,2 --strategies=", ",".join(POLICIES),
				" --seeds=0,1 --out=/tmp/lab.jsonl")
		quit(2)
		return
	# Tag each record so comparisons cannot silently pool different game
	# builds or use different versions of the same scripted policy.
	var digests := ""
	for file: String in ["defense/stage_data", "defense/campaign_stage", "defense/defense_trial",
			"defense/campaign_trial", "navigation/navigation_controller", "navigation/road_graph",
			"navigation/route_unit", "defense/island_mechanisms", "illusion/bridge_alignment"]:
		digests += FileAccess.get_sha256("res://scripts/%s.gd" % file)
	const BALANCE := "res://scripts/defense/campaign_balance.gd"
	if FileAccess.file_exists(BALANCE):
		digests += FileAccess.get_sha256(BALANCE)
	rules_hash = digests.sha256_text().left(16)
	policy_hash = FileAccess.get_sha256("res://tests/balance_lab.gd").left(16)
	var started := Time.get_ticks_msec()
	for level: int in levels:
		var scene := Island.new()
		root.add_child(scene)
		if not _setup(scene, level):
			printerr("Navigation failed on stage ", level)
			failed = true
		var wins := 0
		var clean := 0
		for sample: int in seeds:
			for name: String in policies:
				if failed:
					break
				policy = name
				var result := _play(sample)
				if failed or result.is_empty():
					printerr("Aborted stage=", level, " strategy=", policy, " seed=", sample, " night=", t.night)
					failed = true
					break
				output.store_line(JSON.stringify(result))
				wins += int(result.stars > 0)
				clean += int(result.stars > 0 and result.leaks == 0)
				# Drain queued RouteUnits between games. Neither nav nor the
				# trial advances via the engine's automatic physics clock.
				await process_frame
			if failed:
				break
		output.flush()
		scene.queue_free()
		await process_frame
		if failed or output.get_error() != OK:
			failed = true
			break
		_print_summary(level, wins, clean)
	output.close()
	print("Elapsed %.2fs" % ((Time.get_ticks_msec() - started) / 1000.0))
	quit(int(failed))


func _print_summary(level: int, wins: int, clean: int) -> void:
	print("%d  runs=%d  cleared=%d  no leaks=%d" % [level, seeds.size() * policies.size(), wins, clean])


func _setup(scene: Island, level: int) -> bool:
	t = Trial.new(level)
	scene.stage = t.stage
	var nav := Nav.new()
	var camera: OrthoOrbitCamera = Camera.instantiate()
	camera.snap_duration_sec = 0.0
	scene.add_child(nav)
	scene.add_child(camera)
	t.configure(nav, camera)
	scene.add_child(t)
	t.set_physics_process(false)
	t.enemy_spawned.connect(func(enemy: Battle.Enemy) -> void: t.hp_spawned += enemy.max_health)
	t.income.connect(func(_point: Vector3, amount: int) -> void: t.combat_income += amount)
	# Same neutral plot convention as farm_balance.gd. No bonus channel,
	# extra plots, terrain renderer, campaign save or initial gold edits.
	for i: int in range(t.stage.farm_limit):
		t.fields.append(Vector3(-5, 0, i))
	var pairs: Array[BridgeAnchorPair] = []
	if not t.stage.gaps.is_empty():
		var rig := Rig.new()
		scene.add_child(rig)
		rig.configure(t.stage, [])
		pairs = rig.pairs
		nav.split_fork = t.stage.graph_definition().fork
	# Set the longest walkable optical route once, without moving units.
	view = 0
	var longest := -1.0
	for q: int in range(4 if not pairs.is_empty() else 1):
		if q > 0:
			camera.snap_to_quadrant(q)
		if not nav.on_view_snapped(q, camera.get_current_revision(), camera, pairs).accepted:
			return false
		if nav.get_route_cost() > longest:
			view = q
			longest = nav.get_route_cost()
	if camera.get_committed_quadrant() != view:
		camera.snap_to_quadrant(view)
		if not nav.on_view_snapped(view, camera.get_current_revision(), camera, pairs).accepted:
			return false
	roads.clear()
	for lane: int in range(t.stage.entrances()):
		for air: bool in [false, true]:
			var route := t.stage.route_index(lane, t.branch, air)
			if not nav.get_route(route).is_empty():
				roads[route] = nav.get_walk_sections([route])
	return true


func _night_limit() -> int:
	return t.stage.waves.size()


func _finished() -> bool:
	return t.phase == Battle.Phase.REPORT and (t.stars > 0) == (t.core > 0 and t.night == _night_limit())


func _play(sample: int) -> Dictionary:
	t.reset()
	var game_seed: int = sample * 1009 + t.stage.number
	seed(game_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = game_seed
	var noise: float = BIAS[sample % BIAS.size()]
	bias.clear()
	for site: int in range(t.positions.size()):
		bias.append(1.0 + rng.randf_range(-noise, noise))
	for i: int in range(t.slide.size()):
		if not t.to_high[i]:
			t.move_platform(t.stage.pads.size() + i)
	if not t.slide.is_empty():
		for tick: int in range(60):
			t._physics_process(DT)
	var history: Array[Dictionary] = []
	var leaked := 0
	if t.gold != t.stage.initial_gold or t.core != t.stage.durability or not t.structures.is_empty():
		return {}
	for night: int in range(1, _night_limit() + 1):
		if t.night != night or t.phase != Battle.Phase.PLAN:
			return {}
		var row := _night()
		if failed or row.is_empty():
			return {}
		history.append(row)
		leaked += t.leaks
		if t.phase == Battle.Phase.REPORT:
			break
	if not _finished():
		return {}
	return {"game": rules_hash, "lab": policy_hash, "stage": t.stage.number, "title": t.stage.title,
			"strategy": policy, "seed": sample, "pads": t.positions.size(), "farm_limit": t.stage.farm_limit,
			"noise": noise, "view": view, "branch": t.branch, "stars": t.stars, "leaks": leaked,
			"gold": t.gold, "core": t.core, "max_core": t.max_core, "night_count": _night_limit(),
			"nights": history}


func _night() -> Dictionary:
	t.begin_sample()
	actions = []
	var index := t.night
	var opening := t.gold
	var options := t.offers.duplicate()
	var boon := ""
	if not options.is_empty():
		var pick := _choose()
		boon = options[pick]
		if not t.choose(pick):
			return {}
	var gift := t.gold - opening
	var core_start := t.core
	_weights()
	if policy != "opening" or index == 1:
		_plan()
	var ready := t.gold
	var towers_ready := t.built.size()
	var maxed := 0
	for site: int in t.built:
		maxed += int(t.structure(site).level == Battle.COSTS[t.structure(site).kind].size())
	if failed or not t.start():
		return {}
	var casts := 0
	var ticks := 0
	while t.phase == Battle.Phase.DEFEND and ticks < 60 * 120:
		ticks += 1
		if ticks % 30 == 0:
			casts += int(_combat_action(ticks))
		t._physics_process(DT)
	if t.phase == Battle.Phase.DEFEND or not t.enemies.is_empty() or not t.arrows.is_empty() or not t.shells.is_empty():
		return {}
	if t.advances.is_empty() or t.advances.size() != t.kills + t.leaks or t.advances.size() > t.spawned:
		return {}
	if t.spawned > t.total or (t.core > 0 and t.kills + t.leaks != t.total):
		return {}
	var farm_spent := 0
	var gun_spent := 0
	var total_spent := 0
	for order: Dictionary in actions:
		total_spent += order.cost
		if order.kind == &"farm":
			farm_spent += order.cost
		elif order.kind in Battle.COSTS:
			gun_spent += order.cost
	var ticks_gold := t.combat_income - t.bounties
	if t.gold != opening + gift - total_spent + t.combat_income + t.settlement:
		printerr("Income signals do not reconcile with the purse")
		return {}
	if ticks_gold < 0 or (ticks_gold > 0 and t.farm_count() == 0) or t.settlement < t.harvest:
		return {}
	t.advances.sort()
	var p90 := t.advances[ceili(t.advances.size() * 0.9) - 1]
	return {"night": index, "purse": opening, "offers": options, "boon": boon, "gift": gift,
			"spent_guns": gun_spent, "spent_farm": farm_spent, "orders": actions,
			"gold_ready": ready, "towers_ready": towers_ready, "maxed_ready": maxed, "farms": t.farm_count(),
			"bounties": t.bounties, "farm_tick": ticks_gold, "farm_dawn": t.harvest,
			"dawn_other": t.settlement - t.harvest, "gold_end": t.gold,
			"core_ready": core_start, "core_end": t.core, "max_core": t.max_core, "damage": t.lost_hp,
			"planned": t.total, "spawned": t.spawned, "hp_spawned": t.hp_spawned,
			"kills": t.kills, "leaks": t.leaks, "escaped": t.escaped, "ticks": ticks, "casts": casts,
			"p90": snappedf(p90, 0.001), "boss_max": snappedf(t.boss_advance, 0.001)}


# Half-second decision points. A cast counts only when the strike succeeded.
func _combat_action(tick: int) -> bool:
	if policy != "active":
		return false
	if tick % 120 == 0:
		_buy_gun(tick)
	return t.stage.armory >= 4 and t.zap_left == 0 and _lightning()


func _choose() -> int:
	var priority: Array = ["pierce", "frost", "falcon", "prism", "compass", "craft",
			"magma", "anchor", "hourglass", "shield", "ember", "pearl"]
	match policy:
		"opening", "arrow":
			priority = ["pierce", "falcon", "prism", "compass", "anchor", "shield", "pearl", "craft", "vault"]
		"frost":
			priority = ["frost", "hourglass", "falcon", "magma", "prism", "ember",
					"compass", "anchor", "craft", "shield", "pearl", "pierce"]
		"rush":
			priority = ["harvest", "orchard", "craft", "pierce", "frost", "falcon", "prism",
					"compass", "magma", "anchor", "hourglass", "shield", "pearl"]
		"active":
			priority = ["frost", "pierce", "falcon", "compass", "prism", "craft", "harvest",
					"anchor", "hourglass", "thunder", "magma", "orchard", "ember", "pearl"]
	if t.core < t.max_core * 0.6:
		priority.push_front("shield")
	for name: String in priority:
		var pick := t.offers.find(StringName(name))
		if pick >= 0:
			return pick
	return 0


func _buy(site: int, kind: StringName, tick: int = 0) -> bool:
	var cost := t.price(site, kind)
	if cost <= 0 or cost > t.gold:
		return false
	var before := t.gold
	if not t.build(site, kind) or before - t.gold != cost:
		failed = true
		return false
	actions.append({"tick": tick, "site": site + 1, "kind": kind, "tier": t.structure(site).level, "cost": cost})
	return true


func _plan() -> void:
	var first_field := t.positions.size()
	var arrow_price: int = Battle.COSTS[&"arrow"][0]
	if policy == "rush":
		# Plant up to the cap on day one. Later, reinvest at most half the
		# purse, and only if there are still two dawns to collect.
		if t.night == 1:
			for i: int in range(t.stage.farm_limit):
				if t.gold < arrow_price + t.price(first_field + i, &"farm"):
					break
				_buy(first_field + i, &"farm")
		elif _night_limit() - t.night >= 2:
			var reserve := ceili(t.gold / 2.0)
			for i: int in range(t.farm_count()):
				var site := first_field + i
				if t.gold - t.price(site, &"farm") >= reserve:
					_buy(site, &"farm")
	if policy in ["mixed", "active"] and t.night == 1 and t.stage.farm_limit > 0:
		if t.gold >= 2 * arrow_price + t.price(first_field, &"farm"):
			_buy(first_field, &"farm")
	if policy == "active" and t.night > 1 and _night_limit() - t.night >= 2:
		if t.farm_count() < t.stage.farm_limit and t.gold >= arrow_price + t.price(first_field + t.farm_count(), &"farm"):
			_buy(first_field + t.farm_count(), &"farm")
		elif t.farm_count() > 0 and t.gold >= arrow_price + t.price(first_field, &"farm"):
			_buy(first_field, &"farm")
	while _buy_gun(0):
		pass


func _groups() -> Array:
	return t.stage.waves[t.night - 1]


func _weights() -> void:
	weights.clear()
	for group: Array in _groups():
		var air: bool = Battle.STATS[group[0]].get("air", group[0] in [&"bat", &"ray"])
		var route := t.stage.route_index(group[3], t.branch, air)
		var urgency := sqrt(float(Battle.STATS[group[0]].hp) / 65.0)
		weights[route] = weights.get(route, 0.0) + group[1] * urgency * (1.35 if air else 1.0)


# Project the firing disc onto each visible section. Prices, high ground
# and current blessings come from the same previews as the player HUD.
func _coverage(site: int, gun: Battle.Gun) -> float:
	var center := Battle.Layout.floor_point(t.positions[site])
	var score := 0.0
	for route: int in weights:
		var air := route >= t.stage.route_index(0, t.branch, true)
		if air and gun.splash > 0.0:
			continue
		var covered := 0.0
		for segment: Dictionary in roads[route]:
			var a := Battle.Layout.floor_point(segment.a)
			var edge := Battle.Layout.floor_point(segment.b) - a
			var length := edge.length()
			if is_zero_approx(length):
				continue
			var along := (center - a).dot(edge) / length
			var half_sq := gun.radius * gun.radius - (center - a).length_squared() + along * along
			if half_sq <= 0:
				continue
			var half := sqrt(half_sq)
			covered += segment.cost * (clampf(along + half, 0, length) - clampf(along - half, 0, length)) / length
		score += weights[route] * sqrt(covered / t.nav.get_route_cost(route))
	return score * bias[site]


func _buy_gun(tick: int) -> bool:
	var sequence: Array = [&"arrow"]
	if policy == "frost" and t.stage.armory >= 3:
		sequence = [&"frost", &"mortar", &"frost"]
	elif policy not in ["opening", "arrow"] and t.stage.armory >= 2:
		sequence = [&"arrow", &"frost", &"mortar", &"arrow"] if t.stage.armory >= 3 else [&"arrow", &"mortar"]
	var target: StringName = sequence[t.built.size() % sequence.size()]
	if target == &"mortar" and weights.keys().min() >= t.stage.route_index(0, t.branch, true):
		target = &"arrow"
	var best := 0.0
	var pad := -1
	var kind: StringName
	for site: int in range(t.positions.size()):
		var old := t.structure(site)
		var option := old.kind if old != null else target
		if old == null and t.price(site, option) > t.gold:
			option = &"arrow"
		var cost := t.price(site, option)
		if cost < 1 or cost > t.gold:
			continue
		var tier := 1 if old == null else old.level + 1
		var gun := t.preview_building(site, option, tier).gun
		var score := _coverage(site, gun)
		if tier > 1:
			var eager := policy in ["active", "frost"] or t.built.size() >= 4
			score *= (0.85 if eager else 0.52) * (1.2 if tier == 3 else 1.0)
			if policy == "frost" and option == &"frost":
				score *= 1.3
		if score > best:
			best = score
			pad = site
			kind = option
	return pad >= 0 and _buy(pad, kind, tick)


func _lightning() -> bool:
	var point := Vector3.INF
	var best := 2.5
	for enemy: Battle.Enemy in t.enemies:
		if enemy.actor.inside_portal():
			continue
		var feet := Battle.Layout.floor_point(enemy.actor.global_position)
		var score := 0.0
		for nearby: Battle.Enemy in t.enemies:
			if not nearby.actor.inside_portal() and feet.distance_to(Battle.Layout.floor_point(nearby.actor.global_position)) <= 2.2:
				score += 1.0
		if enemy.kind == &"boss" or t.nav.remaining_cost(enemy.id) < 2.0:
			score += 2.0
		if score > best:
			best = score
			point = enemy.actor.global_position
	return point.is_finite() and t.strike(point)
