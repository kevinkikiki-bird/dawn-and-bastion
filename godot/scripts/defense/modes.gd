extends Node
## Each mode keeps its own world, clock, pointer state and formation. Only the
## selected viewport draws, accepts input or advances simulation.
const Normal = preload("res://scripts/defense/campaign_sandbox.gd")
const Event = preload("res://scenes/main/defense_sandbox.tscn")
const View = preload("res://scripts/defense/defense_view.gd")
const Hud = preload("res://scripts/defense/defense_hud.gd")
const Score = preload("res://scripts/audio/island_score.gd")
const MusicButton = preload("res://ui/music_button.gd")
const Pause = preload("res://ui/island_pause.gd")

const Progress = preload("res://scripts/defense/campaign_progress.gd")
const Stage = Progress.Stage

enum Mode { CAMPAIGN, EVENT }
var current: int = -1
var active: View
var boards: Array[View] = [null, null]
var progress: Progress = Progress.new()
var music: Score = Score.new()
var _level: int = Stage.SHOAL
var _event_level: int = Stage.PRACTICE
var _practice_map: Voyage
var _practice_link: Button
const Voyage = preload("res://ui/dawn/voyage.gd")
var _islands: Dictionary = {}
var _panels: Dictionary = {}
var _trim_idle_islands := OS.has_feature("mobile")
var _tabs: Array[Button] = []
var _sound: MusicButton
var _pause_menu: Pause
var _pause_button: Button
var _side_inset := 0.0
var _pig_playlist := View.PigLauncher.Playlist.new()


func _ready() -> void:
	# Scripted checks use isolated progress. Preview any island without
	# recording stars or unlocking anything in the real save.
	var initial_mode: int = Mode.CAMPAIGN
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--preview-mine" or arg.begins_with("--preview="):
			var id: int = 2 if arg == "--preview-mine" else arg.get_slice("=", 1).to_int()
			if id in Stage.EVENTS:
				progress.preview = true
				_event_level = id
				initial_mode = Mode.EVENT
			elif id in Stage.NORMAL:
				progress.preview = true
				_level = id
	music.name = "IslandScore"
	# The main window owns playback. Off-screen boards stay silent unless
	# Godot is capturing a movie, which also needs the actual mix.
	var main_window: bool = get_tree().current_scene == self and DisplayServer.get_name() != "headless"
	music.output_enabled = main_window or not Engine.get_write_movie_path().is_empty()
	add_child(music)
	if main_window:
		get_tree().auto_accept_quit = false
		get_tree().quit_on_go_back = false
		get_window().close_requested.connect(_close_game, CONNECT_ONE_SHOT)
	if not progress.preview and get_tree().current_scene == self:
		progress.open(Progress.SAVE_PATH)
		music.load_preferences(Score.PREFERENCES)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	var bar: Control = Control.new()
	bar.name = "Modes"
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	bar.offset_left = -226
	bar.offset_right = 214
	bar.offset_top = 30
	bar.offset_bottom = 84
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bar)
	for i: int in range(2):
		var button: Button = Button.new()
		button.name = ["Campaign", "Event"][i]
		button.text = ["常规  ·  星屿远征", "活动  ·  纪念碑幻境"][i]
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.position = Vector2(4 + i * 184, 4)
		button.size = Vector2(181 + i * 12, 46)
		button.tooltip_text = "Tab 切换模式，暂时离开的关卡会暂停"
		button.add_theme_font_size_override("font_size", 18)
		button.draw.connect(_tab_marks.bind(button, i))
		var blank: StyleBoxEmpty = StyleBoxEmpty.new()
		for state: String in ["normal", "disabled", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, blank)
		button.add_theme_color_override("font_hover_color", Hud.CREAM)
		button.add_theme_color_override("font_pressed_color", Hud.CREAM)
		button.pressed.connect(switch_to.bind(i))
		bar.add_child(button)
		_tabs.append(button)
	_sound = MusicButton.new(music)
	bar.add_child(_sound)
	if OS.has_feature("mobile"):
		_attach_pause_button(bar)
		get_viewport().size_changed.connect(_safe_edges)
		_safe_edges()
	get_viewport().size_changed.connect(_place_sound)
	switch_to(initial_mode)


func _attach_pause_button(bar: Control) -> void:
	_pause_button = Button.new()
	_pause_button.name = "Pause"
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.size = Vector2(48, 48)
	_pause_button.position = Vector2(440, 3)
	_pause_button.flat = true
	_pause_button.pressed.connect(_pause_session)
	_pause_button.draw.connect(_draw_pause)
	bar.add_child(_pause_button)


