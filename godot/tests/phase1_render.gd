extends SceneTree
## GPU smoke test. Run without --headless. The test viewport is separate from the
## user's display scale and the runtime scene still uses the project's renderer.

const Sandbox = preload("res://scenes/main/illusion_bridge_sandbox.tscn")
const Controller = preload("res://scripts/navigation/navigation_controller.gd")
const Traveler = preload("res://scripts/navigation/route_unit.gd")

var viewport: SubViewport
var scene: IllusionBridgeSandbox
var nav: Controller
var camera: OrthoOrbitCamera
var failures: int = 0
var samples: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("phase1_render.gd needs a graphics device. Omit --headless.")
		quit(2)
		return
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	scene = Sandbox.instantiate() as IllusionBridgeSandbox
	viewport.add_child(scene)
	camera = scene.get_orbit_camera()
	nav = scene.get_node("NavigationController") as Controller
	nav.set_physics_process(false)
	await process_frame
	await process_frame
	camera.snap_duration_sec = 0.0
	camera.set_ortho_size(camera.min_ortho_size)
	for quadrant: int in [0, 1]:
		if quadrant == 1:
			_press(KEY_E)
		_press(KEY_SPACE)
		if camera.get_committed_quadrant() != quadrant or nav.get_child_count() != 1:
			push_error("Rotate / spawn action did not reach the sandbox")
			quit(1)
			return
		var actor: Traveler = nav.get_child(0) as Traveler
		nav._physics_process(3.98 / nav.speed)
		await _verify_visible(actor, "Q%d lower" % quadrant)
		if quadrant == 0:
			_press(KEY_P)
			if not scene.occlusion_pillar_intrude_seam:
				push_error("Pillar toggle did not reach the sandbox")
				failures += 1
			await _verify_visible(actor, "Q0 lower + opaque pillar")
			_press(KEY_P)
		nav._physics_process(0.04 / nav.speed)
		await _verify_visible(actor, "Q%d upper" % quadrant)
		nav._physics_process(12.0 / nav.speed)
		await process_frame
		await process_frame
	print("Rendered bridge visibility: %d samples, %d failures" % [samples, failures])
	viewport.queue_free()
	await process_frame
	quit(0 if failures == 0 and samples == 15 else 1)


func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.pressed = down
		viewport.push_input(event, true)


func _verify_visible(actor: Traveler, label: String) -> void:
	# Compare against the exact same background without the actor. No hardcoded
	# character colors or stored screenshots. Sample logical world positions.
	await process_frame
	RenderingServer.force_draw(false)
	var visible: Image = viewport.get_texture().get_image()
	actor.visible = false
	RenderingServer.force_draw(false)
	var background: Image = viewport.get_texture().get_image()
	actor.visible = true
	for height: float in [0.02, 0.28, 0.59]:
		var pixel: Vector2i = Vector2i(camera.project_world_to_screen(actor.global_position + Vector3.UP * height))
		var difference: Color = visible.get_pixelv(pixel) - background.get_pixelv(pixel)
		samples += 1
		if Vector3(difference.r, difference.g, difference.b).length() < 0.12:
			failures += 1
			push_error("Occluded at %s, y=%.2f, pixel %s" % [label, height, pixel])
