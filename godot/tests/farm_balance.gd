extends SceneTree
## Exhaust the legal first-night pad placements for one affordable opening
## per island at the FULL farm cap. Also compare a bridge with the stairs
## on stage 106. No abilities, upgrades or mechanism moves during a wave.
const Battle = preload("res://scripts/defense/campaign_trial.gd")
const Nav = preload("res://scripts/navigation/navigation_controller.gd")
const Camera = preload("res://scenes/camera/ortho_orbit_camera.tscn")
const Rig = preload("res://scripts/defense/island_mechanisms.gd")
const OPENINGS: Dictionary = {
	1: [&"arrow", &"arrow"], 2: [&"mortar"], 3: [&"arrow", &"frost"],
	4: [&"arrow", &"frost"], 5: [&"arrow", &"mortar"], 6: [&"arrow", &"mortar"],
	7: [&"arrow", &"mortar"], 8: [&"arrow", &"mortar"],
	101: [&"arrow", &"arrow"],
	102: [&"arrow", &"frost"], 103: [&"arrow", &"arrow"], 104: [&"arrow", &"arrow"],
	105: [&"arrow", &"frost"], 106: [&"arrow", &"arrow"],
	107: [&"arrow", &"mortar"], 108: [&"arrow", &"frost"],
	109: [&"arrow", &"mortar"], 110: [&"arrow", &"mortar"],
}

class Island extends Node3D:
	var stage: Battle.Stage
	func get_static_graph_definition() -> Dictionary:
		return stage.graph_definition()

var samples: int = 0
var failed: bool = false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for number: int in OPENINGS:
		if await _study(number, 0, OPENINGS[number]) <= 0:
			printerr("No clean opening on ", number)
			failed = true
	# Moon's two bats can fly straight to the core. Arrow + ice above,
	# double arrows, and arrow + mortar must all admit clean openings.
	for other: StringName in [&"arrow", &"mortar"]:
		var before := samples
		var clean := await _study(108, 0, [&"arrow", other])
		if clean <= 0 or clean == samples - before:
			printerr("Moon's first wave must reward placement with ", other)
			failed = true
	# On the same budget, the long road should give an ice tower more time.
	var quick: int = await _study(106, 0, [&"arrow", &"frost"])
	var long_route: int = await _study(106, 2, [&"arrow", &"frost"])
	if long_route <= quick:
		printerr("Taking the stairs should open up more formations")
		failed = true
	print("Opening simulations: ", samples)
	quit(int(failed or samples == 0))


func _study(number: int, quadrant: int, pair: Array) -> int:
	var scene := Island.new()
	root.add_child(scene)
	var t := Battle.new(number)
	scene.stage = t.stage
	var nav := Nav.new()
	var camera: OrthoOrbitCamera = Camera.instantiate()
	scene.add_child(nav)
	scene.add_child(camera)
	t.configure(nav, camera)
	scene.add_child(t)
	t.set_physics_process(false)
	# Synthetic non-bonus plots isolate farm economics from terrain selection.
	for i: int in range(t.stage.farm_limit):
		t.fields.append(Vector3(-5, 0, i))
	await process_frame
	var pieces: Array[BridgeAnchorPair] = []
	if not t.stage.gaps.is_empty():
		var rig := Rig.new()
		scene.add_child(rig)
		rig.configure(t.stage, [])
		pieces = rig.pairs
		nav.split_fork = t.stage.graph_definition().fork
	camera.snap_duration_sec = 0.0
	camera.snap_to_quadrant(quadrant)
	if not nav.on_view_snapped(quadrant, camera.get_current_revision(), camera, pieces).accepted:
		failed = true
	var count: int = t.positions.size()
	var total: int = 0
	var clean: int = 0
	var leaks: int = 0
	var cash: int = t.stage.initial_gold - t.stage.farm_limit * Battle.COSTS[&"farm"][0]
	for a: int in range(count):
		for b: int in range(count if pair.size() == 2 else 1):
			if pair.size() == 2 and (a == b or (pair[0] == pair[1] and a > b)):
				continue
			t.reset()
			for i: int in range(t.stage.farm_limit):
				if not t.build(count + i, &"farm"):
					failed = true
			if not t.build(a, pair[0]) or (pair.size() == 2 and not t.build(b, pair[1])) or not t.start():
				failed = true
				continue
			for tick: int in range(2700):
				if t.phase != Battle.Phase.DEFEND:
					break
				t._physics_process(1.0 / 60.0)
			if t.phase == Battle.Phase.DEFEND:
				failed = true
			clean += int(t.leaks == 0)
			leaks += t.leaks
			total += 1
		await process_frame
	if total == 0:
		failed = true
	samples += total
	print("%d %s Q%d farms=%d cash=%d towers=%s clean=%d/%d mean leaks=%.2f" %
			[number, t.stage.title, quadrant, t.stage.farm_limit, cash, pair, clean, total, float(leaks) / maxi(total, 1)])
	scene.queue_free()
	await process_frame
	return clean
