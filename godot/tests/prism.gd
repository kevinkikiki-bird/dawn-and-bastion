extends "res://tests/modes.gd"
## The actual opt-in chart, combat controls, portal navigation and nine
## dawn selections. Never read or write a player's progress.
const Stage = Campaign.Stage
const Light = Campaign.Light
# Positive slot = buy/upgrade an arrow, negative = prism, zero = field.
const BUILD := {
	205: [-1, 3, 4, -2, 4, 4, -6],
	206: [-9, 4, 5, 0, 5, 5, -10, 4, 4, 6, 3, 2, 7],
	207: [-9, -8, 10, 0, 10, 10, 3, 3, 3, 7, 7, 7, 6, 6, 6],
}
var nights := 0
var travelers := 0
var bursts := 0
var dawns := 0


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_scope()
	_rules()
	game = Scene.instantiate() as Modes
	game.progress.preview = true
	root.add_child(game)
	await process_frame
	await process_frame
	_key(KEY_L)
	_key(KEY_UP)
	_key(KEY_RIGHT)
	_key(KEY_5)
	for id: int in Stage.LIGHT_ISLES:
		await process_frame
		await process_frame
		normal = game.active as Normal
		battle = normal.battle
		_check(battle.stage.number == id and battle.light != null, "enter %d" % id)
		if battle.stage.number != id:
			break
		battle.set_physics_process(false)
		normal.camera.snap_duration_sec = 0.0
		_check(battle.stage.farm_limit == 1 and battle.fields.size() > 0, "land and farm budget")
		_check(not battle.build(battle.positions.size(), &"spire") and not battle.build(0, &"farm"), "separate sites")
		match id:
			205:
				await _tour()
			206:
				_rails()
			207:
				await _crossing()
		await _run_stage(id)
		if id != Stage.RAINBOW:
			_key(KEY_N)
		else:
			_key(KEY_SPACE)
			_check(battle.phase == Trial.Phase.PLAN and battle.boons.is_empty()
					and battle.gold == battle.stage.initial_gold and battle.light.crosses == 0
					and normal.towers.is_empty() and normal.board.prism.sparks.is_empty(), "clean replay")
	_check(nights == 12 and travelers == 276 and dawns == 9 and bursts > 30, "three complete voyages")
	game.queue_free()
	await process_frame
	print("Prisms: %d nights, %d arrivals, %d dawns, %d refractions, %d checks, %d failures" %
			[nights, travelers, dawns, bursts, checks, failures])
	quit(int(failures > 0))


func _scope() -> void:
	for id: int in Stage.Data.LEVELS:
		var sample := Campaign.new(id)
		var local: bool = id in Stage.LIGHT_ISLES
		_check((sample.light != null) == local and sample.build(0, &"spire") == local, "prism availability on %d" % id)
		for boon in Light.BOONS:
			_check(sample.allows_boon(boon) == local, "boon %s on %d" % [boon, id])
		_check(sample.stage.has_enemy(&"nautilus") == local, "shell scope on %d" % id)
		if local:
			_check(not sample.build(1, &"mortar") and not sample.build(1, &"beacon"), "armory scope")
			for id2 in Campaign.BOONS:
				_check(sample.allows_boon(id2) == (id2 in Light.POOL), "shared perks in the light pool")
			for i in range(2, sample.stage.waves.size() + 1):
				sample.night = i
				sample._draw_light_offers()
				var offers := sample.offers
				_check(offers.size() == 3 and offers[0] != offers[1] and offers[0] != offers[2]
						and offers[1] != offers[2], "varied choices")
				for boon in offers:
					_check(boon not in sample.boons and sample.allows_boon(boon), "only unclaimed usable choices")
				_check(sample.choose(0), "draw through all lenses")
		sample.free()


