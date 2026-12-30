extends RefCounted
## Sites are terrain fixtures, never path nodes. Coordinates use the same X/Z
## grid as the enemy's logical feet, independent of the camera and cosmetic rig.

const POSITIONS: Array[Vector3] = [
	Vector3(-3.35, 0.0, -1.85),
	Vector3(1.30, 2.0, 0.62),
	Vector3(1.40, 2.0, -2.60),
	Vector3(-3.70, 0.10, 2.75),
	Vector3(4.40, 2.0, -0.30),
]
const NAMES: Array[String] = ["西侧岔口", "东桥哨台", "北桥哨台", "石阶弯道", "星核侧翼"]
const ROADS: Array[String] = ["东桥捷径", "北桥长廊", "南侧石阶", "南侧石阶"]
const RADIUS: float = 3.3


static func floor_point(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


static func in_range(site: int, feet: Vector3) -> bool:
	return floor_point(POSITIONS[site]).distance_squared_to(floor_point(feet)) <= RADIUS * RADIUS


## Fractional entry and exit times on one section, clipped to the tower circle.
static func _interval(site: int, a: Vector3, b: Vector3) -> Vector2:
	var delta: Vector2 = floor_point(b) - floor_point(a)
	var offset: Vector2 = floor_point(POSITIONS[site]) - floor_point(a)
	var length_sq: float = delta.length_squared()
	if is_zero_approx(length_sq):
		return Vector2(0, 1) if in_range(site, a) else Vector2.ZERO
	var center: float = offset.dot(delta) / length_sq
	var perpendicular_sq: float = (offset - delta * center).length_squared()
	var span_sq: float = RADIUS * RADIUS - perpendicular_sq
	if span_sq <= 0.0:
		return Vector2.ZERO
	var half_span: float = sqrt(span_sq / length_sq)
	return Vector2(clampf(center - half_span, 0, 1), clampf(center + half_span, 0, 1))


## Share of total travel time within range. Merge overlaps before weighting
## by actual walk cost so overlapping towers never count the same road twice.
static func coverage(sites: Array[int], sections: Array[Dictionary]) -> float:
	var inside: float = 0.0
	var total: float = 0.0
	for section: Dictionary in sections:
		var cost: float = section.cost
		total += cost
		var spans: Array[Vector2] = []
		for site: int in sites:
			var span: Vector2 = _interval(site, section.a, section.b)
			if span.y > span.x:
				spans.append(span)
		spans.sort()
		var end: float = 0.0
		for span: Vector2 in spans:
			inside += cost * maxf(0, span.y - maxf(end, span.x))
			end = maxf(end, span.y)
	return inside / total if total > 0.0 else 0.0
