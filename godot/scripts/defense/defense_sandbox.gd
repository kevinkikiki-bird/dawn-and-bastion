extends "res://scripts/defense/defense_view.gd"
## Event island. Only enemies that haven't left the junction can change course.
const IslandArt = preload("res://scenes/main/defense_sandbox_art.gd")

@onready var island: IllusionBridgeSandbox = $Island
@onready var art: IslandArt = $Art


func _ready() -> void:
	nav = $Island/NavigationController
	nav.split_fork = 11
	nav.surface_height = _stair_height.bind(0.50)
	board.junctions.append(island.get_static_graph_definition().nodes[nav.split_fork])
	camera = $Island/OrthoOrbitCamera
	camera.frame_stairs([0, 1])
	trial = Trial.new()
	hud = Hud.new()
	($Island/CanvasLayer as CanvasLayer).hide()
	island.set_process_unhandled_input(false)
	island.get_test_occlusion_pillar().hide()
	camera.min_ortho_size = MIN_VIEW_SPAN
	camera.set_ortho_size(camera.get_ortho_size())
	for i: int in range(Layout.POSITIONS.size()):
		var pad: Node3D = art.make_pad()
		pad.name = "Pad%d" % (i + 1)
		pad.position = Layout.POSITIONS[i]
		add_child(pad)
		pads.append(pad)
	attach_view(art)
	trial.core_hit.connect(func() -> void: hud.notify_player("怪物抵达星核，耐久 −%d" % Trial.CORE_DAMAGE, 1.0))
	island.sandbox_view_evaluated.connect(_on_decision)
	camera.view_preview_updated.connect(_on_preview)


func _on_preview(_yaw: float, _nearest: int, _revision: int) -> void:
	# A patch only belongs to its aligned view. The island restores the
	# accepted pair on snap, including when the player returns to the same Q.
	for pair: BridgeAnchorPair in island.get_bridge_pairs():
		pair.set_bridge_visual_active(false, nav.get_path_version())
	# A near-side render offset works only at the aligned viewing angle.
	for enemy: Trial.Enemy in trial.enemies:
		if enemy.actor.crossing and enemy.actor.portal_progress < 0.0 and enemy.actor.visual != null:
			enemy.actor.visual.position = Vector3.ZERO


func _on_decision(quadrant: int, _revision: int, decision: Dictionary) -> void:
	if not decision.accepted:
		hud.notify_player("前方无路，保留原路线")
		return
	var kept: int = decision.get("kept", 0)
	if kept > 0 and quadrant != hud.quadrant:
		hud.notify_player("◆ 前队 %d 只走原路，后队改走%s" % [kept, Layout.ROADS[quadrant]], 2.6)
	hud.quadrant = quadrant
	board.sections = nav.get_walk_sections()
	_sync()


func _sync() -> void:
	var sites: Array[int] = trial.built
	if selected >= 0 and trial.phase != Trial.Phase.REPORT:
		sites = [selected]
	hud.coverage = roundi(Layout.coverage(sites, board.sections) * 100.0)
	super()


func deploy() -> void:
	if camera.is_transitioning() or selected < 0 or trial.phase != Trial.Phase.PLAN:
		return
	if not trial.toggle(selected):
		hud.notify_player("已用完三个名额，先撤回一座箭塔")
		return
	if selected in towers:
		_remove(selected)
	else:
		_install(selected, art.make_tower())


func action() -> void:
	if camera.is_transitioning():
		return
	selected = -1
	hud.notify_player("", 0)
	if trial.phase == Trial.Phase.PLAN:
		trial.start()
	else:
		trial.reset()
