extends Node
## Keep a committed unit readable behind an upper road. Only the portion
## covered by masonry gets the treatment. Moving the unit would make it
## appear to have changed lanes when the player turns the camera.
const Mask = preload("res://scripts/defense/underpass.gdshader")
const Traveler = preload("res://scripts/navigation/route_unit.gd")
const MAX_BLOCKS := 4

var _actor: Traveler
var _lens: Camera3D
var _solids: Array[AABB]
var _buildings: Dictionary
var _parts: Array[MeshInstance3D] = []
var _mask: ShaderMaterial
var _active: Array[AABB] = []
var _nearby: Array[AABB] = []
var _fringe: Array[AABB] = []


static func masonry(root: Node3D) -> Array[AABB]:
	var boxes: Array[AABB] = []
	# There is no depth pass or scene to shade with the dummy renderer.
	# Avoid attaching overlay materials as simulations retire their meshes.
	if DisplayServer.get_name() == "headless":
		return boxes
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.name == &"StarCoreCrystal":
			# Its centre remains solid as the crystal turns. Ignore the
			# orbiting rings and empty corners of its rotating bounding box.
			boxes.append(AABB(mesh.global_position - Vector3.ONE * 0.18, Vector3.ONE * 0.36))
			continue
		if mesh.name.begins_with("StepTread_"):
			# Approximate the banks by one short section per tread. Using
			# the full sloped beam's AABB would also cover empty air.
			var top := mesh.get_aabb()
			var section := AABB(top.position - Vector3(0.07, 0.17, 0), top.size + Vector3(0.14, 0.25, 0))
			boxes.append(mesh.global_transform * section)
			continue
		var gate := mesh.get_parent().name.begins_with("MirageGate") \
				and (mesh.position.y > 1.2 or mesh.name.begins_with("GateCol_"))
		if not gate and mesh.name not in [&"DeckBody", &"DeckSoffit", &"Shaft", &"TempleDeck",
				&"TempleTierMid", &"TempleTrimA", &"CoralCollar", &"PadSeaPier", &"TopDeck", &"CorePlinth"]:
			continue
		var box := mesh.global_transform * mesh.get_aabb()
		if box.end.y > 0.15:
			boxes.append(box)
	return boxes


func watch(unit: Traveler, lens: Camera3D, obstacles: Array[AABB], buildings: Dictionary) -> void:
	_actor = unit
	_lens = lens
	_solids = obstacles
	_buildings = buildings
	unit.add_child(self)


func _include(box: AABB, center: Vector3, end: Vector3) -> void:
	if box.end.y <= center.y - 0.28 or box.grow(0.28).intersects_segment(center, end) == null:
		return
	# At a junction several neighbouring slabs can touch the silhouette.
	# Give the actual line of sight priority over grazes at the outside.
	if box.intersects_segment(center, end) != null:
		_nearby.append(box)
	else:
		_fringe.append(box)


func _process(_delta: float) -> void:
	_nearby.clear()
	_fringe.clear()
	if not _actor.inside_portal() and _actor.is_visible_in_tree():
		var height := (0.96 if _actor.airborne else 0.40) * _actor.visual.scale.y
		var center := _actor.visual.global_position + Vector3.UP * height
		var end := center + _lens.global_basis.z * 7.0
		# Towers can be upgraded and sold while the wave is moving. Use
		# only the solid shaft, not the flag, wings or spinning ornaments.
		for site: int in _buildings:
			if _nearby.size() >= MAX_BLOCKS:
				break
			var tower := _buildings[site] as Node3D
			if not tower.visible:
				continue
			var scale_factor := tower.scale.y
			var base := tower.global_position - Vector3(0.21, 0, 0.21) * scale_factor
			var shaft := AABB(base, Vector3(0.42, 1.08, 0.42) * scale_factor)
			_include(shaft, center, end)
		for box: AABB in _solids:
			if _nearby.size() >= MAX_BLOCKS:
				break
			_include(box, center, end)
		for i: int in range(mini(MAX_BLOCKS - _nearby.size(), _fringe.size())):
			_nearby.append(_fringe[i])
	if _active == _nearby:
		return
	var was_hidden := not _active.is_empty()
	_active.assign(_nearby)
	if _active.is_empty():
		for part: MeshInstance3D in _parts:
			part.material_overlay = null
		return
	if _mask == null:
		_mask = ShaderMaterial.new()
		_mask.shader = Mask
		_mask.render_priority = 2
		for part: MeshInstance3D in _actor.visual.find_children("*", "MeshInstance3D", true, false):
			if part.name != &"ShadowDisc":
				_parts.append(part)
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	low.resize(MAX_BLOCKS)
	high.resize(MAX_BLOCKS)
	for i: int in range(_active.size()):
		var box := _active[i]
		low[i] = box.position
		high[i] = box.end
	_mask.set_shader_parameter("bounds_min", low)
	_mask.set_shader_parameter("bounds_max", high)
	_mask.set_shader_parameter("count", _active.size())
	if not was_hidden:
		for part: MeshInstance3D in _parts:
			part.material_overlay = _mask
