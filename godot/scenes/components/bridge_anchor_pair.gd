class_name BridgeAnchorPair
extends Node3D
## Paired multi-tier cliff bridgehead anchors for optical-illusion seam validation.
##
## Scene-owned data contract consumed by `res://scripts/illusion/` and `res://scripts/navigation/`:
## - Exposes pre-authored `endpoint_a_id`, `endpoint_b_id`, `allowed_quadrants`,
##   `traversal_cost`, `bridge_width`, and world-space endpoint positions + headings.
## - Separation of judgement & presentation: never mutates navigation directly; only toggles
##   its visual seam patch when `set_bridge_visual_active(active, path_version)` is called.

@export var pair_id: StringName = &"bridge_alpha_q0"
@export var endpoint_a_id: int = 101
@export var endpoint_b_id: int = 201
@export var allowed_quadrants: Array[int] = [0]
@export var traversal_cost: float = 1.0
@export var bridge_width: float = 1.0
@export var endpoint_a_local_pos: Vector3 = Vector3(-0.5, 0.0, 0.0)
@export var endpoint_b_local_pos: Vector3 = Vector3(1.5, 2.0, 2.0)
@export var road_forward_dir: Vector3 = Vector3(1.0, 0.0, 0.0)

@onready var _anchor_a: Marker3D = $AnchorA
@onready var _anchor_b: Marker3D = $AnchorB
@onready var _seam_patch_mesh: MeshInstance3D = $SeamPatchMesh

var _visual_active: bool = false
var _active_path_version: int = 0


func _ready() -> void:
	_sync_anchor_transforms()
	set_bridge_visual_active(false, 0)


func _sync_anchor_transforms() -> void:
	var dir_norm: Vector3 = road_forward_dir.normalized() if road_forward_dir.length_squared() > 0.0001 else Vector3.RIGHT
	var up_vec: Vector3 = Vector3.UP
	var right_vec: Vector3 = up_vec.cross(dir_norm).normalized()
	if right_vec.length_squared() < 0.0001:
		right_vec = Vector3.RIGHT
	var basis_aligned: Basis = Basis(right_vec, up_vec, dir_norm)

	if _anchor_a != null:
		_anchor_a.transform = Transform3D(basis_aligned, endpoint_a_local_pos)
	if _anchor_b != null:
		_anchor_b.transform = Transform3D(basis_aligned, endpoint_b_local_pos)
	if _seam_patch_mesh != null:
		# Place seam cover flush on the nearer/upper anchor lip so it masks 1px sub-pixel cracks
		# without claiming to override opaque pillar depth buffers.
		_seam_patch_mesh.transform = Transform3D(basis_aligned, endpoint_b_local_pos + Vector3(0.0, 0.012, 0.0))


func get_anchor_a_global_pos() -> Vector3:
	return _anchor_a.global_position if _anchor_a != null else to_global(endpoint_a_local_pos)


func get_anchor_b_global_pos() -> Vector3:
	return _anchor_b.global_position if _anchor_b != null else to_global(endpoint_b_local_pos)


func get_road_forward_global() -> Vector3:
	var world_dir: Vector3 = global_transform.basis * road_forward_dir
	return world_dir.normalized() if world_dir.length_squared() > 0.0001 else Vector3.RIGHT


func set_bridge_visual_active(active: bool, path_version: int = 0) -> void:
	_visual_active = active
	_active_path_version = path_version
	if _seam_patch_mesh != null:
		_seam_patch_mesh.visible = active


func is_bridge_visual_active() -> bool:
	return _visual_active


func get_active_path_version() -> int:
	return _active_path_version


func get_pair_descriptor() -> Dictionary:
	return {
		"pair_id": pair_id,
		"endpoint_a_id": endpoint_a_id,
		"endpoint_b_id": endpoint_b_id,
		"allowed_quadrants": allowed_quadrants.duplicate(),
		"traversal_cost": traversal_cost,
		"bridge_width": bridge_width,
		"anchor_a_pos": get_anchor_a_global_pos(),
		"anchor_b_pos": get_anchor_b_global_pos(),
		"forward_a": get_road_forward_global(),
		"forward_b": get_road_forward_global(),
		"is_active": _visual_active,
		"active_path_version": _active_path_version,
	}
