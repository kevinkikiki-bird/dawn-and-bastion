extends SceneTree
## 201 uses the campaign's real starting purse, building rules and 60 Hz clock.
## Run via budget_lab.py to generate deterministic input and validate the output.
const Battle = preload("res://scripts/defense/campaign_trial.gd")
const Nav = preload("res://scripts/navigation/navigation_controller.gd")
const Camera = preload("res://scenes/camera/ortho_orbit_camera.tscn")
const PIECES := ".abcfghmno"
const KINDS := [&"arrow", &"frost", &"mortar"]
const DT := 1.0 / 60.0

class Island extends Node3D:
	var stage: Battle.Stage

	func get_static_graph_definition() -> Dictionary:
		return stage.graph_definition()


class Trial extends Battle:
	var escaped: Array[StringName] = []
	var progress: Array[float] = []

	func _on_leak(enemy: Enemy) -> void:
		progress.append(1.0)
		escaped.append(enemy.kind)
		super(enemy)

	func _on_defeat(enemy: Enemy) -> void:
		var length := nav.get_route_cost(stage.route_index(enemy.lane, branch, enemy.flying))
		progress.append(1.0 - nav.remaining_cost(enemy.id) / length)
		super(enemy)


var t: Trial


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[0].ends_with(".jsonl") or not args[1].ends_with(".jsonl") or args[0] == args[1]:
		printerr("Use budget_lab.py or pass -- input.jsonl output.jsonl")
		quit(2)
		return
	var source := FileAccess.open(args[0], FileAccess.READ)
	var target := FileAccess.open(args[1], FileAccess.WRITE)
	if not source or not target:
		quit(2)
		return
	var island := Island.new()
	root.add_child(island)
	t = Trial.new(Battle.Stage.BUDGET)
	island.stage = t.stage
	var nav := Nav.new()
	var cam: OrthoOrbitCamera = Camera.instantiate()
	island.add_child(nav)
	island.add_child(cam)
	t.configure(nav, cam)
	island.add_child(t)
	t.set_physics_process(false)
	var ok: bool = nav.on_view_snapped(0, cam.get_current_revision(), cam, []).accepted
	ok = ok and t.stage.number == 201 and t.positions.size() == 8 and t.stage.farm_limit == 0
	ok = ok and t.stage.waves.size() == 3 and t.stage.armory == 3
	ok = ok and t.stage.initial_gold == 330 and t.stage.durability == 65
	if not ok:
		printerr("The level 201 budget, layout or rules have changed. Check the test fixtures.")
	var cases := 0
	while ok and not source.eof_reached():
		var line := source.get_line()
		if line.is_empty():
			continue
		var spec: Variant = JSON.parse_string(line)
		var row := _play(spec) if spec is Dictionary else {}
		if row.is_empty():
			printerr("Invalid case or battle invariant at line ", cases + 1, " ", line)
			ok = false
			break
		target.store_line(JSON.stringify(row))
		cases += 1
		if cases % 8 == 0:
			await process_frame # drain deferred RouteUnit deletion
	target.flush()
	ok = ok and cases > 0 and target.get_error() == OK
	target.close()
	island.queue_free()
	await process_frame
	quit(int(not ok))


func _play(spec: Dictionary) -> Dictionary:
	var layouts: Array = spec.get("layouts", [])
	if layouts.size() not in [1, 3]:
		return {}
	t.reset()
	seed(201)
	if t.gold != t.stage.initial_gold or t.core != t.stage.durability or not t.structures.is_empty():
		return {}
	var previous := ""
	var waves: Array[Dictionary] = []
	for index: int in range(3):
		var layout: String = layouts[index % layouts.size()]
		if t.night != index + 1 or t.phase != Battle.Phase.PLAN or not t.can_build():
			return {}
		if previous != layout and not _prepare(previous, layout, spec.get("retain", false)):
			return {}
		previous = layout
		var row := _defend()
		if row.is_empty():
			return {}
		waves.append(row)
		if t.phase == Battle.Phase.REPORT:
			break
	if t.phase != Battle.Phase.REPORT or (t.core > 0) != (t.stars > 0 and waves.size() == 3):
		return {}
	return {"spec": spec, "stars": t.stars, "core": t.core, "waves": waves}


func _prepare(previous: String, layout: String, retain: bool) -> bool:
	if layout.length() != t.positions.size():
		return false
	var kept := 0
	for site: int in t.built.duplicate():
		var spent := t.structure(site).spent
		if retain and layout[site] == previous[site]:
			kept += spent
			continue
		var before := t.gold
		if t.refund(site) != spent or not t.sell(site) or t.gold != before + spent:
			return false
	if t.gold + kept != t.stage.initial_gold:
		return false
	# Site number fixes insertion order, including simultaneous shots.
	for site: int in range(layout.length()):
		var piece := PIECES.find(layout[site])
		if piece < 0:
			return false
		if piece == 0 or t.structures.has(site):
			continue
		var kind: StringName = KINDS[floori((piece - 1) / 3.0)]
		for level: int in range((piece - 1) % 3 + 1):
			if not t.build(site, kind):
				return false
	return not t.built.is_empty()


func _defend() -> Dictionary:
	t.escaped.clear()
	t.progress.clear()
	var gold := t.gold
	var core := t.core
	if not t.start() or t.can_build() or t.sell(t.built[0]) or t.strike(Vector3.ZERO):
		return {}
	for site: int in range(t.positions.size()):
		if t.build(site, &"arrow"):
			return {}
	var ticks := 0
	while t.phase == Battle.Phase.DEFEND and ticks < 3600:
		t._physics_process(DT)
		ticks += 1
	if t.phase == Battle.Phase.DEFEND or t.gold != gold or not t.offers.is_empty() or not t.boons.is_empty():
		return {}
	if t.leaks != t.escaped.size() or t.progress.is_empty() or t.progress.size() != t.kills + t.leaks:
		return {}
	if t.core > 0 and t.kills + t.leaks != t.total:
		return {}
	t.progress.sort()
	return {"cost": t.stage.initial_gold - gold, "kills": t.kills, "leaks": t.escaped.duplicate(),
			"remain": t.core, "damage": core - t.core, "ticks": ticks,
			"p90": snappedf(t.progress[ceili(t.progress.size() * 0.9) - 1], 0.001),
			"far": snappedf(t.progress.back(), 0.001)}
