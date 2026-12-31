extends "res://scripts/defense/defense_trial.gd"
## Each island owns its towers, clock and rewards. Flight paths stay direct
## even when a crank or a camera change reroutes the ground queue.
signal income(point: Vector3, amount: int)
signal harvested(site: int)

const Light = preload("res://scripts/defense/prism_light.gd")
const Dike = preload("res://scripts/defense/breakwater.gd")
const Stage = preload("res://scripts/defense/campaign_stage.gd")
const Rules = preload("res://scripts/defense/campaign_balance.gd")
const STATS = Rules.STATS
const COSTS = Rules.COSTS
const FARM_DAWN = Rules.FARM_DAWN
const FARM_GOLD = Rules.FARM_GOLD
const FARM_PERIOD = Rules.FARM_PERIOD
const REQUIREMENTS = Rules.REQUIREMENTS
const BOONS = Rules.BOONS
const SIGNAL_SECONDS: float = 1.50
const MATURITY: float = 5.0
const OVERLOAD_PRICE: int = 240
const OVERLOAD_SECONDS: float = 8.0
const OVERLOAD_RATE: int = 4


class Building extends RefCounted:
	var kind: StringName
	var site: int = -1
	var level: int = 1
	var spent: int = 0
	var timer: float = FARM_PERIOD[0] * 0.75
	var worked: float = 0.0
	var tier_started: Array[float] = [0.0, 0.0, 0.0]
	var gun: Gun


var stage: Stage
var dike: Dike
var light: Light
# Numbered tower pads come first. Farm sites have stable IDs outside that
# range and are derived from the actual landscape of this stage.
var fields: Array[Vector3] = []
var structures: Dictionary = {}
var preview_kind: StringName = &"arrow"
var branch: int = 0
var slide: Array[float] = []
var to_high: Array[bool] = []
var zap_left: float = 0.0
var _next_rail: int = 0
var gold: int
var core: int
var max_core: int
var night: int = 1
var stars: int = 0
var speedup: bool = false
var dawn_income: int = 0
var total: int = 0
var offers: Array[StringName] = []
var boons: Array[StringName] = []
var _schedule: Array[Dictionary] = []
var _elapsed: float = 0.0
var signals_lit: int = 0
var signal_time: float = 0.0
var relay_missed: bool = false
var blocked_damage: int = 0
var night_bounty: int = 0
var cleared_nights: int = 0
# The whole island has one discharge per night. Keep the site after the
# pulse ends so selling and rebuilding a turret cannot recharge it.
var overload_site: int = -1
var overload_left: float = 0.0


func _init(number: int = Stage.SHOAL) -> void:
	stage = Stage.new(number)
	if number in Stage.LIGHT_ISLES:
		light = Light.new()
		preview_kind = &"spire"
	if number == Stage.BREAKWATER:
		dike = Dike.new(stage)
	positions = stage.pads.duplicate()
	_reset_mechanisms()
	pause_on_turn = light != null or not stage.gaps.is_empty()
	_starting_resources()


func farm_count() -> int:
	return 0 if dike else structures.size() - built.size()


func is_field(site: int) -> bool:
	return site >= positions.size() and site < positions.size() + fields.size()


func is_wall_site(site: int) -> bool:
	return dike != null and dike.is_tile(site)


func site_point(site: int) -> Vector3:
	if is_wall_site(site):
		return dike.point(site)
	return fields[site - positions.size()] if is_field(site) else positions[site]


func _starting_resources() -> void:
	gold = stage.initial_gold
	core = stage.durability
	max_core = stage.durability


func has_mortar() -> bool:
	return stage.armory >= Stage.MINE


static func blessing(id: StringName) -> Array:
	return Light.BOONS[id] if Light.BOONS.has(id) else BOONS[id]


func allows_boon(id: StringName) -> bool:
	if light:
		return id in Light.POOL
	if dike or stage.number == Stage.BUDGET or not BOONS.has(id) or stage.armory < REQUIREMENTS.get(id, 1):
		return false
	if id == &"falcon":
		return stage.has_enemy(&"bat") or stage.has_enemy(&"ray")
	return true


