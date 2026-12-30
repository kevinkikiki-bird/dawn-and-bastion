class_name IllusionBridgeSandbox
extends Node3D
## Phase 1 verification sandbox scene for Dawn & Bastion (Godot 4).
##
## Responsibilities (Antigravity side of the Phase 1 boundary):
## - Hosts `OrthoOrbitCamera`, direct child `NavigationController`, two multi-tier `BridgeAnchorPair`
##   instances (Q0 @ 45 deg, Q1 @ 135 deg), one `TestOcclusionPillar`, stepped `BaselineDetourStairs`,
##   static stone walkway graph metadata, and an interactive telemetry + test-control HUD.
## - Forwards camera snap requests to `NavigationController` (`on_view_snapped`), updates bridge seam
##   visuals strictly from the accepted decision dictionary, subscribes to `unit_spawned(unit)` to
##   attach lightweight foot-origin unit visuals, and routes live detour toggles through
##   `controller.refresh_graph()` with rollback on rejection.

signal sandbox_view_evaluated(quadrant: int, revision: int, decision: Dictionary)

const SPAWN_WEST_ID: int = 10
const STAR_CORE_ID: int = 90

@export var enable_baseline_detour: bool = true
@export var occlusion_pillar_intrude_seam: bool = false

@onready var _camera: OrthoOrbitCamera = $OrthoOrbitCamera
@onready var _bridge_alpha_q0: BridgeAnchorPair = $BridgePairs/BridgeAlphaQ0
@onready var _bridge_beta_q1: BridgeAnchorPair = $BridgePairs/BridgeBetaQ1
@onready var _occlusion_pillar: MeshInstance3D = $Architecture/TestOcclusionPillar
@onready var _detour_visual_group: Node3D = $Architecture/BaselineDetourStairs
@onready var _star_core_crystal: MeshInstance3D = $Architecture/StarCoreCrystal
@onready var _hud_panel: PanelContainer = $CanvasLayer/HudPanel
@onready var _hud_status_label: Label = $CanvasLayer/HudPanel/MarginContainer/StatusLabel
@onready var _rotate_left_btn: Button = $CanvasLayer/ControlPanel/MarginContainer/ActionBar/RotateLeftButton
@onready var _rotate_right_btn: Button = $CanvasLayer/ControlPanel/MarginContainer/ActionBar/RotateRightButton
@onready var _spawn_unit_btn: Button = $CanvasLayer/ControlPanel/MarginContainer/ActionBar/SpawnUnitButton
@onready var _detour_toggle_btn: Button = $CanvasLayer/ControlPanel/MarginContainer/ActionBar/DetourToggleButton
@onready var _pillar_toggle_btn: Button = $CanvasLayer/ControlPanel/MarginContainer/ActionBar/PillarToggleButton
@onready var _details_toggle_btn: Button = $CanvasLayer/ControlPanel/MarginContainer/ActionBar/DetailsToggleButton

var _navigation_controller: Object = null
var _last_accepted_quadrant: int = 0
var _active_path_version: int = 0
var _active_pair_ids: Array = []
var _initial_snap_completed: bool = false
var _hud_details_expanded: bool = false
var _last_status_line: String = "就绪 · 拖拽/[Q][E]旋转 · [Space]放行"
var _sticky_notice_text: String = ""
var _sticky_notice_kind: StringName = &""
var _sticky_notice_until_msec: int = 0
var _reverting_from_rejection: bool = false
var _warned_missing_controller: bool = false
var _last_hud_lock_state: bool = false
var _last_hud_route_cost: float = INF

# Shared lightweight visual resources for spawned logic units (origin at feet y = 0.0)
var _unit_foot_mesh: CylinderMesh = null
var _unit_body_mesh: CapsuleMesh = null
var _unit_head_mesh: SphereMesh = null
var _unit_visor_mesh: BoxMesh = null


func _ready() -> void:
	_last_accepted_quadrant = _camera.initial_quadrant if _camera != null else 0
	_prepare_unit_visual_resources()
	_apply_detour_visuals()
	set_occlusion_pillar_intrude_seam(occlusion_pillar_intrude_seam)

	if _camera != null:
		_camera.view_preview_updated.connect(_on_camera_preview_updated)
		_camera.view_snapped.connect(_on_camera_view_snapped)
		_camera.zoom_changed.connect(_on_camera_zoom_changed)
		_camera.rotation_blocked.connect(_on_camera_rotation_blocked)

	_connect_hud_controls()
	_auto_discover_optional_controller()
	_refresh_hud(_last_status_line)


