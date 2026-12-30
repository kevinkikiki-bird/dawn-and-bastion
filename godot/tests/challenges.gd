extends "res://tests/modes.gd"
## Enter all three challenges from a fresh campaign with real controls.
## The three-day puzzle and relay are played with the starting resources,
## normal enemies, allowed gifts and fixed 60 Hz combat steps.
const Stage = Campaign.Stage
const Progress = Modes.Progress


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_storage()
	_rosters()
	game = Scene.instantiate() as Modes
	root.add_child(game)
	await process_frame
	await process_frame
	_check(not game.progress.unlocked(2), "fresh campaign")
	_key(KEY_TAB)
	await process_frame
	await process_frame
	_key(KEY_L)
	_key(KEY_V)
	_key(KEY_V)
	_key(KEY_1)
	await _enter(Stage.BUDGET)
	await _budget()
	_key(KEY_L)
	_key(KEY_2)
	await _enter(Stage.RELAY)
	await _relay()
	_key(KEY_L)
	_key(KEY_3)
	await _enter(Stage.ENDLESS)
	await _endless()
	_check(not game.progress.unlocked(2) and game.progress.best.get(1, 0) == 0, "no campaign progress from challenges")
	game.queue_free()
	await process_frame
	print("Challenges: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))


func _storage() -> void:
	var path := "user://test-challenges-%d.cfg" % Time.get_ticks_usec()
	var progress := Progress.new()
	progress.open(path)
	progress.record(1, 3)
	progress.record(Stage.RELAY, 2)
	progress.record(Stage.ENDLESS, 3)
	progress.record_endless(11)
	progress.record_endless(2)
	progress.preview = true
	progress.record_endless(21)
	progress.record(Stage.BUDGET, 3)
	var restored := Progress.new()
	restored.open(path)
	_check(restored.endless_best == 11 and not restored.best.has(Stage.ENDLESS), "endless best is a night count, never a star")
	_check(restored.best.get(Stage.RELAY) == 2 and restored.unlocked(2) and not restored.best.has(Stage.BUDGET), "progress and preview isolation")
	var old := ConfigFile.new()
	old.set_value("stars", "1", 2)
	old.set_value("stars", "4", 1)
	old.set_value("challenge", "nights", "bad")
	old.save(path)
	restored.open(path)
	_check(restored.endless_best == 0 and restored.unlocked(5) and not restored.unlocked(6), "old victories carry forward, invalid record ignored")
	_check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK, "remove isolated save")


func _rosters() -> void:
	var finite := 0
	for id: int in Stage.Data.LEVELS:
		var stage := Stage.new(id)
		var endless := id == Stage.ENDLESS
		_check(stage.entrances() in [1, 2, 3, 4], "known entrance count %d" % id)
		_check(stage.pressure.size() == stage.waves.size() and stage.titles.size() == stage.waves.size(), "all wave data %d" % id)
		if not endless:
			finite += stage.waves.size()
		var gate_names := {}
		for i: int in range(stage.entrances()):
			gate_names[stage.gate_name(i)] = true
		_check(gate_names.size() == stage.entrances(), "unique gate names %d" % id)
		for night: int in range(1, 101 if endless else stage.waves.size() + 1):
			var gates := stage.forecast(night)
			var planned := 0
			var boss := false
			for group: Array in stage.wave_at(night):
				var index: int = group[3]
				_check(Campaign.STATS.has(group[0]) and group[1] > 0 and group[2] > 0 and index < stage.entrances(), "valid enemy group %d/%d" % [id, night])
				planned += group[1]
				gates[index][group[0]] -= group[1]
				boss = boss or group[0] == &"boss"
			for lane: Dictionary in gates:
				for remaining: int in lane.values():
					_check(remaining == 0, "forecast counts each kind on each lane")
			if endless:
				_check(boss == (night % 5 == 0) and planned <= 50 and not stage.title_at(night).is_empty(), "bounded endless schedule and boss #%d" % night)
				if night > 1:
					_check(stage.health_scale(night) > stage.health_scale(night - 1), "increasing pressure #%d" % night)
	_check(finite == 103, "103 authored nights before endless")
	var tide := Stage.new(Stage.ENDLESS)
	_check(tide.wave_at(6)[0][3] != tide.wave_at(11)[0][3], "new entry direction on each tide")


