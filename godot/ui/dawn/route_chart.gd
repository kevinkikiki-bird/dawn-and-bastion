extends "res://ui/dawn/relic_display.gd"
## Tactical chart layer. This draws only the routes, piers, bridge mouths
## and sites from the live stage data. Static strokes share a single target.
const Stage = Campaign.Stage
const VIEWS := preload("res://ui/dawn/island_views.gd").VIEWS
const PAGE_SIZE: int = 4
const MAX_ISLANDS: int = 8
const MAP_CENTER: Vector2 = Vector2(136, 114)
const SEA_FOAM: Color = Color("#7cf0e0")
const CHART_GOLD: Color = Color("#ffda85")
const LOCK_MIST: Color = Color("#7fa2bd")

var _practice_lanes: Array = []
var _practice_gaps: Array = []
var _ids: Array[int] = []
var _stages: Dictionary = {}
var _buttons: Array[Button] = []

class Miniature:
	var projection: Dictionary
	var roads: Array[PackedVector2Array] = []
	var stairs: Array[PackedVector2Array] = []
	var gaps: Array[PackedVector2Array] = []
	var piers: Array[PackedVector2Array] = []
	var rails: Array[PackedVector2Array] = []
	var pads: PackedVector2Array = []
	var channel: PackedVector2Array = []
	var entrances: PackedVector2Array = []
	var core: Vector2
	var props: PackedVector2Array = []

var _miniatures: Dictionary = {}


# Every map contains hundreds of small road strokes. Draw the fixed geometry
# once per group into one transparent sheet. Panning only moves the regions.
# Only the currently open chart keeps a full-size render target.
const STAMP_SIZE := Vector2(272, 216)
const STAMP_SCALE := 2.0
var _sheet: SubViewport


func _ready() -> void:
	super()
	# Read authoritative engineering coordinates for Practice Arena (including stair detour & gaps).
	var practice := IllusionBridgeSandbox.new()
	var nodes: Dictionary = practice.get_static_graph_definition().nodes
	practice.free()
	for ids: Array in [
		[10, 11, 12, 101, 201, 21, 22, 90],
		[10, 11, 13, 102, 202, 23, 24, 90],
		[10, 11, 31, 32, 33, 22, 90],
	]:
		var road: Array[Vector3] = []
		for n: int in ids:
			road.append(nodes[n])
		_practice_lanes.append(road)
	_practice_gaps = [[nodes[101], nodes[201]], [nodes[102], nodes[202]]]
	for id: int in Stage.Data.LEVELS:
		_stages[id] = Stage.new(id)
	_setup_sheet()


func _setup_sheet() -> void:
	_sheet = SubViewport.new()
	_sheet.name = "Islands"
	_sheet.size = Vector2i(2, 2)
	_sheet.disable_3d = true
	_sheet.gui_disable_input = true
	_sheet.transparent_bg = true
	_sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_sheet)
	for i: int in range(MAX_ISLANDS):
		var stamp := Control.new()
		stamp.size = STAMP_SIZE
		stamp.scale = Vector2.ONE * STAMP_SCALE
		stamp.position = _stamp_rect(i).position
		stamp.draw.connect(_paint_stamp.bind(stamp, i))
		_sheet.add_child(stamp)
	visibility_changed.connect(_sync_sheet)


func _sync_sheet() -> void:
	if not visible:
		_sheet.size = Vector2i(2, 2)
		return
	_sheet.size = Vector2i(STAMP_SIZE * Vector2(2, ceili(_ids.size() / 2.0)) * STAMP_SCALE)
	for stamp: Control in _sheet.get_children():
		stamp.queue_redraw()
	_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE


func _stamp_rect(i: int) -> Rect2:
	var span := STAMP_SIZE * STAMP_SCALE
	return Rect2(Vector2(i % 2, i >> 1) * span, span)


func _paint_stamp(tile: Control, i: int) -> void:
	if i >= _ids.size():
		return
	var id: int = _ids[i]
	var theme_id: int = id
	var chart := _miniature(id)
	var locked := _buttons[i].disabled
	if not chart.gaps.is_empty():
		_draw_optical_miniature(tile, theme_id, chart, MAP_CENTER, locked)
	else:
		_draw_land_miniature(tile, theme_id, chart, MAP_CENTER, locked)


func _draw_motion(tile: Button, theme_id: int, chart: Miniature, locked: bool) -> void:
	# Move one glint at a time between the actual lips. Leave the missing edge open.
	for i: int in range(chart.gaps.size()):
		var phase := fposmod(_age * 0.67 - float(i), float(chart.gaps.size()))
		if phase < 1.0:
			var gap := chart.gaps[i]
			var at := gap[0].lerp(gap[1], phase)
			_shine(tile, at, Vector2(13, 13), Color(CHART_GOLD, 0.65 * sin(phase * PI)))
			Hud._star(tile, at, 4.5, Color(WHITE, sin(phase * PI)))
	for rail: PackedVector2Array in chart.rails:
		var platform := rail[0].lerp(rail[-1], 0.5 - 0.5 * cos(_age * 1.4))
		tile.draw_circle(platform, 5.2, INK, true, -1, true)
		tile.draw_circle(platform, 3.8, CHART_GOLD, true, -1, true)
	match theme_id:
		1:
			var hub := chart.props[0] + Vector2(1, -10)
			for a: float in [0.0, PI * 0.5]:
				var d: Vector2 = Vector2.RIGHT.rotated(a + _age * 1.4) * 5.5
				tile.draw_line(hub - d, hub + d, WHITE, 1.8, true)
		5:
			if not locked:
				for k: int in range(chart.props.size()):
					var phase := _age * 2.0 + k
					var firefly := chart.props[k] + Vector2(8 * sin(phase), -23 + 6 * cos(phase))
					_shine(tile, firefly, Vector2(16, 16), Color("#cdff66", 0.76))
					tile.draw_circle(firefly, 2.4, Color("#f5ff9e"), true, -1, true)
		6:
			_draw_mini_mill(tile, chart.props[0], locked)
			_draw_mini_mill(tile, chart.props[3], locked)
		Stage.HARBOR:
			_draw_crane(tile, chart.props[0], 1)
			_draw_crane(tile, chart.props[3], -1)
		107:
			for n: int in range(7):
				var t := fposmod(_age * 0.24 + n * 0.43, 1.0)
				var petal := MAP_CENTER + Vector2(94 + sin(t * 4 + n) * 16, -33 + t * 40)
				tile.draw_circle(petal, 2.1, Color("#ffc6dc", sin(t * PI)), true, -1, true)
		108:
			_shine(tile, MAP_CENTER + Vector2(-94, -14), Vector2(23, 23), Color(CHART_GOLD, 0.45 + 0.20 * sin(_age * 2.0)))
		Stage.RING:
			for j: int in range(3):
				var p := MAP_CENTER + Vector2(-62 + 56 * j, -38 + 5 * sin(_age + j))
				Hud._star(tile, p, 3.9, Color(WHITE, 0.45 + 0.38 * sin(_age * 2.0 + j)))
		Stage.BUDGET:
			_draw_mini_gear(tile, chart.props[4] + Vector2(0, -5), 6.8, _age * 0.65, locked)
			_draw_mini_gear(tile, chart.props[1] + Vector2(0, -5), 6.2, -_age * 0.72, locked)
		Stage.RELAY:
			if not locked:
				var glow_l: float = 0.50 + 0.25 * sin(_age * 2.2)
				var glow_r: float = 0.50 + 0.25 * sin(_age * 2.2 + PI)
				var lp: Vector2 = MAP_CENTER + Vector2(-94, -12)
				var rp: Vector2 = MAP_CENTER + Vector2(92, -12)
				_shine(tile, lp, Vector2(22, 22), Color(CHART_GOLD, glow_l))
				_shine(tile, rp, Vector2(22, 22), Color(SEA_FOAM, glow_r))
				Hud._star(tile, lp, 3.4 + glow_l * 1.4, WHITE)
				Hud._star(tile, rp, 3.4 + glow_r * 1.4, WHITE)
		Stage.ENDLESS:
			if not locked:
				for idx: int in [5, 2]:
					var lamp: Vector2 = chart.props[idx] + Vector2(0, -19)
					var sweep: float = _age * 1.35 + (0.0 if idx == 5 else PI)
					var beam_dir: Vector2 = Vector2.from_angle(sweep)
					var side: Vector2 = beam_dir.orthogonal() * 3.8
					tile.draw_colored_polygon([lamp, lamp + beam_dir * 20.0 - side, lamp + beam_dir * 20.0 + side], Color(CHART_GOLD, 0.24))
					_shine(tile, lamp, Vector2(18, 18), Color(CHART_GOLD, 0.55 + 0.20 * sin(_age * 2.6 + idx)))
					Hud._star(tile, lamp, 3.4, WHITE)
		Stage.BREAKWATER:
			if not locked:
				var glow_a: float = 0.48 + 0.22 * sin(_age * 2.1)
				var glow_b: float = 0.48 + 0.22 * sin(_age * 2.1 + 1.4)
				for side_i: int in range(2):
					var base_p: Vector2 = MAP_CENTER + (Vector2(-94.0, -10.0) if side_i == 0 else Vector2(92.0, -12.0))
					var g_val: float = glow_a if side_i == 0 else glow_b
					for dx: float in [-5.5, 5.5]:
						var lp: Vector2 = base_p + Vector2(dx, 0.0)
						_shine(tile, lp, Vector2(14, 14), Color("#ff7442", g_val))
						tile.draw_circle(lp, 2.2, Color("#ffe39c", 0.72 + g_val * 0.28), true, -1, true)
		Stage.FOG_BAY:
			if not locked:
				for idx: int in [1, 5]:
					var mp: Vector2 = chart.props[idx] + Vector2(0, -15)
					var pulse: float = 0.48 + 0.24 * sin(_age * 2.3 + float(idx))
					_shine(tile, mp, Vector2(18, 18), Color(CHART_GOLD, pulse))
					Hud._star(tile, mp, 3.6 + pulse * 1.1, WHITE)
				for b_i: int in range(3):
					var off: Vector2 = [Vector2(-108, -12), Vector2(108, -8), Vector2(2, 74)][b_i]
					var bp: Vector2 = MAP_CENTER + off + Vector2(0, sin(_age * 2.0 + float(b_i) * 1.7) * 2.2)
					_shine(tile, bp, Vector2(14, 14), Color(SEA_FOAM, 0.56))
					tile.draw_circle(bp, 2.4, CHART_GOLD, true, -1, true)
		Stage.LIGHT_DOCK:
			if not locked:
				for b_i: int in range(2):
					var tip: Vector2 = MAP_CENTER + (Vector2(-114, -6) if b_i == 0 else Vector2(114, -10))
					var flutter: float = sin(_age * 3.1 + float(b_i) * 1.8) * 2.4
					tile.draw_line(tip, tip + Vector2(9.0 if b_i == 0 else -9.0, flutter), Color("#ff7040"), 2.4, true)
					_shine(tile, tip, Vector2(12, 12), Color(CHART_GOLD, 0.46 + 0.22 * sin(_age * 2.4 + b_i)))
		Stage.RAINBOW:
			if not locked:
				var rb_cols: Array[Color] = [Color("#ff7b7b"), Color("#ffbe55"), Color("#56f2c8"), Color("#b89aff")]
				for j: int in range(4):
					var u: float = fposmod(_age * 0.26 + float(j) * 0.25, 1.0)
					var x_p: float = lerpf(-78.0, 78.0, u)
					var arc_y: float = -46.0 + pow((u - 0.5) * 2.0, 2.0) * 18.0
					var sp: Vector2 = MAP_CENTER + Vector2(x_p, arc_y)
					Hud._star(tile, sp, 3.8, Color(rb_cols[j], sin(u * PI)))


