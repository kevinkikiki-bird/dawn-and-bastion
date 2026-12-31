extends "res://scripts/defense/defense_view.gd"

signal travel(number: int)

const Stage = Campaign.Stage
const Mechanisms = preload("res://scripts/defense/island_mechanisms.gd")
const Attack = preload("res://scripts/defense/breakwater_attack.gd")
const DikeMarks = preload("res://scripts/defense/breakwater_marks.gd")
const Bulwark = preload("res://scenes/main/tide_bulwark.gd")
const Spire = preload("res://scenes/main/prism_spire.gd")
const Nautilus = preload("res://scenes/main/mist_nautilus.gd")
const Beacon = preload("res://scenes/main/kindling_beacon.gd")
const Underpass = preload("res://scripts/defense/underpass.gd")
const SunflowerBed = preload("res://scenes/main/sunflower_bed.gd")
const Fields = preload("res://scripts/defense/farm_plots.gd")
const Progress = preload("res://scripts/defense/campaign_progress.gd")
const Campaign = preload("res://scripts/defense/campaign_trial.gd")
const CampaignHud = preload("res://scripts/defense/campaign_hud.gd")
const CampaignArt = preload("res://scenes/main/campaign_art.gd")
const CameraScene = preload("res://scenes/camera/ortho_orbit_camera.tscn")

var progress: Progress = Progress.new()
var _planned_night := 0
var _displayed_dock_night := 0
var _upcoming: Array[StringName] = []
var battle: Campaign
var art: CampaignArt = CampaignArt.new()
var ui: CampaignHud = CampaignHud.new()
var _masonry: Array[AABB] = []
var _night: bool = false
var rig: Mechanisms = Mechanisms.new()
var _marks: DikeMarks
var _aim: Vector3 = Vector3.ZERO
var _last_q: int = -1
var _fit_scale: float = 1.0
var _active_boost: Node3D


func _init(stage_number: int = Campaign.Stage.SHOAL) -> void:
	battle = Campaign.new(stage_number)


