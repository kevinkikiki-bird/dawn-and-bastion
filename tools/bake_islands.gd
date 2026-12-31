extends SceneTree
## Offline Godot 4.3 Mobile / Vulkan baker. Never attach this to a game scene.
## --script /path/bake_islands.gd -- /absolute/output [--verify] [ID ...]
## A subset updates only those PNGs and their entries in manifest.json.
## --verify runs headless and checks the image, framing, layout and artwork.

const Campaign = preload("res://scripts/defense/campaign_sandbox.gd")
const Practice = preload("res://scenes/main/defense_sandbox.tscn")
const Stage = preload("res://scripts/defense/campaign_stage.gd")
const SeaShader = preload("res://scenes/main/stylized_ocean.gdshader")
const RENDER := 2560
const ORTHO_SIZE := 21.0
const MSAA := Viewport.MSAA_2X
const MARGIN := 8
const WIDTH := 704
const MATTE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform float matte;
void fragment() { ALBEDO = vec3(matte); }
"""

const VIEWS := preload("res://ui/dawn/island_views.gd").VIEWS

var viewport: SubViewport
var output: String
var manifest := {}
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_absolute_path():
		push_error("Usage: -- /absolute/output/directory [--verify] [ID ...]")
		quit(1)
		return
	output = args[0]
	var verify := args.has("--verify")
	var all := Stage.NORMAL + Stage.EVENTS
	var ids: Array[int] = []
	for value in args.slice(1):
		if value == "--verify":
			continue
		var id := value.to_int()
		if not value.is_valid_int() or not id in all or id in ids:
			push_error("Invalid or repeated island ID: " + value)
			quit(1)
			return
		ids.append(id)
	if ids.is_empty():
		ids = all
	for id in ids:
		if not VIEWS.has(id):
			push_error("No camera configured for island %d" % id)
			quit(1)
			return

	var index := output.path_join("manifest.json")
	if FileAccess.file_exists(index):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(index))
		if not data is Dictionary:
			push_error("Invalid manifest: " + index)
			quit(1)
			return
		manifest = data
	if verify:
		for id in ids:
			_verify(id)
	else:
		if DisplayServer.get_name() == "headless":
			push_error("Bake with --rendering-driver vulkan --rendering-method mobile. Use headless for --verify only.")
			quit(1)
			return
		if DirAccess.make_dir_recursive_absolute(output) != OK:
			push_error("Cannot create " + output)
			quit(1)
			return
		_setup()
		for id in ids:
			await _bake(id)
			if failed:
				break
			if not _save(index, (JSON.stringify(manifest, "  ") + "\n").to_utf8_buffer()):
				failed = true
				break
			_verify(id)
			if failed:
				break
		viewport.queue_free()
		await process_frame
	print("Atlas ", "verify" if verify else "bake", " ", "FAILED" if failed else "OK", " ", ids)
	quit(int(failed))


func _setup() -> void:
	root.unfocusable = true
	root.mode = Window.MODE_MINIMIZED
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.canvas_cull_mask = 0
	viewport.size = Vector2i(RENDER, RENDER)
	viewport.msaa_3d = MSAA
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)


func _bake(id: int) -> void:
	var island: Node3D
	if id == Stage.PRACTICE:
		island = Practice.instantiate()
	else:
		var game := Campaign.new(id)
		# Never open a progress file. Preview also disables persistence.
		game.progress.preview = true
		island = game
	island.process_mode = Node.PROCESS_MODE_DISABLED
	viewport.add_child(island)
	if not island.has_node("Interface"):
		push_error("Island %d failed to initialise. Check the project import and scene dependencies." % id)
		failed = true
		island.free()
		return
	for ui: CanvasLayer in island.find_children("*", "CanvasLayer", true, false):
		ui.hide()
	await process_frame

	# A seam patch is a camera-alignment cue, not a physical road. Retain
	# the actual bridgeheads, platforms, ramps, stairs and all dry scenery.
	for seam: MeshInstance3D in island.find_children("SeamPatchMesh", "MeshInstance3D", true, false):
		seam.hide()
	var camera := viewport.get_camera_3d()
	var sea := _water_plane(island)
	if sea == null or camera == null or camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		push_error("Missing water plane or orthographic camera on island %d" % id)
		failed = true
		island.free()
		return
	# Use the same preview path as a camera turn. This also refreshes the
	# visible gate arches for the selected angle, without switching routes.
	var orbit := camera.get_parent().get_parent() as OrthoOrbitCamera
	orbit.set_ortho_size(ORTHO_SIZE)
	orbit._set_tween_yaw_deg(VIEWS[id][0])
	# The map has a fixed view of each island, independent of its gameplay
	# stair profile. Apply the chart pitch after the orbit has turned.
	camera.get_parent().rotation_degrees.x = -VIEWS[id][1]

	# Replace only the ocean material. Its original mesh tests depth at the
	# actual waterline without shading, casting shadows or sampling a sky.
	var mask := ShaderMaterial.new()
	mask.shader = Shader.new()
	mask.shader.code = MATTE_SHADER
	sea.material_override = mask
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water_y := sea.global_position.y
	var dark := await _capture(mask, 0.0)
	var light := await _capture(mask, 1.0)
	island.free()
	var result := _isolate(dark, light)
	if result == null:
		push_error("Invalid matte, clipped frame or undersampled island %d" % id)
		failed = true
		return
	var file := output.path_join(_name(id))
	if not _framed(result) or not _save(file, result.save_png_to_buffer()):
		push_error("Check framing or destination for island %d, size %s" % [id, result.get_size()])
		failed = true
		return
	manifest[str(id)] = {
		"file": _name(id), "width": result.get_width(), "height": result.get_height(),
		"azimuth": VIEWS[id][0], "elevation": VIEWS[id][1], "water_y": snappedf(water_y, 0.0001),
		"png_sha256": FileAccess.get_sha256(file), "source_sha256": _source_hash(id),
	}
	print("Baked ", _name(id), " ", result.get_size(), " at waterline ", water_y)


func _water_plane(island: Node3D) -> MeshInstance3D:
	for mesh: MeshInstance3D in island.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var mat := mesh.get_active_material(0)
		if mat is ShaderMaterial and (mat as ShaderMaterial).shader == SeaShader:
			return mesh
	return null


func _capture(mask: ShaderMaterial, value: float) -> Image:
	mask.set_shader_parameter("matte", value)
	await process_frame
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.force_draw(false)
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


func _isolate(dark: Image, light: Image) -> Image:
	# Recover fractional coverage after MSAA from C_white - C_black.
	# Mobile's filmic tonemap makes the white point slightly less than 255.
	var a := dark.get_data()
	var b := light.get_data()
	var white := b[0]
	if a[0] != 0 or white < 128:
		return null
	for k in range(0, a.size(), 4):
		var delta := b[k] - a[k]
		if delta >= white - 1:
			a[k + 3] = 0
		elif delta > 1:
			a[k + 3] = roundi(255.0 * (1.0 - float(delta) / white))
	dark.set_data(RENDER, RENDER, false, Image.FORMAT_RGBA8, a)
	var box := dark.get_used_rect().grow(6)
	var width := WIDTH - 2 * MARGIN
	if box.size.x < 2 * width or not Rect2i(0, 0, RENDER, RENDER).encloses(box):
		return null
	# Filter premultiplied colors first, then store straight alpha in the PNG.
	var img := dark.get_region(box)
	img.resize(width, roundi(float(box.size.y) * width / box.size.x), Image.INTERPOLATE_TRILINEAR)
	a = img.get_data()
	for k in range(0, a.size(), 4):
		if a[k + 3] > 0 and a[k + 3] < 255:
			for channel in 3:
				a[k + channel] = mini(255, roundi(float(a[k + channel]) * 255.0 / a[k + 3]))
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, a)
	var result := Image.create(WIDTH, img.get_height() + 2 * MARGIN, false, Image.FORMAT_RGBA8)
	result.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(MARGIN, MARGIN))
	result.fix_alpha_edges()
	return result


func _name(id: int) -> String:
	return "island_%03d.png" % id


func _framed(img: Image) -> bool:
	if img == null or img.get_width() != WIDTH or img.get_format() != Image.FORMAT_RGBA8:
		return false
	var bounds := img.get_used_rect()
	var ratio := float(img.get_height()) / WIDTH
	return ratio >= 0.62 and ratio <= 0.75 and bounds.size.x > WIDTH * 0.94 \
		and bounds.size.y > img.get_height() * 0.90 \
		and Rect2i(Vector2i.ZERO, img.get_size()).grow(-MARGIN).encloses(bounds)


func _save(file: String, bytes: PackedByteArray) -> bool:
	var temp := file + ".tmp"
	var stream := FileAccess.open(temp, FileAccess.WRITE)
	if stream != null:
		stream.store_buffer(bytes)
		var complete := stream.get_length() == bytes.size()
		stream.close()
		if complete and DirAccess.rename_absolute(temp, file) == OK:
			return true
	push_error("Could not write " + file)
	return false


func _source_hash(id: int) -> String:
	# Hash only the current layout, so a tower move on one island does not
	# invalidate all the other PNGs. Shared art changes affect its whole family.
	var inputs := [
		"scenes/camera/ortho_orbit_camera.tscn", "scripts/camera/ortho_orbit_camera.gd",
	]
	var layout := ""
	if id in [Stage.PRACTICE, Stage.JADE]:
		inputs += ["scenes/main/stair_flight.gd", "scenes/main/campaign_mirage_stairs.gd"]
	if id == Stage.PRACTICE:
		inputs += ["scenes/main/defense_sandbox.tscn", "scenes/main/defense_sandbox_art.gd",
			"scenes/main/illusion_bridge_sandbox.gd", "scenes/main/illusion_bridge_sandbox.tscn",
			"scripts/defense/defense_layout.gd", "scripts/defense/defense_sandbox.gd"]
	else:
		var stage := Stage.new(id)
		layout = var_to_str([stage.number, stage.lanes, stage.pads, stage.gaps, stage.rails,
			stage.relay, stage.views, stage.forks, stage.initial])
		inputs += ["scenes/main/campaign_art.gd", "scenes/main/campaign_vfx_builders.gd",
			"scripts/defense/campaign_sandbox.gd"]
		if id == Stage.MINE:
			inputs.append("scenes/main/campaign_mine_builders.gd")
		elif id != Stage.SHOAL:
			if stage.gaps.is_empty():
				inputs.append("scenes/main/campaign_expedition_builders.gd")
			else:
				inputs += ["scenes/main/campaign_mirage_builders.gd", "scenes/main/campaign_mirage_stairs.gd"]
		if id in Stage.CHALLENGE:
			inputs.append("scenes/main/campaign_challenge_builders.gd")
			if id in Stage.LIGHT_ISLES:
				inputs.append("scenes/main/campaign_light_builders.gd")
		elif id in [5, 6, 7, 8, 107, 108, 109, 110]:
			inputs.append("scenes/main/campaign_expansion_themes.gd")
		if id in Stage.MECHANICAL or id in [Stage.RELAY, Stage.LIGHT_DOCK]:
			inputs.append("scripts/defense/island_mechanisms.gd")
	var text := str(id, VIEWS[id], WIDTH, RENDER, MARGIN, ORTHO_SIZE, MSAA, MATTE_SHADER, layout)
	for source: String in inputs:
		text += source + FileAccess.get_sha256("res://" + source)
	return text.sha256_text()


func _verify(id: int) -> void:
	if not manifest.get(str(id)) is Dictionary:
		push_error("Missing or invalid entry for " + _name(id))
		failed = true
		return
	var info: Dictionary = manifest[str(id)]
	var file := output.path_join(_name(id))
	if info.get("file") != _name(id) or not FileAccess.file_exists(file) \
			or info.get("png_sha256") != FileAccess.get_sha256(file) \
			or info.get("source_sha256") != _source_hash(id) \
			or info.get("azimuth") != VIEWS[id][0] or info.get("elevation") != VIEWS[id][1]:
		push_error("Missing, changed or stale " + _name(id))
		failed = true
		return
	var img := Image.load_from_file(file)
	if not _framed(img) or info.get("width") != img.get_width() or info.get("height") != img.get_height():
		push_error("Invalid framing or dimensions in " + _name(id))
		failed = true
