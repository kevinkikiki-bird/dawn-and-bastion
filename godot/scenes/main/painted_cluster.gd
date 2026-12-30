extends RefCounted
## Bake small rounded parts that move as one into a single vertex-colored
## surface. Build once per asset, then share the mesh across instances.
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var faces := PackedInt32Array()
var sphere: Array


func _init() -> void:
	var base := SphereMesh.new()
	base.radius = 1.0
	base.height = 2.0
	base.radial_segments = 8
	base.rings = 3
	sphere = base.get_mesh_arrays()


func bud(at: Vector3, radii: Vector3, tint: Color, axes := Basis.IDENTITY) -> void:
	var basis := axes * Basis.from_scale(radii)
	var normal := basis.inverse().transposed()
	var offset := vertices.size()
	for v: Vector3 in sphere[Mesh.ARRAY_VERTEX]:
		vertices.append(at + basis * v)
		colors.append(tint)
	for n: Vector3 in sphere[Mesh.ARRAY_NORMAL]:
		normals.append((normal * n).normalized())
	for index: int in sphere[Mesh.ARRAY_INDEX]:
		faces.append(offset + index)


func leaf(start: Vector3, end: Vector3, width: float, tint: Color) -> void:
	var axes := Basis(Quaternion(Vector3.UP, start.direction_to(end)))
	bud((start + end) * 0.5, Vector3(width, start.distance_to(end) * 0.56, width), tint, axes)


func bake(unshaded := false) -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_INDEX] = faces
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.81
	if unshaded:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	result.surface_set_material(0, paint)
	return result
