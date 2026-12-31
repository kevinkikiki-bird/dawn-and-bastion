extends "res://ui/dawn/route_chart.gd"
## Continuous sea chart for both modes. Browsing never swaps a running board.
## The physical islands and their tactical view share one set of hit targets.
signal travel(number: int)
signal closed

const Pan = preload("res://ui/dawn/chart_pan.gd")
const Ocean = preload("res://ui/atlas/chart_ocean.gd")
const SHIP = preload("res://ui/atlas/skiff.svg")
const Progress = preload("res://scripts/defense/campaign_progress.gd")
const GROUPS: Array = [Stage.OPTICAL, Stage.MECHANICAL, Stage.CHALLENGE]
const GROUP_NAMES: Array[String] = ["星屿远征", "旋转守路", "机关海岛", "特别挑战"]
const HINTS: Dictionary = {
	1: "单路弯道", 2: "双路汇合", 3: "防空控场", 4: "三路双王",
	5: "双路钳击", 6: "飞鳐来袭", 7: "冰原双王", 8: "四门合围",
	100: "转视角接桥", 101: "星辉光渠", 102: "滑移浮台", 103: "高台折射",
	104: "双桥换向", 105: "对面接桥", 106: "三向接桥",
	107: "樱桥折返", 108: "双桥映月", 109: "四向接桥", 110: "双轨调兵",
	205: "棱光破雾", 206: "双轨追光", 207: "转桥折光",
}
const ICONS: Dictionary = {
	1: &"harvest", 2: &"magma", 3: &"frost", 4: &"thunder",
	5: &"crab", 6: &"ray", 7: &"hourglass", 8: &"boss",
	100: &"arrow", 101: &"shield", 102: &"mortar", 103: &"boss",
	104: &"ice_tower", 105: &"magma", 106: &"thunder",
	107: &"pearl", 108: &"compass", 109: &"prism", 110: &"anchor",
	201: &"budget", 202: &"relay", 203: &"tide", 204: &"breakwater",
	205: &"fog_bay", 206: &"light_dock", 207: &"rainbow",
}
const TILE_SIZE := Vector2(272, 304)
# Even in a 640 by 360 landscape window each tab has a 44 px hit area.
const HIT_HEIGHT := 88.0
const INSPECT_SECONDS := 0.4
const MINT := Color("#94ffe5")
const DEEP := Color("#052944")
const CHAPTER_ICONS := [&"compass", &"prism", &"anchor", &"budget"]
const LANDSCAPE_PATH := "res://ui/islands/island_%03d.png"
var _portraits: Dictionary = {}

var _back: Button
var _regular: Button
var _lens: Button
var _sail: Button
var _held: Button
var _current: int = Stage.SHOAL
var _progress: Progress
var _groups: Array[Button] = []
var _track: Control
var _pan := Pan.new()
var _group_index: int = -1
var _page: int = 0
var _optical_pan := 0.0
var _challenge_pan := 0.0
var _story_pan := 0.0
var _hover_t: Array[float] = []
var _grid: bool = false
var _zoom: float = 1.0
var _top_zoom: float = 1.0
var _footer: float
var _ocean: Ocean
var _focus: int = 0
var _keyboard_focus: bool = false
var _routes: bool = false
var _reveal: float = 0.0
var _touch: int = -1
var _touch_guide: bool = OS.has_feature("mobile")
var _hold_time := 0.0
var _hover_slot := -1
var _dwell := 0.0
var _begin: Vector2
var _last: Vector2
var _dragging := false
var _scrubbing := false
var _can_pan := false
var _mouse_down := false
var resumable: Dictionary = {}


func _make_background() -> Control:
	_ocean = Ocean.new()
	return _ocean


func extend_background(inset: float) -> void:
	super.extend_background(inset)
	_position_islands()


func _ready() -> void:
	super()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for i: int in range(-1, GROUPS.size()):
		var group := _item_button("Expedition" if i < 0 else "Group%d" % i, Vector2(164, HIT_HEIGHT))
		group.draw.connect(_draw_group.bind(group, i))
		_on_click(group, _group.bind(i))
		if i == -1:
			_regular = group
		else:
			_groups.append(group)
	_hover_t.resize(MAX_ISLANDS)
	_hover_t.fill(0.0)
	for i: int in range(MAX_ISLANDS):
		var tile := _item_button("Island%d" % i, TILE_SIZE)
		tile.draw.connect(_island.bind(tile, i))
		tile.mouse_entered.connect(_inspect.bind(i))
		tile.mouse_exited.connect(_stop_inspecting.bind(i))
		tile.button_down.connect(_look.bind(i))
		_on_click(tile, _choose.bind(i))
		_buttons.append(tile)
	_track = Control.new()
	_track.name = "SeaTrack"
	_track.size = Vector2(286, HIT_HEIGHT)
	_track.mouse_filter = MOUSE_FILTER_STOP
	_track.mouse_default_cursor_shape = CURSOR_DRAG
	_track.draw.connect(_draw_track)
	add_child(_track)
	_back = _item_button("Close", Vector2(140, HIT_HEIGHT))
	_on_click(_back, closed.emit)
	_back.draw.connect(_draw_back)
	_lens = _item_button("Routes", Vector2(136, HIT_HEIGHT))
	_lens.draw.connect(_draw_lens)
	_on_click(_lens, _toggle_routes)
	_sail = _item_button("Depart", Vector2(194, HIT_HEIGHT))
	_sail.draw.connect(_draw_sail)
	_on_click(_sail, _depart)
	resized.connect(_arrange)
	_arrange()