func _draw_pause() -> void:
	var p := _pause_button.size * 0.5
	_pause_button.draw_circle(p, 20, Color("#11344780"), true, -1, true)
	_pause_button.draw_arc(p, 20, 0, TAU, 36, Color(Hud.CREAM, 0.28), 1.2, true)
	for dx: float in [-4.5, 4.5]:
		Hud.Art.stroke(_pause_button, p + Vector2(dx, -7), p + Vector2(dx, 7), Hud.CREAM, 4.5)


func _safe_edges() -> void:
	_apply_display_area(DisplayServer.screen_get_size(), DisplayServer.get_display_safe_area())


func _apply_display_area(screen: Vector2i, safe: Rect2i) -> void:
	# Only the controls need to avoid the cutout. Keep each world, its markers
	# and its touch coordinates on the same full-width viewport.
	if not safe.has_area() or screen.x <= 0 or screen.x < screen.y:
		return
	var width := get_viewport().get_visible_rect().size.x
	var cutout := maxi(safe.position.x, screen.x - safe.end.x)
	var inset := clampf(ceilf(cutout * width / screen.x), 0, maxf(0, (width - 1280) * 0.5))
	if is_equal_approx(inset, _side_inset):
		return
	_side_inset = inset
	for view: View in _panels:
		view.hud.set_side_inset(inset)
	if _practice_map:
		_fit_practice_map()
	_place_sound()


func _fit_practice_map() -> void:
	# The practice chart is a sibling of the HUD, which hides while it is open.
	_practice_map.offset_left = _side_inset
	_practice_map.offset_right = -_side_inset
	_practice_map.extend_background(_side_inset)


func _close_game() -> void:
	await music.finish_playback()
	get_tree().quit()


func _tab_marks(button: Button, index: int) -> void:
	var ink: Color = Hud.MINT if index == Mode.CAMPAIGN else Hud.GOLD
	if current != index:
		if button.is_hovered():
			var hover_pill: StyleBoxFlat = StyleBoxFlat.new()
			hover_pill.bg_color = Color(Hud.CREAM, 0.09)
			hover_pill.set_corner_radius_all(20)
			button.draw_style_box(hover_pill, Rect2(Vector2(6, 4), button.size - Vector2(12, 8)))
		return
	var active_pill: StyleBoxFlat = StyleBoxFlat.new()
	active_pill.bg_color = Color(ink, 0.13)
	active_pill.border_color = Color(ink, 0.28)
	active_pill.set_border_width_all(1)
	active_pill.set_corner_radius_all(20)
	button.draw_style_box(active_pill, Rect2(Vector2(6, 4), button.size - Vector2(12, 10)))
	var w: float = button.size.x * 0.5
	var p: Vector2 = Vector2(w, button.size.y - 2)
	var path: PackedVector2Array = []
	for i: int in range(31):
		var a: float = (i - 15) / 15.0
		path.append(p + Vector2(a * (w - 32), 2.5 * a * a))
	button.draw_polyline(path, ink, 3.4, true)
	for side: int in [-1, 1]:
		Hud.Art.dot(button, p + Vector2(side * (w - 32), 2.5), 1.8, ink)
		Hud._star(button, p + Vector2(side * (w - 22), 3.0), 4.4, Hud.CREAM)


func _mount(view: View, title: String) -> void:
	var panel: SubViewportContainer = SubViewportContainer.new()
	panel.name = title
	panel.stretch = true
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp: SubViewport = SubViewport.new()
	vp.name = "World"
	vp.own_world_3d = true
	vp.msaa_3d = get_viewport().msaa_3d
	vp.msaa_2d = Viewport.MSAA_2X
	# Mount together so the container schedules its child on the first frame.
	panel.add_child(vp)
	add_child(panel)
	_panels[view] = panel
	view.pig_playlist = _pig_playlist
	view.pig_sound.connect(music.play_effect)
	vp.add_child(view)
	view.hud.set_side_inset(_side_inset)


func _campaign_view(id: int) -> View:
	if _islands.has(id):
		return _islands[id]
	if id == Stage.PRACTICE:
		var practice: View = Event.instantiate() as View
		_islands[id] = practice
		_mount(practice, "Practice")
		_practice_link = practice.hud._button("Explore", "活动选关  ›", Hud.MINT, Hud.INK)
		_practice_link.position = Vector2(274, 36)
		_practice_link.size = Vector2(125, 47)
		_practice_link.pressed.connect(_practice_menu)
		_practice_map = Voyage.new()
		practice.get_node("Interface").add_child(_practice_map)
		_fit_practice_map()
		_practice_map.connect("closed", _practice_menu)
		_practice_map.connect("travel", _leave_practice)
		return practice
	var normal: Normal = Normal.new(id)
	normal.progress = progress
	_islands[id] = normal
	_mount(normal, "Campaign%d" % id)
	normal.travel.connect(change_stage)
	normal.ui.book.visibility_changed.connect(_update_tabs)
	normal.ui.choices.visibility_changed.connect(_update_tabs)
	normal.ui.voyage.visibility_changed.connect(_update_tabs)
	return normal