func light_axis() -> Vector3:
	return Light.axis(_camera.get_committed_quadrant())


func in_range(site: int, feet: Vector3, gun: Gun = null) -> bool:
	if not gun:
		gun = gun_at(site)
	if light and gun and gun.half_width > 0.0:
		return Light.covers(gun, light_axis(), feet - positions[site])
	return super(site, feet, gun)


## Show a hint only for a lit traveler the other axis can catch right
## now. Count each traveler once even if two ready lenses overlap.
func turn_targets() -> int:
	if not light or phase != Phase.DEFEND or _camera.is_transitioning():
		return 0
	var other := Light.axis(_camera.get_committed_quadrant() + 1)
	var count := 0
	for enemy in enemies:
		if enemy.exposure <= 0.05 or enemy.refracted or enemy.light_axis == other or enemy.actor.inside_portal():
			continue
		for site: int in built:
			if _cooldown[site] > 0.05:
				continue
			var gun := gun_at(site)
			if gun.half_width > 0.0 and Light.covers(gun, other, enemy.actor.global_position - positions[site]):
				count += 1
				break
	return count


func core_hp() -> int:
	return core


func structure(site: int) -> Building:
	return structures.get(site) as Building


func gun_at(site: int) -> Gun:
	if is_field(site) or is_wall_site(site):
		return null
	var building: Building = structure(site)
	if building != null:
		return building.gun
	if preview_kind == &"arrow" and not high_ground(site) and not near_channel(site) and not boons.has(&"pierce") and not boons.has(&"falcon") and not boons.has(&"compass"):
		return _basic
	return preview_building(site, preview_kind).gun


## A separate sample keeps previewing a level from changing the live tower
## or its cooldown. Use the same site, mechanism and boon rules as build().
func preview_building(site: int, kind: StringName, level: int = 1) -> Building:
	var sample: Building = Building.new()
	sample.site = site
	sample.kind = kind
	sample.level = level
	_calibrate(sample)
	return sample


func can_build() -> bool:
	return phase != Phase.REPORT and offers.is_empty() and (stage.number != Stage.BUDGET or phase == Phase.PLAN)


func price(site: int, kind: StringName) -> int:
	if kind == &"spire":
		return Light.PRICE if light and site >= 0 and site < positions.size() and not structures.has(site) else -1
	if kind in Dike.SUPPORT:
		if not dike or structures.has(site):
			return -1
		if kind == &"beacon":
			return Dike.LAMP_PRICE if site >= 0 and site < positions.size() else -1
		return Dike.WALL_PRICE if dike.is_tile(site) and not dike.occupied(site, enemies) else -1
	if (kind == &"mortar" and not has_mortar()) or (kind == &"frost" and stage.armory < 3):
		return -1
	if not COSTS.has(kind) or site < 0 or site >= positions.size() + fields.size():
		return -1
	if is_field(site) != (kind == &"farm"):
		return -1
	var building: Building = structure(site)
	if building == null:
		if kind == &"farm" and farm_count() >= stage.farm_limit:
			return -1
		return COSTS[kind][0]
	if building.kind != kind or building.level >= 3:
		return -1
	return roundi(COSTS[kind][building.level] * (0.88 if &"craft" in boons else 1.0))


func build(site: int, kind: StringName) -> bool:
	var cost: int = price(site, kind)
	if not can_build() or cost <= 0 or cost > gold:
		return false
	var building: Building = structure(site)
	if building == null:
		building = Building.new()
		structures[site] = building
		building.kind = kind
		building.site = site
		if kind in Dike.SUPPORT:
			dike.add(site, kind)
		elif kind != &"farm":
			built.append(site)
			_cooldown[site] = 0.0
	else:
		building.level += 1
		if kind == &"farm" and phase == Phase.DEFEND:
			building.tier_started[building.level - 1] = building.worked
	gold -= cost
	building.spent += cost
	_calibrate(building)
	if dike:
		dike.layout_changed.emit()
	changed.emit()
	return true