func _on_click(button: Button, action: Callable) -> void:
	button.button_down.connect(_arm.bind(button))
	button.pressed.connect(_release.bind(button, action))


func _arm(button: Button) -> void:
	_keyboard_focus = false
	_hold_time = 0.0
	_held = button


func _release(button: Button, action: Callable) -> void:
	if _held != button or not is_visible_in_tree() or not can_process():
		return
	_held = null
	action.call()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT,
			NOTIFICATION_VISIBILITY_CHANGED, NOTIFICATION_PAUSED]:
		_cancel_gesture()
		_keyboard_focus = false


func _travel_width() -> float:
	return minf(size.x - 32.0, 1490.0 * _zoom)


func _slot_center(index: int) -> Vector2:
	var slot := index % PAGE_SIZE
	var n := mini(PAGE_SIZE, _ids.size() - index + slot)
	var mid := size * 0.5
	if _ids.size() > PAGE_SIZE:
		mid.x += (floorf(float(index) / PAGE_SIZE) - _pan.fraction) * _travel_width()
	if _grid:
		var step := minf(size.x * 0.225, 191.0 * _zoom)
		var x := 0.0 if n == 3 and slot == 2 else (-step if slot % 2 == 0 else step)
		return mid + Vector2(x, (-185.0 if slot < 2 else 168.0) * _zoom)
	var span := minf(size.x - 82.0, 1450.0 * _zoom)
	var dx := span * (0.30 if n == 3 else 0.246)
	var height: float = [25.0, -84.0, 43.0, -53.0][slot] if n == 4 else [29.0, -77.0, 35.0][slot]
	return mid + Vector2((slot - (n - 1) * 0.5) * dx, height * _zoom)


func _position_islands() -> void:
	var edge := maxf(0, -_backdrop.offset_left)
	for i: int in range(_buttons.size()):
		var tile := _buttons[i]
		var exists := i < _ids.size()
		if exists:
			var at := _slot_center(i)
			_place_button(tile, at, _zoom)
			# Fade a partial island as it leaves the screen.
			var room := minf(at.x, size.x - at.x) + edge
			tile.modulate.a = smoothstep(-68 * _zoom, 104 * _zoom, room)
			exists = room > -68 * _zoom
		tile.visible = exists
	_track.queue_redraw()
	queue_redraw()


func _place_button(button: Button, center: Vector2, zoom: float) -> void:
	button.scale = Vector2.ONE * zoom
	button.position = (center - button.size * zoom * 0.5).round()


func _arrange() -> void:
	if not is_node_ready() and _sail == null:
		return
	_grid = size.y > size.x * 0.82
	_zoom = clampf(minf(size.x / 840.0, size.y / 1080.0), 0.96, 2.0) if _grid else clampf(minf((size.x - 90.0) / 1150.0, size.y / 720.0), 1.0, 1.36)
	_top_zoom = minf(1.24, minf(size.x / 1240.0, _zoom))
	var mid := size.x * 0.5
	var ribbon := 54.0 * _top_zoom
	for i: int in range(-1, _groups.size()):
		var group := _groups[i] if i >= 0 else _regular
		_place_button(group, Vector2(mid + (i - 0.5) * 172.0 * _top_zoom, ribbon), _top_zoom)
	_place_button(_back, Vector2(98.0 * _top_zoom, ribbon), _top_zoom)
	_place_button(_lens, Vector2(size.x - 166 * _top_zoom, ribbon), _top_zoom)
	_footer = size.y - 78 * _top_zoom
	_track.visible = _ids.size() > PAGE_SIZE
	_track.scale = Vector2.ONE * _top_zoom
	_track.position = (Vector2(185 * _top_zoom, _footer) - _track.size * _top_zoom * 0.5).round()
	_position_islands()
	_place_button(_sail, Vector2(size.x - 149 * _top_zoom, _footer), _top_zoom)
	queue_redraw()


func present(number: int, progress: Progress) -> void:
	_progress = progress
	_current = number
	_age = 0.0
	_group_index = -1
	for i: int in range(GROUPS.size()):
		if number in GROUPS[i]:
			_group_index = i
	_optical_pan = 0.0
	_challenge_pan = 0.0
	_story_pan = 0.0
	for i: int in range(Stage.NORMAL.size()):
		if _progress.unlocked(Stage.NORMAL[i]) and not _progress.preview:
			_story_pan = 1.0 if i >= PAGE_SIZE else 0.0
	_load_route(1.0 if _route().find(number) >= PAGE_SIZE else 0.0)
	show()


func _route() -> Array[int]:
	return Stage.NORMAL if _group_index < 0 else GROUPS[_group_index]


func _group(i: int) -> void:
	if i == _group_index:
		return
	_group_index = i
	_load_route([_story_pan, _optical_pan, 0.0, _challenge_pan][i + 1])


