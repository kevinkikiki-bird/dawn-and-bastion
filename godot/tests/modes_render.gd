extends SceneTree
## Exercise the real window and both in-game render targets. A separate
## viewport defaults to MSAA_DISABLED and used to mask the white-ocean bug.
## Run on a GPU at 1280x720, optionally passing a screenshot folder after --.
const Modes = preload("res://scripts/defense/modes.gd")
const Normal = preload("res://scripts/defense/campaign_sandbox.gd")
const Scene = preload("res://scenes/main/modes.tscn")
const LEVELS: Array[Viewport.MSAA] = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]
var game: Modes
var checks: int = 0
var failures: int = 0
var frames: int = 0
var output: String = ""


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)


func _frame(label: String = "") -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	if not output.is_empty() and not label.is_empty():
		_check(frame.save_png(output.path_join(label + ".png")) == OK, "save " + label)
	return frame


func _sea(frame: Image, tag: String) -> Vector3:
	# Include (100, 300) and the opposite coast. Average many pixels because
	# the glints animate. The affected render was almost solid ivory.
	var sum: Vector3 = Vector3.ZERO
	var count: int = 0
	var foam: int = 0
	for x: int in range(40, 161, 5):
		for y: int in range(190, 531, 5):
			for u: int in [x, 1280 - x]:
				var pixel: Color = frame.get_pixel(u * frame.get_width() / 1280, y * frame.get_height() / 720)
				sum += Vector3(pixel.r, pixel.g, pixel.b)
				if pixel.r > 0.73 and pixel.g > 0.73 and pixel.b > 0.73:
					foam += 1
				count += 1
	var mean: Vector3 = sum / count
	_check(float(foam) / count < 0.04, tag + " no blanket of foam")
	_check(mean.z - mean.x > 0.10 and mean.z > 0.14, tag + " blue open water")
	frames += 1
	return mean


func _views(period: String) -> Vector3:
	var world: Viewport = game.active.get_viewport()
	var initial: Viewport.MSAA = world.msaa_3d
	var average: Vector3 = Vector3.ZERO
	var largest: float = 0
	game.active.camera.snap_duration_sec = 0.0
	for q: int in range(4):
		game.active.camera.snap_to_quadrant(q)
		var reference: Vector3
		for level: Viewport.MSAA in LEVELS:
			world.msaa_3d = level
			var tag: String = "%s Q%d MSAA %d" % [period, q, level]
			var image: Image = await _frame("%s-q%d" % [period, q] if level == initial else "")
			var mean: Vector3 = _sea(image, tag)
			if level == Viewport.MSAA_DISABLED:
				reference = mean
				average += reference * 0.25
			else:
				var delta: float = reference.distance_to(mean)
				largest = maxf(largest, delta)
				_check(delta < 0.08, tag + " stable with MSAA")
	world.msaa_3d = initial
	game.active.camera.snap_to_quadrant(0)
	print(period, " mean RGB=", average, " max MSAA difference=%.4f" % largest)
	return average


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("modes_render.gd needs a GPU. Omit --headless.")
		quit(2)
		return
	if not OS.get_cmdline_user_args().is_empty():
		output = OS.get_cmdline_user_args()[0]
	game = Scene.instantiate() as Modes
	root.add_child(game)
	await process_frame
	var normal: Normal = game.active as Normal
	var initial: Image = await _frame("morning")
	_check(normal.get_viewport().msaa_3d == root.msaa_3d, "campaign inherits project MSAA")
	_sea(initial, "default window")
	var day: Vector3 = await _views("day")
	normal.action()
	await create_timer(0.61).timeout
	var night: Vector3 = await _views("night")
	_check(day.y - night.y > 0.12, "night water darker than day")
	game.switch_to(Modes.Mode.EVENT)
	_check(game.active.get_viewport().msaa_3d == root.msaa_3d, "event inherits project MSAA")
	_sea(await _frame("bridges"), "event first frame")
	await _views("event")
	game.switch_to(Modes.Mode.CAMPAIGN)
	var resumed: Vector3 = _sea(await _frame(), "resume night")
	_check(resumed.distance_to(night) < 0.08, "resume with night shading")
	game.queue_free()
	await process_frame
	print("Ocean: %d frames, %d checks, %d failures" % [frames, checks, failures])
	quit(0 if failures == 0 else 1)
