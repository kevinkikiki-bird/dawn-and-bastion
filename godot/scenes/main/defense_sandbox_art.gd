class_name DefenseSandboxArt
extends Node3D
## Phase 2 diorama art, procedural factory (`make_pad`, `make_tower`), Q0/Q1 alignment
## beacons, stylized turquoise water, and monster walk-rig visual upgrades for `defense_sandbox.tscn`.
##
## Strictly decorative & visual:
## - Never alters `IllusionBridgeSandbox` road graph coordinates, bridge anchors, or `UnitVisual` transform.
## - Never creates UI / CanvasLayer controls (owned by `res://scripts/defense/defense_sandbox.gd`).

const LanternScout = preload("res://scenes/main/lantern_scout.gd")
const StairFlight = preload("res://scenes/main/stair_flight.gd")
const WalkRigScript: Script = preload("res://scenes/main/monster_walk_rig.gd")
const OceanShader: Shader = preload("res://scenes/main/stylized_ocean.gdshader")
const OceanSdfHelper = preload("res://scenes/main/ocean_sdf.gd")

const LOWER_PIERS: Array[Vector3] = [
	Vector3(-4, 0, 0), Vector3(-2, 0, 0), Vector3(-0.94, 0, 0), Vector3(-2, 0, -1.05)]
const HIGH_PIERS: Array[Vector3] = [
	Vector3(1.94, 2, 2), Vector3(3, 2, 2), Vector3(3, 2, 0), Vector3(3, 2, -2),
	Vector3(3, 2, -4), Vector3(1.5, 2, -4), Vector3(0, 2, -4)]
const STAIR_PIERS: Array[Vector3] = [
	Vector3(-2, 0, 2), Vector3(-2, 0, 4), Vector3(1, 1, 4), Vector3(3, 2, 4)]

var _island: IllusionBridgeSandbox = null
var _camera: OrthoOrbitCamera = null
var _nav_controller: Object = null
var _decor_root: Node3D = null

# Shared matte architectural & character materials (no harsh plastic specular)
var _materials_ready: bool = false
var _mat_ivory: StandardMaterial3D = null
var _mat_ivory_alt: StandardMaterial3D = null
var _mat_cream_trim: StandardMaterial3D = null
var _mat_lower_stone: StandardMaterial3D = null
var _mat_lower_shadow: StandardMaterial3D = null
var _mat_upper_stone: StandardMaterial3D = null
var _mat_upper_shadow: StandardMaterial3D = null
var _mat_detour_stone: StandardMaterial3D = null
var _mat_detour_tread: StandardMaterial3D = null
var _mat_sea_shelf: StandardMaterial3D = null
var _mat_pad_inlay: StandardMaterial3D = null
var _mat_gold: StandardMaterial3D = null
var _mat_gold_soft: StandardMaterial3D = null
var _mat_coral: StandardMaterial3D = null
var _mat_coral_light: StandardMaterial3D = null
var _mat_portal_veil: StandardMaterial3D = null
var _mat_core_crystal: StandardMaterial3D = null
var _mat_tower_emitter: StandardMaterial3D = null

# Dynamic alignment cue materials (per bridge Q0 / Q1)
var _q0_cue_mat: StandardMaterial3D = null
var _q1_cue_mat: StandardMaterial3D = null
var _q0_alignment_target: float = 0.0
var _q1_alignment_target: float = 0.0
var _q0_alignment_visual: float = 0.0
var _q1_alignment_visual: float = 0.0

# Monster shared meshes & materials
var _monster_shadow_mesh: CylinderMesh = null
var _monster_foot_mesh: SphereMesh = null
var _monster_cloak_mesh: CylinderMesh = null
var _monster_hem_mesh: TorusMesh = null
var _monster_shell_mesh: ArrayMesh
var _monster_fin_mesh: ArrayMesh
var _monster_head_mesh: SphereMesh = null
var _monster_horn_mesh: CylinderMesh = null
var _monster_visor_mesh: ArrayMesh
var _monster_crest_mesh: ArrayMesh

# Animated ambient landmark handles
var _core_ring_outer: Node3D = null
var _core_ring_inner: Node3D = null
var _core_crystal_node: Node3D = null
var _core_base_y: float = 2.55
var _portal_veil_node: Node3D = null
var _buoy_nodes: Array[Node3D] = []
var _buoy_base_ys: Array[float] = []
var _buoy_rings: Array[Node3D] = []
var _mat_buoy_ripple: StandardMaterial3D = null
var _elapsed: float = 0.0


func _ready() -> void:
	_ensure_materials()
	_ensure_monster_resources()
	_island = _find_island_sandbox()
	if _island == null:
		return

	_camera = _island.get_orbit_camera()
	_nav_controller = _island.get_navigation_controller()
	if _nav_controller == null:
		_nav_controller = _island.get_node_or_null("NavigationController")

	_decor_root = Node3D.new()
	_decor_root.name = "DioramaDecor"
	add_child(_decor_root)

	_tune_camera_framing()
	_upgrade_environment_and_lighting()
	_upgrade_sea_plane()
	_upgrade_existing_architecture()
	_build_foundations_and_sea_shelf()
	_build_flagstones_and_stair_treads()
	_build_bridgeheads_and_alignment_cues()
	_build_spawn_portal_and_core_sanctuary()
	_build_coastal_corals_and_buoys()
	_connect_runtime_signals()
	_sync_alignment_targets()


func _process(delta: float) -> void:
	_elapsed += delta

	if _core_ring_outer != null:
		_core_ring_outer.rotate_y(delta * 0.55)
		_core_ring_outer.rotate_x(delta * 0.22)
	if _core_ring_inner != null:
		_core_ring_inner.rotate_y(-delta * 0.85)
		_core_ring_inner.rotate_z(delta * 0.35)
	if _core_crystal_node != null:
		_core_crystal_node.position.y = _core_base_y + sin(_elapsed * 2.2) * 0.055
	if _portal_veil_node != null:
		var pulse: float = 0.94 + sin(_elapsed * 2.8) * 0.06
		_portal_veil_node.scale = Vector3(1.0, pulse, pulse)

	for i: int in range(_buoy_nodes.size()):
		var buoy: Node3D = _buoy_nodes[i]
		if buoy != null:
			buoy.position.y = _buoy_base_ys[i] + sin(_elapsed * 1.55 + float(i) * 2.1) * 0.045
		if i < _buoy_rings.size() and _buoy_rings[i] != null:
			var wave_s: float = 1.0 + sin(_elapsed * 1.55 + float(i) * 2.1 + 1.0) * 0.12
			_buoy_rings[i].scale = Vector3(wave_s, 0.16, wave_s)

	# Smoothly blend Q0 / Q1 bridge alignment beacon resonance.
	_q0_alignment_visual = lerpf(_q0_alignment_visual, _q0_alignment_target, minf(1.0, delta * 9.0))
	_q1_alignment_visual = lerpf(_q1_alignment_visual, _q1_alignment_target, minf(1.0, delta * 9.0))
	_apply_cue_material_intensity(_q0_cue_mat, _q0_alignment_visual)
	_apply_cue_material_intensity(_q1_cue_mat, _q1_alignment_visual)


