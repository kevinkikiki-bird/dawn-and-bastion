extends SceneTree
## Exhaust ordered camera turns using the actual campaign scenes, bridge
## anchors and navigation clock. Then replay every mixed wave from that island.
## godot --headless --path godot -s res://tests/rotation_stress.gd
## No save access. All battle clocks are stepped explicitly at 60 Hz.
const Board = preload("res://scripts/defense/campaign_sandbox.gd")
const Battle = preload("res://scripts/defense/campaign_trial.gd")
const Stage = Battle.Stage
const Nav = preload("res://scripts/navigation/navigation_controller.gd")
const Unit = preload("res://scripts/navigation/route_unit.gd")
const Training = preload("res://scripts/defense/defense_sandbox.gd")
const Practice = preload("res://scenes/main/defense_sandbox.tscn")
const Workshop = preload("res://scenes/main/illusion_bridge_sandbox.tscn")
const DT := 1.0 / 60.0
const EPS := 0.00001
const ISLANDS := [104, 105, 106, 107, 108, 109, 202, Stage.BREAKWATER, Stage.RAINBOW]

# Independently measure the authored lane. The optical gap has one unit
# of traversal time split over the adjoining two visible half-tiles.
class Lane:
	var path: PackedInt64Array
	var points: Array[Vector3] = []
	var ends: Array[float] = [0.0]
	var bridge: bool
	var air: bool
	var total: float = 0.0

	func _init(nav: Nav, stage: Stage, q: int, flying: bool) -> void:
		air = flying
		path = nav.get_route(int(air))
		var index := stage.views.find(q)
		bridge = not air and index >= 0
		if air:
			points.assign([stage.lanes[0][0], stage.lanes[0][-1]])
		else:
			points.assign(stage.lanes[index])
		for i: int in range(1, points.size()):
			var delta := points[i] - points[i - 1]
			if not bridge or i != 4:
				total += Vector2(delta.x, delta.z).length()
				if bridge and i in [3, 5]:
					total += 0.5
			ends.append(total)

	func targets(step: float) -> Dictionary:
		var fork := roundi(ends[1] / step)
		var times := {"before": fork - 1, "fork": fork, "after": fork + 1,
				"tail": floori((total - 0.3) / step)}
		if bridge:
			times["approach"] = roundi((ends[2] + 0.25) / step)
			times["lip"] = roundi(ends[3] / step) - 1
			times["split"] = roundi(ends[3] / step)
			times["reopen"] = times.approach
			times["landed"] = roundi(ends[3] / step) + 1
			times["upper"] = roundi(ends[5] / step) + 1
		else:
			times["stairs"] = roundi(total * 0.55 / step)
		return times

	func point(nav: Nav, distance: float, portal: bool) -> Vector3:
		if air:
			return points[0].lerp(points[1], clampf(distance / total, 0, 1))
		var i := 1
		while i < points.size() - 1 and distance >= ends[i]:
			i += 1
		var f := clampf((distance - ends[i - 1]) / (ends[i] - ends[i - 1]), 0, 1)
		if portal and bridge and i == 5:
			if f < 0.5:
				return points[3]
			f = (f - 0.5) * 2.0
		return nav.walk_point(points[i - 1], points[i], f)


class Probe:
	var id: int
	var body: Unit
	var lane: Lane
	var distance: float = 0.0
	var speed: float
	var portal: bool = false
	var hidden: bool = false
	var done: bool = false


var board: Board
var nav: Nav
var cam: OrthoOrbitCamera
var routes: Array[Lane] = []
var flight: Lane
var active: Array[Probe] = []
var arrivals: Dictionary = {}
var label := ""
var failures := 0
var cases := 0
var pairs := 0
var delivered := 0
var transfers := 0
var reversals := 0
var frames := 0
var reopens := 0
var waves := 0
var releases := 0
var natural_leaks := 0
var previews := 0
var relay_previews := 0
var canceled := 0
var defeats := 0
var mix_transfers := 0
var fixed_turns := 0
var relays := 0
var training_turns := 0
var locks := 0
var alignments := 0
var max_gap_px := 0.0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, detail: String) -> void:
	if not ok:
		if failures < 20:
			printerr("FAIL ", label, " ", detail)
		failures += 1


