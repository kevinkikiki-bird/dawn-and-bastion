export const GRID_SIZE = 11;

export const TILE = {
  WATER: 'water',
  GRASS: 'grass',
  ROAD: 'road',
  PAD: 'pad',
  SPAWN: 'spawn',
  CORE: 'core',
  AQUEDUCT: 'aqueduct'
};

export const TARGET_MODES = [
  { id: 'first', label: '优先最近终点' },
  { id: 'strong', label: '优先最高血量' },
  { id: 'air', label: '优先空中目标' }
];

export const BUILDINGS = {
  farm: {
    id: 'farm',
    name: '向阳灵田',
    shortName: '灵田',
    iconId: 'farm',
    category: 'economy',
    unlockStage: 1,
    cost: 35,
    desc: '破晓结算与夜晚周期产出金币。在活动秘境中接通「星辉光渠」可额外增产 +50%！',
    tiers: [
      { dawnGold: 32, nightGold: 8, nightInterval: 7.5, upgradeCost: 45 },
      { dawnGold: 56, nightGold: 14, nightInterval: 6.5, upgradeCost: 70 },
      { dawnGold: 90, nightGold: 22, nightInterval: 5.5, upgradeCost: null }
    ]
  },
  arrow: {
    id: 'arrow',
    name: '疾风箭塔',
    shortName: '箭塔',
    iconId: 'arrow',
    category: 'defense',
    unlockStage: 1,
    cost: 45,
    canTargetAir: true,
    desc: '高射速单体远程塔，兼顾地面与防空。3 级解锁双联齐射；活动高台层享射程与伤害加成。',
    tiers: [
      { damage: 25, range: 3.3, fireRate: 0.55, multishot: 1, projSpeed: 10.5, upgradeCost: 55 },
      { damage: 39, range: 3.7, fireRate: 0.46, multishot: 1, projSpeed: 11.5, upgradeCost: 85 },
      { damage: 50, range: 4.1, fireRate: 0.4, multishot: 2, projSpeed: 12.5, upgradeCost: null }
    ]
  },
  mortar: {
    id: 'mortar',
    name: '熔岩重炮',
    shortName: '重炮',
    iconId: 'mortar',
    category: 'defense',
    unlockStage: 2,
    cost: 75,
    canTargetAir: false,
    desc: '高抛物线范围轰炸重炮，清理成群魔物与重甲兵的利器（仅攻击地面）。',
    tiers: [
      { damage: 55, range: 3.8, fireRate: 1.55, splash: 1.35, onlyGround: true, upgradeCost: 75 },
      { damage: 88, range: 4.2, fireRate: 1.4, splash: 1.55, onlyGround: true, upgradeCost: 110 },
      { damage: 135, range: 4.6, fireRate: 1.25, splash: 1.8, onlyGround: true, upgradeCost: null }
    ]
  },
  frost: {
    id: 'frost',
    name: '霜星魔塔',
    shortName: '霜星塔',
    iconId: 'frost',
    category: 'defense',
    unlockStage: 3,
    cost: 70,
    canTargetAir: true,
    desc: '释放极寒光束同时减速地面与空中敌人，为箭塔与重炮争取双倍输出窗口。',
    tiers: [
      { damage: 20, range: 3.2, fireRate: 0.75, slowFactor: 0.52, slowDur: 2.4, chain: 1, upgradeCost: 65 },
      { damage: 32, range: 3.6, fireRate: 0.68, slowFactor: 0.42, slowDur: 2.8, chain: 2, upgradeCost: 95 },
      { damage: 46, range: 4.0, fireRate: 0.6, slowFactor: 0.34, slowDur: 3.4, chain: 3, upgradeCost: null }
    ]
  }
};

export const ULTIMATE_SKILL = {
  id: 'starfall',
  name: '星陨雷击',
  iconId: 'starfall',
  unlockStage: 4,
  desc: '主动神迹（空格键）：在鼠标指定区域降下高伤天雷并造成短暂麻痹。'
};

