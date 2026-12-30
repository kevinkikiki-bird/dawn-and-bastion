extends Node
## The leading monster on each blocked road works against the shield. Read
## its actual strike clock, never use a second timer to deal visual damage.
const Kit = preload("res://scripts/defense/breakwater.gd")
var _dike: Kit
var _unit: int
var _rig: CampaignArt.EnemyWalkAnimator
var _rest_z: float
var _active := false


func _init(dike: Kit, id: int, rig: CampaignArt.EnemyWalkAnimator) -> void:
	_dike = dike
	_unit = id
	_rig = rig
	_rest_z = rig.body_pivot.position.z
	# The walk rig rewrites the idle pose first, even between physics ticks.
	process_priority = rig.process_priority + 1


func _process(_delta: float) -> void:
	var wall := _dike.striking.get(_unit) as Kit.Wall
	if wall == null:
		if _active:
			_rig.body_pivot.position.z = _rest_z
			_active = false
		return
	_active = true
	var cycle := 1.0 - wall.timer / Kit.STRIKE_PERIOD
	var wind := smoothstep(0.33, 0.70, cycle) * (1.0 - smoothstep(0.72, 1.0, cycle))
	var hit := smoothstep(0.76, 1.0, cycle)
	if wall.last_hit == _unit:
		hit += 1.0 - smoothstep(0.0, 0.31, cycle)
	var body := _rig.body_pivot
	# Deform only the visible body above the feet. Neither the travel
	# position nor the arrow aim point ever moves with the attack.
	match _rig.style:
		&"slime":
			var height := 1.0 - 0.19 * wind + 0.14 * hit
			var radius := 1.0 / sqrt(height)
			body.scale *= Vector3(radius, height, radius)
			body.position.z = _rest_z + 0.095 * wind - 0.055 * hit
		&"crab":
			body.position.z = _rest_z + 0.060 * wind
			_rig.left_arm.rotation.y -= 0.48 * wind
			_rig.right_arm.rotation.y += 0.48 * wind
			_rig.pincer_lower_l.rotation.x -= 0.48 * wind
			_rig.pincer_lower_r.rotation.x -= 0.48 * wind
			body.rotation.x += 0.16 * wind - 0.14 * hit
		&"goblin":
			body.position.z = _rest_z + 0.05 * wind
			_rig.right_arm.rotation.x += 1.03 + 0.50 * wind - 0.76 * hit
			_rig.left_arm.rotation.x += 0.32 * wind - 0.46 * hit
			body.rotation.y += 0.28 * wind - 0.47 * hit
		&"golem":
			body.rotation.x += 0.16 * wind - 0.12 * hit
			var hammer := 1.92 * wind + 1.16 * hit
			_rig.right_arm.rotation.x += hammer
			_rig.left_arm.rotation.x += hammer