## Factory required by 005: returns an unparented pad whose origin is the center of its top surface (y = 0).
## Radius ~0.52, architectural stone pedestal extends downward, small golden plus mark on top.
func make_pad() -> Node3D:
	_ensure_materials()
	var root: Node3D = Node3D.new()
	root.name = "TowerPadVisual"

	# Top bevelled octagonal stone socket deck (y = -0.09 .. 0.0, outer radius 0.52)
	var top_rim: CylinderMesh = CylinderMesh.new()
	top_rim.material = _mat_ivory
	top_rim.top_radius = 0.49
	top_rim.bottom_radius = 0.52
	top_rim.height = 0.09
	top_rim.radial_segments = 8
	var top_rim_node: MeshInstance3D = MeshInstance3D.new()
	top_rim_node.name = "TopDeck"
	top_rim_node.mesh = _finalize_mesh(top_rim)
	top_rim_node.position = Vector3(0.0, -0.045, 0.0)
	top_rim_node.rotation.y = PI / 8.0
	root.add_child(top_rim_node)

	# Deep coastal slate-teal inner medallion dish so the golden plus stands out crisply
	var inlay_mesh: CylinderMesh = CylinderMesh.new()
	inlay_mesh.material = _mat_pad_inlay
	inlay_mesh.top_radius = 0.375
	inlay_mesh.bottom_radius = 0.375
	inlay_mesh.height = 0.012
	inlay_mesh.radial_segments = 8
	var inlay_node: MeshInstance3D = MeshInstance3D.new()
	inlay_node.name = "InnerMedallion"
	inlay_node.mesh = _finalize_mesh(inlay_mesh)
	inlay_node.position = Vector3(0.0, -0.002, 0.0)
	inlay_node.rotation.y = PI / 8.0
	root.add_child(inlay_node)

	# Recessed gold accent ring framing the inner medallion
	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.material = _mat_gold
	ring_mesh.inner_radius = 0.365
	ring_mesh.outer_radius = 0.415
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 8
	var ring_node: MeshInstance3D = MeshInstance3D.new()
	ring_node.name = "GoldRing"
	ring_node.mesh = _finalize_mesh(ring_mesh)
	ring_node.position = Vector3(0.0, -0.002, 0.0)
	ring_node.scale = Vector3(1.0, 0.38, 1.0)
	root.add_child(ring_node)

	# Crisp burnished-gold plus sign centered on top surface (y = 0.01)
	var plus_arm_x: BoxMesh = BoxMesh.new()
	plus_arm_x.material = _mat_gold
	plus_arm_x.size = Vector3(0.28, 0.018, 0.068)
	var plus_x: MeshInstance3D = MeshInstance3D.new()
	plus_x.name = "GoldPlusX"
	plus_x.mesh = _finalize_mesh(plus_arm_x)
	plus_x.position = Vector3(0.0, 0.01, 0.0)
	root.add_child(plus_x)

	var plus_arm_z: BoxMesh = BoxMesh.new()
	plus_arm_z.material = _mat_gold
	plus_arm_z.size = Vector3(0.068, 0.018, 0.28)
	var plus_z: MeshInstance3D = MeshInstance3D.new()
	plus_z.name = "GoldPlusZ"
	plus_z.mesh = _finalize_mesh(plus_arm_z)
	plus_z.position = Vector3(0.0, 0.01, 0.0)
	root.add_child(plus_z)

	# Stepped warm coral-stone under-collar extending downward (-0.09 .. -0.34)
	var collar_mesh: CylinderMesh = CylinderMesh.new()
	collar_mesh.material = _mat_cream_trim
	collar_mesh.top_radius = 0.44
	collar_mesh.bottom_radius = 0.32
	collar_mesh.height = 0.25
	collar_mesh.radial_segments = 8
	var collar_node: MeshInstance3D = MeshInstance3D.new()
	collar_node.name = "PlinthCollar"
	collar_node.mesh = _finalize_mesh(collar_mesh)
	collar_node.position = Vector3(0.0, -0.215, 0.0)
	collar_node.rotation.y = PI / 8.0
	root.add_child(collar_node)

	# Slender Monument-Valley support pier reaching down into the sea for both lower & upper pads
	var pier_mesh: CylinderMesh = CylinderMesh.new()
	pier_mesh.material = _mat_lower_shadow
	pier_mesh.top_radius = 0.22
	pier_mesh.bottom_radius = 0.26
	pier_mesh.height = 3.4
	pier_mesh.radial_segments = 8
	var pier_node: MeshInstance3D = MeshInstance3D.new()
	pier_node.name = "SupportPier"
	pier_node.mesh = _finalize_mesh(pier_mesh)
	pier_node.position = Vector3(0.0, -2.04, 0.0)
	pier_node.rotation.y = PI / 8.0
	root.add_child(pier_node)

	return root


## Factory required by 005: returns an unparented Starlight Watchtower with origin at foot (y = 0),
## radius <= 0.42, total height ~1.12, and top emitter centered at y = 1.0.
func make_tower() -> Node3D:
	_ensure_materials()
	var root: Node3D = Node3D.new()
	root.name = "StarlightTowerVisual"

	# Octagonal limestone base plinth (y = 0.0 .. 0.14, max radius 0.37 <= 0.42)
	var base_mesh: CylinderMesh = CylinderMesh.new()
	base_mesh.material = _mat_ivory
	base_mesh.top_radius = 0.32
	base_mesh.bottom_radius = 0.37
	base_mesh.height = 0.14
	base_mesh.radial_segments = 8
	var base_node: MeshInstance3D = MeshInstance3D.new()
	base_node.name = "BasePlinth"
	base_node.mesh = _finalize_mesh(base_mesh)
	base_node.position = Vector3(0.0, 0.07, 0.0)
	base_node.rotation.y = PI / 8.0
	root.add_child(base_node)

	# Subtle brass base molding band
	var band_mesh: CylinderMesh = CylinderMesh.new()
	band_mesh.material = _mat_gold_soft
	band_mesh.top_radius = 0.315
	band_mesh.bottom_radius = 0.335
	band_mesh.height = 0.045
	band_mesh.radial_segments = 8
	var band_node: MeshInstance3D = MeshInstance3D.new()
	band_node.name = "BaseBand"
	band_node.mesh = _finalize_mesh(band_mesh)
	band_node.position = Vector3(0.0, 0.155, 0.0)
	band_node.rotation.y = PI / 8.0
	root.add_child(band_node)

	# Tapered fluted Monument spire shaft (y = 0.17 .. 0.72)
	var shaft_mesh: CylinderMesh = CylinderMesh.new()
	shaft_mesh.material = _mat_ivory_alt
	shaft_mesh.top_radius = 0.205
	shaft_mesh.bottom_radius = 0.265
	shaft_mesh.height = 0.56
	shaft_mesh.radial_segments = 8
	var shaft_node: MeshInstance3D = MeshInstance3D.new()
	shaft_node.name = "TowerShaft"
	shaft_node.mesh = _finalize_mesh(shaft_mesh)
	shaft_node.position = Vector3(0.0, 0.45, 0.0)
	shaft_node.rotation.y = PI / 8.0
	root.add_child(shaft_node)

	# Four coral-terracotta architectural buttress ribs framing the shaft
	var rib_mesh: BoxMesh = BoxMesh.new()
	rib_mesh.material = _mat_coral
	rib_mesh.size = Vector3(0.068, 0.48, 0.095)
	_finalize_mesh(rib_mesh)
	for i: int in range(4):
		var angle: float = float(i) * (PI * 0.5)
		var rib: MeshInstance3D = MeshInstance3D.new()
		rib.name = "ButtressRib%d" % i
		rib.mesh = rib_mesh
		rib.position = Vector3(sin(angle) * 0.225, 0.42, cos(angle) * 0.225)
		rib.rotation.y = angle
		root.add_child(rib)

	# Upper belfry cornice & dark-teal lantern seat framing the glowing emitter
	var crown_stone: CylinderMesh = CylinderMesh.new()
	crown_stone.material = _mat_pad_inlay
	crown_stone.top_radius = 0.295
	crown_stone.bottom_radius = 0.22
	crown_stone.height = 0.12
	crown_stone.radial_segments = 8
	var crown_node: MeshInstance3D = MeshInstance3D.new()
	crown_node.name = "BelfryCrown"
	crown_node.mesh = _finalize_mesh(crown_stone)
	crown_node.position = Vector3(0.0, 0.78, 0.0)
	crown_node.rotation.y = PI / 8.0
	root.add_child(crown_node)

	var gold_collar: TorusMesh = TorusMesh.new()
	gold_collar.material = _mat_gold
	gold_collar.inner_radius = 0.255
	gold_collar.outer_radius = 0.305
	gold_collar.rings = 16
	gold_collar.ring_segments = 8
	var collar_node: MeshInstance3D = MeshInstance3D.new()
	collar_node.name = "CrownGoldRing"
	collar_node.mesh = _finalize_mesh(gold_collar)
	collar_node.position = Vector3(0.0, 0.84, 0.0)
	collar_node.scale = Vector3(1.0, 0.55, 1.0)
	root.add_child(collar_node)

	# Four slim golden turret pinnacles framing the y = 1.0 emitter lantern
	var pin_mesh: CylinderMesh = CylinderMesh.new()
	pin_mesh.material = _mat_gold
	pin_mesh.top_radius = 0.018
	pin_mesh.bottom_radius = 0.032
	pin_mesh.height = 0.22
	pin_mesh.radial_segments = 6
	_finalize_mesh(pin_mesh)
	for i: int in range(4):
		var angle: float = float(i) * (PI * 0.5) + PI * 0.25
		var pin: MeshInstance3D = MeshInstance3D.new()
		pin.name = "TurretFin%d" % i
		pin.mesh = pin_mesh
		pin.position = Vector3(sin(angle) * 0.215, 0.94, cos(angle) * 0.215)
		root.add_child(pin)

	# Radiant starlight emitter crystal centered right at y = 1.0 (total spire height ~1.12)
	var emitter_mesh: BoxMesh = BoxMesh.new()
	emitter_mesh.material = _mat_tower_emitter
	emitter_mesh.size = Vector3(0.16, 0.16, 0.16)
	var emitter_node: MeshInstance3D = MeshInstance3D.new()
	emitter_node.name = "EmitterCrystal"
	emitter_node.mesh = _finalize_mesh(emitter_mesh)
	emitter_node.position = Vector3(0.0, 1.0, 0.0)
	emitter_node.rotation = Vector3(deg_to_rad(45.0), deg_to_rad(45.0), 0.0)
	root.add_child(emitter_node)

	var muzzle: Marker3D = Marker3D.new()
	muzzle.name = "MuzzlePoint"
	muzzle.position = Vector3(0.0, 1.0, 0.0)
	root.add_child(muzzle)

	return root