export const DAWN_BLESSINGS = [
  {
    id: 'golden_harvest',
    iconId: 'farm',
    name: '丰饶金穗',
    tag: '种田经济',
    minStage: 1,
    desc: '所有「向阳灵田」产金永久 +30%，且立即获得 +35 金币。'
  },
  {
    id: 'compound_vault',
    iconId: 'vault',
    name: '星屿钱庄',
    tag: '复利理财',
    minStage: 1,
    desc: '每次破晓结算时，未花完的金币产生 22% 利息（最高 +100 金），立即 +25 金。'
  },
  {
    id: 'piercing_bolts',
    iconId: 'arrow',
    name: '穿云破甲',
    tag: '箭塔强化',
    minStage: 1,
    desc: '「疾风箭塔」攻速 +25%，且箭矢无视护甲并造成 +15% 伤害。'
  },
  {
    id: 'architect_grace',
    iconId: 'wrench',
    name: '巧匠神工',
    tag: '建筑精工',
    minStage: 1,
    desc: '所有建筑升级费用永久降低 20%，且立即获得 +30 金币。'
  },
  {
    id: 'starlight_aegis',
    iconId: 'shield',
    name: '星辉壁垒',
    tag: '圣坛守护',
    minStage: 1,
    desc: '星核最大生命 +50 并立即回复 50 点生命；每次破晓自动回复 15 点星核生命。'
  },
  {
    id: 'magma_cataclysm',
    iconId: 'volcano',
    name: '熔核爆裂',
    tag: '重炮强化',
    minStage: 2,
    desc: '「熔岩重炮」爆炸伤害 +30%，溅射范围扩大 +25%。'
  },
  {
    id: 'brittle_frost',
    iconId: 'frost',
    name: '极寒脆化',
    tag: '元素联动',
    minStage: 3,
    desc: '被霜星魔塔减速的敌人受到伤害 +30%，且霜星塔额外 +1 连锁目标。'
  },
  {
    id: 'thunder_echo',
    iconId: 'starfall',
    name: '天罚回响',
    tag: '神迹强化',
    minStage: 4,
    desc: '「星陨雷击」冷却缩短 3 秒，伤害提升 +50%。'
  }
];

export const ENEMIES = {
  slime: {
    id: 'slime',
    name: '暗影史莱姆',
    hp: 65,
    speed: 1.25,
    reward: 8,
    coreDmg: 10,
    color: '#7c3aed',
    accent: '#c4b5fd',
    flying: false
  },
  goblin: {
    id: 'goblin',
    name: '哥布林劫掠者',
    hp: 58,
    speed: 1.92,
    reward: 9,
    coreDmg: 10,
    color: '#dc2626',
    accent: '#fca5a5',
    flying: false
  },
  golem: {
    id: 'golem',
    name: '玄岩巨像兵',
    hp: 230,
    speed: 0.82,
    armor: 5,
    reward: 20,
    coreDmg: 20,
    color: '#475569',
    accent: '#38bdf8',
    flying: false
  },
  bat: {
    id: 'bat',
    name: '幽冥飞蝠',
    hp: 82,
    speed: 1.46,
    reward: 12,
    coreDmg: 12,
    color: '#db2777',
    accent: '#f472b6',
    flying: true
  },
  boss: {
    id: 'boss',
    name: '深渊魔王·烬灭领主',
    hp: 1050,
    speed: 0.68,
    armor: 6,
    reward: 100,
    coreDmg: 50,
    color: '#991b1b',
    accent: '#fbbf24',
    flying: false,
    isBoss: true
  }
};

export function expandWaypoints(waypoints) {
  const cells = [];
  for (let i = 0; i < waypoints.length - 1; i++) {
    const a = waypoints[i];
    const b = waypoints[i + 1];
    // If non-orthogonal jump (e.g. Penrose optical leap across chasm!), push b directly
    if (a.gx !== b.gx && a.gy !== b.gy) {
      if (i === 0) cells.push({ gx: a.gx, gy: a.gy, gz: a.gz });
      cells.push({ gx: b.gx, gy: b.gy, gz: b.gz });
      continue;
    }
    const dx = Math.sign(b.gx - a.gx);
    const dy = Math.sign(b.gy - a.gy);
    let cx = a.gx;
    let cy = a.gy;
    if (i === 0) cells.push({ gx: cx, gy: cy, gz: a.gz });
    const steps = Math.max(Math.abs(b.gx - a.gx), Math.abs(b.gy - a.gy));
    let step = 0;
    while (cx !== b.gx || cy !== b.gy) {
      cx += dx;
      cy += dy;
      step++;
      const gz = (a.gz !== undefined && b.gz !== undefined && steps > 0)
        ? a.gz + (b.gz - a.gz) * (step / steps)
        : undefined;
      cells.push({ gx: cx, gy: cy, gz });
    }
  }
  return cells;
}

/* =========================================================
   MODE 1: NORMAL CAMPAIGN (常规战役 · 星屿远征 4 关)
   ========================================================= */
