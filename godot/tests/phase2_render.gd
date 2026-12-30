extends SceneTree
## At each point compare a render with and without the same actor. Sample
## patches across its torso and face to tolerate one-pixel trim or AA changes.
const Scene = preload("res://scenes/main/defense_sandbox.tscn")
const Game = preload("res://scripts/defense/defense_sandbox.gd")
const Traveler = preload("res://scripts/navigation/route_unit.gd")

var viewport: SubViewport
var game: Game
var camera: OrthoOrbitCamera
var count: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("phase2_render.gd needs a graphics device. Omit --headless.")
		quit(2)
		return
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	game = Scene.instantiate() as Game
	viewport.add_child(game)
	camera = game.camera
	camera.snap_duration_sec = 0.0
	game.trial.set_physics_process(false)
	# Stress visibility by filling even the extra pads in this render-only test.
	for pad: Node3D in game.pads:
		pad.add_child(game.art.make_tower())
	await process_frame
	await process_frame
	game.action()
	for q: int in range(4):
		camera.snap_to_quadrant(q)
		var id: int = game.nav.spawn_unit()
		var actor: Traveler = game.nav.get_unit(id)
		var cost: float = game.nav.get_route_cost()
		var previous: float = 0
		var positions: Array[float] = []
		for i: int in range(int(cost * 2)):
			positions.append(i * 0.5 + 0.25)
		if q < 2:
			positions.append_array([3.98, 4.02])
			positions.sort()
		for at: float in positions:
			game.nav.advance_units((at - previous) / game.nav.speed)
			await _visible(actor, q, at)
			previous = at
		game.nav.despawn_unit(id)
		await process_frame
	print("Rendered defense: %d positions, %d failures" % [count, failures])
	viewport.queue_free()
	await process_frame
	quit(0 if failures == 0 and count == 108 else 1)


func _visible(actor: Traveler, q: int, at: float) -> void:
	await process_frame
	RenderingServer.force_draw(false)
	var visible: Image = viewport.get_texture().get_image()
	actor.hide()
	RenderingServer.force_draw(false)
	var background: Image = viewport.get_texture().get_image()
	actor.show()
	var counts: Array[int] = []
	for height: float in [0.22, 0.43, 0.62]:
		var pixel: Vector2i = Vector2i(camera.project_world_to_screen(actor.global_position + Vector3.UP * height))
		var n: int = 0
		for dx: int in range(-4, 5):
			for dy: int in range(-2, 3):
				var p: Vector2i = pixel + Vector2i(dx, dy)
				var diff: Color = visible.get_pixelv(p) - background.get_pixelv(p)
				if Vector3(diff.r, diff.g, diff.b).length() > 0.12:
					n += 1
		counts.append(n)
	count += 1
	if counts.min() < 8:
		failures += 1
		push_error("%d Q%d @ %.2f %s, counts %s" % [count, q, at, actor.global_position, counts])