func _find_island_sandbox() -> IllusionBridgeSandbox:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return null
	return parent_node.get_node_or_null("Island") as IllusionBridgeSandbox


func _tune_camera_framing() -> void:
	if _camera == null:
		return
	# Bias the pivot toward the high deck, leaving headroom at the top
	# landing even when looking back from the south stairs.
	_camera.position = Vector3(0.60, 0.81, 0.0)
	_camera.default_ortho_size = 13.4
	_camera.set_ortho_size(_camera.default_ortho_size)


func _upgrade_environment_and_lighting() -> void:
	var world_env: WorldEnvironment = _island.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment.duplicate() as Environment
		if env != null:
			var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
			sky_mat.sky_top_color = Color(0.12, 0.42, 0.54, 1.0)
			sky_mat.sky_horizon_color = Color(0.45, 0.72, 0.74, 1.0)
			sky_mat.ground_bottom_color = Color(0.04, 0.16, 0.25, 1.0)
			sky_mat.ground_horizon_color = Color(0.11, 0.34, 0.43, 1.0)
			var new_sky: Sky = Sky.new()
			new_sky.sky_material = sky_mat
			env.sky = new_sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.68, 0.83, 0.87, 1.0)
			env.ambient_light_energy = 0.34
			env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
			env.tonemap_exposure = 0.84
			world_env.environment = env

	var sun: DirectionalLight3D = _island.get_node_or_null("SunLight") as DirectionalLight3D
	if sun != null:
		sun.light_color = Color(1.0, 0.94, 0.84, 1.0)
		sun.light_energy = 0.90
		sun.shadow_enabled = true
		sun.shadow_blur = 2.0
		sun.shadow_bias = 0.03
		sun.shadow_normal_bias = 0.35
		sun.shadow_opacity = 0.68
		sun.rotation_degrees = Vector3(-51.0, -45.0, 0.0)
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 44.0

	# Soft cool lagoon bounce fill light (shadowless) for rich architectural shadow tint
	var fill_light: DirectionalLight3D = DirectionalLight3D.new()
	fill_light.name = "LagoonFillLight"
	fill_light.light_color = Color(0.42, 0.72, 0.82, 1.0)
	fill_light.light_energy = 0.18
	fill_light.shadow_enabled = false
	fill_light.rotation_degrees = Vector3(-28.0, -145.0, 0.0)
	_decor_root.add_child(fill_light)


func _upgrade_sea_plane() -> void:
	var sea: MeshInstance3D = _island.get_node_or_null("Architecture/SeaPlane") as MeshInstance3D
	if sea == null:
		return
	sea.visible = false

	# Bake 2D shoreline SDF from Monument piers, submerged shelves, detour stairs, corals, buoys & roadside pad stilts
	# Only masonry touching the sea generates foam. Stairs and deck
	# spans should leave open water under their arches.
	var sdf_boxes: Array[Rect2] = []
	var sdf_circles: Array[Vector3] = [
		# Coastal coral reefs
		Vector3(-3.35, 0.72, 0.35),
		Vector3(-1.35, -1.65, 0.35),
		Vector3(3.85, 0.55, 0.35),
		Vector3(2.25, -4.75, 0.35),
		Vector3(3.65, 2.75, 0.35),
		# Fixed event tower pad support stilts (buoys intentionally omitted from large island SDF
		# so they keep delicate waterline foam & fine rings instead of thick island surf halos)
		Vector3(-3.35, -1.85, 0.36),
		Vector3(1.30, 0.62, 0.36),
		Vector3(1.40, -2.60, 0.36),
		Vector3(-3.70, 2.75, 0.36),
		Vector3(4.40, -0.30, 0.36),
	]
	for pier: Vector3 in LOWER_PIERS + HIGH_PIERS + STAIR_PIERS:
		sdf_circles.append(Vector3(pier.x, pier.z, 0.365))
	var coast_tex: ImageTexture = OceanSdfHelper.bake(sdf_boxes, sdf_circles, 16.0, 8.0, 128)

	var sea_mat: ShaderMaterial = ShaderMaterial.new()
	sea_mat.shader = OceanShader
	sea_mat.set_shader_parameter("coast_sdf", coast_tex)
	sea_mat.set_shader_parameter("sdf_bounds_half", 16.0)
	sea_mat.set_shader_parameter("sdf_max_dist", 8.0)
	sea_mat.set_shader_parameter("use_coast_sdf", 1.0)
	sea_mat.set_shader_parameter("island_center", Vector2(-0.35, 0.0))
	sea_mat.set_shader_parameter("deep_radius", 13.0)
	sea_mat.set_shader_parameter("night_mix", 0.0)
	sea_mat.set_shader_parameter("day_shallow", Color(0.28, 0.78, 0.69, 1.0))
	sea_mat.set_shader_parameter("day_shoal_mid", Color(0.17, 0.62, 0.65, 1.0))
	sea_mat.set_shader_parameter("day_mid", Color(0.115, 0.49, 0.60, 1.0))
	sea_mat.set_shader_parameter("day_deep", Color(0.095, 0.396, 0.541, 1.0))
	sea_mat.set_shader_parameter("day_edge", Color(0.071, 0.298, 0.447, 1.0))
	sea_mat.set_shader_parameter("buoy_0", Vector3(-6.4, -3.4, 0.26))
	sea_mat.set_shader_parameter("buoy_1", Vector3(6.2, 3.8, 0.26))
	sea_mat.set_shader_parameter("buoy_2", Vector3(-6.2, 3.6, 0.26))

	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(68.0, 68.0)
	plane.subdivide_width = 56
	plane.subdivide_depth = 56
	plane.material = sea_mat

	var stylized_sea: MeshInstance3D = MeshInstance3D.new()
	stylized_sea.name = "StylizedSeaPlane"
	stylized_sea.mesh = _finalize_mesh(plane)
	stylized_sea.position = sea.position
	_decor_root.add_child(stylized_sea)


func _upgrade_existing_architecture() -> void:
	var arch: Node3D = _island.get_node_or_null("Architecture") as Node3D
	if arch == null:
		return

	_set_mesh_material(arch.get_node_or_null("LowerEastWalkway") as MeshInstance3D, _mat_lower_stone)
	_set_mesh_material(arch.get_node_or_null("LowerNorthWalkway") as MeshInstance3D, _mat_lower_stone)
	_set_mesh_material(arch.get_node_or_null("UpperAlphaWalkway") as MeshInstance3D, _mat_upper_stone)
	_set_mesh_material(arch.get_node_or_null("UpperEastSpine") as MeshInstance3D, _mat_upper_stone)
	_set_mesh_material(arch.get_node_or_null("UpperBetaWalkway") as MeshInstance3D, _mat_upper_stone)

	var detour_group: Node3D = arch.get_node_or_null("BaselineDetourStairs") as Node3D
	if detour_group != null:
		for child: Node in detour_group.get_children():
			var mi: MeshInstance3D = child as MeshInstance3D
			if mi != null:
				_set_mesh_material(mi, _mat_detour_stone)

	# Hide plain Phase 1 flat spawn/core discs so our sculpted landmarks replace them cleanly.
	var old_spawn_pad: Node3D = arch.get_node_or_null("SpawnWestPad") as Node3D
	if old_spawn_pad != null:
		old_spawn_pad.visible = false
	var old_core_pad: Node3D = arch.get_node_or_null("StarCorePedestal") as Node3D
	if old_core_pad != null:
		old_core_pad.visible = false