func _practice_menu() -> void:
	if active.camera.is_transitioning():
		return
	var opening: bool = not _practice_map.visible
	active.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	active.set_process_unhandled_input(not opening)
	active.camera.set_process_unhandled_input(not opening)
	active.set_overlay_open(opening)
	active.hud.visible = not opening
	if opening:
		_practice_map.call("present", Stage.PRACTICE, progress)
	else:
		_practice_map.hide()
	_update_tabs()


func _leave_practice(id: int) -> void:
	_practice_menu()
	change_stage(id)


func change_stage(number: int) -> void:
	if not progress.unlocked(number):
		return
	var mode := Mode.CAMPAIGN if number in Stage.NORMAL else Mode.EVENT
	if mode == current and number == (_level if mode == Mode.CAMPAIGN else _event_level):
		return
	if mode == Mode.CAMPAIGN:
		_level = number
	else:
		_event_level = number
	_show_board(mode)
	# Travelling to an island from the chart explicitly enters its board.
	# Tab alone still keeps the other mode's chart open on the same page.
	if _chart().visible:
		if active is Normal:
			(active as Normal)._toggle_map()
		else:
			_practice_menu()


func switch_to(mode: int) -> void:
	if mode != current and mode in [Mode.CAMPAIGN, Mode.EVENT]:
		_show_board(mode)


func _show_board(mode: int) -> void:
	if active != null:
		active.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		_enable(active, false)
	current = mode
	var previous := boards[mode]
	boards[mode] = _campaign_view(_level if mode == Mode.CAMPAIGN else _event_level)
	active = boards[mode]
	# Leave both Tab destinations ready. Shrink other render targets
	# without changing the logical size used by the HUD and camera.
	if previous != null and previous != active:
		var panel: SubViewportContainer = _panels[previous]
		if _trim_idle_islands and _can_discard(previous):
			_islands.erase(_islands.find_key(previous))
			_panels.erase(previous)
			if not previous is Normal:
				_practice_link = null
				_practice_map = null
			panel.queue_free()
		else:
			(previous.get_viewport() as SubViewport).size_2d_override = Vector2i(panel.size)
			panel.stretch_shrink = 8
	_enable(active, true)
	for i: int in range(_tabs.size()):
		var accent: Color = Color("#b1f2df") if i == Mode.CAMPAIGN else Color("#ffdc96")
		_tabs[i].disabled = i == mode
		_tabs[i].add_theme_color_override("font_disabled_color", accent)
		_tabs[i].add_theme_color_override("font_color", Color("#cce9e3"))
		_tabs[i].queue_redraw()
	_update_tabs()


## Browsing all 23 islands on a phone should only keep the two Tab destinations
## and worlds that have state to resume. Retiring a panel frees its whole viewport.
func _can_discard(view: View) -> bool:
	if view in boards or view.trial.phase != View.Trial.Phase.PLAN or not view.trial.built.is_empty():
		return false
	if view.selected >= 0 or view._overlay_open or (view.launcher and view.launcher.flying):
		return false
	var camera := view.camera
	if camera.is_transitioning() or camera.get_committed_quadrant() != camera.initial_quadrant:
		return false
	var island := view as Normal
	var zoom := camera.default_ortho_size * (island._fit_scale if island else 1.0)
	if not is_equal_approx(camera.get_ortho_size(), zoom):
		return false
	if not island:
		return true
	var battle := island.battle
	if island.ui.planting or island.ui.aiming or not battle.offers.is_empty():
		return false
	# Selling the last building can leave less gold than a fresh start.
	if battle.night != 1 or not battle.structures.is_empty() or battle.gold != battle.stage.initial_gold:
		return false
	if battle.branch != battle.stage.initial or battle._next_rail != 0:
		return false
	for i in range(battle.slide.size()):
		var high := battle.stage.number == Stage.JADE
		if battle.to_high[i] != high or battle.slide[i] != float(high):
			return false
	return true


func _enable(view: View, enabled: bool) -> void:
	var panel: SubViewportContainer = _panels[view]
	if enabled:
		panel.stretch_shrink = 1
		(view.get_viewport() as SubViewport).size_2d_override = Vector2i.ZERO
		view.trial.changed.connect(_sync_music)
	else:
		music.stop_effect()
		view.trial.changed.disconnect(_sync_music)
	panel.visible = enabled
	panel.process_mode = PROCESS_MODE_INHERIT if enabled else PROCESS_MODE_DISABLED
	view.get_viewport().gui_disable_input = not enabled


