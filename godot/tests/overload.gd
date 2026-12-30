extends "res://tests/modes.gd"
## godot --headless --fixed-fps 60 --path godot --script res://tests/overload.gd
## A single stationary enemy at the west gate keeps all three weapons in
## range. Measure real volleys, including a reload already in progress.
const Stage = Campaign.Stage
const ARROW := 0
const MORTAR := 1
const FROST := 10
const PRICE := 240
const RATE := 4
const SECONDS := 8
const CHARGED_FRAMES := 4
var shots := {}


func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = Scene.instantiate() as Modes
	game.progress.preview = true
	root.add_child(game)
	await _enter_board()
	_build(ARROW, &"arrow")
	_key(KEY_SPACE)
	_key(KEY_1)
	_reject("ordinary campaign island")

	game.change_stage(Stage.ENDLESS)
	await _enter_board()
	battle.fired.connect(_record)
	_build(ARROW, &"arrow")
	_reject("daylight")
	_build(MORTAR, &"mortar")
	_build(FROST, &"frost")
	_build(2, &"arrow", 2)
	var field := battle.positions.size()
	_build(field, &"farm")
	_check_lights(-1)

	var target := _night()
	_reject("no selection")
	_key(KEY_3)
	_reject("level two tower")
	normal.select_site(field)
	_reject("level three farm")
	_button("Secondary")
	battle.gold = PRICE - 1
	_key(KEY_1)
	_check(normal.ui._surge.visible and normal.ui._surge.disabled, "cannot afford the button")
	_button("Overload")
	_reject("one coin short")
	battle.gold = PRICE
	_key(KEY_1)
	var regular := ceili(battle.gun_at(ARROW).cooldown / DT)
	_activate(ARROW, true)
	await _duration_and_sale(regular)
	_dawn(target)

	for site: int in [MORTAR, FROST]:
		target = _night()
		normal.select_site(site)
		_activate(site, false)
		_check(battle.overload_left > 0, "finish night during an active boost")
		_dawn(target)

	game.queue_free()
	await process_frame
	print("Overload: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))


func _enter_board() -> void:
	await process_frame
	await process_frame
	normal = game.active as Normal
	battle = normal.battle
	battle.set_physics_process(false)
	battle.gold = 3000


func _build(site: int, kind: StringName, tier: int = 3) -> void:
	normal.select_site(site)
	_key(KEY_M if kind == &"mortar" else (KEY_I if kind == &"frost" else KEY_ENTER))
	for level in range(1, tier):
		_key(KEY_ENTER)
	var built := battle.structure(site)
	_check(built != null and built.kind == kind and built.level == tier, "build %s tier %d" % [kind, tier])


func _check_lights(active: int) -> void:
	for i: int in normal.towers:
		var tower: Node3D = normal.towers[i]
		var effect := tower.get_node_or_null("Overdrive") as Node3D
		_check((effect != null) == battle.is_max_tower(i), "only eligible towers carry lights %d" % i)
		if effect != null:
			_check(effect.visible == (active == i), "only boosted site glows %d" % i)


func _reject(reason: String) -> void:
	var site := normal.selected
	var before := battle.gold
	_key(KEY_X)
	_check(not battle.can_overload(site) and not battle.overload(site) and battle.gold == before
		and battle.overload_site == -1 and battle.overload_left == 0, "reject " + reason)
	_check(not normal.ui._surge.visible or normal.ui._surge.disabled, "no active button for " + reason)


func _night() -> Trial.Enemy:
	shots.clear()
	_key(KEY_SPACE)
	_check(battle.phase == Trial.Phase.DEFEND and not battle.speedup, "start at normal speed")
	# Replace only the spawn schedule. Targeting, cooldowns, damage, kills
	# and the transition to the next dawn use the live combat code.
	battle.total = 1
	var target := Trial.Enemy.new()
	target.health = 100000
	battle._spawn(target, 0.0)
	_tick(1 + CHARGED_FRAMES)
	return target


func _record(site: int, _point: Vector3) -> void:
	if not shots.has(site):
		shots[site] = []
	shots[site].append(roundi(battle._elapsed / DT))


func _activate(site: int, button: bool) -> void:
	var label := str(battle.structure(site).kind)
	var cooldown := battle.gun_at(site).cooldown
	var before := battle.gold
	_check(normal.ui._surge.visible and not normal.ui._surge.disabled, "offer " + label)
	if button:
		_button("Overload")
	else:
		_key(KEY_X)
	_check(battle.gold == before - PRICE and battle.overload_site == site
		and battle.overload_left == SECONDS, "spend once on " + label)
	_check_lights(site)
	_tick(60)
	var times: Array = shots.get(site, [])
	# At 60 Hz each shot occurs on the first whole step after the reload.
	var partial := ceili((cooldown / DT - CHARGED_FRAMES) / RATE - 0.000001)
	var full := ceili(cooldown / DT / RATE - 0.000001)
	_check(times.size() >= 3 and times[1] - times[0] == CHARGED_FRAMES + partial
		and times[2] - times[1] == full, "4x partial and full reloads for %s: %s" % [label, times])
	_check(is_equal_approx(battle.overload_left, SECONDS - 1), "one second used by " + label)


func _duration_and_sale(regular: int) -> void:
	var control: Array = shots.get(FROST, [])
	_check(control.size() >= 2 and control[1] - control[0] == ceili(battle.gun_at(FROST).cooldown / DT),
		"adjacent tower still reloads normally")
	battle.gold = 1000
	_check(normal.ui._second.disabled and not battle.sell(ARROW), "block sale during overload")
	_button("Secondary")
	_check(normal.towers.has(ARROW) and battle.is_max_tower(ARROW), "sale button leaves tower in place")
	var left := battle.overload_left
	_key(KEY_X)
	_key(KEY_2)
	_button("Overload")
	_check(normal.ui._surge.disabled and not battle.overload(MORTAR) and battle.gold == 1000
		and battle.overload_site == ARROW and battle.overload_left == left, "cannot restart or transfer")
	_check_lights(ARROW)
	_key(KEY_3)
	_button("Secondary")
	_check(not battle.structures.has(2) and battle.is_max_tower(ARROW), "other towers remain sellable")

	_key(KEY_SPACE)
	_tick(60)
	_check(battle.speedup and is_equal_approx(battle.overload_left, SECONDS - 3), "2x consumes two seconds")
	# Let the engine drive physics for the pause checks. Manual ticks would
	# bypass the process mode of a suspended board.
	battle.set_physics_process(true)
	for key: Key in [KEY_TAB, KEY_B, KEY_L]:
		left = battle.overload_left
		var clock := battle._elapsed
		_key(key)
		for frame in 3:
			await process_frame
		var opened := game.active != normal if key == KEY_TAB else (
			normal.ui.book.visible if key == KEY_B else normal.ui.voyage.visible)
		_check(opened and not battle.can_process() and battle.overload_left == left and battle._elapsed == clock,
			"pause with " + OS.get_keycode_string(key))
		_key(key)
		_check(game.active == normal and battle.can_process() and battle.speedup, "resume same board at 2x")
	var resumed := battle._elapsed
	await process_frame
	await process_frame
	battle.set_physics_process(false)
	var steps := roundi((battle._elapsed - resumed) / DT)
	_check(steps > 0 and is_equal_approx(battle.overload_left, left - steps * DT), "resume live countdown")
	_key(KEY_SPACE)
	_key(KEY_1)
	_tick((SECONDS - 3) * 60 - steps - 1)
	_check(not battle.speedup and is_equal_approx(battle.overload_left, DT) and not battle.sell(ARROW),
		"still protected one frame before expiry")
	_tick(1)
	_check_lights(-1)
	_check(battle.overload_left == 0 and not normal.ui._second.disabled, "release sale at eight seconds")
	var times: Array = shots.get(ARROW, [])
	var count := times.size()
	_tick(regular * 2)
	_check(times.size() >= count + 2 and times[count + 1] - times[count] == regular,
		"normal fire rate restored")
	_button("Secondary")
	_key(KEY_2)
	var before := battle.gold
	_key(KEY_X)
	_check(not battle.structures.has(ARROW) and not normal.towers.has(ARROW) and battle.gold == before
		and not battle.can_overload(MORTAR) and battle.overload_site == ARROW, "sale cannot restore tonight's charge")


func _dawn(target: Trial.Enemy) -> void:
	var night := battle.night
	target.health = 1
	_tick(120)
	_check(battle.phase == Trial.Phase.PLAN and battle.night == night + 1 and battle.kills == 1
		and battle.overload_left == 0 and battle.overload_site == -1, "clear overload at dawn")
	_check_lights(-1)
	normal.ui.choices._process(0.31)
	_key(KEY_1)
	_check(battle.offers.is_empty() and battle.can_build(), "choose and return to planning")