func _ready() -> void:
	water_level = -1.35
	trial = battle
	camera = CameraScene.instantiate() as OrthoOrbitCamera
	camera.position = Vector3(0, -0.25, 0)
	camera.default_ortho_size = 12.6
	camera.min_ortho_size = 10.8
	camera.max_ortho_size = 18.5
	if not battle.stage.gaps.is_empty():
		# Aim between both decks. The three wide, tiered islands need room
		# for the highest full tower and the opposite pad label at once.
		camera.position = Vector3(0, 1.23, 0)
		camera.default_ortho_size = 14.7 if battle.stage.number in [Stage.TRIO, 107, 108] else 13.9
		# Aim slightly towards the tall side on asymmetric islands. A static
		# pivot keeps the scene steady through quick turns and reversals.
		match battle.stage.number:
			Stage.MIRAGE:
				camera.position = Vector3(0.48, 0.95, 0.14)
			Stage.RAINBOW:
				camera.default_ortho_size = 15.12
				camera.position.y = 1.29
			Stage.BREAKWATER:
				camera.default_ortho_size = 14.7
				camera.position = Vector3(0, 1.52, 0)
			107:
				camera.position = Vector3(0.0, 0.87, 0.6)
			108:
				camera.position = Vector3(-0.44, 1.01, 0.06)
	elif battle.stage.number == Stage.JADE:
		camera.position.y = -0.08
	elif battle.stage.number == Stage.LIGHT_DOCK:
		# Both gates sit on the very edge of the harbor. Leave headroom
		# for the north arch below the tabs and the south pad above the tray.
		camera.default_ortho_size = 13.44
		camera.position.y = 0.05
	add_child(camera)
	nav = Controller.new()
	nav.name = "NavigationController"
	add_child(nav)
	art.name = "Island"
	add_child(art)
	var stage: Campaign.Stage = battle.stage
	if stage.forks > 0 or not stage.gaps.is_empty():
		for i: int in range(stage.entrances()):
			board.junctions.append(stage.lanes[i][1])
	if stage.number == Stage.JADE:
		nav.surface_height = Mechanisms.StairFlight.jade_height
		camera.frame_stairs([], 43.0)
	if stage.number == Campaign.Stage.MINE:
		art.build_mine(stage.lanes[0], stage.lanes[1], stage.pads)
	elif stage.number == Stage.SHOAL:
		art.build(stage.lanes[0], stage.pads)
	elif not stage.gaps.is_empty():
		if stage.views.size() < OrthoOrbitCamera.QUADRANT_COUNT:
			camera.frame_stairs(stage.views, 40.5)
		nav.split_fork = stage.graph_definition().fork
		nav.surface_height = _stair_height.bind(CampaignArt.MirageBuilders.DECK_HALF)
		camera.view_preview_updated.connect(_on_preview)
		art.build_mirage(stage.number, stage.lanes, stage.pads, stage.gaps)
	else:
		art.build_expedition(stage.number, stage.lanes, stage.pads)
	if not stage.gaps.is_empty() or stage.number == Stage.JADE:
		_masonry = Underpass.masonry(art)
	if stage.gaps.is_empty():
		camera.view_preview_updated.connect(_face_gates.unbind(3))
		camera.view_snapped.connect(_face_gates.unbind(2))
		_face_gates()
	if stage.farm_limit > 0:
		battle.fields = art.get_farm_cells()
	for rail: Array in stage.rails:
		for point: Vector3 in rail:
			battle.fields.erase(Vector3(point.x, 0, point.z))
	if stage.number == Stage.CORAL:
		for position_3d: Vector3 in Stage.CHANNEL:
			battle.fields.erase(position_3d)
	var sites := battle.positions + battle.fields
	if battle.dike:
		sites.append_array(battle.dike.tiles)
		board.road_markers = battle.dike.tiles.duplicate()
		board.road_markers.append(stage.lanes[0][1])
		_marks = DikeMarks.new()
		battle.dike.layout_changed.connect(_marks.invalidate)
		battle.dike.struck.connect(_batter)
		battle.dike.kindled.connect(_flash)
	if battle.light:
		board.prism = Board.PrismMarks.new()
		battle.light.exposure_changed.connect(_expose)
		battle.light.flash.connect(board.prism.cast)
		battle.light.refraction.connect(board.prism.spark)
	for site: Vector3 in sites:
		var pad: Node3D = Node3D.new()
		pad.position = site
		add_child(pad)
		pads.append(pad)
	add_child(rig)
	rig.configure(stage, pads)
	board.separate_labels = true
	for lane: int in range(stage.entrances()):
		board.entrances.append(stage.lanes[lane][0])
	if art._core_crystal != null:
		# Capture the resting position once so the crystal's bob does not
		# cause the number and its click target to jump between sides.
		board.core_center = art._core_crystal.global_position
	hud = ui
	ui.ice.connect(_frost)
	ui.zap.connect(_aim_lightning)
	ui.surge.connect(_overload)
	ui.crank.connect(_rotate_bridge)
	ui.glide.connect(_slide)
	ui.secondary.connect(_secondary)
	ui.toggle_fields.connect(_toggle_fields)
	board.draw.connect(_draw_fields)
	ui.blessing.connect(_choose)
	ui.toggle_book.connect(_toggle_book)
	ui.toggle_map.connect(_toggle_map)
	ui.voyage.travel.connect(_travel)
	ui.advance.connect(_next_island)
	battle.income.connect(board.show_income)
	battle.harvested.connect(_on_harvest)
	trial.enemy_spawned.connect(_model)
	trial.core_hit.connect(_core_notice)
	attach_view(art)
	camera.view_snapped.connect(_snapped)


func _expose(enemy: Trial.Enemy, lit: bool) -> void:
	var shell := enemy.actor.visual as Nautilus
	if shell:
		shell.set_exposed(lit)


func _on_shot(site: int, target: Vector3) -> void:
	super(site, target)
	var spire := towers.get(site) as Spire
	if spire:
		spire.pulse()


func _flash(site: int) -> void:
	ui.queue_redraw()
	var lamp := towers.get(site) as Beacon
	if lamp:
		lamp.pulse()


