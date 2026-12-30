extends "res://tests/modes.gd"
## Compare the real game window with and without the rig at the same instant.
## Includes UI occlusion, night lighting, the two flight props and both boards.
const Launcher = preload("res://scripts/defense/pig_launcher.gd")
var shots := 0
var weakest := 1.0


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("The piglet visibility test requires a graphical window.")
		quit(1)
		return
	game = Scene.instantiate() as Modes
	game.progress.preview = true
	root.add_child(game)
	await process_frame
	await process_frame
	var ids := [1, 107, 108, 203, 100, 103, 109, 8, 1, 107, 108, 100]
	for i in ids.size():
		game.change_stage(ids[i])
		var view := game.active
		var cam := view.camera
		cam.snap_duration_sec = 0
		cam.snap_to_quadrant((i + i / 4) % 4 if i < 8 else (2 if i == 11 else 0))
		if i >= 4:
			cam.set_ortho_size(cam.min_ortho_size if i >= 8 or i % 2 else cam.max_ortho_size)
		if i in [2, 3, 5, 6]:
			_key(KEY_SPACE)
			for step in 32:
				await process_frame
		await process_frame
		_key(KEY_P)
		var p := view.launcher
		_check(p != null and p._path.trick == i % 4, "launch on island %d" % ids[i])
		if p == null:
			continue
		p.set_process(false)
		for t: float in [0.6, Launcher.IGNITION + 0.26 * p._path.seconds,
				Launcher.IGNITION + 0.5 * p._path.seconds, Launcher.IGNITION + 0.76 * p._path.seconds,
				p._land + 0.12, p._land + 1.16]:
			p._process(t - p._clock)
			await process_frame
			var label := "island %d at %.2fs" % [ids[i], t]
			_compare(p._pig, p._pig.global_position, cam, label, 0.55)
			if is_equal_approx(t, Launcher.IGNITION + 0.5 * p._path.seconds):
				if p._path.trick == Launcher.Trick.PARASOL:
					_compare(p._parasol, p._parasol.to_global(Vector3.UP * 1.28), cam, label + " canopy", 0.45)
				elif p._path.trick == Launcher.Trick.BUBBLE:
					var bubble := p._bubbles._large
					var edge := bubble.global_position + cam.global_basis.x * bubble.global_basis.x.length() * 0.96
					_compare(bubble, edge, cam, label + " bubble rim", 0.04)
		p._process(p.duration())
	await game.music.finish_playback()
	game.queue_free()
	await process_frame
	print("Pig render: %s, %d views, minimum visible body %.1f%%, %d checks, %d failures" %
			[root.size, shots, weakest * 100, checks, failures])
	quit(int(failures > 0))


func _compare(part: Node3D, center: Vector3, cam: OrthoOrbitCamera, label: String, minimum: float) -> void:
	RenderingServer.force_draw(false)
	var full := root.get_texture().get_image()
	part.hide()
	RenderingServer.force_draw(false)
	var behind := root.get_texture().get_image()
	part.show()
	var scale := Vector2(full.get_size()) / cam.get_viewport().get_visible_rect().size
	var middle := Vector2i(cam.project_world_to_screen(center) * scale)
	var radius := maxi(6, roundi(14 * scale.y))
	var rect := Rect2i(middle - Vector2i.ONE * radius, Vector2i.ONE * (radius * 2 + 1))
	var inside := Rect2i(Vector2i.ZERO, full.get_size()).encloses(rect)
	_check(inside, "%s inside window at %s" % [label, middle])
	if not inside:
		return
	var visible := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var d := full.get_pixel(x, y) - behind.get_pixel(x, y)
			if maxf(absf(d.r), maxf(absf(d.g), absf(d.b))) > 0.06:
				visible += 1
	var fraction := float(visible) / rect.get_area()
	if minimum == 0.55:
		weakest = minf(weakest, fraction)
	_check(fraction >= minimum, "%s visible %.2f near %s" % [label, fraction, middle])
	shots += 1
