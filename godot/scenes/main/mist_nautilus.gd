extends Node3D
## Mist Nautilus ("雾壳螺") — standalone original 3D spiral-shell marine road crawler.
## - Front faces -Z, centered on origin, foot at y = 0.0; max XZ radius <= 0.43 (~0.39), height ~0.69.
## - Translucent lavender-indigo mist spiral shell with cute expressive eyes, swaying front tentacles,
##   and undulating muscular sea-snail foot. No health bar; never moves host root transform.
## - Public API:
##   - `set_exposed(active: bool) -> void`: idempotently switches between veiled translucent mist shell
##     (`false`) and wide-open crystal-clear shell revealing a blazing warm-gold radiant core (`true`),
##     instantly legible in both daylight and dark night waves on small screens.
## - Cached shared meshes (Godot 4.3 headless-safe); zero CPU cost when hidden or parent-paused;
##   zero per-frame allocations.

const EXPOSE_SPEED: float = 8.5
const TURN_TAU: float = 0.036 # ~92% convergence within ~0.09s on 90-degree corners

static var _mesh_cache: Dictionary = {}

var _rig: Node3D
var _foot_front: Node3D
var _foot_mid: Node3D
var _foot_rear: Node3D
var _head_pivot: Node3D
var _shell_pivot: Node3D
var _flap_l: Node3D
var _flap_r: Node3D
var _gold_core: Node3D
var _core_halo: MeshInstance3D
var _mist_veil: MeshInstance3D
var _tentacles: Array[Node3D] = []
var _tentacle_base_rot: Array[Vector3] = []
var _core_light: OmniLight3D

# Dedicated per-instance dynamic materials so veiled vs exposed states never leak across crawlers
var _mat_shell: StandardMaterial3D
var _mat_shell_rib: StandardMaterial3D
var _mat_flap: StandardMaterial3D
var _mat_mist: StandardMaterial3D
var _mat_core: StandardMaterial3D
var _mat_core_band: StandardMaterial3D
var _mat_halo: StandardMaterial3D
var _mat_body: StandardMaterial3D
var _mat_tip: StandardMaterial3D

var _exposed: bool = false
var _expose_t: float = 0.0
var _phase: float = 0.0
var _yaw_ready: bool = false
var _smooth_yaw: float = 0.0
var _built: bool = false


func _ready() -> void:
	_ensure_built()
	_sync_processing()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_EXIT_TREE:
		_sync_processing()


func _sync_processing() -> void:
	var active: bool = _built and is_inside_tree() and is_visible_in_tree()
	if not active:
		_yaw_ready = false
		if _rig != null:
			_rig.rotation.y = 0.0
	set_process(active)


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_build_model()
	_expose_t = 1.0 if _exposed else 0.0
	_apply_exposure(_expose_t, 0.5)


## Switches between veiled lavender-indigo mist shell (`false`) and warm-gold exposed core (`true`).
func set_exposed(active: bool) -> void:
	_exposed = active
	if not _built:
		return
	if not is_visible_in_tree() or DisplayServer.get_name() == "headless":
		_expose_t = 1.0 if active else 0.0
		_apply_exposure(_expose_t, 0.5)