func _batter(site: int, hp: int) -> void:
	ui.queue_redraw()
	if hp == 0 and selected == site:
		ui.refresh()
	var shield := towers.get(site) as Bulwark
	if shield:
		shield.set_integrity(float(hp) / Campaign.Dike.DURABILITY)
		shield.pulse()
		if hp == 0:
			hud.notify_player("潮盾礁被击破，天亮后自动修复", 1.5)


func _on_harvest(site: int) -> void:
	var farm := towers.get(site) as Node3D
	if is_instance_valid(farm):
		var bed := farm.get_node_or_null("SunflowerBed") as SunflowerBed
		if bed != null:
			bed.harvest()


func _core_notice() -> void:
	if battle.blocked_damage > 0:
		hud.notify_player("归潮珍珠抵消 %d 点伤害，耐久 %d" % [battle.blocked_damage, battle.core], 1.3)
	else:
		hud.notify_player("怪物抵达，星核耐久降至 %d" % battle.core, 1.0)


func _fit_camera() -> void:
	super()
	# Keep the outer pads clear of the right-hand action buttons on a
	# squarer window. Preserve the player's relative zoom when resizing.
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	if viewport_size.x < 1.0:
		return
	var scale_factor: float = maxf(1.0, 1.37 * minf(viewport_size.x, viewport_size.y) / viewport_size.x)
	var zoom: float = camera.get_ortho_size() / _fit_scale
	_fit_scale = scale_factor
	camera.min_ortho_size = 10.8 * scale_factor
	camera.max_ortho_size = 18.5 * scale_factor
	camera.set_ortho_size(zoom * scale_factor)


func get_static_graph_definition() -> Dictionary:
	return battle.stage.graph_definition()


func get_bridge_pairs() -> Array[BridgeAnchorPair]:
	return rig.pairs


func _face_gates() -> void:
	art.face_gates(camera.global_basis.z, not camera.is_transitioning())


func _sync_overdrive() -> void:
	if battle.overload_left <= 0.0:
		if is_instance_valid(_active_boost):
			_active_boost.hide()
		_active_boost = null
	elif not is_instance_valid(_active_boost):
		# A shot may rotate the tower or the player may select a different
		# one. Attach the light to the actual firing site for the full burst.
		var tower := towers.get(battle.overload_site) as Node3D
		if is_instance_valid(tower):
			_active_boost = tower.get_node_or_null("Overdrive") as Node3D
			if _active_boost != null:
				_active_boost.show()


func _on_preview(_yaw: float, _nearest: int, _revision: int) -> void:
	for pair: BridgeAnchorPair in rig.pairs:
		pair.set_bridge_visual_active(false, nav.get_path_version())
	for enemy: Trial.Enemy in battle.enemies:
		if enemy.actor.crossing and enemy.actor.portal_progress < 0.0 and enemy.actor.visual != null:
			enemy.actor.visual.position = Vector3.ZERO


func _snapped(q: int, revision: int) -> void:
	# A quarter-turn toggles only the two islands with a crank.
	if not rig.pairs.is_empty():
		var decision: Dictionary = nav.on_view_snapped(q, revision, camera, rig.pairs)
		if not decision.accepted:
			if q != decision.fallback_quadrant:
				camera.revert_to_quadrant(decision.fallback_quadrant)
			return
		for pair: BridgeAnchorPair in rig.pairs:
			pair.set_bridge_visual_active(pair.pair_id in decision.active_pair_ids, decision.path_version)
		board.sections = battle.route_sections()
		if decision.kept > 0 and q != _last_q:
			hud.notify_player("前队 %d 只走原路，后队走%s" % [decision.kept, battle.stage.routes[q]])
	elif nav.get_route().is_empty():
		nav.on_view_snapped(q, revision, camera, [])
		board.sections = battle.route_sections()
	elif battle.stage.forks > 0 and _last_q >= 0 and abs(q - _last_q) % 2 == 1:
		_rotate_bridge()
	if battle.stage.number == Stage.RELAY and q != battle.next_beacon():
		battle.signal_time = 0.0
	if battle.light:
		for tower: Node3D in towers.values():
			if tower is Spire:
				tower.set_axis(q % 2 == 0)
	_last_q = q
	hud.quadrant = q
	_sync()


