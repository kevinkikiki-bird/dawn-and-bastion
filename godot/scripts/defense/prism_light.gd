extends RefCounted
## The two faces of a prism cast one sheet of light. Its footprint is shared
## by the combat simulation and the camera-projected placement preview.
const Trial = preload("res://scripts/defense/defense_trial.gd")
const PRICE := 65
const REACH := 5.75
const HALF_WIDTH := 0.48
const LIT_SECONDS := 2.6
const REFRACTION := 80
const BOONS := {
	&"wide_lens": ["琉璃广角镜", "拓宽棱光塔的光带", "可同时照到相邻一排"],
	&"afterglow": ["余晖琥珀", "照亮时间延长 2 秒", "对亮目标的箭伤加成升至 55%"],
	&"flywheel": ["追光飞轮", "棱光塔射击间隔缩短 20%", "更快照亮下一批敌人"],
}
const POOL: Array[StringName] = [
	&"wide_lens", &"afterglow", &"flywheel", &"harvest", &"vault", &"pierce", &"craft", &"shield",
]
signal exposure_changed(enemy: Trial.Enemy, lit: bool)
signal refraction(at: Vector3)
signal flash(start: Vector3, span: Vector3, targets: PackedVector3Array)

var best := 0
var opened := 0
var crosses := 0


static func duration(amber: bool) -> float:
	return LIT_SECONDS + (2.0 if amber else 0.0)


static func arrow_bonus(amber: bool) -> int:
	return 55 if amber else 35


static func axis(q: int) -> Vector3:
	return Vector3.RIGHT if q % 2 == 0 else Vector3.BACK


static func covers(gun: Trial.Gun, axis_vector: Vector3, delta: Vector3) -> bool:
	# The plane crosses elevated roads as well as the ground beneath them.
	# A seam is never an extra lane. Hidden travelers are filtered at firing.
	return absf(delta.dot(axis_vector)) <= gun.radius and absf(
			delta.x * axis_vector.z - delta.z * axis_vector.x) <= gun.half_width


## Clip the horizontal road centerlines to the footprint. Navigation
## supplies unique walkable edges, omitting optical gaps and warp space.
static func covered_length(gun: Trial.Gun, axis_vector: Vector3, origin: Vector3,
		sections: Array[Dictionary]) -> float:
	var half := Vector2(gun.radius, gun.half_width)
	if axis_vector == Vector3.BACK:
		half = Vector2(half.y, half.x)
	var total := 0.0
	for section in sections:
		var a: Vector3 = section.a - origin
		var b: Vector3 = section.b - origin
		# All real edges here run along one of the two grid axes.
		if is_equal_approx(a.x, b.x):
			if absf(a.x) <= half.x:
				total += absf(clampf(b.z, -half.y, half.y) - clampf(a.z, -half.y, half.y))
		elif absf(a.z) <= half.y:
			total += absf(clampf(b.x, -half.x, half.x) - clampf(a.x, -half.x, half.x))
	return total


static func tune(gun: Trial.Gun, high: bool, perks: Array[StringName]) -> void:
	gun.half_width = 1.03 if &"wide_lens" in perks else HALF_WIDTH
	gun.radius = REACH * (1.2 if high else 1.0)
	gun.cooldown = 1.05 * (0.8 if &"flywheel" in perks else 1.0)
	gun.damage = roundi(23.0 * (1.15 if high else 1.0))
	gun.piercing = true


func reset() -> void:
	best = 0
	opened = 0
	crosses = 0


func elapse(enemies: Array[Trial.Enemy], dt: float) -> void:
	for enemy in enemies:
		if enemy.exposure <= 0.0:
			continue
		enemy.exposure -= dt
		if enemy.exposure <= 0.000001:
			enemy.exposure = 0.0
			enemy.light_axis = Vector3.ZERO
			if enemy.kind == &"nautilus":
				exposure_changed.emit(enemy, false)


func sweep(origin: Vector3, direction: Vector3, gun: Trial.Gun, enemies: Array[Trial.Enemy],
		amber: bool) -> Array[Trial.Enemy]:
	# Finish the entire snapshot before applying any damage. Killing one
	# target can retire projectiles and erase it from the live combat list.
	var struck: Array[Trial.Enemy] = []
	var targets := PackedVector3Array()
	for enemy in enemies:
		if enemy.actor.inside_portal() or not covers(gun, direction, enemy.actor.global_position - origin):
			continue
		struck.append(enemy)
		targets.append(enemy.aim_point())
		if enemy.kind == &"nautilus" and enemy.exposure <= 0.0:
			if not enemy.unveiled:
				opened += 1
				enemy.unveiled = true
			exposure_changed.emit(enemy, true)
		if enemy.exposure <= 0.0:
			enemy.light_axis = direction
		enemy.exposure_span = duration(amber)
		enemy.exposure = enemy.exposure_span
	best = maxi(best, struck.size())
	flash.emit(origin + Vector3.UP * 0.88, direction * gun.radius, targets)
	return struck


## Crossing a second sheet before the first one fades earns a single burst.
## This belongs to the traveler, so two towers, a 180° spin, a portal or
## repeatedly flicking the camera cannot award it twice.
func refraction_bonus(enemy: Trial.Enemy, direction: Vector3) -> int:
	if enemy.refracted or enemy.exposure <= 0.0 or enemy.light_axis == Vector3.ZERO or enemy.light_axis == direction:
		return 0
	enemy.refracted = true
	crosses += 1
	refraction.emit(enemy.aim_point())
	return REFRACTION
