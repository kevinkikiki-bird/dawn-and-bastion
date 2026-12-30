extends "res://tests/modes.gd"
## Exercise the real sea chart (including both SubViewport layers), not _choose().
## Headless checks five landscape sizes. On a GPU, pass --resolution to select a real window.
const Stage = Campaign.Stage
const Chart = Modes.Voyage


func _chart() -> Chart:
	var island := game.active as Normal
	return island.ui.voyage if island != null else game._practice_map as Chart


func _point(pos: Vector2, touch: bool, hold: bool = false) -> void:
	if touch:
		# push_input skips Godot's built-in mouse emulation. Send physical
		# window coordinates through Input, including the stretch transform.
		for down: bool in [true, false]:
			var event := InputEventScreenTouch.new()
			event.window_id = root.get_window_id()
			event.position = root.get_final_transform() * pos
			event.pressed = down
			# The desktop pointer can move between touch packets. Report the
			# finger's final position before lifting it, as in the swipe tests.
			if not down:
				var drag := InputEventScreenDrag.new()
				drag.window_id = event.window_id
				drag.position = event.position
				Input.parse_input_event(drag)
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			await process_frame
			if down and hold:
				await create_timer(Chart.INSPECT_SECONDS + 0.12).timeout
	else:
		_click(pos)
	await process_frame


