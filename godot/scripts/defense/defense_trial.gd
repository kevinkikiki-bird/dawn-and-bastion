extends Node
## Shared combat clock and arrow resolution. The default rules are the event
## trial. The campaign supplies its own waves, tower levels and settlement.

signal changed
signal fired(site: int, target: Vector3)
signal shell_launched(site: int, shell: Shell)
signal blast(point: Vector3, radius: float)
signal beam(start: Vector3, finish: Vector3, lightning: bool)
signal impact(position: Vector3, defeated: bool)
signal core_hit
signal enemy_spawned(enemy: Enemy)

const Layout = preload("res://scripts/defense/defense_layout.gd")
const Controller = preload("res://scripts/navigation/navigation_controller.gd")
const Traveler = preload("res://scripts/navigation/route_unit.gd")

enum Phase { PLAN, DEFEND, REPORT }
const SLOTS: int = 3  # 135 starting gold / 45 per tower
const COUNT: int = 6
const INTERVAL: float = 1.4
const HP: int = 65
const DAMAGE: int = 25
const COOLDOWN: float = 0.55
const PROJECTILE_SPEED: float = 10.5
const CORE_DAMAGE: int = 10

class Gun extends RefCounted:
	var radius: float = Layout.RADIUS
	var cooldown: float = COOLDOWN
	var damage: int = DAMAGE
	var speed: float = PROJECTILE_SPEED
	var arrows: int = 1
	var piercing: bool = false
	var splash: float = 0.0
	var chill: float = 1.0
	var duration: float = 0.0
	var anti_air: bool = false
	var half_width: float = 0.0
	var burn: bool = false


class Enemy extends RefCounted:
	var id: int
	var lane: int = 0
	var actor: Traveler
	var health: int = HP
	var max_health: int = HP
	var kind: StringName = &"slime"
	var reward: int = 0
	var core_damage: int = CORE_DAMAGE
	var armor: int = 0
	var pending: int = 0
	var exposure: float = 0.0
	var exposure_span: float = 0.0
	var unveiled: bool = false
	var light_axis := Vector3.ZERO
	var refracted := false
	var flying: bool = false
	var chilled: float = 0.0
	var resistance: float = 0.0
	var burn_damage: int = 0
	var burn_ticks: int = 0
	var burn_timer: float = 0.0
	var base_speed: float = 1.0
	var branch: int = 0
	var committed: bool = false

	func slow(factor: float, duration: float) -> void:
		var speed: float = base_speed * lerpf(factor, 1.0, resistance)
		# A weak frost beam cannot extend a stronger lightning slow forever.
		if speed <= actor.speed_factor or chilled <= 0.0:
			chilled = duration
			actor.speed_factor = speed

	func ignite(damage: int) -> void:
		if burn_ticks == 0:
			burn_timer = 1.0
		burn_damage = maxi(burn_damage, damage)
		burn_ticks = 2

	func aim_point() -> Vector3:
		var body: Node3D = actor.visual if actor.visual != null else actor
		var height: float = 0.96 if flying else (0.60 if kind == &"boss" else 0.35)
		return body.global_position + Vector3.UP * height


class Arrow extends RefCounted:
	var enemy: Enemy
	var damage: int
	var start: Vector3
	var flight_time: float
	var previous_tip: Vector3
	var scorch := 0
	var ignition_time := 0.0
	var elapsed: float = 0.0

	static func arc(origin: Vector3, target: Vector3, t: float) -> Vector3:
		return origin.lerp(target, t) + Vector3.UP * (0.85 * t * (1.0 - t))

	func sample(time: float) -> Vector3:
		return arc(start, enemy.aim_point(), clampf(time / flight_time, 0.0, 1.0))


## Ground-locked flight. A kill, tower sale or upgrade cannot redirect or
## remove an already fired shell, or alter its damage and area.
class Shell extends RefCounted:
	const FLIGHT: float = 0.64
	var start: Vector3
	var burn: bool = false
	var target: Vector3
	var radius: float
	var damage: int
	var elapsed: float = 0.0

	func sample(time: float) -> Vector3:
		var t: float = clampf(time / FLIGHT, 0.0, 1.0)
		return start.lerp(target + Vector3.UP * 0.45, t) + Vector3.UP * (2.0 * sin(PI * t))

	func hit_damage(point: Vector3) -> int:
		var distance: float = Layout.floor_point(point).distance_to(Layout.floor_point(target))
		if distance > radius:
			return 0
		return damage if distance < radius * 0.58 else roundi(damage * 0.75)


