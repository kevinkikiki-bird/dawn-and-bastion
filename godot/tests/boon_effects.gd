extends SceneTree
## godot --headless --fixed-fps 60 --path godot --script res://tests/boon_effects.gd
## The campaign trial, weapons, clock, navigation and enemies are real. Small
## in-memory waves and forced offers isolate individual effects. No save file.
const Battle = preload("res://scripts/defense/campaign_trial.gd")
const Nav = preload("res://scripts/navigation/navigation_controller.gd")
const Camera = preload("res://scenes/camera/ortho_orbit_camera.tscn")
const DT: float = 1.0 / 60.0
const SPAWN_FRAMES: int = 31
# The low and high pads covering the west gate on island 8.
const LOW: int = 15
const HIGH: int = 0

class Island extends Node3D:
	var stage: Battle.Stage

	func get_static_graph_definition() -> Dictionary:
		return stage.graph_definition()


var island: Island
var t: Battle
var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)


func _mount(number: int) -> void:
	island = Island.new()
	root.add_child(island)
	t = Battle.new(number)
	island.stage = t.stage
	var nav := Nav.new()
	var camera: OrthoOrbitCamera = Camera.instantiate()
	island.add_child(nav)
	island.add_child(camera)
	t.configure(nav, camera)
	island.add_child(t)
	t.set_physics_process(false)
	for i: int in range(t.stage.farm_limit):
		t.fields.append(Vector3(-5, 0, i + 1))
	_check(nav.on_view_snapped(0, camera.get_current_revision(), camera, []).accepted, "register island routes")


func _tick(frames: int) -> void:
	for i: int in range(frames):
		t._physics_process(DT)


func _grant(id: StringName) -> void:
	_check(t.allows_boon(id) and id not in t.boons, "eligible " + str(id))
	t.offers.assign([id])
	_check(t.choose(0) and t.boons.back() == id and t.offers.is_empty(), "choose " + str(id))


func _reset(gifts: Array[StringName] = []) -> void:
	t.reset()
	t.stage.waves = Battle.Stage.Data.LEVELS[t.stage.number].waves
	for id: StringName in gifts:
		_grant(id)


func _start(kinds: Array[StringName], final: bool = false) -> void:
	# Spawn the group in one tick in a stable order. The second night lets us
	# distinguish an ordinary dawn from a victory on the last enemy.
	var wave: Array = []
	for kind: StringName in kinds:
		wave.append([kind, 1, 0.001, 0])
	t.stage.waves = [wave] if final else [wave, [[&"slime", 1, 1.0, 0]]]
	_check(t.start(), "start " + str(kinds))
	_tick(SPAWN_FRAMES)
	_check(t.enemies.size() == kinds.size(), "spawn " + str(kinds))


func _enemies() -> void:
	_reset()
	_start([&"crab", &"ray", &"boss", &"golem", &"goblin", &"bat", &"slime"])
	for enemy: Battle.Enemy in t.enemies:
		var data: Dictionary = Battle.STATS[enemy.kind]
		var air: bool = enemy.kind in [&"bat", &"ray"]
		var lane: int = t.stage.route_index(0, t.branch, air)
		_check(enemy.health == roundi(data.hp * t.stage.health_scale(1)) and enemy.health == enemy.max_health,
			"scaled spawn HP " + str(enemy.kind))
		_check(enemy.armor == data.armor and enemy.reward == data.reward and enemy.core_damage == data.damage,
			"spawn stats " + str(enemy.kind))
		_check(enemy.actor.route == t.nav.get_route(lane) and enemy.flying == air and enemy.actor.airborne == air,
			"correct route " + str(enemy.kind))
		_check(is_equal_approx(enemy.base_speed * t.nav.speed, data.speed), "movement " + str(enemy.kind))
	_check(t.enemies[0].resistance == 0.60 and t.enemies[2].resistance == 0.45, "crab and boss slow resistance")
	_check(t.enemies[1].armor == 0 and t.enemies[1].health > t.enemies[5].health, "ray is sturdier than bat")


