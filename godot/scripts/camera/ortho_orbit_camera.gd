class_name OrthoOrbitCamera
extends Node3D
## Four-quadrant isometric orthographic orbit camera for Dawn & Bastion.
##
## Features:
## - True isometric elevation (`atan(1 / sqrt(2))` ~= 35.2643897 deg) so 1x1x1 block
##   offsets `(+-k, k, +-k)` align to zero pixel error across quadrants 0..3.
## - Drag-to-preview only; emits `view_snapped(quadrant, revision)` strictly after snap settles.
## - Monotonic `revision` counter discards stale Tween callbacks on rapid reversals.
## - Option A seam-occupation elastic lock (`set_seam_lock`) + post-snap rollback (`revert_to_quadrant`).
## - Touch deadzone + two-finger pinch zoom to prevent accidental rotation when tapping build pads.

signal view_drag_started(from_quadrant: int, revision: int)
signal view_preview_updated(yaw_deg: float, nearest_quadrant: int, revision: int)
signal view_snapped(quadrant: int, revision: int)
signal zoom_changed(ortho_size: float)
signal gesture_release_consumed(touch_index: int)
signal rotation_blocked(locked_quadrant: int, reason: String)

const QUADRANT_COUNT: int = 4
const QUADRANT_YAW_DEG: Array[float] = [45.0, 135.0, 225.0, 315.0]
const ISO_PITCH_RAD: float = 0.6154797086703874 # atan(1.0 / sqrt(2.0))

@export_range(0, 3, 1) var initial_quadrant: int = 0
@export var orbit_distance: float = 24.0
@export var default_ortho_size: float = 13.5
@export var min_ortho_size: float = 8.5
@export var max_ortho_size: float = 22.0
@export var zoom_step: float = 0.85
@export var drag_deg_per_px: float = 0.32
@export var drag_deadzone_px: float = 10.0
@export var snap_duration_sec: float = 0.22
@export var locked_deflection_limit_deg: float = 7.0

@onready var _elevation_pivot: Node3D = $ElevationPivot
@onready var _camera_3d: Camera3D = $ElevationPivot/Camera3D

var _committed_quadrant: int = 0
var _snap_target_quadrant: int = 0
var _current_yaw_deg: float = 45.0
var _ortho_size: float = 13.5
var _quadrant_pitch: PackedFloat32Array = []
var can_inspect_stairs: bool = false
var _inspecting: bool = false
var _choosing_axis: bool = false
var _lift: float = 0.0
var _lift_start: float = 0.0
var _revision: int = 0
var _is_snapping: bool = false
var _snap_tween: Tween = null

# Option A lock state (active while a ground unit is crossing an optical-illusion seam or rotary bridge)
var _seam_locked: bool = false
var _seam_lock_reason: String = ""
var _blocked_notified_this_gesture: bool = false
var _drag_started_locked: bool = false

# Pointer & multi-touch gesture state
var _mouse_button_down: bool = false
var _pointer_press_pos: Vector2 = Vector2.ZERO
var _drag_yaw_start_deg: float = 45.0
var _is_dragging: bool = false
var _active_touches: Dictionary = {} # int (touch index) -> Vector2 (screen pos)
var _pinch_active: bool = false
var _suppress_drag_until_all_touches_released: bool = false
var _pinch_initial_dist_px: float = 0.0
var _pinch_initial_ortho_size: float = 13.5


func _ready() -> void:
	_committed_quadrant = posmod(initial_quadrant, QUADRANT_COUNT)
	_snap_target_quadrant = _committed_quadrant
	_current_yaw_deg = quadrant_to_yaw_deg(_committed_quadrant)
	_ortho_size = clampf(default_ortho_size, min_ortho_size, max_ortho_size)
	_configure_camera_nodes()
	_apply_rig_transform()
	call_deferred("_emit_initial_snap")


func _emit_initial_snap() -> void:
	view_snapped.emit(_committed_quadrant, _revision)


func _configure_camera_nodes() -> void:
	if _elevation_pivot != null:
		_elevation_pivot.rotation = Vector3(-ISO_PITCH_RAD, 0.0, 0.0)
	if _camera_3d != null:
		_camera_3d.projection = Camera3D.PROJECTION_ORTHOGONAL
		_camera_3d.size = _ortho_size
		_camera_3d.near = 0.05
		_camera_3d.far = 120.0
		_camera_3d.position = Vector3(0.0, 0.0, orbit_distance)