export const NORMAL_STAGES = [
  {
    id: 1,
    mode: 'normal',
    orderLabel: '第 1 关',
    name: '晨风浅滩',
    difficulty: '轻松上手',
    startGold: 135,
    coreHp: 100,
    corePos: { gx: 8, gy: 5 },
    unlockReward: {
      type: 'building',
      id: 'mortar',
      iconId: 'mortar',
      name: '熔岩重炮',
      desc: '高抛物线范围轰炸重炮，轻松清剿成群魔物！'
    },
    summary: '单路蜿蜒石道。掌握「向阳灵田」产金与「疾风箭塔」防守的基础节奏即可过关。',
    waterCut: [
      '0,0','0,1','1,0','0,2','2,0',
      '10,0','9,0','10,1','8,0','10,2',
      '0,10','0,9','1,10','0,8','2,10',
      '10,10','9,10','10,9','8,10','10,8'
    ],
    lanes: [
      [
        { gx: 1, gy: 5 },
        { gx: 3, gy: 5 },
        { gx: 3, gy: 2 },
        { gx: 6, gy: 2 },
        { gx: 6, gy: 8 },
        { gx: 8, gy: 8 },
        { gx: 8, gy: 5 }
      ]
    ],
    pads: [
      { gx: 2, gy: 3 },
      { gx: 2, gy: 7 },
      { gx: 4, gy: 4 },
      { gx: 5, gy: 1 },
      { gx: 4, gy: 6 },
      { gx: 5, gy: 8 },
      { gx: 7, gy: 4 },
      { gx: 7, gy: 6 },
      { gx: 9, gy: 7 }
    ],
    waves: [
      {
        title: '初夜微澜',
        hint: '建议先在后方造 1~2 块灵田，在弯道内侧造 1 座箭塔！',
        groups: [{ type: 'slime', count: 6, interval: 1.4, lane: 0 }]
      },
      {
        title: '林间躁动',
        hint: '史莱姆数量增加，利用破晓金币补充箭塔或升至 2 级！',
        groups: [
          { type: 'slime', count: 7, interval: 1.15, lane: 0 },
          { type: 'goblin', count: 4, interval: 1.1, lane: 0 }
        ]
      },
      {
        title: '浅滩首领潮',
        hint: '坚持住最后一夜！通关即可解锁强力范围武器「熔岩重炮」！',
        groups: [
          { type: 'goblin', count: 8, interval: 0.9, lane: 0 },
          { type: 'golem', count: 2, interval: 2.5, lane: 0 }
        ]
      }
    ]
  },

  {
    id: 2,
    mode: 'normal',
    orderLabel: '第 2 关',
    name: '双岔矿湾',
    difficulty: '群伤试炼',
    startGold: 165,
    coreHp: 120,
    corePos: { gx: 8, gy: 8 },
    unlockReward: {
      type: 'building',
      id: 'frost',
      iconId: 'frost',
      name: '霜星魔塔',
      desc: '释放极寒减速光束，控场防空全能辅助！'
    },
    summary: '西北双路魔物在岛心汇合！善用刚解锁的「熔岩重炮」轰炸汇合口怪群。',
    waterCut: [
      '0,0','1,0','0,1',
      '10,0','9,0','10,1','10,2',
      '0,10','0,9','1,10','2,10',
      '10,10'
    ],
    lanes: [
      [
        { gx: 1, gy: 3 },
        { gx: 4, gy: 3 },
        { gx: 4, gy: 5 },
        { gx: 7, gy: 5 },
        { gx: 7, gy: 8 },
        { gx: 8, gy: 8 }
      ],
      [
        { gx: 5, gy: 1 },
        { gx: 5, gy: 5 },
        { gx: 7, gy: 5 },
        { gx: 7, gy: 8 },
        { gx: 8, gy: 8 }
      ]
    ],
    pads: [
      { gx: 2, gy: 2 },
      { gx: 2, gy: 5 },
      { gx: 3, gy: 1 },
      { gx: 7, gy: 2 },
      { gx: 6, gy: 4 },
      { gx: 3, gy: 6 },
      { gx: 5, gy: 7 },
      { gx: 8, gy: 4 },
      { gx: 9, gy: 6 },
      { gx: 6, gy: 9 },
      { gx: 9, gy: 4 }
    ],
    waves: [
      {
        title: '双湾暗涌',
        hint: '两条路线在岛心 (5,5)-(7,5) 汇合，把熔岩重炮放在汇合点旁收益翻倍！',
        groups: [
          { type: 'slime', count: 5, interval: 1.2, lane: 0 },
          { type: 'slime', count: 5, interval: 1.2, lane: 1 }
        ]
      },
      {
        title: '哥布林突袭',
        hint: '成群高速哥布林冲锋，重炮群伤配合箭塔收割残血！',
        groups: [
          { type: 'goblin', count: 8, interval: 0.85, lane: 0 },
          { type: 'goblin', count: 7, interval: 0.9, lane: 1 }
        ]
      },
      {
        title: '重岩推进',
        hint: '玄岩巨像护甲较高，熔岩重炮的爆炸伤害能无视其护甲！',
        groups: [
          { type: 'slime', count: 8, interval: 0.9, lane: 0 },
          { type: 'golem', count: 3, interval: 2.2, lane: 1 }
        ]
      },
      {
        title: '矿湾总攻',
        hint: '守住第 4 夜即可通关，解锁控场神器「霜星魔塔」！',
        groups: [
          { type: 'goblin', count: 10, interval: 0.75, lane: 0 },
          { type: 'golem', count: 4, interval: 1.9, lane: 1 },
          { type: 'goblin', count: 6, interval: 0.8, lane: 1 }
        ]
      }
    ]
  },

  {
    id: 3,
    mode: 'normal',
    orderLabel: '第 3 关',
    name: '云崖飞渡',
    difficulty: '防空控场',
    startGold: 185,
    coreHp: 135,
    corePos: { gx: 5, gy: 5 },
    unlockReward: {
      type: 'skill',
      id: 'starfall',
      iconId: 'starfall',
      name: '神迹：星陨雷击',
      desc: '解锁空格键主动天雷神迹，指哪劈哪瞬间扭转战局！'
    },
    summary: '星核位于岛心，幽冥飞蝠将从空中越过弯道直扑圣坛！用新解锁的「霜星魔塔」减速并配合箭塔防空。',
    waterCut: [
      '0,0','1,0','0,1',
      '10,0','9,0','10,1',
      '0,10','0,9','1,10',
      '10,10','9,10','10,9'
    ],
    lanes: [
      [
        { gx: 0, gy: 5 },
        { gx: 2, gy: 5 },
        { gx: 2, gy: 2 },
        { gx: 8, gy: 2 },
        { gx: 8, gy: 5 },
        { gx: 5, gy: 5 }
      ],
      [
        { gx: 5, gy: 10 },
        { gx: 5, gy: 8 },
        { gx: 8, gy: 8 },
        { gx: 8, gy: 5 },
        { gx: 5, gy: 5 }
      ]
    ],
    pads: [
      { gx: 1, gy: 3 },
      { gx: 4, gy: 1 },
      { gx: 7, gy: 1 },
      { gx: 4, gy: 3 },
      { gx: 6, gy: 4 },
      { gx: 3, gy: 5 },
      { gx: 3, gy: 7 },
      { gx: 3, gy: 9 },
      { gx: 7, gy: 7 },
      { gx: 9, gy: 4 },
      { gx: 9, gy: 7 },
      { gx: 6, gy: 9 }
    ],
    waves: [
      {
        title: '环崖试探',
        hint: '利用外围弯道建农田和霜星塔，岛心附近留台座给防空箭塔！',
        groups: [
          { type: 'slime', count: 8, interval: 1.1, lane: 0 },
          { type: 'goblin', count: 5, interval: 1.0, lane: 1 }
        ]
      },
      {
        title: '夜蝠掠空',
        hint: '警告！幽冥飞蝠会直线飞向中央星核，可将星核旁箭塔切换为「优先空中目标」！',
        groups: [
          { type: 'bat', count: 6, interval: 1.3, lane: 0 },
          { type: 'goblin', count: 7, interval: 0.9, lane: 1 }
        ]
      },
      {
        title: '冰火协奏',
        hint: '霜星塔减速巨像兵后，熔岩重炮可打出成吨范围伤害！',
        groups: [
          { type: 'golem', count: 4, interval: 2.0, lane: 0 },
          { type: 'goblin', count: 9, interval: 0.8, lane: 1 }
        ]
      },
      {
        title: '立体攻势',
        hint: '空中飞蝠与地面重甲同时进攻，升级 2~3 级霜星塔可同时连锁减速多个目标！',
        groups: [
          { type: 'bat', count: 8, interval: 1.05, lane: 0 },
          { type: 'bat', count: 5, interval: 1.2, lane: 1 },
          { type: 'golem', count: 4, interval: 1.8, lane: 0 }
        ]
      },
      {
        title: '云崖破晓战',
        hint: '守住本波即可解锁终极主动神迹「星陨雷击」！',
        groups: [
          { type: 'goblin', count: 12, interval: 0.7, lane: 0 },
          { type: 'bat', count: 9, interval: 0.95, lane: 1 },
          { type: 'golem', count: 5, interval: 1.7, lane: 1 }
        ]
      }
    ]
  },

  {
    id: 4,
    mode: 'normal',
    orderLabel: '第 4 关',
    name: '终焉星渊',
    difficulty: '终极决战',
    startGold: 220,
    coreHp: 160,
    corePos: { gx: 5, gy: 5 },
    unlockReward: null,
    summary: '三路深渊裂隙包围皇冠主岛！动用全部解锁武器与「星陨雷击」，击败深渊魔王·烬灭领主！',
    waterCut: [
      '0,0','1,0','0,1',
      '10,0','9,0','10,1',
      '0,10','0,9','1,10',
      '10,10','9,10','10,9'
    ],
    lanes: [
      [
        { gx: 0, gy: 5 },
        { gx: 2, gy: 5 },
        { gx: 2, gy: 2 },
        { gx: 5, gy: 2 },
        { gx: 5, gy: 5 }
      ],
      [
        { gx: 10, gy: 5 },
        { gx: 8, gy: 5 },
        { gx: 8, gy: 2 },
        { gx: 5, gy: 2 },
        { gx: 5, gy: 5 }
      ],
      [
        { gx: 5, gy: 10 },
        { gx: 5, gy: 8 },
        { gx: 2, gy: 8 },
        { gx: 2, gy: 5 },
        { gx: 5, gy: 5 }
      ]
    ],
    pads: [
      { gx: 1, gy: 3 },
      { gx: 3, gy: 1 },
      { gx: 7, gy: 1 },
      { gx: 9, gy: 3 },
      { gx: 4, gy: 4 },
      { gx: 6, gy: 4 },
      { gx: 4, gy: 6 },
      { gx: 6, gy: 6 },
      { gx: 7, gy: 8 },
      { gx: 9, gy: 7 },
      { gx: 3, gy: 7 },
      { gx: 1, gy: 7 },
      { gx: 3, gy: 9 },
      { gx: 7, gy: 3 }
    ],
    waves: [
      {
        title: '三路合围',
        hint: '前期抢建 3~4 块灵田滚起经济，善用已解锁的「星陨雷击 [空格]」清掉漏网之鱼！',
        groups: [
          { type: 'slime', count: 6, interval: 1.1, lane: 0 },
          { type: 'slime', count: 6, interval: 1.1, lane: 1 }
        ]
      },
      {
        title: '掠夺狂潮',
        hint: '南岸第三条路线开启！在 (4,4) 与 (6,4) 核心台座布置霜星塔与重炮。',
        groups: [
          { type: 'goblin', count: 8, interval: 0.85, lane: 0 },
          { type: 'goblin', count: 8, interval: 0.85, lane: 1 },
          { type: 'slime', count: 7, interval: 1.0, lane: 2 }
        ]
      },
      {
        title: '黑翼遮天',
        hint: '三路飞蝠齐袭！确保星核四周至少有 2~3 座升级后的疾风箭塔。',
        groups: [
          { type: 'bat', count: 6, interval: 1.1, lane: 0 },
          { type: 'bat', count: 6, interval: 1.1, lane: 1 },
          { type: 'golem', count: 3, interval: 2.0, lane: 2 }
        ]
      },
      {
        title: '魔王先锋',
        hint: '第一尊深渊魔王从南路逼近！集中火力并用星陨雷击打断其推进！',
        groups: [
          { type: 'golem', count: 4, interval: 1.8, lane: 0 },
          { type: 'goblin', count: 10, interval: 0.7, lane: 1 },
          { type: 'boss', count: 1, interval: 3.0, lane: 2 }
        ]
      },
      {
        title: '深渊风暴',
        hint: '决战前夕，将关键台座全部升至 3 级满星！',
        groups: [
          { type: 'bat', count: 10, interval: 0.85, lane: 0 },
          { type: 'golem', count: 5, interval: 1.5, lane: 1 },
          { type: 'goblin', count: 14, interval: 0.6, lane: 2 }
        ]
      },
      {
        title: '终焉黎明 · 双王降临',
        hint: '最终决战！两尊强化深渊魔王率全军压境，击败他们夺取星屿最高王冠！',
        hpScale: 1.2,
        groups: [
          { type: 'goblin', count: 12, interval: 0.6, lane: 0 },
          { type: 'bat', count: 10, interval: 0.85, lane: 1 },
          { type: 'boss', count: 1, interval: 2.0, lane: 0 },
          { type: 'boss', count: 1, interval: 4.5, lane: 1 }
        ]
      }
    ]
  }
];

