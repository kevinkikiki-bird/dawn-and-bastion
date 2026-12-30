extends "res://tests/modes.gd"
## Navigate from the unmodified starting purse to the last boss using real
## controls. Drive the same 60 Hz steps manually to avoid render-speed drift.
const Progress = preload("res://scripts/defense/campaign_progress.gd")
const ORDER: Dictionary = {
	1: ["A3", "A8", "P", "A3", "A3", "A5", "A8"],
	2: ["M5", "A7", "P", "A8", "A7", "A7", "A5", "A8", "A8", "A5"],
	3: ["A5", "I9", "P", "A5", "A7", "A10", "A11", "A5", "I6", "A9", "A9"],
	4: ["P", "A5", "I6", "A14", "A7", "A8", "A7", "A11", "A7", "A11", "A11", "A5", "A5", "A6"],
	5: ["P", "A3", "I7", "A11", "A12", "A3", "A12", "A12", "A8", "A3", "A7"],
	6: ["P", "A4", "I6", "A8", "A7", "A4", "A4", "A9", "A7", "A12", "A7", "A6"],
	7: ["P", "A10", "I7", "A6", "A5", "A10", "A10", "A11", "A11", "A6", "A6", "A11", "A4", "A7", "A7"],
	8: ["I5", "A6", "A7", "A8", "M1", "A5", "M3", "A5", "A8", "A8", "A6", "A6", "A7", "A7", "I4", "A4", "A4", "A2", "A2", "A2", "A12", "A12", "A12", "A9", "A9", "A9"],
	101: ["M2", "I5", "A6", "A6", "A6", "A5", "A2", "A4", "A4", "A4"],
	102: ["M9", "A8", "A5", "A8", "A8", "A5", "A5", "I10", "A9", "A9", "A10"],
	103: ["M1", "I10", "A5", "A4", "A4", "A4", "A5", "A5", "A10", "A1", "A1", "A9", "A9", "A9"],
	110: ["P", "A2", "I11", "A4", "A7", "A5", "I12", "A5", "A5", "A11", "A11", "A12", "A6"],
	104: ["A2", "A1", "P", "P", "A2", "A2", "I5", "A5", "A5", "M6", "A6", "A6", "A3"],
	105: ["M3", "I8", "P", "A7", "A7", "A7", "A8", "A8", "A3", "A3", "A2", "A2", "A2"],
	106: ["M2", "I5", "A3", "A3", "A3", "A2", "A2", "A5", "A5", "A1", "A1", "A1", "I6", "A6", "A6"],
	107: ["P", "A5", "I8", "A9", "A4", "A5", "A4", "A5", "A9", "A9", "A4"],
	108: ["A1", "M3", "I6", "A8", "A1", "A1", "A8", "A8", "I2", "A3", "A3", "A6", "A6", "A10", "A10", "A10"],
	109: ["P", "A8", "I6", "M4", "A1", "A8", "A8", "A9", "A9", "A9", "A6", "A6", "A4", "A4", "A1", "A1", "I5", "A5", "A5", "M7", "A7", "A7", "A2", "A2", "A2"],
}
const TOTALS: Dictionary = {
	1: 37, 2: 56, 3: 82, 4: 122, 5: 99, 6: 117, 7: 141, 8: 225,
	101: 55, 102: 51, 103: 84, 110: 119,
	104: 75, 105: 89, 106: 136, 107: 109, 108: 134, 109: 217,
}
var nights: int = 0


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_storage()
	game = Scene.instantiate() as Modes
	root.add_child(game)
	await process_frame
	await process_frame
	_key(KEY_L)
	_key(KEY_2)
	_check(game.active.battle.stage.number == 1 and not game.progress.unlocked(2), "locked mine")
	if game.active.ui.voyage.visible:
		_key(KEY_ESCAPE)
	for id: int in ORDER:
		if id == 101:
			_key(KEY_TAB)
			await process_frame
			game.active.camera.snap_duration_sec = 0.0
			game.active.camera.snap_to_quadrant(2)
			_check_steps(game.active, "Climb*Tread_*", 16)
			game.active.camera.snap_to_quadrant(0)
			_key(KEY_L)
			_key(KEY_V)
			_key(KEY_1)
		elif id == 104:
			_key(KEY_L)
			_key(KEY_UP)
			_key(KEY_2)
		elif id != 1:
			_key(KEY_N)
		await process_frame
		await process_frame
		normal = game.active as Normal
		if normal == null or normal.battle.stage.number != id:
			_check(false, "advance to %d by map / next" % id)
			break
		battle = normal.battle
		battle.set_physics_process(false)
		normal.camera.snap_duration_sec = 0.0
		_sites(id)
		_mechanics(id)
		await process_frame
		await _clear_island(id)
		if battle.stars == 0:
			break
	_check(nights == 93, "all 93 regular and event nights")
	game.queue_free()
	await process_frame
	print("Archipelago: %d checks, %d failures, %d nights" % [checks, failures, nights])
	quit(int(failures > 0))