func _process(delta: float) -> void:
	if _star_core_crystal != null:
		_star_core_crystal.rotate_y(delta * 0.65)

	var lock_now: bool = _camera.is_seam_locked() if _camera != null else false
	var unlocked_now: bool = _last_hud_lock_state and not lock_now
	var cost_now: float = _query_route_cost()
	var cost_changed: bool = (is_inf(cost_now) != is_inf(_last_hud_route_cost)) or (not is_inf(cost_now) and not is_equal_approx(cost_now, _last_hud_route_cost))

	if unlocked_now and _sticky_notice_kind == &"lock":
		_clear_sticky_notice()
		_refresh_hud("单位已通过接缝，视角已恢复可旋转")
		return

	if lock_now != _last_hud_lock_state or cost_changed:
		_refresh_hud(_last_status_line)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("spawn_unit"):
		request_spawn_unit()
		_mark_input_handled()
		return
	if event.is_action_pressed("toggle_detour"):
		set_baseline_detour_enabled(not enable_baseline_detour)
		_mark_input_handled()
		return
	if event.is_action_pressed("toggle_occlusion_pillar"):
		set_occlusion_pillar_intrude_seam(not occlusion_pillar_intrude_seam)
		_mark_input_handled()
		return


func _mark_input_handled() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


func _connect_hud_controls() -> void:
	if _rotate_left_btn != null:
		_rotate_left_btn.pressed.connect(_on_rotate_left_pressed)
	if _rotate_right_btn != null:
		_rotate_right_btn.pressed.connect(_on_rotate_right_pressed)
	if _spawn_unit_btn != null:
		_spawn_unit_btn.pressed.connect(_on_spawn_unit_pressed)
	if _detour_toggle_btn != null:
		_detour_toggle_btn.pressed.connect(_on_detour_toggle_pressed)
	if _pillar_toggle_btn != null:
		_pillar_toggle_btn.pressed.connect(_on_pillar_toggle_pressed)
	if _details_toggle_btn != null:
		_details_toggle_btn.pressed.connect(_on_details_toggle_pressed)
	_sync_hud_button_labels()


func _auto_discover_optional_controller() -> void:
	var child_ctrl: Node = get_node_or_null("NavigationController")
	if child_ctrl != null and child_ctrl.has_method("on_view_snapped"):
		register_navigation_controller(child_ctrl)


func register_navigation_controller(controller: Object) -> void:
	if _navigation_controller != null and is_instance_valid(_navigation_controller):
		var old_spawn_cb: Callable = Callable(self, "_on_controller_unit_spawned")
		if _navigation_controller.has_signal("unit_spawned") and _navigation_controller.is_connected("unit_spawned", old_spawn_cb):
			_navigation_controller.disconnect("unit_spawned", old_spawn_cb)
		var old_refresh_cb: Callable = Callable(self, "_on_controller_graph_refreshed")
		if _navigation_controller.has_signal("graph_refreshed") and _navigation_controller.is_connected("graph_refreshed", old_refresh_cb):
			_navigation_controller.disconnect("graph_refreshed", old_refresh_cb)

	_navigation_controller = controller
	if _navigation_controller != null and is_instance_valid(_navigation_controller):
		_warned_missing_controller = false
		var new_spawn_cb: Callable = Callable(self, "_on_controller_unit_spawned")
		if _navigation_controller.has_signal("unit_spawned") and not _navigation_controller.is_connected("unit_spawned", new_spawn_cb):
			_navigation_controller.connect("unit_spawned", new_spawn_cb)
		var new_refresh_cb: Callable = Callable(self, "_on_controller_graph_refreshed")
		if _navigation_controller.has_signal("graph_refreshed") and not _navigation_controller.is_connected("graph_refreshed", new_refresh_cb):
			_navigation_controller.connect("graph_refreshed", new_refresh_cb)


func get_navigation_controller() -> Object:
	return _navigation_controller


func get_orbit_camera() -> OrthoOrbitCamera:
	if _camera == null:
		_camera = get_node_or_null("OrthoOrbitCamera") as OrthoOrbitCamera
	return _camera