func _calibrate(building: Building) -> void:
	if building.kind == &"farm" or building.kind in Dike.SUPPORT:
		return
	var i: int = building.level - 1
	var gun: Gun = Gun.new()
	var high: bool = high_ground(building.site)
	var mult: float = 1.15 if high else 1.0
	if building.kind == &"spire":
		Light.tune(gun, high, boons)
		building.gun = gun
		return
	if building.kind == &"mortar":
		var boosted: bool = &"magma" in boons
		gun.damage = roundi(Rules.SHELL_DAMAGE[i] * mult * (1.22 if boosted else 1.0))
		gun.radius = [3.8, 4.2, 4.6][i]
		gun.cooldown = Rules.SHELL_PERIOD[i]
		gun.splash = [1.35, 1.50, 1.65][i] * (1.18 if boosted else 1.0)
		gun.piercing = true
		gun.burn = &"ember" in boons
	elif building.kind == &"frost":
		gun.damage = roundi(Rules.ICE_DAMAGE[i] * mult)
		gun.radius = [3.2, 3.6, 4.0][i]
		gun.cooldown = Rules.ICE_PERIOD[i] / (1.15 if &"hourglass" in boons else 1.0)
		gun.chill = Rules.ICE_SPEED[i]
		gun.duration = Rules.ICE_TIME[i] + (0.8 if &"hourglass" in boons else 0.0)
		gun.arrows = building.level + int(&"frost" in boons)
		gun.piercing = true
	else:
		gun.piercing = &"pierce" in boons
		gun.damage = roundi(Rules.ARROW_DAMAGE[i] * mult * (1.08 if gun.piercing else 1.0))
		gun.radius = [3.3, 3.7, 4.1][i]
		gun.cooldown = Rules.ARROW_PERIOD[i] / (1.15 if gun.piercing else 1.0)
		gun.speed = [10.5, 11.5, 12.5][i]
		gun.arrows = 2 if i == 2 else 1
	if high:
		gun.radius *= 1.20
		if stage.number == Stage.JADE and branch == 1 and gun.splash == 0:
			gun.arrows += 1
	if near_channel(building.site) and branch == 1:
		gun.cooldown *= 0.8
	gun.anti_air = &"falcon" in boons
	if &"compass" in boons:
		gun.radius *= 1.1
		gun.speed *= 1.25
	building.gun = gun


func high_ground(site: int) -> bool:
	if site < 0 or site >= positions.size():
		return false
	return positions[site].y >= 0.55 if site < stage.pads.size() else slide[site - stage.pads.size()] >= 1.0


func near_channel(site: int) -> bool:
	if stage.number != Stage.CORAL or site < 0:
		return false
	if not is_field(site):
		return site in [5, 6, 7]
	for channel: Vector3 in Stage.CHANNEL:
		if channel.distance_to(site_point(site)) <= 1.05:
			return true
	return false


func refund(site: int) -> int:
	if not structures.has(site):
		return 0
	if stage.number == Stage.BUDGET or ((dike or light) and phase == Phase.PLAN):
		return structure(site).spent
	if is_wall_site(site):
		return 0
	return roundi(structure(site).spent * 0.75)


func is_max_tower(site: int) -> bool:
	var target := structure(site)
	return target != null and target.kind != &"farm" and target.level == 3


func can_overload(site: int) -> bool:
	return stage.number == Stage.ENDLESS and phase == Phase.DEFEND and overload_site < 0 \
			and is_max_tower(site) and gold >= OVERLOAD_PRICE


func overload(site: int) -> bool:
	if not can_overload(site):
		return false
	gold -= OVERLOAD_PRICE
	overload_site = site
	overload_left = OVERLOAD_SECONDS
	changed.emit()
	return true


func _tick_overload(delta: float) -> void:
	# Speed up the current reload, including a shot already charging, without
	# altering the weapon or carrying a shortened cooldown into the next wave.
	var before := ceili(overload_left)
	_cooldown[overload_site] -= minf(delta, overload_left) * (OVERLOAD_RATE - 1)
	overload_left -= delta
	if overload_left < 0.000001:
		overload_left = 0.0
	if ceili(overload_left) != before:
		changed.emit()


func sell(site: int) -> bool:
	if not can_build() or not structures.has(site) or (overload_left > 0 and overload_site == site):
		return false
	if is_wall_site(site) and phase != Phase.PLAN:
		return false
	gold += refund(site)
	if dike:
		dike.remove(site)
	structures.erase(site)
	built.erase(site)
	_cooldown.erase(site)
	changed.emit()
	return true