func _process(delta: float) -> void:
	if not _built or delta <= 0.0 or not is_visible_in_tree():
		set_process(false)
		return
	var dt: float = minf(delta, 0.05)

	# 0. Smooth child-rig corner turning (~0.09s settle) without ever altering host transform
	#    or interfering with Almanac manual camera orbiting (where global_rotation.y is constant).
	var host_yaw: float = global_rotation.y
	var yaw_lag: float = 0.0
	if not _yaw_ready:
		_yaw_ready = true
		_smooth_yaw = host_yaw
		_rig.rotation.y = 0.0
	else:
		var diff: float = wrapf(host_yaw - _smooth_yaw, -PI, PI)
		if absf(diff) > 0.002:
			_smooth_yaw = lerp_angle(_smooth_yaw, host_yaw, 1.0 - exp(-dt / TURN_TAU))
			yaw_lag = wrapf(_smooth_yaw - host_yaw, -PI, PI)
			if absf(yaw_lag) < 0.002:
				_smooth_yaw = host_yaw
				yaw_lag = 0.0
			_rig.rotation.y = yaw_lag
		else:
			_smooth_yaw = host_yaw
			_rig.rotation.y = 0.0

	var target_e: float = 1.0 if _exposed else 0.0
	if not is_equal_approx(_expose_t, target_e):
		_expose_t = move_toward(_expose_t, target_e, dt * EXPOSE_SPEED)

	# Livelier startled crawl & tentacle flutter when illuminated by Prism Spire light
	var rate: float = lerpf(3.4, 5.2, _expose_t)
	_phase = fposmod(_phase + dt * rate, TAU * 16.0)
	var pulse_u: float = 0.5 + 0.5 * sin(_phase * 1.6)

	# 1. Peristaltic muscular foot crawl undulation (front -> mid -> rear wave along +Z, flush >= y=0)
	var w_f: float = sin(_phase)
	var w_m: float = sin(_phase - 1.35)
	var w_r: float = sin(_phase - 2.70)
	_foot_front.position.y = 0.064 + maxf(0.0, w_f) * 0.015
	_foot_front.scale = Vector3(1.0 - w_f * 0.05, 1.0 + w_f * 0.09, 1.0 + w_f * 0.065)
	_foot_mid.position.y = 0.072 + maxf(0.0, w_m) * 0.012
	_foot_mid.scale = Vector3(1.0 - w_m * 0.04, 1.0 + w_m * 0.08, 1.0 + w_m * 0.05)
	_foot_rear.position.y = 0.056 + maxf(0.0, w_r) * 0.013
	_foot_rear.scale = Vector3(1.0 - w_r * 0.045, 1.0 + w_r * 0.085, 1.0 + w_r * 0.065)

	# 2. Cute head bob & gentle look-ahead into turns toward -Z
	var head_turn: float = clampf(-yaw_lag * 0.38, -0.32, 0.32)
	_head_pivot.position = Vector3(sin(_phase * 0.5) * 0.010, 0.172 + w_f * 0.012 + _expose_t * 0.012, -0.194 - w_f * 0.008)
	_head_pivot.rotation = Vector3(-0.08 + w_f * 0.06 - _expose_t * 0.10, sin(_phase * 0.5) * 0.08 + head_turn, sin(_phase * 0.5) * 0.04)

	# 3. Four delicate front tentacles swaying playfully out of phase
	for i: int in range(_tentacles.size()):
		var base_r: Vector3 = _tentacle_base_rot[i]
		var sgn: float = -1.0 if (i % 2 == 0) else 1.0
		var ph: float = _phase * (1.25 if i < 2 else 1.55) + float(i) * 1.15
		var amp: float = lerpf(1.0, 1.45, _expose_t)
		_tentacles[i].rotation = Vector3(
			base_r.x + sin(ph) * 0.18 * amp - _expose_t * 0.12,
			base_r.y + cos(ph * 0.85) * 0.16 * sgn * amp,
			base_r.z + sin(ph * 1.1) * 0.15 * sgn * amp
		)

	# 4. Gentle spiral shell rocking, turn lean & exposed sculpted golden core rotation
	var turn_bank: float = clampf(yaw_lag * 0.12, -0.14, 0.14)
	_shell_pivot.position = Vector3(0.0, 0.365 + w_m * 0.013 + _expose_t * 0.012, 0.056)
	_shell_pivot.rotation = Vector3(w_m * 0.052 - _expose_t * 0.035, sin(_phase * 0.5) * 0.045, cos(_phase * 0.5) * 0.052 + turn_bank)
	if _gold_core != null and _expose_t > 0.05:
		_gold_core.rotation.y = _phase * 0.45
	_apply_exposure(_expose_t, pulse_u)