func _storage() -> void:
	var path := "user://test-stars-%s.cfg" % Time.get_ticks_usec()
	var local := Progress.new()
	local.open(path)
	local.record(3, 2)
	_check(local.best.is_empty() and local.unlocked(103), "locked stage cannot grant unlocks")
	local.record(1, 3)
	local.record(1, 1)
	local.preview = true
	local.record(2, 3)
	var saved := Progress.new()
	saved.open(path)
	_check(saved.best.get(1) == 3 and saved.unlocked(2) and not saved.unlocked(3), "best star and preview isolation")
	_check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK, "delete fixture")


func _reset_island() -> void:
	for site: int in normal.towers.keys():
		normal._remove(site)
	battle.reset()
	normal.board.sections = battle.route_sections()
	normal.select_site(-1)


func _sites(id: int) -> void:
	var count: int = battle.positions.size()
	var original: int = battle.branch
	var original_slide: Array[float] = battle.slide.duplicate()
	_check(battle.fields.size() > battle.stage.farm_limit, "soil to choose from")
	_check(not battle.build(0, &"farm") and not battle.build(count, &"arrow"), "separate tower pads and plots")
	_check(battle.nav.get_route().size() >= 3, "registered path")
	if not battle.stage.gaps.is_empty():
		var graph: Dictionary = battle.stage.graph_definition()
		var nodes: Dictionary = graph.nodes
		for site: Vector3 in battle.positions:
			for edge: Dictionary in graph.static_edges:
				var a: Vector3 = nodes[edge.from]
				var b: Vector3 = nodes[edge.to]
				# Exclude the direct flight edge.
				if edge.from == nodes.size() - 1:
					continue
				var near: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(site.x, site.z),
						Vector2(a.x, a.z), Vector2(b.x, b.z))
				_check(near.distance_to(Vector2(site.x, site.z)) >= 0.90, "pad clear of deck %d" % id)
	for q: int in range(4):
		normal.camera.snap_to_quadrant(q)
		var parity: int = q % 2 if battle.stage.forks else 0
		_check(battle.branch == (original + parity) % 2, "rotation state %d Q%d" % [id, q])
		if normal.board.separate_labels:
			var labels := normal.board.marker_positions()
			var crystal := normal.camera.project_world_to_screen(normal.art._core_crystal.global_position)
			for i: int in range(labels.size()):
				_check(labels[i].distance_to(crystal) >= 11.0 + normal.camera.get_pixels_per_world_unit() * 0.32, "label clears core %d Q%d #%d" % [id, q, i + 1])
				_check(normal.pick_site(labels[i]) == i, "label selects pad %d Q%d #%d" % [id, q, i + 1])
		for site: int in range(count):
			var at: Vector2 = normal.camera.project_world_to_screen(battle.positions[site])
			if not battle.stage.gaps.is_empty():
				for other: int in range(site):
					var prior: Vector2 = normal.camera.project_world_to_screen(battle.positions[other])
					_check(at.distance_to(prior) >= 44, "optical pad spacing %d Q%d #%d vs #%d" % [id, q, site + 1, other + 1])
			_click(at)
			_check(normal.selected == site, "pad %d Q%d #%d" % [id, q, site + 1])
		_key(KEY_F)
		_check(normal.ui.planting and normal.board.targeting, "planting without tower overlays")
		for i: int in range(battle.fields.size()):
			var pixel: Vector2 = normal.camera.project_world_to_screen(battle.fields[i])
			_check(normal.pick_site(pixel) == count + i, "ground projection on %d Q%d" % [id, q])
		_key(KEY_ESCAPE)
	normal.camera.snap_to_quadrant(0)
	_check(battle.branch == original and battle.slide == original_slide, "return to opening alignment")
	for i: int in range(battle.stage.farm_limit):
		_key(KEY_F)
		_click(normal.camera.project_world_to_screen(battle.fields[i]))
		_check(normal.selected == count + i, "plot picked %d" % id)
		_key(KEY_F)
		_check(normal.towers.has(count + i), "farm view installed")
	var cash: int = battle.gold
	_check(cash == battle.stage.initial_gold - 35 * battle.stage.farm_limit and battle.built.is_empty(), "farm budget")
	_check(not battle.build(count + battle.stage.farm_limit, &"farm") and battle.gold == cash, "farm cap")
	_key(KEY_ENTER)
	_check(battle.gold == cash - 45, "upgrade at cap")
	_button("Secondary")
	_check(battle.gold == cash + 15 and battle.farm_count() == battle.stage.farm_limit - 1, "sale releases plot")
	_key(KEY_F)
	_click(normal.camera.project_world_to_screen(battle.fields[-1]))
	_key(KEY_ENTER)
	_check(battle.farm_count() == battle.stage.farm_limit, "replant elsewhere")
	_reset_island()
	_key(KEY_B)
	_key(KEY_V)
	_check(normal.ui.book.page == 1, "monster guide")
	_key(KEY_V)
	_check(normal.ui.book.page == 2, "building guide")
	_key(KEY_B)