func _authored_wave() -> void:
	# No wave edits here. Test both new enemies through the real fourth
	# night, allowing either survival or defeat as the island is tuned.
	_reset([&"falcon", &"anchor", &"compass"])
	t.night = 4
	_check(t.build(4, &"arrow") and t.build(5, &"frost") and t.build(7, &"mortar"), "place mixed defense")
	_check(t.start(), "start authored night")
	var seen: Dictionary = {}
	for frame: int in range(3600):
		if t.phase != Battle.Phase.DEFEND:
			break
		_tick(1)
		for enemy: Battle.Enemy in t.enemies:
			seen[enemy.kind] = true
	_check(seen.has(&"crab") and seen.has(&"ray") and t.kills > 0, "encounter both new units in live campaign")
	_check(t.phase != Battle.Phase.DEFEND and t.enemies.is_empty() and t.arrows.is_empty() and t.shells.is_empty(),
		"authored night settles cleanly")


func _aim() -> void:
	for kind: StringName in [&"arrow", &"frost", &"mortar"]:
		for falcon: bool in [false, true]:
			_reset()
			if falcon:
				_grant(&"falcon")
			_start([&"crab", &"ray"])
			var crab := t.enemies[0]
			var ray := t.enemies[1]
			# Make the slower ground unit closer to the core than the flyer.
			crab.actor.advance(crab.actor.road, t.nav.remaining_cost(crab.id) - t.nav.remaining_cost(ray.id) + 0.5, false)
			_check(t.build(HIGH, kind) and t.in_range(HIGH, crab.actor.position) and t.in_range(HIGH, ray.actor.position),
				"both in range " + str(kind))
			var target := ray if falcon and kind != &"mortar" else crab
			_check(t._choose_target(HIGH) == target, "priority %s falcon=%s" % [kind, falcon])
			_check(t._choose_target(HIGH, [crab]) == (null if kind == &"mortar" else ray), "air eligibility " + str(kind))
			_tick(1)
			var gun := t.gun_at(HIGH)
			match kind:
				&"arrow":
					_check(t.arrows.size() == 1 and t.arrows[0].enemy == target, "actual arrow target")
					t.sell(HIGH)
					_tick(20)
					var expected := roundi(gun.damage * 1.25) if falcon else gun.damage - crab.armor
					_check(target.max_health - target.health == expected and target.pending == 0, "arrow impact after sale")
				&"frost":
					_check(target.chilled > 0 and target.max_health - target.health == roundi(gun.damage * (1.25 if falcon else 1.0)),
						"actual beam ignores armor and applies air bonus")
				&"mortar":
					_check(t.shells.size() == 1 and t.shells[0].target == crab.actor.position, "shell remains ground-only")


func _equipment() -> void:
	_reset()
	var base := t.gun_at(LOW)
	_check(t.build(LOW, &"arrow") and t.build(HIGH, &"mortar"), "equip before choosing")
	var mortar := t.gun_at(HIGH)
	var ice := t.preview_building(1, &"frost").gun
	var edge := t.positions[LOW] + Vector3.RIGHT * base.radius * 1.05
	_check(not t.in_range(LOW, edge), "outside old range")
	for id: StringName in [&"pierce", &"magma", &"compass", &"anchor"]:
		_grant(id)
	var gun := t.gun_at(LOW)
	_check(gun.piercing and gun.damage == roundi(base.damage * 1.08) and is_equal_approx(gun.cooldown, base.cooldown / 1.15),
		"pierce damage and rate")
	_check(t.in_range(LOW, edge) and is_equal_approx(gun.radius, base.radius * 1.10)
		and is_equal_approx(gun.speed, base.speed * 1.25), "compass extends reach and arrow speed")
	_check(is_equal_approx(t.gun_at(HIGH).radius, mortar.radius * 1.10)
		and is_equal_approx(t.preview_building(1, &"frost").gun.radius, ice.radius * 1.10), "compass on mortar and frost")
	_check(is_equal_approx(t.gun_at(HIGH).splash, mortar.splash * 1.18), "magma expands splash")
	t.sell(HIGH)
	_start([&"crab"])
	var crab := t.enemies[0]
	var arrow := t.arrows[0]
	var distance := Battle.Layout.floor_point(arrow.start).distance_to(Battle.Layout.floor_point(crab.actor.position))
	_check(is_equal_approx(arrow.flight_time, distance / gun.speed) and arrow.damage == gun.damage, "faster piercing projectile")
	_check(t.build(LOW, &"arrow") and t.sell(LOW), "upgrade then sell in flight")
	_tick(20)
	_check(crab.max_health - crab.health == roundi(gun.damage * 1.25), "anchor rewards armored target even when piercing")