func get_bridge_pairs() -> Array[BridgeAnchorPair]:
	if _bridge_alpha_q0 == null:
		_bridge_alpha_q0 = get_node_or_null("BridgePairs/BridgeAlphaQ0") as BridgeAnchorPair
	if _bridge_beta_q1 == null:
		_bridge_beta_q1 = get_node_or_null("BridgePairs/BridgeBetaQ1") as BridgeAnchorPair
	var pairs: Array[BridgeAnchorPair] = []
	if _bridge_alpha_q0 != null:
		pairs.append(_bridge_alpha_q0)
	if _bridge_beta_q1 != null:
		pairs.append(_bridge_beta_q1)
	return pairs


func get_test_occlusion_pillar() -> MeshInstance3D:
	if _occlusion_pillar == null:
		_occlusion_pillar = get_node_or_null("Architecture/TestOcclusionPillar") as MeshInstance3D
	return _occlusion_pillar


func request_spawn_unit() -> int:
	if _navigation_controller == null or not is_instance_valid(_navigation_controller) or not _navigation_controller.has_method("spawn_unit"):
		_set_sticky_notice("未挂载 NavigationController，无法放行单位", 2200)
		return 0
	var raw_id: Variant = _navigation_controller.call("spawn_unit")
	var unit_id: int = int(raw_id)
	if unit_id > 0:
		_clear_sticky_notice()
		_refresh_hud("已放行单位 #%d（西侧出生台 10）" % unit_id)
	else:
		_set_sticky_notice("当前无法放行单位（错误码 %d）" % unit_id, 2200)
	return unit_id


func set_baseline_detour_enabled(enabled: bool) -> bool:
	if not _initial_snap_completed:
		enable_baseline_detour = enabled
		_apply_detour_visuals()
		_sync_hud_button_labels()
		return true

	if enabled == enable_baseline_detour:
		_apply_detour_visuals()
		_sync_hud_button_labels()
		return true

	var prev_enabled: bool = enable_baseline_detour
	if _navigation_controller == null or not is_instance_valid(_navigation_controller) or not _navigation_controller.has_method("refresh_graph"):
		_apply_detour_visuals()
		_sync_hud_button_labels()
		_set_sticky_notice("未挂载 NavigationController，拒绝修改绕路石阶", 2400)
		return false

	enable_baseline_detour = enabled
	var raw_ok: Variant = _navigation_controller.call("refresh_graph")
	var refreshed: bool = bool(raw_ok)
	if not refreshed:
		enable_baseline_detour = prev_enabled
		_apply_detour_visuals()
		_sync_hud_button_labels()
		_set_sticky_notice("绕路石阶切换被拒（正在旋转、接缝锁定，或会导致无路/在途单位受困），已保持%s" % ("开启" if prev_enabled else "关闭"), 2600)
		return false

	_apply_detour_visuals()
	_sync_hud_button_labels()
	_clear_sticky_notice()
	_refresh_hud("绕路石阶已%s（路径版本 v%d）" % ["开启" if enable_baseline_detour else "关闭（可切 Q2/Q3 测试无路回退）", _active_path_version])
	return true


func set_occlusion_pillar_intrude_seam(intrude: bool) -> void:
	occlusion_pillar_intrude_seam = intrude
	var pillar: MeshInstance3D = get_test_occlusion_pillar()
	if pillar != null:
		# Framed default `(1.25, 0.45, 0.2)` stays clear of both Q0 (`x - z = -0.5`) and Q1 (`x + z = -3.5`) bridge channels;
		# intruding `(0.5, 1.0, 1.0)` sits directly on the Q0 seam midpoint (`x - z = -0.5`) between lower lip 101 and upper lip 201.
		pillar.position = Vector3(0.5, 1.0, 1.0) if intrude else Vector3(1.25, 0.45, 0.2)
	_sync_hud_button_labels()
	if _initial_snap_completed:
		_clear_sticky_notice()
		_refresh_hud("遮挡柱已切换至%s" % ("压测位 (0.5, 1.0, 1.0)" if intrude else "默认留空位 (1.25, 0.45, 0.2)"))


func _apply_detour_visuals() -> void:
	if _detour_visual_group == null:
		_detour_visual_group = get_node_or_null("Architecture/BaselineDetourStairs") as Node3D
	if _detour_visual_group != null:
		_detour_visual_group.visible = enable_baseline_detour