## Only physical stairways can be viewed from higher up. A forced-perspective
## connection must still land at the exact isometric pitch in its own view.
func frame_stairs(bridge_views: Array[int], pitch_degrees: float = 42.0) -> void:
	_quadrant_pitch.resize(QUADRANT_COUNT)
	for q: int in range(QUADRANT_COUNT):
		_quadrant_pitch[q] = ISO_PITCH_RAD if q in bridge_views else deg_to_rad(pitch_degrees)
	_apply_rig_transform()


func _apply_rig_transform() -> void:
	rotation = Vector3(0.0, deg_to_rad(_current_yaw_deg), 0.0)
	if not _quadrant_pitch.is_empty():
		# Pitch is a function of yaw, not a second tween. Reversals, interrupted
		# snaps and the 360° wrap all retrace exactly the same arc.
		var sector := wrapf(_current_yaw_deg - QUADRANT_YAW_DEG[0], 0.0, 360.0) / 90.0
		var q := floori(sector)
		var next := (q + 1) % QUADRANT_COUNT
		var pitch := lerpf(_quadrant_pitch[q], _quadrant_pitch[next], smoothstep(0.0, 1.0, sector - q))
		var elevated := lerpf(pitch, deg_to_rad(57.0), _lift)
		_elevation_pivot.rotation.x = -elevated
		# Raising the view projects a taller island. Keep the outer pads
		# clear of the HUD without overwriting the player's zoom.
		_camera_3d.size = _ortho_size * pow(sin(elevated) / sin(pitch), 0.30)


func is_inspecting_stairs() -> bool:
	return _inspecting or _lift > 0.001


func _input(event: InputEvent) -> void:
	# Always observe touch/mouse releases even if the pointer finished over a HUD Control,
	# so `_active_touches` and `_mouse_button_down` never linger after dragging across UI.
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if not st.pressed and st.device != InputEvent.DEVICE_ID_EMULATION and _active_touches.has(st.index):
			_handle_screen_touch_release(st.index)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if not mb.pressed and mb.device != InputEvent.DEVICE_ID_EMULATION and _mouse_button_down:
			if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
				_handle_mouse_button_release()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_clear_pointer_state_on_focus_loss()


func _clear_pointer_state_on_focus_loss() -> void:
	var was_dragging: bool = _is_dragging
	_active_touches.clear()
	_mouse_button_down = false
	_pinch_active = false
	_suppress_drag_until_all_touches_released = false
	if was_dragging:
		_finish_drag_and_snap()
	else:
		_drag_started_locked = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_rotate_left"):
		step_quadrant(-1)
		_mark_input_handled()
		return
	if event.is_action_pressed("camera_rotate_right"):
		step_quadrant(1)
		_mark_input_handled()
		return

	if event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event as InputEventMouseMotion)
	elif event is InputEventScreenTouch:
		_handle_screen_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event as InputEventScreenDrag)


func _mark_input_handled() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


func _handle_mouse_button(mb: InputEventMouseButton) -> void:
	if mb.device == InputEvent.DEVICE_ID_EMULATION:
		return

	if mb.pressed:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_ortho_size(_ortho_size - zoom_step)
			_mark_input_handled()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_ortho_size(_ortho_size + zoom_step)
			_mark_input_handled()
			return

	if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
		if mb.pressed:
			if not _active_touches.is_empty() or _suppress_drag_until_all_touches_released:
				return
			_mouse_button_down = true
			_pointer_press_pos = mb.position
			_drag_yaw_start_deg = _current_yaw_deg
			_blocked_notified_this_gesture = false
			_drag_started_locked = false
		else:
			if _mouse_button_down:
				_handle_mouse_button_release()


func _handle_mouse_button_release() -> void:
	_mouse_button_down = false
	if _is_dragging:
		_finish_drag_and_snap()
		_mark_input_handled()


func _handle_mouse_motion(mm: InputEventMouseMotion) -> void:
	if mm.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if not _mouse_button_down or not _active_touches.is_empty() or _suppress_drag_until_all_touches_released:
		return
	var delta_from_press: Vector2 = mm.position - _pointer_press_pos
	if not _is_dragging:
		if delta_from_press.length() < drag_deadzone_px:
			return
		_begin_drag()
	_update_drag(delta_from_press)
	_mark_input_handled()