func _frost() -> void:
	_reset([&"frost", &"hourglass"])
	_check(t.build(LOW, &"frost"), "place frost tower")
	var gun := t.gun_at(LOW)
	_check(gun.arrows == 2 and is_equal_approx(gun.duration, Battle.Rules.ICE_TIME[0] + 0.8)
		and is_equal_approx(gun.cooldown, Battle.Rules.ICE_PERIOD[0] / 1.15), "hourglass and extra chain")
	_start([&"crab", &"ray"])
	t.sell(LOW)
	for enemy: Battle.Enemy in t.enemies:
		var slow := 1.0 - (1.0 - gun.chill) * (1.0 - enemy.resistance)
		_check(is_equal_approx(enemy.actor.speed_factor, enemy.base_speed * slow)
			and is_equal_approx(enemy.chilled, gun.duration), "slow strength and duration " + str(enemy.kind))
		_check(enemy.max_health - enemy.health == roundi(gun.damage * 1.18), "frost affects both beam hits")
	_tick(roundi(gun.duration * 60) - 1)
	_check(t.enemies[0].chilled > 0, "slow active before final tick")
	_tick(1)
	_check(t.enemies[0].chilled == 0 and t.enemies[0].actor.speed_factor == t.enemies[0].base_speed, "slow ends on time")


func _thresholds() -> void:
	_reset([&"frost", &"anchor", &"prism", &"falcon"])
	_start([&"boss", &"ray"])
	# Isolate the exact 35% boundary from wave health rounding.
	for enemy: Battle.Enemy in t.enemies:
		enemy.max_health = 1000
		enemy.health = 351
		enemy.slow(0.6, 2.0)
		t._hit(enemy, 100)
		_check(enemy.health == 351 - 143, "crossing threshold does not boost this hit " + str(enemy.kind))
		enemy.health = 350
		t._hit(enemy, 100)
		_check(enemy.health == 350 - 178, "additive bonuses at 35% " + str(enemy.kind))
		t._hit(enemy, 10)
		_check(enemy.health == 350 - 178 - 18, "one rounding below threshold " + str(enemy.kind))


func _lightning() -> void:
	for echo: bool in [false, true]:
		_reset()
		if echo:
			_grant(&"thunder")
		_start([&"boss"])
		var boss := t.enemies[0]
		_check(t.strike(boss.actor.position), "cast lightning")
		var damage := Battle.Rules.lightning(1, false)
		_check(boss.max_health - boss.health == (roundi(damage * 1.35) if echo else damage), "thunder damage")
		var seconds := 7 if echo else 9
		_check(t.zap_left == seconds and t.zap_cooldown() == seconds, "thunder cooldown")
		var speed := boss.actor.speed_factor
		boss.slow(0.6, 3.0)
		_check(boss.actor.speed_factor == speed and boss.chilled == 1.4, "weak slow cannot extend a stronger one")
		_tick(seconds * 60 - 1)
		_check(not t.strike(boss.actor.position), "cannot cast one tick early")
		_tick(1)
		_check(t.zap_left == 0 and t.strike(boss.actor.position), "recast exactly at %d seconds" % seconds)


