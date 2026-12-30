extends RefCounted
## One tide has four approach patterns and a boss. Each cycle rotates the
## entrances. Counts are bounded so late runs get harder without filling the
## scene with hundreds of enemies or keeping the entire history of the run.
const BOUNTY: int = 90
const NAMES: Array[String] = ["双湾急流", "赤钳突围", "长空回旋", "暗礁围攻", "深海王潮"]
const TIDE_STRENGTH: Array[float] = [
	1.15, 1.21, 1.30, 1.40, 1.74,
	2.45, 3.20, 4.17, 5.14, 5.70,
	7.42, 8.90, 9.64, 10.90, 12.02,
	14.15, 16.20, 17.50, 19.30, 21.80,
]


static func wave(night: int) -> Array:
	var cycle: int = (night - 1) / NAMES.size()
	var extra := mini(cycle, 4)
	var a := cycle % 4
	var b := (a + 1) % 4
	var c := (a + 2) % 4
	var d := (a + 3) % 4
	match (night - 1) % NAMES.size():
		0:
			return [[&"goblin", 10 + extra, 0.64, a], [&"crab", 6 + extra, 1.12, b],
					[&"ray", 4 + extra, 1.36, d], [&"slime", 10 + extra, 0.52, c]]
		1:
			if cycle == 0:
				return [[&"crab", 4, 1.52, a], [&"goblin", 8, 0.78, d], [&"slime", 4, 1.04, b]]
			return [[&"crab", 5 + extra, 1.31, c], [&"goblin", 10 + extra, 0.65, d],
					[&"golem", 5 + extra, 1.31, b], [&"crab", 5 + extra, 1.12, a]]
		2:
			if cycle == 0:
				return [[&"bat", 6, 1.04, a], [&"ray", 3, 1.52, b], [&"goblin", 8, 0.79, d]]
			return [[&"bat", 7 + extra, 0.94, a], [&"ray", 4 + extra, 1.3, b],
					[&"goblin", 9 + extra, 0.64, d], [&"ray", 5 + extra, 1.16, c]]
		3:
			return [[&"golem", 5 + extra, 1.46, a], [&"crab", 6 + extra, 1.12, b],
					[&"bat", 8 + extra, 0.88, c], [&"goblin", 12 + extra, 0.57, d]]
		_:
			return [[&"boss", mini(cycle + 1, 3), 3.75, d], [&"ray", 5 + extra, 1.19, c],
					[&"golem", 5 + extra, 1.32, b], [&"crab", 6 + extra, 1.10, a],
					[&"goblin", 10 + extra, 0.59, c]]


static func pressure(night: int) -> float:
	if night <= TIDE_STRENGTH.size():
		return TIDE_STRENGTH[night - 1]
	var extra := night - TIDE_STRENGTH.size()
	return TIDE_STRENGTH[-1] + 2.6 * extra + 0.10 * extra * extra