## A pier is placed at every turn and at the top and bottom of both
## flights. Horizontal bays share the same supports and waterline as the SDF.
func _pier(parent: Node3D, point: Vector3, facing: StandardMaterial3D) -> void:
	var pier := Node3D.new()
	pier.name = "StonePier"
	pier.position = point
	parent.add_child(pier)
	var body := _mat_lower_shadow if facing == _mat_lower_stone else _mat_upper_shadow
	var foot := -1.6 - point.y
	var h := -0.59 - foot
	_add_cylinder(pier, "Shaft", 0.222, 0.27, h, 10, Vector3.UP * (foot + 0.5 * h), body)
	_add_cylinder(pier, "Bell", 0.465, 0.267, 0.475, 8, Vector3.DOWN * 0.65, facing)
	_add_cylinder(pier, "Neck", 0.331, 0.28, 0.102, 10, Vector3.DOWN * 0.908, _mat_ivory_alt)
	_add_cylinder(pier, "Cuff", 0.291, 0.291, 0.066, 10, Vector3.DOWN * 0.987, _mat_gold_soft)
	if point.y > 0.8:
		_add_cylinder(pier, "Belt", 0.261, 0.261, 0.067, 10, Vector3.DOWN * 1.43, _mat_gold_soft)
		_add_cylinder(pier, "Flare", 0.31, 0.245, 0.30, 10, Vector3.DOWN * 1.195, facing)
		_add_cylinder(pier, "Crown", 0.318, 0.316, 0.08, 10, Vector3.DOWN * 1.070, _mat_ivory)
	_add_cylinder(pier, "Foot", 0.315, 0.405, 0.24, 10, Vector3.UP * foot, facing)
	_add_cylinder(pier, "Skirt", 0.305, 0.335, 0.064, 10, Vector3.UP * (foot + 0.134), _mat_cream_trim)


func _arch(parent: Node3D, a: Vector3, b: Vector3, facing: StandardMaterial3D) -> void:
	var bridge := Node3D.new()
	bridge.name = "Arch"
	bridge.position = (a + b) * 0.5
	bridge.rotation.y = atan2(a.z - b.z, b.x - a.x)
	parent.add_child(bridge)
	var half := a.distance_to(b) * 0.5 - 0.08
	# A curved intrados and a narrow stone moulding replace the solid block
	# below the deck. The ends disappear inside the pier capitals.
	var fall := minf(0.58, half * 0.72)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(facing)
	var previous := Vector3(-half, -0.685 - fall, 0.223)
	for i: int in range(1, 11):
		var t := PI * float(i) / 10.0
		var radius := sin(t)
		var p := Vector3(-half * cos(t), -0.685 - fall * (1.0 - radius), 0.223 + 0.13 * radius)
		var front := Vector3(0, 0, p.z * 2.0)
		var prev_front := Vector3(0, 0, previous.z * 2.0)
		var top_a := Vector3(previous.x, -0.38, previous.z)
		var top_b := Vector3(p.x, -0.38, p.z)
		_quad(surface, top_a, top_b, p, previous)
		_quad(surface, top_b - front, top_a - prev_front, previous - prev_front, p - front)
		_quad(surface, previous, p, p - front, previous - prev_front)
		if i == 1:
			_quad(surface, top_a - prev_front, top_a, previous, previous - prev_front)
		if i == 10:
			_quad(surface, top_b, top_b - front, p - front, p)
		previous = p
	var voussoir := MeshInstance3D.new()
	voussoir.name = "Vault"
	voussoir.mesh = surface.commit()
	bridge.add_child(voussoir)
	_add_box(bridge, "Keystone", Vector3(0.128, 0.305, 0.73), Vector3.DOWN * 0.57, _mat_gold_soft)


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	surface.set_normal((c - a).cross(b - a).normalized())
	for vertex: Vector3 in [a, b, c, a, c, d]:
		surface.add_vertex(vertex)


func _build_foundations_and_sea_shelf() -> void:
	var root := Node3D.new()
	root.name = "Foundations"
	_decor_root.add_child(root)
	var detour := _island.get_node("Architecture/BaselineDetourStairs") as Node3D
	# Keep the original collision-free walking planes. Only thin the
	# decorative blocks below y=0 and y=2, leaving the diagnostic scene intact.
	for path: String in ["LowerEastWalkway", "LowerNorthWalkway", "UpperAlphaWalkway",
			"UpperEastSpine", "UpperBetaWalkway", "BaselineDetourStairs/DetourSouthRun",
			"BaselineDetourStairs/DetourUpperConnector"]:
		var road := _island.get_node("Architecture/" + path) as MeshInstance3D
		var deck := road.position + Vector3.UP * 0.5
		var extent := road.get_aabb().size
		road.scale.y = 0.375
		road.position = deck - Vector3.UP * 0.1875
		var parent := detour if road.get_parent() == detour else root
		var lip := Vector3(extent.x - 0.04, 0.068, extent.z - 0.04)
		_add_box(parent, road.name + "Lip", lip, deck - Vector3.UP * 0.40, _mat_cream_trim)
		var band := Vector3(extent.x + 0.035, 0.065, extent.z + 0.035)
		_add_box(parent, road.name + "Band", band, deck - Vector3.UP * 0.090, _mat_ivory_alt)

	for p: Vector3 in LOWER_PIERS:
		_pier(root, p, _mat_lower_stone)
	for p: Vector3 in HIGH_PIERS:
		_pier(root, p, _mat_upper_stone)
	for p: Vector3 in STAIR_PIERS:
		_pier(detour, p, _mat_upper_stone if p.y > 1.5 else _mat_detour_stone)
	_arch(root, LOWER_PIERS[0], LOWER_PIERS[1], _mat_lower_stone)
	_arch(detour, LOWER_PIERS[1], STAIR_PIERS[0], _mat_detour_stone)
	_arch(detour, STAIR_PIERS[0], STAIR_PIERS[1], _mat_detour_stone)
	for i: int in range(1, HIGH_PIERS.size()):
		_arch(root, HIGH_PIERS[i - 1], HIGH_PIERS[i], _mat_upper_stone)
	_arch(detour, HIGH_PIERS[1], STAIR_PIERS[3], _mat_upper_stone)


func _build_flagstones_and_stair_treads() -> void:
	var paving_root: Node3D = Node3D.new()
	paving_root.name = "Flagstones"
	_decor_root.add_child(paving_root)

	# Lower terrace flagstones (y = 0.0 -> slab center at 0.011)
	var lower_tiles: Array[Vector3] = [
		Vector3(-4.0, 0.0, 0.0),
		Vector3(-3.0, 0.0, 0.0),
		Vector3(-2.0, 0.0, 0.0),
		Vector3(-1.0, 0.0, 0.0),
		Vector3(-2.0, 0.0, -1.0),
	]
	for i: int in range(lower_tiles.size()):
		var p: Vector3 = lower_tiles[i]
		var mat: StandardMaterial3D = _mat_ivory if (i % 2 == 0) else _mat_ivory_alt
		_add_box(paving_root, "LowerSlab%d" % i, Vector3(0.84, 0.022, 0.84), p + Vector3(0.0, 0.011, 0.0), mat)

	# Upper terrace flagstones (y = 2.0 -> slab center at 2.011)
	var upper_tiles: Array[Vector3] = [
		Vector3(2.0, 2.0, 2.0),
		Vector3(3.0, 2.0, 2.0),
		Vector3(3.0, 2.0, 1.0),
		Vector3(3.0, 2.0, 0.0),
		Vector3(3.0, 2.0, -1.0),
		Vector3(3.0, 2.0, -2.0),
		Vector3(3.0, 2.0, -3.0),
		Vector3(3.0, 2.0, -4.0),
		Vector3(2.0, 2.0, -4.0),
		Vector3(1.0, 2.0, -4.0),
		Vector3(0.0, 2.0, -4.0),
	]
	for i: int in range(upper_tiles.size()):
		var p: Vector3 = upper_tiles[i]
		var mat: StandardMaterial3D = _mat_ivory if (i % 2 == 0) else _mat_ivory_alt
		_add_box(paving_root, "UpperSlab%d" % i, Vector3(0.84, 0.022, 0.84), p + Vector3(0.0, 0.011, 0.0), mat)

	# Delicate outer walkway curbs along non-junction edges (kept slim at height 0.045)
	_add_box(paving_root, "CurbLowerWestN", Vector3(1.85, 0.045, 0.06), Vector3(-3.45, 0.022, -0.46), _mat_cream_trim)
	_add_box(paving_root, "CurbUpperSpineE", Vector3(0.06, 0.045, 6.8), Vector3(3.46, 2.022, -1.0), _mat_cream_trim)
	_add_box(paving_root, "CurbUpperBetaN", Vector3(3.85, 0.045, 0.06), Vector3(1.5, 2.022, -4.46), _mat_cream_trim)

	# Attach refined Monument Valley detour stairs & landings inside BaselineDetourStairs
	# (hide only the raw block steps DetourStep1..10 & DetourUpperCorner in defense_sandbox while
	# preserving all node names, IDs, and illusion_bridge_sandbox.tscn untouched for Phase 1 tests!).
	var detour_group: Node3D = _island.get_node_or_null("Architecture/BaselineDetourStairs") as Node3D
	if detour_group == null:
		return
	for child: Node in detour_group.get_children():
		if child is MeshInstance3D and (child.name.begins_with("DetourStep") or child.name == "DetourUpperCorner"):
			(child as MeshInstance3D).visible = false

	var detour_art: Node3D = Node3D.new()
	detour_art.name = "DetourArtCaps"
	detour_group.add_child(detour_art)

	# South run flagstones (X = -2, Z = 1, 2, 3, 4)
	for z_val: float in [1.0, 2.0, 3.0, 4.0]:
		_add_box(detour_art, "DetourSouthSlab_%d" % int(z_val), Vector3(0.84, 0.022, 0.84), Vector3(-2.0, 0.011, z_val), _mat_ivory if int(z_val) % 2 == 0 else _mat_ivory_alt)

	# Each landing carries the flight on a stepped capital. The return
	# stair remains one continuous stone colour across the change of level.
	for point: Vector3 in [Vector3(1, 1, 4), Vector3(3, 2, 4)]:
		var upper := point.y > 1.0
		var tag := "UpperCorner" if upper else "MidLanding"
		var facing := _mat_upper_stone if upper else _mat_detour_stone
		_add_box(detour_art, tag + "Body", Vector3(1, 0.46, 1), point - Vector3.UP * 0.23, facing)
		_add_box(detour_art, tag + "Slab", Vector3(0.87, 0.022, 0.87), point + Vector3.UP * 0.011, _mat_ivory)
		_add_box(detour_art, tag + "Neck", Vector3(0.94, 0.065, 0.94), point - Vector3.UP * 0.48, _mat_cream_trim)
		_add_box(detour_art, tag + "Band", Vector3(1.035, 0.065, 1.035), point - Vector3.UP * 0.09, _mat_ivory_alt)

	var flight := StairFlight.new(_mat_upper_shadow, _mat_upper_stone, _mat_detour_tread, _mat_ivory, _mat_ivory_alt)
	flight.build(detour_art, "ClimbLow", Vector3(-2, 0, 4), Vector3(1, 1, 4), 8, 1.0, 0.5, true)
	flight.build(detour_art, "ClimbHigh", Vector3(1, 1, 4), Vector3(3, 2, 4), 8, 1.0, 0.5, true)

	_add_box(detour_art, "DetourUpperConnSlab", Vector3(0.84, 0.022, 0.84), Vector3(3.0, 2.011, 3.0), _mat_ivory)


