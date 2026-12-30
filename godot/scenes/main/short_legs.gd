extends RefCounted
## Keep each boot visibly attached across a stride, including when the hips
## bank into a corner. Positions are local to the rig, never the road.
static var _mesh: CylinderMesh
var _left: MeshInstance3D
var _right: MeshInstance3D
var _width: float


func _init(parent: Node3D, width: float) -> void:
	_width = width
	if _mesh == null:
		var fabric := StandardMaterial3D.new()
		fabric.albedo_color = Color("#283040")
		_mesh = CylinderMesh.new()
		_mesh.material = fabric
		_mesh.height = 1.0
		_mesh.top_radius = 1.04
		_mesh.bottom_radius = 0.82
		_mesh.radial_segments = 8
		_mesh.rings = 0
		_mesh.get_rid()
	_left = _leg(parent, "LegL")
	_right = _leg(parent, "LegR")


func _leg(parent: Node3D, tag: String) -> MeshInstance3D:
	var limb := MeshInstance3D.new()
	limb.name = tag
	limb.mesh = _mesh
	parent.add_child(limb)
	return limb


func follow(body: Node3D, left: Node3D, right: Node3D) -> void:
	_span(_left, body.transform, left.position)
	_span(_right, body.transform, right.position)


func _span(limb: Node3D, body: Transform3D, ankle: Vector3) -> void:
	var hip := body * Vector3(ankle.x * 0.78, 0.085, 0)
	var delta := hip - ankle
	var frame := Basis(Quaternion(Vector3.UP, delta.normalized()))
	limb.transform = Transform3D(frame * Basis.from_scale(Vector3(_width, delta.length(), _width)), (hip + ankle) * 0.5)
