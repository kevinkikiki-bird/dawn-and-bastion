class_name OceanSdf
extends RefCounted
## Lightweight 2D shoreline Signed Distance Field baker for Godot 4.3 Mobile stylized water.
##
## Rasterizes exact island land cells, piers, tower stilts, reefs, and shoal rocks onto a
## compact 128x128 R8 texture and runs a fast 2-pass Chamfer distance transform (~2 ms once
## at scene build), enabling smooth shallow-jade water shelves and broken double ebbing surf
## ribbons around vertical orthographic cliffs with a single GPU texture lookup.


static func bake(boxes: Array[Rect2], circles: Array[Vector3],
		bounds_half: float = 16.0, max_dist: float = 8.0, tex_size: int = 128) -> ImageTexture:
	var n: int = tex_size
	var total: int = n * n
	var grid: PackedFloat32Array = PackedFloat32Array()
	grid.resize(total)
	var inf_val: float = 100000.0
	for idx: int in range(total):
		grid[idx] = inf_val

	var span: float = bounds_half * 2.0
	var cell_world: float = span / float(n)
	var inv_cell: float = float(n) / span

	# 1. Rasterize axis-aligned shoreline boxes (island tiles, cliffs, piers)
	for rect: Rect2 in boxes:
		var x0: int = clampi(int(floor((rect.position.x + bounds_half) * inv_cell)), 0, n - 1)
		var x1: int = clampi(int(ceil((rect.end.x + bounds_half) * inv_cell)), 0, n - 1)
		var z0: int = clampi(int(floor((rect.position.y + bounds_half) * inv_cell)), 0, n - 1)
		var z1: int = clampi(int(ceil((rect.end.y + bounds_half) * inv_cell)), 0, n - 1)
		for iz: int in range(z0, z1 + 1):
			var row: int = iz * n
			for ix: int in range(x0, x1 + 1):
				grid[row + ix] = 0.0

	# 2. Rasterize circular shoreline obstacles (rocks, coral reefs, tower stilts, buoys)
	for c: Vector3 in circles:
		var cx: float = c.x
		var cz: float = c.y
		var rad: float = c.z
		var rad_sq: float = rad * rad
		var x0: int = clampi(int(floor((cx - rad + bounds_half) * inv_cell)), 0, n - 1)
		var x1: int = clampi(int(ceil((cx + rad + bounds_half) * inv_cell)), 0, n - 1)
		var z0: int = clampi(int(floor((cz - rad + bounds_half) * inv_cell)), 0, n - 1)
		var z1: int = clampi(int(ceil((cz + rad + bounds_half) * inv_cell)), 0, n - 1)
		for iz: int in range(z0, z1 + 1):
			var wz: float = (float(iz) + 0.5) * cell_world - bounds_half
			var dz: float = wz - cz
			var row: int = iz * n
			for ix: int in range(x0, x1 + 1):
				var wx: float = (float(ix) + 0.5) * cell_world - bounds_half
				var dx: float = wx - cx
				if dx * dx + dz * dz <= rad_sq:
					grid[row + ix] = 0.0

	# 3. Two-pass 8-neighbor Chamfer distance transform (1.0 ortho, 1.4142 diag)
	var d_ortho: float = cell_world
	var d_diag: float = cell_world * 1.41421356

	# Forward pass (top-left -> bottom-right)
	for iz: int in range(n):
		var row: int = iz * n
		var prev_row: int = (iz - 1) * n
		for ix: int in range(n):
			var cur: float = grid[row + ix]
			if cur <= 0.0:
				continue
			if ix > 0:
				cur = minf(cur, grid[row + ix - 1] + d_ortho)
			if iz > 0:
				cur = minf(cur, grid[prev_row + ix] + d_ortho)
				if ix > 0:
					cur = minf(cur, grid[prev_row + ix - 1] + d_diag)
				if ix + 1 < n:
					cur = minf(cur, grid[prev_row + ix + 1] + d_diag)
			grid[row + ix] = cur

	# Backward pass (bottom-right -> top-left)
	for iz: int in range(n - 1, -1, -1):
		var row: int = iz * n
		var next_row: int = (iz + 1) * n
		for ix: int in range(n - 1, -1, -1):
			var cur: float = grid[row + ix]
			if cur <= 0.0:
				continue
			if ix + 1 < n:
				cur = minf(cur, grid[row + ix + 1] + d_ortho)
			if iz + 1 < n:
				cur = minf(cur, grid[next_row + ix] + d_ortho)
				if ix > 0:
					cur = minf(cur, grid[next_row + ix - 1] + d_diag)
				if ix + 1 < n:
					cur = minf(cur, grid[next_row + ix + 1] + d_diag)
			grid[row + ix] = cur

	# 4. Gentle 3x3 smoothing pass so stepped 1x1 block shores curve gracefully into coastal waves
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(total)
	var inv_max: float = 1.0 / maxf(max_dist, 0.001)
	for iz: int in range(n):
		var z_up: int = maxi(0, iz - 1) * n
		var z_mid: int = iz * n
		var z_dn: int = mini(n - 1, iz + 1) * n
		for ix: int in range(n):
			var x_l: int = maxi(0, ix - 1)
			var x_r: int = mini(n - 1, ix + 1)
			var smoothed: float = (
				grid[z_mid + ix] * 4.0
				+ grid[z_mid + x_l] + grid[z_mid + x_r]
				+ grid[z_up + ix] + grid[z_dn + ix]
				+ (grid[z_up + x_l] + grid[z_up + x_r] + grid[z_dn + x_l] + grid[z_dn + x_r]) * 0.5
			) * 0.1
			var norm_v: float = clampf(smoothed * inv_max, 0.0, 1.0)
			bytes[z_mid + ix] = int(roundf(norm_v * 255.0))

	var img: Image = Image.create_from_data(n, n, false, Image.FORMAT_R8, bytes)
	return ImageTexture.create_from_image(img)
