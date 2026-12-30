extends RefCounted
## Shore geometry at water level, captured once per island. Static reefs,
## moorings and bridge piers have no physics bodies to query.
var _shore: Array[Rect2] = []


func survey(board: Node, center: Vector3) -> void:
	for part: MeshInstance3D in board.find_children("*", "MeshInstance3D", true, false):
		if not part.mesh or not part.is_visible_in_tree():
			continue
		var box := part.global_transform * part.get_aabb()
		# Skip flat ripples, the sea plane and items on top of the island.
		if box.size.y < 0.03 or box.end.y < center.y or box.position.y > center.y + 0.88:
			continue
		var p := Vector2(box.position.x, box.position.z)
		var size := Vector2(box.size.x, box.size.z)
		var offset := p - Vector2(center.x, center.z)
		if (offset.abs().max((offset + size).abs())).length_squared() > 4.4 * 4.4:
			_shore.append(Rect2(p, size))


## Try the usual spot, then move towards the open edge before moving up or
## down the screen. Stay in the physical water plane throughout a camera turn.
func anchor(frame: Transform3D, half_width: float, depth: float, pitch_sine: float, raft: bool, fit: float) -> Vector3:
	var unit := frame.basis.x.length()
	var side := 1.0 if raft else -1.0
	var margin := 3.27 if raft else 1.90 + 0.76 * smoothstep(9.5, 10.9, half_width * unit)
	var outer := half_width - (1.66 if raft else 1.34)
	var radius := (1.30 if raft else 0.98) * unit
	var best := Vector3.ZERO
	var widest := -INF
	var near: Array[Rect2] = []
	var edge := frame * Vector3(side * outer, 0, depth)
	# Limit the search to this corner, including the departure lane.
	var pos := Vector2(edge.x, edge.z)
	for box: Rect2 in _shore:
		if pos.distance_squared_to(pos.clamp(box.position, box.end)) < 100 * unit * unit:
			near.append(box)
	# Below the float, keep clear of the bottom row of action buttons.
	var down_limit := 1.04 / fit - 0.8
	for step in 34:
		var shift := ceilf(step * 0.5) * 0.16
		if step % 2 == 1:
			if shift > down_limit:
				continue
		else:
			shift = -shift
		var z := depth + shift / pitch_sine
		for j in 6:
			var x := side * lerpf(half_width - margin, outer, j * 0.2)
			var point := frame * Vector3(x, 0, z)
			var gap := _clearance(near, Vector2(point.x, point.z))
			if raft:
				# The first glide carries the float a little further right.
				point += frame.basis.x * 0.62
				gap = minf(gap, _clearance(near, Vector2(point.x, point.z)))
			if gap > widest:
				widest = gap
				best = Vector3(x, 0, z)
			if gap >= radius * 1.12:
				return best
	return best


func _clearance(boxes: Array[Rect2], p: Vector2) -> float:
	var d := INF
	for box: Rect2 in boxes:
		d = minf(d, p.distance_squared_to(p.clamp(box.position, box.end)))
	return sqrt(d)
