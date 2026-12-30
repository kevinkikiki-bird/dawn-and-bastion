extends RefCounted
## A bridge is eligible only at the authored view. Measure errors in bridge widths,
## so zoom, window size and display scaling cannot turn a near miss into a link.

const MAX_GAP_WIDTHS: float = 0.02
const MIN_HEADING_DOT: float = 0.999


static func aligns(pair: Dictionary, quadrant: int, camera: OrthoOrbitCamera) -> bool:
	if camera == null or not pair.allowed_quadrants.has(quadrant):
		return false
	var lens: Camera3D = camera.get_camera_3d()
	if lens == null or lens.projection != Camera3D.PROJECTION_ORTHOGONAL:
		return false
	var width_px: float = pair.bridge_width * camera.get_pixels_per_world_unit()
	if not is_finite(width_px) or width_px <= 0.0:
		return false

	var a: Vector3 = pair.anchor_a_pos
	var b: Vector3 = pair.anchor_b_pos
	if not a.is_finite() or not b.is_finite() or lens.is_position_behind(a) or lens.is_position_behind(b):
		return false
	var screen_a: Vector2 = camera.project_world_to_screen(a)
	var screen_b: Vector2 = camera.project_world_to_screen(b)
	var error: float = screen_a.distance_to(screen_b) / width_px
	if not is_finite(error) or error > MAX_GAP_WIDTHS:
		return false

	var forward_a: Vector3 = pair.forward_a
	var forward_b: Vector3 = pair.forward_b
	var dir_a: Vector2 = camera.project_world_to_screen(a + forward_a) - screen_a
	var dir_b: Vector2 = camera.project_world_to_screen(b + forward_b) - screen_b
	if dir_a.is_zero_approx() or dir_b.is_zero_approx():
		return false
	return dir_a.normalized().dot(dir_b.normalized()) >= MIN_HEADING_DOT