func _model(enemy: Trial.Enemy) -> void:
	var body: Node3D = Nautilus.new() if enemy.kind == &"nautilus" else art.make_enemy(enemy.kind)
	body.name = "UnitVisual"
	enemy.actor.add_child(body)
	enemy.actor.visual = body
	body.rotation.y = -PI * 0.5
	if battle.dike and not enemy.flying:
		var rig_node := body.get_node("Rig") as CampaignArt.EnemyWalkAnimator
		rig_node.add_child(Attack.new(battle.dike, enemy.id, rig_node))
	if not _masonry.is_empty():
		Underpass.new().watch(enemy.actor, camera.get_camera_3d(), _masonry, towers)
	_flush_headless_meshes()


func _sync() -> void:
	rig.span.visible = battle.branch == 1
	if battle.stage.number == Stage.RELAY:
		art.set_relay_state(battle.beacon_order(), battle.signals_lit)
		board.beacon = rig.beacon_point(battle)
	if battle.phase != Trial.Phase.DEFEND:
		ui.aiming = false
	var dark: bool = battle.phase == Trial.Phase.DEFEND
	if dark != _night:
		_night = dark
		art.set_night(dark)
		if battle.dike and not dark and battle.phase == Trial.Phase.PLAN:
			for site: int in battle.dike.walls:
				var shield := towers.get(site) as Bulwark
				if shield:
					shield.set_integrity(1.0)
			var message := "天亮了" if battle.dike.walls.is_empty() else "天亮了，潮盾礁已修复"
			hud.notify_player("%s   ·   +%d 金" % [message, battle.dawn_income])
	var choosing: bool = not battle.offers.is_empty()
	if battle.stage.number == Stage.ENDLESS:
		_sync_overdrive()
		progress.record_endless(battle.cleared_nights)
		ui.best_nights = progress.endless_best
	elif battle.stars > 0:
		progress.record(battle.stage.number, battle.stars)
	var modal: bool = ui.in_overlay()
	if (modal or ui.aiming) and camera.is_processing_unhandled_input():
		camera.notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	if modal and not _overlay_open:
		notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	# A targeting drag owns the single finger until it releases or cancels.
	camera.set_process_unhandled_input(not modal and not ui.aiming)
	set_overlay_open(modal)
	hud.mouse_filter = Control.MOUSE_FILTER_STOP if modal else Control.MOUSE_FILTER_IGNORE
	if modal:
		board.hovered = -1
	if choosing or battle.phase == Trial.Phase.REPORT:
		selected = -1
		ui.planting = false
	board.targeting = ui.planting or ui.aiming
	if battle.light:
		if battle.stage.number == Stage.LIGHT_DOCK and _displayed_dock_night != battle.night and not nav.get_route().is_empty():
			_displayed_dock_night = battle.night
			board.sections = battle.route_sections()
		ui.light_sections = board.sections
	if battle.dike and selected >= 0 and selected < battle.dike.first:
		ui.dike_links = _marks.preview_links(board, battle, selected)
	super()


func pick_site(point: Vector2) -> int:
	var plot := DikeMarks.pick(battle, camera, point, ui.planting) if battle.dike else Fields.pick(battle, camera, point)
	if ui.planting:
		return plot
	if battle.phase == Trial.Phase.PLAN:
		var labels: PackedVector2Array = board.marker_positions()
		for i: int in range(labels.size()):
			if labels[i].distance_to(point) <= 12:
				return i
	if battle.dike and plot >= 0 and (battle.dike.walls.has(plot) or
			point.distance_to(camera.project_world_to_screen(battle.dike.point(plot))) <= 13.0):
		return plot
	var tower: int = super(point)
	if tower >= 0:
		return tower
	return plot


func _draw_fields() -> void:
	if battle.can_build() and not board.hide_guides and not camera.is_transitioning():
		if battle.dike:
			_marks.draw(board, battle, ui.planting)
			return
		if not ui.aiming:
			Fields.paint(board, battle, ui.planting)
		if not ui.planting:
			if not ui.aiming and battle.phase == Trial.Phase.PLAN and ui.brief.gates.size() > 1:
				rig.draw_gates(board, battle, ui.brief.gates)
			rig.draw_markers(board, battle, ui.aiming, _aim)