func _rules() -> void:
	var sample := Campaign.new(205)
	var gun := sample.preview_building(0, &"spire").gun
	var east := Light.axis(0)
	var north := Light.axis(1)
	_check(east == Light.axis(2) and north == Light.axis(3) and absf(east.dot(north)) < 0.001, "axes")
	_check(Light.covers(gun, east, Vector3(-5.75, 2, -0.48)) and Light.covers(gun, north, Vector3(0.48, 0, 5.75))
			and not Light.covers(gun, east, Vector3(0, 0, 0.49))
			and not Light.covers(gun, north, Vector3(0, 0, -5.76)), "flat and high endpoints")
	var wide := Trial.Gun.new()
	Light.tune(wide, true, [&"wide_lens", &"flywheel"])
	_check(Light.covers(wide, east, Vector3(-6.85, 0, 1)) and not Light.covers(wide, east, Vector3(0, 0, 1.1))
			and is_equal_approx(wide.cooldown, 0.84) and wide.damage == 26, "stacked lenses and high ground")
	var light := sample.light
	var pack: Array[Trial.Enemy] = []
	for i in 5:
		var victim := Trial.Enemy.new()
		victim.kind = &"nautilus"
		victim.health = 1000
		victim.actor = Trial.Traveler.new()
		root.add_child(victim.actor)
		victim.actor.position = Vector3(i - 2, 0, 0)
		pack.append(victim)
	var body := pack[2]
	pack[0].actor.portal_progress = 0.5
	pack[4].actor.position.z = 0.55
	sample._land_arrow(body, 100)
	_check(body.health == 970, "mist absorbs 70 percent")
	var hit := light.sweep(Vector3.ZERO, east, gun, pack, false)
	_check(hit == pack.slice(1, 4) and light.best == 3 and light.opened == 3, "pierce both ways, skip portal")
	_check(not pack[0].unveiled and is_equal_approx(body.exposure, 2.6), "invisible traveler is safe")
	sample._land_arrow(body, 100)
	_check(body.health == 835, "lit at impact")
	_check(light.refraction_bonus(body, Light.axis(2)) == 0, "half turn gives no cross")
	light.elapse(pack, 0.9)
	light.sweep(Vector3.ZERO, north, gun, pack, true)
	_check(light.refraction_bonus(body, north) == Light.REFRACTION and light.crosses == 1, "quarter turn bonus")
	_check(light.refraction_bonus(body, east) == 0 and is_equal_approx(body.exposure, 4.6), "one bonus, extended duration")
	sample.boons.append(&"afterglow")
	sample._land_arrow(body, 100)
	_check(body.health == 680, "amber arrow bonus")
	light.elapse(pack, 4.6)
	_check(body.exposure == 0.0 and body.light_axis == Vector3.ZERO, "light expires")
	sample._land_arrow(body, 100)
	_check(body.health == 650, "mist restored at impact")
	light.sweep(Vector3.ZERO, east, gun, pack, false)
	_check(light.opened == 3 and light.refraction_bonus(body, east) == 0, "no duplicate credit")
	_check(light.refraction_bonus(pack[1], east) == 0, "expired first mark")
	for traveler in pack:
		traveler.actor.free()
	sample.free()


