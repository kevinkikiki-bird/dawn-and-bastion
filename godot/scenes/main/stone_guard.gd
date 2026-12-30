extends RefCounted
## Reuse the original armor joints and overall dimensions. Each stone block
## gets a broad flat face and a shoulder that catches the island's side light.
static var _shapes: Dictionary = {}


static func dress(rig: Node3D) -> void:
	for part: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		var block := part.mesh as BoxMesh
		if block == null or part.name.begins_with("Visor"):
			continue
		var size := block.size
		if not _shapes.has(size):
			_shapes[size] = _cut(size)
		var paint := block.material
		part.mesh = _shapes[size]
		part.material_override = paint


static func _cut(size: Vector3) -> ArrayMesh:
	# A twice subdivided box has coordinates +/-1 and +/-1/3. The inner
	# vertices mark the flat section. The outer vertices wrap its edges.
	var base := BoxMesh.new()
	base.size = Vector3.ONE * 2
	base.subdivide_depth = 2
	base.subdivide_height = 2
	base.subdivide_width = 2
	var data := base.get_mesh_arrays()
	var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var radius := size[size.min_axis_index()] * 0.22
	var core := size * 0.5 - Vector3.ONE * radius
	for i in verts.size():
		var v := verts[i]
		var normal := v.round().normalized()
		verts[i] = v.sign() * core + normal * radius
		normals[i] = normal
	data[Mesh.ARRAY_VERTEX] = verts
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TANGENT] = null
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return shape