func _build_bridgeheads_and_alignment_cues() -> void:
	var bh_root: Node3D = Node3D.new()
	bh_root.name = "Bridgeheads"
	_decor_root.add_child(bh_root)

	# Upgrade seam patch material on both BridgeAnchorPairs to satin golden stone (zero harsh glare)
	for pair: BridgeAnchorPair in _island.get_bridge_pairs():
		var seam_mesh: MeshInstance3D = pair.get_node_or_null("SeamPatchMesh") as MeshInstance3D
		if seam_mesh != null:
			var refined_seam: BoxMesh = BoxMesh.new()
			refined_seam.size = Vector3(0.92, 0.024, 0.22)
			refined_seam.material = _q0_cue_mat if pair.pair_id == &"bridge_alpha_q0" else _q1_cue_mat
			seam_mesh.mesh = _finalize_mesh(refined_seam)

	# Q0 BridgeAlphaQ0 lips: 101 (-0.5, 0, 0) & 201 (1.5, 2, 2), road forward +X
	_build_single_bridgehead(bh_root, "AlphaLowerLip", Vector3(-0.5, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), -1.0, _q0_cue_mat)
	_build_single_bridgehead(bh_root, "AlphaUpperLip", Vector3(1.5, 2.0, 2.0), Vector3(1.0, 0.0, 0.0), 1.0, _q0_cue_mat)

	# Q1 BridgeBetaQ1 lips: 102 (-2, 0, -1.5) & 202 (0, 2, -3.5), road forward -Z
	_build_single_bridgehead(bh_root, "BetaLowerLip", Vector3(-2.0, 0.0, -1.5), Vector3(0.0, 0.0, -1.0), -1.0, _q1_cue_mat)
	_build_single_bridgehead(bh_root, "BetaUpperLip", Vector3(0.0, 2.0, -3.5), Vector3(0.0, 0.0, -1.0), 1.0, _q1_cue_mat)


func _build_single_bridgehead(parent_node: Node3D, node_name: String, lip_pos: Vector3,
		road_forward: Vector3, inward_sign: float, cue_mat: StandardMaterial3D) -> void:
	var holder: Node3D = Node3D.new()
	holder.name = node_name
	var fwd: Vector3 = road_forward.normalized()
	var right_vec: Vector3 = Vector3.UP.cross(fwd).normalized()
	holder.transform = Transform3D(Basis(right_vec, Vector3.UP, fwd), lip_pos)
	parent_node.add_child(holder)

	# Twin low carved cheek bollards at outer lip edges (x = +-0.44), leaving roadway center wide open
	for side: float in [-1.0, 1.0]:
		var side_tag: String = "L" if side < 0.0 else "R"
		var bx: float = side * 0.44
		var bz: float = inward_sign * 0.07
		_add_box(holder, "BollardBase_%s" % side_tag, Vector3(0.12, 0.16, 0.13), Vector3(bx, 0.08, bz), _mat_pad_inlay)
		_add_box(holder, "BollardGem_%s" % side_tag, Vector3(0.085, 0.07, 0.085), Vector3(bx, 0.19, bz), cue_mat)

	# Flush golden threshold bar + directional chevron strip tucked inside the roadway lip
	_add_box(holder, "LipThreshold", Vector3(0.78, 0.016, 0.065), Vector3(0.0, 0.016, inward_sign * 0.045), cue_mat)
	_add_box(holder, "ChevronL", Vector3(0.21, 0.016, 0.052), Vector3(-0.075, 0.016, inward_sign * 0.24), cue_mat, Vector3(0.0, deg_to_rad(-35.0), 0.0))
	_add_box(holder, "ChevronR", Vector3(0.21, 0.016, 0.052), Vector3(0.075, 0.016, inward_sign * 0.24), cue_mat, Vector3(0.0, deg_to_rad(35.0), 0.0))