func _apply_exposure(t: float, pulse_u: float) -> void:
	# Smoothly open both side pearl operculum flaps outward (±44°) to reveal the blazing warm-gold core!
	var open_ang: float = lerpf(0.04, 0.78, t)
	_flap_l.rotation = Vector3(0.0, -0.18 - open_ang * 0.45, open_ang)
	_flap_r.rotation = Vector3(0.0, 0.18 + open_ang * 0.45, -open_ang)
	_flap_l.position.x = -lerpf(0.145, 0.215, t)
	_flap_r.position.x = lerpf(0.145, 0.215, t)

	# Outer spiral shell: cool twilight-amethyst mist -> translucent honey-amber pearl with crisp shade!
	var mist_albedo := Color(0.42, 0.35, 0.80, 0.86)
	var exp_albedo := Color(0.84, 0.56, 0.16, 0.42)
	_mat_shell.albedo_color = mist_albedo.lerp(exp_albedo, t)
	_mat_shell.emission = Color("#5f4fd1").lerp(Color("#bf6c10"), t)
	_mat_shell.emission_energy_multiplier = lerpf(0.18, 0.18 + 0.08 * pulse_u, t)

	_mat_shell_rib.albedo_color = Color("#b3a2f2").lerp(Color("#c97c18"), t)
	_mat_shell_rib.emission = Color("#7d68db").lerp(Color("#bf6e12"), t)
	_mat_shell_rib.emission_energy_multiplier = lerpf(0.16, 0.24 + 0.08 * pulse_u, t)

	_mat_flap.albedo_color = Color(0.32, 0.28, 0.68, 0.92).lerp(Color(0.80, 0.50, 0.14, 0.86), t)
	_mat_flap.emission = Color("#4d40b0").lerp(Color("#a6580e"), t)
	_mat_flap.emission_energy_multiplier = lerpf(0.12, 0.18, t)

	# Delicate trailing lavender mist wisps (tucked around lower shell waist when veiled, vanish when exposed)
	var mist_alpha: float = clampf((1.0 - t) * (0.36 + 0.06 * pulse_u), 0.0, 0.44)
	_mist_veil.visible = mist_alpha > 0.02
	if _mist_veil.visible:
		_mat_mist.albedo_color = Color(0.64, 0.60, 0.98, mist_alpha)
		_mist_veil.rotation.y = _phase * 0.45
		var ms: float = 1.0 + 0.04 * pulse_u - t * 0.25
		_mist_veil.scale = Vector3(ms, ms, ms)

	# Sculpted faceted warm-gold core gem & burnished bronze-gold ring (rich relief in Almanac & 40px battle!)
	var core_s: float = lerpf(0.56, 1.06 + 0.05 * pulse_u, t)
	_gold_core.scale = Vector3(core_s, core_s, core_s)
	_mat_core.albedo_color = Color("#5d62a8").lerp(Color("#ffffff"), t)
	_mat_core.emission = Color("#454b99").lerp(Color("#e08714"), t)
	_mat_core.emission_energy_multiplier = lerpf(0.14, 0.44 + 0.12 * pulse_u, t)
	_mat_core_band.albedo_color = Color("#404682").lerp(Color("#9e5510"), t)
	_mat_core_band.emission = Color("#343a70").lerp(Color("#7d3e08"), t)
	_mat_core_band.emission_energy_multiplier = lerpf(0.08, 0.18, t)

	_core_halo.visible = t > 0.08
	if _core_halo.visible:
		var hs: float = lerpf(0.74, 1.00 + 0.04 * pulse_u, t)
		_core_halo.scale = Vector3(hs, hs, hs)
		_core_halo.rotation.z = _phase * 0.65
		_mat_halo.albedo_color = Color(0.92, 0.64, 0.16, clampf(t * (0.86 + 0.10 * pulse_u), 0.0, 0.96))
		_mat_halo.emission = Color("#d97e12")
		_mat_halo.emission_energy_multiplier = 0.26 + t * (0.28 + 0.10 * pulse_u)

	# Soft shaded periwinkle-lilac body stays plush & sculptural (never chalk-white!)
	_mat_body.emission = Color("#524a8f").lerp(Color("#8c6a38"), t)
	_mat_body.emission_energy_multiplier = lerpf(0.06, 0.08, t)
	_mat_tip.albedo_color = Color("#b8a6f5").lerp(Color("#f0a626"), t)
	_mat_tip.emission = Color("#8f7be0").lerp(Color("#d97e14"), t)
	_mat_tip.emission_energy_multiplier = lerpf(0.24, 0.56, t)

	# Gentle warm golden core glow that accents night waves without washing out Almanac shading
	_core_light.visible = t > 0.05
	_core_light.light_energy = t * (0.42 + 0.12 * pulse_u)