func _run() -> void:
	root.size = Vector2i(1280, 720)
	for id: int in ISLANDS:
		await _open(id)
		if failures > 0:
			quit(1)
			return
		_map()
		if failures > 0 or routes.size() != 4:
			quit(1)
			return
		var before := cases
		var before_waves := waves
		for q: int in range(4):
			for target: int in range(4):
				if q == target:
					continue
				pairs += 1
				var times := routes[q].targets(nav.speed * DT)
				for moment: String in times:
					label = "%d Q%d->Q%d %s" % [id, q, target, moment]
					_test(q, target, times[moment], moment == "reopen")
				await process_frame
		_check(cases > before, "empty turn matrix")
		_mix()
		if id == Stage.RELAY:
			var before_previews := previews
			_relay()
			relay_previews += previews - before_previews
		_check(waves > before_waves, "no mixed wave")
		if id == 108:
			_check(waves - before_waves == 4, "moon island includes a mixed first wave")
		print("Island ", id, " cases=", cases - before, " waves=", waves - before_waves, " failures=", failures)
		await _close()
	for id: int in Stage.Data.LEVELS:
		if id not in ISLANDS:
			await _open(id)
			if failures > 0:
				quit(1)
				return
			_fixed_turns()
			await _close()
	await _training()
	await _engineering()
	label = "coverage"
	_check(fixed_turns == 12 * (Stage.Data.LEVELS.size() - ISLANDS.size()), "missing fixed roads")
	_check(relays == 11 and training_turns == 12 and locks == 2, "missing controls")
	_check(pairs == ISLANDS.size() * 12 and cases == 885 and delivered == cases * 4, "incomplete matrix")
	_check(transfers > 0 and reversals == transfers and reopens == 69, "missing second turns")
	_check(waves == 24 and previews > relay_previews and mix_transfers > 0 and natural_leaks > 0,
			"missing mixed-wave coverage")
	_check(natural_leaks + canceled == releases, "wave traveler accounting")
	print("Rotation: pairs=", pairs, " cases=", cases, " arrivals=", delivered,
			" transfers=", transfers, " reversals=", reversals, " reopens=", reopens, " ticks=", frames)
	print("Mixed: waves=", waves, " spawned=", releases, " leaked=", natural_leaks,
			" cleared_on_loss=", canceled, " losses=", defeats, " portals=", mix_transfers,
			" previews=", previews - relay_previews)
	print("Alignment: checks=", alignments, " max_gap_px=%.6f" % max_gap_px)
	print("Controls: fixed=", fixed_turns, " relay_lights=", relays, " relay_previews=", relay_previews,
			" training=", training_turns, " engineering=", locks, " failures=", failures)
	quit(int(failures != 0))


func _open(id: int) -> void:
	label = str(id)
	active.clear()
	arrivals.clear()
	board = Board.new(id)
	board.progress.preview = true
	root.add_child(board)
	board.battle.set_physics_process(false)
	nav = board.nav
	cam = board.camera
	cam.snap_duration_sec = 0.0
	await process_frame
	await process_frame
	_check(nav.get_route().size() >= 2, "scene did not create a usable starting route")
	_check(not nav.is_physics_processing() and not board.battle.is_physics_processing(), "two movement clocks")
	nav.unit_reached_core.connect(_arrived)


func _close() -> void:
	await process_frame
	_check(nav.get_child_count() == 0, "stranded or unreclaimed actors")
	board.queue_free()
	await process_frame


func _arrived(id: int) -> void:
	arrivals[id] = arrivals.get(id, 0) + 1
	_check(arrivals[id] == 1 and nav.get_unit(id) == null, "duplicate or premature arrival")


