extends SceneTree
## Both modes through the real tab bar, including an entire three-night run.
const Modes = preload("res://scripts/defense/modes.gd")
const Scene = preload("res://scenes/main/modes.tscn")
const Normal = preload("res://scripts/defense/campaign_sandbox.gd")
const Trial = preload("res://scripts/defense/defense_trial.gd")
const Campaign = preload("res://scripts/defense/campaign_trial.gd")
const Book = preload("res://ui/dawn/relic_book.gd")
const DT: float = 1.0 / 60.0
var game: Modes
var normal: Normal
var battle: Campaign
var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + detail)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		root.push_input(e, true)


func _mouse(at: Vector2, down: bool) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.pressed = down
	root.push_input(e, true)


func _click(at: Vector2) -> void:
	_mouse(at, true)
	_mouse(at, false)


func _button(id: String) -> void:
	var button: Button = normal.hud.get_node(id) as Button
	_click(button.get_global_rect().get_center())


func _tick(steps: int) -> void:
	for i: int in range(steps):
		if battle.phase != Trial.Phase.DEFEND:
			break
		battle._physics_process(DT)


func _run() -> void:
	_check(ProjectSettings.get_setting("application/run/main_scene") == Scene.resource_path, "default double entry")
	game = Scene.instantiate() as Modes
	root.add_child(game)
	await process_frame
	await process_frame
	normal = game.active as Normal
	battle = normal.battle
	_check(game.current == Modes.Mode.CAMPAIGN and game.boards[1] == null, "start with one campaign board")
	_check(battle.gold == 135 and battle.core == 100 and battle.night == 1, "initial resources")
	_geometry()
	_secret()
	_guide()
	await _switch()
	battle.set_physics_process(false)
	_defense()
	await process_frame
	_economy()
	_defeat()
	await process_frame
	await process_frame
	_check(normal.nav.get_child_count() == 0, "no enemies left after retry")
	game.queue_free()
	await process_frame
	print("Modes: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _geometry() -> void:
	var version: int = normal.nav.get_path_version()
	var cam: OrthoOrbitCamera = normal.camera
	cam.snap_duration_sec = 0.0
	_check(battle.positions.size() == 9 and normal.board.sections.size() == 6, "nine pads, six stone lane segments")
	for q: int in range(4):
		cam.snap_to_quadrant(q)
		_check(normal.hud.quadrant == q and normal.nav.get_path_version() == version, "fixed graph at Q%d" % q)
		_check(normal.nav.get_route_cost() == 19.0, "same walking time at Q%d" % q)
		for site: int in range(9):
			var point: Vector3 = battle.positions[site]
			var clearance: float = INF
			for section: Dictionary in normal.board.sections:
				var nearest: Vector3 = Geometry3D.get_closest_point_to_segment(point, section.a, section.b)
				clearance = minf(clearance, point.distance_to(nearest))
			_check(clearance >= 1.0, "pad clear of road")
			var screen: Vector2 = cam.project_world_to_screen(point)
			_click(screen)
			_check(normal.selected == site, "Q%d pad %d hit by pointer" % [q, site + 1])
			for span: float in [cam.min_ortho_size, cam.max_ortho_size]:
				cam.set_ortho_size(span)
				var pixel: Vector2 = cam.project_world_to_screen(point)
				var label: Vector2 = pixel + Vector2.DOWN * (cam.get_pixels_per_world_unit() * 0.33 + 8.0)
				_check(normal.pick_site(pixel) == site and normal.pick_site(label) == site, "Q%d hit at zoom %f" % [q, span])
			cam.set_ortho_size(12.6)
	cam.snap_to_quadrant(0)
	_key(KEY_ESCAPE)


func _secret() -> void:
	_click(Vector2(65, 61))
	_click(Vector2(65, 61))
	_check(normal.launcher == null, "two taps do not launch")
	_click(Vector2(65, 61))
	_check(normal.launcher != null and normal.launcher.flying, "triple tap launches")
	if normal.launcher == null:
		return
	normal.launcher._process(1.0)
	_key(KEY_P)
	_check(normal.launcher._clock == 1.0, "pressing P during a launch keeps the original clock")
	normal.launcher._process(normal.launcher.duration() - 1.0 + DT)
	_check(not normal.launcher.flying and not normal.launcher.visible, "single launch, no stacking")
	_check(battle.gold == 135 and battle.core == 100 and battle.arrows.is_empty() and battle.enemies.is_empty(), "cosmetic only")


func _guide() -> void:
	_key(KEY_3)
	_button("Guide")
	var book: Book = normal.ui.book
	_check(book.visible and not normal.board.visible and not normal.emblem.visible, "book isolates board")
	_check(game._tabs[1].modulate.a < 1.0, "guide dims mode tabs")
	_check(Book.ORDER.size() == 16 and Campaign.BOONS.size() == 16 and not battle.allows_boon(&"magma"), "sixteen guide entries across two pages")
	for i: int in range(Book.ORDER.size()):
		if i == Book.PAGE_SIZE:
			_button("Book/NextPage")
		_button("Book/Entry%d" % i)
		_check(book.current == i, "browse entry %d with mouse" % i)
		var id: StringName = Book.ORDER[i]
		_check(Campaign.BOONS.has(id) and (battle.allows_boon(id) == (i < 5)), "entry belongs to exactly one pool")
		if not battle.allows_boon(id):
			var texture: Texture2D = Book.ART[id]
			_check(texture.get_size() == Vector2(512, 512), "preview texture available")
		else:
			_check(Book.SLOTS.has(id), "campaign gift has its own illustration")
	_key(KEY_RIGHT)
	_check(book.current == 0, "browse wraps")
	_key(KEY_DOWN)
	_check(book.current == 4, "change row")
	_key(KEY_7)
	_check(book.current == 6 and Book.ORDER[book.current] == &"frost", "number chooses preview")
	_key(KEY_Q)
	_key(KEY_F)
	_key(KEY_ENTER)
	_key(KEY_SPACE)
	_click(normal.camera.project_world_to_screen(battle.positions[0]))
	_check(normal.hud.quadrant == 0 and normal.selected == 2, "no rotation or lost selection underneath")
	_check(battle.boons.is_empty() and battle.gold == 135 and battle.structures.is_empty() and battle.phase == Trial.Phase.PLAN, "read only")
	_key(KEY_ESCAPE)
	_check(not book.visible and normal.board.visible and normal.emblem.visible, "escape restores board")
	_key(KEY_B)
	_key(KEY_B)
	_check(not book.visible and normal.camera.is_processing_unhandled_input(), "rapid open/close")


func _switch() -> void:
	_key(KEY_3)
	_button("Deploy")
	_key(KEY_2)
	_key(KEY_F)
	_click(normal.camera.project_world_to_screen(battle.fields[0]))
	_key(KEY_ENTER)
	_key(KEY_8)
	_key(KEY_ENTER)
	_check(battle.built == [2, 7] and battle.structure(9) != null and battle.gold == 10, "pointer and keyboard build")
	var crystal: Node3D = normal.towers[2].get_node("EmitterCrystal")
	normal._on_shot(2, battle.stage.lanes[0][0])
	var pulse: Tween = crystal.get_meta(&"pulse")
	normal._on_shot(2, battle.stage.lanes[0][1])
	var next_pulse: Tween = crystal.get_meta(&"pulse")
	_check(not pulse.is_running() and next_pulse != pulse and next_pulse.is_running(), "rapid fire replaces previous crystal animation")
	_key(KEY_SPACE)
	_tick(36)
	_check(battle.phase == Trial.Phase.DEFEND and battle.spawned == 1 and normal._night, "first slime arrives at night")
	var clock: float = battle._elapsed
	var revision: int = normal.nav.get_path_version()
	normal.camera.snap_duration_sec = 0.2
	_key(KEY_E)
	_tick(4)
	_check(normal.camera.is_transitioning() and is_equal_approx(battle._elapsed - clock, 4 * DT), "turning keeps the campaign clock running")
	_check(normal.nav.get_path_version() == revision, "turning never rebuilds the stone road")
	clock = battle._elapsed
	_click(game._tabs[1].get_global_rect().get_center())
	await process_frame
	await process_frame
	_check(game.current == Modes.Mode.EVENT and game.active != normal, "tab enters event")
	_check(game.active.trial.built.is_empty() and game.active.nav.split_fork == 11, "independent event defense")
	_key(KEY_5)
	_key(KEY_ENTER)
	_key(KEY_P)
	_key(KEY_SPACE)
	await process_frame
	await process_frame
	var event: Modes.View = game.active
	_check(event.trial.built == [4] and event.trial.phase == Trial.Phase.DEFEND, "event input works")
	_check(event.launcher != null and event.launcher.flying, "event pig launcher")
	_check(battle._elapsed == clock and battle.gold == 10 and battle.built == [2, 7], "hidden campaign frozen")
	var wave_timer: float = event.trial._next_spawn
	_key(KEY_TAB)
	for i: int in range(20):
		await process_frame
	_check(game.active == normal and battle._elapsed > clock and not normal.camera.is_transitioning(), "resume same campaign after Tab")
	_check(event.trial._next_spawn == wave_timer and not event.can_process(), "hidden event clock frozen")
	_check(normal.nav.get_path_version() == revision and battle.built == [2, 7], "same road and towers after returning")
	normal.camera.snap_duration_sec = 0.0
	_key(KEY_SPACE)
	clock = battle._elapsed
	_tick(3)
	_check(battle.speedup and is_equal_approx(battle._elapsed - clock, 6 * DT), "2x steps the full simulation")
	_key(KEY_B)
	_key(KEY_6)
	clock = battle._elapsed
	var hp: int = battle.core
	var money: int = battle.gold
	_key(KEY_TAB)
	_check(game.current == Modes.Mode.EVENT, "Tab while viewing book")
	await process_frame
	_key(KEY_TAB)
	await process_frame
	await process_frame
	_check(game.active == normal and normal.ui.book.visible and normal.ui.book.current == 5, "resume on selected book entry")
	_check(battle._elapsed == clock and battle.core == hp and battle.gold == money and not battle.can_process(), "no simulation in book")
	_button("Book/Close")
	_check(battle.speedup and battle.can_process(), "return button keeps 2x")
	await process_frame
	await process_frame
	_check(battle._elapsed > clock, "battle advances on return")
	_key(KEY_SPACE)
	_check(not battle.speedup, "restore normal speed")


func _choose() -> void:
	var options: Array[StringName] = battle.offers.duplicate()
	_check(options.size() == 3 and options[0] != options[1] and options[1] != options[2] and options[2] != options[0], "three distinct gifts")
	for offer: StringName in options:
		_check(offer not in battle.boons, "never offer an owned boon")
		_check(battle.allows_boon(offer), "no preview in pool")
	_key(KEY_B)
	_check(not normal.ui.book.visible and normal.ui.choices.visible, "book cannot cover a pending choice")
	_key(KEY_1)
	_button("Choices/Gift2")
	_check(battle.offers == options, "last tower shortcut and accidental click cannot take a gift on reveal")
	_key(KEY_TAB)
	_check(game.current == Modes.Mode.EVENT and game._tabs[0].modulate.a == 1.0, "Tab during a choice")
	_key(KEY_TAB)
	_check(game.active == normal and battle.offers == options, "return without rerolling")
	var q: int = normal.camera.get_committed_quadrant()
	_key(KEY_Q)
	_mouse(Vector2(180, 300), true)
	var drag: InputEventMouseMotion = InputEventMouseMotion.new()
	drag.position = Vector2(515, 300)
	drag.relative = Vector2(335, 0)
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag, true)
	_mouse(drag.position, false)
	_key(KEY_SPACE)
	_check(not battle.can_build() and battle.phase == Trial.Phase.PLAN and battle.offers == options, "no battle or edit behind cards")
	_check(normal.camera.get_committed_quadrant() == q and not normal.camera.is_transitioning(), "modal blocks Q and drag")
	normal.ui.choices._process(0.23)
	var tile: Button = normal.ui.choices.get_node("Gift1") as Button
	var at: Vector2 = tile.get_global_rect().get_center()
	_mouse(at, true)
	normal.ui.choices._process(0.03)
	_mouse(at, false)
	_check(battle.offers == options, "release after reveal still requires a fresh press")
	if battle.night == 2:
		_button("Choices/Gift0")
	else:
		_key(KEY_1)
	_check(battle.offers.is_empty() and battle.can_build() and battle.boons.has(options[0]), "gift picked exactly once")
	_check(game._tabs[1].modulate.a == 1.0, "restore tabs after a choice")
	_key(KEY_B)
	_check(Book.ORDER[normal.ui.book.current] == options[0], "book opens on latest gift")
	_key(KEY_B)
	_key(KEY_E)
	_check(normal.camera.get_committed_quadrant() != q, "rotation restored after choice")