func _mechanics(id: int) -> void:
	match id:
		2:
			_key(KEY_5)
			_key(KEY_M)
			_check(normal.towers[4].has_node("MuzzlePoint"), "mortar mounted")
			_key(KEY_SPACE)
			_tick(110)
			_check(not battle.shells.is_empty(), "mortar launches")
			if not battle.shells.is_empty():
				var shell: Trial.Shell = battle.shells[0]
				_check(shell.hit_damage(shell.target) == 55, "shell core damage")
				_check(shell.hit_damage(shell.target + Vector3.RIGHT) == 41, "shell rim damage")
				_check(shell.hit_damage(shell.target + Vector3.RIGHT * 2) == 0, "shell outside")
				_key(KEY_5)
				_button("Secondary")
				_check(not battle.built.has(4) and shell in battle.shells, "sale preserves volley")
			_tick(1800)
			if battle.phase == Trial.Phase.PLAN:
				normal.ui.choices._process(0.35)
				_key(KEY_1)
				_key(KEY_SPACE)
				_tick(1800)
			_check(battle.core == 0 and battle.phase == Trial.Phase.REPORT, "undefended defeat")
			_key(KEY_SPACE)
			_check(battle.core == 120 and battle.gold == 165 and battle.night == 1 and battle.stars == 0, "clean retry")
		3:
			_key(KEY_6)
			_key(KEY_M)
			battle.night = 2
			_key(KEY_SPACE)
			_tick(68)
			var bat: Trial.Enemy = battle.enemies[0]
			_check(bat.flying and bat.actor.route.size() == 2, "flight uses direct edge")
			_check(battle.in_range(5, bat.actor.position) and battle.shells.is_empty(), "mortar ignores bat")
			var shell := Trial.Shell.new()
			shell.target = bat.actor.position
			shell.radius = 1.35
			shell.damage = 999
			battle.shells.append(shell)
			battle._step_shells(Trial.Shell.FLIGHT)
			_check(bat.health == bat.max_health, "splash skips bat")
			_key(KEY_1)
			_key(KEY_I)
			_tick(2)
			_check(bat.chilled > 0 and bat.actor.speed_factor < bat.base_speed, "frost catches flying enemy")
			var frost: Campaign.Building = battle.structure(0)
			for tier: int in range(1, 4):
				frost.level = tier
				battle._calibrate(frost)
				_check(frost.gun.arrows == tier, "frost chains with level")
			battle.boons.append(&"frost")
			battle._calibrate(frost)
			_check(frost.gun.arrows == 4, "brittle frost chain")
		4:
			_key(KEY_SPACE)
			_tick(75)
			_key(KEY_Z)
			_check(normal.ui.aiming, "thunder arms")
			_click(Vector2(120, 340))
			_check(normal.ui.aiming and battle.zap_left == 0, "missed pointer cannot spend charge")
			_click(normal.camera.project_world_to_screen(battle.enemies.front().aim_point()))
			_check(battle.zap_left == 9 and battle.kills == 1 and not normal.ui.aiming, "thunder lands")
			_check(not battle.strike(Vector3.ZERO), "thunder cooldown")
			_key(KEY_L)
			_check(not battle.can_process(), "map pauses night")
			_key(KEY_ESCAPE)
			_check(battle.can_process(), "resume from map")
		101, 103:
			if id == 101:
				var plot: int = -1
				for i: int in range(battle.fields.size()):
					if battle.near_channel(battle.positions.size() + i):
						plot = battle.positions.size() + i
						break
				_check(plot >= 0 and battle.build(plot, &"farm"), "usable channel bank")
				_key(KEY_R)
				if plot >= 0:
					_check(battle.farm_yield(battle.structure(plot), true) == 18, "channel farm bonus")
				_check(is_equal_approx(battle.gun_at(5).cooldown, 0.44), "channel speed bonus")
			else:
				var active: Array[Dictionary] = normal.board.sections
				normal.board.sections = normal.nav.get_walk_sections([0, 1, 2, 3])
				_check_steps(normal, "RampTread_*", 14)
				_check_steps(normal, "LinkTread_*", 9)
				normal.board.sections = active
			_split(id)
		102, 110:
			_rails()
		104, 105, 106, 107, 108, 109:
			_optical()
	_reset_island()