func _overlay_open() -> bool:
	var normal: Normal = active as Normal
	return normal.ui.in_overlay() if normal != null else (_practice_map != null and _practice_map.visible)


func _sync_music() -> void:
	var track := Score.Cue.DAWN if current == Mode.CAMPAIGN else Score.Cue.MIRAGE
	if active.trial.phase == View.Trial.Phase.DEFEND:
		track = Score.Cue.NIGHT
	music.play_for(track, _overlay_open() or active.trial.phase == View.Trial.Phase.REPORT)


func _chart() -> Voyage:
	return (active as Normal).ui.voyage if active is Normal else _practice_map


func _place_sound() -> void:
	if active == null:
		return
	var area := get_viewport().get_visible_rect().size
	var big := minf(1.24, minf((area.x - 2 * _side_inset) / 1240.0, area.y / 720.0))
	if _pause_button:
		_pause_button.visible = not _overlay_open()
	if _chart().visible:
		_sound.size = Vector2.ONE * Voyage.HIT_HEIGHT
		_sound.position = Vector2(area.x * 0.5 + 226 - _side_inset - 53 * big, 54 * big - 30) - _sound.size * 0.5
	else:
		_sound.size = Vector2(48, 48)
		_sound.position = Vector2(392, 3)


func _cancel_navigation_press() -> void:
	# Hiding a pressed BaseButton in Godot 4.3 can emit a click. Disarm
	# pending presses before changing the navigation layer or losing focus.
	for button: Button in _tabs + [_sound, _pause_button]:
		if is_instance_valid(button) and button.button_pressed and not button.disabled:
			button.disabled = true
			button.disabled = false


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_cancel_navigation_press()
	if active == null or not is_inside_tree():
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	elif what in [NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN] and OS.has_feature("mobile"):
		_safe_edges.call_deferred()
	elif what == NOTIFICATION_APPLICATION_PAUSED and active.trial.phase == View.Trial.Phase.DEFEND and not _overlay_open():
		_pause_session()


func _go_back() -> void:
	if _pause_menu and _pause_menu.visible:
		_pause_menu.resume()
		return
	_cancel_navigation_press()
	active.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	var normal := active as Normal
	if _chart().visible:
		_chart().closed.emit()
	elif normal and normal.ui.book.visible:
		normal._toggle_book()
	elif active.selected >= 0 or (normal and (normal.ui.planting or normal.ui.aiming)):
		active.select_site(-1)
	else:
		_pause_session()


func _pause_session() -> void:
	_cancel_navigation_press()
	active.propagate_notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	if not _pause_menu:
		_pause_menu = Pause.new()
		add_child(_pause_menu)
		_pause_menu.leave.connect(_close_game)
	_pause_menu.present()


func _update_tabs() -> void:
	_cancel_navigation_press()
	var chart := _chart()
	# The opaque chart covers the island. Other overlays use the world as a backdrop.
	active.get_viewport().disable_3d = chart.visible
	if chart.visible:
		chart.resumable.clear()
		for id: int in _islands:
			var view: View = _islands[id]
			if view.trial.phase == View.Trial.Phase.REPORT:
				continue
			if view is Normal:
				var battle := (view as Normal).battle
				if battle.night > 1 or battle.phase == View.Trial.Phase.DEFEND or not battle.structures.is_empty():
					chart.resumable[id] = "第 %d 夜  ·  耐久 %d" % [battle.night, battle.core]
			elif not view.trial.built.is_empty():
				chart.resumable[id] = "已布防 %d 座" % view.trial.built.size()
		chart.refresh_departure()
	_place_sound()
	var dim: bool = _overlay_open()
	if dim:
		music.stop_effect()
	for button: Button in _tabs:
		button.visible = not chart.visible
		button.modulate.a = 0.72 if dim else 1.0
	_sync_music()


func _input(event: InputEvent) -> void:
	if event.is_canceled():
		_cancel_navigation_press()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_cancel_navigation_press()
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		if code == KEY_K:
			music.toggle()
			get_viewport().set_input_as_handled()
		elif code == KEY_TAB:
			switch_to(Mode.EVENT if current == Mode.CAMPAIGN else Mode.CAMPAIGN)
			get_viewport().set_input_as_handled()
		elif current == Mode.EVENT and _event_level == Stage.PRACTICE:
			if _practice_map.visible:
				_practice_map.call("navigate", code)
				get_viewport().set_input_as_handled()
			elif code == KEY_L:
				_practice_menu()
				get_viewport().set_input_as_handled()