func _load_route(fraction: float) -> void:
	_cancel_gesture()
	_ids = _route()
	_pan.jump(fraction)
	_page = roundi(fraction)
	_hover_t.fill(0.0)
	_reveal = 0.0
	_ocean.set_region(_group_index, _page)
	_regular.queue_redraw()
	for button: Button in _groups:
		button.queue_redraw()
	for i: int in range(_buttons.size()):
		var tile := _buttons[i]
		tile.disabled = i >= _ids.size() or not _progress.unlocked(_ids[i])
		tile.mouse_default_cursor_shape = CURSOR_ARROW if tile.disabled else CURSOR_POINTING_HAND
		tile.queue_redraw()
	_arrange()
	_update_pan()
	var auto := _current if _current in _ids else _recommended_id()
	if _group_index < 0 and _progress.best.has(_current) and _recommended_id() > 0:
		auto = _recommended_id()
	if auto > 0 and _in_frame(_ids.find(auto)):
		_look(_ids.find(auto))
	else:
		_look(_page * PAGE_SIZE)
	_sync_sheet()


# Keep the open group ready while a finger drags across the old seam. Closing
# the chart releases every portrait and the full-size tactical render target.
func _sync_sheet() -> void:
	_portraits.clear()
	if _routes and is_visible_in_tree():
		super()
		return
	_sheet.size = Vector2i(2, 2)
	if is_visible_in_tree():
		for id: int in _ids:
			_portraits[id] = load(LANDSCAPE_PATH % id)


func _toggle_routes() -> void:
	_held = null
	_routes = not _routes
	_sync_sheet()
	_lens.queue_redraw()
	_reveal = 0.0


# Travelling across the chart to the bottom button can briefly cross a
# different island. Only a deliberate hover should move the destination.
func _inspect(slot: int) -> void:
	if _touch < 0 and _held == null and not _mouse_down and not _pan.moving():
		_hover_slot = slot
		_dwell = 0.0


func _stop_inspecting(slot: int) -> void:
	if _hover_slot == slot:
		_hover_slot = -1


func _look(slot: int, keyboard: bool = false) -> void:
	_hover_slot = -1
	if slot >= _ids.size() or slot < 0:
		return
	_keyboard_focus = keyboard
	_focus = slot
	_sail.disabled = _buttons[slot].disabled
	_sail.mouse_default_cursor_shape = CURSOR_ARROW if _sail.disabled else CURSOR_POINTING_HAND
	_sail.queue_redraw()
	queue_redraw()


func refresh_departure() -> void:
	_sail.queue_redraw()
	queue_redraw()


func _depart() -> void:
	_choose(_focus)


func _recommended_id() -> int:
	if _progress == null:
		return -1
	for i: int in range(_ids.size()):
		var id := _ids[i]
		if not _in_frame(i) or id == Stage.PRACTICE or not _progress.unlocked(id):
			continue
		var cleared: int = _progress.endless_best if id == Stage.ENDLESS else _progress.best.get(id, 0)
		if cleared == 0:
			return id
	return -1


func _choose(index: int) -> void:
	if index < 0 or index >= _ids.size():
		return
	var id: int = _ids[index]
	if not _progress.unlocked(id):
		return
	if _current == id:
		closed.emit()
	else:
		travel.emit(id)


func navigate(code: int) -> void:
	_set_touch_guide(false)
	_cancel_gesture()
	match code:
		KEY_L, KEY_ESCAPE: closed.emit()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			# The suggested island is not a selection. A stray battle shortcut
			# must not leave the chart or unpause an active wave.
			if _keyboard_focus:
				_depart()
		KEY_M: _toggle_routes()
		KEY_UP, KEY_DOWN, KEY_V:
			_group(posmod(_group_index + 1 + (-1 if code == KEY_UP else 1), GROUP_NAMES.size()) - 1)
		KEY_LEFT, KEY_RIGHT:
			if _ids.size() > PAGE_SIZE:
				_page = int(code == KEY_RIGHT)
				_pan.jump(float(_page))
				_update_pan()
				_look(_page * PAGE_SIZE)
		KEY_A, KEY_D:
			var i := posmod(_focus + (-1 if code == KEY_A else 1), _ids.size())
			if not _in_frame(i):
				_pan.glide(_pan.fraction + (_slot_center(i).x - size.x * 0.5) / _travel_width())
			_look(i, true)
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
			var slot := code - KEY_1
			if is_equal_approx(_pan.fraction, 1.0) and slot < PAGE_SIZE:
				slot += PAGE_SIZE
			if _in_frame(slot):
				_choose(slot)


func _in_frame(i: int) -> bool:
	if i < 0 or i >= _ids.size():
		return false
	var x := _slot_center(i).x
	return minf(x, size.x - x) >= 90.0 * _zoom


func _update_pan() -> void:
	if _group_index == -1:
		_story_pan = _pan.fraction
	elif _group_index == 0:
		_optical_pan = _pan.fraction
	elif _group_index == 2:
		_challenge_pan = _pan.fraction
	_page = roundi(_pan.fraction)
	_ocean.set_pan(_pan.fraction)
	_position_islands()
	if _keyboard_focus or _in_frame(_focus):
		return
	# Keep departure tied to a visible destination even between regions.
	var nearest := 0
	var best := INF
	for i: int in range(_ids.size()):
		var distance := absf(_slot_center(i).x - size.x * 0.5)
		if distance < best:
			best = distance
			nearest = i
	_look(nearest)


func _cancel_gesture() -> void:
	_held = null
	_touch = -1
	_mouse_down = false
	_hover_slot = -1
	_dragging = false
	_scrubbing = false
	_can_pan = false
	_pan.stop()


