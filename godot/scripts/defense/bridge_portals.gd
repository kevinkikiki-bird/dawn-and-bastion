extends Node3D
## Both gates live in the world. A camera turn changes their projection and
## occlusion, never the pair a traveler has already committed to.
const Trial = preload("res://scripts/defense/defense_trial.gd")
const FILM = preload("res://scenes/main/bridge_portal.gdshader")
const HINT = preload("res://scenes/main/bridge_portal_hint.gdshader")
const COUNT := 5
const LIFT := Vector3.UP * 0.034


class Gate extends Node3D:
	var outward := false
	var needed := false
	var energy := 0.0
	var opening := 0.0
	var film := ShaderMaterial.new()
	var hint := ShaderMaterial.new()
	var motes: Array[MeshInstance3D] = []

	func make(disk: PlaneMesh, spark: Mesh) -> void:
		film.shader = FILM
		film.render_priority = 2
		hint.shader = HINT
		hint.render_priority = 1
		film.next_pass = hint
		var surface := MeshInstance3D.new()
		surface.mesh = disk
		surface.material_override = film
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(surface)
		for i in COUNT:
			var mote := MeshInstance3D.new()
			mote.mesh = spark
			mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mote)
			motes.append(mote)

	func place(point: Vector3, exit_side: bool) -> void:
		position = point + LIFT
		outward = exit_side
		film.set_shader_parameter("outward", outward)
		hint.set_shader_parameter("outward", outward)
		show()

	func step(clock: float, delta: float) -> void:
		opening = move_toward(opening, 1.0 if needed else 0.0, delta * 8.0)
		if opening <= 0.0:
			hide()
			return
		film.set_shader_parameter("clock", clock)
		film.set_shader_parameter("arrival", energy)
		scale = Vector3.ONE * (smoothstep(0, 1, opening) * (1.0 + 0.105 * energy))
		for i in COUNT:
			var t := fposmod(clock * 1.52 + i * 0.382, 1.0)
			var rise := t if outward else 1.0 - t
			var angle := i * TAU / COUNT + clock * (2.85 if outward else -2.85)
			var radius := 0.22 + 0.18 * rise
			var height := (0.30 + 0.39 * energy) * rise * rise
			var mote := motes[i]
			mote.position = Vector3(cos(angle) * radius, height + 0.024, sin(angle) * radius)
			var r := (0.025 + 0.011 * energy) * sin(t * PI)
			mote.scale = Vector3(0.76, 1.74, 0.76) * maxf(0.001, r)


var trial: Trial
var _gates: Array[Gate] = []
var _clock := 0.0
var _disk: PlaneMesh
var _spark: SphereMesh


func _process(delta: float) -> void:
	if trial.phase != Trial.Phase.DEFEND:
		for gate in _gates:
			gate.opening = 0.0
			gate.hide()
		return
	for gate in _gates:
		gate.needed = false
		gate.energy = 0.0
	for enemy: Trial.Enemy in trial.enemies:
		var body := enemy.actor
		if not body.needs_portal:
			continue
		_mark(body.portal_entry, false, body.portal_progress)
		_mark(body.portal_exit, true, body.portal_progress)
	_clock = fposmod(_clock + delta, 3600.0)
	for gate in _gates:
		if gate.visible:
			gate.step(_clock, delta)


func _mark(at: Vector3, outgoing: bool, progress: float) -> void:
	# The same exit may serve several different entry points. Merge their
	# pulses so the first traveler cannot mask the next one's arrival.
	var gate: Gate
	for candidate in _gates:
		if not candidate.visible:
			gate = candidate
		elif candidate.outward == outgoing and candidate.position.is_equal_approx(at + LIFT):
			gate = candidate
			break
	if gate == null:
		gate = _new_gate()
	if not gate.visible:
		gate.place(at, outgoing)
	gate.needed = true
	var peak := 0.65 if outgoing else 0.32
	gate.energy = maxf(gate.energy, 1.0 - smoothstep(0.0, 0.31, absf(progress - peak)))


func _new_gate() -> Gate:
	if _disk == null:
		_disk = PlaneMesh.new()
		_disk.size = Vector2.ONE * 1.21
		_disk.get_rid()
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color("#fff3cf")
		_spark = SphereMesh.new()
		_spark.radius = 1
		_spark.height = 2
		_spark.radial_segments = 6
		_spark.rings = 3
		_spark.material = glow
		_spark.get_rid()
	var gate := Gate.new()
	gate.hide()
	gate.make(_disk, _spark)
	add_child(gate)
	_gates.append(gate)
	return gate