func _build_model() -> void:
	_rig = Node3D.new()
	_rig.name = "NautilusRig"
	add_child(_rig)

	# Cached soft ground shadow disc (auto-hidden in Almanac via *Shadow*)
	var sh_mi := MeshInstance3D.new()
	sh_mi.name = "GroundShadow"
	sh_mi.mesh = _shadow_cyl_mesh()
	sh_mi.position = Vector3(0.0, 0.003, 0.0)
	_rig.add_child(sh_mi)

	# Dedicated per-instance dynamic materials (backlit-safe for dark night waves!)
	_mat_shell = StandardMaterial3D.new()
	_mat_shell.albedo_color = Color(0.46, 0.38, 0.84, 0.84)
	_mat_shell.vertex_color_use_as_albedo = true
	_mat_shell.vertex_color_is_srgb = true
	_mat_shell.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_shell.roughness = 0.22
	_mat_shell.metallic = 0.14
	_mat_shell.emission_enabled = true
	_mat_shell.emission = Color("#7462e8")
	_mat_shell.emission_energy_multiplier = 0.26
	_mat_shell.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	_mat_shell.render_priority = 1

	_mat_shell_rib = _make_emissive(Color("#cfc2ff"), Color("#a894ff"), 0.24, 0.26)
	_mat_shell_rib.metallic = 0.22

	_mat_flap = StandardMaterial3D.new()
	_mat_flap.albedo_color = Color(0.46, 0.42, 0.82, 0.86)
	_mat_flap.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_flap.roughness = 0.26
	_mat_flap.metallic = 0.16
	_mat_flap.emission_enabled = true
	_mat_flap.emission = Color("#7468d6")
	_mat_flap.emission_energy_multiplier = 0.20

	_mat_mist = StandardMaterial3D.new()
	_mat_mist.albedo_color = Color(0.66, 0.62, 0.98, 0.28)
	_mat_mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_mist.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_mist.render_priority = 2

	_mat_core = _make_emissive(Color("#5d62a8"), Color("#454b99"), 0.14, 0.18)
	_mat_core.vertex_color_use_as_albedo = true
	_mat_core.vertex_color_is_srgb = true
	_mat_core.metallic = 0.32

	_mat_core_band = _make_emissive(Color("#9e5510"), Color("#7d3e08"), 0.12, 0.28)
	_mat_core_band.metallic = 0.56

	_mat_halo = StandardMaterial3D.new()
	_mat_halo.albedo_color = Color(0.92, 0.64, 0.16, 0.0)
	_mat_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_halo.roughness = 0.26
	_mat_halo.metallic = 0.48
	_mat_halo.emission_enabled = true
	_mat_halo.emission = Color("#d97e12")
	_mat_halo.emission_energy_multiplier = 0.32
	_mat_halo.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_halo.render_priority = 2

	_mat_body = _make_emissive(Color("#b6ace0"), Color("#524a8f"), 0.06, 0.58)
	_mat_tip = _make_emissive(Color("#b8a6f5"), Color("#8f7be0"), 0.24, 0.26)
	var mat_foot_skirt: StandardMaterial3D = _make_emissive(Color("#776db8"), Color("#3e3778"), 0.07, 0.56)
	var mat_eye_sclera: StandardMaterial3D = _make_emissive(Color("#f7f6f0"), Color("#9aaad4"), 0.08, 0.22)
	var mat_eye_pupil: StandardMaterial3D = _make_emissive(Color("#191d3a"), Color("#111630"), 0.04, 0.08)
	var mat_blush: StandardMaterial3D = _make_emissive(Color("#e884b4"), Color("#c4528a"), 0.14, 0.52)

	# ── 1. Undulating 3-Lobe Muscular Sea-Snail Foot (腹足, y = 0.004 .. 0.145, facing -Z) ──
	_foot_front = Node3D.new()
	_foot_front.name = "FootFront"
	_foot_front.position = Vector3(0.0, 0.064, -0.165)
	_rig.add_child(_foot_front)
	var ff_m := _add_sph(_foot_front, "FootFrontPad", 0.128, Vector3.ZERO, _mat_body)
	ff_m.scale = Vector3(1.10, 0.42, 1.08)
	var ff_r := _add_cyl(_foot_front, "FootFrontSkirt", 0.142, 0.160, 0.034, 12, Vector3(0.0, -0.034, 0.0), mat_foot_skirt)
	ff_r.scale = Vector3(1.04, 1.0, 1.04)

	_foot_mid = Node3D.new()
	_foot_mid.name = "FootMid"
	_foot_mid.position = Vector3(0.0, 0.072, 0.015)
	_rig.add_child(_foot_mid)
	var fm_m := _add_sph(_foot_mid, "FootMidPad", 0.158, Vector3.ZERO, _mat_body)
	fm_m.scale = Vector3(1.14, 0.45, 1.12)
	var fm_r := _add_cyl(_foot_mid, "FootMidSkirt", 0.178, 0.196, 0.038, 14, Vector3(0.0, -0.038, 0.0), mat_foot_skirt)
	fm_r.scale = Vector3(1.06, 1.0, 1.08)

	_foot_rear = Node3D.new()
	_foot_rear.name = "FootRear"
	_foot_rear.position = Vector3(0.0, 0.056, 0.205)
	_rig.add_child(_foot_rear)
	var fr_m := _add_sph(_foot_rear, "FootRearTail", 0.110, Vector3.ZERO, mat_foot_skirt)
	fr_m.scale = Vector3(0.92, 0.42, 1.24)

	# ── 2. Cute Sea-Snail Head, Expressive Eyes & 4 Swaying Tentacles (facing -Z, z_min ≈ -0.37) ──
	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.172, -0.194)
	_rig.add_child(_head_pivot)

	var head_m := _add_sph(_head_pivot, "HeadDome", 0.132, Vector3.ZERO, _mat_body)
	head_m.scale = Vector3(1.08, 0.92, 1.02)

	# Pair of bright expressive eyes clearly visible from front-3/4 isometric camera (-Z front)
	for sx: float in [-1.0, 1.0]:
		var tag: String = "L" if sx < 0.0 else "R"
		var eye_pos := Vector3(sx * 0.072, 0.042, -0.106)
		_add_sph(_head_pivot, "EyeWhite_%s" % tag, 0.044, eye_pos, mat_eye_sclera)
		var pup := _add_sph(_head_pivot, "EyePupil_%s" % tag, 0.028, eye_pos + Vector3(sx * 0.006, 0.002, -0.026), mat_eye_pupil)
		pup.scale = Vector3(0.95, 1.08, 0.72)
		_add_sph(_head_pivot, "EyeGlint_%s" % tag, 0.012, eye_pos + Vector3(sx * 0.012 - 0.008, 0.016, -0.042), mat_eye_sclera)
		# Soft rosy cheek dot below eye
		var bl := _add_sph(_head_pivot, "Cheek_%s" % tag, 0.024, Vector3(sx * 0.102, -0.016, -0.088), mat_blush)
		bl.scale = Vector3(1.15, 0.65, 0.55)

	# 4 articulated swaying tentacles (2 upper longer feelers + 2 lower feelers, reaching r <= 0.41 <= 0.43)
	var tent_specs: Array[Array] = [
		[-0.066, 0.090, -0.068, Vector3(-0.48, 0.26, 0.24), 0.120, 0.023],
		[ 0.066, 0.090, -0.068, Vector3(-0.48, -0.26, -0.24), 0.120, 0.023],
		[-0.090, -0.004, -0.094, Vector3(-1.05, 0.34, 0.20), 0.088, 0.019],
		[ 0.090, -0.004, -0.094, Vector3(-1.05, -0.34, -0.20), 0.088, 0.019],
	]
	for i: int in range(tent_specs.size()):
		var sp: Array = tent_specs[i]
		var tp := Node3D.new()
		tp.name = "Tentacle%d" % i
		tp.position = Vector3(float(sp[0]), float(sp[1]), float(sp[2]))
		var base_r: Vector3 = sp[3] as Vector3
		tp.rotation = base_r
		_head_pivot.add_child(tp)
		var t_len: float = float(sp[4])
		var t_rad: float = float(sp[5])
		_add_cyl(tp, "Stalk", t_rad * 0.52, t_rad, t_len, 8, Vector3(0.0, t_len * 0.5, 0.0), _mat_body)
		_add_sph(tp, "TipBulb", t_rad * 1.15, Vector3(0.0, t_len + t_rad * 0.3, 0.0), _mat_tip)
		_tentacles.append(tp)
		_tentacle_base_rot.append(base_r)

	# ── 3. Sculpted Logarithmic Spiral Pearl-Mist Nautilus Shell (y = 0.09 .. 0.69, max r <= 0.39) ──
	_shell_pivot = Node3D.new()
	_shell_pivot.name = "ShellPivot"
	_shell_pivot.position = Vector3(0.0, 0.365, 0.056)
	_rig.add_child(_shell_pivot)

	# Outer custom coiled nautilus spiral shell mesh (sculpted chamber ridges + pearl-banded shading)
	var shell_mi := MeshInstance3D.new()
	shell_mi.name = "SpiralShell"
	shell_mi.mesh = _nautilus_spiral_mesh()
	shell_mi.material_override = _mat_shell
	shell_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shell_pivot.add_child(shell_mi)

	# Sculpted dorsal ridge pearls hugging the outer spine of the nautilus spiral (crisp side silhouette!)
	for k: int in range(6):
		var u: float = lerpf(0.28, 0.94, float(k) / 5.0)
		var theta: float = lerpf(-1.6 * PI, 0.55 * PI, u)
		var spiral_r: float = lerpf(0.032, 0.172, pow(u, 1.12))
		var tube_r: float = lerpf(0.038, 0.162, pow(u, 1.08))
		var ridge_r: float = spiral_r + tube_r * 0.96
		var cy: float = sin(theta) * ridge_r
		var cz: float = cos(theta) * ridge_r
		var bead_s: float = lerpf(0.022, 0.036, float(k) / 5.0)
		var bead := _add_sph(_shell_pivot, "SpiralCrest%d" % k, bead_s, Vector3(0.0, cy, cz), _mat_shell_rib)
		bead.scale = Vector3(1.65, 0.72, 0.72)

	# Central spiral umbilicus pearl medallions & coiled golden-pearl rim rings on both flanks
	for sx: float in [-1.0, 1.0]:
		var tag: String = "L" if sx < 0.0 else "R"
		var med := _add_sph(_shell_pivot, "UmbilicusPearl_%s" % tag, 0.088, Vector3(sx * 0.165, 0.0, 0.01), _mat_shell_rib)
		med.scale = Vector3(0.45, 1.0, 1.0)
		_add_torus(_shell_pivot, "UmbilicusRing_%s" % tag, 0.084, 0.106,
			Vector3(sx * 0.168, 0.0, 0.01), Vector3(1.0, 0.45, 1.0), _mat_shell_rib, Vector3(0.0, 0.0, PI * 0.5))

	# ── 4. Two Articulated Side Shell Flaps (Closed in Mist -> Wide Open When Exposed!) ──
	_flap_l = Node3D.new()
	_flap_l.name = "ShellFlapL"
	_flap_l.position = Vector3(-0.145, 0.02, -0.02)
	_shell_pivot.add_child(_flap_l)
	var flap_l_m := _add_sph(_flap_l, "FlapPlateL", 0.155, Vector3(-0.02, 0.0, 0.0), _mat_flap)
	flap_l_m.scale = Vector3(0.44, 1.08, 1.18)

	_flap_r = Node3D.new()
	_flap_r.name = "ShellFlapR"
	_flap_r.position = Vector3(0.145, 0.02, -0.02)
	_shell_pivot.add_child(_flap_r)
	var flap_r_m := _add_sph(_flap_r, "FlapPlateR", 0.155, Vector3(0.02, 0.0, 0.0), _mat_flap)
	flap_r_m.scale = Vector3(0.44, 1.08, 1.18)

	# ── 5. Sculpted Faceted Warm-Gold Core Gem, Bronze Filigree Cage & Shaded Halo Ring ──
	_gold_core = Node3D.new()
	_gold_core.name = "GoldenCore"
	_gold_core.position = Vector3(0.0, 0.02, -0.015)
	_shell_pivot.add_child(_gold_core)

	var core_gem_mi := MeshInstance3D.new()
	core_gem_mi.name = "FacetedGoldGem"
	core_gem_mi.mesh = _gold_core_gem_mesh()
	core_gem_mi.material_override = _mat_core
	core_gem_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gold_core.add_child(core_gem_mi)

	# Carved antique-bronze equatorial & meridian filigree collars giving crisp relief at every angle
	_add_torus(_gold_core, "CoreBeltEq", 0.132, 0.152, Vector3.ZERO, Vector3(1.0, 0.48, 1.0), _mat_core_band)
	_add_torus(_gold_core, "CoreBeltMeridian", 0.130, 0.148, Vector3.ZERO, Vector3(1.0, 0.45, 1.0), _mat_core_band, Vector3(PI * 0.5, 0.0, 0.0))
	_add_sph(_gold_core, "CorePoleTop", 0.028, Vector3(0.0, 0.148, 0.0), _mat_core_band)
	_add_sph(_gold_core, "CorePoleBot", 0.028, Vector3(0.0, -0.148, 0.0), _mat_core_band)

	_core_halo = _add_torus(_shell_pivot, "ExposedHalo", 0.222, 0.252,
		Vector3(0.0, 0.02, -0.01), Vector3(1.0, 1.0, 0.46), _mat_halo, Vector3(0.0, PI * 0.5, 0.0))
	_core_halo.visible = false

	# Delicate swirling lavender mist ribbon ring low around the veiled shell (no blobby bubble!)
	_mist_veil = _add_torus(_shell_pivot, "MistVeil", 0.210, 0.255,
		Vector3(0.0, -0.14, -0.01), Vector3(0.95, 0.55, 1.08), _mat_mist, Vector3(0.14, 0.0, 0.0))

	# Gentle warm amber accent light activated ONLY when exposed (zero wash-out in Almanac)
	_core_light = OmniLight3D.new()
	_core_light.name = "ExposedGlow"
	_core_light.position = Vector3(0.0, 0.40, 0.02)
	_core_light.light_color = Color("#ffbd54")
	_core_light.light_energy = 0.0
	_core_light.omni_range = 1.8
	_core_light.omni_attenuation = 1.6
	_core_light.shadow_enabled = false
	_core_light.visible = false
	_rig.add_child(_core_light)