func _map() -> void:
	routes.clear()
	var stage := board.battle.stage
	_check(cam.get_committed_quadrant() == 0, "wrong starting view")
	_check((0 in stage.views) == (stage.number not in [108, Stage.RAINBOW]), "wrong initial stairs/bridge")
	_check(board.battle.pause_on_turn and not board.rig.pairs.is_empty(), "missing optical controls")
	flight = Lane.new(nav, board.battle.stage, 0, true)
	_check(flight.path.size() == 2 and is_equal_approx(nav.get_route_cost(1), flight.total), "flight edge")
	for q: int in range(4):
		cam.snap_to_quadrant(q)
		var lane := Lane.new(nav, board.battle.stage, q, false)
		routes.append(lane)
		_check(lane.path.size() == lane.points.size(), "wrong node count Q%d" % q)
		_check(is_equal_approx(nav.get_route_cost(), lane.total), "wrong length Q%d" % q)
		var points: Dictionary = board.get_static_graph_definition().nodes
		for i: int in range(lane.path.size()):
			_check(points[lane.path[i]] == lane.points[i], "wrong vertex Q%d #%d" % [q, i])
		_check(lane.path[1] == nav.split_fork, "wrong fork")
		_view(q)
		for zoom: float in [cam.min_ortho_size, cam.max_ortho_size]:
			var original := cam.get_ortho_size()
			var version := nav.get_path_version()
			cam.set_ortho_size(zoom)
			_view(q)
			cam.set_ortho_size(original)
			_check(nav.get_path_version() == version, "zoom revised path")
	if board.battle.stage.number in [Stage.RING, Stage.RELAY]:
		_check(routes[1].path[2] == routes[2].path[2] and routes[1].path[3] != routes[2].path[3],
				"north bridges must share an approach but not a lip")


# Verify the selected walking overlay, bridge visuals and actual Camera3D
# projection separately from traversal. A gap must never be drawn as a road.
func _view(q: int) -> void:
	var lane := routes[q]
	var sections := board.board.sections
	var index := 0
	for i: int in range(1, lane.points.size()):
		if lane.bridge and i == 4:
			continue
		if index >= sections.size():
			_check(false, "truncated walk overlay")
			return
		var section: Dictionary = sections[index]
		_check(section.a == lane.points[i - 1] and section.b == lane.points[i], "walk overlay takes wrong path")
		_check(absf(section.cost - (lane.ends[i] - lane.ends[i - 1])) < EPS, "walk overlay cost")
		_check(absf(section.prefix - (lane.ends[i - 1] - lane.total)) < EPS, "walk overlay progress")
		index += 1
	_check(index == sections.size(), "walk overlay includes air or gap")
	for i: int in range(board.rig.pairs.size()):
		var pair: BridgeAnchorPair = board.rig.pairs[i]
		var connected := board.battle.stage.views[i] == q
		_check(pair.is_bridge_visual_active() == connected, "wrong active bridge")
		_check(pair.get_active_path_version() == nav.get_path_version(), "stale visual")
		if connected:
			var lower := pair.get_anchor_a_global_pos()
			var upper := pair.get_anchor_b_global_pos()
			_check(lower == lane.points[3] and upper == lane.points[4], "anchor mismatch")
			var pixel := cam.project_world_to_screen(lower)
			var gap := pixel.distance_to(cam.project_world_to_screen(upper))
			_check(gap < 0.15 and pixel.is_finite() and not pixel.is_zero_approx(), "bridge lips not aligned")
			max_gap_px = maxf(max_gap_px, gap)
			alignments += 1


func _spawn(lane: Lane) -> Probe:
	var p := Probe.new()
	p.lane = lane
	p.id = nav.spawn_unit(int(lane.air))
	p.body = nav.get_unit(p.id)
	_check(p.body != null and p.body.route == lane.path, "new arrival took wrong route")
	p.body.airborne = lane.air
	p.speed = Battle.STATS[&"bat"].speed if lane.air else nav.speed
	p.body.speed_factor = p.speed / nav.speed
	# Exercise visual offset and sink restoration without generating enemies.
	p.body.visual = Node3D.new()
	p.body.add_child(p.body.visual)
	active.append(p)
	return p