func _defense() -> void:
	for night: int in range(1, 4):
		_check(battle.total == [10, 13, 14][night - 1] and battle.night == night, "roster for night %d" % night)
		_tick(2400)
		_check(battle.phase != Trial.Phase.DEFEND and not normal._night, "night %d settled" % night)
		_check(battle.spawned == battle.total and battle.kills + battle.leaks == battle.total, "count each attacker once")
		_check(battle.enemies.is_empty() and battle.arrows.is_empty(), "clear projectiles and actors")
		if night == 3:
			break
		if night == 1:
			_check(battle.kills == 10 and battle.dawn_income == 29 and battle.gold == 77, "farm and enemy income kills=%d dawn=%d cash=%d" % [battle.kills, battle.dawn_income, battle.gold])
		_choose()
		_key(KEY_3)
		_key(KEY_ENTER)
		_check(battle.structure(2).level == night + 1, "upgrade between nights")
		if night == 2:
			_check(battle.gun_at(2).arrows == 2, "level three fires at two targets")
		if battle.gold >= Campaign.COSTS[&"arrow"][0]:
			_key(KEY_5)
			_key(KEY_ENTER)
		_key(KEY_SPACE)
	_check(battle.stars == 3 and battle.core == battle.max_core and battle.phase == Trial.Phase.REPORT, "three-star win")
	_check(battle.offers.is_empty() and not battle.can_build(), "no extra offer or build after victory")
	_key(KEY_SPACE)
	_check(normal.towers.is_empty() and battle.gold == 135 and battle.core == 100 and battle.boons.is_empty(), "clean restart after win")