func _burn() -> void:
	_reset()
	_check(t.build(LOW, &"mortar"), "unmodified mortar")
	_start([&"boss"])
	var cooldown := roundi(t.gun_at(LOW).cooldown * 60)
	_tick(cooldown - 1)
	_check(t.shells.is_empty() and t.enemies[0].burn_ticks == 0, "no unearned burn or premature second shot")
	_tick(1)
	_check(t.shells.size() == 1 and not t.shells[0].burn, "second shot on exact cooldown tick")
	_reset([&"magma", &"ember"])
	_start([&"crab", &"ray", &"goblin"])
	var crab := t.enemies[0]
	var ray := t.enemies[1]
	var runner := t.enemies[2]
	_check(t.build(LOW, &"mortar"), "place burning mortar")
	t._shoot(LOW, crab)
	var shell := t.shells[0]
	var damage := roundi(Battle.Rules.SHELL_DAMAGE[0] * 1.22)
	_check(shell.burn and shell.damage == damage and t.sell(LOW), "magma and ember persist after sale")
	_tick(38)
	_check(crab.health == crab.max_health and crab.burn_ticks == 0, "no premature splash")
	_tick(1)
	_check(crab.health == crab.max_health - damage and crab.burn_ticks == 2, "center ignores armor")
	var outer := roundi(damage * 0.75)
	_check(runner.max_health - runner.health == outer and runner.burn_damage == roundi(outer * 0.18), "outer damage and burn")
	_check(ray.health == ray.max_health and ray.burn_ticks == 0, "no splash or burn on airborne unit")
	var tick_damage := roundi(damage * 0.18)
	_tick(59)
	_check(crab.health == crab.max_health - damage, "first second has not elapsed")
	_tick(1)
	_check(crab.health == crab.max_health - damage - tick_damage and crab.burn_ticks == 1, "first burn tick")
	_tick(60)
	_check(crab.health == crab.max_health - damage - 2 * tick_damage and crab.burn_ticks == 0 and crab.burn_damage == 0,
		"burn ends after two seconds")


func _refresh_burn() -> void:
	_reset([&"ember"])
	_start([&"boss"])
	var boss := t.enemies[0]
	_check(t.build(LOW, &"mortar") and t.build(LOW, &"mortar"), "strong mortar")
	var strong := t.gun_at(LOW).damage
	t._shoot(LOW, boss)
	t.sell(LOW)
	_tick(39)
	_check(t.build(HIGH, &"mortar"), "weaker mortar")
	var weak := t.gun_at(HIGH).damage
	t._shoot(HIGH, boss)
	t.sell(HIGH)
	_tick(39)
	var burn := roundi(strong * 0.18)
	_check(strong > weak and boss.burn_damage == burn and boss.burn_ticks == 2, "keep strongest effect without stacking")
	var after_hits := boss.max_health - strong - weak
	_tick(21)
	_check(boss.health == after_hits - burn, "second shell does not postpone first tick")
	_check(t.build(HIGH, &"mortar"), "refresh after first tick")
	t._shoot(HIGH, boss)
	t.sell(HIGH)
	_tick(39)
	_check(boss.burn_ticks == 2 and boss.burn_damage == burn, "refresh duration without stacking damage")
	_tick(21 + 120)
	_check(boss.health == after_hits - weak - 3 * burn and boss.burn_ticks == 0, "no extra burn stream")


func _settlement() -> void:
	for final: bool in [false, true]:
		_reset([&"ember"])
		_start([&"boss"], final)
		var boss := t.enemies[0]
		t.build(LOW, &"mortar")
		var damage := t.gun_at(LOW).damage
		boss.health = damage + roundi(damage * 0.18)
		t._shoot(LOW, boss)
		t.sell(LOW)
		_tick(39 + 59)
		_check(boss.health == boss.burn_damage and t.phase == Battle.Phase.DEFEND, "last burn about to kill")
		t.build(LOW, &"mortar")
		t.build(HIGH, &"arrow")
		t._shoot(LOW, boss)
		t._shoot(HIGH, boss)
		var cash := t.gold
		_tick(1)
		_check(t.phase == (Battle.Phase.REPORT if final else Battle.Phase.PLAN) and t.kills == 1, "burn resolves once")
		_check(t.nav.get_unit(boss.id) == null and t.enemies.is_empty() and t.shells.is_empty() and t.arrows.is_empty(),
			"last burn cancels pending projectiles")
		_tick(120)
		_check(t.gold == cash + boss.reward + (0 if final else Battle.Rules.dawn(1)) and t.offers.is_empty() == final,
			"no extra settlement after last burn")
	_reset([&"ember"])
	_start([&"crab", &"ray"])
	var crab := t.enemies[0]
	var ray := t.enemies[1]
	t.build(LOW, &"mortar")
	t._shoot(LOW, crab)
	t.sell(LOW)
	_tick(39)
	t.build(LOW, &"arrow")
	t._shoot(LOW, crab)
	t.core = 1
	ray.actor.advance(ray.actor.road, t.nav.remaining_cost(ray.id) - 0.001, false)
	_tick(1)
	_check(t.core == 0 and t.phase == Battle.Phase.REPORT and t.enemies.is_empty() and t.arrows.is_empty()
		and t.nav.get_unit(crab.id) == null and t.offers.is_empty(), "lethal arrival clears burning target and arrow")