func _miniature(id: int) -> Miniature:
	if _miniatures.has(id):
		return _miniatures[id]
	var chart := Miniature.new()
	var stage: Stage = _stages.get(id)
	var lanes: Array = _practice_lanes if stage == null else stage.lanes
	var gaps: Array = _practice_gaps if stage == null else stage.gaps
	var pads: Array[Vector3] = Campaign.Layout.POSITIONS if stage == null else stage.pads
	var rails: Array = [] if stage == null else stage.rails
	var projection := _compute_island_projection(id, lanes, pads, not gaps.is_empty(), rails)
	chart.projection = projection
	chart.core = _proj(lanes[0][-1], MAP_CENTER, projection)
	for pad: Vector3 in pads:
		chart.pads.append(_proj(pad, MAP_CENTER, projection))
	for track: Array in rails:
		var ends: PackedVector2Array = []
		for point: Vector3 in track:
			ends.append(_proj(point, MAP_CENTER, projection))
		chart.rails.append(ends)
	if id == Stage.CORAL:
		for point: Vector3 in Stage.CHANNEL:
			chart.channel.append(_proj(point, MAP_CENTER, projection))
	var mouths: PackedVector2Array = []
	for gap: Array in gaps:
		var a := _proj(gap[0], MAP_CENTER, projection)
		var b := _proj(gap[1], MAP_CENTER, projection)
		chart.gaps.append(PackedVector2Array([a, b]))
		mouths.append(a)
		mouths.append(b)
	var toward: Vector3 = projection.toward
	var segments: Array[Dictionary] = []
	var seen: Dictionary = {}
	for lane: Array in lanes:
		var start := _proj(lane[0], MAP_CENTER, projection)
		if start not in chart.entrances:
			chart.entrances.append(start)
		for s: int in range(1, lane.size()):
			var a: Vector3 = lane[s - 1]
			var b: Vector3 = lane[s]
			if _is_gap(a, b, gaps) or seen.has([a, b]) or seen.has([b, a]):
				continue
			seen[[a, b]] = true
			segments.append({"a": a, "b": b, "depth": toward.dot(a + b)})
	segments.sort_custom(func(u: Dictionary, v: Dictionary) -> bool: return u.depth < v.depth)
	for segment: Dictionary in segments:
		var a: Vector3 = segment.a
		var b: Vector3 = segment.b
		var road := PackedVector2Array([_proj(a, MAP_CENTER, projection), _proj(b, MAP_CENTER, projection)])
		chart.roads.append(road)
		if absf(a.y - b.y) > 0.05:
			chart.stairs.append(road)
		if chart.gaps.is_empty():
			continue
		for end: int in range(2):
			var p := road[end]
			var clear := true
			for other: Vector2 in mouths:
				if p.distance_to(other) < 9.0:
					clear = false
					break
			for pier: PackedVector2Array in chart.piers:
				if p.distance_to(pier[0]) < 12.0:
					clear = false
					break
			if clear:
				var height := a.y if end == 0 else b.y
				chart.piers.append(PackedVector2Array([p, p + Vector2(0, 16.0 + height * 7.5)]))
	if gaps.is_empty():
		var theme_id := id
		var inset := 0.90 if theme_id in [5, 6, 7, 8, Stage.HARBOR] else 0.85
		for slot: int in [5, 11, 21, 29, 37, 47, 55]:
			chart.props.append(MAP_CENTER.lerp(_coast_point(theme_id, TAU * slot / 64.0), inset))
	_miniatures[id] = chart
	return chart


func _compute_island_projection(id: int, routes: Array, pads: Array[Vector3], optical: bool, rails: Array = []) -> Dictionary:
	# Flatten height on the chart only. The gameplay projection deliberately
	# superimposes two lips in Q0, but on the map both ends must stay legible.
	var yaw := deg_to_rad(VIEWS[id][0])
	var pitch := deg_to_rad(VIEWS[id][1])
	var right := Vector3(cos(yaw), 0, -sin(yaw)) * sqrt(2.0)
	var fore := Vector3(sin(yaw), 0, cos(yaw))
	var toward := fore * cos(pitch) + Vector3.UP * sin(pitch)
	var down := (fore * sin(pitch) - Vector3.UP * cos(pitch)) * sqrt(2.0)
	# The end of a raised rail can hide a fixed site behind it. Compress
	# vertical relief in mechanism diagrams just as for illusion bridges.
	if optical or not rails.is_empty():
		down.y = -0.24
	var min_x: float = INF
	var max_x: float = -INF
	var min_y: float = INF
	var max_y: float = -INF
	var samples: Array[Vector3] = []
	for road: Array in routes + rails:
		for pt: Variant in road:
			samples.append(pt as Vector3)
	for p: Vector3 in pads:
		samples.append(p)
	for v: Vector3 in samples:
		var rx := right.dot(v)
		var ry: float = down.dot(v)
		min_x = minf(min_x, rx)
		max_x = maxf(max_x, rx)
		min_y = minf(min_y, ry)
		max_y = maxf(max_y, ry)
	var span_x: float = maxf(4.5, max_x - min_x)
	var span_y: float = maxf(3.0, max_y - min_y)
	var scale_k: float = minf((176.0 if optical else 162.0) / span_x, (100.0 if optical else 96.0) / span_y)
	scale_k = clampf(scale_k, 9.2, 13.8)
	var cx: float = (min_x + max_x) * 0.5
	var cy: float = (min_y + max_y) * 0.5
	return {"scale": scale_k, "cx": cx, "cy": cy, "down": down, "right": right, "toward": toward}


func _proj(v: Vector3, center: Vector2, pinfo: Dictionary) -> Vector2:
	var k: float = float(pinfo["scale"])
	var rx: float = v.dot(pinfo["right"]) - float(pinfo["cx"])
	var ry: float = v.dot(pinfo["down"]) - float(pinfo["cy"])
	return center + Vector2(rx * k, ry * k)


func _quad_bezier(a: Vector2, ctrl: Vector2, b: Vector2, t: float) -> Vector2:
	var inv: float = 1.0 - t
	return a * (inv * inv) + ctrl * (2.0 * inv * t) + b * (t * t)


func _draw_ellipse_arc(canvas: Control, p: Vector2, rad: Vector2, col: Color, width: float) -> void:
	var pts: PackedVector2Array = []
	for j: int in range(49):
		var a: float = float(j) * TAU / 48.0
		pts.append(p + Vector2(cos(a) * rad.x, sin(a) * rad.y))
	canvas.draw_polyline(pts, col, width, true)