func _handle_screen_touch(st: InputEventScreenTouch) -> void:
	if st.device == InputEvent.DEVICE_ID_EMULATION:
		return

	if st.pressed:
		_mouse_button_down = false
		_active_touches[st.index] = st.position
		if _active_touches.size() == 1:
			_pinch_active = false
			_suppress_drag_until_all_touches_released = false
			_pointer_press_pos = st.position
			_drag_yaw_start_deg = _current_yaw_deg
			_blocked_notified_this_gesture = false
			_drag_started_locked = false
		elif _active_touches.size() >= 2:
			if _is_dragging:
				_is_dragging = false
				_drag_started_locked = false
				if _seam_locked:
					_animate_return_to_locked_quadrant()
				else:
					# Cancel the single-finger preview before starting a pinch.
					_snap_to_quadrant_internal(_committed_quadrant)
			_pinch_active = true
			_suppress_drag_until_all_touches_released = true
			_pinch_initial_dist_px = _current_two_touch_distance()
			_pinch_initial_ortho_size = _ortho_size
	else:
		if not _active_touches.has(st.index):
			return
		_handle_screen_touch_release(st.index)


func _handle_screen_touch_release(touch_index: int) -> void:
	_active_touches.erase(touch_index)
	if _active_touches.size() < 2:
		_pinch_active = false
	else:
		_pinch_initial_dist_px = _current_two_touch_distance()
		_pinch_initial_ortho_size = _ortho_size
	if _active_touches.is_empty():
		var was_suppressed: bool = _suppress_drag_until_all_touches_released
		_suppress_drag_until_all_touches_released = false
		# A handled release never reaches the board's _input. Forward
		# just that index without letting a swipe turn into a tap.
		if was_suppressed or _is_dragging:
			gesture_release_consumed.emit(touch_index)
		if was_suppressed:
			if not is_equal_approx(_current_yaw_deg, quadrant_to_yaw_deg(_committed_quadrant)) and not _is_snapping:
				_animate_return_to_locked_quadrant()
			_mark_input_handled()
		elif _is_dragging:
			_finish_drag_and_snap()
			_mark_input_handled()
		elif not is_equal_approx(_current_yaw_deg, quadrant_to_yaw_deg(_committed_quadrant)) and not _is_snapping:
			if _seam_locked:
				_animate_return_to_locked_quadrant()
			else:
				snap_to_nearest_quadrant()


func _handle_screen_drag(sd: InputEventScreenDrag) -> void:
	if sd.device == InputEvent.DEVICE_ID_EMULATION:
		return
	# Ignore drags whose initial press was consumed by a UI Control (e.g. dragging off a HUD button).
	if not _active_touches.has(sd.index):
		return

	_active_touches[sd.index] = sd.position
	if _pinch_active and _active_touches.size() >= 2:
		var dist_px: float = _current_two_touch_distance()
		if _pinch_initial_dist_px > 8.0 and dist_px > 8.0:
			var scale_ratio: float = _pinch_initial_dist_px / dist_px
			set_ortho_size(_pinch_initial_ortho_size * scale_ratio)
			_mark_input_handled()
		return

	if _suppress_drag_until_all_touches_released:
		_mark_input_handled()
		return

	if _active_touches.size() == 1:
		var delta_from_press: Vector2 = sd.position - _pointer_press_pos
		if not _is_dragging:
			if delta_from_press.length() < drag_deadzone_px:
				return
			_begin_drag()
		_update_drag(delta_from_press)
		_mark_input_handled()


func _current_two_touch_distance() -> float:
	var keys: Array = _active_touches.keys()
	if keys.size() < 2:
		return 0.0
	var p0: Vector2 = _active_touches[keys[0]] as Vector2
	var p1: Vector2 = _active_touches[keys[1]] as Vector2
	return p0.distance_to(p1)


func _begin_drag() -> void:
	_inspecting = false
	_choosing_axis = can_inspect_stairs and not _quadrant_pitch.is_empty() and not _seam_locked \
			and (_is_snapping or is_equal_approx(_current_yaw_deg, quadrant_to_yaw_deg(_committed_quadrant)))
	_lift_start = _lift
	# A new inspection may start before the last turn settles. Keep that
	# yaw moving. The new revision cancels its old commit, so the road is
	# evaluated only after the camera returns to its alignment pitch.
	if not (_choosing_axis and _is_snapping):
		_kill_active_tween()
	_is_snapping = false
	_is_dragging = true
	_drag_started_locked = _seam_locked
	_revision += 1
	_drag_yaw_start_deg = _current_yaw_deg
	view_drag_started.emit(_committed_quadrant, _revision)