func _begin_gesture(point: Vector2) -> void:
	_hover_slot = -1
	_begin = point
	_last = point
	_dragging = false
	_scrubbing = _track.visible and _track.get_global_rect().has_point(point)
	_can_pan = _track.visible and point.y > 100 * _top_zoom and point.y < _footer - 48 * _top_zoom
	# Touching a moving island should brake the chart without sailing away.
	if _can_pan and absf(_pan.velocity) > 0.15:
		_dragging = true
		_held = null
	_pan.stop()
	if _scrubbing:
		_scrub(point)


func _scrub(point: Vector2) -> void:
	var local := _track.get_global_transform().affine_inverse() * point
	_keyboard_focus = false
	_pan.jump(inverse_lerp(60.0, _track.size.x - 60.0, local.x))
	_update_pan()


func _move_gesture(point: Vector2) -> void:
	if _scrubbing:
		_scrub(point)
		return
	var delta := point - _begin
	if not _dragging:
		if delta.length() < 10.0 * _zoom:
			return
		_held = null
		if not _can_pan or absf(delta.x) < absf(delta.y):
			return
		_dragging = true
		_keyboard_focus = false
	if point.x != _last.x:
		_pan.drag((_last.x - point.x) / _travel_width())
		_last = point
		_update_pan()


func _end_gesture(point: Vector2) -> void:
	_move_gesture(point)
	if _dragging or _scrubbing:
		_held = null
		_pan.release()
	_dragging = false
	_scrubbing = false
	_mouse_down = false
	_touch = -1


func _set_touch_guide(enabled: bool) -> void:
	if _touch_guide == enabled:
		return
	_touch_guide = enabled
	_lens.queue_redraw()
	for button: Button in _groups + [_regular]:
		button.queue_redraw()
	queue_redraw()


func _input(event: InputEvent) -> void:
	# Remember the input that opened the chart, including a touch on the
	# battlefield's entry button. Hidden charts must never consume it.
	if event is InputEventScreenTouch and event.pressed:
		_set_touch_guide(true)
	elif event is InputEventKey and event.pressed:
		_set_touch_guide(false)
	elif event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		_set_touch_guide(false)
	if not is_visible_in_tree() or _ids.is_empty():
		return
	# On cancellation the emulated mouse-up may arrive before touch-up.
	if event.is_canceled():
		_cancel_gesture()
		return
	if event is InputEventScreenTouch:
		# Button presses use the emulated mouse. Handle each physical drag
		# exactly once, even if a second finger lands during the gesture.
		get_viewport().set_input_as_handled()
		if event.pressed:
			if _touch == -1:
				_touch = event.index
				_begin_gesture(event.position)
			else:
				_held = null
		elif event.index == _touch:
			_end_gesture(event.position)
	elif event is InputEventScreenDrag and _touch == event.index:
		_move_gesture(event.position)
	elif event.device != InputEvent.DEVICE_ID_EMULATION and _touch < 0:
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT:
				if event.pressed:
					_mouse_down = true
					_begin_gesture(event.position)
				elif _mouse_down:
					_end_gesture(event.position)
			elif event.pressed and _track.visible and event.button_index in [
					MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				var dir := -1.0 if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT] else 1.0
				_nudge(dir * event.factor * 0.12)
		elif event is InputEventMouseMotion and _mouse_down:
			_move_gesture(event.position)
		elif event is InputEventPanGesture and _track.visible:
			_nudge((event.delta.x if absf(event.delta.x) > absf(event.delta.y) else event.delta.y) * 0.035)


func _nudge(amount: float) -> void:
	_cancel_gesture()
	_keyboard_focus = false
	_pan.jump(_pan.fraction + amount)
	_update_pan()
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not _dragging and _pan.moving():
		_pan.advance(delta)
		_update_pan()
	# Touch has no hover. A held island stays selected for inspection,
	# while releasing a short tap still goes there directly.
	if _touch >= 0 and _held in _buttons:
		_hold_time += delta
		if _hold_time >= INSPECT_SECONDS:
			_held = null
	if _hover_slot >= 0 and _held == null:
		_dwell += delta
		if _dwell >= 0.135:
			_look(_hover_slot)
	_age += delta
	_reveal = minf(1.0, _reveal + delta * 3.6)
	for i: int in range(_ids.size()):
		var tile := _buttons[i]
		var target := 1.0 if _focus == i and not tile.disabled else 0.0
		_hover_t[i] = move_toward(_hover_t[i], target, delta * 7.5)
		tile.queue_redraw()
	queue_redraw()


func _words(canvas: Control, center: Vector2, words: String, height: int, ink: Color, shadow := true) -> void:
	var font := get_theme_default_font()
	var rect := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, height)
	var at := (center + Vector2(-rect.x * 0.5, height * 0.34)).round()
	if shadow:
		canvas.draw_string_outline(font, at + Vector2.DOWN, words, HORIZONTAL_ALIGNMENT_LEFT, -1, height, 3, Color(DEEP, 0.68))
	canvas.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, height, ink)


func _brush(canvas: Control, p: Vector2, length: float, tint: Color, width: float = 3.0) -> void:
	var line := PackedVector2Array()
	for i: int in range(-12, 13):
		var u := i / 12.0
		line.append(p + Vector2(u * length * 0.5, u * u * 2.8))
	canvas.draw_polyline(line, tint, width, true)
	for side: int in [-1, 1]:
		Hud._star(canvas, p + Vector2(side * (length * 0.5 + 9), 3), 4, tint)