func _check_steps(view: Modes.View, pattern: String, expected: int) -> void:
	var steps: Array[Node] = view.find_children(pattern, "MeshInstance3D", true, false)
	_check(steps.size() == expected, "all %d steps exist, got %d" % [expected, steps.size()])
	for mesh: MeshInstance3D in steps:
		var center: Vector3 = mesh.global_position + Vector3.UP * mesh.get_aabb().size.y * 0.5
		var found: bool = false
		for segment: Dictionary in view.board.sections:
			var a: Vector3 = segment.a
			var b: Vector3 = segment.b
			if a.y == b.y:
				continue
			var flat: Vector3 = Vector3(b.x - a.x, 0, b.z - a.z)
			var f: float = (center - a).dot(flat) / flat.length_squared()
			if f < 0 or f > 1:
				continue
			if view.nav.walk_point(a, b, f).distance_to(center) < 0.015:
				found = true
				break
		_check(found, "feet meet %s at %s" % [mesh.name, center])


func _optical() -> void:
	var cam: OrthoOrbitCamera = normal.camera
	var pairs: Array[BridgeAnchorPair] = normal.get_bridge_pairs()
	var id: int = battle.stage.number
	var costs: Array = {
		104: [8, 12, 13, 13], 105: [15, 16, 11, 16], 106: [9, 13, 21, 17],
		107: [10.5, 16.5, 16.5, 13.5], 108: [19, 19, 12, 8], 109: [11.5, 18.5, 20.5, 8.5],
	}[id]
	_check(pairs.size() == {104: 2, 105: 2, 106: 3, 107: 2, 108: 2, 109: 4}[id], "distinct optical bridges")
	for q: int in range(4):
		cam.snap_to_quadrant(q)
		_check(battle.nav.get_route_cost() == costs[q], "optical route at Q%d" % q)
		for i: int in range(pairs.size()):
			var p: BridgeAnchorPair = pairs[i]
			var a: Vector2 = cam.project_world_to_screen(p.get_anchor_a_global_pos())
			var b: Vector2 = cam.project_world_to_screen(p.get_anchor_b_global_pos())
			_check((a.distance_to(b) < 0.1) == (q == battle.stage.views[i]) and p.is_bridge_visual_active() == (q == battle.stage.views[i]), "only aligned pair is live")
		_check(battle.nav.get_route(1).size() == 2, "flight remains separate")
		if q in battle.stage.views:
			continue
		_check_steps(normal, "StepTread_*", {104: 16, 105: 17, 106: 16, 107: 16, 108: 16}[id])
	cam.snap_to_quadrant(battle.stage.views[0])
	_key(KEY_SPACE)
	_tick(215 if id in [106, 108, 109] else 172)
	var front: Trial.Enemy = battle.enemies[0]
	var rear: Trial.Enemy = battle.enemies[1]
	var old: PackedInt64Array = front.actor.route.duplicate()
	var pos: Vector3 = front.actor.position
	_key(KEY_E)
	_check(not cam.is_seam_locked() and front.actor.route == old and front.actor.position == pos, "committed bridge stays")
	_check(front.actor.needs_portal and not rear.actor.needs_portal and rear.actor.route == battle.nav.get_route(), "rear takes new route")
	_check(front.actor.portal_exit.is_equal_approx(battle.stage.gaps[0][1]), "original destination")
	var hidden: bool = false
	for step: int in range(260):
		_tick(1)
		if front.actor.inside_portal() and not hidden:
			hidden = true
			_key(KEY_Q)
			_key(KEY_E)
			_check(front.actor.inside_portal(), "no restart inside optical portal")
		if hidden and front.actor.portal_progress < 0.0:
			break
	_check(hidden and front.actor.position.y > 1.99 and front.actor.visual.scale == Vector3.ONE, "reached upper shore")
	cam.snap_to_quadrant(0)