func _update_drag(delta_px: Vector2) -> void:
	# Allow only the first few pixels past the tap threshold to correct a
	# shaky start. Once committed, drifting across the other axis is safe.
	if _choosing_axis:
		_inspecting = -delta_px.y > absf(delta_px.x) * 1.4
		_choosing_axis = delta_px.length() < 2.0 * drag_deadzone_px
		if _snap_tween != null:
			# A deliberate horizontal turn takes over from the moving pose.
			if not _inspecting:
				if _choosing_axis:
					return
				_kill_active_tween()
				_drag_yaw_start_deg = _current_yaw_deg
		elif _inspecting:
			_current_yaw_deg = _drag_yaw_start_deg
	if _inspecting:
		var span := maxf(80.0, get_viewport().get_visible_rect().size.y * 0.24)
		var pull := maxf(-delta_px.y - drag_deadzone_px, 0.0)
		_lift = smoothstep(0.0, 1.0, pull / span) * (1.0 - _lift_start) + _lift_start
		_apply_rig_transform()
		view_preview_updated.emit(_current_yaw_deg, _snap_target_quadrant, _revision)
		return
	var horizontal_delta_px := delta_px.x
	_lift = _lift_start * (1.0 - smoothstep(0.0, 96.0, absf(horizontal_delta_px)))
	var effective_dx: float = 0.0
	if absf(horizontal_delta_px) > drag_deadzone_px:
		effective_dx = horizontal_delta_px - signf(horizontal_delta_px) * drag_deadzone_px
	var raw_offset_deg: float = -effective_dx * drag_deg_per_px
	if _seam_locked or _drag_started_locked:
		_drag_started_locked = true
		var base_yaw: float = quadrant_to_yaw_deg(_committed_quadrant)
		var damped_deg: float = clampf(raw_offset_deg * 0.25, -locked_deflection_limit_deg, locked_deflection_limit_deg)
		_current_yaw_deg = wrapf(base_yaw + damped_deg, 0.0, 360.0)
		_apply_rig_transform()
		if _seam_locked and absf(raw_offset_deg) > 6.0 and not _blocked_notified_this_gesture:
			_blocked_notified_this_gesture = true
			_emit_lock_feedback()
		view_preview_updated.emit(_current_yaw_deg, _committed_quadrant, _revision)
		return

	_current_yaw_deg = wrapf(_drag_yaw_start_deg + raw_offset_deg, 0.0, 360.0)
	_apply_rig_transform()
	view_preview_updated.emit(_current_yaw_deg, yaw_deg_to_nearest_quadrant(_current_yaw_deg), _revision)


func _finish_drag_and_snap() -> void:
	var was_locked_drag: bool = _seam_locked or _drag_started_locked
	_is_dragging = false
	_drag_started_locked = false
	if was_locked_drag:
		_animate_return_to_locked_quadrant()
		return
	if _inspecting or (_choosing_axis and _snap_tween != null):
		_snap_to_quadrant_internal(_snap_target_quadrant)
	else:
		snap_to_nearest_quadrant()


func _animate_return_to_locked_quadrant() -> void:
	_kill_active_tween()
	_revision += 1
	var captured_rev: int = _revision
	var locked_yaw: float = _shortest_target_yaw_deg(_current_yaw_deg, quadrant_to_yaw_deg(_committed_quadrant))
	if is_equal_approx(_current_yaw_deg, locked_yaw) or snap_duration_sec <= 0.0:
		_is_snapping = false
		_current_yaw_deg = quadrant_to_yaw_deg(_committed_quadrant)
		_apply_rig_transform()
		return
	_is_snapping = true
	_snap_tween = create_tween()
	_snap_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_snap_tween.tween_method(_set_tween_yaw_deg, _current_yaw_deg, locked_yaw, 0.16)
	_snap_tween.finished.connect(func() -> void:
		if captured_rev != _revision:
			return
		_is_snapping = false
		_current_yaw_deg = quadrant_to_yaw_deg(_committed_quadrant)
		_apply_rig_transform()
	)


func _emit_lock_feedback() -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(18)
	rotation_blocked.emit(_committed_quadrant, _seam_lock_reason)


