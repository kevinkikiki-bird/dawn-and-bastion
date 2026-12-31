extends RefCounted
## Economy and equipment for the campaign. The free bridge practice field
## has its own fixed rules in DefenseTrial.
const STATS: Dictionary = {
	&"nautilus": {"hp": 146, "speed": 1.16, "reward": 5, "damage": 16, "armor": 0},
	&"slime": {"hp": 65, "speed": 1.25, "reward": 3, "damage": 10, "armor": 0},
	&"goblin": {"hp": 58, "speed": 1.92, "reward": 3, "damage": 10, "armor": 0},
	&"golem": {"hp": 230, "speed": 0.82, "reward": 7, "damage": 20, "armor": 7},
	&"bat": {"hp": 82, "speed": 1.46, "reward": 4, "damage": 12, "armor": 0, "air": true},
	&"boss": {"hp": 1050, "speed": 0.68, "reward": 18, "damage": 50, "armor": 8, "resist": 0.45},
	&"crab": {"hp": 172, "speed": 1.08, "reward": 6, "damage": 15, "armor": 12, "resist": 0.60},
	&"ray": {"hp": 148, "speed": 1.22, "reward": 6, "damage": 16, "armor": 0, "air": true},
}
const COSTS: Dictionary = {&"arrow": [45, 55, 85], &"farm": [35, 45, 70], &"mortar": [75, 75, 110], &"frost": [70, 65, 95]}
const FARM_DAWN: Array[int] = [12, 21, 32]
const FARM_GOLD: Array[int] = [4, 7, 11]
const FARM_PERIOD: Array[float] = [8.0, 7.0, 6.0]
const ARROW_DAMAGE: Array[int] = [25, 36, 44]
const ARROW_PERIOD: Array[float] = [0.55, 0.50, 0.48]
const SHELL_DAMAGE: Array[int] = [55, 84, 117]
const SHELL_PERIOD: Array[float] = [1.55, 1.45, 1.35]
const ICE_DAMAGE: Array[int] = [20, 28, 37]
const ICE_PERIOD: Array[float] = [0.82, 0.78, 0.74]
const ICE_SPEED: Array[float] = [0.64, 0.60, 0.56]
const ICE_TIME: Array[float] = [1.65, 1.85, 2.1]
const REQUIREMENTS: Dictionary = {
	&"magma": 2, &"frost": 3, &"thunder": 4, &"falcon": 3, &"anchor": 2,
	&"compass": 2, &"ember": 2, &"hourglass": 3, &"orchard": 2, &"pearl": 2, &"prism": 4,
}
const BOONS: Dictionary = {
	&"harvest": ["丰饶金穗", "灵田产金提高 25%", "立即获得 12 金币"],
	&"vault": ["星屿钱庄", "破晓利息 14%，上限 28 金", "立即获得 15 金币"],
	&"pierce": ["穿云破甲", "箭塔无视护甲", "攻速提高 15%，伤害提高 8%"],
	&"craft": ["巧匠神工", "升级费用降低 12%", "立即获得 12 金币"],
	&"magma": ["熔核爆裂", "重炮伤害提高 22%", "溅射范围扩大 18%"],
	&"frost": ["极寒脆化", "减速中的敌人多受 18% 伤害", "霜星塔额外连锁 1 个目标"],
	&"thunder": ["天罚回响", "星陨雷击冷却缩短 2 秒", "雷击伤害提高 35%"],
	&"shield": ["星辉壁垒", "星核耐久和上限各加 25", "破晓再恢复 5 耐久"],
	&"falcon": ["巡空猎羽", "箭塔和霜星塔优先对空", "飞行敌人多受 25% 伤害"],
	&"anchor": ["沉星船锚", "攻击身披护甲的敌人时", "伤害提高 25%"],
	&"compass": ["潮汐罗盘", "所有防御塔射程提高 10%", "箭矢飞行速度提高 25%"],
	&"ember": ["余烬灯笼", "炮击命中后灼烧 2 秒", "每秒追加 18% 伤害，不叠加"],
	&"hourglass": ["凝霜沙漏", "霜星塔减速延长 0.8 秒", "霜星塔攻速提高 15%"],
	&"orchard": ["丰收果篮", "灵田夜间每次额外产 3 金", "每块成熟灵田破晓修复 2 耐久"],
	&"pearl": ["归潮珍珠", "每夜首次漏怪抵消 12 点伤害", "立即修复 10 耐久"],
	&"prism": ["聚光棱镜", "敌人生命降至 35% 及以下时", "受到的伤害提高 35%"],
}


static func dawn(night: int) -> int:
	return 14 + mini(3 * night, 14)


static func lightning(night: int, echo: bool) -> int:
	return roundi((110 + mini(night - 1, 8) * 12) * (1.35 if echo else 1.0))