## Static walkway graph definition (1x1x1 world grid) for `AStar3D` construction in `res://scripts/navigation/`.
func get_static_graph_definition() -> Dictionary:
	var nodes: Dictionary = {
		10: Vector3(-4.0, 0.0, 0.0),   # Spawn West (Lower Terrace)
		11: Vector3(-2.0, 0.0, 0.0),   # Lower Junction
		12: Vector3(-1.0, 0.0, 0.0),   # Bridge Alpha Lower Tile
		101: Vector3(-0.5, 0.0, 0.0),  # Bridge Alpha Endpoint A (Lower East Lip)
		13: Vector3(-2.0, 0.0, -1.0),  # Bridge Beta Lower Tile
		102: Vector3(-2.0, 0.0, -1.5), # Bridge Beta Endpoint A (Lower North Lip)
		201: Vector3(1.5, 2.0, 2.0),   # Bridge Alpha Endpoint B (Upper West Lip, +2,+2,+2 from 101)
		21: Vector3(2.0, 2.0, 2.0),    # Bridge Alpha Upper Tile
		22: Vector3(3.0, 2.0, 2.0),    # Upper SE Corner
		202: Vector3(0.0, 2.0, -3.5),  # Bridge Beta Endpoint B (Upper South Lip, +2,+2,-2 from 102)
		23: Vector3(0.0, 2.0, -4.0),   # Bridge Beta Upper Tile
		24: Vector3(3.0, 2.0, -4.0),   # Upper NE Corner
		90: Vector3(3.0, 2.0, 0.0),    # Star Core Sanctuary (Upper East Center)
	}

	var static_edges: Array[Dictionary] = [
		{"from": 10, "to": 11, "cost": 2.0},
		{"from": 11, "to": 12, "cost": 1.0},
		{"from": 12, "to": 101, "cost": 0.5},
		{"from": 11, "to": 13, "cost": 1.0},
		{"from": 13, "to": 102, "cost": 0.5},
		{"from": 201, "to": 21, "cost": 0.5},
		{"from": 21, "to": 22, "cost": 1.0},
		{"from": 22, "to": 90, "cost": 2.0},
		{"from": 202, "to": 23, "cost": 0.5},
		{"from": 23, "to": 24, "cost": 3.0},
		{"from": 24, "to": 90, "cost": 4.0},
	]

	if enable_baseline_detour:
		nodes[31] = Vector3(-2.0, 0.0, 4.0)
		nodes[32] = Vector3(1.0, 1.0, 4.0)
		nodes[33] = Vector3(3.0, 2.0, 4.0)
		static_edges.append({"from": 11, "to": 31, "cost": 4.0})
		static_edges.append({"from": 31, "to": 32, "cost": 3.5})
		static_edges.append({"from": 32, "to": 33, "cost": 2.5})
		static_edges.append({"from": 33, "to": 22, "cost": 2.0})

	return {
		"nodes": nodes,
		"static_edges": static_edges,
		"spawn_node_ids": [SPAWN_WEST_ID],
		"core_node_id": STAR_CORE_ID,
		"enable_baseline_detour": enable_baseline_detour,
	}


func _prepare_unit_visual_resources() -> void:
	if _unit_foot_mesh != null:
		return

	var foot_mat: StandardMaterial3D = StandardMaterial3D.new()
	foot_mat.albedo_color = Color(0.11, 0.12, 0.24, 1.0)
	foot_mat.roughness = 0.7

	var body_mat: StandardMaterial3D = StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.24, 0.19, 0.54, 1.0)
	body_mat.roughness = 0.55

	var head_mat: StandardMaterial3D = StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.99, 0.49, 0.36, 1.0)
	head_mat.emission_enabled = true
	head_mat.emission = Color(0.98, 0.42, 0.28, 1.0)
	head_mat.emission_energy_multiplier = 0.65
	head_mat.roughness = 0.3

	var visor_mat: StandardMaterial3D = StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.94, 0.99, 1.0, 1.0)
	visor_mat.emission_enabled = true
	visor_mat.emission = Color(0.55, 0.93, 1.0, 1.0)
	visor_mat.emission_energy_multiplier = 0.85
	visor_mat.roughness = 0.2

	_unit_foot_mesh = CylinderMesh.new()
	_unit_foot_mesh.material = foot_mat
	_unit_foot_mesh.top_radius = 0.2
	_unit_foot_mesh.bottom_radius = 0.22
	_unit_foot_mesh.height = 0.03
	_unit_foot_mesh.radial_segments = 14

	_unit_body_mesh = CapsuleMesh.new()
	_unit_body_mesh.material = body_mat
	_unit_body_mesh.radius = 0.15
	_unit_body_mesh.height = 0.46
	_unit_body_mesh.radial_segments = 12
	_unit_body_mesh.rings = 4

	_unit_head_mesh = SphereMesh.new()
	_unit_head_mesh.material = head_mat
	_unit_head_mesh.radius = 0.125
	_unit_head_mesh.height = 0.25
	_unit_head_mesh.radial_segments = 12
	_unit_head_mesh.rings = 6

	_unit_visor_mesh = BoxMesh.new()
	_unit_visor_mesh.material = visor_mat
	_unit_visor_mesh.size = Vector3(0.14, 0.06, 0.08)