func _enter(number: int) -> void:
	await process_frame
	await process_frame
	normal = game.active as Normal
	battle = normal.battle
	battle.set_physics_process(false)
	normal.camera.snap_duration_sec = 0.0
	_check(battle.stage.number == number and not battle.stage.has_next(), "independent entrance %d" % number)
	_check(normal.ui.brief.visible and normal.ui.brief.gates == battle.stage.forecast(1), "real planning preview")
	_check(normal.ui.brief.mouse_filter == Control.MOUSE_FILTER_IGNORE, "forecast does not steal clicks")
	_key(KEY_B)
	_check(not normal.ui.brief.visible, "no forecast behind book")
	_key(KEY_B)
	_check(normal.ui.brief.visible, "restore forecast")


func _buy(site: int, key: Key, tier: int = 1) -> void:
	_click(normal.board.marker_positions()[site - 1])
	_check(normal.selected == site - 1, "select %d" % site)
	_key(key)
	for i: int in range(1, tier):
		_key(KEY_ENTER)
	var built := battle.structure(site - 1)
	_check(built != null and built.level == tier, "build %d tier %d" % [site, tier])


func _budget() -> void:
	_check(battle.gold == 330 and battle.fields.is_empty() and not normal.ui._fields.visible, "330 coins and no farms")
	_key(KEY_F)
	_check(not normal.ui.planting and not battle.allows_boon(&"pierce"), "no planting or boons")
	for swap: bool in [false, true]:
		_buy(4, KEY_ENTER, 3)
		_buy(5, KEY_I, 2)
		_check(battle.gold == 10, "two upgraded towers bought")
		var total := 0
		for night: int in range(1, 4):
			_check(battle.night == night and battle.offers.is_empty(), "budget plan without gifts")
			if night == 3 and swap:
				_key(KEY_4)
				_button("Secondary")
				_check(battle.gold == 195 and battle.built == [4], "full refund including two upgrades")
				_buy(4, KEY_ENTER)
				_buy(6, KEY_M, 2)
			var coins := battle.gold
			_key(KEY_SPACE)
			_key(KEY_1)
			_check(normal.hud._notice.contains("天亮") and normal.hud._notice_left > 0, "locked formation explains refunds")
			_key(KEY_ENTER)
			_key(KEY_Z)
			_check(not battle.can_build() and not battle.sell(3) and normal.selected == -1 and not normal.ui.aiming, "formation locked for combat")
			_check(not battle.build(1, &"arrow") and not battle.strike(Vector3.ZERO), "budget rejects direct edit and spell")
			_tick(3600)
			total += battle.kills + battle.leaks
			_check(battle.gold == coins and battle.dawn_income == 0 and battle.night_bounty == 0, "no income from kills or dawn")
			_check(battle.phase != Trial.Phase.DEFEND and battle.cleared_nights == night, "complete night %d" % night)
			await process_frame
		var stars := 3 if swap else 2
		_check(total == 44 and battle.stars == stars and battle.core == (65 if swap else 50), "reconfiguration improves stars")
		_check(game.progress.best.get(Stage.BUDGET) == stars and not normal.ui._next.visible, "challenge stars only")
		_key(KEY_N)
		_check(game.active == normal, "no automatic next challenge")
		_button("Trial")
		_check(battle.gold == 330 and battle.built.is_empty() and battle.phase == Trial.Phase.PLAN, "budget retry")
		await process_frame


func _pick() -> void:
	if battle.offers.is_empty():
		return
	var choice := 0
	for gift: StringName in [&"pierce", &"frost", &"compass", &"anchor", &"falcon", &"thunder", &"shield"]:
		if gift in battle.offers:
			choice = battle.offers.find(gift)
			break
	normal.ui.choices._process(0.31)
	_key(KEY_1 + choice)
	_check(battle.offers.is_empty() and battle.can_build(), "return from gift")