/* =========================================================
   MODE 2: MONUMENT VALLEY SPECIAL EVENT STAGES
   (特别活动 · 纪念碑幻境秘境 3 关 — 全武器默认开放！)
   ========================================================= */
export const EVENT_STAGES = [
  {
    id: 101,
    mode: 'monument',
    orderLabel: '幻境秘境 I',
    name: '珊瑚回响庭',
    mechanicBadge: '十字曲柄旋转桥 × 星辉光渠',
    mechanicIcon: 'crank',
    difficulty: '空间博弈',
    fullArmory: true,
    startGold: 160,
    coreHp: 115,
    corePos: { gx: 8, gy: 5, gz: 0.8 },
    theme: {
      skyTopDay: [74, 194, 182],
      skyBotDay: [25, 96, 122],
      skyTopNight: [20, 34, 68],
      skyBotNight: [9, 17, 38],
      wallTop: '#f4a4b4',
      wallLeft: '#d97289',
      wallRight: '#a84860',
      pillarLeft: '#c75f77',
      pillarRight: '#8f394f',
      roadTopA: '#fff8ef',
      roadTopB: '#f5eadb',
      roadLeft: '#d4b8a0',
      roadRight: '#b09178',
      mistColor: 'rgba(178, 245, 234, 0.25)'
    },
    summary: '点击庭院中央「十字曲柄转轮 [R]」旋转珊瑚石桥：朝北迫使魔物绕行二层高台长廊；朝东接通星辉光渠，令水渠旁灵田产金 +50%、炮塔攻速 +25%！',
    waterCut: [
      '0,0','0,1','1,0','0,2','2,0',
      '10,0','9,0','10,1','8,0','10,2',
      '0,10','0,9','1,10','0,8','2,10',
      '10,10','9,10','10,9','8,10','10,8'
    ],
    elevations: [
      { gx: 4, gy: 3, gz: 1.05 },
      { gx: 5, gy: 3, gz: 1.05 },
      { gx: 7, gy: 4, gz: 0.92 },
      { gx: 8, gy: 5, gz: 0.8 }
    ],
    aqueducts: [
      { gx: 4, gy: 6 },
      { gx: 5, gy: 6 },
      { gx: 5, gy: 7 },
      { gx: 6, gy: 7 },
      { gx: 7, gy: 7 }
    ],
    pivot: {
      isIllusion: false,
      crankPos: { gx: 3, gy: 6, gz: 0.86 },
      bridgePos: { gx: 4, gy: 5, gz: 0.46 },
      state: 0,
      labels: ['迂回高台长廊', '星渠共鸣 (+50%产金 / +25%攻速)']
    },
    lanesByState: {
      0: [
        [
          { gx: 1, gy: 5 },
          { gx: 3, gy: 5 },
          { gx: 3, gy: 2 },
          { gx: 6, gy: 2 },
          { gx: 6, gy: 5 },
          { gx: 8, gy: 5 }
        ]
      ],
      1: [
        [
          { gx: 1, gy: 5 },
          { gx: 8, gy: 5 }
        ]
      ]
    },
    pads: [
      { gx: 2, gy: 4 },
      { gx: 4, gy: 3, highGround: true },
      { gx: 5, gy: 1 },
      { gx: 7, gy: 3 },
      { gx: 7, gy: 4, highGround: true },
      { gx: 4, gy: 7, aqueductBuff: true },
      { gx: 6, gy: 8, aqueductBuff: true },
      { gx: 8, gy: 7, aqueductBuff: true },
      { gx: 2, gy: 7 }
    ],
    waves: [
      {
        title: '星渠潮汐',
        hint: '点击地图上的金色十字曲柄（或按 R 键）切换「星渠共鸣」，让南侧水渠旁的灵田产金暴涨 +50%！',
        groups: [{ type: 'slime', count: 8, interval: 1.25, lane: 0 }]
      },
      {
        title: '珊瑚迷廊',
        hint: '高台台座 (4,3) 与 (7,4) 拥有 +20% 射程与 +15% 伤害加成！怪多时转回「迂回长廊」延长火力覆盖！',
        groups: [
          { type: 'goblin', count: 10, interval: 0.85, lane: 0 },
          { type: 'golem', count: 2, interval: 2.3, lane: 0 }
        ]
      },
      {
        title: '晨庭幻影',
        hint: '飞蝠与重甲混编来袭，灵活切换曲柄在发育与迂回防守之间找到最佳平衡！',
        groups: [
          { type: 'bat', count: 7, interval: 1.05, lane: 0 },
          { type: 'golem', count: 4, interval: 1.9, lane: 0 },
          { type: 'goblin', count: 9, interval: 0.75, lane: 0 }
        ]
      },
      {
        title: '珊瑚圣殿守卫战',
        hint: '深渊魔王亲临珊瑚庭院！切换至迂回长廊并结合星陨雷击 [Space] 将其击溃！',
        groups: [
          { type: 'goblin', count: 12, interval: 0.68, lane: 0 },
          { type: 'boss', count: 1, interval: 3.0, lane: 0 }
        ]
      }
    ]
  },

  {
    id: 102,
    mode: 'monument',
    orderLabel: '幻境秘境 II',
    name: '琥珀浮空廊',
    mechanicBadge: '跨谷滑移升降浮台',
    mechanicIcon: 'glider',
    difficulty: '移动堡垒',
    fullArmory: true,
    startGold: 185,
    coreHp: 125,
    corePos: { gx: 8, gy: 8, gz: 0.84 },
    theme: {
      skyTopDay: [132, 98, 146],
      skyBotDay: [46, 62, 104],
      skyTopNight: [22, 18, 46],
      skyBotNight: [10, 12, 28],
      wallTop: '#f6bd60',
      wallLeft: '#e07a5f',
      wallRight: '#9e4733',
      pillarLeft: '#c86248',
      pillarRight: '#7d3322',
      roadTopA: '#fdf2dc',
      roadTopB: '#f3e1c0',
      roadLeft: '#c9a27e',
      roadRight: '#9c7858',
      mistColor: 'rgba(246, 189, 96, 0.22)'
    },
    summary: '把核心重炮或霜星塔建在青金色「琥珀滑移浮台」上！点击滑轨另一端锚点或按 [M] 键，可在战斗中连塔带台跨谷滑移升上二层高台，一塔兼顾两条战线！',
    waterCut: [
      '0,0','1,0','0,1',
      '10,0','9,0','10,1','10,2',
      '0,10','0,9','1,10','2,10',
      '10,10'
    ],
    elevations: [
      { gx: 5, gy: 4, gz: 1.1 },
      { gx: 6, gy: 4, gz: 1.1 },
      { gx: 8, gy: 6, gz: 1.06 },
      { gx: 8, gy: 8, gz: 0.84 }
    ],
    gliders: [
      {
        id: 'g1',
        posA: { gx: 3, gy: 4, gz: 0.56, highGround: false, label: '西谷低台' },
        posB: { gx: 6, gy: 4, gz: 1.1, highGround: true, label: '中央二层高台 (+20%射程)' },
        atB: false
      },
      {
        id: 'g2',
        posA: { gx: 5, gy: 7, gz: 0.56, highGround: false, label: '南路隘口' },
        posB: { gx: 8, gy: 6, gz: 1.06, highGround: true, label: '圣坛高台 (+20%射程)' },
        atB: false
      }
    ],
    lanes: [
      [
        { gx: 1, gy: 3 },
        { gx: 4, gy: 3 },
        { gx: 4, gy: 6 },
        { gx: 7, gy: 6 },
        { gx: 7, gy: 8 },
        { gx: 8, gy: 8 }
      ],
      [
        { gx: 6, gy: 1 },
        { gx: 6, gy: 3 },
        { gx: 8, gy: 3 },
        { gx: 8, gy: 8 }
      ]
    ],
    pads: [
      { gx: 2, gy: 2 },
      { gx: 2, gy: 5 },
      { gx: 5, gy: 1 },
      { gx: 9, gy: 2 },
      { gx: 9, gy: 5 },
      { gx: 3, gy: 7 },
      { gx: 6, gy: 9 },
      { gx: 5, gy: 4, highGround: true }
    ],
    waves: [
      {
        title: '西谷试锋',
        hint: '本波只走西路！把重炮或霜星塔建在发光的「滑移浮台 (3,4)」上，下波即可滑移至东路高台！',
        groups: [{ type: 'slime', count: 10, interval: 1.05, lane: 0 }]
      },
      {
        title: '东廊奇袭',
        hint: '敌人改走东北高廊！点击轨道锚点 (6,4) 或按 [M] 键，让整座炮塔横移升上二层高台迎敌！',
        groups: [{ type: 'goblin', count: 13, interval: 0.8, lane: 1 }]
      },
      {
        title: '双线调兵',
        hint: '西路巨像与东路飞蝠交错进攻，随时滑动两座浮台实现极限火力调度！',
        groups: [
          { type: 'golem', count: 4, interval: 2.0, lane: 0 },
          { type: 'bat', count: 8, interval: 1.05, lane: 1 }
        ]
      },
      {
        title: '琥珀魔王战',
        hint: '魔王从西谷登陆！先在西谷低台集中轰炸，再随魔王推进将浮台滑至圣坛高台完成绝杀！',
        groups: [
          { type: 'goblin', count: 12, interval: 0.7, lane: 1 },
          { type: 'golem', count: 3, interval: 1.8, lane: 0 },
          { type: 'boss', count: 1, interval: 3.2, lane: 0 }
        ]
      }
    ]
  },

  {
    id: 103,
    mode: 'monument',
    orderLabel: '幻境秘境 III',
    name: '翡翠彭罗斯殿',
    mechanicBadge: '彭罗斯视错觉天桥 × 升降浮台',
    mechanicIcon: 'illusion',
    difficulty: '视错觉终章',
    fullArmory: true,
    startGold: 210,
    coreHp: 145,
    corePos: { gx: 5, gy: 5, gz: 0.88 },
    theme: {
      skyTopDay: [82, 168, 214],
      skyBotDay: [24, 66, 92],
      skyTopNight: [14, 28, 50],
      skyBotNight: [7, 14, 28],
      wallTop: '#95d5b2',
      wallLeft: '#52b788',
      wallRight: '#2d6a4f',
      pillarLeft: '#40916c',
      pillarRight: '#1b4332',
      roadTopA: '#f1faee',
      roadTopB: '#e2f2e8',
      roadLeft: '#9bbfb0',
      roadRight: '#719687',
      mistColor: 'rgba(149, 213, 178, 0.25)'
    },
    summary: '致敬《纪念碑谷》经典彭罗斯三角！转动棱镜曲柄 [R] 对齐视错觉接缝，底层断崖与三层悬空天桥在视角上无缝拼接，魔物将跨层踏上高空连廊绕圈，同时激活高台炮塔「幻境折射弹射」！',
    waterCut: [
      '0,0','1,0','0,1',
      '10,0','9,0','10,1',
      '0,10','0,9','1,10',
      '10,10','9,10','10,9'
    ],
    elevations: [
      { gx: 3, gy: 2, gz: 1.34 },
      { gx: 4, gy: 2, gz: 1.34 },
      { gx: 5, gy: 2, gz: 1.34 },
      { gx: 6, gy: 2, gz: 1.34 },
      { gx: 7, gy: 2, gz: 1.34 },
      { gx: 8, gy: 2, gz: 1.34 },
      { gx: 8, gy: 3, gz: 1.06 },
      { gx: 8, gy: 4, gz: 0.76 },
      { gx: 4, gy: 3, gz: 1.28 },
      { gx: 6, gy: 3, gz: 1.28 },
      { gx: 5, gy: 5, gz: 0.88 }
    ],
    pivot: {
      isIllusion: true,
      crankPos: { gx: 1, gy: 3, gz: 0.96 },
      bridgePos: { gx: 2, gy: 3, gz: 0.9 },
      seamFrom: { gx: 2, gy: 4, gz: 0.43 },
      seamTo: { gx: 3, gy: 2, gz: 1.34 },
      state: 1,
      labels: ['断崖断开（走底层近路）', '彭罗斯天桥对齐 (+高台折射弹射)']
    },
    gliders: [
      {
        id: 'g_jade',
        posA: { gx: 3, gy: 7, gz: 0.56, highGround: false, label: '南庭底层台座' },
        posB: { gx: 6, gy: 3, gz: 1.28, highGround: true, label: '三层天桥高台 (+折射弹射)' },
        atB: true
      }
    ],
    lanesByState: {
      0: [
        [
          { gx: 0, gy: 5, gz: 0.43 },
          { gx: 2, gy: 5, gz: 0.43 },
          { gx: 2, gy: 8, gz: 0.43 },
          { gx: 5, gy: 8, gz: 0.43 },
          { gx: 5, gy: 5, gz: 0.88 }
        ],
        [
          { gx: 5, gy: 10, gz: 0.43 },
          { gx: 5, gy: 5, gz: 0.88 }
        ]
      ],
      1: [
        [
          { gx: 0, gy: 5, gz: 0.43 },
          { gx: 2, gy: 5, gz: 0.43 },
          { gx: 2, gy: 4, gz: 0.43 },
          { gx: 3, gy: 2, gz: 1.34 },
          { gx: 8, gy: 2, gz: 1.34 },
          { gx: 8, gy: 5, gz: 0.5 },
          { gx: 5, gy: 5, gz: 0.88 }
        ],
        [
          { gx: 5, gy: 10, gz: 0.43 },
          { gx: 5, gy: 8, gz: 0.43 },
          { gx: 8, gy: 8, gz: 0.43 },
          { gx: 8, gy: 5, gz: 0.5 },
          { gx: 5, gy: 5, gz: 0.88 }
        ]
      ]
    },
    pads: [
      { gx: 4, gy: 3, highGround: true },
      { gx: 5, gy: 1, highGround: true },
      { gx: 9, gy: 3 },
      { gx: 3, gy: 5 },
      { gx: 7, gy: 6 },
      { gx: 3, gy: 9 },
      { gx: 7, gy: 9 },
      { gx: 1, gy: 7 },
      { gx: 9, gy: 7 }
    ],
    waves: [
      {
        title: '视错觉登阶',
        hint: '观察左上方闪耀的洋红金色接缝！西路魔物将直接跨层踏上三层悬空天桥，高台箭塔每次射击都会折射额外弹片！',
        groups: [
          { type: 'slime', count: 8, interval: 1.05, lane: 0 },
          { type: 'goblin', count: 6, interval: 1.0, lane: 1 }
        ]
      },
      {
        title: '天廊飞翼',
        hint: '飞蝠群逼近！可按 [M] 将三层高台滑移浮台随时调回南庭底层，或留在天桥倾泻折射弹幕！',
        groups: [
          { type: 'bat', count: 8, interval: 1.1, lane: 0 },
          { type: 'goblin', count: 10, interval: 0.8, lane: 1 }
        ]
      },
      {
        title: '翡翠重岩',
        hint: '黑曜巨像踏上三层天桥！霜星塔减速配合重炮与高台折射可轻松融化重甲。',
        groups: [
          { type: 'golem', count: 5, interval: 1.85, lane: 0 },
          { type: 'bat', count: 7, interval: 1.05, lane: 1 }
        ]
      },
      {
        title: '幻境分流术',
        hint: '当一波怪太密集时，在一半怪物踏上天桥后转动曲柄 [R] 断开接缝，可把怪群一分为二逐个击破！',
        groups: [
          { type: 'goblin', count: 14, interval: 0.65, lane: 0 },
          { type: 'golem', count: 4, interval: 1.7, lane: 1 }
        ]
      },
      {
        title: '彭罗斯双王终章',
        hint: '双魔王踏入翡翠天殿！善用视错觉分流、滑移浮台与星陨雷击赢取幻境满星徽章！',
        hpScale: 1.18,
        groups: [
          { type: 'bat', count: 10, interval: 0.85, lane: 1 },
          { type: 'goblin', count: 10, interval: 0.65, lane: 0 },
          { type: 'boss', count: 1, interval: 2.0, lane: 0 },
          { type: 'boss', count: 1, interval: 4.5, lane: 1 }
        ]
      }
    ]
  }
];

export const ALL_STAGES = [...NORMAL_STAGES, ...EVENT_STAGES];