func _on_controller_unit_spawned(unit: Node3D) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	if unit.get_node_or_null("UnitVisual") != null:
		return

	_prepare_unit_visual_resources()

	# Foot-origin visual container (y = 0.0 aligns directly with the walkway surface).
	var visual_root: Node3D = Node3D.new()
	visual_root.name = "UnitVisual"

	var foot_ring: MeshInstance3D = MeshInstance3D.new()
	foot_ring.name = "FootRing"
	foot_ring.mesh = _unit_foot_mesh
	foot_ring.position = Vector3(0.0, 0.015, 0.0)
	visual_root.add_child(foot_ring)

	var body_mesh: MeshInstance3D = MeshInstance3D.new()
	body_mesh.name = "BodyMesh"
	body_mesh.mesh = _unit_body_mesh
	body_mesh.position = Vector3(0.0, 0.26, 0.0)
	visual_root.add_child(body_mesh)

	var head_mesh: MeshInstance3D = MeshInstance3D.new()
	head_mesh.name = "HeadCrown"
	head_mesh.mesh = _unit_head_mesh
	head_mesh.position = Vector3(0.0, 0.59, 0.0)
	visual_root.add_child(head_mesh)

	var visor_mesh: MeshInstance3D = MeshInstance3D.new()
	visor_mesh.name = "FacingVisor"
	visor_mesh.mesh = _unit_visor_mesh
	visor_mesh.position = Vector3(0.0, 0.58, -0.11)
	visual_root.add_child(visor_mesh)

	unit.add_child(visual_root)


func _on_rotate_left_pressed() -> void:
	if _camera != null:
		_camera.step_quadrant(-1)


func _on_rotate_right_pressed() -> void:
	if _camera != null:
		_camera.step_quadrant(1)


func _on_spawn_unit_pressed() -> void:
	request_spawn_unit()


func _on_detour_toggle_pressed() -> void:
	set_baseline_detour_enabled(not enable_baseline_detour)


func _on_pillar_toggle_pressed() -> void:
	set_occlusion_pillar_intrude_seam(not occlusion_pillar_intrude_seam)


func _on_details_toggle_pressed() -> void:
	set_hud_details_expanded(not _hud_details_expanded)


func set_hud_details_expanded(expanded: bool) -> void:
	_hud_details_expanded = expanded
	_sync_hud_button_labels()
	_refresh_hud(_last_status_line)


func _sync_hud_button_labels() -> void:
	if _detour_toggle_btn != null:
		_detour_toggle_btn.text = "绕路:%s [B]" % ("开" if enable_baseline_detour else "关")
	if _pillar_toggle_btn != null:
		_pillar_toggle_btn.text = "柱:%s [P]" % ("压测" if occlusion_pillar_intrude_seam else "默认")
	if _details_toggle_btn != null:
		_details_toggle_btn.text = "收起" if _hud_details_expanded else "详情"


func _on_camera_preview_updated(yaw_deg: float, nearest_quadrant: int, revision: int) -> void:
	if _should_preserve_sticky_notice():
		_refresh_hud(_sticky_notice_text)
		return
	_refresh_hud("预览旋转 %.1f°（最近 Q%d · rev %d）" % [yaw_deg, nearest_quadrant, revision])


