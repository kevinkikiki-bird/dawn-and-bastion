extends "res://tests/balance_lab.gd"
## Endless comparison with the same starting resources, 60 Hz combat, seeds,
## purchases and rewards as balance_lab. Run as an external Godot script.
## godot --headless --path godot -s "$PWD/tools/balance/tide_lab.gd" -- --preset=full --out=/tmp/tide.jsonl
const LIMIT := 60
const VARIANTS := ["active-burst", "rush-burst", "active-first", "rush-first"]
var timing: String
var pulse: Dictionary
var shots: Dictionary
var shot_window: int
var censored: int = 0


# Baselines use the seven unmodified buying policies. Only rush and active
# also spend spare gold, once all twelve towers have reached their last tier.
func _initialize() -> void:
	levels.append(Battle.Stage.ENDLESS)
	policies.append_array(VARIANTS)
	super()


func _setup(scene: Island, level: int) -> bool:
	if not super(scene, level):
		return false
	var tide := FileAccess.get_sha256("res://scripts/defense/endless_tide.gd")
	rules_hash = (rules_hash + tide).sha256_text().left(16)
	policy_hash = (policy_hash + FileAccess.get_sha256(get_script().resource_path)).sha256_text().left(16)
	t.fired.connect(_fired)
	return true


func _night_limit() -> int:
	return LIMIT


func _groups() -> Array:
	return t.stage.wave_at(t.night)


func _finished() -> bool:
	# The failed night is an attempt, not part of the personal record.
	if t.phase == Battle.Phase.REPORT:
		return t.core == 0 and t.cleared_nights == t.night - 1
	return t.phase == Battle.Phase.PLAN and t.core > 0 and t.cleared_nights == LIMIT


func _play(sample: int) -> Dictionary:
	var variant := policy
	policy = variant.get_slice("-", 0)
	timing = variant.get_slice("-", 1) if variant.contains("-") else "off"
	var result := super(sample)
	policy = variant
	if result.is_empty():
		return {}
	result.strategy = variant
	result.cleared_nights = t.cleared_nights
	result.censored = t.core > 0
	result.spent_overload = 0
	for row: Dictionary in result.nights:
		result.spent_overload += row.spent_overload
	result.overload_price = Battle.OVERLOAD_PRICE
	result.overload_seconds = Battle.OVERLOAD_SECONDS
	result.overload_rate = Battle.OVERLOAD_RATE
	censored += int(result.censored)
	return result


func _print_summary(level: int, _wins: int, _clean: int) -> void:
	var count := seeds.size() * policies.size()
	print("%d  runs=%d  reached cap=%d" % [level, count, censored])


# One fired signal per arrow, frost beam or launched shell, not per hit.
func _fired(site: int, _target: Vector3) -> void:
	var kind := t.structure(site).kind
	shots[kind] = shots.get(kind, 0) + 1
	if not pulse.is_empty() and site + 1 == pulse.site:
		if roundi(t._elapsed / DT) < pulse.tick + roundi(Battle.OVERLOAD_SECONDS / DT):
			shot_window += 1


func _night() -> Dictionary:
	pulse = {}
	shots = {}
	shot_window = 0
	var row := super()
	if row.is_empty():
		return {}
	row.shots = shots
	row.pulse_shots = shot_window
	row.spent_overload = pulse.get("cost", 0)
	var spent: int = row.spent_guns + row.spent_farm + row.spent_overload
	if row.bounties != t.night_bounty or t.night_bounty > Battle.Stage.Tide.BOUNTY \
			or t.gold != row.purse + row.gift + t.combat_income + t.settlement - spent:
		printerr("Tide ledger mismatch")
		return {}
	return row


func _combat_action(tick: int) -> bool:
	# Keep normal reinforcement and lightning ahead of discretionary spending.
	var cast := super(tick)
	if timing == "off" or not pulse.is_empty() or t.gold < Battle.OVERLOAD_PRICE \
			or t.built.size() != t.positions.size():
		return cast
	for site: int in t.built:
		if not t.is_max_tower(site):
			return cast
	var best := 0.0
	var chosen := -1
	for site: int in t.built:
		var primary := t._choose_target(site)
		if primary == null:
			continue
		var score := _pressure(site, primary)
		if score > best:
			best = score
			chosen = site
	if chosen >= 0:
		var target := t._choose_target(chosen)
		var before := t.gold
		if not t.overload(chosen) or before - t.gold != Battle.OVERLOAD_PRICE:
			failed = true
			return cast
		pulse = {"tick": tick, "site": chosen + 1, "kind": &"overload",
				"tower": t.structure(chosen).kind, "cost": before - t.gold,
				"target": target.kind, "lane": target.lane, "spawned": t.spawned}
		actions.append(pulse)
	return cast


func _pressure(site: int, primary: Battle.Enemy) -> float:
	var gun := t.gun_at(site)
	var center := Battle.Layout.floor_point(primary.actor.global_position)
	var targets := 0
	var threat := 0.0
	var urgent := false
	for e: Battle.Enemy in t.enemies:
		if e.health <= e.pending or e.actor.inside_portal() or not t.in_range(site, e.actor.global_position):
			continue
		# A shell can only cover ground targets clustered near its actual aim.
		if gun.splash > 0 and (e.flying or center.distance_to(Battle.Layout.floor_point(e.actor.global_position)) > gun.splash):
			continue
		var remaining := t.nav.remaining_cost(e.id)
		urgent = urgent or remaining < 1.5 or (e.kind == &"boss" and remaining < 4.0)
		var weight := 1.0 + minf(1.5, 2.0 / maxf(0.1, remaining))
		if e.flying:
			weight *= 1.75 if gun.anti_air else 1.4
		targets += 1
		threat += weight * minf(2.0, (e.health - e.pending) / 650.0)
	# Both variants rank towers identically. Burst waits for half the wave
	# and local pressure, unless a breach or an approaching boss is imminent.
	if timing == "burst" and not urgent and (2 * t.spawned < t.total or targets < 2):
		return 0.0
	var volley := targets if gun.splash > 0 else mini(gun.arrows, targets)
	return gun.damage * volley / gun.cooldown * threat / maxf(1.0, sqrt(targets))