func _turn(target: int, animated: bool = false) -> void:
	var old := nav.get_route()
	var version := nav.get_path_version()
	var positions: Array[Vector3] = []
	var progress: Array[float] = []
	for p: Probe in active:
		positions.append(p.body.global_position)
		progress.append(p.body.portal_progress)
	if animated:
		_animate(target)
	else:
		cam.snap_to_quadrant(target)
	var lane := routes[target]
	_check(cam.get_committed_quadrant() == target and not cam.is_seam_locked(), "turn rejected")
	_check(nav.get_route() == lane.path and nav.get_route(1) == flight.path, "new routes")
	_check(nav.get_path_version() == version + int(old != lane.path), "wrong path revision")
	_view(target)
	var stale := nav.on_view_snapped(target, cam.get_current_revision(), cam, board.get_bridge_pairs())
	_check(not stale.accepted and stale.reason == "stale_revision", "duplicate snap accepted")
	for i: int in range(active.size()):
		var p := active[i]
		if p.done:
			continue
		var body := p.body
		_check(body.global_position == positions[i] and body.portal_progress == progress[i], "snap moved or reset traveler")
		if not p.lane.air and p.distance <= p.lane.ends[1] + EPS:
			p.lane = lane
		if p.lane.bridge:
			var edge := p.distance - p.lane.ends[3]
			# At the floating-point boundary the actor can still be on the
			# first lip or already standing on the far tile.
			var near := edge < -EPS or (absf(edge) <= EPS and body.global_position.distance_to(p.lane.points[3]) < EPS)
			if near and body.portal_progress < 0:
				p.portal = p.lane.path != lane.path
		var tail := p.lane.path.slice(p.lane.path.size() - body.route.size())
		_check(body.route == tail, "actor rerouted past its junction")
		_check(absf(nav.remaining_cost(p.id) - (p.lane.total - p.distance)) < EPS, "remaining cost changed")
		var common := p.lane.air or lane.path.slice(maxi(0, lane.path.size() - tail.size())) == tail
		_check(nav.on_old_branch(body) == (not common), "old-route marker inconsistent")
		if p.portal and (p.distance < p.lane.ends[5] - EPS or body.portal_progress >= 0):
			_check(body.needs_portal and body.portal_entry == p.lane.points[3] and body.portal_exit == p.lane.points[4],
					"transfer does not reference original lips")
		elif not p.portal:
			_check(not body.needs_portal, "unneeded portal")
		_visual(p)


func _test(q: int, target: int, tick: int, reopen: bool) -> void:
	active.clear()
	arrivals.clear()
	_turn(q)
	var front := _spawn(routes[q])
	for step: int in range(tick):
		if step == tick - 5:
			_spawn(routes[q])
			_spawn(flight)
		_step()
	_turn(target)
	_spawn(routes[target])
	if reopen:
		_check(front.body.needs_portal, "closed span did not queue transfer")
		_step()
		_turn(q)
		_check(not front.body.needs_portal, "reopened span still demands transfer")
		reopens += 1
	var reversed := reopen
	var jumped := false
	for step: int in range(1800):
		if arrivals.size() >= active.size():
			break
		if not front.done and front.body.inside_portal() and not jumped:
			_turn(q)
			_turn(target)
			jumped = true
			reversals += 1
		if not reversed and step == 8 and not front.portal:
			_turn(q)
			_turn(target)
			reversed = true
		_step()
	for p: Probe in active:
		_check(p.done and arrivals.get(p.id, 0) == 1, "never reached core")
		_check(not p.portal or p.hidden, "closed bridge skipped its transfer")
	if reopen:
		_check(not front.hidden, "reopened crossing still sank")
	_check(arrivals.size() == 4, "unexpected arrival count")
	cases += 1


func _step() -> void:
	nav.advance_units(DT)
	frames += 1
	_watch(false)