# ── Custom Spiral Nautilus Shell Mesh & Cached Primitives (Headless-Safe) ──

static func _make_emissive(albedo: Color, glow: Color, energy: float, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.roughness = rough
	mat.emission_enabled = true
	mat.emission = glow
	mat.emission_energy_multiplier = energy
	return mat


static func _shadow_cyl_mesh() -> CylinderMesh:
	var key: String = "naut_shadow_cyl"
	if not _mesh_cache.has(key):
		var c := CylinderMesh.new()
		c.top_radius = 0.36
		c.bottom_radius = 0.36
		c.height = 0.004
		c.radial_segments = 16
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.04, 0.05, 0.14, 0.30)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.roughness = 1.0
		c.material = m
		c.get_rid()
		_mesh_cache[key] = c
	return _mesh_cache[key] as CylinderMesh


## Swept logarithmic nautilus spiral shell coiled cleanly in the YZ plane with sculpted chamber bands.
static func _nautilus_spiral_mesh() -> ArrayMesh:
	var key: String = "nautilus_spiral_v2"
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var steps: int = 28
	var ring_segs: int = 12
	var rings: Array[PackedVector3Array] = []
	var ring_cols: Array[Color] = []

	for s: int in range(steps + 1):
		var u: float = float(s) / float(steps) # 0 = inner coil apex, 1 = wide outer mouth facing -Z!
		var theta: float = lerpf(-1.6 * PI, 0.55 * PI, u)
		var spiral_r: float = lerpf(0.032, 0.172, pow(u, 1.12))
		var tube_r: float = lerpf(0.038, 0.162, pow(u, 1.08))
		# Pronounced ribbed nautilus chamber scallops + pearl stripe color banding!
		var rib_wave: float = sin(u * TAU * 8.0)
		var scallop: float = 1.0 + 0.075 * rib_wave
		var shade: float = lerpf(0.76, 1.12, 0.5 + 0.5 * rib_wave) * lerpf(0.85, 1.05, u)
		ring_cols.append(Color(minf(1.0, shade), minf(1.0, shade * 0.98), minf(1.0, shade * 1.02), 1.0))

		var center := Vector3(0.0, sin(theta) * spiral_r, cos(theta) * spiral_r)
		var radial_dir := Vector3(0.0, sin(theta), cos(theta)).normalized()
		var tangent := Vector3(0.0, cos(theta), -sin(theta)).normalized()
		var ring := PackedVector3Array()
		ring.resize(ring_segs)
		for j: int in range(ring_segs):
			var phi: float = float(j) * (TAU / float(ring_segs))
			var x_w: float = cos(phi) * tube_r * 0.84 * scallop
			var r_w: float = sin(phi) * tube_r * 1.02 * scallop
			ring[j] = center + Vector3(x_w, 0.0, 0.0) + radial_dir * r_w + tangent * (0.008 * u)
		rings.append(ring)

	for s: int in range(steps):
		var r0: PackedVector3Array = rings[s]
		var r1: PackedVector3Array = rings[s + 1]
		var c_a: Color = ring_cols[s]
		var c_b: Color = ring_cols[s + 1]
		for j: int in range(ring_segs):
			var jn: int = (j + 1) % ring_segs
			var a: Vector3 = r0[j]
			var b: Vector3 = r0[jn]
			var c: Vector3 = r1[jn]
			var d: Vector3 = r1[j]
			st.set_color(c_a); st.add_vertex(a)
			st.set_color(c_b); st.add_vertex(c)
			st.set_color(c_a); st.add_vertex(b)
			st.set_color(c_a); st.add_vertex(a)
			st.set_color(c_b); st.add_vertex(d)
			st.set_color(c_b); st.add_vertex(c)

	# Cap inner apex & outer mouth cleanly so shell is solid/watertight
	var first_ring: PackedVector3Array = rings[0]
	var c0 := Vector3.ZERO
	for pt: Vector3 in first_ring:
		c0 += pt
	c0 /= float(ring_segs)
	st.set_color(ring_cols[0])
	for j: int in range(ring_segs):
		var jn: int = (j + 1) % ring_segs
		st.add_vertex(c0); st.add_vertex(first_ring[j]); st.add_vertex(first_ring[jn])

	var last_ring: PackedVector3Array = rings[steps]
	var c1 := Vector3.ZERO
	for pt: Vector3 in last_ring:
		c1 += pt
	c1 /= float(ring_segs)
	st.set_color(ring_cols[steps])
	for j: int in range(ring_segs):
		var jn: int = (j + 1) % ring_segs
		st.add_vertex(c1); st.add_vertex(last_ring[jn]); st.add_vertex(last_ring[j])

	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.get_aabb()
	mesh.get_rid()
	_mesh_cache[key] = mesh
	return mesh