func _build_spawn_portal_and_core_sanctuary() -> void:
	# 1. West Spawn Monument Portal Arch at (-4.42, 0.0, 0.0), opening east toward +X
	var portal: Node3D = Node3D.new()
	portal.name = "SpawnWestPortal"
	portal.position = Vector3(-4.0, 0.0, 0.0)
	_decor_root.add_child(portal)

	# Recessed spawn stone medallion flush on the walkway
	_add_cylinder(portal, "SpawnMedallion", 0.36, 0.39, 0.024, 16, Vector3(0.0, 0.012, 0.0), _mat_lower_shadow)
	_add_torus(portal, "SpawnGoldRing", 0.29, 0.33, Vector3(0.0, 0.02, 0.0), Vector3(1.0, 0.35, 1.0), _mat_gold_soft)

	# Twin slender columns on west edge (x = -0.43, z = +-0.44)
	for side: float in [-1.0, 1.0]:
		var tag: String = "N" if side < 0.0 else "S"
		var pz: float = side * 0.44
		_add_box(portal, "ArchBase_%s" % tag, Vector3(0.18, 0.16, 0.18), Vector3(-0.42, 0.08, pz), _mat_ivory)
		_add_cylinder(portal, "ArchColumn_%s" % tag, 0.068, 0.078, 1.12, 8, Vector3(-0.42, 0.72, pz), _mat_ivory_alt)
		_add_box(portal, "ArchCap_%s" % tag, Vector3(0.17, 0.09, 0.17), Vector3(-0.42, 1.31, pz), _mat_cream_trim)

	# Stepped overhead architrave lintel & golden crest
	_add_box(portal, "ArchLintelMain", Vector3(0.20, 0.14, 1.12), Vector3(-0.42, 1.42, 0.0), _mat_ivory)
	_add_box(portal, "ArchLintelTop", Vector3(0.14, 0.09, 0.86), Vector3(-0.42, 1.535, 0.0), _mat_coral)
	_add_box(portal, "ArchGoldCrest", Vector3(0.10, 0.12, 0.10), Vector3(-0.42, 1.66, 0.0), _mat_gold, Vector3(deg_to_rad(45.0), 0.0, 0.0))

	# Subtle glowing abyssal portal veil plane behind the spawn point (x = -0.44)
	var veil_mesh: BoxMesh = BoxMesh.new()
	veil_mesh.material = _mat_portal_veil
	veil_mesh.size = Vector3(0.035, 1.16, 0.68)
	var veil_node: MeshInstance3D = MeshInstance3D.new()
	veil_node.name = "PortalVeil"
	veil_node.mesh = _finalize_mesh(veil_mesh)
	veil_node.position = Vector3(-0.44, 0.66, 0.0)
	portal.add_child(veil_node)
	_portal_veil_node = veil_node

	# 2. Star Core Astrolabe Sanctuary at (3.0, 2.0, 0.0)
	var shrine: Node3D = Node3D.new()
	shrine.name = "StarCoreSanctuary"
	shrine.position = Vector3(3.0, 2.0, 0.0)
	_decor_root.add_child(shrine)

	_add_cylinder(shrine, "ShrinePlinth", 0.42, 0.46, 0.06, 8, Vector3(0.0, 0.03, 0.0), _mat_pad_inlay)
	_add_torus(shrine, "ShrineGoldRim", 0.36, 0.415, Vector3(0.0, 0.064, 0.0), Vector3(1.0, 0.45, 1.0), _mat_gold)

	# Low corner plinth beads keeping arrival sightlines 100% open across all four quadrants
	for i: int in range(4):
		var angle: float = float(i) * (PI * 0.5) + PI * 0.25
		_add_box(shrine, "ShrineCornerStud%d" % i, Vector3(0.065, 0.07, 0.065),
			Vector3(cos(angle) * 0.41, 0.075, sin(angle) * 0.41), _mat_gold)

	# Elevated astrolabe rings & star crystal (center y = +1.42 above road) so arriving monsters
	# up to height ~0.9 pass cleanly underneath without visual occlusion in Q0..Q3.
	var ring_outer: MeshInstance3D = _add_torus(shrine, "AstrolabeOuter", 0.345, 0.38, Vector3(0.0, 1.42, 0.0), Vector3.ONE, _mat_gold)
	ring_outer.rotation = Vector3(deg_to_rad(62.0), 0.0, deg_to_rad(18.0))
	_core_ring_outer = ring_outer

	var ring_inner: MeshInstance3D = _add_torus(shrine, "AstrolabeInner", 0.245, 0.275, Vector3(0.0, 1.42, 0.0), Vector3.ONE, _mat_gold_soft)
	ring_inner.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(25.0), 0.0)
	_core_ring_inner = ring_inner

	# Refine existing StarCoreCrystal into a faceted luminous diamond cluster at y = 3.42
	var crystal: MeshInstance3D = _island.get_node_or_null("Architecture/StarCoreCrystal") as MeshInstance3D
	if crystal != null:
		var diamond: BoxMesh = BoxMesh.new()
		diamond.size = Vector3(0.32, 0.48, 0.32)
		diamond.material = _mat_core_crystal
		crystal.mesh = _finalize_mesh(diamond)
		crystal.rotation = Vector3(deg_to_rad(35.0), deg_to_rad(45.0), deg_to_rad(35.0))
		crystal.position = Vector3(3.0, 3.42, 0.0)
		_core_crystal_node = crystal
		_core_base_y = 3.42


func _build_coastal_corals_and_buoys() -> void:
	var coast_root: Node3D = Node3D.new()
	coast_root.name = "CoastalAccents"
	_decor_root.add_child(coast_root)

	# Low-poly sculptural coral clusters tucked strictly at submerged sea-shelf waterlines (y <= -1.05)
	var coral_spots: Array[Vector3] = [
		Vector3(-3.35, -1.48, 0.72),
		Vector3(-1.35, -1.48, -1.65),
		Vector3(3.85, -1.48, 0.55),
		Vector3(2.25, -1.48, -4.75),
		Vector3(3.65, -1.48, 2.75),
	]
	for i: int in range(coral_spots.size()):
		var cluster: Node3D = Node3D.new()
		cluster.name = "CoralCluster%d" % i
		cluster.position = coral_spots[i]
		cluster.rotation.y = float(i) * 1.25
		coast_root.add_child(cluster)

		var mat_main: StandardMaterial3D = _mat_coral if (i % 2 == 0) else _mat_coral_light
		var mat_sub: StandardMaterial3D = _mat_coral_light if (i % 2 == 0) else _mat_coral
		_add_cylinder(cluster, "ReefBase", 0.22, 0.32, 0.30, 10, Vector3(0.0, -0.14, 0.0), _mat_sea_shelf)
		_add_cylinder(cluster, "BranchA", 0.045, 0.09, 0.34, 7, Vector3(0.0, 0.14, 0.0), mat_main, Vector3(0.18, 0.0, -0.12))
		_add_cylinder(cluster, "BranchB", 0.04, 0.075, 0.27, 7, Vector3(0.14, 0.11, 0.06), mat_sub, Vector3(-0.22, 0.0, -0.28))
		_add_cylinder(cluster, "BranchC", 0.036, 0.068, 0.24, 7, Vector3(-0.11, 0.09, -0.09), mat_main, Vector3(0.14, 0.0, 0.25))
		# Soft rounded coral bulbs & reef pebbles (strictly underwater/waterline decor)
		var tip_a: MeshInstance3D = _add_sphere(cluster, "CoralBulbA", 0.068, Vector3(-0.04, 0.30, 0.06), mat_main)
		tip_a.scale = Vector3(1.0, 0.9, 1.0)
		var tip_b: MeshInstance3D = _add_sphere(cluster, "CoralBulbB", 0.056, Vector3(0.20, 0.23, 0.01), mat_sub)
		tip_b.scale = Vector3(1.0, 0.9, 1.0)
		var pebble: MeshInstance3D = _add_sphere(cluster, "ReefPebble", 0.11, Vector3(-0.20, -0.06, 0.16), _mat_cream_trim)
		pebble.scale = Vector3(1.25, 0.55, 0.95)

	# Three distant slender golden lagoon marker buoys well outside the island/pad & HUD tray footprint
	var buoy_positions: Array[Vector3] = [
		Vector3(-6.4, -1.56, -3.4),
		Vector3(6.2, -1.56, 3.8),
		Vector3(-6.2, -1.56, 3.6),
	]
	if _mat_buoy_ripple == null:
		_mat_buoy_ripple = StandardMaterial3D.new()
		_mat_buoy_ripple.albedo_color = Color(0.90, 0.98, 0.95, 0.60)
		_mat_buoy_ripple.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_buoy_ripple.roughness = 0.85
		_mat_buoy_ripple.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for i: int in range(buoy_positions.size()):
		var buoy: Node3D = Node3D.new()
		buoy.name = "LagoonBuoy%d" % i
		buoy.position = buoy_positions[i]
		coast_root.add_child(buoy)
		_add_cylinder(buoy, "FloatBase", 0.22, 0.26, 0.24, 12, Vector3(0.0, -0.02, 0.0), _mat_ivory)
		_add_torus(buoy, "FloatCollar", 0.19, 0.245, Vector3(0.0, 0.075, 0.0), Vector3(1.0, 0.55, 1.0), _mat_cream_trim)
		_add_cylinder(buoy, "Spire", 0.026, 0.05, 0.40, 8, Vector3(0.0, 0.30, 0.0), _mat_gold_soft)
		_add_sphere(buoy, "Lantern", 0.078, Vector3(0.0, 0.56, 0.0), _mat_gold)
		_buoy_nodes.append(buoy)
		_buoy_base_ys.append(buoy_positions[i].y)

		# Delicate fine water ripple ring anchored at sea level around each distant buoy
		var ring: MeshInstance3D = _add_torus(coast_root, "BuoyRippleRing%d" % i, 0.35, 0.382,
			Vector3(buoy_positions[i].x, -1.568, buoy_positions[i].z), Vector3(1.0, 0.16, 1.0), _mat_buoy_ripple)
		_buoy_rings.append(ring)


func _connect_runtime_signals() -> void:
	if _camera != null:
		_camera.view_preview_updated.connect(_on_camera_preview_updated)
		_camera.view_snapped.connect(_on_camera_view_snapped)
	if _island != null:
		_island.sandbox_view_evaluated.connect(_on_sandbox_view_evaluated)
	if _nav_controller != null and is_instance_valid(_nav_controller):
		var spawn_cb: Callable = Callable(self, "_on_unit_spawned")
		if _nav_controller.has_signal("unit_spawned") and not _nav_controller.is_connected("unit_spawned", spawn_cb):
			_nav_controller.connect("unit_spawned", spawn_cb)
		var refresh_cb: Callable = Callable(self, "_on_graph_refreshed")
		if _nav_controller.has_signal("graph_refreshed") and not _nav_controller.is_connected("graph_refreshed", refresh_cb):
			_nav_controller.connect("graph_refreshed", refresh_cb)


