extends "res://tests/modes.gd"
## Play the fourth challenge through the real chart, tower buttons, route,
## projectiles and post-battle controls. Never open a player's save.
const Stage = Campaign.Stage
const Kit = Campaign.Dike
var dike: Kit
var gate: int
var front: int


func _run() -> void:
	for id: int in Stage.Data.LEVELS:
		if id == Stage.BREAKWATER:
			continue
		var other := Campaign.new(id)
		_check(other.dike == null and not other.build(0, &"beacon")
				and not other.build(other.positions.size(), &"bulwark"), "isolation on %d" % id)
		other.free()
	game = Scene.instantiate() as Modes
	game.progress.preview = true
	root.add_child(game)
	await process_frame
	await process_frame
	_key(KEY_L)
	_key(KEY_UP)
	_key(KEY_4)
	await process_frame
	await process_frame
	normal = game.active as Normal
	battle = normal.battle
	battle.set_physics_process(false)
	normal.camera.snap_duration_sec = 0.0
	dike = battle.dike
	_check(dike != null and battle.stage.number == Stage.BREAKWATER, "independent challenge entry")
	if dike:
		gate = dike.first + dike.tiles.find(Vector3(0, 0, -4))
		front = dike.first + dike.tiles.find(Vector3(0, 0, -3))
		_sites()
		await _placement()
		await _touchscreen()
		await _arrows()
		await _fall()
		await _winning_run()
	game.queue_free()
	await process_frame
	print("Breakwater: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))


func _sites() -> void:
	_check(dike.first == 10 and dike.tiles.size() == 16 and dike.is_tile(front) and dike.is_tile(gate), "road and pad budgets")
	var graph := battle.stage.graph_definition()
	var used := {}
	for i in dike.tiles.size():
		var spot := dike.tiles[i]
		var edge := dike._edges[i]
		var a: Vector3 = graph.nodes[edge.x]
		var b: Vector3 = graph.nodes[edge.y]
		_check(not used.has(spot) and is_equal_approx(a.y, b.y) and
				Geometry3D.get_closest_point_to_segment(spot, a, b).is_equal_approx(spot), "one level straight per site %d" % i)
		used[spot] = true
		for endpoint: Vector3 in [a, b]:
			_check(spot.distance_to(endpoint) >= Kit.CLEARANCE, "fork, landing and corner clearance %d" % i)
		for pair: Array in battle.stage.gaps:
			_check(a not in pair and b not in pair, "no bridge approach or exit at %d" % i)
	var cam := normal.camera
	var reserved := [battle.stage.lanes[0][1], battle.stage.lanes[0][0], battle.stage.lanes[0][-1]]
	for pair: Array in battle.stage.gaps:
		reserved.append_array(pair)
	for zoom: float in [cam.min_ortho_size, cam.max_ortho_size, cam.default_ortho_size]:
		cam.set_ortho_size(zoom)
		for q in 4:
			cam.snap_to_quadrant(q)
			_key(KEY_F)
			for p: Vector3 in reserved:
				_click(cam.project_world_to_screen(p))
				_check(normal.selected < 0 and normal.ui.planting, "reserved tap Q%d at %s" % [q, p])
			for i in dike.tiles.size():
				var point := cam.project_world_to_screen(dike.tiles[i])
				_check(normal.pick_site(point) == dike.first + i, "shield tool Q%d tile %d" % [q, i])
			_key(KEY_ESCAPE)
			var labels := normal.board.marker_positions()
			for i in dike.first:
				_check(normal.pick_site(labels[i]) == i and normal.pick_site(cam.project_world_to_screen(battle.positions[i])) == i,
						"pad and label Q%d site %d" % [q, i])
			for i in dike.tiles.size():
				_check(normal.pick_site(cam.project_world_to_screen(dike.tiles[i])) == dike.first + i, "direct road pick %d" % i)
	cam.snap_to_quadrant(0)
	_check(normal.towers.is_empty() and battle.gold == 175, "no charges while picking")


func _road(site: int) -> Vector2:
	return normal.camera.project_world_to_screen(dike.point(site))


func _placement() -> void:
	var initial := battle.gold
	var path := normal.nav.get_path_version()
	_check(not battle.build(-1, &"bulwark") and not battle.build(0, &"bulwark") and not battle.build(999, &"bulwark"), "walls on road only")
	_check(not battle.build(front, &"beacon") and not battle.build(front, &"arrow")
			and not battle.build(front, &"farm") and not battle.build(2, &"mortar"), "no road towers, farms or exotic weapons")
	_button("Fields")
	_click(normal.camera.project_world_to_screen(battle.stage.lanes[0][1]))
	_check(normal.hud._notice.contains("岔口") and normal.ui.planting, "protected junction has feedback")
	_click(_road(front))
	_button("Secondary")
	_check(normal.ui.planting and battle.gold == initial, "relocate before paying")
	for i in 3:
		_click(_road(front))
		_button("Deploy")
		_key(KEY_ENTER)
		_check(battle.gold == initial - Kit.WALL_PRICE and normal.towers[front] is Normal.Bulwark and
				dike.walls.size() == 1 and battle.gun_at(front) == null, "single charge, non-shooting road shield")
		_button("Secondary")
		_check(normal.towers.is_empty() and dike.walls.is_empty() and battle.gold == initial, "return wall during daytime")
		_click(normal.board.marker_positions()[1])
		_button("Secondary")
		_key(KEY_T)
		_check(normal.towers[1] is Normal.Beacon and is_equal_approx(dike.lamps[1].y, Normal.Beacon.FLAME_CENTER_Y)
				and battle.gold == initial - Kit.LAMP_PRICE, "one flame on a numbered pad")
		_check(not battle.build(1, &"arrow") and battle.gun_at(1) == null and battle.built.is_empty(), "beacon occupies but never shoots")
		_button("Secondary")
		_check(normal.towers.is_empty() and dike.lamps.is_empty() and battle.gold == initial, "daytime beacon resale")
	_check(battle.farm_count() == 0 and battle.fields.is_empty() and normal.nav.get_path_version() == path, "no farm and no topology edit")
	_key(KEY_B)
	var book := normal.ui.book
	_check(book.items == Book.DIKE_BUILDINGS and book.page == 2, "local field guide")
	_key(KEY_M)
	await process_frame
	_check(book._model._model is Normal.Bulwark and not book._variant.visible, "animated shield, no fake levels")
	_key(KEY_2)
	_key(KEY_SPACE)
	await process_frame
	_check(book._model._model is Normal.Beacon and not book._variant.visible, "animated flame")
	_key(KEY_B)
	_check(battle.gold == initial and battle.structures.is_empty(), "preview is free")


func _touch_at(p: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.window_id = root.get_window_id()
		event.position = root.get_final_transform() * p
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame


func _touchscreen() -> void:
	# Window coordinates include the viewport's landscape scaling. Exercise
	# both the touch and the emulated button click from the same finger.
	var ui := normal.ui
	await _touch_at(normal.board.marker_positions()[1])
	_check(ui._second.visible and normal.selected == 1, "touch pad through its number")
	await _touch_at(ui._second.get_global_rect().get_center())
	_check(battle.gold == 140 and dike.lamps.has(1), "touch buys exactly one lamp")
	await _touch_at(ui._fields.get_global_rect().get_center())
	_check(ui.planting and normal.selected == -1, "switch from a tower to placing on the road")
	await _touch_at(normal.camera.project_world_to_screen(battle.stage.gaps[0][0]))
	_check(ui.planting and normal.selected == -1 and battle.gold == 140, "touching bridge is free")
	await _touch_at(_road(front))
	_check(not ui.planting and normal.selected == front, "touch chooses a shield plot")
	await _touch_at(ui._place.get_global_rect().get_center())
	_check(battle.gold == 110 and dike.walls.has(front), "touch buys exactly one shield")
	await _touch_at(ui._second.get_global_rect().get_center())
	_check(dike.walls.is_empty() and battle.gold == 140, "touch can return the wall")
	await _restart()
	_key(KEY_1)
	_key(KEY_ENTER)
	_key(KEY_SPACE)
	_key(KEY_2)
	_check(normal.ui.dike_links.x == 1 and normal._marks._arcs.size() == 1, "nighttime fire forecast before purchase")
	_key(KEY_T)
	_check(dike.lamps.has(1) and battle.gold == 95, "T buys a beacon by night")
	_button("Secondary")
	_check(dike.lamps.is_empty() and battle.gold == 121, "night sale returns 75%")
	await _restart()


func _restart() -> void:
	for site: int in normal.towers.keys():
		normal._remove(site)
	normal.select_site(-1)
	battle.reset()
	normal.camera.snap_to_quadrant(0)
	await process_frame


func _arrows() -> void:
	_key(KEY_2)
	_key(KEY_T)
	_key(KEY_3)
	_key(KEY_T)
	_key(KEY_SPACE)
	_tick(38)
	var enemy := battle.enemies[0]
	var flame: Vector3 = dike.lamps[1]
	_check(not Kit.crosses_fire(flame + Vector3.UP, flame + Vector3.UP * 2.0, flame), "no ignition on upper deck")
	_check(Kit.crosses_fire(flame, flame, flame) and not Kit.crosses_fire(Vector3.ZERO, Vector3.ZERO, flame), "stationary tip")
	var arrow := Trial.Arrow.new()
	arrow.enemy = enemy
	arrow.damage = 12
	arrow.start = flame + Vector3.LEFT
	arrow.flight_time = DT
	enemy.health = 200
	enemy.pending = arrow.damage
	battle.arrows.append(arrow)
	# Both flames lie inside this single-frame sweep. Neither endpoint does.
	enemy.actor.global_position = dike.lamps[2] + Vector3.RIGHT - Vector3.UP * 0.35
	battle._step_arrows(DT)
	_check(dike.fires == 1 and enemy.health == 200 - 12 - Kit.FIRE_BONUS, "cross two lights on the last frame, only one boost")
	_check(battle.arrows.is_empty() and enemy.pending == 0 and enemy.burn_ticks == 2, "all reserved damage released")
	battle._tick_burn(1.0)
	enemy.ignite(Kit.SCORCH)
	enemy.ignite(Kit.SCORCH)
	_check(enemy.burn_ticks == 2 and enemy.burn_damage == Kit.SCORCH, "refresh without stacking")
	for i in 3:
		battle._tick_burn(1.0)
	_check(enemy.health == 200 - 12 - Kit.FIRE_BONUS - 3 * Kit.SCORCH and enemy.burn_ticks == 0, "two more ticks then expiry")
	await _restart()


func _fall() -> void:
	# Allow the first ground unit to occupy the nearest plot before trying
	# to buy a wall there. The preview has to unlock again when it leaves.
	_key(KEY_SPACE)
	_tick(33)
	_click(_road(gate))
	_check(normal.selected == gate and not normal.ui._place.disabled, "select empty road in combat")
	_tick(42)
	await process_frame
	await process_frame
	var cash := battle.gold
	_key(KEY_ENTER)
	_check(normal.ui._place.disabled and battle.gold == cash and not dike.walls.has(gate), "no building through an enemy")
	_click(_road(front))
	_key(KEY_F)
	var wall: Kit.Wall = dike.walls[front]
	_check(battle.gold == cash - Kit.WALL_PRICE and not battle.sell(front), "buy at night, no instant refunds")
	_tick(75)
	var leader := battle.enemies[0]
	var feet := leader.actor.global_position
	_check(is_equal_approx(feet.distance_to(dike.point(front)), Kit.CONTACT), "stops before the shield")
	_check(dike.striking.size() == 1 and dike.striking.get(leader.id) == wall, "only the leader swings")
	var rig := leader.actor.visual.get_node("Rig") as CampaignArt.EnemyWalkAnimator
	var target := leader.aim_point()
	var max_pull := 0.0
	var max_bump := 0.0
	var before := dike.blows
	for i in 35:
		_tick(1)
		await process_frame
		max_pull = maxf(max_pull, rig.body_pivot.position.z)
		max_bump = minf(max_bump, rig.body_pivot.position.z)
	_check(max_pull > 0.08 and max_bump < -0.04 and dike.blows > before, "slime pulls back and strikes with the wall timer")
	_check(leader.aim_point().is_equal_approx(target), "swing leaves ballistic aim fixed")
	var hp := wall.hp
	var pose := rig.body_pivot.transform
	_key(KEY_B)
	_key(KEY_M)
	await process_frame
	_check(not battle.can_process() and not normal.towers[front].can_process(), "book freezes actor, shield and wave")
	_check(pose.is_equal_approx(rig.body_pivot.transform), "no extra swing under the book")
	_key(KEY_B)
	_key(KEY_E)
	_check(normal.hud.quadrant == 1 and leader.actor.route == normal.nav.get_route(), "a blocked unit can still reroute")
	_check(leader.actor.global_position.is_equal_approx(feet) and wall.hp == hp, "no teleport or extra damage on turn")
	_check(not dike.on_route(12, normal.nav.get_route()) and dike.road_name(12, battle.stage) == "东堤", "name the side road to reopen")
	_check(dike.on_route(23, normal.nav.get_route()) and dike.road_name(23, battle.stage) == "中湾石阶", "name the stair detour")
	_click(_road(gate))
	await process_frame
	_check(normal.selected == front and dike.occupied(gate, battle.enemies), "a queued follower still occupies the neighbouring tile")
	_key(KEY_ESCAPE)
	_tick(260)
	_check(wall.hp == 0 and dike.blows == 7 and leader.actor.global_position.z > dike.point(front).z, "seventh hit opens the road")
	_check(not battle.build(front, &"bulwark") and not battle.sell(front), "no rebuilding rubble in combat")
	_click(_road(front))
	_key(KEY_ENTER)
	_check(normal.hud._notice.contains("破损") and normal.hud._notice.contains("自动修复"), "pressing Enter on rubble explains repair")
	for i in 600:
		if not dike.occupied(gate, battle.enemies):
			break
		_tick(1)
	_click(_road(gate))
	_check(normal.selected == gate and not normal.ui._place.disabled, "space is free after the queue clears")
	_tick(2600)
	_check(battle.phase == Trial.Phase.REPORT and battle.core == 0, "bare shield cannot stall indefinitely")
	_button("Trial")
	_check(dike.walls.is_empty() and dike.lamps.is_empty() and normal.towers.is_empty() and battle.gold == 175, "clean trial retry")
	normal.camera.snap_to_quadrant(0)
	# Turn while the first unit is crossing. The eastern gate and its
	# barricade must still be used by it while later units take the stairs.
	_click(_road(12))
	_key(KEY_ENTER)
	_key(KEY_SPACE)
	for i in 480:
		if not battle.enemies.is_empty() and battle.enemies[0].actor.crossing:
			break
		_tick(1)
	leader = battle.enemies[0]
	_check(leader.actor.crossing, "leader reached east bridge")
	_key(KEY_E)
	_check(leader.actor.needs_portal and battle.enemies.back().actor.route == normal.nav.get_route(), "split keeps old exit")
	var passed := false
	for i in 660:
		_tick(1)
		if leader.actor.inside_portal():
			passed = true
		if dike.blows:
			break
	_check(passed and dike.blows > 0 and leader.actor.global_position.distance_to(dike.point(12)) < 0.5,
			"committed leader crosses by portal and respects the old wall")
	await _restart()


func _winning_run() -> void:
	var trail: MeshInstance3D
	var shots := 0
	var hits := 0
	var airborne := 0
	_key(KEY_1)
	_button("Deploy")
	_key(KEY_2)
	_check(normal.ui.dike_links.x == 1 and normal._marks._arcs.size() == 1, "arrow-to-lamp placement forecast")
	_button("Secondary")
	_key(KEY_3)
	_key(KEY_ENTER)
	_button("Fields")
	_click(_road(front))
	_button("Deploy")
	_check(battle.gold == 20 and battle.built.size() == 2 and battle.structures.size() == 4, "155 gold opening via the HUD")
	for night in range(1, 4):
		if night == 2:
			_key(KEY_1)
			_key(KEY_ENTER)
			_click(_road(gate))
			_key(KEY_ENTER)
		elif night == 3:
			_key(KEY_1)
			_key(KEY_ENTER)
			_key(KEY_9)
			_key(KEY_ENTER)
		_button("Trial")
		if night == 2:
			_key(KEY_SPACE)
		var lit := 0
		var struck := 0
		var flyers := {}
		for i in 3000:
			if battle.phase != Trial.Phase.DEFEND:
				break
			_tick(1)
			if lit == 0 and battle.arrows.any(func(shot: Trial.Arrow) -> bool: return shot.scorch > 0):
				await process_frame
				await process_frame
				var ribbons := normal.projectiles._flames
				_check(not ribbons.is_empty() and ribbons[0].visible, "fire trail in flight")
				if not ribbons.is_empty():
					_check(trail == null or trail == ribbons[0], "reuse the 3D fire ribbon")
					trail = ribbons[0]
			lit = maxi(lit, dike.fires)
			struck = maxi(struck, dike.blows)
			if night == 2:
				for enemy in battle.enemies:
					if enemy.flying:
						flyers[enemy.id] = true
						_check(not dike._limits.has(enemy.id), "aerial lane never held by a wall")
		shots += lit
		hits += struck
		airborne += flyers.size()
		_check(battle.kills + battle.leaks == [15, 20, 20][night - 1] and battle.offers.is_empty(), "all scheduled arrivals on night %d" % night)
		_check(battle.arrows.is_empty() and battle.enemies.is_empty(), "all homing arrows released")
		if night < 3:
			_check(battle.phase == Trial.Phase.PLAN and battle.night == night + 1 and battle.dawn_income == 40, "dawn reward")
			_check(dike.walls[front].hp == Kit.DURABILITY and is_equal_approx(normal.towers[front]._integrity, 1.0), "repair logic + model")
		await process_frame
		await process_frame
		_check(trail != null and not trail.visible, "no burning trail left at dawn")
	_check(airborne == 5 and shots > 0 and hits > 0, "both buildings contribute with five fliers")
	_check(battle.stars == 3 and battle.core == 85 and battle.phase == Trial.Phase.REPORT, "full health clear using only earned income")
	_check(not battle.stage.has_next() and not normal.ui._next.visible, "no unlock chain")
	print("Double Lantern Dike   core=", battle.core, "  gold=", battle.gold, "  ignitions=", shots, "  hits=", hits)
	_key(KEY_SPACE)
	_check(normal.towers.is_empty() and dike.blows == 0 and dike.fires == 0 and not battle.speedup, "retry clears counters and effects")