## Octagonal jewel-cut warm golden solar pearl core with crisp alternating light/bronze facets.
static func _gold_core_gem_mesh() -> ArrayMesh:
	var key: String = "nautilus_gold_gem_v1"
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides: int = 8
	var r_eq: float = 0.144
	var r_cr: float = 0.108
	var y_pole: float = 0.148
	var y_cr: float = 0.092

	var c_crown_hi := Color("#ffea8c")
	var c_crown_lo := Color("#f5b638")
	var c_mid_hi := Color("#f2a626")
	var c_mid_lo := Color("#cc7312")
	var c_bot_hi := Color("#bd640e")
	var c_bot_lo := Color("#8c4209")

	var p_top := Vector3(0.0, y_pole, 0.0)
	var p_bot := Vector3(0.0, -y_pole, 0.0)

	for i: int in range(sides):
		var a0: float = -float(i) * (TAU / float(sides))
		var a1: float = -float(i + 1) * (TAU / float(sides))
		var even: bool = (i % 2 == 0)

		var u0 := Vector3(cos(a0) * r_cr, y_cr, sin(a0) * r_cr)
		var u1 := Vector3(cos(a1) * r_cr, y_cr, sin(a1) * r_cr)
		var m0 := Vector3(cos(a0) * r_eq, 0.0, sin(a0) * r_eq)
		var m1 := Vector3(cos(a1) * r_eq, 0.0, sin(a1) * r_eq)
		var b0 := Vector3(cos(a0) * r_cr, -y_cr, sin(a0) * r_cr)
		var b1 := Vector3(cos(a1) * r_cr, -y_cr, sin(a1) * r_cr)

		_flat_tri(st, p_top, u1, u0, c_crown_hi if even else c_crown_lo)
		_flat_quad(st, u0, u1, m1, m0, c_mid_hi if even else c_mid_lo)
		_flat_quad(st, m0, m1, b1, b0, c_bot_hi if even else c_mid_lo)
		_flat_tri(st, b0, b1, p_bot, c_bot_hi if even else c_bot_lo)

	var mesh: ArrayMesh = st.commit()
	mesh.get_aabb()
	mesh.get_rid()
	_mesh_cache[key] = mesh
	return mesh