func _on_camera_preview_updated(yaw_deg: float, _nearest_quadrant: int, _revision: int) -> void:
	if _camera.is_inspecting_stairs():
		_q0_alignment_target = 0.0
		_q1_alignment_target = 0.0
		return
	var diff_q0: float = absf(_angle_diff_deg(yaw_deg, 45.0))
	var diff_q1: float = absf(_angle_diff_deg(yaw_deg, 135.0))
	_q0_alignment_target = clampf(1.0 - diff_q0 / 28.0, 0.0, 0.85)
	_q1_alignment_target = clampf(1.0 - diff_q1 / 28.0, 0.0, 0.85)


func _on_camera_view_snapped(_quadrant: int, _revision: int) -> void:
	_sync_alignment_targets()


func _on_sandbox_view_evaluated(_quadrant: int, _revision: int, _decision: Dictionary) -> void:
	_sync_alignment_targets()


func _on_graph_refreshed(_decision: Dictionary) -> void:
	_sync_alignment_targets()


func _sync_alignment_targets() -> void:
	if _island == null:
		return
	var q0_active: bool = false
	var q1_active: bool = false
	for pair: BridgeAnchorPair in _island.get_bridge_pairs():
		if pair.pair_id == &"bridge_alpha_q0":
			q0_active = pair.is_bridge_visual_active()
		elif pair.pair_id == &"bridge_beta_q1":
			q1_active = pair.is_bridge_visual_active()
	_q0_alignment_target = 1.0 if q0_active else 0.0
	_q1_alignment_target = 1.0 if q1_active else 0.0


func _on_unit_spawned(unit: Node3D) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	_ensure_monster_resources()

	# Preserve the exact `UnitVisual` node name and never mutate its position or rotation.
	var visual_root: Node3D = unit.get_node_or_null("UnitVisual") as Node3D
	if visual_root == null:
		visual_root = Node3D.new()
		visual_root.name = "UnitVisual"
		unit.add_child(visual_root)
	else:
		for child: Node in visual_root.get_children():
			visual_root.remove_child(child)
			child.queue_free()

	var rig: MonsterWalkRig = WalkRigScript.new()
	rig.name = "Rig"
	visual_root.add_child(rig)

	# Ground contact shadow disc flush at y = 0.012
	var shadow_disc: MeshInstance3D = MeshInstance3D.new()
	shadow_disc.name = "ShadowDisc"
	shadow_disc.mesh = _monster_shadow_mesh
	shadow_disc.position = Vector3(0.0, 0.012, 0.0)
	rig.add_child(shadow_disc)

	# Articulated stepping feet (alternating stride in MonsterWalkRig)
	var left_foot: MeshInstance3D = MeshInstance3D.new()
	left_foot.name = "LeftFoot"
	left_foot.mesh = _monster_foot_mesh
	left_foot.position = Vector3(-0.095, 0.052, 0.0)
	left_foot.scale = Vector3(0.85, 0.72, 1.25)
	rig.add_child(left_foot)

	var right_foot: MeshInstance3D = MeshInstance3D.new()
	right_foot.name = "RightFoot"
	right_foot.mesh = _monster_foot_mesh
	right_foot.position = Vector3(0.095, 0.052, 0.0)
	right_foot.scale = Vector3(0.85, 0.72, 1.25)
	rig.add_child(right_foot)

	# Bobbing & banking torso pivot
	var torso_pivot: Node3D = Node3D.new()
	torso_pivot.name = "TorsoPivot"
	torso_pivot.position = Vector3(0.0, 0.14, 0.0)
	rig.add_child(torso_pivot)

	var cloak: MeshInstance3D = MeshInstance3D.new()
	cloak.name = "CloakBody"
	cloak.mesh = _monster_cloak_mesh
	cloak.position = Vector3(0.0, 0.17, 0.0)
	torso_pivot.add_child(cloak)

	var hem: MeshInstance3D = MeshInstance3D.new()
	hem.name = "GoldHem"
	hem.mesh = _monster_hem_mesh
	hem.position = Vector3(0.0, 0.02, 0.0)
	hem.scale = Vector3(1.0, 0.45, 1.0)
	torso_pivot.add_child(hem)

	# Coral dorsal carapace crest on back (+Z) for strong silhouette from all 4 angles
	var shell_back: MeshInstance3D = MeshInstance3D.new()
	shell_back.name = "ShellBack"
	shell_back.mesh = _monster_shell_mesh
	shell_back.position = Vector3(0.0, 0.19, 0.146)
	shell_back.rotation = Vector3(deg_to_rad(-11.0), 0.0, 0.0)
	torso_pivot.add_child(shell_back)
	for side: float in [-1.0, 1.0]:
		var fin := MeshInstance3D.new()
		fin.name = "FinL" if side < 0 else "FinR"
		fin.position = Vector3(side * 0.143, 0.275, 0)
		fin.rotation.z = side * 0.29
		fin.mesh = _monster_fin_mesh
		torso_pivot.add_child(fin)

	# Head pivot looking slightly into turns
	var head_pivot: Node3D = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 0.36, 0.0)
	torso_pivot.add_child(head_pivot)

	var head_mesh: MeshInstance3D = MeshInstance3D.new()
	head_mesh.name = "HeadHelm"
	head_mesh.mesh = _monster_head_mesh
	head_mesh.position = Vector3(0.0, 0.092, 0.0)
	head_pivot.add_child(head_mesh)

	# Cute dual ear-horns angled slightly back
	for side: float in [-1.0, 1.0]:
		var horn: MeshInstance3D = MeshInstance3D.new()
		horn.name = "Horn_%s" % ("L" if side < 0.0 else "R")
		horn.mesh = _monster_horn_mesh
		horn.position = Vector3(side * 0.116, 0.203, 0.017)
		horn.rotation = Vector3(deg_to_rad(18.0), 0.0, side * deg_to_rad(-22.0))
		head_pivot.add_child(horn)

	# Luminous amber-coral visor facing -Z (forward)
	var visor: MeshInstance3D = MeshInstance3D.new()
	visor.name = "EyeVisor"
	visor.mesh = _monster_visor_mesh
	visor.position = Vector3(0.0, 0.096, -0.108)
	visor.rotation.x = 0.31
	head_pivot.add_child(visor)

	# A hovering lantern sways on the same beat as the runner.
	var crest: MeshInstance3D = MeshInstance3D.new()
	crest.name = "EmberCrest"
	crest.mesh = _monster_crest_mesh
	crest.position = Vector3(0.0, 0.295, 0.0)
	crest.rotation = Vector3(0.0, 0.0, -0.13)
	head_pivot.add_child(crest)

	rig.bind_parts(left_foot, right_foot, torso_pivot, head_pivot, crest)