func _economy() -> void:
	_button("Fields")
	_click(normal.camera.project_world_to_screen(battle.fields[0]))
	_button("Deploy")
	_check(battle.gold == 100 and battle.structure(9).kind == &"farm" and battle.gun_at(9) == null, "farm by button")
	_key(KEY_ENTER)
	_check(battle.structure(9).level == 2 and battle.gold == 55, "upgrade farm")
	_key(KEY_ENTER)
	_check(battle.structure(9).level == 2 and battle.gold == 55 and battle.refund(9) == 60, "insufficient gold does not charge")
	_button("Secondary")
	_check(battle.gold == 115 and battle.structure(9) == null and not normal.towers.has(9), "sell 75 percent of cost")
	_check(not battle.sell(9) and not battle.build(9, &"arrow") and battle.gold == 115, "invalid actions rejected")
	battle.reset()


func _defeat() -> void:
	_key(KEY_SPACE)
	_key(KEY_SPACE)
	_tick(2400)
	_check(battle.leaks == 10 and battle.core == 0 and battle.night == 1, "ten arrivals now punish a completely undefended first night")
	_check(battle.offers.is_empty() and battle.phase == Trial.Phase.REPORT, "no blessing on a lost dawn")
	_key(KEY_SPACE)
	_key(KEY_3)
	_key(KEY_ENTER)
	_key(KEY_SPACE)
	_tick(2400)
	_check(battle.core > 0 and battle.night == 2, "single tower to reach another dawn")
	_choose()
	_key(KEY_3)
	_button("Secondary")
	_key(KEY_SPACE)
	_key(KEY_SPACE)
	_tick(2400)
	_check(battle.phase == Trial.Phase.REPORT and battle.core == 0 and battle.stars == 0, "early defeat")
	_check(battle.enemies.is_empty() and battle.arrows.is_empty() and battle.offers.is_empty(), "clear waves on lethal arrival")
	_button("Trial")
	_check(battle.phase == Trial.Phase.PLAN and battle.night == 1 and not battle.speedup and battle.max_core == 100, "retry resets speed and boons")