static func _flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n: Vector3 = (b - a).cross(c - a).normalized()
	st.set_normal(n)
	st.set_color(col); st.add_vertex(a)
	st.set_color(col); st.add_vertex(b)
	st.set_color(col); st.add_vertex(c)


static func _flat_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_flat_tri(st, a, b, c, col)
	_flat_tri(st, a, c, d, col)


static func _cached_cyl(rt: float, rb: float, h: float, segs: int) -> CylinderMesh:
	var key: String = "nc_%d_%d_%d_%d" % [roundi(rt * 1000.0), roundi(rb * 1000.0), roundi(h * 1000.0), segs]
	if not _mesh_cache.has(key):
		var m := CylinderMesh.new()
		m.top_radius = rt
		m.bottom_radius = rb
		m.height = h
		m.radial_segments = segs
		m.get_rid()
		_mesh_cache[key] = m
	return _mesh_cache[key] as CylinderMesh


static func _cached_sph(r: float) -> SphereMesh:
	var key: String = "ns_%d" % roundi(r * 1000.0)
	if not _mesh_cache.has(key):
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = 14
		m.rings = 8
		m.get_rid()
		_mesh_cache[key] = m
	return _mesh_cache[key] as SphereMesh


static func _cached_torus(ri: float, ro: float) -> TorusMesh:
	var key: String = "nt_%d_%d" % [roundi(ri * 1000.0), roundi(ro * 1000.0)]
	if not _mesh_cache.has(key):
		var m := TorusMesh.new()
		m.inner_radius = ri
		m.outer_radius = ro
		m.rings = 20
		m.ring_segments = 8
		m.get_rid()
		_mesh_cache[key] = m
	return _mesh_cache[key] as TorusMesh


func _add_cyl(parent: Node3D, n: String, rt: float, rb: float, h: float, segs: int, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = _cached_cyl(rt, rb, h, segs)
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_sph(parent: Node3D, n: String, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = _cached_sph(r)
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_torus(parent: Node3D, n: String, ri: float, ro: float, pos: Vector3, scl: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = _cached_torus(ri, ro)
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