# ==============================================================================
# Optical skyways and signal relay
# ==============================================================================

func _draw_optical_miniature(tile: Control, id: int, chart: Miniature, center: Vector2, locked: bool) -> void:
	# Theme colors matching the real 3D Monument Valley skyways
	var pal: Dictionary = _optical_palette(id, locked)
	var pier_col: Color = pal["pier"]
	var wall_col: Color = pal["wall"]
	var deck_col: Color = pal["deck"]
	var trim_col: Color = pal["trim"]
	var accent: Color = pal["accent"]

	# 1. Floating turquoise water shoal disc & miniature decorative meadow islets / sea reefs
	var sea_disc: PackedVector2Array = []
	for j: int in range(40):
		var a: float = float(j) * TAU / 40.0
		sea_disc.append(center + Vector2(0.0, 12.0) + Vector2(cos(a) * 96.0, sin(a) * 53.0))
	tile.draw_colored_polygon(sea_disc, Color("#209ea2", 0.24 if not locked else 0.12))

	# Cute compact miniature meadow islets tucked in clear open corners (echoing real y=0 farm islets!)
	var islet_offsets: Array[Vector2] = [Vector2(-68, 22), Vector2(66, 24), Vector2(-56, -24)]
	for k: int in range(islet_offsets.size()):
		if id in [107, 108, Stage.RING, Stage.RELAY, Stage.BREAKWATER, Stage.RAINBOW] or (id == Stage.PRACTICE and k == 2):
			continue
		var ip: Vector2 = center + islet_offsets[k]
		tile.draw_circle(ip + Vector2(0, 7), 10.5, Color(pier_col, 0.85), true, -1, true)
		tile.draw_circle(ip, 10.5, Color("#56b877") if not locked else Color("#3b6b59"), true, -1, true)
		tile.draw_arc(ip, 10.5, 0, TAU, 16, Color("#96e8ad", 0.65), 1.2, true)

	# Leave each true gap open, including the four mouths on the relay course.
	_draw_optical_landmarks(tile, id, center, accent, wall_col, locked)
	for pier: PackedVector2Array in chart.piers:
		var cap := pier[0] + Vector2(0, 3)
		tile.draw_line(cap, pier[1], Color(INK, 0.55), 6.2, true)
		tile.draw_line(cap, pier[1], pier_col, 4.0, true)
		tile.draw_arc(pier[1], 5.5, 0.0, TAU, 14, Color(SEA_FOAM, 0.45), 1.1, true)
	for seg: PackedVector2Array in chart.roads:
		var pa := seg[0]
		var pb := seg[1]
		var is_stair := seg in chart.stairs
		tile.draw_line(pa + Vector2(0, 4.5), pb + Vector2(0, 4.5), Color(INK, 0.65), 9.0, true)
		tile.draw_line(pa + Vector2(0, 3.2), pb + Vector2(0, 3.2), wall_col, 7.6, true)
		tile.draw_line(pa, pb, Color(INK, 0.72), 8.2, true)
		tile.draw_line(pa, pb, trim_col if is_stair else deck_col, 5.4, true)
		if is_stair:
			_draw_steps(tile, pa, pb, wall_col.darkened(0.22))
		else:
			tile.draw_circle(pa, 2.7, deck_col, true, -1, true)
			tile.draw_circle(pb, 2.7, deck_col, true, -1, true)

	# A moving glint associates the two ends without drawing a continuous road.
	for i: int in range(chart.gaps.size()):
		var gap := chart.gaps[i]
		var a := gap[0]
		var b := gap[1]
		var divisions := 2 if a.distance_to(b) < 28.0 else 4
		for d: int in range(1, divisions):
			var spark := a.lerp(b, float(d) / divisions)
			tile.draw_circle(spark, 2.35, Color(INK, 0.80), true, -1, true)
			tile.draw_circle(spark, 1.35, CHART_GOLD, true, -1, true)
		for p: Vector2 in gap:
			tile.draw_circle(p, 4.4, INK, true, -1, true)
			tile.draw_circle(p, 2.8, CHART_GOLD, true, -1, true)
	_draw_sites(tile, chart, wall_col, locked)


func _draw_steps(tile: Control, a: Vector2, b: Vector2, color: Color) -> void:
	var steps := maxi(3, roundi(a.distance_to(b) / 5.5))
	var half_width := a.direction_to(b).orthogonal() * 2.5
	for k: int in range(1, steps):
		var p := a.lerp(b, float(k) / steps)
		tile.draw_line(p - half_width, p + half_width, color, 1.2, true)


func _draw_sites(tile: Control, chart: Miniature, gate: Color, locked: bool) -> void:
	for p: Vector2 in chart.pads:
		tile.draw_circle(p, 3.0, Color(INK, 0.75), true, -1, true)
		tile.draw_circle(p, 1.7, Color(WHITE, 0.88 if not locked else 0.45), true, -1, true)
	for rail: PackedVector2Array in chart.rails:
		for p: Vector2 in rail:
			tile.draw_circle(p, 4.4, INK, true, -1, true)
			tile.draw_circle(p, 2.8, SEA_FOAM, true, -1, true)
	for p: Vector2 in chart.entrances:
		_draw_mini_gate(tile, p, gate, locked)
	_draw_mini_core(tile, chart, locked)


func _optical_palette(id: int, locked: bool) -> Dictionary:
	var p: Dictionary
	match id:
		100: # Practice: Coral + Teal classic Monument colors
			p = {"pier": Color("#3f6f74"), "wall": Color("#d47e8c"), "deck": Color("#fbf2e5"), "trim": Color("#eadac4"), "accent": Color("#5ae8d8")}
		104: # Coral Sky-Steps
			p = {"pier": Color("#8b3f56"), "wall": Color("#e38598"), "deck": Color("#fff3eb"), "trim": Color("#f2d0c8"), "accent": Color("#46e6dc")}
		105: # Amber Gallery
			p = {"pier": Color("#7c462a"), "wall": Color("#de9448"), "deck": Color("#fff4df"), "trim": Color("#edd0a2"), "accent": Color("#ffd256")}
		107: # Sakura terraces
			p = {"pier": Color("#904356"), "wall": Color("#f582a2"), "deck": Color("#fff2de"), "trim": Color("#fac6cf"), "accent": Color("#fea3bf")}
		108: # Moonlit silver
			p = {"pier": Color("#273f7c"), "wall": Color("#7295df"), "deck": Color("#f1f8ff"), "trim": Color("#bcd9fa"), "accent": Color("#8df0ff")}
		Stage.RELAY:
			p = {"pier": Color("#1b6c7a"), "wall": Color("#ceb987"), "deck": Color("#fffaf0"), "trim": Color("#f3c76d"), "accent": Color("#88f3e4")}
		Stage.BREAKWATER:
			p = {"pier": Color("#144c60"), "wall": Color("#2b828f"), "deck": Color("#f7efe0"), "trim": Color("#d8a866"), "accent": Color("#ff683e")}
		Stage.RAINBOW:
			p = {"pier": Color("#46599c"), "wall": Color("#a996e0"), "deck": Color("#fffdf9"), "trim": Color("#f5c97a"), "accent": Color("#ff9848")}
		Stage.RING: # Polar crystals
			p = {"pier": Color("#364991"), "wall": Color("#a087e5"), "deck": Color("#dbfff8"), "trim": Color("#aee7eb"), "accent": Color("#72fcd5")}
		_: # 106 Jade Trio
			p = {"pier": Color("#285a4a"), "wall": Color("#5db48e"), "deck": Color("#f2fbf4"), "trim": Color("#cde9d8"), "accent": Color("#5ef5cc")}
	if locked:
		for k: String in p.keys():
			p[k] = (p[k] as Color).darkened(0.40)
	return p