func start() -> bool:
	if not offers.is_empty() or phase != Phase.PLAN:
		return false
	for lane: int in range(stage.entrances()):
		if nav.get_route(stage.route_index(lane, branch)).is_empty():
			return false
	if light:
		light.reset()
	kills = 0
	leaks = 0
	spawned = 0
	_elapsed = 0.0
	_schedule.clear()
	signals_lit = 0
	signal_time = 0
	blocked_damage = 0
	night_bounty = 0
	for building: Building in structures.values():
		building.worked = 0
		building.tier_started.fill(0.0)
	var cursor: float = 0.5
	for group: Array in stage.wave_at(night):
		for i: int in range(group[1]):
			_schedule.append({"at": cursor + i * group[2], "kind": group[0], "lane": group[3]})
		cursor += minf(2.2, group[1] * group[2] * 0.35)
	_schedule.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	total = _schedule.size()
	return super()


func _physics_process(delta: float) -> void:
	# Keep the moving lens on the same combat clock as the enemy it lights.
	if light and phase == Phase.DEFEND and _camera.is_transitioning():
		return
	_slide_towers(delta)
	if phase != Phase.DEFEND:
		return
	super(delta)
	if speedup and phase == Phase.DEFEND:
		if light:
			_slide_towers(delta)
		super(delta)


func _move_units(delta: float) -> void:
	if light:
		light.elapse(enemies, delta)
	if dike:
		nav.advance_units(delta, dike.movement(enemies, delta))
	else:
		super(delta)


func _shoot(site: int, enemy: Enemy) -> void:
	var gun := gun_at(site)
	if gun.half_width == 0.0:
		super(site, enemy)
		return
	fired.emit(site, enemy.aim_point())
	var direction := light_axis()
	var victims := light.sweep(positions[site], direction, gun, enemies, &"afterglow" in boons)
	for victim in victims:
		_hit(victim, gun.damage + light.refraction_bonus(victim, direction))
		if phase != Phase.DEFEND:
			break
	if phase == Phase.DEFEND:
		changed.emit()


func _land_arrow(enemy: Enemy, damage: int) -> void:
	# Resolve the light at impact. An arrow can be in flight at the moment
	# the shell opens or closes. The reservation always uses its base damage.
	if enemy.exposure > 0.0:
		damage = roundi(damage * (100 + Light.arrow_bonus(&"afterglow" in boons)) / 100.0)
	_hit(enemy, damage)


func _step_arrows(delta: float) -> void:
	if dike:
		dike.light(arrows, delta)
	super(delta)


func _step_wave(delta: float) -> void:
	_elapsed += delta
	if overload_left > 0:
		_tick_overload(delta)
	if stage.number == Stage.RELAY:
		_charge_signal(delta)
	if dike or &"ember" in boons:
		_tick_burn(delta)
		if phase != Phase.DEFEND:
			return
	if stage.forks > 0:
		for enemy: Enemy in enemies:
			if enemy.committed and nav.shares_tail(enemy.actor, stage.route_index(enemy.lane, branch)):
				enemy.committed = false
	if zap_left > 0:
		var previous: int = ceili(zap_left)
		zap_left -= delta
		if zap_left < 0.000001:
			zap_left = 0
		if ceili(zap_left) != previous:
			changed.emit()
	while spawned < total and _schedule[spawned].at <= _elapsed:
		if dike and dike.gate_full(enemies):
			# Airborne reinforcements keep their original timing even when
			# grounded enemies are still waiting outside the gate.
			var next := spawned
			while next < total and _schedule[next].at <= _elapsed and not STATS[_schedule[next].kind].get("air", false):
				next += 1
			if next == total or _schedule[next].at > _elapsed:
				break
			if next != spawned:
				_schedule.insert(spawned, _schedule.pop_at(next))
		var enemy: Enemy = Enemy.new()
		enemy.kind = _schedule[spawned].kind
		var stats: Dictionary = STATS[enemy.kind]
		enemy.health = roundi(stats.hp * stage.health_scale(night))
		enemy.flying = stats.get("air", false)
		enemy.resistance = stats.get("resist", 0.0)
		enemy.lane = _schedule[spawned].lane
		enemy.branch = branch
		enemy.armor = stats.armor
		enemy.reward = stats.reward
		enemy.core_damage = stats.damage
		var previous: int = spawned
		_spawn(enemy, stats.speed / nav.speed, stage.route_index(enemy.lane, branch, enemy.flying))
		if previous == spawned:
			break
		_set_transfer(enemy)
	for site: int in structures:
		var building: Building = structures[site]
		if building.kind != &"farm":
			continue
		building.worked += delta
		building.timer -= delta
		if building.timer <= 0.000001:
			building.timer += FARM_PERIOD[building.level - 1]
			var amount: int = farm_yield(building, false)
			gold += amount
			var top := 0.81 if building.level == 3 else (0.66 if building.level == 2 else 0.52)
			income.emit(site_point(site) + Vector3.UP * top, amount)
			harvested.emit(site)
			changed.emit()