var nav: Controller
var _camera: OrthoOrbitCamera
var phase: Phase = Phase.PLAN
var positions: Array[Vector3] = Layout.POSITIONS
var pause_on_turn: bool = true
var _basic: Gun = Gun.new()
var built: Array[int] = []
var enemies: Array[Enemy] = []
var arrows: Array[Arrow] = []
var shells: Array[Shell] = []
var kills: int = 0
var leaks: int = 0
var spawned: int = 0
var _cooldown: Dictionary = {}
var _next_spawn: float = 0.0


func configure(controller: Controller, camera: OrthoOrbitCamera) -> void:
	nav = controller
	_camera = camera
	nav.speed = 1.25
	nav.set_physics_process(false)
	nav.unit_reached_core.connect(_arrive)


func core_hp() -> int:
	return 100 - CORE_DAMAGE * leaks


func gun_at(_site: int) -> Gun:
	return _basic


func in_range(site: int, feet: Vector3, gun: Gun = null) -> bool:
	if not gun:
		gun = gun_at(site)
	return gun != null and Layout.floor_point(positions[site]).distance_squared_to(
			Layout.floor_point(feet)) <= gun.radius * gun.radius


func toggle(site: int) -> bool:
	if phase != Phase.PLAN or site < 0 or site >= Layout.POSITIONS.size():
		return false
	if site in built:
		built.erase(site)
	elif built.size() < SLOTS:
		built.append(site)
	else:
		return false
	changed.emit()
	return true


func start() -> bool:
	if phase != Phase.PLAN or nav.get_route().is_empty():
		return false
	phase = Phase.DEFEND
	_next_spawn = 0.5
	for site: int in built:
		_cooldown[site] = 0.0
	changed.emit()
	return true


func reset() -> void:
	_clear_field()
	kills = 0
	leaks = 0
	spawned = 0
	phase = Phase.PLAN
	changed.emit()


func _clear_field() -> void:
	arrows.clear()
	shells.clear()
	for enemy: Enemy in enemies:
		nav.despawn_unit(enemy.id)
	enemies.clear()
	_cooldown.clear()


func _physics_process(delta: float) -> void:
	if phase != Phase.DEFEND:
		return
	# Pause both sides while choosing a route. Turning a purely observational
	# camera on the fixed campaign road never changes simulation time.
	if pause_on_turn and _camera.is_transitioning():
		return
	for enemy: Enemy in enemies:
		if enemy.chilled > 0:
			enemy.chilled -= delta
			if enemy.chilled < 0.000001:
				enemy.chilled = 0.0
				enemy.actor.speed_factor = enemy.base_speed
	_move_units(delta)
	if phase != Phase.DEFEND:
		return
	_step_wave(delta)
	if phase != Phase.DEFEND:
		return
	_step_arrows(delta)
	_step_shells(delta)
	if phase != Phase.DEFEND:
		return
	for site: int in built:
		_cooldown[site] -= delta
		if _cooldown[site] > 0.000001:
			continue
		var gun: Gun = gun_at(site)
		var fired_at: Array[Enemy] = []
		for shot: int in range(gun.arrows):
			var enemy: Enemy = _choose_target(site, fired_at)
			if enemy == null:
				break
			fired_at.append(enemy)
			_shoot(site, enemy)
			if phase != Phase.DEFEND:
				return
			_cooldown[site] = gun.cooldown


func _move_units(delta: float) -> void:
	nav.advance_units(delta)


func _step_wave(delta: float) -> void:
	if spawned < COUNT:
		_next_spawn -= delta
		if _next_spawn <= 0.0:
			_spawn(Enemy.new())
			_next_spawn += INTERVAL


func _spawn(enemy: Enemy, speed_factor: float = 1.0, lane: int = 0) -> void:
	var id: int = nav.spawn_unit(lane)
	if id < 1:
		return
	enemy.id = id
	enemy.base_speed = speed_factor
	enemy.actor = nav.get_unit(id)
	enemy.actor.airborne = enemy.flying
	enemy.actor.speed_factor = speed_factor
	enemy.max_health = enemy.health
	enemies.append(enemy)
	spawned += 1
	enemy_spawned.emit(enemy)
	changed.emit()