func _economy() -> void:
	_reset()
	var cash := t.gold
	_grant(&"craft")
	_check(t.gold == cash + 12 and t.price(LOW, &"arrow") == Battle.COSTS[&"arrow"][0], "craft gift only discounts upgrades")
	t.build(LOW, &"arrow")
	for tier: int in [1, 2]:
		var cost := roundi(Battle.COSTS[&"arrow"][tier] * 0.88)
		var before := t.gold
		_check(t.price(LOW, &"arrow") == cost and t.build(LOW, &"arrow") and t.gold == before - cost, "craft upgrade %d" % tier)
	_check(t.refund(LOW) == roundi((cash + 12 - t.gold) * 0.75), "refund uses discounted spend")
	for purse: int in [100, 300]:
		_reset()
		t.gold = purse
		_grant(&"vault")
		_check(t.gold == purse + 15, "vault advance")
		t._dawn()
		var expected := Battle.Rules.dawn(1) + mini(28, roundi((purse + 15) * 0.14))
		_check(t.dawn_income == expected and t.gold == purse + 15 + expected, "vault interest and cap")


func _farms() -> void:
	_reset()
	var field := t.positions.size()
	var initial := t.gold
	t.core -= 20
	var hp := t.core
	_grant(&"harvest")
	_grant(&"orchard")
	_grant(&"shield")
	_check(t.gold == initial + 12 and t.core == hp + 25 and t.max_core == t.stage.durability + 25, "harvest and shield grants")
	_check(t.build(field, &"farm") and t.build(field + 1, &"farm"), "two early plots")
	var farm := t.structure(field)
	_start([&"boss"])
	var before := t.gold
	_tick(299 - SPAWN_FRAMES)
	_check(t.mature_harvest(farm) == 0, "immature at frame 299")
	_tick(1)
	var low := roundi(Battle.FARM_DAWN[0] * 1.25)
	_check(t.mature_harvest(farm) == low, "ripe after five seconds")
	_tick(59)
	_check(t.gold == before, "first farm payout not early")
	_tick(1)
	_check(t.gold == before + 2 * (roundi(Battle.FARM_GOLD[0] * 1.25) + 3), "orchard flat gain after harvest multiplier")
	_check(t.build(field, &"farm"), "upgrade during combat")
	_tick(299)
	_check(t.mature_harvest(farm) == low, "retain mature tier during upgrade")
	_tick(1)
	var middle := roundi(Battle.FARM_DAWN[1] * 1.25)
	_check(t.mature_harvest(farm) == middle, "upgrade matures on own clock")
	_check(t.build(field, &"farm") and t.build(field + 2, &"farm"), "late upgrade and planting")
	t._hit(t.enemies[0], t.enemies[0].health)
	_check(t.dawn_income == Battle.Rules.dawn(1) + low + middle, "only mature tiers paid")
	_check(t.core == hp + 25 + 5 + 2 * 2, "shield plus exactly two orchard repairs")
	_grant(&"craft")
	_check(t.start() and t.mature_harvest(farm) == 0, "fresh season resets maturity")
	_tick(300)
	_check(t.mature_harvest(farm) == roundi(Battle.FARM_DAWN[2] * 1.25), "last night's upgrade now yields at top tier")


func _pearl() -> void:
	_reset()
	t.core -= 20
	_grant(&"pearl")
	_check(t.core == t.max_core - 10, "pearl immediately heals ten")
	_start([&"ray", &"crab"])
	var hp := t.core
	for frame: int in range(600):
		if t.leaks > 0:
			break
		_tick(1)
	_check(t.leaks == 1 and t.blocked_damage == 12 and t.core == hp - (Battle.STATS[&"ray"].damage - 12), "first leak mitigated")
	hp = t.core
	_tick(600)
	_check(t.phase == Battle.Phase.PLAN and t.leaks == 2 and t.blocked_damage == 0
		and t.core == hp - Battle.STATS[&"crab"].damage, "second leak unprotected")
	hp = t.core
	_grant(&"craft")
	_check(t.start(), "start next night with pearl")
	_tick(600)
	_check(t.phase == Battle.Phase.REPORT and t.core == hp and t.blocked_damage == Battle.STATS[&"slime"].damage,
		"pearl resets each night and blocks only actual damage")
	_reset([&"pearl"])
	_check(t.core == t.max_core, "pearl healing capped")