func _tick_burn(delta: float) -> void:
	for enemy: Enemy in enemies.duplicate():
		if enemy.burn_ticks == 0 or enemy.actor.inside_portal():
			continue
		enemy.burn_timer -= delta
		if enemy.burn_timer <= 0.00001:
			enemy.burn_timer += 1.0
			enemy.burn_ticks -= 1
			_hit(enemy, enemy.burn_damage)
			if enemy.burn_ticks == 0:
				enemy.burn_damage = 0
			if phase != Phase.DEFEND:
				return


func beacon_order() -> Array:
	return stage.relay[night - 1] if stage.number == Stage.RELAY else []


func next_beacon() -> int:
	var order: Array = beacon_order()
	return order[signals_lit] if signals_lit < order.size() else -1


func _charge_signal(delta: float) -> void:
	var target := next_beacon()
	if target < 0:
		return
	if _camera.get_committed_quadrant() != target:
		signal_time = 0
		return
	signal_time += delta
	if signal_time + 0.00001 >= SIGNAL_SECONDS:
		signals_lit += 1
		signal_time = 0.0
		changed.emit()


func mature_harvest(building: Building) -> int:
	# A purchase on the last frame must not pay a full season's dividend.
	for tier: int in range(building.level - 1, -1, -1):
		if building.worked - building.tier_started[tier] >= MATURITY - 0.00001:
			return _farm_amount(building.site, tier, true)
	return 0


func farm_yield(building: Building, dawn: bool) -> int:
	return _farm_amount(building.site, building.level - 1, dawn)


func _farm_amount(site: int, tier: int, dawn: bool) -> int:
	var amount: int = (FARM_DAWN if dawn else FARM_GOLD)[tier]
	var bonus: float = 1.5 if branch == 1 and near_channel(site) else 1.0
	var value := roundi(amount * bonus * (1.25 if &"harvest" in boons else 1.0))
	return value + (3 if not dawn and &"orchard" in boons else 0)


func _on_defeat(enemy: Enemy) -> void:
	if stage.number == Stage.BUDGET:
		return
	var reward := enemy.reward
	if stage.number == Stage.ENDLESS:
		reward = mini(reward, Stage.Tide.BOUNTY - night_bounty)
	if reward > 0:
		night_bounty += reward
		gold += reward
		income.emit(enemy.aim_point(), reward)


func _on_leak(enemy: Enemy) -> void:
	blocked_damage = mini(12, enemy.core_damage) if leaks == 1 and &"pearl" in boons else 0
	core = maxi(0, core - (enemy.core_damage - blocked_damage))


func _resolve() -> void:
	if core == 0:
		phase = Phase.REPORT
		_clear_field()
	elif kills + leaks == total:
		shells.clear()
		relay_missed = next_beacon() >= 0
		if relay_missed:
			phase = Phase.REPORT
		else:
			cleared_nights = night
			if stage.number != Stage.ENDLESS and night == stage.waves.size():
				var ratio: float = float(core) / max_core
				stars = 3 if ratio >= 0.85 else (2 if ratio >= 0.5 else 1)
				phase = Phase.REPORT
			else:
				_dawn()
	if phase != Phase.DEFEND:
		overload_left = 0.0
		overload_site = -1
	changed.emit()