func _choose_target(site: int, exclude: Array[Enemy] = []) -> Enemy:
	var gun: Gun = gun_at(site)
	var closest: Enemy
	var best: float = INF
	for enemy: Enemy in enemies:
		# Shots fired before a fall keep their target. New shots require
		# visible feet at the entry or exit, in sync with the health bar.
		if enemy in exclude or (enemy.flying and gun.splash > 0.0) or (gun.half_width == 0.0 and enemy.health <= enemy.pending) or enemy.actor.inside_portal():
			continue
		if not in_range(site, enemy.actor.global_position, gun):
			continue
		var remaining: float = nav.remaining_cost(enemy.id)
		if gun.duration > 0 and enemy.chilled > 0.2:
			remaining += 1000.0
		if gun.anti_air and enemy.flying:
			remaining -= 2000.0
		if remaining < best:
			best = remaining
			closest = enemy
	return closest


func _shoot(site: int, enemy: Enemy) -> void:
	var gun: Gun = gun_at(site)
	if gun.duration > 0.0:
		enemy.slow(gun.chill, gun.duration)
		fired.emit(site, enemy.aim_point())
		beam.emit(positions[site] + Vector3.UP, enemy.aim_point(), false)
		_hit(enemy, gun.damage)
		return
	if gun.splash > 0.0:
		var shell: Shell = Shell.new()
		shell.start = positions[site] + Vector3.UP
		shell.target = enemy.actor.global_position
		shell.radius = gun.splash
		shell.damage = gun.damage
		shell.burn = gun.burn
		shells.append(shell)
		fired.emit(site, shell.target)
		shell_launched.emit(site, shell)
		return
	var arrow: Arrow = Arrow.new()
	arrow.start = positions[site] + Vector3.UP
	arrow.enemy = enemy
	arrow.damage = maxi(2, gun.damage - (0 if gun.piercing else enemy.armor))
	var distance: float = Layout.floor_point(arrow.start).distance_to(Layout.floor_point(enemy.actor.global_position))
	arrow.flight_time = maxf(0.06, distance / gun.speed)
	enemy.pending += arrow.damage
	arrows.append(arrow)
	fired.emit(site, enemy.aim_point())


func _step_arrows(delta: float) -> void:
	if arrows.is_empty():
		return
	# A hit can cancel other shots in this tick. Iterate the original volley
	# and check the live target list before applying any additional damage.
	for arrow: Arrow in arrows.duplicate():
		var enemy: Enemy = arrow.enemy
		if not enemies.has(enemy):
			continue
		arrow.elapsed += delta
		if arrow.elapsed < arrow.flight_time:
			continue
		arrows.erase(arrow)
		enemy.pending -= arrow.damage
		if arrow.scorch > 0:
			enemy.ignite(arrow.scorch)
		_land_arrow(enemy, arrow.damage)


func _land_arrow(enemy: Enemy, damage: int) -> void:
	_hit(enemy, damage)


func _step_shells(delta: float) -> void:
	if shells.is_empty():
		return
	for shell: Shell in shells.duplicate():
		shell.elapsed += delta
		if shell.elapsed < Shell.FLIGHT:
			continue
		shells.erase(shell)
		blast.emit(shell.target, shell.radius)
		for enemy: Enemy in enemies.duplicate():
			if enemy.flying or enemy.actor.inside_portal():
				continue
			var damage: int = shell.hit_damage(enemy.actor.global_position)
			if damage > 0:
				if shell.burn:
					enemy.ignite(roundi(damage * 0.18))
				_hit(enemy, damage)
				if phase != Phase.DEFEND:
					return


func _hit(enemy: Enemy, damage: int) -> void:
	enemy.health -= damage
	impact.emit(enemy.aim_point(), enemy.health <= 0)
	if enemy.health <= 0:
		kills += 1
		_retire(enemy)
		_on_defeat(enemy)
		nav.despawn_unit(enemy.id)
		_resolve()


func _retire(enemy: Enemy) -> void:
	enemies.erase(enemy)
	for i: int in range(arrows.size() - 1, -1, -1):
		if arrows[i].enemy == enemy:
			arrows.remove_at(i)
	enemy.pending = 0


func _arrive(id: int) -> void:
	for enemy: Enemy in enemies:
		if enemy.id != id:
			continue
		_retire(enemy)
		leaks += 1
		_on_leak(enemy)
		core_hit.emit()
		_resolve()
		return


func _on_defeat(_enemy: Enemy) -> void:
	pass


func _on_leak(_enemy: Enemy) -> void:
	pass


func _resolve() -> void:
	if kills + leaks == COUNT:
		phase = Phase.REPORT
	changed.emit()