func _on_camera_zoom_changed(ortho_size: float) -> void:
	var px_per_unit: float = _camera.get_pixels_per_world_unit() if _camera != null else 1.0
	if _should_preserve_sticky_notice():
		_refresh_hud(_sticky_notice_text)
		return
	_refresh_hud("缩放 ortho=%.2f（%.1f px/格）" % [ortho_size, px_per_unit])


func _on_camera_rotation_blocked(locked_quadrant: int, reason: String) -> void:
	_set_sticky_notice("已锁定 Q%d：%s" % [locked_quadrant, _format_reason_zh(reason)], 2400, &"lock")


func _on_controller_graph_refreshed(decision: Dictionary) -> void:
	if not bool(decision.get("accepted", false)):
		return
	var q_now: int = _camera.get_committed_quadrant() if _camera != null else _last_accepted_quadrant
	_apply_accepted_decision(q_now, decision, get_bridge_pairs())
	_clear_sticky_notice()
	_refresh_hud("路网已刷新（Q%d · v%d）" % [q_now, _active_path_version])


func _on_camera_view_snapped(quadrant: int, revision: int) -> void:
	var pairs: Array[BridgeAnchorPair] = get_bridge_pairs()
	var decision: Dictionary = {}

	if _navigation_controller != null and is_instance_valid(_navigation_controller) and _navigation_controller.has_method("on_view_snapped"):
		var raw_result: Variant = _navigation_controller.call("on_view_snapped", quadrant, revision, _camera, pairs)
		if raw_result is Dictionary:
			decision = raw_result as Dictionary

	if decision.is_empty():
		# Never silently fake an accepted illusion link when the production controller is absent.
		if not _warned_missing_controller:
			_warned_missing_controller = true
			push_warning("IllusionBridgeSandbox: NavigationController missing or invalid; bridge evaluation disabled.")
		_active_pair_ids = []
		for pair: BridgeAnchorPair in pairs:
			pair.set_bridge_visual_active(false, _active_path_version)
		decision = {
			"accepted": false,
			"path_version": _active_path_version,
			"active_pair_ids": [],
			"fallback_quadrant": quadrant,
			"reason": "missing_controller",
		}
		_initial_snap_completed = true
		_set_sticky_notice("未挂载 NavigationController，仅相机预览（路网与错层桥未激活）", 3000)
		sandbox_view_evaluated.emit(quadrant, revision, decision)
		return

	_initial_snap_completed = true

	var accepted: bool = bool(decision.get("accepted", false))
	if not accepted:
		var fallback_q: int = int(decision.get("fallback_quadrant", _last_accepted_quadrant))
		var reject_reason: String = String(decision.get("reason", "rejected"))
		_reverting_from_rejection = (fallback_q != quadrant)
		_set_sticky_notice("拒绝切换至 Q%d：%s（退回 Q%d）" % [quadrant, _format_reason_zh(reject_reason), fallback_q], 2600, &"reject")
		sandbox_view_evaluated.emit(quadrant, revision, decision)
		if _camera != null and fallback_q != quadrant:
			_camera.revert_to_quadrant(fallback_q)
		return

	var is_rollback_settle: bool = _reverting_from_rejection and quadrant == _last_accepted_quadrant
	_reverting_from_rejection = false
	_apply_accepted_decision(quadrant, decision, pairs)

	if is_rollback_settle and not _sticky_notice_text.is_empty():
		_refresh_hud(_sticky_notice_text)
	else:
		_clear_sticky_notice()
		_refresh_hud("已吸附 Q%d（%.0f°）· 路径版本 v%d · 生效桥: %s" % [
			quadrant,
			OrthoOrbitCamera.quadrant_to_yaw_deg(quadrant),
			_active_path_version,
			_format_active_bridges(),
		])
	sandbox_view_evaluated.emit(quadrant, revision, decision)


func _apply_accepted_decision(quadrant: int, decision: Dictionary, pairs: Array[BridgeAnchorPair]) -> void:
	_last_accepted_quadrant = quadrant
	_active_path_version = int(decision.get("path_version", _active_path_version))
	var active_ids: Array = decision.get("active_pair_ids", []) as Array
	_active_pair_ids = active_ids.duplicate()

	for pair: BridgeAnchorPair in pairs:
		var is_pair_on: bool = active_ids.has(pair.pair_id) or active_ids.has(String(pair.pair_id))
		pair.set_bridge_visual_active(is_pair_on, _active_path_version)