func _toggle_fields() -> void:
	if not ui.in_overlay() and battle.can_build() and not camera.is_transitioning():
		if battle.dike:
			ui.planting = not ui.planting
			super.select_site(-1)
			return
		if battle.stage.farm_limit == 0:
			hud.notify_player("限金守城只能布防，白昼出售全额返还")
			return
		if not ui.planting and battle.farm_count() >= battle.stage.farm_limit:
			hud.notify_player("灵田已满，出售后可换址")
			return
		ui.aiming = false
		ui.planting = not ui.planting
		super.select_site(-1)


func select_site(site: int) -> void:
	if ui.in_overlay() or camera.is_transitioning():
		return
	if not battle.can_build():
		if site >= 0 and battle.stage.number == Stage.BUDGET and battle.phase == Trial.Phase.DEFEND:
			hud.notify_player("夜战期间不能改阵，天亮后卖塔全额返还")
		return
	ui.planting = false
	ui.aiming = false
	super(site)


func _build(kind: StringName) -> void:
	if ui.in_overlay() or selected < 0 or camera.is_transitioning() or not battle.can_build():
		return
	if not battle.build(selected, kind):
		if (kind in Campaign.Dike.SUPPORT or kind == &"spire") and towers.has(selected):
			if kind == &"bulwark" and battle.dike.walls[selected].hp == 0:
				hud.notify_player("潮盾礁已破损，天亮后自动修复")
			else:
				hud.notify_player("这座建筑无需升级")
		elif battle.is_wall_site(selected) and battle.dike.occupied(selected, battle.enemies):
			hud.notify_player("这里有地面怪，等它离开再放盾")
		elif kind == &"farm" and not towers.has(selected) and battle.farm_count() >= battle.stage.farm_limit:
			hud.notify_player("灵田已满，出售后可换址")
		else:
			hud.notify_player("已升至满级" if battle.price(selected, kind) < 0 else "金币不足")
		return
	var upgrade := towers.has(selected)
	if upgrade:
		_remove(selected)
	if kind == &"bulwark":
		var shield := Bulwark.new()
		shield.rotation.y = battle.dike.heading(selected)
		_install(selected, shield)
	elif kind == &"spire":
		var spire := Spire.new()
		_install(selected, spire)
		spire.set_axis(camera.get_committed_quadrant() % 2 == 0, true)
	elif kind == &"beacon":
		_install(selected, Beacon.new())
	else:
		_install(selected, art.make_building(kind, battle.structure(selected).level), upgrade)
	hud.notify_player("", 0.0)


func deploy() -> void:
	var building: Campaign.Building = battle.structure(selected)
	if building != null:
		_build(building.kind)
	elif battle.is_wall_site(selected):
		_build(&"bulwark")
	else:
		_build(&"farm" if battle.is_field(selected) else &"arrow")


func _secondary() -> void:
	if ui.in_overlay() or selected < 0 or camera.is_transitioning():
		return
	if not towers.has(selected):
		if battle.is_field(selected) or battle.is_wall_site(selected):
			_toggle_fields()
		elif battle.dike:
			_build(&"beacon")
		elif battle.light:
			_build(&"spire")
		elif battle.has_mortar():
			_build(&"mortar")
	elif battle.sell(selected):
		_remove(selected)
		select_site(-1)


func action() -> void:
	if ui.in_overlay() or camera.is_transitioning() or not battle.offers.is_empty():
		return
	hud.notify_player("", 0)
	selected = -1
	ui.planting = false
	match battle.phase:
		Trial.Phase.PLAN:
			battle.start()
		Trial.Phase.DEFEND:
			battle.speedup = not battle.speedup
			_sync()
		Trial.Phase.REPORT:
			for site: int in towers.keys():
				_remove(site)
			battle.reset()
			board.sections = battle.route_sections()


func _choose(index: int) -> void:
	if index < 0 or index >= battle.offers.size():
		return
	var name_text: String = Campaign.blessing(battle.offers[index])[0]
	if battle.choose(index):
		hud.notify_player("已获得「%s」" % name_text)