func _draw_group(button: Button, i: int) -> void:
	var active := i == _group_index
	var over := button.is_hovered()
	var tint := CHART_GOLD if active else (WHITE if over else Color("#ceecf1"))
	var at := button.size * 0.5 + Vector2.DOWN * (1 if button.button_pressed else -2)
	if active or over:
		_shine(button, at, Vector2(100, 42), Color(MINT, 0.16 if active else 0.10))
	_item(button, at - Vector2(49, 0), 43 if active or over else 38, CHAPTER_ICONS[i + 1], 1.0 if active or over else 0.85)
	_words(button, at + Vector2(19, 0), GROUP_NAMES[i + 1], 21 if active or _touch_guide else 19, tint)
	if active:
		_brush(button, at + Vector2(0, 26), 110.0, tint)


func _draw_back() -> void:
	var ink := CHART_GOLD if _back.is_hovered() else WHITE
	var p := Vector2(19, _back.size.y * 0.5 + (2 if _back.button_pressed else 0))
	_back.draw_polyline([p + Vector2(6, -7), p + Vector2(-1, 0), p + Vector2(6, 7)], ink, 3.2, true)
	_words(_back, p + Vector2(63, 0), "返回海岛", 18, ink)


func _draw_lens() -> void:
	var tint := CHART_GOLD if _lens.is_hovered() or _routes else WHITE
	var at := _lens.size * 0.5 + Vector2.DOWN * (2 if _lens.button_pressed else 0)
	var p := at - Vector2(40, 0)
	if _routes:
		_lens.draw_polyline([p + Vector2(-14, 8), p + Vector2(-4, -8), p + Vector2(2, 0),
				p + Vector2(7, -6), p + Vector2(14, 8), p + Vector2(-14, 8)], tint, 2.0, true)
		_lens.draw_circle(p + Vector2(6, -11), 3.5, tint, true, -1, true)
	else:
		var trail: PackedVector2Array = [p + Vector2(-9, 6), p + Vector2(0, -8), p + Vector2(10, 4)]
		_lens.draw_polyline(trail, tint, 1.8, true)
		for q: Vector2 in trail:
			_lens.draw_circle(q, 4.1, tint, true, -1, true)
			_lens.draw_circle(q, 2.1, DEEP, true, -1, true)
	if _touch_guide:
		_words(_lens, at + Vector2(12, 0), "看实景" if _routes else "看路线", 20, tint)
	else:
		_words(_lens, at + Vector2(-1, 0), "实景" if _routes else "路线", 17, tint)
		Hud._key_badge(_lens, at + Vector2(38, 0), "M")


func _draw_track() -> void:
	# A miniature sailing line doubles as a thumb-sized scrubber. The bright
	# interval follows the range on screen, including a partial crossing.
	var y := _track.size.y * 0.5
	var width := _track.size.x
	var f := _pan.fraction
	_words(_track, Vector2(26, y), "试炼" if _group_index == 2 else "近海", 18, WHITE.lerp(MINT, 1.0 - f))
	_words(_track, Vector2(width - 26, y), "追光" if _group_index == 2 else "远海", 18, WHITE.lerp(MINT, f))
	var a := Vector2(60, y)
	var b := Vector2(width - 60, y)
	_track.draw_line(a, b, Color(MINT, 0.40), 2.0, true)
	var p := a.lerp(b, f)
	for i: int in range(_ids.size()):
		var t := float(i) / (_ids.size() - 1)
		var mark := a.lerp(b, t)
		_track.draw_circle(mark, 3.0, Color(WHITE, 0.78 if _in_frame(i) else 0.32), true, -1, true)
	_shine(_track, p, Vector2(23, 23), Color(MINT, 0.45))
	_track.draw_circle(p, 11, DEEP, true, -1, true)
	_track.draw_arc(p, 10, 0, TAU, 36, MINT, 1.8, true)
	Hud._star(_track, p, 7.5, CHART_GOLD)


func _name(id: int) -> String:
	return "守路练习场" if id == Stage.PRACTICE else _stages[id].title


func _draw_sail() -> void:
	if _ids.is_empty():
		return
	_sail.draw_set_transform(Vector2.DOWN * (_sail.size.y - 60) * 0.5)
	var id := _ids[_focus]
	var available := not _sail.disabled
	var down := 3 if _sail.button_pressed else 0
	var shade := Color("#ae6c34") if available else Color("#112e48")
	var tint := CHART_GOLD if available else Color("#35536d")
	if available and _sail.is_hovered():
		tint = tint.lightened(0.22)
	var ink := INK if available else Color("#b6d5df")
	var box := StyleBoxFlat.new()
	box.bg_color = shade
	box.set_corner_radius_all(30)
	box.corner_detail = 12
	_sail.draw_style_box(box, Rect2(0, 4, _sail.size.x, 56))
	box.bg_color = tint
	_sail.draw_style_box(box, Rect2(0, down, _sail.size.x, 56))
	var label := "前往海岛"
	if not available:
		label = "尚未解锁"
	elif id == _current:
		label = "返回驻守"
	elif resumable.has(id):
		label = "继续驻守"
	elif id in Stage.CHALLENGE:
		label = "开始挑战"
	elif id == Stage.PRACTICE:
		label = "进入练习场"
	elif _progress.best.has(id):
		label = "重返海岛"
	var at := Vector2(96, 28 + down)
	_words(_sail, at - Vector2(11, 0), label, 20, ink, false)
	if available:
		var p := at + Vector2.RIGHT * 57
		_sail.draw_polyline([p + Vector2(-4, -6), p + Vector2(2, 0), p + Vector2(-4, 6)], ink, 3.2, true)
		Hud._star(_sail, at + Vector2(71, -14), 4, WHITE)
	_sail.draw_set_transform(Vector2.ZERO)


