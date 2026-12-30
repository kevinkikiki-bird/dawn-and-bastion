extends Node3D
## The root and every masonry part stay planted. A head may move between
## volleys, but the simulation still owns the target and the firing instant.
const Trial = preload("res://scripts/defense/defense_trial.gd")
const Gale = preload("res://scenes/main/gale_tower.gd")
enum Kind { BOW, MORTAR, FROST }

var kind := Kind.BOW
var _trial: Trial
var _site: int
var _gem: Node3D
var _rest: Transform3D
var _muzzle: Node3D
var _port: Transform3D
var _barrel: Node3D
var _breech: Transform3D
var _parts: Array[Node3D] = []
var _rests: Array[Transform3D] = []
var _limbs: Array[Node3D] = []
var _strings: Array[Node3D] = []
var _look := 0.0
var _delay := 0.0
var _pulse: Tween


## A standalone preview can play the same recoil without a combat target.
func mount(trial: Trial = null, site: int = -1) -> void:
	_trial = trial
	_site = site
	if _trial == null:
		set_process(false)
	_delay = (_site % 5) * 0.008
	var tower := get_parent()
	_gem = tower.get_node("EmitterCrystal") as Node3D
	_rest = _gem.transform
	_muzzle = tower.get_node_or_null("MuzzlePoint") as Node3D
	if _muzzle:
		_port = _muzzle.transform
	_barrel = tower.get_node_or_null("BarrelPivot") as Node3D
	if _barrel:
		kind = Kind.MORTAR
		_breech = _barrel.transform
	elif tower.has_node("FrostChalice"):
		kind = Kind.FROST
		set_process(false)
	else:
		_make_bow()
	# Keep the original paths for the shell, boost lights and crystals.
	for part in tower.get_children():
		if part is Node3D and ((kind == Kind.MORTAR and (part.name.begins_with("Trunnion") or part.name == &"Overdrive"))
				or (kind == Kind.FROST and part.name.begins_with("SnowPetal"))):
			_parts.append(part)
			_rests.append(part.transform)
	_pose(0.0)


func _process(delta: float) -> void:
	if _trial.phase != Trial.Phase.DEFEND or not _trial.can_process() or not is_visible_in_tree():
		return
	_delay -= delta
	if _delay <= 0.0:
		# Follow the same priority as the weapon, without reserving damage.
		# Stagger scans so that a full island does not retarget in one frame.
		_delay = 0.085 + (_site % 5) * 0.008
		var enemy := _trial._choose_target(_site)
		if enemy != null:
			_look = _heading(enemy.aim_point())
	if absf(angle_difference(rotation.y, _look)) > 0.0001 and (_pulse == null or not _pulse.is_valid() or not _pulse.is_running()):
		rotation.y = wrapf(rotate_toward(rotation.y, _look, 9.0 * delta), -PI, PI)
		if kind == Kind.MORTAR:
			_pose(0.0)


func _heading(target: Vector3) -> float:
	var d := target - global_position
	if d.x * d.x + d.z * d.z < 0.0001:
		return rotation.y
	return atan2(-d.x, -d.z)


func fire(target: Vector3) -> void:
	if kind != Kind.FROST:
		_look = _heading(target)
		rotation.y = _look
	_delay = 0.12
	# One finite pulse even when two targets are struck in one simulation
	# step or an overdriven tower shoots again before returning to rest.
	if _pulse != null and _pulse.is_valid():
		_pulse.kill()
	_pose(0.0)
	_pulse = _gem.create_tween()
	_gem.set_meta(&"pulse", _pulse)
	var duration := 0.28 if kind == Kind.MORTAR else (0.23 if kind == Kind.FROST else 0.17)
	_pulse.tween_method(_stroke, 0.0, 1.0, duration)


func _stroke(t: float) -> void:
	var peak := 0.29 if kind == Kind.FROST else 0.18
	var amount := smoothstep(0.0, peak, t) * (1.0 - smoothstep(peak, 1.0, t))
	_pose(amount)


func _pose(amount: float) -> void:
	var gem_pose := _rest
	if kind == Kind.MORTAR:
		# Slide down the actual bore axis. The trunnions turn with the
		# gun, but the ammo pile, foot and plinth do not follow recoil.
		var turn := Transform3D(basis, Vector3.ZERO)
		var slide := -(basis * _breech.basis.y) * (0.115 * amount)
		_barrel.transform = (turn * _breech).translated(slide)
		gem_pose = (turn * _rest).translated(slide)
		if _muzzle:
			_muzzle.transform = (turn * _port).translated(slide)
		for i in _parts.size():
			_parts[i].transform = turn * _rests[i]
	elif kind == Kind.FROST:
		# Open the facets about the foot of each petal, not its center.
		for i in _parts.size():
			var rest := _rests[i]
			var hinge := Vector3.UP.cross(rest.basis.y).normalized()
			var delta := Basis(hinge, amount * 0.18)
			var arm := rest.basis.y * (0.16 if _parts.size() == 6 else 0.13)
			_parts[i].transform = Transform3D(delta * rest.basis, rest.origin + delta * arm - arm)
		gem_pose.origin.y += 0.10 * amount
		gem_pose.basis = Basis(Vector3.UP, amount * 0.84) * _rest.basis
	else:
		_draw_string(amount)
	var expansion := -0.86 if kind == Kind.MORTAR else 0.48
	gem_pose.basis = gem_pose.basis.scaled(Vector3.ONE * (1.0 + expansion * amount))
	_gem.transform = gem_pose


func _make_bow() -> void:
	var flag := get_parent().get_node_or_null("Pennant")
	if flag:
		flag.reparent(self, false)
	var ivory := _rod_mesh(Color("#fff4b7"), 0.012)
	var stock := _rod_mesh(Color("#26486a"), 0.062)
	_span(_rod(self, stock), Vector3(0, 1.004, 0.21), Vector3(0, 1.004, -0.232))
	for sign_x: float in [-1.0, 1.0]:
		var limb := _rod(self, Gale.limb(sign_x))
		limb.position = Vector3(0, 1.04, -0.186)
		_limbs.append(limb)
		_strings.append(_rod(self, ivory))


func _draw_string(release: float) -> void:
	var nock := Vector3(0.0, 1.06, 0.244 - 0.327 * release)
	for i in _limbs.size():
		var side := -1.0 if i == 0 else 1.0
		var limb := _limbs[i]
		limb.rotation.y = side * (release - 1.0) * 0.33
		var tip := limb.transform * Vector3(Gale.TIP.x * side, Gale.TIP.y, Gale.TIP.z)
		_span(_strings[i], nock, tip)


static func _rod_mesh(color: Color, radius: float) -> BoxMesh:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.37
	paint.emission_enabled = true
	paint.emission = color
	paint.emission_energy_multiplier = 0.55
	var mesh := BoxMesh.new()
	mesh.size = Vector3(radius, 1.0, radius)
	mesh.material = paint
	mesh.get_rid()
	return mesh


static func _rod(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.mesh = mesh
	parent.add_child(part)
	return part


static func _span(rod: Node3D, start: Vector3, end: Vector3) -> void:
	var dir := end - start
	var orient := Basis(Quaternion(Vector3.UP, dir.normalized()))
	rod.transform = Transform3D(orient * Basis.from_scale(Vector3(1, dir.length(), 1)), (start + end) * 0.5)
