extends Node3D
## World-space particles sampled from the launch clock, including when a board
## is paused and resumed. Fixed counts keep repeated launches inexpensive.
const Flight = preload("res://scripts/defense/pig_flight.gd")
const Props = preload("res://scenes/main/piglet_props.gd")
var _puffs: Array[Node3D] = []
var _drops: Array[Node3D] = []
var _rings: Array[MeshInstance3D] = []
var _gun_wake: MeshInstance3D
var _raft_wake: MeshInstance3D
var _stars: Array[Node3D] = []
var _heart: Node3D
var _screen: Basis


func build(props: Props) -> void:
	var glint := props.token(Props.LEMON)
	var pearl := props.token(Props.CREAM)
	for i in 8:
		_puffs.append(props.ball(self, Props.PEACH if i == 1 or i == 6 else Props.CREAM))
	for i in 16:
		_drops.append(props.ball(self, Props.WATER if i % 3 else Props.FOAM))
	_gun_wake = props.ripple(self)
	_raft_wake = props.ripple(self)
	for i in 2:
		_rings.append(props.ripple(self))
	for i in 12:
		_stars.append(props.piece(self, pearl if i % 3 else glint))
	_heart = props.piece(self, props.token(Props.ROSE, true))
	props.ball(_heart, Props.CREAM, Vector3(-0.53, 0.47, 0.22), Vector3(0.14, 0.086, 0.058)).rotation.z = 0.45


func align_to(screen: Basis) -> void:
	_screen = screen


func _wake(node: MeshInstance3D, center: Vector3, radius: float, angle: float, strength: float) -> void:
	node.visible = strength > 0.01
	if not node.visible:
		return
	node.position = Vector3(center.x, 0.062, center.z)
	node.rotation.y = angle
	node.scale = Vector3(radius, 1, radius)
	var material := node.mesh.surface_get_material(0) as StandardMaterial3D
	material.albedo_color.a = strength


func contact(gun: Node3D, raft: Node3D, age: float) -> void:
	var swell := sin(age * 7.2) * 0.046
	_wake(_gun_wake, gun.position, 1.13 + swell, age * 0.42, 0.56 * gun.scale.x if gun.visible else 0.0)
	_wake(_raft_wake, raft.position, (1.43 - swell) * raft.scale.x, -age * 0.39, 0.48 if raft.visible else 0.0)


func launch_cloud(origin: Vector3, age: float) -> void:
	for i in _puffs.size():
		var puff := _puffs[i]
		var t := (age - (i % 3) * 0.023) / (0.46 + (i % 4) * 0.05)
		puff.visible = t > 0 and t < 1
		if not puff.visible:
			continue
		# Wind the plume back across the muzzle. Golden-angle spacing
		# keeps the fast wisps from reading as a circle of beads.
		var r := sqrt((i + 0.5) / _puffs.size())
		var angle := i * 2.40 + t * 0.48
		var swirl := Vector3(cos(angle), 0.69 * sin(angle), -0.20) * r
		var drift := Vector3(0.46 * t - t * t, 0.61 * t + 0.72 * t * t, -0.32)
		puff.position = origin + _screen * (swirl * (0.23 + 1.54 * t) + drift)
		var size := (0.78 - 0.48 * r) * smoothstep(0.0, 0.20, t) * (1.0 - t * t)
		puff.scale = Vector3(1.15, 1.0, 0.88) * size


func trail(t: float, path: Flight) -> void:
	# Leave sparks along the actual path, with a short delay to clear the tail.
	for i in _stars.size():
		var star := _stars[i]
		var emitted := 0.035 + i * 0.073
		var age := (t - emitted) / 0.27
		star.visible = age > 0.0 and age < 1.0
		if not star.visible:
			continue
		var high := 0.45 if i % 2 else -0.57
		star.position = path.position(emitted)
		star.position += _screen.y * (high - 0.85 * age * age)
		star.basis = _screen * Basis(Vector3.BACK, 0.92 * (age - 0.5))
		var r := (0.24 if i % 3 == 0 else 0.15) * sin(PI * age)
		star.scale = Vector3(r * 0.83, r * 1.24, r)


func water(origin: Vector3, age: float, strength: float) -> void:
	# Ring of droplets with alternating launch heights. The longer streaks
	# follow the velocity and become round at the top of their arcs.
	for i in _drops.size():
		var drop := _drops[i]
		var t := (age - 0.018 * (i % 3)) / (0.46 + (i % 5) * 0.081)
		drop.visible = t > 0 and t < 1
		if not drop.visible:
			continue
		var radial := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / _drops.size() + 0.11)
		var h := (0.82 + (i % 3) * 0.45) * strength
		var spread := 0.92 + (i % 4) * 0.19
		drop.position = origin + radial * (1.03 + t * spread) + Vector3.UP * (0.15 + h * 4.0 * t * (1.0 - t))
		var tangent := radial * spread + Vector3.UP * (h * 4.0 * (1.0 - 2.0 * t))
		drop.basis = Basis(Quaternion(Vector3.UP, tangent.normalized()))
		var r := (0.078 + (i % 4) * 0.021) * (1.0 - t * t)
		drop.scale = Vector3(r, r * (1.0 + 1.6 * absf(1.0 - 2.0 * t)), r)

	for i in _rings.size():
		var wave := _rings[i]
		var t := clampf((age - 0.22 * i) / 1.1, 0, 1)
		var fade := smoothstep(0.0, 0.09, t) * (1.0 - smoothstep(0.09, 0.87, t))
		_wake(wave, origin, 1.17 + (1.68 - i * 0.22) * t, 0.42 * i + t * 0.28, fade * 0.68)


func landing(trick: Flight.Trick, center: Vector3, age: float) -> void:
	_heart.hide()
	if age <= 0 or trick == Flight.Trick.BUBBLE:
		return
	if trick == Flight.Trick.FLIP:
		# The tail sparks have dissipated. Reuse three as a little crown
		# when the piglet settles after its second bounce.
		var fade := smoothstep(0.82, 1.07, age) * (1.0 - smoothstep(1.67, 1.94, age))
		if fade > 0.01:
			for i in 3:
				var star := _stars[i * 3]
				var a := 5.9 * age + i * TAU / 3.0
				star.show()
				star.position = center + _screen * Vector3(0.94 * cos(a), 1.05 + 0.16 * sin(a), sin(a) * 0.53)
				star.basis = _screen * Basis(Vector3.BACK, 0.45 * cos(a))
				star.scale = Vector3.ONE * (0.176 + 0.04 * sin(a)) * fade
		return
	var t := (age - 0.78) / 1.16
	_heart.visible = t > 0 and t < 1
	if not _heart.visible:
		return
	_heart.position = center + _screen * Vector3(-0.80 - t * 0.62, 1.10 + t * 1.19, 0.32)
	_heart.basis = _screen * Basis(Vector3.BACK, 0.18 + 0.20 * sin(t * TAU))
	var size := 0.34 + 0.07 * sin(12 * t) * exp(-t * 1.7)
	_heart.scale = Vector3.ONE * maxf(0.002, size * smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(0.67, 1.0, t)))