func _relay() -> void:
	_check(battle.beacon_order() == [0, 1] and battle.next_beacon() == 0, "show relay order before departure")
	_buy(6, KEY_ENTER, 2)
	_buy(8, KEY_ENTER)
	_buy(9, KEY_ENTER)
	_button("Trial")
	_tick(89)
	_check(battle.signals_lit == 0 and battle.signal_time > 1.45, "one frame short of first light")
	_button("Right")
	_check(battle.signal_time == 0.0 and battle.next_beacon() == 0, "turning away resets partial light")
	_tick(90)
	_check(battle.signals_lit == 0, "no credit out of order")
	_button("Left")
	_tick(35)
	var prior := battle.signal_time
	_key(KEY_L)
	await process_frame
	_check(not battle.can_process() and battle.signal_time == prior, "relay paused in map")
	_key(KEY_TAB)
	await process_frame
	_key(KEY_TAB)
	await process_frame
	_check(game.active == normal and normal.ui.voyage.visible and battle.signal_time == prior, "resume in map")
	_key(KEY_L)
	_tick(55)
	_check(battle.signals_lit == 1 and battle.next_beacon() == 1, "90 held frames")
	_tick(3600)
	_check(battle.phase == Trial.Phase.REPORT and battle.relay_missed and battle.core > 0, "missing signal loses even with core intact")
	_check(battle.stars == 0 and not game.progress.best.has(Stage.RELAY), "no credit for missed signal")
	_key(KEY_SPACE)
	_check(not battle.relay_missed and battle.signals_lit == 0 and battle.signal_time == 0, "retry relay")
	await process_frame
	var orders := ["A6", "A8", "I5", "A9", "M4", "A8", "A8", "A9", "A9", "A6", "A6"]
	var total := 0
	var lit := 0
	for n: int in range(1, 5):
		seed(20200 + n)
		_pick()
		_spend(orders)
		_key(KEY_SPACE)
		if n == 2:
			_key(KEY_SPACE)
		var order := battle.beacon_order().duplicate()
		for q: int in order:
			for turns: int in range(3):
				if normal.hud.quadrant == q:
					break
				_key(KEY_E)
			var frames := 45 if battle.speedup else 90
			_tick(frames - 1)
			_check(battle.next_beacon() == q, "partial signal held at Q%d" % q)
			_tick(1)
			lit += 1
		_check(battle.next_beacon() == -1 and battle.signals_lit == order.size(), "complete chain %d" % n)
		# Use Q2's long bridge once this night's relay is lit.
		normal.camera.snap_to_quadrant(2)
		_play()
		total += battle.kills + battle.leaks
		print("Relay ", n, " core=", battle.core, " leaks=", battle.leaks, " gold=", battle.gold)
		await process_frame
		if battle.phase == Trial.Phase.REPORT:
			break
	_check(total == 97 and lit == 11 and battle.stars > 0 and battle.cleared_nights == 4, "all relay gates and waves")
	_check(game.progress.best.get(Stage.RELAY) == battle.stars and not normal.ui._next.visible, "relay awards stars independently")


func _spend(orders: Array) -> void:
	while not orders.is_empty():
		var item: String = orders[0]
		var site := item.substr(1).to_int() - 1
		var kind: StringName = { "A": &"arrow", "I": &"frost", "M": &"mortar" }[item[0]]
		if battle.structure(site) != null:
			kind = battle.structure(site).kind
		if battle.price(site, kind) > battle.gold:
			return
		_click(normal.board.marker_positions()[site])
		var before := battle.gold
		_key(KEY_ENTER if item[0] == "A" else (KEY_M if item[0] == "M" else KEY_I))
		_check(before > battle.gold, "purchased " + item)
		orders.pop_front()


func _play() -> void:
	for frame: int in range(4500):
		if battle.phase != Trial.Phase.DEFEND:
			return
		if battle.zap_left == 0 and battle.enemies.size() >= 4:
			_key(KEY_Z)
			_click(normal.camera.project_world_to_screen(battle.enemies[1].actor.position))
		_tick(1)
	_check(false, "wave timed out")


func _endless() -> void:
	var purse := battle.gold
	_key(KEY_X)
	_check(normal.hud._notice.contains("入夜") and battle.gold == purse
			and battle.overload_site == -1, "overload preview never charges at dawn")
	var orders := ["A11", "A12", "A2", "A7", "A11", "A11", "A12", "A12", "A4", "A4", "A4", "A9", "A9", "A9"]
	var capped := false
	for n: int in range(1, 32):
		seed(20300 + n)
		_pick()
		_spend(orders)
		_check(normal.ui.brief.gates == battle.stage.forecast(n), "new nightly roster displayed")
		_key(KEY_SPACE)
		_check(battle.night_bounty == 0 and battle.phase == Trial.Phase.DEFEND, "bounty resets")
		_play()
		_check(battle.night_bounty <= Stage.Tide.BOUNTY and battle.stars == 0, "limit awards, no finite victory")
		capped = capped or battle.night_bounty == Stage.Tide.BOUNTY
		_check(game.progress.endless_best == battle.cleared_nights, "record all completed nights, never current one")
		await process_frame
		if battle.phase == Trial.Phase.REPORT:
			break
	print("Endless run cleared ", battle.cleared_nights, " nights")
	var record := battle.cleared_nights
	_check(record >= 5 and capped and not game.progress.best.has(Stage.ENDLESS), "play through first boss and bounty cap")
	_check(battle.core == 0 and record == battle.night - 1 and not normal.ui._next.visible, "endless stops at defeat")
	_key(KEY_SPACE)
	_check(battle.night == 1 and battle.cleared_nights == 0 and normal.ui.best_nights == record, "retry keeps personal best")
	_key(KEY_SPACE)
	_play()
	_check(game.progress.endless_best == record, "a shorter run never erases the record")