func _dawn() -> void:
	zap_left = 0
	if dike:
		dike.restore()
		dawn_income = 40
		gold += dawn_income
		night += 1
		phase = Phase.PLAN
		return
	if stage.number == Stage.BUDGET:
		night += 1
		phase = Phase.PLAN
		return
	dawn_income = Rules.dawn(night)
	if &"vault" in boons:
		dawn_income += mini(28, roundi(gold * 0.14))
	if &"shield" in boons:
		core = mini(max_core, core + 5)
	for building: Building in structures.values():
		if building.kind == &"farm":
			var harvest := mature_harvest(building)
			dawn_income += harvest
			if harvest and &"orchard" in boons:
				core = mini(max_core, core + 2)
	gold += dawn_income
	night += 1
	signals_lit = 0
	signal_time = 0.0
	phase = Phase.PLAN
	offers.clear()
	if light:
		_draw_light_offers()
		return
	for boon: StringName in BOONS:
		if allows_boon(boon) and boon not in boons:
			offers.append(boon)
	offers.shuffle()
	# Reserve an actionable choice. Avoid drawing three economy cards or
	# only effects for structures the player doesn't own.
	for index: int in range(offers.size()):
		if offers[index] in [&"pierce", &"compass", &"anchor", &"prism", &"shield", &"pearl", &"craft", &"thunder"]:
			if index >= 3:
				offers[2] = offers[index]
			break
	offers.resize(mini(3, offers.size()))


func _draw_light_offers() -> void:
	# First dawn introduces the three prisms. Further dawns always offer
	# one unclaimed lens when available, alongside general-purpose choices.
	var lenses: Array[StringName] = []
	var others: Array[StringName] = []
	for id in Light.POOL:
		if id in boons:
			continue
		if Light.BOONS.has(id):
			lenses.append(id)
		else:
			others.append(id)
	if night == 2:
		offers.assign(lenses)
		return
	lenses.shuffle()
	others.shuffle()
	if not lenses.is_empty():
		offers.append(lenses.pop_back())
	offers.append_array(others.slice(0, 3 - offers.size()))
	offers.append_array(lenses.slice(0, 3 - offers.size()))


func choose(index: int) -> bool:
	if phase != Phase.PLAN or index < 0 or index >= offers.size():
		return false
	var boon: StringName = offers[index]
	boons.append(boon)
	offers.clear()
	match boon:
		&"harvest": gold += 12
		&"vault": gold += 15
		&"craft": gold += 12
		&"pearl": core = mini(max_core, core + 10)
		&"shield":
			max_core += 25
			core += 25
	for building: Building in structures.values():
		_calibrate(building)
	changed.emit()
	return true


func reset() -> void:
	if dike:
		dike.reset()
	structures.clear()
	built.clear()
	_schedule.clear()
	boons.clear()
	offers.clear()
	_elapsed = 0.0
	if light:
		light.reset()
	preview_kind = &"spire" if light else &"arrow"
	_reset_mechanisms()
	_starting_resources()
	night = 1
	cleared_nights = 0
	overload_left = 0.0
	overload_site = -1
	signals_lit = 0
	signal_time = 0
	relay_missed = false
	blocked_damage = 0
	night_bounty = 0
	stars = 0
	speedup = false
	total = 0
	dawn_income = 0
	super()


func _hit(enemy: Enemy, damage: int) -> void:
	# Add conditional bonuses, so a frozen plated boss cannot compound
	# multiple damage multipliers into an exponential burst.
	var factor := 0.3 if enemy.kind == &"nautilus" and enemy.exposure <= 0.0 else 1.0
	if enemy.chilled > 0 and &"frost" in boons:
		factor += 0.18
	if enemy.flying and &"falcon" in boons:
		factor += 0.25
	if enemy.armor > 0 and &"anchor" in boons:
		factor += 0.25
	if enemy.health * 100 <= enemy.max_health * 35 and &"prism" in boons:
		factor += 0.35
	super(enemy, roundi(damage * factor))


func zap_cooldown() -> float:
	return 7.0 if &"thunder" in boons else 9.0