func _next_island() -> void:
	if battle.stars > 0 and not ui.in_overlay() and battle.stage.has_next():
		_travel(battle.stage.next_island())


func _travel(id: int) -> void:
	if not progress.unlocked(id):
		return
	if ui.voyage.visible:
		_toggle_map()
	travel.emit(id)


func _toggle_map() -> void:
	if camera.is_transitioning() or not battle.offers.is_empty() or ui.book.visible:
		return
	if ui.voyage.visible:
		ui.voyage.hide()
	else:
		ui.voyage.present(battle.stage.number, progress)
	_sync()


func _toggle_book() -> void:
	if camera.is_transitioning() or not battle.offers.is_empty() or ui.voyage.visible:
		return
	if ui.book.visible:
		ui.book.hide()
	else:
		ui.book.present(battle)
		if (battle.dike or battle.light) and battle.structure(selected):
			ui.book.select(ui.book.items.find(battle.structure(selected).kind))
	_sync()


func _special_key(code: int) -> bool:
	# The parent viewport owns the mode switch, also over either overlay.
	if code == KEY_TAB:
		return false
	if ui.voyage.visible:
		ui.voyage.navigate(code)
		return true
	if ui.book.visible:
		ui.book.navigate(code)
		return true
	if not battle.offers.is_empty():
		if code >= KEY_1 and code <= KEY_3:
			ui.choices.request_pick(code - KEY_1)
		return true
	if code == KEY_R:
		_rotate_bridge()
		return true
	if code == KEY_G:
		_slide()
		return true
	if code == KEY_X and battle.stage.number == Stage.ENDLESS:
		_overload()
		return true
	if code == KEY_Z:
		_aim_lightning()
		return true
	if code == KEY_I:
		_frost()
		return true
	if code == KEY_ESCAPE:
		ui.aiming = false
	if code == KEY_L:
		_toggle_map()
		return true
	if code == KEY_N:
		_next_island()
		return true
	if code == KEY_B:
		_toggle_book()
		return true
	if code == KEY_M and battle.has_mortar() and not towers.has(selected) and not battle.is_field(selected):
		_build(&"mortar")
		return true
	if code == KEY_T and battle.light:
		if selected >= 0 and selected < battle.positions.size() and not towers.has(selected):
			_build(&"spire")
		else:
			hud.notify_player("选中空台座后，按 T 建棱光塔")
		return true
	if code == KEY_T and battle.dike:
		if selected >= 0 and not battle.is_wall_site(selected) and not towers.has(selected):
			_build(&"beacon")
		else:
			hud.notify_player("先选一个空台座，再按 T 建灯塔")
		return true
	if code == KEY_F:
		if (battle.is_field(selected) or battle.is_wall_site(selected)) and not towers.has(selected):
			deploy()
		else:
			_toggle_fields()
		return true
	return false


func _process(delta: float) -> void:
	super(delta)
	# Prepare one distinct model per quiet frame. Starting the wave early
	# still works because make_enemy builds any missing model on demand.
	if battle.phase == Trial.Phase.PLAN and not ui.in_overlay():
		if _planned_night != battle.night:
			_planned_night = battle.night
			_upcoming.clear()
			for group: Array in battle.stage.wave_at(_planned_night):
				if group[0] != &"nautilus" and not _upcoming.has(group[0]):
					_upcoming.append(group[0])
		if not _upcoming.is_empty():
			art.prepare_enemy(_upcoming.pop_front())
	for i: int in range(battle.stage.rails.size()):
		var index: int = battle.stage.pads.size() + i
		pads[index].position = battle.positions[index]


func _frost() -> void:
	if battle.stage.armory >= 3 and not towers.has(selected) and not battle.is_field(selected):
		_build(&"frost")