func _ensure_materials() -> void:
	if _materials_ready:
		return
	_materials_ready = true

	_mat_ivory = _make_matte_mat(Color(0.81, 0.76, 0.67, 1.0), 0.90)
	_mat_ivory_alt = _make_matte_mat(Color(0.74, 0.68, 0.59, 1.0), 0.92)
	_mat_cream_trim = _make_matte_mat(Color(0.70, 0.61, 0.53, 1.0), 0.90)
	_mat_lower_stone = _make_matte_mat(Color(0.80, 0.46, 0.52, 1.0), 0.90)
	_mat_lower_shadow = _make_matte_mat(Color(0.55, 0.31, 0.38, 1.0), 0.92)
	_mat_upper_stone = _make_matte_mat(Color(0.39, 0.65, 0.56, 1.0), 0.88)
	_mat_upper_shadow = _make_matte_mat(Color(0.23, 0.44, 0.42, 1.0), 0.92)
	_mat_detour_stone = _make_matte_mat(Color(0.69, 0.60, 0.49, 1.0), 0.90)
	_mat_detour_tread = _make_matte_mat(Color(0.83, 0.76, 0.65, 1.0), 0.88)
	_mat_sea_shelf = _make_matte_mat(Color(0.28, 0.42, 0.46, 1.0), 0.94)
	_mat_pad_inlay = _make_matte_mat(Color(0.16, 0.34, 0.42, 1.0), 0.86)
	_mat_coral = _make_matte_mat(Color(0.84, 0.39, 0.34, 1.0), 0.84)
	_mat_coral_light = _make_matte_mat(Color(0.90, 0.57, 0.47, 1.0), 0.86)

	_mat_gold = StandardMaterial3D.new()
	_mat_gold.albedo_color = Color(0.98, 0.74, 0.20, 1.0)
	_mat_gold.metallic = 0.36
	_mat_gold.roughness = 0.42
	_mat_gold.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_mat_gold.emission_enabled = true
	_mat_gold.emission = Color(0.96, 0.68, 0.14, 1.0)
	_mat_gold.emission_energy_multiplier = 0.32

	_mat_gold_soft = StandardMaterial3D.new()
	_mat_gold_soft.albedo_color = Color(0.78, 0.60, 0.26, 1.0)
	_mat_gold_soft.metallic = 0.28
	_mat_gold_soft.roughness = 0.52

	_mat_portal_veil = StandardMaterial3D.new()
	_mat_portal_veil.albedo_color = Color(0.20, 0.18, 0.48, 0.82)
	_mat_portal_veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_portal_veil.roughness = 0.48
	_mat_portal_veil.emission_enabled = true
	_mat_portal_veil.emission = Color(0.38, 0.28, 0.86, 1.0)
	_mat_portal_veil.emission_energy_multiplier = 0.65

	_mat_core_crystal = StandardMaterial3D.new()
	_mat_core_crystal.albedo_color = Color(0.14, 0.78, 0.98, 1.0)
	_mat_core_crystal.roughness = 0.26
	_mat_core_crystal.metallic = 0.10
	_mat_core_crystal.emission_enabled = true
	_mat_core_crystal.emission = Color(0.12, 0.72, 0.98, 1.0)
	_mat_core_crystal.emission_energy_multiplier = 0.96

	_mat_tower_emitter = StandardMaterial3D.new()
	_mat_tower_emitter.albedo_color = Color(0.16, 0.84, 1.0, 1.0)
	_mat_tower_emitter.roughness = 0.24
	_mat_tower_emitter.emission_enabled = true
	_mat_tower_emitter.emission = Color(0.14, 0.78, 1.0, 1.0)
	_mat_tower_emitter.emission_energy_multiplier = 1.02

	_q0_cue_mat = StandardMaterial3D.new()
	_q0_cue_mat.albedo_color = Color(0.42, 0.34, 0.24, 1.0)
	_q0_cue_mat.metallic = 0.28
	_q0_cue_mat.roughness = 0.50
	_q0_cue_mat.emission_enabled = true
	_q0_cue_mat.emission = Color(1.0, 0.74, 0.18, 1.0)
	_q0_cue_mat.emission_energy_multiplier = 0.04

	_q1_cue_mat = _q0_cue_mat.duplicate() as StandardMaterial3D


func _ensure_monster_resources() -> void:
	if _monster_shadow_mesh != null:
		return
	_ensure_materials()

	var mat_shadow: StandardMaterial3D = _make_matte_mat(Color(0.11, 0.12, 0.20, 0.68), 0.95)
	mat_shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mat_foot: StandardMaterial3D = _make_matte_mat(Color(0.16, 0.15, 0.28, 1.0), 0.78)
	var mat_cloak := _make_matte_mat(Color("#214775"), 0.74)
	var mat_head := _make_matte_mat(Color("#158799"), 0.54)
	var mat_horn: StandardMaterial3D = _make_matte_mat(Color(0.88, 0.82, 0.72, 1.0), 0.72)

	_monster_shadow_mesh = CylinderMesh.new()
	_monster_shadow_mesh.material = mat_shadow
	_monster_shadow_mesh.top_radius = 0.22
	_monster_shadow_mesh.bottom_radius = 0.23
	_monster_shadow_mesh.height = 0.018
	_monster_shadow_mesh.radial_segments = 14

	_monster_foot_mesh = SphereMesh.new()
	_monster_foot_mesh.material = mat_foot
	_monster_foot_mesh.radius = 0.068
	_monster_foot_mesh.height = 0.136
	_monster_foot_mesh.radial_segments = 10
	_monster_foot_mesh.rings = 5

	_monster_cloak_mesh = CylinderMesh.new()
	_monster_cloak_mesh.material = mat_cloak
	_monster_cloak_mesh.top_radius = 0.125
	_monster_cloak_mesh.bottom_radius = 0.205
	_monster_cloak_mesh.height = 0.34
	_monster_cloak_mesh.radial_segments = 10

	_monster_hem_mesh = TorusMesh.new()
	_monster_hem_mesh.material = _mat_gold_soft
	_monster_hem_mesh.inner_radius = 0.175
	_monster_hem_mesh.outer_radius = 0.212
	_monster_hem_mesh.rings = 12
	_monster_hem_mesh.ring_segments = 6

	_monster_shell_mesh = LanternScout.shell()
	_monster_fin_mesh = LanternScout.flipper()
	_monster_visor_mesh = LanternScout.goggles()
	_monster_crest_mesh = LanternScout.beacon()

	_monster_head_mesh = SphereMesh.new()
	_monster_head_mesh.material = mat_head
	_monster_head_mesh.radius = 0.166
	_monster_head_mesh.height = 0.274
	_monster_head_mesh.radial_segments = 12
	_monster_head_mesh.rings = 6

	_monster_horn_mesh = CylinderMesh.new()
	_monster_horn_mesh.material = mat_horn
	_monster_horn_mesh.top_radius = 0.012
	_monster_horn_mesh.bottom_radius = 0.036
	_monster_horn_mesh.height = 0.115
	_monster_horn_mesh.radial_segments = 6

	_finalize_mesh(_monster_shadow_mesh)
	_finalize_mesh(_monster_foot_mesh)
	_finalize_mesh(_monster_cloak_mesh)
	_finalize_mesh(_monster_hem_mesh)
	_finalize_mesh(_monster_head_mesh)
	_finalize_mesh(_monster_horn_mesh)


func _apply_cue_material_intensity(mat: StandardMaterial3D, level: float) -> void:
	if mat == null:
		return
	var t: float = clampf(level, 0.0, 1.0)
	mat.albedo_color = Color(0.42, 0.34, 0.24, 1.0).lerp(Color(1.0, 0.76, 0.20, 1.0), t)
	mat.emission_energy_multiplier = lerpf(0.03, 0.68, t)


func _make_matte_mat(color: Color, rough: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = 0.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return mat


func _finalize_mesh(mesh: PrimitiveMesh) -> PrimitiveMesh:
	# Forces PrimitiveMesh to materialize its surface RID synchronously so headless Dummy
	# MeshStorage never hits a deferred null mesh handle during scene teardown.
	mesh.get_rid()
	return mesh


func _set_mesh_material(mi: MeshInstance3D, mat: Material) -> void:
	if mi == null or mi.mesh == null:
		return
	# Duplicate PrimitiveMesh and assign its material instead of `material_override` on shared
	# scene subresources, avoiding Godot 4.3 headless Dummy MeshStorage null-RID errors on exit.
	if mi.mesh is PrimitiveMesh:
		var cloned: PrimitiveMesh = (mi.mesh as PrimitiveMesh).duplicate() as PrimitiveMesh
		if cloned != null:
			cloned.material = mat
			mi.mesh = _finalize_mesh(cloned)
			return
	mi.material_override = mat


func _add_box(parent_node: Node3D, node_name: String, box_size: Vector3, pos: Vector3,
		mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	mesh.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _finalize_mesh(mesh)
	mi.position = pos
	mi.rotation = rot
	parent_node.add_child(mi)
	return mi


func _add_cylinder(parent_node: Node3D, node_name: String, top_r: float, bot_r: float,
		h: float, segs: int, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = h
	mesh.radial_segments = segs
	mesh.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _finalize_mesh(mesh)
	mi.position = pos
	mi.rotation = rot
	parent_node.add_child(mi)
	return mi


func _add_torus(parent_node: Node3D, node_name: String, inner_r: float, outer_r: float,
		pos: Vector3, scl: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: TorusMesh = TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = 18
	mesh.ring_segments = 8
	mesh.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _finalize_mesh(mesh)
	mi.position = pos
	mi.scale = scl
	parent_node.add_child(mi)
	return mi


func _add_sphere(parent_node: Node3D, node_name: String, rad: float, pos: Vector3,
		mat: Material) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = rad
	mesh.height = rad * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	mesh.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _finalize_mesh(mesh)
	mi.position = pos
	parent_node.add_child(mi)
	return mi


static func _angle_diff_deg(from_deg: float, to_deg: float) -> float:
	return wrapf(to_deg - from_deg + 180.0, 0.0, 360.0) - 180.0