func step_quadrant(step_delta: int) -> int:
	if _seam_locked:
		_emit_lock_feedback()
		_nudge_locked_feedback(signf(float(step_delta)))
		return _revision
	var base_q: int = _committed_quadrant
	if _is_snapping or _inspecting:
		base_q = _snap_target_quadrant
	elif _is_dragging:
		base_q = yaw_deg_to_nearest_quadrant(_current_yaw_deg)
	if _is_dragging:
		# A key or HUD turn takes over this gesture. A final motion event
		# from the same press must not cancel the turn before release.
		_mouse_button_down = false
		_suppress_drag_until_all_touches_released = not _active_touches.is_empty()
	var next_q: int = posmod(base_q + step_delta, QUADRANT_COUNT)
	return snap_to_quadrant(next_q)


func _nudge_locked_feedback(direction_sign: float) -> void:
	if _is_dragging:
		return
	_kill_active_tween()
	_revision += 1
	var captured_rev: int = _revision
	var base_yaw: float = quadrant_to_yaw_deg(_committed_quadrant)
	if snap_duration_sec <= 0.0:
		_is_snapping = false
		_current_yaw_deg = base_yaw
		_apply_rig_transform()
		return
	var peak_yaw: float = base_yaw + direction_sign * 4.5
	_is_snapping = true
	_snap_tween = create_tween()
	_snap_tween.tween_method(_set_tween_yaw_deg, base_yaw, peak_yaw, 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_snap_tween.tween_method(_set_tween_yaw_deg, peak_yaw, base_yaw, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_snap_tween.finished.connect(func() -> void:
		if captured_rev != _revision:
			return
		_is_snapping = false
		_current_yaw_deg = base_yaw
		_apply_rig_transform()
	)


func snap_to_nearest_quadrant() -> int:
	if _seam_locked:
		_is_dragging = false
		_emit_lock_feedback()
		_animate_return_to_locked_quadrant()
		return _revision
	var nearest_q: int = yaw_deg_to_nearest_quadrant(_current_yaw_deg)
	return _snap_to_quadrant_internal(nearest_q)


func snap_to_quadrant(target_quadrant: int) -> int:
	var clamped_q: int = posmod(target_quadrant, QUADRANT_COUNT)
	if _seam_locked:
		_is_dragging = false
		_emit_lock_feedback()
		var base_yaw: float = quadrant_to_yaw_deg(_committed_quadrant)
		if not is_equal_approx(_current_yaw_deg, base_yaw):
			_animate_return_to_locked_quadrant()
		else:
			var diff_deg: float = _angle_diff_deg(base_yaw, quadrant_to_yaw_deg(clamped_q))
			var nudge_dir: float = signf(diff_deg) if absf(diff_deg) > 0.01 else 1.0
			_nudge_locked_feedback(nudge_dir)
		return _revision
	return _snap_to_quadrant_internal(clamped_q)


## Called by scene/navigation when a snap is rejected (e.g. no valid path to Core or seam occupied).
func revert_to_quadrant(safe_quadrant: int) -> int:
	var clamped_q: int = posmod(safe_quadrant, QUADRANT_COUNT)
	_committed_quadrant = clamped_q
	return _snap_to_quadrant_internal(clamped_q, true)


func _snap_to_quadrant_internal(clamped_q: int, allow_while_locked: bool = false) -> int:
	_is_dragging = false
	_drag_started_locked = false
	_inspecting = false
	_snap_target_quadrant = clamped_q
	_kill_active_tween()
	_revision += 1
	var captured_rev: int = _revision
	var target_yaw: float = _shortest_target_yaw_deg(_current_yaw_deg, quadrant_to_yaw_deg(clamped_q))

	if (is_equal_approx(_current_yaw_deg, target_yaw) and is_zero_approx(_lift)) or snap_duration_sec <= 0.0:
		_lift = 0.0
		_is_snapping = false
		_current_yaw_deg = quadrant_to_yaw_deg(clamped_q)
		_apply_rig_transform()
		_committed_quadrant = clamped_q
		view_snapped.emit(clamped_q, captured_rev)
		return captured_rev

	_is_snapping = true
	_snap_tween = create_tween()
	# A full key turn moves both pitch and yaw. Ease into it as well as out
	# so the first frame does not jump across a flight of stairs.
	if not _quadrant_pitch.is_empty() and (absf(target_yaw - _current_yaw_deg) >= 45.0 or _lift > 0.0):
		_snap_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_snap_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _lift > 0.0:
		_snap_tween.tween_method(func(height: float) -> void:
			if captured_rev == _revision:
				_lift = height
		, _lift, 0.0, snap_duration_sec)
		_snap_tween.parallel()
	_snap_tween.tween_method(_set_tween_yaw_deg, _current_yaw_deg, target_yaw, snap_duration_sec)
	_snap_tween.finished.connect(func() -> void:
		if captured_rev != _revision:
			return
		if not allow_while_locked and _seam_locked:
			_emit_lock_feedback()
			_animate_return_to_locked_quadrant()
			return
		_is_snapping = false
		_current_yaw_deg = quadrant_to_yaw_deg(clamped_q)
		_apply_rig_transform()
		_committed_quadrant = clamped_q
		view_snapped.emit(clamped_q, captured_rev)
	)
	return captured_rev


## Option A lock control: lock/unlock quadrant switching while any unit occupies an active seam.
func set_seam_lock(locked: bool, reason: String = "seam_occupied") -> void:
	_seam_locked = locked
	_seam_lock_reason = reason if locked else ""


func is_seam_locked() -> bool:
	return _seam_locked


func set_ortho_size(new_size: float) -> void:
	var clamped: float = clampf(new_size, min_ortho_size, max_ortho_size)
	if is_equal_approx(clamped, _ortho_size):
		return
	_ortho_size = clamped
	if _camera_3d != null:
		if _lift > 0.0:
			_apply_rig_transform()
		else:
			_camera_3d.size = _ortho_size
	zoom_changed.emit(_ortho_size)


func get_ortho_size() -> float:
	return _ortho_size


func get_camera_3d() -> Camera3D:
	return _camera_3d


func get_committed_quadrant() -> int:
	return _committed_quadrant


func get_current_yaw_deg() -> float:
	return _current_yaw_deg


func get_current_revision() -> int:
	return _revision


func is_transitioning() -> bool:
	return _is_dragging or _is_snapping


## Returns screen-space pixels per 1.0 world unit on the orthographic projection plane.
## Illusion validators should normalize pixel endpoint error by `bridge_width_units * get_pixels_per_world_unit()`.
func get_pixels_per_world_unit() -> float:
	var vp: Viewport = get_viewport()
	if vp == null or _ortho_size <= 0.0001:
		return 1.0
	var visible_rect: Rect2 = vp.get_visible_rect()
	# Godot Camera3D keep_aspect defaults to KEEP_HEIGHT, so `size` spans `visible_rect.size.y`.
	var axis_px: float = visible_rect.size.y if (_camera_3d == null or _camera_3d.keep_aspect == Camera3D.KEEP_HEIGHT) else visible_rect.size.x
	return maxf(1.0, axis_px) / (_camera_3d.size if _camera_3d != null else _ortho_size)


func project_world_to_screen(world_pos: Vector3) -> Vector2:
	if _camera_3d == null:
		return Vector2.ZERO
	return _camera_3d.unproject_position(world_pos)


func _set_tween_yaw_deg(val_deg: float) -> void:
	_current_yaw_deg = wrapf(val_deg, 0.0, 360.0)
	_apply_rig_transform()
	view_preview_updated.emit(_current_yaw_deg, yaw_deg_to_nearest_quadrant(_current_yaw_deg), _revision)


func _kill_active_tween() -> void:
	if _snap_tween != null and _snap_tween.is_valid():
		_snap_tween.kill()
	_snap_tween = null


static func quadrant_to_yaw_deg(quadrant: int) -> float:
	return QUADRANT_YAW_DEG[posmod(quadrant, QUADRANT_COUNT)]


static func yaw_deg_to_nearest_quadrant(yaw_deg: float) -> int:
	var wrapped: float = wrapf(yaw_deg, 0.0, 360.0)
	var best_q: int = 0
	var best_diff: float = 999.0
	for q: int in range(QUADRANT_COUNT):
		var diff: float = absf(_angle_diff_deg(wrapped, QUADRANT_YAW_DEG[q]))
		if diff < best_diff:
			best_diff = diff
			best_q = q
	return best_q


static func _shortest_target_yaw_deg(from_deg: float, to_deg: float) -> float:
	return from_deg + _angle_diff_deg(from_deg, to_deg)


static func _angle_diff_deg(from_deg: float, to_deg: float) -> float:
	return wrapf(to_deg - from_deg + 180.0, 0.0, 360.0) - 180.0