func _tour() -> void:
	var start := battle.gold
	_click(normal.camera.project_world_to_screen(battle.positions[0]))
	_check(normal.selected == 0, "tap the first pad")
	_button("Secondary")
	_check(battle.gold == start - Light.PRICE and normal.towers.get(0) is Normal.Spire, "buy real prism model")
	if not normal.towers.has(0):
		return
	var tower := normal.towers[0] as Normal.Spire
	var gun := battle.gun_at(0)
	var lens := normal.camera.project_world_to_screen(tower.get_node("MuzzlePoint").global_position)
	var labels := normal.board.marker_positions()
	_check(lens.distance_to(labels[1]) > 23.0 and normal.pick_site(lens) == 0, "front prism remains selectable")
	_check(normal.pick_site(labels[1]) == 1, "shifted second label remains selectable")
	_check(tower.get_node("MuzzlePoint").position.is_equal_approx(Vector3.UP * 0.88), "model muzzle")
	_check(not battle.build(0, &"spire") and not battle.build(0, &"arrow"), "no stacking")
	_check(Light.covered_length(gun, battle.light_axis(), battle.positions[0], normal.board.sections) > 5.0, "long opening")
	var path := normal.nav.get_path_version()
	_key(KEY_E)
	_check(not tower._along_x and normal.nav.get_path_version() == path, "lens turns, fixed road stays")
	_check(is_zero_approx(Light.covered_length(gun, battle.light_axis(), battle.positions[0], normal.board.sections)), "dead angle")
	_key(KEY_B)
	var book := normal.ui.book
	_check(book.visible and book.page == 2 and book.items[book.current] == &"spire", "contextual guide")
	_key(KEY_M)
	await process_frame
	_check(book._model != null and book._model._model is Normal.Spire, "prism inspection")
	_key(KEY_V)
	_check(book.page == 0 and book.items == Light.POOL, "island boon list")
	_key(KEY_V)
	_key(KEY_8)
	await process_frame
	_check(book.items[book.current] == &"nautilus" and book._model != null
			and book._model._model is Normal.Nautilus, "shell inspection")
	_key(KEY_B)
	_key(KEY_Q)
	_key(KEY_1)
	_button("Secondary")
	_check(start == battle.gold and battle.built.is_empty() and normal.towers.is_empty(), "daytime refund")


func _rails() -> void:
	for track: Array in battle.stage.rails:
		for cell: Vector3 in battle.fields:
			var a: Vector3 = track[0]
			var b: Vector3 = track[1]
			b.y = 0.0
			_check(Geometry3D.get_closest_point_to_segment(cell, a, b).distance_to(cell) > 0.5, "free rail")
	_key(KEY_9)
	_key(KEY_T)
	_key(KEY_G)
	_key(KEY_SPACE)
	_key(KEY_SPACE)
	_tick(10)
	var half := battle.slide[0]
	_check(is_equal_approx(half, 20.0 * DT / 0.84), "two fixed simulation steps")
	normal.camera.snap_duration_sec = 0.21
	_key(KEY_E)
	var clock := battle._elapsed
	_tick(4)
	_check(battle.slide[0] == half and battle._elapsed == clock, "turn holds platforms and clocks")
	normal.camera._snap_tween.custom_step(0.3)
	normal.camera.snap_duration_sec = 0.0
	_key(KEY_Q)
	_tick(20)
	_check(battle.high_ground(8) and is_equal_approx(battle.gun_at(8).radius, Light.REACH * 1.2), "raised prism recalibration")
	_tick(1500)
	_check(battle.phase == Trial.Phase.REPORT and battle.stars == 0, "undefended lane loses")
	_check("北门" in normal.ui._light_retry_tip(), "retry points to north even with no shell opened")
	_key(KEY_SPACE)
	_check(battle.slide == [0.0, 0.0] and battle.light.opened == 0, "rails reset")


func _crossing() -> void:
	_key(KEY_E)
	_key(KEY_SPACE)
	var connection := false
	for i in 400:
		_tick(1)
		if battle.enemies.is_empty():
			continue
		var front := battle.enemies[0]
		if front.actor.crossing:
			connection = true
			_key(KEY_E)
			_check(front.actor.needs_portal, "committed enemy uses the old shore")
			break
	_check(connection and normal.camera.get_committed_quadrant() == 2, "east bridge to west")
	_tick(2000)
	_check(battle.phase == Trial.Phase.REPORT, "unguarded wave reaches core")
	_key(KEY_SPACE)
	normal.camera.snap_to_quadrant(0)
	await process_frame


func _buy(orders: Array) -> void:
	while not orders.is_empty():
		var step: int = orders[0]
		var site := absi(step) - 1 if step else battle.positions.size()
		var kind: StringName = &"farm" if step == 0 else (&"spire" if step < 0 else &"arrow")
		var price := battle.price(site, kind)
		_check(price > 0, "allowed construction %d" % step)
		if price > battle.gold or price < 1:
			break
		if step:
			_key(KEY_1 + site if site < 9 else KEY_0)
		else:
			normal.select_site(site)
		var before := battle.gold
		_key(KEY_T if step < 0 else (KEY_F if step == 0 else KEY_ENTER))
		_check(battle.gold == before - price and normal.towers.has(site), "paid for %d" % step)
		orders.pop_front()