func _watch(natural: bool) -> void:
	for p: Probe in active:
		if p.done:
			continue
		p.distance += p.speed * DT
		var body := p.body
		var lane := p.lane
		if arrivals.has(p.id):
			_check(absf(p.distance - lane.total) <= p.speed * DT + EPS, "wrong arrival time")
			_check(body.global_position.is_equal_approx(lane.points[-1]), "missed core")
			_check(not body.crossing and not body.needs_portal and body.visual.scale == Vector3.ONE,
					"stale transfer at core")
			p.done = true
			if natural:
				natural_leaks += 1
			else:
				delivered += 1
			continue
		# An undefended lethal leak legitimately despawns the remainder.
		if natural and board.battle.core == 0:
			_check(nav.get_unit(p.id) == null, "actor left after defeat")
			canceled += 1
			p.done = true
			continue
		if p.distance > lane.total + EPS:
			_check(false, "travel exceeded authored cost")
			p.done = true
			continue
		var actual := body.global_position
		var expected := lane.point(nav, p.distance, p.portal)
		var delta := actual.distance_to(expected)
		# A step can end exactly on either side of a zero-width seam.
		if delta > 0.001 and lane.bridge and absf(p.distance - lane.ends[3] - (0.5 if p.portal else 0.0)) < EPS:
			delta = minf(actual.distance_to(lane.points[3]), actual.distance_to(lane.points[4]))
		if delta > 0.001 or not actual.is_finite():
			_check(false, "actor %d at %.5f expected %s got %s" % [p.id, p.distance, expected, actual])
		if absf(nav.remaining_cost(p.id) - (lane.total - p.distance)) > EPS:
			_check(false, "route distance drift")
		if body.inside_portal() and not p.hidden:
			_check(p.portal and not lane.air, "unexpected portal")
			p.hidden = true
			if natural:
				mix_transfers += 1
			else:
				transfers += 1
		_check(actual.y > board.water_level, "submerged logical actor")
		_visual(p)


func _visual(p: Probe) -> void:
	var body := p.body
	if body.portal_progress >= 0.0:
		_check(p.portal and body.visual.scale.y > 0.0 and body.visual.scale.y <= 1.0, "invalid portal")
		return
	var offset := Vector3.ZERO
	if body.crossing and not p.portal and body.global_position.y == p.lane.points[3].y:
		offset = p.lane.points[4] - p.lane.points[3]
		var logical := cam.project_world_to_screen(body.global_position)
		var rendered := cam.project_world_to_screen(body.visual.global_position)
		_check(logical.distance_to(rendered) < 0.15, "approach visual detached from logical actor")
	_check(body.visual.position.is_equal_approx(offset) and body.visual.scale == Vector3.ONE, "visual off path")


# A partial real camera tween, interrupted by another request. All camera
# previews must leave the active graph and the simulation clock untouched.
func _animate(target: int) -> void:
	var t := board.battle
	var version := nav.get_path_version()
	var elapsed := t._elapsed
	var signal_time := t.signal_time
	var lit := t.signals_lit
	var spawned := t.spawned
	var leaked := t.leaks
	var q := cam.get_committed_quadrant()
	cam.snap_duration_sec = 0.15
	cam.step_quadrant(1)
	for i: int in range(3):
		cam._snap_tween.custom_step(DT)
		t._physics_process(DT)
	_check(cam.is_transitioning() and cam.get_committed_quadrant() == q, "preview committed early")
	_check(nav.get_path_version() == version, "preview changed graph")
	_check(t._elapsed == elapsed and t.spawned == spawned and leaked == t.leaks, "preview advanced battle")
	_check(t.signal_time == signal_time and t.signals_lit == lit, "preview advanced relay")
	for pair: BridgeAnchorPair in board.rig.pairs:
		_check(not pair.is_bridge_visual_active(), "bridge remained aligned in preview")
	cam.snap_to_quadrant(target)
	if cam.is_transitioning():
		cam._snap_tween.custom_step(0.2)
	cam.snap_duration_sec = 0.0
	_check(not cam.is_transitioning(), "interrupted tween never settled")
	previews += 1


func _watch_spawn(enemy: Battle.Enemy) -> void:
	var p := Probe.new()
	p.lane = flight if enemy.flying else routes[cam.get_committed_quadrant()]
	p.speed = Battle.STATS[enemy.kind].speed
	p.distance = -p.speed * DT # spawning comes after movement in DefenseTrial
	p.id = enemy.id
	p.body = enemy.actor
	_check(p.body.route == p.lane.path and p.body.airborne == p.lane.air, "wave spawned onto wrong route")
	active.append(p)
	releases += 1