func _draw_far_skyway(tile: Control, id: int, center: Vector2, wall: Color) -> void:
	var left := center + Vector2(-94, 6)
	var right := center + Vector2(94, 3)
	for p: Vector2 in [left, right]:
		_draw_ellipse_arc(tile, p + Vector2(0, 5), Vector2(15, 7), Color(SEA_FOAM, 0.46), 1.3)
		tile.draw_line(p + Vector2(-6, 2), p + Vector2(6, 2), wall.darkened(0.40), 8.0, true)
		tile.draw_line(p + Vector2(-6, -1), p + Vector2(6, -1), wall.lightened(0.8), 5.0, true)
	match id:
		107:
			# A vermilion shrine gate and a pair of pink cherry trees.
			for side: int in [-1, 1]:
				var base := left + Vector2(6 * side, -2)
				tile.draw_line(base, base + Vector2(-side, -13), Color("#ed594c"), 3, true)
				tile.draw_line(base, base + Vector2(0, -3), INK, 3, true)
				_draw_mini_puff_tree(tile, right + Vector2(side * 4, side * 3), Color("#ff8ba0"), Color("#ffd2df"), false)
			tile.draw_line(left + Vector2(-9, -11), left + Vector2(9, -11), Color("#ffc87a"), 2.0, true)
			tile.draw_polyline([left + Vector2(-12, -17), left + Vector2(-6, -15),
					left + Vector2(6, -15), left + Vector2(12, -17)], INK, 4.8, true)
			tile.draw_line(left + Vector2(-10, -14), left + Vector2(10, -14), Color("#ff7055"), 2.1, true)
		108:
			# A silver lighthouse casts a warm glint toward the crescent.
			var lamp := left + Vector2(0, -20)
			tile.draw_colored_polygon([left + Vector2(-6, 0), left + Vector2(6, 0),
					lamp + Vector2(3, 0), lamp + Vector2(-3, 0)], Color("#e4f6ff"))
			tile.draw_line(left + Vector2(-4, -8), left + Vector2(4, -8), wall, 4, true)
			tile.draw_rect(Rect2(lamp - Vector2(5, 5), Vector2(10, 10)), Color("#39558e"))
			tile.draw_circle(lamp, 3, CHART_GOLD, true, -1, true)
			tile.draw_colored_polygon([lamp + Vector2(-7, -4), lamp + Vector2(7, -4), lamp + Vector2(0, -10)], wall)
			var moon := right + Vector2(0, -16)
			_shine(tile, moon, Vector2(27, 27), Color("#98edff", 0.56))
			var crescent: PackedVector2Array = []
			for j: int in range(21):
				var a := lerpf(-1.28, 2.58, j / 20.0)
				crescent.append(moon - Vector2.from_angle(a) * 10)
			for j: int in range(1, 12):
				var t := j / 12.0
				crescent.append(_quad_bezier(crescent[20], moon + Vector2(-8, 5), crescent[0], t))
			tile.draw_colored_polygon(crescent, Color("#fff5be"))
			Hud._star(tile, moon + Vector2(6, 6), 4.0, WHITE)
		Stage.RING:
			var tints: Array[Color] = [Color("#5affcc"), Color("#7bdfff"), Color("#cfaaff")]
			for i: int in range(3):
				var ribbon: PackedVector2Array = []
				for j: int in range(29):
					var u := j / 28.0
					var wave := sin(u * TAU * 1.4 + i * 0.25)
					ribbon.append(center + Vector2(160 * u - 80, -37 - 5 * i + 6 * wave))
				tile.draw_polyline(ribbon, Color(tints[i], 0.2), 8.5, true)
				tile.draw_polyline(ribbon, Color(tints[i], 0.65), 2.4, true)
			for p: Vector2 in [left, right]:
				for j: int in range(3):
					var base := p + Vector2((j - 1) * 6, -1)
					var tip := base + Vector2((j - 1) * 4, -23 if j == 1 else -12)
					tile.draw_colored_polygon([base + Vector2(-4, 0), base + Vector2(4, 0), tip], tints[j])
					tile.draw_line(base, tip, Color(WHITE, 0.62), 1.5, true)
				Hud._star(tile, p + Vector2(0, -25), 3.7, WHITE)


func _draw_optical_landmarks(tile: Control, id: int, center: Vector2, accent: Color, wall: Color, locked: bool) -> void:
	if locked:
		return
	if id in [107, 108, Stage.RING]:
		_draw_far_skyway(tile, id, center, wall)
		return
	if id == Stage.RAINBOW:
		# Sunrise 5-band rainbow ribbons arching gracefully behind the cloud-mist skyway
		var rb_cols: Array[Color] = [Color("#ff6b6b"), Color("#ffae44"), Color("#ffe466"), Color("#4be8b8"), Color("#a17dff")]
		for b_i: int in range(rb_cols.size()):
			var arc_pts: PackedVector2Array = []
			for j: int in range(25):
				var u: float = float(j) / 24.0
				var x_p: float = lerpf(-84.0, 84.0, u)
				var y_p: float = -48.0 - float(b_i) * 3.0 + pow((u - 0.5) * 2.0, 2.0) * 22.0
				arc_pts.append(center + Vector2(x_p, y_p))
			tile.draw_polyline(arc_pts, Color(rb_cols[b_i], 0.72), 2.5, true)
		# Fluffy cloud-mist banks & twin sunlit iridescent prism spires flanking left/right
		for side_i: int in range(2):
			var p: Vector2 = center + (Vector2(-94.0, 6.0) if side_i == 0 else Vector2(94.0, 4.0))
			_draw_ellipse_arc(tile, p + Vector2(0, 6), Vector2(16, 7), Color(SEA_FOAM, 0.44), 1.3)
			tile.draw_circle(p + Vector2(-7, 1), 6.5, Color("#eef4ff"), true, -1, true)
			tile.draw_circle(p + Vector2(7, 1), 6.0, Color("#eef4ff"), true, -1, true)
			tile.draw_circle(p + Vector2(0, -1), 8.0, WHITE, true, -1, true)
			var c_main: Color = Color("#ffad42") if side_i == 0 else Color("#52ecc0")
			var c_sub: Color = Color("#ff6b6b") if side_i == 0 else Color("#a17dff")
			tile.draw_colored_polygon([p + Vector2(-5.0, -2), p + Vector2(5.0, -2), p + Vector2(0, -24)], INK)
			tile.draw_colored_polygon([p + Vector2(-3.8, -2), p + Vector2(3.8, -2), p + Vector2(0, -22)], c_main)
			tile.draw_colored_polygon([p + Vector2(2.0, -2), p + Vector2(8.0, -2), p + Vector2(6.5, -13)], c_sub)
			Hud._star(tile, p + Vector2(0, -24), 3.6, WHITE)
		return
	var spots: Array[Vector2] = [Vector2(-92, 4), Vector2(88, 6)]
	for sp: Vector2 in spots:
		var p: Vector2 = center + sp
		if id == 100: # Golden lagoon buoys
			tile.draw_arc(p + Vector2(0, 4), 7.0, 0, TAU, 16, Color(SEA_FOAM, 0.55), 1.2, true)
			tile.draw_circle(p + Vector2(0, 3), 3.6, Color("#f7efe1"), true, -1, true)
			tile.draw_line(p + Vector2(0, 1), p + Vector2(0, -6), CHART_GOLD, 1.8, true)
			tile.draw_circle(p + Vector2(0, -7), 2.4, CHART_GOLD, true, -1, true)
		elif id == 104: # Coral reef branches
			tile.draw_circle(p + Vector2(0, 4), 5.0, wall.darkened(0.35), true, -1, true)
			tile.draw_line(p + Vector2(0, 3), p + Vector2(-4, -5), wall, 2.6, true)
			tile.draw_line(p + Vector2(0, 3), p + Vector2(4, -4), wall.lightened(0.25), 2.2, true)
			tile.draw_circle(p + Vector2(-4, -6), 2.2, wall.lightened(0.3), true, -1, true)
		elif id == 105: # Stepped sandstone obelisk spire
			tile.draw_colored_polygon([p + Vector2(-4, 5), p + Vector2(4, 5), p + Vector2(0, -9)], wall)
			tile.draw_circle(p + Vector2(0, -10), 2.2, accent, true, -1, true)
		elif id == Stage.RELAY: # Platinum & teal coastal relay lanterns
			var is_left: bool = sp.x < 0.0
			var lp: Vector2 = center + Vector2(-94.0 if is_left else 92.0, 5.0)
			var lamp_col: Color = CHART_GOLD if is_left else accent
			_draw_ellipse_arc(tile, lp + Vector2(0, 4), Vector2(13.0, 5.8), Color(SEA_FOAM, 0.50), 1.3)
			tile.draw_colored_polygon([lp + Vector2(-5.5, 4), lp + Vector2(5.5, 4), lp + Vector2(3.5, -2), lp + Vector2(-3.5, -2)], Color("#175e6e"))
			tile.draw_line(lp + Vector2(0, -1), lp + Vector2(0, -13), Color("#f6ecd0"), 2.6, true)
			# Delicate wing brackets and warm/mint beacon lantern
			tile.draw_line(lp + Vector2(-6.5, -16), lp + Vector2(6.5, -16), Color("#e5c47a"), 2.0, true)
			tile.draw_circle(lp + Vector2(0, -17), 5.2, INK, true, -1, true)
			tile.draw_circle(lp + Vector2(0, -17), 3.6, lamp_col, true, -1, true)
			tile.draw_colored_polygon([lp + Vector2(-4.5, -20.5), lp + Vector2(4.5, -20.5), lp + Vector2(0, -25)], Color("#238b96"))
		elif id == Stage.BREAKWATER: # Offshore twin-lantern glazed-teal breakwater harbor pilings
			var is_left: bool = sp.x < 0.0
			var lp: Vector2 = center + Vector2(-94.0 if is_left else 92.0, 6.0 if is_left else 4.0)
			_draw_ellipse_arc(tile, lp + Vector2(0, 4), Vector2(13.0, 5.8), Color(SEA_FOAM, 0.48), 1.3)
			tile.draw_colored_polygon([lp + Vector2(-6.0, 4), lp + Vector2(6.0, 4), lp + Vector2(4.2, -2), lp + Vector2(-4.2, -2)], Color("#175669"))
			tile.draw_line(lp + Vector2(-4.0, -2), lp + Vector2(4.0, -2), Color("#f6eedc"), 2.2, true)
			# Pale-bronze harbor davit post & crossbar holding twin warm-red hanging lanterns
			tile.draw_line(lp + Vector2(0, -2), lp + Vector2(0, -19), Color("#d4a464"), 2.4, true)
			tile.draw_line(lp + Vector2(-7.5, -18), lp + Vector2(7.5, -18), Color("#d4a464"), 2.2, true)
			for dx: float in [-5.5, 5.5]:
				tile.draw_circle(lp + Vector2(dx, -15.5), 4.0, INK, true, -1, true)
				tile.draw_circle(lp + Vector2(dx, -15.5), 2.7, accent, true, -1, true)
		else: # 106 Jade crystal spire
			tile.draw_colored_polygon([p + Vector2(-3.5, 5), p + Vector2(3.5, 5), p + Vector2(0, -8)], accent)
			tile.draw_colored_polygon([p + Vector2(2, 5), p + Vector2(7, 5), p + Vector2(5, -3)], wall.lightened(0.2))