func _layout(chart: Chart) -> void:
	var rect := chart.get_global_rect()
	var buttons: Array[Control] = [chart._back, chart._regular, chart._lens, chart._sail, game._sound]
	if chart._track.visible:
		buttons.append(chart._track)
	for button: Button in chart._groups + chart._buttons + game._tabs:
		if button.visible and (not button in chart._buttons or chart._in_frame(chart._buttons.find(button))):
			buttons.append(button)
	for i: int in range(buttons.size()):
		var bounds := buttons[i].get_global_rect()
		_check(rect.encloses(bounds), "%s on screen" % buttons[i].name)
		var pixels := root.get_final_transform() * bounds
		_check(minf(pixels.size.x, pixels.size.y) >= 44, "%s landscape finger target" % buttons[i].name)
		for j: int in range(i):
			_check(not bounds.intersects(buttons[j].get_global_rect()), "distinct %s/%s" % [buttons[i].name, buttons[j].name])
	for i: int in range(chart._buttons.size()):
		if chart._in_frame(i):
			_check(chart._buttons[i].visible, "all islands in view are rendered")
		if i >= chart._ids.size():
			_check(not chart._buttons[i].visible, "no empty hit target")
	for id: int in chart._ids:
		var font := chart.get_theme_default_font()
		var width := font.get_string_size(chart._mission(id), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(18 * chart._zoom)).x
		_check(width <= Chart.TILE_SIZE.x * chart._zoom - 8, "unclipped rules %d" % id)
		var summary := font.get_string_size(chart._summary(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
		var left := (rect.size.x - summary.x * chart._top_zoom) * 0.5
		_check(left > chart._track.get_global_rect().end.x and rect.size.x - left < chart._sail.get_global_rect().position.x, "touch description fits %d" % id)


func _scrub_to(chart: Chart, ratio: float, touch: bool) -> void:
	var bounds := chart._track.get_global_rect()
	await _point(bounds.get_center() + Vector2.RIGHT * (ratio - 0.5) * bounds.size.x * 0.8, touch)


func _visit(ids: Array[int], touch: bool) -> void:
	for i: int in range(ids.size()):
		var id: int = ids[i]
		var chart := _chart()
		var island := game.active as Normal
		var entry := game._practice_link if island == null else island.ui._stages
		await _point(entry.get_global_rect().get_center(), touch)
		_check(chart.visible and not game.active.trial.can_process(), "paused chart for %d by %s" % [id, "touch" if touch else "mouse"])
		_check(chart._touch_guide == touch, "input help on first open %d touch=%s" % [id, touch])
		_check(chart._current in chart._ids, "reopen on current island %d" % chart._current)
		if not chart.visible:
			return
		if chart._route() != ids:
			var group := chart._groups[Chart.GROUPS.find(ids)]
			await _point(group.get_global_rect().get_center(), touch)
		var page := floori(float(i) / Chart.PAGE_SIZE)
		if chart._track.visible and chart._pan.fraction != float(page):
			await _scrub_to(chart, float(page), touch)
		_check(chart._ids == ids and chart._in_frame(i), "continuous course includes %d" % id)
		_check(chart._track.visible == (ids.size() > Chart.PAGE_SIZE), "track visible where needed")
		_check(chart._regular.visible and chart._groups.all(func(tab: Button) -> bool: return tab.visible), "all four groups available")
		_check(game.active.get_viewport().disable_3d and chart._portraits.keys() == chart._ids, "visible chart only loads its own islands %d" % id)
		if i % Chart.PAGE_SIZE == 0:
			_layout(chart)
			if not touch and DisplayServer.get_name() != "headless":
				_key(KEY_M)
				_check(chart._routes and chart._portraits.is_empty(), "schematic page releases landscapes")
				await process_frame
				await RenderingServer.frame_post_draw
				_rendered_sites(chart)
				_key(KEY_M)
		var tile := chart._buttons[i]
		# Touch the title and click the map through both stretch transforms.
		var point := tile.get_global_transform() * Vector2(tile.size.x * 0.5, 216 if touch else 114)
		await _point(point, touch)
		var arrived: bool = game.active == game._islands.get(id) and not _chart().visible
		_check(arrived and game.active.trial.can_process(), "%s -> %d" % ["touch" if touch else "mouse", id])
		_check(not game.active.get_viewport().disable_3d and chart._portraits.is_empty(), "release chart and restore 3D at %d" % id)
		if not arrived:
			return
		if not touch:
			_compare_bridges(chart, id)


func _rendered_sites(chart: Chart) -> void:
	# The model can be correct while a landmark obscures a site. Sample the
	# actual transparent sheet before the animated glints pass over it.
	var sheet := chart._sheet.get_texture().get_image()
	if sheet == null or sheet.get_size() != chart._sheet.size:
		_check(false, "rendered chart sheet is available")
		return
	for slot: int in range(chart._ids.size()):
		var id: int = chart._ids[slot]
		var chart_map := chart._miniature(id)
		var offset := chart._stamp_rect(slot).position
		for p: Vector2 in chart_map.pads:
			var c := sheet.get_pixelv(Vector2i(offset + p * Chart.STAMP_SCALE))
			_check(minf(c.r, minf(c.g, c.b)) > 0.70, "visible tower site %d at %s" % [id, p])
		for rail: PackedVector2Array in chart_map.rails:
			for end: Vector2 in rail:
				var c := sheet.get_pixelv(Vector2i(offset + end * Chart.STAMP_SCALE))
				_check(c.r < 0.64 and c.g > 0.76 and c.b > 0.75, "visible cyan rail ends %d" % id)
		for gap: PackedVector2Array in chart_map.gaps:
			for lip: Vector2 in gap:
				var c := sheet.get_pixelv(Vector2i(offset + lip * Chart.STAMP_SCALE))
				_check(c.r > 0.90 and c.g > 0.70 and c.b < 0.72, "visible gold lip %d at %s" % [id, lip])
			var opening := false
			for step: int in range(25, 76):
				var p := gap[0].lerp(gap[1], step / 100.0)
				if sheet.get_pixelv(Vector2i(offset + p * Chart.STAMP_SCALE)).a < 0.85:
					opening = true
					break
			_check(opening, "open sky between bridge mouths %d" % id)


func _compare_bridges(chart: Chart, id: int) -> void:
	# Compare the actual drawing lists with the live board, not just two copies
	# of Stage. Never mistake a moving platform for another fixed tower site.
	var practice := id == Stage.PRACTICE
	var stage: Stage = chart._stages.get(id)
	var gaps: Array = chart._practice_gaps if practice else stage.gaps
	var lanes: Array = chart._practice_lanes if practice else stage.lanes
	var pads: Array[Vector3] = Trial.Layout.POSITIONS if practice else stage.pads
	var rails: Array = [] if practice else stage.rails
	var pairs: Array[BridgeAnchorPair] = (game.active as Normal).get_bridge_pairs() if not practice else (game.active.get_node("Island") as IllusionBridgeSandbox).get_bridge_pairs()
	var map := chart._miniature(id)
	var projection := chart._compute_island_projection(id, lanes, pads, not gaps.is_empty(), rails)
	var azimuth := deg_to_rad(Chart.VIEWS[id][0])
	var camera_right := Vector3.RIGHT.rotated(Vector3.UP, azimuth)
	_check(camera_right.dot((projection.right as Vector3).normalized()) > 0.9999, "matching thumbnail heading %d" % id)
	var origin := Chart.MAP_CENTER
	_check(map.projection == projection, "drawing uses fitted projection %d" % id)
	_check(pads == game.active.trial.positions.slice(0, pads.size()), "tower sites on map %d" % id)
	_check(map.pads.size() == pads.size() and map.rails.size() == rails.size(), "separate pads and rails %d" % id)
	for i: int in range(pads.size()):
		_check(map.pads[i] == chart._proj(game.active.trial.positions[i], origin, projection), "drawn tower site %d:%d" % [id, i])
	for i: int in range(rails.size()):
		var track: Array = (game.active as Normal).battle.stage.rails[i]
		_check(game.active.trial.positions[pads.size() + i] in track, "platform starts on rail %d:%d" % [id, i])
		for j: int in range(track.size()):
			_check(map.rails[i][j] == chart._proj(track[j], origin, projection), "drawn rail end %d:%d:%d" % [id, i, j])
	_check(pairs.size() == gaps.size() and map.gaps.size() == pairs.size(), "bridge count %d" % id)
	var breaks := 0
	var roads: Array[PackedVector2Array] = []
	var starts: PackedVector2Array = []
	for road: Array in lanes:
		var start := chart._proj(road[0], origin, projection)
		if start not in starts:
			starts.append(start)
		_check(map.core == chart._proj(road[-1], origin, projection), "core on map %d" % id)
		for i: int in range(1, road.size()):
			var a := chart._proj(road[i - 1], origin, projection)
			var b := chart._proj(road[i], origin, projection)
			var line := PackedVector2Array([a, b])
			if chart._is_gap(road[i - 1], road[i], gaps):
				breaks += 1
				_check(line in map.gaps and line not in map.roads, "no solid bridge over gap %d" % id)
			elif line not in roads and PackedVector2Array([b, a]) not in roads:
				roads.append(line)
				_check(line in map.roads, "road on map %d" % id)
	_check(roads.size() == map.roads.size() and map.entrances == starts, "no extra roads or entrances %d" % id)
	_check(breaks == pairs.size(), "all and only gaps excluded %d" % id)
	if practice:
		var graph := (game.active.get_node("Island") as IllusionBridgeSandbox).get_static_graph_definition()
		_check(roads.size() == graph.static_edges.size(), "all practice edges including stairs")
		for edge: Dictionary in graph.static_edges:
			var a := chart._proj(graph.nodes[edge.from], origin, projection)
			var b := chart._proj(graph.nodes[edge.to], origin, projection)
			_check(PackedVector2Array([a, b]) in map.roads, "matching practice edge")
	else:
		_check(lanes == (game.active as Normal).battle.stage.lanes, "actual lane network %d" % id)
	for pair: BridgeAnchorPair in pairs:
		var a := pair.get_anchor_a_global_pos()
		var b := pair.get_anchor_b_global_pos()
		_check(chart._is_gap(a, b, gaps), "same bridge anchors on %d" % id)
		var p := chart._proj(a, origin, projection)
		var q := chart._proj(b, origin, projection)
		_check(PackedVector2Array([p, q]) in map.gaps, "both actual mouths drawn %d" % id)
		_check(p.distance_to(q) >= 13.0, "%d separate gold rims (%.2f px)" % [id, p.distance_to(q)])


func _upgrade_hints() -> void:
	# Jade starts on the high bridge: elevated towers have extra range and
	# damage, and non-mortars can hit one additional enemy at a time.
	normal = game.active as Normal
	battle = normal.battle
	battle.gold = 1500
	battle.boons.assign([&"pierce", &"frost", &"magma", &"harvest"])
	var ui := normal.ui
	var sites := [0, 1, battle.stage.pads.size(), battle.positions.size()]
	for i: int in range(sites.size()):
		var kind: StringName = [&"arrow", &"mortar", &"frost", &"farm"][i]
		var site: int = sites[i]
		normal.select_site(site)
		_key([KEY_ENTER, KEY_M, KEY_I, KEY_F][i])
		var building := battle.structure(site)
		_check(building != null and building.kind == kind, "build %s" % kind)
		if building == null:
			continue
		for level: int in range(1, 3):
			var money := battle.gold
			var previous := building.gun
			var hint := ui._building_hint(building)
			var sample := battle.preview_building(site, kind, level + 1)
			_check(battle.gold == money and building.level == level and building.gun == previous, "passive preview")
			var width := ui.get_theme_default_font().get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var space := ui._place.position.x - (ui.size.x - ui.TRAY_WIDTH) / 2 - 16
			_check(width <= space, "upgrade hint clear of buttons: %s" % hint)
			_key(KEY_ENTER)
			_check(building.level == level + 1, "Enter upgrades %s" % kind)
			if kind == &"farm":
				_check(str(battle.farm_yield(building, true)) in hint and str(battle.farm_yield(building, false)) in hint, "farm income")
				continue
			var gun := building.gun
			_check(gun.damage == sample.gun.damage and gun.arrows == sample.gun.arrows and is_equal_approx(gun.radius, sample.gun.radius), "preview matches built gun")
			_check(String.num(gun.radius, 2) in hint, "live range in preview")
			if kind != &"frost":
				_check(str(gun.damage) in hint, "boosted damage in preview")
			if kind != &"mortar":
				_check(hint.ends_with(str(gun.arrows)), "extra targets in preview")
		_check("→" not in ui._building_hint(building), "no fourth level")


func _locks() -> void:
	normal = game.active as Normal
	battle = normal.battle
	_key(KEY_L)
	var chart := _chart()
	await process_frame
	_check(chart._recommended_id() == 1, "fresh voyage")
	_key(KEY_D)
	for confirm: Key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_key(confirm)
		_check(chart.visible and chart._focus == 1 and game.active == normal, "cannot confirm locked destination")
	_key(KEY_A)
	for touch: bool in [false, true]:
		await _point(chart._buttons[1].get_global_rect().get_center(), touch)
		_check(chart.visible and game.active == normal, "locked island ignored")
		await _scrub_to(chart, 1.0, touch)
		_check(chart._recommended_id() == -1 and chart._in_frame(4), "far waters visible before unlock")
		await _point(chart._buttons[4].get_global_rect().get_center(), touch)
		_key(KEY_1)
		_check(chart.visible and game.active == normal and chart._buttons[4].disabled, "far lock ignores touch, click and key")
		await _scrub_to(chart, 0.0, touch)
	_key(KEY_2)
	_check(chart.visible, "number shortcut respects lock")
	await _point(chart._back.get_global_rect().get_center(), true)
	_check(not chart.visible and battle.can_process(), "return to campaign")
	game.progress.record(1, 3)
	game.progress.record_endless(17)
	_key(KEY_L)
	_check(chart._recommended_id() == 2 and chart._buttons[2].disabled, "recommended unlocked island")
	_key(KEY_ESCAPE)
	game.progress.preview = true


func _swipe(start: Vector2, finish: Vector2) -> void:
	for phase: int in range(3):
		var event: InputEvent
		if phase == 1:
			var drag := InputEventScreenDrag.new()
			drag.position = root.get_final_transform() * finish
			drag.relative = finish - start
			event = drag
		else:
			var tap := InputEventScreenTouch.new()
			tap.pressed = phase == 0
			tap.position = root.get_final_transform() * (start if tap.pressed else finish)
			event = tap
		event.window_id = root.get_window_id()
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
		if phase == 1:
			_check(_chart()._dragging and _chart()._held == null, "finger owns the chart before release")
			_check(_chart()._pan.fraction > 0 and _chart()._pan.fraction < 1, "motion is visible during a drag")


func _continuous(chart: Chart) -> void:
	var before := chart._buttons[3].get_global_rect().get_center()
	var at := before - Vector2(318, 0)
	_mouse(before, true)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.relative = at - before
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	var after := chart._buttons[3].get_global_rect().get_center()
	_check(after.distance_to(at) < 1.0, "one logical pixel of pointer motion moves the island one pixel")
	_mouse(at, false)
	_check(chart.visible and chart._held == null, "mouse release over moved island cannot travel")
	var moving := chart._pan.fraction
	chart._process(1.0 / 60.0)
	_check(chart._pan.fraction > moving, "a flick coasts after release")
	_key(KEY_M)
	var saved := chart._pan.fraction
	_check(not chart._pan.moving(), "switching to routes brakes inertia")
	_key(KEY_V)
	_key(KEY_UP)
	_check(is_equal_approx(saved, chart._pan.fraction), "returning to a group restores fractional position")
	_key(KEY_M)
	_key(KEY_LEFT)
	var slow := Chart.Pan.new()
	var fast := Chart.Pan.new()
	for pan: Chart.Pan in [slow, fast]:
		pan.jump(0.23)
		pan.velocity = 1.9
	for tick: int in range(30):
		slow.advance(1.0 / 60)
		fast.advance(1.0 / 120)
		fast.advance(1.0 / 120)
	_check(is_equal_approx(slow.fraction, fast.fraction), "scroll distance is stable at 60 and 120 Hz")


func _interrupt_touch(pos: Vector2, cancel: bool) -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.window_id = root.get_window_id()
		event.pressed = down
		event.canceled = cancel and not down
		event.position = root.get_final_transform() * (pos if down else pos - Vector2(110, 0))
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame
		if down and not cancel:
			_key(KEY_V)


func _connections() -> void:
	# Browse the other mode without leaving or replacing a running board.
	var origin := game.active
	_key(KEY_L)
	var chart := _chart()
	var ids := chart._ids.duplicate()
	_check(chart._group_index == -1 and not chart._routes, "start with real landscapes")
	_check(chart._ocean.is_visible_in_tree() and not game._tabs[0].visible, "standalone atlas")
	_check(chart._portraits.size() == chart._ids.size() and chart._sheet.size == Vector2i(2, 2), "load only the current group")
	for id: int in Stage.NORMAL + Stage.EVENTS:
		var art: Texture2D = load(Chart.LANDSCAPE_PATH % id)
		_check(art.get_width() >= 560 and art.get_height() >= 355 and art.resource_path.ends_with("island_%03d.png" % id), "detailed landscape %d" % id)
	_key(KEY_UP)
	_check(chart._ids == Stage.CHALLENGE and origin == game.active, "up wraps to challenges")
	_key(KEY_DOWN)
	_check(chart._ids == ids, "down returns to current chart")
	_key(KEY_5)
	_check(chart.visible and origin == game.active, "near region ignores far aliases")
	var slot := chart._buttons[0].get_global_rect().get_center()
	var second := chart._buttons[1].get_global_rect().get_center()
	var muted := game.music.muted
	var sound_edge := game._sound.get_global_rect().get_center() + Vector2.DOWN * 34
	await _point(sound_edge, true)
	_check(chart.visible and game.music.muted != muted, "music responds inside enlarged touch area")
	await _point(sound_edge, true)
	_check(chart.visible and game.music.muted == muted, "second tap restores music")
	await _point(second, true, true)
	_check(chart._touch_guide and chart.visible and chart._focus == 1 and game.active == origin, "hold to inspect without departing")
	_check(chart._held == null and chart._touch == -1 and not origin.trial.can_process(), "release preview keeps board paused")
	await _interrupt_touch(second, true)
	_check(chart.visible and origin == game.active and chart._ids == ids, "canceled press cannot enter an island")
	await _interrupt_touch(second, false)
	_check(chart.visible and chart._group_index == 0 and chart._page == 0, "swipe cannot affect a new chart group")
	_key(KEY_UP)
	_continuous(chart)
	await _swipe(slot, slot - Vector2(135, 2))
	_check(chart._pan.fraction > 0 and chart._pan.fraction < 0.4 and chart.visible and game.active == origin,
			"short drag moves only part of the chart and never sails")
	await _scrub_to(chart, 0.5, true)
	var mid := chart._pan.fraction
	_check(absf(mid - 0.5) < 0.01 and chart._in_frame(3) and chart._in_frame(4), "four and five share one screen")
	await _swipe(slot, slot + Vector2(135, 2))
	_check(chart._pan.fraction > 0 and chart._pan.fraction < mid and chart.visible and game.active == origin,
			"reverse direction without snapping back or travelling")
	var stopped := chart._pan.fraction
	_key(KEY_M)
	_check(is_equal_approx(chart._pan.fraction, stopped), "route overlay preserves scroll position")
	_check(chart._routes and chart._ids == ids, "route overlay keeps locations")
	await _point(chart._lens.get_global_rect().get_center(), true)
	_check(not chart._routes and chart._ids == ids, "landscapes restored by touch")
	await _point(chart._groups[2].get_global_rect().get_center(), false)
	_check(chart._ids == Stage.CHALLENGE and game.active == origin and not origin.trial.can_process(), "browse challenges in campaign")
	_check(not chart._touch_guide, "real mouse restores keyboard help")
	_key(KEY_D)
	_check(chart._focus == 1, "keyboard inspection")
	await _point(chart._buttons[0].get_global_rect().get_center(), true, true)
	_check(chart._focus == 0 and chart.visible, "inspect budget after keyboard selection")
	await _point(chart._buttons[1].get_global_rect().get_center(), true, true)
	_check(chart._focus == 1 and chart.visible, "inspect relay before departing")
	await _point(chart._sail.get_global_rect().get_center(), true)
	_check(game.current == Modes.Mode.EVENT and game.active == game._islands.get(Stage.RELAY), "depart from photograph")
	_check(game._sound.size == Vector2(48, 48), "music returns to battlefield hit area")
	_key(KEY_SPACE)
	_key(KEY_L)
	var relay := game.active
	chart = _chart()
	_check(not relay.trial.can_process() and chart.resumable.has(Stage.RELAY), "relay checkpoint")
	await _point(chart._regular.get_global_rect().get_center(), true)
	_check(chart._route() == Stage.NORMAL and game.active == relay and chart.visible, "browse story from an event")
	_key(KEY_1)
	_check(game.active == origin and not relay.trial.can_process(), "travel back to same campaign instance")
	await _point(origin.camera.project_world_to_screen(origin.trial.positions[2]), true)
	_check(origin.selected == 2, "the first touch after returning reaches the island")
	_key(KEY_ESCAPE)
	_key(KEY_L)
	chart = _chart()
	_key(KEY_V)
	_key(KEY_V)
	_key(KEY_V)
	_check(chart._ids == Stage.CHALLENGE and chart.resumable.has(Stage.RELAY), "paused formation marked from other mode")
	_key(KEY_2)
	_check(game.active == relay and relay.trial.phase == Trial.Phase.DEFEND and not _chart().visible, "same fight on return")
	_key(KEY_L)
	await _point(_chart()._regular.get_global_rect().get_center(), false)
	_key(KEY_1)
	_check(game.active == origin, "same island after mouse cross-mode return")


func _mixed_input() -> void:
	# Godot 4.3 can emit pressed() when a held button is hidden. The same
	# slot can also acquire a different island before the pointer is lifted.
	var board := game.active
	var chart := _chart()
	var trips: Array[int] = []
	var observer := func(id: int) -> void: trips.append(id)
	chart.travel.connect(observer)
	var keys: Array[Key] = [KEY_RIGHT, KEY_L, KEY_ESCAPE, KEY_TAB]
	if game.current == Modes.Mode.EVENT:
		keys.append(KEY_V)
	for key: Key in keys:
		_key(KEY_L)
		var at := chart._buttons[1].get_global_rect().get_center()
		_mouse(at, true)
		_check(chart._held == chart._buttons[1], "pointer arms a real island")
		_key(key)
		await process_frame
		if key == KEY_TAB:
			_check(game.active != board and chart.visible, "Tab only switches mode during a press")
			_key(KEY_TAB)
		var open := key not in [KEY_L, KEY_ESCAPE]
		_check(game.active == board and chart.visible == open and trips.is_empty(), "no travel before release on %s" % OS.get_keycode_string(key))
		_mouse(at, false)
		await process_frame
		_check(game.active == board and chart.visible == open and trips.is_empty(), "no travel after release on %s" % OS.get_keycode_string(key))
		if key == KEY_V:
			_check(chart._ids == Stage.MECHANICAL, "group changes without selecting new slot")
		if key == KEY_RIGHT:
			_check(chart._page == 1, "page changes without selecting new slot")
		if chart.visible:
			_key(KEY_ESCAPE)
	chart.travel.disconnect(observer)


func _idle() -> void:
	# Open the chart in a live night, leave the mode, and return to precisely
	# the same clock, formation and local save. Only the map itself animates.
	_key(KEY_SPACE)
	_key(KEY_L)
	var chart := _chart()
	var clock := battle._elapsed
	var gold := battle.gold
	var age := chart._age
	var structures := battle.structures.duplicate()
	_check(chart.visible and battle.phase == Trial.Phase.DEFEND, "chart opens in a live night")
	_key(KEY_SPACE)
	_key(KEY_Q)
	_key(KEY_ENTER)
	for _i: int in range(4):
		await physics_frame
	_check(chart._age > age and battle._elapsed == clock and not battle.speedup, "only the chart advances while open")
	_key(KEY_TAB)
	age = chart._age
	for _i: int in range(3):
		await process_frame
	_check(chart._age == age, "hidden chart also stops animating")
	_key(KEY_TAB)
	_check(chart.visible and not battle.can_process() and battle._elapsed == clock, "live night still paused on return")
	_check(battle.gold == gold and battle.structures == structures and not normal.camera.is_transitioning(), "no hidden actions during chart")
	_check(game.progress.best == {1: 3} and game.progress.endless_best == 17, "idle chart preserves progress")
	_key(KEY_ESCAPE)
	await physics_frame
	await physics_frame
	_check(not chart.visible and battle._elapsed > clock, "clock resumes when leaving chart")


func _tour() -> void:
	for touch: bool in [false, true]:
		# Let the native window restore pointer focus after the Tab cycle.
		await process_frame
		await _visit(Stage.NORMAL, touch)
		await _point(game._tabs[1].get_global_rect().get_center(), touch)
		await _visit(Stage.OPTICAL, touch)
		await _visit(Stage.MECHANICAL, touch)
		await _visit(Stage.CHALLENGE, touch)
		_key(KEY_L)
		var chart := _chart()
		_check(chart._ids == Stage.CHALLENGE and not game.active.trial.can_process(), "last challenge opens its group paused")
		_key(KEY_V)
		_check(chart._route() == Stage.NORMAL, "V cycles back to regular islands")
		_key(KEY_V)
		_check(chart._ids == Stage.OPTICAL and chart._in_frame(0), "V continues to rotation")
		_key(KEY_RIGHT)
		_key(KEY_4)
		_check(chart.visible and chart._ids == Stage.OPTICAL and chart._in_frame(6), "no phantom fourth island")
		_key(KEY_V)
		_check(chart._ids == Stage.MECHANICAL, "V from far waters to mechanisms")
		_key(KEY_V)
		_check(chart._ids == Stage.CHALLENGE, "V to challenges")
		_key(KEY_V)
		_check(chart._route() == Stage.NORMAL, "all four destinations reachable")
		_key(KEY_V)
		_check(chart._ids == Stage.OPTICAL and chart._in_frame(6), "V remembers this sea region")
		_key(KEY_LEFT)
		_key(KEY_RIGHT)
		_key(KEY_TAB)
		_check(game.current == Modes.Mode.CAMPAIGN and not _chart().visible, "inactive overlay does not intercept")
		_key(KEY_TAB)
		_check(_chart().visible and not game.active.trial.can_process(), "map remains paused over mode switch")
		_check(_chart()._ids == Stage.OPTICAL and _chart()._in_frame(6), "map keeps its page over mode switch")
		_key(KEY_ESCAPE)
		_key(KEY_TAB)
	_check(game._islands.size() == 23, "visited every entrance")
	for island: Modes.View in game._islands.values():
		var world := island.get_viewport() as SubViewport
		if island in game.boards:
			_check(world.size == Vector2i(root.get_visible_rect().size), "Tab destination at full resolution")
		else:
			_check(world.size.x < root.get_visible_rect().size.x and not island.can_process(), "idle target shrunk")
	_check(game.progress.best == {1: 3} and game.progress.endless_best == 17, "visiting changes no stars or records")
	_check(game.progress._path.is_empty(), "test never opens a player save")
	print("Voyage tour ", root.size, " (", root.get_visible_rect().size, ")  ", checks, " cumulative checks, ", failures, " failures")


func _shortcuts() -> void:
	# Start on island 8. Far-water shortcut aliases still work at the end of the course.
	_key(KEY_L)
	_key(KEY_1)
	_check(game.active == game._islands.get(5), "1 selects the first far island")
	for confirm: Key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_key(KEY_L)
		var chart := _chart()
		var first := chart._focus
		_key(KEY_D)
		var target := chart._ids[(first + 1) % chart._ids.size()]
		_key(confirm)
		_check(not _chart().visible and game.active == game._islands[target], "confirm focused island")
		_check(game.active.trial.phase == Trial.Phase.PLAN, "confirmation does not also start a wave")
	_key(KEY_L)
	_key(KEY_7)
	_check(game.active == game._islands.get(7), "far labels also work as keys")
	_key(KEY_L)
	_key(KEY_LEFT)
	_key(KEY_4)
	_check(game.active == game._islands.get(4), "4 returns to the fourth near island")
	_key(KEY_TAB)
	_key(KEY_L)
	_key(KEY_V)
	_check(_chart()._route() == Stage.NORMAL, "V crosses from challenges to campaign")
	_key(KEY_V)
	_key(KEY_RIGHT)
	_key(KEY_3)
	_check(game.active == game._islands.get(Stage.RING), "3 selects the aurora ring")
	_key(KEY_L)
	_key(KEY_8)
	_check(_chart().visible, "rotation has no eighth entrance")
	_key(KEY_5)
	_check(game.active == game._islands.get(Stage.OPTICAL[4]), "5 opens the first far rotation challenge")
	_key(KEY_L)
	_key(KEY_V)
	_key(KEY_4)
	_check(game.active == game._islands.get(Stage.HARBOR), "4 selects the harbour")
	_key(KEY_L)
	_key(KEY_V)
	_key(KEY_2)
	_check(game.active == game._islands.get(Stage.RELAY), "2 selects the relay")
	_key(KEY_L)
	_key(KEY_V)
	_key(KEY_V)
	_key(KEY_1)
	_check(game.active == game._islands.get(Stage.PRACTICE), "practice still reachable")
	_key(KEY_L)
	_key(KEY_V)
	_key(KEY_3)
	if game.active == game._islands.get(Stage.JADE):
		_upgrade_hints()
	else:
		_check(false, "return to Jade for upgrades")


func _run() -> void:
	_check(ProjectSettings.get_setting("display/window/handheld/orientation") == DisplayServer.SCREEN_SENSOR_LANDSCAPE, "both landscape orientations only")
	var headless := DisplayServer.get_name() == "headless"
	if headless:
		root.size = Vector2i(1280, 720)
	game = Scene.instantiate() as Modes
	root.add_child(game)
	await process_frame
	await process_frame
	await _locks()
	await _connections()
	# The rest of the tour starts from an unplayed event practice field.
	game.switch_to(Modes.Mode.EVENT)
	game.change_stage(Stage.PRACTICE)
	game.switch_to(Modes.Mode.CAMPAIGN)
	await _mixed_input()
	_key(KEY_TAB)
	await process_frame
	await _mixed_input()
	_key(KEY_TAB)
	await _tour()
	if headless:
		for viewport_size: Vector2i in [Vector2i(640, 360), Vector2i(844, 390), Vector2i(1600, 900), Vector2i(1024, 768)]:
			root.size = viewport_size
			await process_frame
			await process_frame
			await _tour()
		root.size = Vector2i(1280, 720)
		await process_frame
		await process_frame
	_shortcuts()
	await _idle()
	game.queue_free()
	await process_frame
	print("Voyage %s: %d checks, %d failures" % [root.size, checks, failures])
	quit(int(failures > 0))