func _restrictions() -> void:
	_reset()
	_start([&"crab"])
	t._hit(t.enemies[0], t.enemies[0].health)
	_check(t.stage.armory >= 3 and not t.allows_boon(&"falcon") and &"falcon" not in t.offers,
		"no air priority blessing without flyers")
	var limited := Battle.new(Battle.Stage.BUDGET)
	limited._dawn()
	_check(limited.offers.is_empty() and limited.gold == limited.stage.initial_gold, "no blessings or dawn income on a budget")
	limited.free()


func _portal() -> void:
	# The short Coral channel hides a burning enemy mid-transfer. Neither
	# aiming nor a new lightning strike may hit it during that interval.
	_reset([&"ember"])
	_check(t.rotate_bridge() >= 0, "open channel")
	_start([&"boss"])
	var boss := t.enemies[0]
	var fork := boss.actor.route[1]
	for frame: int in range(240):
		if boss.actor.past_fork(fork):
			break
		_tick(1)
	_check(t.rotate_bridge() == 1 and boss.actor.needs_portal, "rotate away after boss commits")
	_check(t.build(0, &"mortar") and t._choose_target(0) == boss, "target portal entrance")
	t._shoot(0, boss)
	t.sell(0)
	for frame: int in range(120):
		if boss.actor.inside_portal():
			break
		_tick(1)
	var hp := boss.health
	var remaining := boss.burn_timer
	_check(boss.actor.inside_portal() and boss.burn_ticks == 2, "burning target enters portal")
	_check(t.build(0, &"arrow") and t.in_range(0, boss.actor.position) and t._choose_target(0) == null, "portal hides target")
	_check(t.strike(boss.actor.position) and boss.chilled == 0, "portal avoids lightning")
	t.sell(0)
	_tick(60)
	_check(boss.actor.inside_portal() and boss.health == hp and boss.burn_timer == remaining, "pause burn during transfer")
	_tick(60)
	_check(not boss.actor.inside_portal() and boss.health == hp - boss.burn_damage and boss.burn_ticks == 1,
		"resume burn after transfer")


func _pool() -> void:
	_check(Battle.BOONS.size() == 16, "sixteen blessings")
	for left: int in range(Battle.BOONS.size(), 0, -1):
		t._dawn()
		_check(t.offers.size() == mini(left, 3) and not t.can_build(), "offers remaining %d" % left)
		for id: StringName in t.offers:
			_check(t.offers.count(id) == 1 and id not in t.boons and t.allows_boon(id), "eligible unique offer " + str(id))
		_check(not t.choose(t.offers.size()) and t.choose(0) and not t.choose(0), "pick exactly once")
	t._dawn()
	_check(t.offers.is_empty() and t.boons.size() == 16 and t.can_build() and t.start(), "empty pool lets endless run continue")
	_tick(40)
	_check(t.phase == Battle.Phase.DEFEND and not t.enemies.is_empty(), "wave spawns after exhausting pool")
	t.reset()
	_check(t.boons.is_empty() and t.max_core == t.stage.durability and t.zap_cooldown() == 9 and t.enemies.is_empty(),
		"restart forgets all effects")


func _run() -> void:
	seed(804203)
	_mount(8)
	_enemies()
	_authored_wave()
	_aim()
	_equipment()
	_frost()
	_thresholds()
	_lightning()
	_burn()
	_refresh_burn()
	_settlement()
	_economy()
	_farms()
	_pearl()
	_restrictions()
	island.queue_free()
	await process_frame
	_mount(Battle.Stage.CORAL)
	_portal()
	island.queue_free()
	await process_frame
	_mount(Battle.Stage.ENDLESS)
	_pool()
	island.queue_free()
	await process_frame
	print("Boon effects: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