# ==============================================================================
# Campaign, mechanism and challenge coasts
# ==============================================================================

func _draw_land_miniature(tile: Control, id: int, chart: Miniature, center: Vector2, locked: bool) -> void:
	var pal: Dictionary = _land_palette(id, locked)
	var top_col: Color = pal["top"]
	var rim_col: Color = pal["rim"]
	var cliff_col: Color = pal["cliff"]
	var rock_col: Color = pal["rock"]
	var beach_col: Color = pal["beach"]

	# 1. Distinct per-island shoreline silhouette (NOT identical ovals!)
	var edge: PackedVector2Array = []
	var tones: PackedColorArray = []
	var steps: int = 64
	for j: int in range(steps):
		var theta: float = TAU * float(j) / float(steps)
		var dir: Vector2 = Vector2.from_angle(theta)
		edge.append(_coast_point(id, theta))
		tones.append(top_col.lightened(0.14 - (dir.x * 0.7 + dir.y) * 0.11))

	# Endless tide vortex swirls framing the outer sea rim cleanly behind the cliffs
	if id == Stage.ENDLESS:
		var swirl_center: Vector2 = center + Vector2(0.0, 12.0)
		var swirl_alpha: float = 0.52 if not locked else 0.22
		for arm: int in range(3):
			var base_a: float = float(arm) * TAU / 3.0 + 0.35
			var wake: PackedVector2Array = []
			var crest: PackedVector2Array = []
			for step_i: int in range(17):
				var u: float = float(step_i) / 16.0
				var ang: float = base_a + u * 1.48
				var rx: float = lerpf(108.0, 124.0, u)
				var ry: float = lerpf(64.0, 76.0, u)
				wake.append(swirl_center + Vector2(cos(ang) * rx, sin(ang) * ry))
				crest.append(swirl_center + Vector2(cos(ang) * (rx - 2.2), sin(ang) * (ry - 1.5)))
			tile.draw_polyline(wake, Color("#35bfe8", swirl_alpha * 0.72), 4.0, true)
			tile.draw_polyline(crest, Color("#ccf7ff", swirl_alpha), 1.5, true)
			tile.draw_circle(crest[-1], 2.0, Color("#e2fcff", swirl_alpha), true, -1, true)

	# Beach shelf / ice floe / obsidian shoal ring beneath cliffs
	var shore: PackedVector2Array = []
	for v: Vector2 in edge:
		shore.append(center + (v - center) * 1.07 + Vector2(0.0, 17.5))
	tile.draw_colored_polygon(shore, Color(beach_col, 0.72))

	# Layered cliff walls (deep rock -> cliff bluff -> bevelled turf overhang)
	for layer: Array in [[16.5, 0.96, rock_col], [10.0, 0.985, cliff_col], [3.8, 1.0, rim_col]]:
		var dy: float = float(layer[0])
		var sc: float = float(layer[1])
		var col: Color = layer[2] as Color
		var poly: PackedVector2Array = []
		for v: Vector2 in edge:
			poly.append(center + (v - center) * sc + Vector2(0.0, dy))
		tile.draw_colored_polygon(poly, col)

	tile.draw_polygon(edge, tones)
	tile.draw_polyline(edge + PackedVector2Array([edge[0]]), top_col.lightened(0.45), 1.6, true)

	# 2. Island-specific surface geography BEFORE roads (aqueduct canal / glider tracks / mine quarry floor)
	if id == 2:
		# Warm quarry excavation pit in the center of Twin-Fork Quarry Bay
		var pit: PackedVector2Array = []
		for j: int in range(24):
			var a: float = TAU * float(j) / 24.0
			pit.append(center + Vector2(cos(a) * 66.0, sin(a) * 36.0))
		tile.draw_colored_polygon(pit, Color("#d4ad7d" if not locked else "#6e5a46", 0.62))
	elif id == 4:
		# Gilded octagonal star inlay rim on Starfall Abyss crown
		var ring_pts: PackedVector2Array = []
		for j: int in range(9):
			var a: float = float(j) * PI * 0.25 + PI * 0.125
			ring_pts.append(center + Vector2(cos(a) * 78.0, sin(a) * 44.0))
		tile.draw_polyline(ring_pts, Color(CHART_GOLD, 0.42 if not locked else 0.20), 1.4, true)
	elif id == Stage.BUDGET:
		# Subtle gilded vault border framing the treasury plateau
		var vault_ring: PackedVector2Array = []
		for j: int in range(9):
			var a: float = float(j) * PI * 0.25 + PI * 0.125
			vault_ring.append(center + Vector2(cos(a) * 78.0, sin(a) * 44.0))
		tile.draw_polyline(vault_ring, Color(CHART_GOLD, 0.38 if not locked else 0.18), 1.4, true)
	if not chart.channel.is_empty():
		tile.draw_polyline(chart.channel, Color(INK, 0.55), 10.5, true)
		tile.draw_polyline(chart.channel, Color("#4ef2ee"), 6.6, true)
		tile.draw_polyline(chart.channel, Color("#ccffff", 0.72), 2.2, true)
	for rail: PackedVector2Array in chart.rails:
		tile.draw_polyline(rail, Color(INK, 0.70), 6.2, true)
		tile.draw_polyline(rail, Color("#5cf2ea"), 3.0, true)
	_draw_biome_props(tile, id, chart.props, locked)
	var road_fill: Color = pal["road"]
	for seg: PackedVector2Array in chart.roads:
		tile.draw_line(seg[0], seg[1], Color(INK, 0.78), 7.6, true)
		tile.draw_circle(seg[0], 3.8, Color(INK, 0.78), true, -1, true)
		tile.draw_circle(seg[1], 3.8, Color(INK, 0.78), true, -1, true)
	for seg: PackedVector2Array in chart.roads:
		tile.draw_line(seg[0], seg[1], road_fill, 4.6, true)
		tile.draw_circle(seg[0], 2.3, road_fill, true, -1, true)
		tile.draw_circle(seg[1], 2.3, road_fill, true, -1, true)
	# The Jade diagonal is now a physical staircase, not an optical gap.
	for seg: PackedVector2Array in chart.stairs:
		_draw_steps(tile, seg[0], seg[1], rim_col)
	_draw_sites(tile, chart, pal["gate"], locked)


func _coast_point(id: int, theta: float) -> Vector2:
	var radius := Vector2(108.0 if id == Stage.AMBER else 104.0, 61.0)
	return MAP_CENTER + Vector2.from_angle(theta) * radius * _island_coast_shape(id, theta)


func _island_coast_shape(id: int, theta: float) -> float:
	match id:
		1: return 1.0 + 0.036 * cos(8.0 * theta) + 0.028 * sin(4.0 * theta) # Soft scalloped octagonal shoal
		2: return 1.0 + 0.055 * cos(6.0 * theta + 0.5) - 0.042 * sin(3.0 * theta) # Carved twin-bay quarry cove
		3: return 1.0 + 0.048 * cos(4.0 * theta + 0.8) + 0.025 * cos(12.0 * theta) # Crisp alpine glacier bluff
		4: return 1.0 + 0.045 * cos(8.0 * theta + 0.4) # Royal faceted star-crown plateau
		5: return 1.0 + 0.054 * sin(5.0 * theta) + 0.032 * cos(8.0 * theta)
		6: return 1.0 + 0.045 * cos(6.0 * theta) - 0.035 * sin(3.0 * theta)
		7: return 1.0 + 0.050 * sin(8.0 * theta) + 0.030 * cos(12.0 * theta)
		8: return 1.0 + 0.065 * cos(8.0 * theta)
		Stage.HARBOR: return 1.0 - 0.065 * cos(4.0 * theta) + 0.019 * cos(8.0 * theta)
		Stage.BUDGET: return 1.0 + 0.036 * cos(8.0 * theta + 0.39) # Chamfered octagonal vault plateau
		Stage.ENDLESS: return 1.0 + 0.044 * cos(4.0 * theta + 0.45) - 0.028 * sin(8.0 * theta) # Tide-carved headland
		Stage.FOG_BAY: return 1.0 + 0.052 * cos(3.0 * theta + 0.7) - 0.036 * sin(6.0 * theta) # Sheltered turquoise crescent cove
		Stage.LIGHT_DOCK: return 1.0 - 0.052 * cos(4.0 * theta) + 0.022 * cos(8.0 * theta) # Crisp nautical dockyard quay
		101: return 1.0 + 0.032 * cos(8.0 * theta) # Chamfered coral octagon
		102: return 1.0 + 0.062 * sin(3.0 * theta + 0.6) + 0.032 * cos(7.0 * theta) # Asymmetric amber terrace bay
		_: return 1.0 + 0.040 * cos(4.0 * theta) + 0.026 * sin(8.0 * theta) # Jade stepped sanctum