func _mission(id: int) -> String:
	match id:
		Stage.PRACTICE: return "对齐桥口  ·  自由试守"
		Stage.BUDGET: return "330 金布防  ·  3 夜"
		Stage.RELAY: return "转桥点灯  ·  4 夜"
		Stage.ENDLESS: return "四路来袭  ·  无尽"
		Stage.BREAKWATER: return "拦路点火  ·  3 夜"
	var stage: Stage = _stages[id]
	return "%s  ·  %d 夜" % [HINTS[id], stage.waves.size()]


func _summary(id: int) -> String:
	if not _progress.unlocked(id):
		return "守住「%s」后解锁" % _name(id - 1)
	match id:
		Stage.PRACTICE: return "布置三座箭塔，转动视角让来敌分流"
		Stage.BUDGET: return "白昼免费重布，入夜锁阵。没有收入、灵田和雷击"
		Stage.RELAY: return "按顺序对准桥口，每站停留 1.5 秒，清场前点亮全部信标"
		Stage.BREAKWATER: return "直路放潮盾礁，台座建引火灯塔。让箭穿过灯火，转桥把敌人引向盾前"
		Stage.FOG_BAY: return "让棱光沿路照穿雾壳，再用箭塔追击。转动 90°，光带随之换向"
		Stage.LIGHT_DOCK: return "把棱光塔装上浮台，沿轨道调往另一条航道，照亮两路敌人"
		Stage.RAINBOW: return "转动一次，同时改变光带和断桥。照亮前队，再接通后队的捷径"
		Stage.ENDLESS: return "每 5 夜迎战领主，满级塔可过载。最佳纪录 %d 夜" % _progress.endless_best
	var stage: Stage = _stages[id]
	var gates := "%d 处入口" % stage.entrances() if stage.gaps.is_empty() else "%d 座断桥" % stage.gaps.size()
	return "%s    ·    %d 座塔位    ·    %d 块灵田    ·    起始 %d 金" % [
			gates, stage.pads.size() + stage.rails.size(), stage.farm_limit, stage.initial_gold]


func _draw() -> void:
	if not visible or _progress == null or _ids.is_empty():
		return
	if _group_index != 2:
		_draw_sea_lanes()
	var focused := _ids[_focus]
	var footer := Vector2(size.x * 0.5, _footer)
	draw_set_transform(footer, 0.0, Vector2.ONE * _top_zoom)
	var label := _name(focused)
	if not _buttons[_focus].disabled:
		label += "    ·    " + resumable.get(focused, _mission(focused))
	_words(self, Vector2(0, -12), label, 20, WHITE)
	_words(self, Vector2(0, 15), _summary(focused), 18 if _touch_guide else 15, Color("#c1e5ec"))
	var fw := get_theme_default_font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_item(self, Vector2(-fw * 0.5 - 29, -12), 44, ICONS[focused])
	if not _track.visible:
		var start := Vector2(-size.x * 0.5 / _top_zoom + 172, 0)
		_words(self, start, "各岛可独立挑战" if _group_index == 2 else "机关海岛  ·  4 座", 17, MINT)
	var caption := "数字键选岛   ·   A/D 查看，回车启航   ·   V 换组"
	if _track.visible:
		caption += "   ·   拖动浏览，← → 定位"
	caption += "   ·   L 返回"
	if _touch_guide:
		caption = "轻点海岛出发    ·    长按查看详情"
		if _track.visible:
			caption += "    ·    左右拖动探索群岛"
	if _progress.preview:
		caption += "    ·    试玩不存档"
	_words(self, Vector2(0, 54), caption, 17 if _touch_guide else 14, Color("#b4dfea") if _touch_guide else Color("#a0cdde"))
	draw_set_transform(Vector2.ZERO)


func _draw_sea_lanes() -> void:
	var rec_id := _recommended_id()
	var count := _ids.size()
	for i: int in range(count - 1):
		if _grid and i % 2 == 1:
			continue
		var ca := _slot_center(i) + Vector2.UP * 53.0 * _zoom
		var cb := _slot_center(i + 1) + Vector2.UP * 53.0 * _zoom
		if cb.x < _backdrop.offset_left or ca.x > size.x - _backdrop.offset_left:
			continue
		var ctrl := (ca + cb) * 0.5 + Vector2(0, -172 if i % 2 == 0 else -135) * _zoom
		var known := _progress.unlocked(_ids[i + 1])
		var frontier := _ids[i + 1] == rec_id
		var ink := CHART_GOLD if frontier else (WHITE if known else Color("#cee5ef90"))
		var inset := 0.30 if _routes else 0.34
		var start := _quad_bezier(ca, ctrl, cb, inset)
		for n: int in range(1, 14):
			var fraction := lerpf(inset, 1.0 - inset, n / 13.0)
			var end := _quad_bezier(ca, ctrl, cb, fraction)
			if n % 2 == 1 and n != 7:
				draw_line(start, end, Color(DEEP, 0.28), 4.0 * _zoom, true)
				draw_line(start, end, ink, 2.5 * _zoom, true)
			start = end
		var p := _quad_bezier(ca, ctrl, cb, 0.5)
		if frontier:
			_shine(self, p, Vector2(19, 19) * _zoom, Color(CHART_GOLD, 0.45))
			Hud._star(self, p, (8.0 + sin(3 * _age)) * _zoom, WHITE)
		else:
			var dir := (cb - ca).normalized() * 7.0 * _zoom
			var arrow: PackedVector2Array = [p - dir.rotated(0.8), p + dir * 0.48, p - dir.rotated(-0.8)]
			draw_polyline(arrow, DEEP, 4.5 * _zoom, true)
			draw_polyline(arrow, ink, 2.4 * _zoom, true)