func _run_stage(id: int) -> void:
	var orders: Array = BUILD[id].duplicate()
	seed(1234)
	for index in battle.stage.waves.size():
		var label := "%d night %d" % [id, index + 1]
		var q := 3 if id == 207 and index > 0 else 0
		normal.camera.snap_to_quadrant(q)
		if id == 206:
			var from_north := false
			var from_south := false
			for section in normal.board.sections:
				from_north = from_north or section.a == battle.stage.lanes[0][0]
				from_south = from_south or section.a == battle.stage.lanes[1][0]
			_check(from_north == (index != 1) and from_south == (index > 0), label + " only active entrances")
			_check(not normal.ui.light_sections.is_empty() and normal.ui.light_sections == normal.board.sections,
					label + " road markers and placement length match")
			if index == 1:
				_check(is_zero_approx(Light.covered_length(battle.gun_at(8), battle.light_axis(),
						battle.positions[8], normal.board.sections)), "idle bank has no coverage")
		if id == 206 and index in [1, 2]:
			_key(KEY_9 if index == 1 else KEY_0)
			_key(KEY_G)
			for tick in 60:
				battle._physics_process(DT)
			_check(battle.high_ground(7 + index), label + " dock")
			if index == 1:
				_check(Light.covered_length(battle.gun_at(8), battle.light_axis(), battle.positions[8],
						normal.board.sections) >= 5, "moving south restores coverage")
		_buy(orders)
		_key(KEY_SPACE)
		_check(battle.phase == Trial.Phase.DEFEND and not battle.speedup, label + " wave")
		var pulse := false
		var exposed := false
		var hint := false
		var turn_at := 660 if id == 205 else 840
		for tick in 3600:
			if index > 0 and id != 206 and tick == turn_at:
				var old_route := normal.nav.get_route()
				_key(KEY_Q if id == 207 else KEY_E)
				_check((old_route != normal.nav.get_route()) == (id == 207), label + " only rainbow redirects the rear")
			_tick(1)
			if battle.phase != Trial.Phase.DEFEND:
				break
			pulse = pulse or not normal.board.prism.flashes.is_empty()
			hint = hint or battle.turn_targets() > 0
			if not exposed:
				for victim in battle.enemies:
					if victim.kind == &"nautilus" and victim.exposure > 0:
						exposed = (victim.actor.visual as Normal.Nautilus)._exposed
						break
		_check(battle.phase != Trial.Phase.DEFEND and battle.core == battle.max_core and battle.leaks == 0, label + " no leaks")
		_check(battle.light.opened > 0 and battle.light.best > 0 and pulse and exposed, label + " shell and ray visuals")
		if index > 0 and id != 206:
			_check(hint and battle.light.crosses > 0, label + " actual refraction and prompt")
		bursts += battle.light.crosses
		travelers += battle.kills
		nights += 1
		if battle.phase == Trial.Phase.REPORT:
			break
		var gifts := battle.offers.duplicate()
		_check(gifts.size() == 3 and normal.ui.choices.visible and not battle.can_build(), label + " dawn")
		if gifts.size() != 3:
			return
		if index == 0:
			_check(gifts == [&"wide_lens", &"afterglow", &"flywheel"], label + " lens trio")
		var pick := 1 if index == 0 else maxi(0, gifts.find(&"pierce"))
		_key(KEY_1 + pick)
		_check(battle.offers == gifts, label + " accidental tap guard")
		normal.ui.choices._process(0.35)
		_key(KEY_1 + pick)
		_check(battle.offers.is_empty() and gifts[pick] in battle.boons and not normal.ui.choices.visible, label + " accept")
		dawns += 1
		await process_frame
	_check(battle.phase == Trial.Phase.REPORT and battle.stars == 3, "three stars on %d" % id)
