extends "res://tests/modes.gd"
## Reproduce a 2816 x 1280 phone with a 108 px camera cutout on either end.
## Exercise both cached and newly mounted worlds without requiring Android.
const PHONE := Vector2i(2816, 1280)
const LEFT := Rect2i(108, 0, 2708, 1280)
const RIGHT := Rect2i(0, 0, 2708, 1280)


func _fills_screen(control: Control, label: String) -> void:
	_check(control.get_global_rect().is_equal_approx(root.get_visible_rect()), label)


func _check_view(inset: float) -> void:
	var view := game.active
	var frame := root.get_visible_rect()
	var viewport := view.get_viewport()
	_fills_screen(game._panels[view], "full-width world container")
	_check(viewport.get_visible_rect().is_equal_approx(frame), "full-width camera and touch plane")
	_check(view.hud.get_global_rect().is_equal_approx(frame.grow_individual(-inset, 0, -inset, 0)),
			"only controls are inset")
	_check(view.emblem.get_global_rect().position.x == 34 + inset, "badge hit target follows artwork")
	_check(view.hud._main.get_global_rect().end.x == frame.end.x - 30 - inset, "night button stays safe")
	_fills_screen(game._chart()._ocean, "chart ocean extends behind both margins")


func _run() -> void:
	root.size = PHONE
	await process_frame
	game = Scene.instantiate() as Modes
	game.progress.preview = true
	root.add_child(game)
	await process_frame
	normal = game.active as Normal
	battle = normal.battle
	var center := normal.camera.project_world_to_screen(battle.positions[2])
	var inset := ceilf(108 * root.get_visible_rect().size.x / PHONE.x)
	_check(inset > 0, "test uses a wide window")
	for rect: Rect2i in [LEFT, RIGHT]:
		game._apply_display_area(PHONE, rect)
		await process_frame
		_check_view(inset)
		_check(center.is_equal_approx(normal.camera.project_world_to_screen(battle.positions[2])),
				"changing safe area preserves the island scale and placement")
		_click(center)
		_check(normal.selected == 2, "projected tap selects the same tower")
		_key(KEY_ESCAPE)
		_click(normal.ui._guide.get_global_rect().get_center())
		_check(normal.ui.book.visible, "book button follows the safe margin")
		_fills_screen(normal.ui.book._backdrop, "book backdrop")
		_fills_screen(normal.ui.choices._backdrop, "dawn backdrop")
		game._go_back()
		_click(normal.ui._stages.get_global_rect().get_center())
		_check(normal.ui.voyage.visible, "chart button follows the safe margin")
		_check(game._sound.get_global_rect().end.x <= root.get_visible_rect().end.x - inset,
				"chart music stays inside cutout")
		game._go_back()
		game.change_stage(Campaign.Stage.PRACTICE)
		await process_frame
		_check_view(inset)
		_click(game._practice_link.get_global_rect().get_center())
		_check(game._practice_map.visible, "practice chart opens")
		game._apply_display_area(PHONE, Rect2i(Vector2i.ZERO, PHONE))
		_check_view(0.0)
		game._go_back()
		game.change_stage(Campaign.Stage.SHOAL)
		await process_frame
		_check_view(0.0)
	game.queue_free()
	await process_frame
	print("Fullscreen: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