func _set_sticky_notice(message: String, duration_msec: int, kind: StringName = &"info") -> void:
	_sticky_notice_text = message
	_sticky_notice_kind = kind
	_sticky_notice_until_msec = Time.get_ticks_msec() + duration_msec
	_refresh_hud(message)


func _clear_sticky_notice() -> void:
	_sticky_notice_text = ""
	_sticky_notice_kind = &""
	_sticky_notice_until_msec = 0


func _should_preserve_sticky_notice() -> bool:
	if _sticky_notice_text.is_empty():
		return false
	if _sticky_notice_kind == &"lock":
		return _camera != null and _camera.is_seam_locked()
	if _reverting_from_rejection:
		return true
	return Time.get_ticks_msec() < _sticky_notice_until_msec


func _format_reason_zh(reason: String) -> String:
	match reason:
		"seam_occupied":
			return "接缝上有单位通行，离开后再旋转（方案 A）"
		"no_valid_path_to_core":
			return "目标视角无有效通路抵达星核"
		"unit_stranded":
			return "在途单位会失去后续通路"
		"stale_revision":
			return "已丢弃过期旋转回调"
		"unsettled_view":
			return "视角尚未磁吸稳定"
		"invalid_graph":
			return "路网数据校验未通过"
		"missing_controller":
			return "未挂载路网控制器"
		_:
			return reason


func _format_active_bridges() -> String:
	var bridge_names: PackedStringArray = PackedStringArray()
	for pair_id_val: Variant in _active_pair_ids:
		bridge_names.append(String(pair_id_val))
	return "无" if bridge_names.is_empty() else ", ".join(bridge_names)


func _query_route_cost() -> float:
	if _navigation_controller != null and is_instance_valid(_navigation_controller) and _navigation_controller.has_method("get_route_cost"):
		var raw_cost: Variant = _navigation_controller.call("get_route_cost")
		return float(raw_cost)
	return INF


func _format_route_cost(cost: float) -> String:
	if is_nan(cost) or is_inf(cost) or cost < 0.0:
		return "N/A"
	return "%.1f" % cost


func _refresh_hud(status_line: String) -> void:
	_last_status_line = status_line
	var lock_now: bool = _camera.is_seam_locked() if _camera != null else false
	var cost_now: float = _query_route_cost()
	_last_hud_lock_state = lock_now
	_last_hud_route_cost = cost_now

	if _hud_status_label == null:
		return

	var q_now: int = _camera.get_committed_quadrant() if _camera != null else 0
	var yaw_now: float = _camera.get_current_yaw_deg() if _camera != null else 45.0
	var ortho_now: float = _camera.get_ortho_size() if _camera != null else 13.5
	var bridges_text: String = _format_active_bridges()
	var detour_text: String = "开" if enable_baseline_detour else "关"
	var pillar_text: String = "压测" if occlusion_pillar_intrude_seam else "默认"
	var lock_text: String = "已锁定(方案A)" if lock_now else "可旋转"

	if _hud_details_expanded:
		_hud_status_label.text = (
			"Q%d (%.0f°) | 缩放 %.1f | v%d | 代价 %s | %s\n" % [q_now, yaw_now, ortho_now, _active_path_version, _format_route_cost(cost_now), lock_text]
			+ "错层桥: %s | 绕路: %s | 遮挡柱: %s\n" % [bridges_text, detour_text, pillar_text]
			+ "状态: %s" % status_line
		)
	else:
		_hud_status_label.text = (
			"Q%d · 代价 %s · v%d · 桥:%s · %s\n" % [q_now, _format_route_cost(cost_now), _active_path_version, bridges_text, lock_text]
			+ "状态: %s" % status_line
		)

	_fit_hud_panel_to_bottom_left()
	call_deferred("_fit_hud_panel_to_bottom_left")


func _fit_hud_panel_to_bottom_left() -> void:
	if _hud_panel == null or not is_instance_valid(_hud_panel):
		return
	var min_size: Vector2 = _hud_panel.get_combined_minimum_size()
	_hud_panel.offset_left = 14.0
	_hud_panel.offset_right = 14.0 + min_size.x
	_hud_panel.offset_bottom = -60.0
	_hud_panel.offset_top = -60.0 - min_size.y