func _land_palette(id: int, locked: bool) -> Dictionary:
	var p: Dictionary
	match id:
		Stage.BUDGET:
			p = {"top": Color("#5aaa93"), "rim": Color("#238171"), "cliff": Color("#c38840"), "rock": Color("#614830"), "beach": Color("#ecd886"), "road": Color("#fff2c7"), "gate": Color("#daaf49")}
		Stage.ENDLESS:
			p = {"top": Color("#557ca0"), "rim": Color("#2c6088"), "cliff": Color("#263977"), "rock": Color("#151554"), "beach": Color("#518abd"), "road": Color("#f2f9ff"), "gate": Color("#89e0f4")}
		Stage.FOG_BAY:
			p = {"top": Color("#64ccc2"), "rim": Color("#389a94"), "cliff": Color("#e0c99e"), "rock": Color("#4b7682"), "beach": Color("#f7edd4"), "road": Color("#fffbf0"), "gate": Color("#f2c55c")}
		Stage.LIGHT_DOCK:
			p = {"top": Color("#d4ebf8"), "rim": Color("#2a6aa3"), "cliff": Color("#1f4d80"), "rock": Color("#15335c"), "beach": Color("#f0dcb4"), "road": Color("#ffffff"), "gate": Color("#f57644")}
		1: # Morning Breeze Shoal
			p = {"top": Color("#4ea867"), "rim": Color("#387d50"), "cliff": Color("#c89e6b"), "rock": Color("#6e7e82"), "beach": Color("#ebd29c"), "road": Color("#fbf2dc"), "gate": Color("#f2e4cc")}
		2: # Twin-Fork Quarry Bay
			p = {"top": Color("#7aa15b"), "rim": Color("#5c7d44"), "cliff": Color("#be6e49"), "rock": Color("#63443e"), "beach": Color("#dfb078"), "road": Color("#efe1c6"), "gate": Color("#8b5a3c")}
		3: # Cloudcliff Crossing
			p = {"top": Color("#5aa58a"), "rim": Color("#3d7d6e"), "cliff": Color("#d4e1ea"), "rock": Color("#6b8399"), "beach": Color("#e4f2f8"), "road": Color("#f3f9fc"), "gate": Color("#d8ecf7")}
		4: # Starfall Abyss
			p = {"top": Color("#57467b"), "rim": Color("#3d2f5e"), "cliff": Color("#382b54"), "rock": Color("#211a36"), "beach": Color("#735a96"), "road": Color("#ded1ec"), "gate": Color("#e5be62")}
		5:
			p = {"top": Color("#47aa90"), "rim": Color("#1e7a69"), "cliff": Color("#9da469"), "rock": Color("#405a56"), "beach": Color("#a0ecd8"), "road": Color("#fff4ce"), "gate": Color("#e6cf79")}
		6:
			p = {"top": Color("#d67b56"), "rim": Color("#ad4836"), "cliff": Color("#be6042"), "rock": Color("#6d3937"), "beach": Color("#f8cc8b"), "road": Color("#fff1dc"), "gate": Color("#ffc089")}
		7:
			p = {"top": Color("#90c8ea"), "rim": Color("#519bcf"), "cliff": Color("#c6eefd"), "rock": Color("#365a9c"), "beach": Color("#deffff"), "road": Color("#ffffff"), "gate": Color("#89dbe4")}
		8:
			p = {"top": Color("#332d48"), "rim": Color("#eba442"), "cliff": Color("#47304b"), "rock": Color("#1f192d"), "beach": Color("#b5794f"), "road": Color("#ffdc88"), "gate": Color("#ffcd71")}
		Stage.HARBOR:
			p = {"top": Color("#7399c8"), "rim": Color("#c3effc"), "cliff": Color("#437fa6"), "rock": Color("#264b77"), "beach": Color("#a1e3e8"), "road": Color("#f4faff"), "gate": Color("#c2edff")}
		101: # Coral Echo Court
			p = {"top": Color("#e48f9c"), "rim": Color("#c46878"), "cliff": Color("#b4556a"), "rock": Color("#7d384a"), "beach": Color("#f5d9c3"), "road": Color("#fff5ea"), "gate": Color("#f6cfd6")}
		102: # Amber Floating Gallery
			p = {"top": Color("#dea055"), "rim": Color("#be7b38"), "cliff": Color("#b35f39"), "rock": Color("#783c2b"), "beach": Color("#f0cf92"), "road": Color("#fdf2db"), "gate": Color("#f2c87e")}
		_: # 103 Jade Penrose Sanctum
			p = {"top": Color("#5cb88a"), "rim": Color("#3c8c68"), "cliff": Color("#3d7d60"), "rock": Color("#265242"), "beach": Color("#bfe6cf"), "road": Color("#eefbf1"), "gate": Color("#a9ebd0")}
	if locked:
		for k: String in p.keys():
			p[k] = (p[k] as Color).darkened(0.42)
	return p


func _draw_mini_mill(tile: Control, p: Vector2, locked: bool) -> void:
	var stucco := Color("#ffe6b7").darkened(0.4 if locked else 0.0)
	var hub := p + Vector2(0, -17)
	tile.draw_colored_polygon([p + Vector2(-8, 0), p + Vector2(8, 0),
			hub + Vector2(5, 0), hub + Vector2(-5, 0)], stucco)
	tile.draw_rect(Rect2(p + Vector2(-2, -6), Vector2(4, 6)), Color("#964633"))
	tile.draw_colored_polygon([hub + Vector2(-8, 2), hub + Vector2(8, 2), hub + Vector2(0, -6)], Color("#b34232"))
	for j: int in range(4):
		var dir := Vector2.from_angle(_age * 1.45 + j * PI * 0.5)
		var end := hub + dir * 14.0
		tile.draw_line(hub, end, Color("#7f4031"), 2.1, true)
		tile.draw_colored_polygon([hub + dir * 4.5, end, end + dir.orthogonal() * 4.0], stucco)
	tile.draw_circle(hub, 2.3, CHART_GOLD if not locked else stucco, true, -1, true)


func _draw_crane(tile: Control, p: Vector2, side: int) -> void:
	var arm := p + Vector2(0, -22)
	var tip := arm + Vector2(17 * side, 0)
	var cable := tip + Vector2(0, 12 + 3 * sin(_age * 2.0 + side))
	tile.draw_rect(Rect2(p + Vector2(-8, -5), Vector2(16, 7)), Color("#274979"))
	tile.draw_line(p, arm, Color("#284f87"), 6.0, true)
	tile.draw_line(p, arm, Color("#f6fbff"), 3.0, true)
	tile.draw_line(p + Vector2(0, -7), tip, Color("#d6ebff"), 2.5, true)
	tile.draw_line(arm - Vector2(6 * side, 0), tip, Color("#ffcb62"), 4.5, true)
	tile.draw_line(tip, cable, INK, 1.7, true)
	tile.draw_rect(Rect2(cable - Vector2(4, 0), Vector2(9, 7)), Color("#ff8654"))
	tile.draw_line(cable, cable + Vector2(0, 7), Color("#ffe4b3"), 1.5, true)