func _overload() -> void:
	if ui.in_overlay() or ui.aiming or camera.is_transitioning() or battle.phase == Trial.Phase.REPORT:
		return
	if battle.phase == Trial.Phase.PLAN:
		hud.notify_player("入夜后选中满级塔，花 %d 金过载，每夜一次" % Campaign.OVERLOAD_PRICE)
		return
	if battle.overload(selected):
		hud.notify_player("%d 号塔过载   ·   %d 秒内 %d 倍攻速" % [selected + 1, Campaign.OVERLOAD_SECONDS, Campaign.OVERLOAD_RATE])
	elif battle.overload_site >= 0:
		hud.notify_player("今晚已经用过过载")
	elif not battle.is_max_tower(selected):
		hud.notify_player("请先选中一座 3 级防御塔")
	else:
		hud.notify_player("过载需要 %d 金" % Campaign.OVERLOAD_PRICE)


func _aim_lightning() -> void:
	if battle.phase != Trial.Phase.DEFEND or battle.stage.armory < 4 or battle.zap_left > 0 or ui.in_overlay() or camera.is_transitioning():
		return
	ui.aiming = not ui.aiming
	if ui.aiming:
		_aim = _aim_at(get_viewport().get_mouse_position())
		if not _valid_aim():
			_aim = battle.stage.lanes[0][-1]
	selected = -1
	ui.planting = false
	_sync()


func _rotate_bridge() -> void:
	if ui.in_overlay():
		return
	var kept: int = battle.rotate_bridge()
	if kept < 0:
		return
	board.sections = battle.route_sections()
	var state: String = ui.bridge_label()
	hud.notify_player("前队 %d 只走原路  ·  %s" % [kept, state] if kept else state)


func _slide() -> void:
	if ui.in_overlay():
		return
	var moved: int = battle.move_platform(selected)
	if moved >= 0:
		var i: int = moved - battle.stage.pads.size()
		hud.notify_player("%d 号浮台  ·  %s" % [moved + 1, "升往高台" if battle.to_high[i] else "返回低台"])


func _aim_at(point: Vector2) -> Vector3:
	var lens: Camera3D = camera.get_camera_3d()
	for enemy: Trial.Enemy in battle.enemies:
		if not enemy.actor.inside_portal() and camera.project_world_to_screen(enemy.aim_point()).distance_to(point) < 22:
			return enemy.actor.global_position
	var hit: Variant = Plane(Vector3.UP, 0).intersects_ray(lens.project_ray_origin(point), lens.project_ray_normal(point))
	return hit if hit != null else Vector3.INF


func _valid_aim() -> bool:
	return _aim.is_finite() and absf(_aim.x) <= 5.5 and absf(_aim.z) <= 5.5


func _unhandled_input(event: InputEvent) -> void:
	if ui.aiming and not ui.in_overlay():
		if event is InputEventScreenDrag and event.index == _pressed:
			_aim = _aim_at(event.position)
		elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
			_aim = _aim_at(event.position)
	super(event)


func _pointer(id: int, point: Vector2, down: bool) -> void:
	if ui.aiming and not ui.in_overlay():
		if down:
			super(id, point, true)
			if _pressed == id:
				_aim = _aim_at(point)
		elif _pressed == id:
			_pressed = NONE
			_aim = _aim_at(point)
			if _valid_aim():
				ui.aiming = false
				battle.strike(_aim)
			else:
				hud.notify_player("请在岛内选择落点")
		return
	if not down and _pressed == id and point.distance_to(_origin) < camera.drag_deadzone_px and not ui.in_overlay():
		if battle.dike and battle.can_build() and not camera.is_transitioning():
			var site := pick_site(point)
			var reserved := DikeMarks.forbidden(battle, camera, point)
			if site < 0 and (ui.planting or reserved):
				_pressed = NONE
				hud.notify_player("桥口和岔口要留空，请选直路上的盾标" if reserved else "请选直路上的盾标，阶梯与转角要留空")
				return
			if battle.is_wall_site(site) and not towers.has(site) and battle.dike.occupied(site, battle.enemies):
				_pressed = NONE
				hud.notify_player("这里有地面怪，等它离开再放盾")
				return
		var reach := 27.0 if id >= 0 else 17.0
		for i: int in range(0 if ui.planting else battle.stage.rails.size()):
			if point.distance_to(rig.slide_marker(board, battle, i)) <= reach:
				_pressed = NONE
				selected = battle.stage.pads.size() + i
				_slide()
				_sync()
				return
	super(id, point, down)