func _island(tile: Button, i: int) -> void:
	if _progress == null or i >= _ids.size():
		return
	var id := _ids[i]
	var current := id == _current
	var locked := tile.disabled
	var ht := _hover_t[i]
	var rec := id == _recommended_id() and not current and _group_index != 2
	var tint := CHART_GOLD if rec else MINT
	var enter := smoothstep(0.0, 0.72, _reveal - (i % PAGE_SIZE) * 0.082)
	var lift := sin(_age * 1.7 + i * 1.5) * 2.0 + (1.0 - enter) * 11.0 - ht * 5.0
	var center := Vector2(136, 103)
	var pressing := tile.button_pressed and _held == tile
	var scale_up := 0.965 + enter * 0.035 + ht * 0.035 - (0.04 if pressing else 0.0)
	var base := center + Vector2.DOWN * 19.0
	_shine(tile, base, Vector2(161, 108), Color(Color("#79ffe1"), 0.18 if locked else 0.54))
	_shine(tile, base + Vector2(3, 12), Vector2(129, 79), Color(DEEP, 0.68))
	for k: int in range(2):
		var t := fposmod(_age * 0.25 + i * 0.28 + k * 0.5, 1.0)
		var r := Vector2(107 + t * 39, 52 + t * 35)
		_draw_ellipse_arc(tile, base, r, Color(SEA_FOAM, (1.0 - t) * 0.38), 1.5)
	if ht > 0.02:
		_draw_ellipse_arc(tile, base, Vector2(141, 83), Color(tint, 0.86 * ht), 2.6)
	tile.draw_set_transform(center + Vector2(0, lift + (4 if pressing else 0)) - MAP_CENTER * scale_up, 0, Vector2.ONE * scale_up)
	if _routes:
		tile.draw_texture_rect_region(_sheet.get_texture(), Rect2(Vector2.ZERO, STAMP_SIZE), _stamp_rect(i))
		_draw_motion(tile, id, _miniature(id), locked)
	else:
		var portrait: Texture2D = _portraits[id]
		var span := portrait.get_size() * ((259.0 if _ids.size() != 7 or i < PAGE_SIZE else 281.0) / portrait.get_width())
		var shade := Color(0.55, 0.74, 0.85, 0.71) if locked else Color.WHITE
		tile.draw_texture_rect(portrait, Rect2(MAP_CENTER - span * 0.5, span), false, shade)
	tile.draw_set_transform(Vector2.ZERO)
	if locked:
		_draw_lock_emblem(tile, center)
	var words := _name(id)
	var title_color := Color("#c3dce7") if locked else (CHART_GOLD if i == _focus else WHITE)
	var offset := Vector2(136, 225)
	_shine(tile, offset + Vector2(0, 19), Vector2(166, 61), Color(DEEP, 0.92))
	var number := i + 1
	var w := tile.get_theme_default_font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var badge := offset + Vector2(-w * 0.5 - 11, 0)
	_draw_number_badge(tile, badge, number, current, rec, locked, _island_accent(id))
	if pressing and _touch >= 0:
		tile.draw_arc(badge, 18, -PI * 0.5, TAU * _hold_time / INSPECT_SECONDS - PI * 0.5, 32, CHART_GOLD, 2.5, true)
	_words(tile, offset + Vector2(13, 0), words, 22, title_color)
	var detail := _mission(id) if not locked else "守住第 %d 关后解锁" % (id - 1)
	_words(tile, offset + Vector2.DOWN * 28, detail, 18 if _touch_guide else 15, Color("#c0dce5") if locked else Color("#ecfffd"))
	if id == Stage.ENDLESS:
		_words(tile, offset + Vector2.DOWN * 53, "最佳 %d 夜" % _progress.endless_best, 16, CHART_GOLD)
	elif not locked and id != Stage.PRACTICE:
		_draw_star_row(tile, offset + Vector2.DOWN * 52, _progress.best.get(id, 0))
	if current:
		_draw_ship(tile, Vector2(12, 166) if id in Stage.CHALLENGE else Vector2(41, 160))
	elif (resumable.has(id) or rec) and id not in Stage.CHALLENGE:
		_draw_status_pill(tile, Vector2(136, 4 if _routes else -16), "驻守中" if resumable.has(id) else "下一站", tint, INK, 76)
	if id in Stage.CHALLENGE:
		_item(tile, Vector2(9, 10 + lift * 0.45), 54, ICONS[id])