func _draw_biome_props(tile: Control, id: int, props: PackedVector2Array, locked: bool) -> void:
	for k: int in range(props.size()):
		var p := props[k]
		if id == 1:
			# Lush puff-trees + tiny golden farm windmill on slot 0
			if k == 0:
				var f: Vector2 = p + Vector2(-4, 2)
				tile.draw_rect(Rect2(f - Vector2(7, 4), Vector2(14, 8)), Color("#8b5a34"))
				tile.draw_rect(Rect2(f - Vector2(5, 3), Vector2(10, 5)), Color("#f2c546"))
				tile.draw_line(f + Vector2(5, -2), f + Vector2(5, -13), Color("#633f24"), 2.0, true)
			else:
				_draw_mini_puff_tree(tile, p, Color("#3a9c5a"), Color("#70d47d"), locked)
		elif id == 2:
			# Quarry minecart on slot 2 & glowing amber ore crystals + mountain pines
			if k == 2:
				tile.draw_rect(Rect2(p - Vector2(6, 5), Vector2(12, 7)), Color("#613a26"))
				tile.draw_circle(p + Vector2(-3, -6), 3.0, Color("#ffb636"), true, -1, true)
				tile.draw_circle(p + Vector2(2, -6), 2.6, Color("#ff6a33"), true, -1, true)
			elif k % 2 == 0:
				_draw_mini_crystal(tile, p, Color("#ff9838"), Color("#ffe06e"), locked)
			else:
				_draw_mini_pine(tile, p, Color("#357a4c"), Color("#56a165"), locked)
		elif id == 3:
			# Snow-dusted alpine pines & glowing glacier crystals
			if k % 2 == 0:
				_draw_mini_pine(tile, p, Color("#2c7566"), Color("#eef9ff"), locked)
			else:
				_draw_mini_crystal(tile, p, Color("#49c9ff"), Color("#d6f9ff"), locked)
		elif id == 4:
			# Gilded obsidian star-obelisks & violet blossom trees
			if k % 2 == 0:
				var ob: Color = Color("#2e214a") if not locked else Color("#201830")
				tile.draw_colored_polygon([p + Vector2(-4, 2), p + Vector2(4, 2), p + Vector2(0, -13)], ob)
				tile.draw_circle(p + Vector2(0, -14), 2.5, Color("#e49cff") if not locked else LOCK_MIST, true, -1, true)
			else:
				_draw_mini_puff_tree(tile, p, Color("#6a3d94"), Color("#c27ef2"), locked)
		elif id == 5:
			var stem := Color("#39694f") if locked else Color("#317b4a")
			for j: int in range(3):
				var tip := p + Vector2((j - 1) * 5, -17 if j == 1 else -11)
				tile.draw_line(p, tip, stem, 2.4, true)
				tile.draw_line(tip, tip + Vector2(0, -4), Color("#927030") if locked else CHART_GOLD, 2.5, true)
		elif id == 6:
			if k != 0 and k != 3:
				_draw_mini_puff_tree(tile, p, Color("#4d8161"), Color("#8bcc67"), locked)
		elif id == 7:
			if k % 3 == 0:
				_draw_mini_crystal(tile, p, Color("#2794c2"), Color("#eaffff"), locked)
			else:
				_draw_mini_pine(tile, p, Color("#246080"), Color("#f6fbff"), locked)
		elif id == 8:
			var gold := Color("#b78c42") if locked else CHART_GOLD
			if k == 5:
				var moon := p - Vector2(0, 5)
				_shine(tile, moon, Vector2(29, 29), Color(gold, 0.60))
				tile.draw_circle(moon, 13.0, gold, true, -1, true)
				tile.draw_circle(moon - Vector2(1, 1), 11.0, Color("#231e34"), true, -1, true)
				Hud._star(tile, moon + Vector2(8, -9), 4.8, gold)
			else:
				tile.draw_rect(Rect2(p + Vector2(-4, -13), Vector2(8, 14)), Color("#231b35"))
				tile.draw_line(p + Vector2(-5, -11), p + Vector2(5, -11), gold, 2, true)
				tile.draw_colored_polygon([p + Vector2(-5, -13), p + Vector2(5, -13), p + Vector2(0, -18)], gold)
		elif id == Stage.HARBOR:
			if k != 0 and k != 3:
				tile.draw_rect(Rect2(p - Vector2(6, 6), Vector2(12, 8)), Color("#395a82"))
				tile.draw_rect(Rect2(p - Vector2(6, 8), Vector2(12, 6)), Color("#f99e66") if k % 2 else WHITE)
				tile.draw_line(p - Vector2(2, 8), p - Vector2(2, 2), Color("#5f7296"), 1.5, true)
		elif id == Stage.BUDGET:
			# Vault kiosks on open opposite flanks & minted gold coin post; animated gears live in _draw_motion
			if k == 2 or k == 6:
				_draw_mini_vault(tile, p, locked)
			elif k == 5:
				var coin_col: Color = CHART_GOLD.darkened(0.4) if locked else CHART_GOLD
				tile.draw_line(p, p + Vector2(0, -8), Color("#6e4c26"), 2.4, true)
				tile.draw_circle(p + Vector2(0, -11), 6.2, INK, true, -1, true)
				tile.draw_circle(p + Vector2(0, -11), 4.8, coin_col, true, -1, true)
				tile.draw_rect(Rect2(p + Vector2(-1.6, -12.6), Vector2(3.2, 3.2)), Color("#6e4c26"))
		elif id == Stage.ENDLESS:
			# Striped coastal lighthouses on open north/south flanks + compact blue tide beacons
			if k == 5 or k == 2:
				_draw_mini_lighthouse(tile, p, locked)
			elif k == 6 or k == 1:
				var lamp: Color = Color("#7ae8ff").darkened(0.4) if locked else Color("#8df0ff")
				tile.draw_circle(p + Vector2(0, 1), 4.0, Color(INK, 0.35), true, -1, true)
				tile.draw_line(p, p + Vector2(0, -9), Color("#263f6e"), 2.6, true)
				tile.draw_circle(p + Vector2(0, -11), 3.6, INK, true, -1, true)
				tile.draw_circle(p + Vector2(0, -11), 2.4, lamp, true, -1, true)
		elif id == Stage.FOG_BAY:
			# Sea-glass pale cyan & warm-gold mirror beacon towers + frosted sea-glass & shell clusters
			if k == 1 or k == 5:
				var sg: Color = Color("#6be6e0").darkened(0.4) if locked else Color("#7cf2ea")
				var gld: Color = CHART_GOLD.darkened(0.4) if locked else CHART_GOLD
				tile.draw_circle(p + Vector2(0, 1.5), 5.0, Color(INK, 0.30), true, -1, true)
				tile.draw_colored_polygon([p + Vector2(-5, 1), p + Vector2(5, 1), p + Vector2(3, -12), p + Vector2(-3, -12)], Color("#2c7c82"))
				tile.draw_line(p + Vector2(-4, -10), p + Vector2(4, -10), gld, 2.2, true)
				tile.draw_circle(p + Vector2(0, -15), 5.0, INK, true, -1, true)
				tile.draw_circle(p + Vector2(0, -15), 3.5, gld, true, -1, true)
				tile.draw_circle(p + Vector2(0, -15), 1.6, sg, true, -1, true)
			elif k == 2 or k == 4 or k == 6:
				_draw_mini_crystal(tile, p, Color("#49cfcc"), Color("#c9fff9"), locked)
				tile.draw_circle(p + Vector2(5, 0), 2.8, Color("#ffdcc8") if not locked else LOCK_MIST, true, -1, true)
		elif id == Stage.LIGHT_DOCK:
			# Blue-white boatyard sheds + moored warm tangerine-coral sailboats flanking outer water
			if k == 2 or k == 6:
				var w_col: Color = Color("#ffffff").darkened(0.4) if locked else Color("#f8fbff")
				var b_col: Color = Color("#2468a6").darkened(0.4) if locked else Color("#2874b8")
				var o_col: Color = Color("#f66e3a").darkened(0.4) if locked else Color("#ff743e")
				tile.draw_rect(Rect2(p + Vector2(-6.5, -7.5), Vector2(13, 8.5)), INK)
				tile.draw_rect(Rect2(p + Vector2(-5.5, -6.5), Vector2(11, 6.5)), w_col)
				tile.draw_colored_polygon([p + Vector2(-7.5, -6.5), p + Vector2(7.5, -6.5), p + Vector2(0, -13.5)], b_col)
				tile.draw_line(p + Vector2(-5, -3.5), p + Vector2(5, -3.5), o_col, 2.2, true)
			elif k == 0 or k == 3:
				# Moored miniature warm tangerine-coral sailboat sitting just outside quay edge!
				var bp: Vector2 = MAP_CENTER + (Vector2(-114.0, 12.0) if k == 0 else Vector2(114.0, 8.0))
				var s_dir: float = 1.0 if k == 0 else -1.0
				var sail_col: Color = Color("#ff6e3a").darkened(0.4) if locked else Color("#ff723e")
				_draw_ellipse_arc(tile, bp + Vector2(0, 3), Vector2(12, 5), Color(SEA_FOAM, 0.45), 1.2)
				tile.draw_colored_polygon([bp + Vector2(-8, -1), bp + Vector2(8, -1), bp + Vector2(5, 3), bp + Vector2(-5, 3)], Color("#235c96"))
				tile.draw_line(bp + Vector2(0, -1), bp + Vector2(0, -18), Color("#6a4326"), 2.0, true)
				tile.draw_colored_polygon([bp + Vector2(0, -17), bp + Vector2(0, -3), bp + Vector2(10.0 * s_dir, -3)], sail_col)
				tile.draw_colored_polygon([bp + Vector2(0, -14), bp + Vector2(0, -3), bp + Vector2(-6.5 * s_dir, -3)], Color("#fff2d4") if not locked else LOCK_MIST)
		elif id == 101:
			_draw_mini_puff_tree(tile, p, Color("#2e8a7d"), Color("#63d4bd"), locked)
		elif id == 102:
			if k % 2 == 0:
				_draw_mini_crystal(tile, p, Color("#ffb83d"), Color("#fff09c"), locked)
			else:
				_draw_mini_pine(tile, p, Color("#4c8248"), Color("#e8b058"), locked)
		else: # 103
			if k % 2 == 0:
				_draw_mini_pine(tile, p, Color("#1f6b50"), Color("#65d49d"), locked)
			else:
				_draw_mini_crystal(tile, p, Color("#40e8b8"), Color("#c8ffee"), locked)