func strike(point: Vector3) -> bool:
	if stage.armory < 4 or phase != Phase.DEFEND or zap_left > 0 or not point.is_finite():
		return false
	var echo: bool = &"thunder" in boons
	zap_left = zap_cooldown()
	var damage: int = Rules.lightning(night, echo)
	beam.emit(point + Vector3(-1.1, 7.2, -1.1), point, true)
	blast.emit(point, 2.2)
	for enemy: Enemy in enemies.duplicate():
		if enemy.actor.inside_portal() or Layout.floor_point(enemy.actor.global_position).distance_to(Layout.floor_point(point)) > 2.2:
			continue
		_hit(enemy, damage)
		if enemies.has(enemy):
			enemy.slow(0.35, 1.4)
	changed.emit()
	return true


func _reset_mechanisms() -> void:
	branch = stage.initial
	zap_left = 0
	_next_rail = 0
	slide.clear()
	to_high.clear()
	positions.resize(stage.pads.size())
	for track: Array in stage.rails:
		var high: bool = stage.number == Stage.JADE
		slide.append(1.0 if high else 0.0)
		to_high.append(high)
		positions.append(track[int(high)])


func move_platform(selected: int) -> int:
	if not can_build() or stage.rails.is_empty():
		return -1
	var i: int = selected - stage.pads.size()
	if i < 0 or i >= slide.size():
		i = _next_rail
	_next_rail = (i + 1) % slide.size()
	to_high[i] = not to_high[i]
	return stage.pads.size() + i


func _slide_towers(delta: float) -> void:
	if phase == Phase.REPORT:
		return
	for i: int in range(slide.size()):
		var destination: float = 1.0 if to_high[i] else 0.0
		if slide[i] == destination:
			continue
		var site: int = stage.pads.size() + i
		var was_high: bool = high_ground(site)
		slide[i] = move_toward(slide[i], destination, delta / 0.84)
		var start: Vector3 = stage.rails[i][0]
		var fraction: float = smoothstep(0.0, 1.0, slide[i])
		positions[site] = start.lerp(stage.rails[i][1], fraction) + Vector3.UP * (0.55 * sin(PI * fraction))
		if high_ground(site) != was_high and structure(site) != null:
			_calibrate(structure(site))
		if slide[i] == destination or high_ground(site) != was_high:
			changed.emit()


func route_sections() -> Array[Dictionary]:
	var indices: Array[int] = []
	# On the dock, a long strip on the quiet bank is worth zero tonight.
	# Keep roads on both banks intact, but preview the incoming routes.
	var forecast: Array[Dictionary] = []
	if stage.number == Stage.LIGHT_DOCK:
		forecast = stage.forecast(night)
	for i: int in range(stage.entrances()):
		if not forecast.is_empty() and forecast[i].is_empty():
			continue
		indices.append(stage.route_index(i, branch))
	return nav.get_walk_sections(indices)


func rotate_bridge() -> int:
	if stage.forks == 0 or not can_build():
		return -1
	branch = 1 - branch
	var kept: int = 0
	for enemy: Enemy in enemies:
		if enemy.flying:
			continue
		var index: int = stage.route_index(enemy.lane, branch)
		if enemy.actor.turn_at_fork(nav.get_route(index)):
			enemy.branch = branch
		enemy.committed = enemy.branch != branch and not nav.shares_tail(enemy.actor, index)
		if enemy.committed:
			kept += 1
		_set_transfer(enemy)
	for site: int in built:
		_calibrate(structure(site))
	changed.emit()
	return kept


func _set_transfer(enemy: Enemy) -> void:
	if enemy.flying or stage.forks == 0:
		return
	var path: PackedInt64Array = nav.get_route(stage.route_index(enemy.lane, enemy.branch))
	if stage.number == Stage.JADE and enemy.branch == 1 and enemy.lane == 0 and enemy.committed:
		enemy.actor.mark_transfer(path[2], path[3])
	elif stage.number == Stage.CORAL and enemy.committed and enemy.branch == 1:
		enemy.actor.mark_transfer(path[1], path[2])
	else:
		enemy.actor.clear_transfer()
