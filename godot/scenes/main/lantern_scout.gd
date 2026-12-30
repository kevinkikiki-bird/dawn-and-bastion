extends RefCounted
## Shared parts of the little lighthouse runner on the practice bridges.
const Cluster = preload("res://scenes/main/painted_cluster.gd")
const WATER := Color("#148c9a")
const INK := Color("#09243b")
const GOLD := Color("#ffc256")
const LIGHT := Color("#ffeca3")
const CORAL := Color("#ff7253")


static func goggles() -> ArrayMesh:
	var group := Cluster.new()
	group.bud(Vector3.ZERO, Vector3(0.145, 0.091, 0.054), GOLD)
	group.bud(Vector3.FORWARD * 0.010, Vector3(0.137, 0.082, 0.058), INK)
	for sign_x: float in [-1.0, 1.0]:
		var eye := Vector3(0.054 * sign_x, 0.009, -0.061)
		group.bud(eye, Vector3(0.025, 0.040, 0.015), GOLD)
		group.bud(eye + Vector3(0.0, 0.006, -0.006), Vector3(0.020, 0.031, 0.014), LIGHT)
		group.bud(eye + Vector3(-0.005, 0.018, -0.016), Vector3.ONE * 0.009, Color.WHITE)
		group.bud(Vector3(0.087 * sign_x, -0.026, -0.044), Vector3(0.021, 0.011, 0.009), CORAL)
	return group.bake(true)


static func shell() -> ArrayMesh:
	var group := Cluster.new()
	group.bud(Vector3.ZERO, Vector3(0.170, 0.176, 0.090), GOLD)
	group.bud(Vector3.BACK * 0.018, Vector3(0.156, 0.166, 0.107), CORAL)
	group.bud(Vector3(0, 0.01, 0.103), Vector3(0.088, 0.089, 0.029), Color("#ae3837"))
	for i in 4:
		var axis := Vector3.RIGHT.rotated(Vector3.BACK, i * PI * 0.5)
		group.leaf(Vector3(0, 0.013, 0.125), Vector3(0, 0.013, 0.100) + axis * 0.116, 0.017, LIGHT)
	return group.bake()


static func flipper() -> ArrayMesh:
	var group := Cluster.new()
	group.bud(Vector3(0, -0.054, 0), Vector3(0.057, 0.105, 0.069), WATER)
	group.bud(Vector3(0, -0.116, 0), Vector3(0.061, 0.026, 0.070), GOLD)
	group.bud(Vector3(0, -0.154, -0.009), Vector3(0.057, 0.063, 0.068), Color("#284365"))
	return group.bake()


static func beacon() -> ArrayMesh:
	var group := Cluster.new()
	group.bud(Vector3.ZERO, Vector3(0.058, 0.066, 0.058), LIGHT)
	group.bud(Vector3.UP * 0.047, Vector3(0.050, 0.022, 0.050), CORAL)
	group.bud(Vector3.UP * 0.067, Vector3.ONE * 0.016, GOLD)
	group.bud(Vector3.DOWN * 0.048, Vector3(0.046, 0.019, 0.046), GOLD)
	return group.bake(true)