func _split(id: int) -> void:
	_key(KEY_SPACE)
	_tick(150)
	var first: Trial.Enemy = battle.enemies[0]
	var second: Trial.Enemy = battle.enemies[1]
	var before: Vector3 = first.actor.position
	var behind: Vector3 = second.actor.position
	var path: PackedInt64Array = battle.nav.get_route(battle.stage.route_index(0, 1))
	normal.camera.snap_to_quadrant(1)
	_check(battle.branch == 0 and first.committed and not second.committed, "only front group committed")
	_check(first.actor.position == before and second.actor.position == behind, "no teleport on rotation")
	_check(first.actor.needs_portal and first.branch == 1 and second.branch == 0, "old span assigned")
	var far: Vector3 = first.actor.road.get_point_position(path[3 if id == 103 else 2])
	_check(first.actor.portal_exit == far, "exit on original far lip")
	var saw_portal: bool = false
	var emerged: bool = false
	for i: int in range(260):
		_tick(1)
		if first.actor.inside_portal() and not saw_portal:
			saw_portal = true
			var progress: float = first.actor.portal_progress
			_key(KEY_R)
			_key(KEY_R)
			_check(first.actor.portal_progress == progress, "rapid turns preserve portal progress")
		if saw_portal and first.actor.portal_progress < 0:
			emerged = first.actor.position.distance_to(far) < 0.03 and first.actor.visual.scale == Vector3.ONE
			break
	_check(saw_portal and emerged, "emerge once on far side")
	_check(not normal.camera.is_seam_locked(), "no bridge lock")
	_check(battle.enemies[-1].branch == 0, "later spawns take new route")
	if id == 101:
		_check(not first.committed, "rejoined path clears split mark")
	normal.camera.snap_to_quadrant(0)