func _mix() -> void:
	var t := board.battle
	t.enemy_spawned.connect(_watch_spawn)
	for n: int in range(1, t.stage.waves.size() + 1):
		var air := false
		var ground := false
		for group: Array in t.stage.wave_at(n):
			if Battle.STATS[group[0]].get("air", false):
				air = true
			else:
				ground = true
		if not air or not ground:
			continue
		label = "%d wave %d" % [t.stage.number, n]
		t.reset()
		active.clear()
		arrivals.clear()
		_turn(0)
		t.night = n
		_check(t.start(), "could not launch wave")
		var mixed := false
		var turns := 0
		for tick: int in range(3600):
			if t.phase != Battle.Phase.DEFEND:
				break
			if tick % 37 == 16:
				var flying := 0
				for e: Battle.Enemy in t.enemies:
					flying += int(e.flying)
				mixed = mixed or (flying > 0 and flying < t.enemies.size())
				var q := cam.get_committed_quadrant()
				var delta: int = [1, 2, 0, -1, 1][turns % 5]
				_turn(posmod(q + delta, 4), true)
				turns += 1
			t._physics_process(DT)
			_watch(true)
		_check(mixed and turns > 0, "no mixed traffic at turn")
		_check(t.phase != Battle.Phase.DEFEND and t.enemies.is_empty(), "wave did not resolve")
		_check(t.kills == 0 and t.spawned == active.size() and t.leaks == arrivals.size(), "leak accounting")
		_check(t.leaks == t.total or t.core == 0, "unexplained missing leaks")
		defeats += int(t.core == 0)
		waves += 1
	t.enemy_spawned.disconnect(_watch_spawn)
	t.reset()


# A camera preview must not spend *or reset* a partially charged beacon.
# A committed wrong quadrant resets only that beacon, not earlier lights.
func _relay() -> void:
	var t := board.battle
	active.clear()
	for n: int in range(1, t.stage.waves.size() + 1):
		label = "202 relay %d" % n
		t.reset()
		arrivals.clear()
		t.night = n
		var order := t.beacon_order()
		_turn(order[0])
		_check(t.start(), "relay could not start")
		for index: int in range(order.size()):
			var q: int = order[index]
			_turn(q)
			if index == 1:
				for i: int in range(12):
					t._physics_process(DT)
				_check(t.signal_time > 0, "partial charge missing")
				_turn((q + 1) % 4, true)
				_check(t.signal_time == 0 and t.signals_lit == index, "wrong reset on wrong view")
				_turn(q)
			var required := roundi(Battle.SIGNAL_SECONDS / DT)
			for i: int in range(required - 1):
				t._physics_process(DT)
			_check(t.signals_lit == index and t.next_beacon() == q, "early beacon")
			_turn(q, true)
			t._physics_process(DT)
			_check(t.signals_lit == index + 1 and t.signal_time == 0, "missing or duplicated light")
			relays += 1
		_check(t.next_beacon() == -1, "relay incomplete")
	t.reset()


func _fixed_turns() -> void:
	var t := board.battle
	var version := nav.get_path_version()
	var graph := nav.get_route()
	var hold_beam := t.stage.number in Stage.LIGHT_ISLES
	_check(nav.split_fork < 0 and t.pause_on_turn == hold_beam, "fixed road turn policy")
	_check(t.start(), "fixed stage could not start")
	for i: int in range(36):
		t._physics_process(DT)
	_check(not t.enemies.is_empty(), "no control traveler")
	var lead := t.enemies[0]
	for q: int in range(4):
		for target: int in range(4):
			if q == target:
				continue
			label = "%d fixed Q%d->Q%d" % [t.stage.number, q, target]
			cam.snap_to_quadrant(q)
			var branch := t.branch
			var elapsed := t._elapsed
			var remaining := nav.remaining_cost(lead.id)
			cam.snap_duration_sec = 0.15
			cam.snap_to_quadrant(target)
			cam._snap_tween.custom_step(DT)
			t._physics_process(DT)
			_check(cam.is_transitioning() and is_equal_approx(t._elapsed, elapsed if hold_beam else elapsed + DT), "turn clock")
			if hold_beam:
				_check(nav.remaining_cost(lead.id) == remaining, "travel during prism aim")
			else:
				_check(nav.remaining_cost(lead.id) < remaining, "fixed road traveler stopped")
			var position := lead.actor.global_position
			cam._snap_tween.custom_step(0.2)
			cam.snap_duration_sec = 0.0
			_check(cam.get_committed_quadrant() == target and not cam.is_transitioning(), "view did not commit")
			_check(lead.actor.global_position == position, "view displaced traveler")
			_check(nav.get_path_version() == version and graph == nav.get_route(), "changed fixed road graph")
			var toggle := t.stage.forks > 0 and absi(target - q) % 2 == 1
			_check(t.branch == (1 - branch if toggle else branch), "wrong crank response")
			if hold_beam:
				t._physics_process(DT)
				_check(nav.remaining_cost(lead.id) < remaining and is_equal_approx(t._elapsed, elapsed + DT), "aim did not release travel")
			fixed_turns += 1
	t.reset()