func _draw_mini_vault(tile: Control, p: Vector2, locked: bool) -> void:
	var brass: Color = Color("#d7a348").darkened(0.4) if locked else Color("#ecc063")
	var dome: Color = Color("#2d8c78").darkened(0.4) if locked else Color("#3bb298")
	var wall: Color = Color("#f2e4c4").darkened(0.4) if locked else Color("#fff4db")
	tile.draw_circle(p + Vector2(0, 1.5), 6.2, Color(INK, 0.32), true, -1, true)
	tile.draw_rect(Rect2(p + Vector2(-7.0, -9.5), Vector2(14.0, 10.5)), INK)
	tile.draw_rect(Rect2(p + Vector2(-6.0, -8.5), Vector2(12.0, 8.5)), wall)
	tile.draw_colored_polygon([p + Vector2(-7.8, -8.5), p + Vector2(7.8, -8.5),
			p + Vector2(5.2, -14.2), p + Vector2(-5.2, -14.2)], dome)
	tile.draw_line(p + Vector2(-7.2, -8.5), p + Vector2(7.2, -8.5), brass, 1.8, true)
	tile.draw_circle(p + Vector2(0, -15.2), 2.0, brass, true, -1, true)
	# Vault door with tiny golden lock wheel
	tile.draw_rect(Rect2(p + Vector2(-3.2, -6.5), Vector2(6.4, 6.5)), Color("#2b4252"))
	tile.draw_circle(p + Vector2(0, -3.4), 2.1, brass, true, -1, true)
	tile.draw_circle(p + Vector2(0, -3.4), 0.9, Color("#2b4252"), true, -1, true)


func _draw_mini_gear(tile: Control, p: Vector2, radius: float, angle: float, locked: bool) -> void:
	var brass: Color = Color("#c8933c").darkened(0.4) if locked else Color("#f2c25b")
	var gleam: Color = Color("#ffe7a6").darkened(0.4) if locked else Color("#fff0bc")
	for t_idx: int in range(8):
		var a: float = angle + float(t_idx) * TAU / 8.0
		var dir: Vector2 = Vector2.from_angle(a)
		tile.draw_line(p + dir * (radius * 0.55), p + dir * (radius + 2.4), INK, 3.6, true)
		tile.draw_line(p + dir * (radius * 0.55), p + dir * (radius + 2.0), brass, 2.0, true)
	tile.draw_circle(p, radius + 0.6, INK, true, -1, true)
	tile.draw_circle(p, radius - 0.6, brass, true, -1, true)
	tile.draw_arc(p, radius - 1.6, -PI * 0.85, -PI * 0.15, 12, gleam, 1.2, true)
	tile.draw_circle(p, radius * 0.42, Color("#4a331d"), true, -1, true)
	tile.draw_circle(p, radius * 0.22, gleam, true, -1, true)


func _draw_mini_lighthouse(tile: Control, p: Vector2, locked: bool) -> void:
	var white_col: Color = Color("#eef8ff").darkened(0.4) if locked else Color("#f7fbff")
	var navy_col: Color = Color("#244374").darkened(0.35) if locked else Color("#244b84")
	var lamp_col: Color = CHART_GOLD.darkened(0.4) if locked else CHART_GOLD
	var lamp: Vector2 = p + Vector2(0, -19.0)
	tile.draw_circle(p + Vector2(0, 1.5), 6.0, Color(INK, 0.35), true, -1, true)
	tile.draw_colored_polygon([p + Vector2(-6.5, 1), p + Vector2(6.5, 1),
			lamp + Vector2(3.6, 2), lamp + Vector2(-3.6, 2)], INK)
	tile.draw_colored_polygon([p + Vector2(-5.4, 0.5), p + Vector2(5.4, 0.5),
			lamp + Vector2(2.8, 2.5), lamp + Vector2(-2.8, 2.5)], white_col)
	tile.draw_line(p + Vector2(-4.4, -5.5), p + Vector2(4.4, -5.5), navy_col, 3.2, true)
	tile.draw_line(p + Vector2(-3.4, -12.0), p + Vector2(3.4, -12.0), navy_col, 2.8, true)
	tile.draw_rect(Rect2(lamp + Vector2(-4.4, -3.5), Vector2(8.8, 6.2)), INK)
	tile.draw_circle(lamp + Vector2(0, -0.4), 2.7, lamp_col, true, -1, true)
	tile.draw_colored_polygon([lamp + Vector2(-5.6, -3.4), lamp + Vector2(5.6, -3.4), lamp + Vector2(0, -8.5)], navy_col)


func _draw_mini_puff_tree(tile: Control, p: Vector2, dark: Color, lit: Color, locked: bool) -> void:
	var c1: Color = dark.darkened(0.4) if locked else dark
	var c2: Color = lit.darkened(0.4) if locked else lit
	tile.draw_circle(p + Vector2(0, 1), 4.2, Color(INK, 0.30), true, -1, true)
	tile.draw_line(p, p + Vector2(0, -8), Color("#6e4635"), 2.4, true)
	tile.draw_circle(p + Vector2(0, -10), 5.6, c1, true, -1, true)
	tile.draw_circle(p + Vector2(-1.4, -11.5), 4.2, c2, true, -1, true)


func _draw_mini_pine(tile: Control, p: Vector2, base: Color, tip: Color, locked: bool) -> void:
	var c1: Color = base.darkened(0.4) if locked else base
	var c2: Color = tip.darkened(0.4) if locked else tip
	tile.draw_circle(p + Vector2(0, 1), 4.0, Color(INK, 0.28), true, -1, true)
	tile.draw_line(p, p + Vector2(0, -6), Color("#593a2b"), 2.2, true)
	tile.draw_colored_polygon([p + Vector2(-5.5, -5), p + Vector2(5.5, -5), p + Vector2(0, -14)], c1)
	tile.draw_colored_polygon([p + Vector2(-4.0, -10), p + Vector2(4.0, -10), p + Vector2(0, -17)], c2)


func _draw_mini_crystal(tile: Control, p: Vector2, base: Color, glow: Color, locked: bool) -> void:
	var c1: Color = base.darkened(0.45) if locked else base
	var c2: Color = glow.darkened(0.45) if locked else glow
	tile.draw_colored_polygon([p + Vector2(-4, 1), p + Vector2(4, 1), p + Vector2(-1, -11)], c1)
	tile.draw_colored_polygon([p + Vector2(0, 1), p + Vector2(5.5, 1), p + Vector2(3, -7)], c2)


func _draw_mini_gate(tile: Control, p: Vector2, stone: Color, locked: bool) -> void:
	var c: Color = stone.darkened(0.35) if locked else stone
	var veil: Color = Color("#9268d6", 0.55) if locked else Color("#d28aff")
	tile.draw_circle(p, 5.8, INK, true, -1, true)
	tile.draw_circle(p, 3.8, veil, true, -1, true)
	# Crisp miniature gateway arch framing the entrance
	tile.draw_line(p + Vector2(-5, 0), p + Vector2(-5, -10), INK, 3.2, true)
	tile.draw_line(p + Vector2(5, 0), p + Vector2(5, -10), INK, 3.2, true)
	tile.draw_line(p + Vector2(-6.5, -10), p + Vector2(6.5, -10), INK, 3.6, true)
	tile.draw_line(p + Vector2(-5, 0), p + Vector2(-5, -10), c, 1.8, true)
	tile.draw_line(p + Vector2(5, 0), p + Vector2(5, -10), c, 1.8, true)
	tile.draw_line(p + Vector2(-6, -10), p + Vector2(6, -10), CHART_GOLD if not locked else c, 2.0, true)


func _draw_mini_core(tile: Control, chart: Miniature, locked: bool) -> void:
	var p := chart.core
	# Some islands have a tower site just north of the core in this projection.
	# Keep the star close to its base there, leaving the entire site visible.
	var star := p - Vector2(0, 5)
	var radius := 7.5 if locked else 10.5
	for site: Vector2 in chart.pads:
		if site.distance_to(star) < radius + 3.5:
			star = p - Vector2(0, 1)
			radius = minf(8.5, radius)
			break
	var r_glow: float = 13.0 if not locked else 9.0
	_shine(tile, p - Vector2(0, 4), Vector2(r_glow * 1.4, r_glow * 1.4), Color("#63e6ff", 0.45 if not locked else 0.16))
	tile.draw_circle(p, 5.2, INK, true, -1, true)
	tile.draw_circle(p, 3.4, Color("#40d8ff") if not locked else LOCK_MIST, true, -1, true)
	Hud._star(tile, star, radius, CHART_GOLD if not locked else LOCK_MIST)
	Hud._star(tile, star, radius * 0.49, WHITE)


func _is_gap(a: Vector3, b: Vector3, gaps: Array) -> bool:
	for pair_var: Variant in gaps:
		var pair: Array = pair_var as Array
		if pair != null and pair.size() >= 2:
			var ga: Vector3 = pair[0] as Vector3
			var gb: Vector3 = pair[1] as Vector3
			if (a.distance_to(ga) < 0.08 and b.distance_to(gb) < 0.08) or (a.distance_to(gb) < 0.08 and b.distance_to(ga) < 0.08):
				return true
	return false