func _rails() -> void:
	root.size = Vector2i(1280, 1280)
	_click(normal.camera.project_world_to_screen(battle.positions[3]))
	_check(normal.selected == 3 and battle.phase == Trial.Phase.PLAN, "square window pad clear of glide action")
	root.size = Vector2i(1280, 720)
	var site: int = battle.stage.pads.size()
	_click(normal.board.marker_positions()[site])
	_key(KEY_ENTER)
	_key(KEY_G)
	battle._physics_process(0.42)
	_check(battle.slide[0] == 0.5 and not battle.high_ground(site), "mid-slide")
	_key(KEY_G)
	battle._physics_process(0.42)
	_check(battle.positions[site].is_equal_approx(battle.stage.rails[0][0]), "reverse slide")
	for i: int in range(2):
		_click(normal.rig.slide_marker(normal.board, battle, i))
		battle._physics_process(0.9)
		normal._process(0.0)
		_check(battle.high_ground(site + i), "rail click reaches top")
	_check(is_equal_approx(battle.gun_at(site).radius, 3.96) and battle.gun_at(site).damage == 29, "elevation calibrates gun")
	_check(normal.towers[site].global_position.is_equal_approx(battle.positions[site]), "tower travels with platform")
	for q: int in range(4):
		normal.camera.snap_to_quadrant(q)
		var labels: PackedVector2Array = normal.board.marker_positions()
		for i: int in range(labels.size()):
			_click(labels[i])
			_check(normal.selected == i, "raised platform label Q%d #%d" % [q, i + 1])
	normal.camera.snap_to_quadrant(0)


func _clear_island(id: int) -> void:
	var orders: Array = ORDER[id].duplicate()
	var total: int = 0
	var escaped: int = 0
	for wave: int in range(battle.stage.waves.size()):
		seed(id * 1000 + wave)
		while not orders.is_empty():
			var item: String = orders[0]
			if item == "P":
				_key(KEY_F)
				_click(normal.camera.project_world_to_screen(battle.fields[battle.farm_count()]))
			else:
				var n: int = item.substr(1).to_int()
				if n > 11:
					_click(normal.board.marker_positions()[n - 1])
				else:
					_key(KEY_MINUS if n == 11 else (KEY_0 if n == 10 else KEY_1 + n - 1))
			var old: int = battle.gold
			_key(KEY_M if item[0] == "M" else (KEY_I if item[0] == "I" else KEY_ENTER))
			if old == battle.gold:
				break
			orders.pop_front()
		if id in [102, 110] and wave < 2:
			_click(normal.board.marker_positions()[battle.stage.pads.size() + wave])
			_key(KEY_G)
		_key(KEY_SPACE)
		_check(battle.phase == Trial.Phase.DEFEND, "wave begins")
		for step: int in range(3000):
			if battle.phase != Trial.Phase.DEFEND:
				break
			if id in [101, 103] and step == 154:
				_key(KEY_R)
			if id == 108 and step == 215:
				_key(KEY_E if wave % 2 == 0 else KEY_Q)
			elif not battle.stage.gaps.is_empty() and step == (215 if id in [106, 109] else 172):
				_key(KEY_E)
			if battle.stage.armory == 4 and battle.zap_left == 0 and battle.enemies.size() >= 3:
				_key(KEY_Z)
				_click(normal.camera.project_world_to_screen(battle.enemies[1].aim_point()))
			battle._physics_process(DT)
		nights += 1
		total += battle.kills + battle.leaks
		escaped += battle.leaks
		_check(battle.kills + battle.leaks == battle.total, "count once per spawn")
		_check(battle.enemies.is_empty() and battle.arrows.is_empty() and battle.shells.is_empty(), "clean field")
		await process_frame
		if battle.phase == Trial.Phase.REPORT:
			break
		_check(battle.offers.size() == 3 and normal.ui.choices.visible, "dawn")
		for gift: StringName in battle.offers:
			_check(battle.allows_boon(gift) and gift not in battle.boons, "available blessing")
		var choice := 0
		for preferred: StringName in [&"pierce", &"frost", &"falcon", &"compass", &"anchor", &"thunder", &"shield"]:
			if preferred in battle.offers:
				choice = battle.offers.find(preferred)
				break
		normal.ui.choices._process(0.31)
		_key(KEY_1 + choice)
	print("%d nights=%d total=%d leaks=%d hp=%d/%d stars=%d gold=%d" %
			[id, battle.night, total, escaped, battle.core, battle.max_core, battle.stars, battle.gold])
	_check(total == TOTALS[id] and battle.stars > 0, "finished %d" % id)
	_check(game.progress.best.get(id, 0) == battle.stars, "stars recorded")