func _training() -> void:
	label = "practice"
	arrivals.clear()
	var game := Practice.instantiate() as Training
	root.add_child(game)
	var trial := game.trial
	trial.set_physics_process(false)
	nav = game.nav
	cam = game.camera
	cam.snap_duration_sec = 0
	nav.unit_reached_core.connect(_arrived)
	await process_frame
	await process_frame
	_check(nav.split_fork == 11 and not nav.is_physics_processing(), "practice controller")
	for q: int in range(4):
		for target: int in range(4):
			if q == target:
				continue
			cam.snap_to_quadrant(q)
			var version := nav.get_path_version()
			cam.snap_to_quadrant(target)
			var change := int(q < 2 or target < 2)
			_check(nav.get_path_version() == version + change, "practice version")
			_check(nav.get_route_cost() == [8.0, 12.0, 16.0, 16.0][target], "practice cost")
			training_turns += 1
	cam.snap_to_quadrant(1)
	game.action()
	for i: int in range(185):
		trial._physics_process(DT)
	var front := trial.enemies[0].actor
	var rear := trial.enemies[1].actor
	var old := front.route
	_check(front.crossing and not cam.is_seam_locked(), "practice locked crossing")
	cam.step_quadrant(1)
	_check(front.needs_portal and front.route == old and 31 in rear.route, "practice split")
	for i: int in range(1200):
		if trial.phase != Battle.Phase.DEFEND:
			break
		trial._physics_process(DT)
	_check(trial.phase == Battle.Phase.REPORT and trial.leaks == 6 and arrivals.size() == 6, "practice arrivals")
	_check(trial.core_hp() == 40 and trial.enemies.is_empty(), "practice settlement")
	await process_frame
	_check(nav.get_child_count() == 0, "practice leftovers")
	game.queue_free()
	await process_frame


func _engineering() -> void:
	label = "engineering"
	var scene := Workshop.instantiate() as IllusionBridgeSandbox
	root.add_child(scene)
	nav = scene.get_navigation_controller() as Nav
	nav.set_physics_process(false)
	nav.unit_reached_core.connect(_arrived)
	cam = scene.get_orbit_camera()
	cam.snap_duration_sec = 0
	await process_frame
	await process_frame
	_check(nav.split_fork < 0, "engineering scene opted into split")
	for q: int in [0, 1]:
		arrivals.clear()
		cam.snap_to_quadrant(q)
		var version := nav.get_path_version()
		var id := scene.request_spawn_unit()
		var actor := nav.get_unit(id)
		for i: int in range(300):
			if actor.crossing:
				break
			nav.advance_units(DT)
		_check(actor.crossing and cam.is_seam_locked(), "engineering seam failed to lock")
		cam.step_quadrant(1)
		_check(cam.get_committed_quadrant() == q and nav.get_path_version() == version, "engineering lock bypassed")
		for i: int in range(600):
			if arrivals.has(id):
				break
			nav.advance_units(DT)
		_check(not cam.is_seam_locked() and arrivals.get(id, 0) == 1, "engineering did not unlock")
		cam.step_quadrant(1)
		_check(cam.get_committed_quadrant() == q + 1, "engineering turn blocked after arrival")
		locks += 1
	await process_frame
	_check(nav.get_child_count() == 0, "engineering leftovers")
	scene.queue_free()
	await process_frame