func _draw_ship(tile: Button, p: Vector2) -> void:
	p.y += sin(_age * 2.7) * 2
	for i: int in range(2):
		var a := fposmod(_age * 0.6 + 0.5 * i, 1.0)
		var wake := p + Vector2(-20 - a * 24, 18 + a * 6)
		tile.draw_line(wake - Vector2(5, 0), wake + Vector2(5, -1), Color(WHITE, 1 - a), 2.5, true)
		tile.draw_line(wake + Vector2(3, 5), wake + Vector2(16, 4), Color(MINT, 1 - a), 2.0, true)
	_shine(tile, p + Vector2(0, 17), Vector2(39, 15), Color(DEEP, 0.82))
	tile.draw_texture_rect(SHIP, Rect2(p - Vector2(32, 32), Vector2(64, 64)), false)


func _lettering(button: Button, at: Vector2, width: float, words: String, height: int, ink: Color, shadow := false) -> void:
	var font := get_theme_default_font()
	var h := roundi(height * button.scale.x)
	button.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / button.scale.x)
	if shadow:
		button.draw_string(font, (at + Vector2(0, 2)) * button.scale.x, words, HORIZONTAL_ALIGNMENT_CENTER,
				width * button.scale.x, h, Color(INK, 0.56))
	button.draw_string(font, at * button.scale.x, words, HORIZONTAL_ALIGNMENT_CENTER, width * button.scale.x, h, ink)
	button.draw_set_transform(Vector2.ZERO)


func _draw_number_badge(tile: Button, p: Vector2, num: int, is_cur: bool, is_rec: bool, locked: bool, accent: Color) -> void:
	var fill: Color = Color("#24485c") if locked else (MINT if is_cur else (CHART_GOLD if is_rec else Color("#18455b")))
	var ring: Color = Color(LOCK_MIST, 0.65) if locked else (WHITE if (is_cur or is_rec) else accent)
	var text_col: Color = LOCK_MIST.lightened(0.3) if locked else (INK if (is_cur or is_rec) else WHITE)
	tile.draw_circle(p + Vector2(0, 2), 14.5, Color(INK, 0.45), true, -1, true)
	tile.draw_circle(p, 14.0, fill, true, -1, true)
	tile.draw_arc(p, 14.0, 0.0, TAU, 28, ring, 2.0, true)
	_lettering(tile, p + Vector2(-12.0, 6.0), 24, str(num), 15, text_col)


func _island_accent(id: int) -> Color:
	match id:
		1: return Color("#67e6a8")
		2: return Color("#ffab6b")
		3: return Color("#78e5ff")
		4: return Color("#d49cff")
		5: return Color("#9ff98f")
		6: return Color("#ff9e63")
		7: return Color("#a9e9ff")
		8: return CHART_GOLD
		100: return Color("#7df2e0")
		101, 104: return Color("#ff9eb0")
		102, 105: return Color("#ffd174")
		103, 106: return Color("#62f0b8")
		107: return Color("#ff91b9")
		108: return Color("#88acff")
		109: return Color("#78ffd9")
		110: return Color("#5bddff")
		_: return CHART_GOLD


func _draw_status_pill(tile: Button, center: Vector2, label: String, fill: Color, text_col: Color, width: float = 64.0) -> void:
	var sz: Vector2 = Vector2(width, 24.0)
	var pill: StyleBoxFlat = StyleBoxFlat.new()
	pill.bg_color = fill
	pill.set_corner_radius_all(12)
	pill.border_width_bottom = 2
	pill.border_color = fill.darkened(0.24)
	tile.draw_style_box(pill, Rect2(center - sz * 0.5, sz))
	_lettering(tile, center + Vector2(-sz.x * 0.5, 5.0), sz.x, label, 13, text_col)


func _draw_star_row(tile: Button, p: Vector2, stars: int) -> void:
	for s: int in range(3):
		var sp := p + Vector2((s - 1) * 24, 1 if s != 1 else -1)
		var earned := s < stars
		var shape := PackedVector2Array()
		for i: int in range(10):
			var angle := i * PI / 5.0
			shape.append(sp + Vector2.UP.rotated(angle) * (9.5 if i % 2 == 0 else 5.2))
		tile.draw_colored_polygon(shape, CHART_GOLD if earned else Color("#114567ab"))
		shape.append(shape[0])
		tile.draw_polyline(shape, Color("#fff2b2") if earned else Color("#b4eaf39f"), 1.3, true)
		if earned:
			Hud._star(tile, sp - Vector2(1, 1), 4.2, WHITE)


func _draw_lock_emblem(tile: Button, p: Vector2) -> void:
	tile.draw_circle(p, 24.0, Color("#0d2538", 0.72), true, -1, true)
	tile.draw_arc(p, 24.0, 0.0, TAU, 32, Color(LOCK_MIST, 0.65), 1.8, true)
	tile.draw_arc(p + Vector2(0.0, -4.0), 7.5, PI, TAU, 16, Color("#d4e4f0"), 2.8, true)
	var body: StyleBoxFlat = StyleBoxFlat.new()
	body.bg_color = Color("#b8cddd")
	body.set_corner_radius_all(4)
	body.border_width_bottom = 2
	body.border_color = Color("#637d94")
	tile.draw_style_box(body, Rect2(p + Vector2(-10.0, -3.0), Vector2(20.0, 15.0)))
	tile.draw_circle(p + Vector2(0.0, 3.5), 2.4, INK, true, -1, true)
