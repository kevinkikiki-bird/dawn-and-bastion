import {
  GRID_SIZE,
  TILE,
  BUILDINGS,
  ULTIMATE_SKILL,
  DAWN_BLESSINGS,
  ENEMIES,
  NORMAL_STAGES,
  EVENT_STAGES,
  ALL_STAGES,
  expandWaypoints
} from './config.js';

let NEXT_ENTITY_ID = 1;
const SAVE_KEY = 'iso_island_campaign_save_v3';

export class IslandGame {
  constructor(sound, onUiSync) {
    this.sound = sound;
    this.onUiSync = onUiSync || (() => {});
    this.cam = { x: 0, y: -8, zoom: 1.04 };
    this.progress = this.loadProgress();
    this.lobbyTab = 'normal'; // 'normal' | 'monument'
    this.stageId = 1;
    this.inCampaignMenu = true;
    this.loadStage(1, true);
  }

  loadProgress() {
    const fallback = {
      unlockedStage: 1,
      starsByStage: {},
      unlockAllOverride: false
    };
    try {
      if (typeof localStorage !== 'undefined') {
        const raw = localStorage.getItem(SAVE_KEY);
        if (raw) {
          const parsed = JSON.parse(raw);
          return {
            unlockedStage: Math.max(1, Math.min(NORMAL_STAGES.length, parsed.unlockedStage || 1)),
            starsByStage: { ...(parsed.starsByStage || {}) },
            unlockAllOverride: !!parsed.unlockAllOverride
          };
        }
      }
    } catch (_) {}
    return fallback;
  }

  saveProgress() {
    try {
      if (typeof localStorage !== 'undefined') {
        localStorage.setItem(SAVE_KEY, JSON.stringify(this.progress));
      }
    } catch (_) {}
  }

  setLobbyTab(tab) {
    this.lobbyTab = tab;
    const previewId = tab === 'monument' ? EVENT_STAGES[0].id : NORMAL_STAGES[0].id;
    this.loadStage(previewId, true);
  }

  toggleUnlockAllStages() {
    this.progress.unlockAllOverride = !this.progress.unlockAllOverride;
    this.saveProgress();
    this.onUiSync();
  }

  resetCampaignProgress() {
    this.progress = {
      unlockedStage: 1,
      starsByStage: {},
      unlockAllOverride: false
    };
    this.saveProgress();
    this.loadStage(this.lobbyTab === 'monument' ? EVENT_STAGES[0].id : 1, true);
  }

  isStageSelectable(stage) {
    if (stage.mode === 'monument') return true; // Event stages open immediately as Special Activity!
    return this.progress.unlockAllOverride || stage.id <= this.progress.unlockedStage;
  }

  getEffectiveArmoryTier() {
    if (this.stage.fullArmory) return 4;
    return Math.max(this.stageId, this.progress.unlockedStage);
  }

  isBuildingUnlocked(type) {
    const def = BUILDINGS[type];
    if (!def) return false;
    return def.unlockStage <= this.getEffectiveArmoryTier();
  }

  isStarfallUnlocked() {
    return ULTIMATE_SKILL.unlockStage <= this.getEffectiveArmoryTier();
  }

  getUnlockedBuildingIds() {
    return Object.keys(BUILDINGS).filter((k) => this.isBuildingUnlocked(k));
  }

  getNextLockedBuildingTeaser() {
    if (this.stage.fullArmory) return null;
    for (const key of Object.keys(BUILDINGS)) {
      if (!this.isBuildingUnlocked(key)) return BUILDINGS[key];
    }
    if (!this.isStarfallUnlocked()) return ULTIMATE_SKILL;
    return null;
  }

  getCampaignSummary(mode = 'normal') {
    const list = mode === 'monument' ? EVENT_STAGES : NORMAL_STAGES;
    let totalStars = 0;
    let clearedStages = 0;
    for (const s of list) {
      const st = this.progress.starsByStage[s.id] || 0;
      totalStars += st;
      if (st > 0) clearedStages++;
    }
    return {
      totalStars,
      maxStars: list.length * 3,
      clearedStages,
      totalStages: list.length
    };
  }

  openCampaignMenu() {
    this.inCampaignMenu = true;
    this.lobbyTab = this.stage.mode === 'monument' ? 'monument' : 'normal';
    this.onUiSync();
  }

  loadStage(stageId, stayInMenu = false) {
    const stage = ALL_STAGES.find((s) => s.id === stageId) || NORMAL_STAGES[0];
    this.stage = stage;
    this.stageId = stage.id;
    this.inCampaignMenu = stayInMenu;

    this.time = 0;
    this.speedMultiplier = 1;
    this.phase = 'day';
    this.nightBlend = 0;

    this.waveIndex = 0;
    this.waveTotalEnemies = 0;
    this.endlessMode = false;

    this.gold = stage.startGold;
    this.totalGoldEarned = stage.startGold;
    this.totalKills = 0;

    this.coreMaxHp = stage.coreHp;
    this.coreHp = stage.coreHp;
    this.corePos = stage.corePos;

    this.earnedStarsThisRun = 0;
    this.newlyUnlockedReward = null;

    this.blessings = new Set();
    this.pendingBlessingChoices = [];

    this.selectedTool = 'farm';
    this.selectedTile = null;
    this.hoverTile = null;

    this.starfallCooldown = 0;
    this.starfallArmed = false;

    this.shakeTimer = 0;
    this.shakeOffset = { x: 0, y: 0 };

    this.enemies = [];
    this.projectiles = [];
    this.beams = [];
    this.particles = [];
    this.floatingTexts = [];
    this.spawnQueue = [];

    this.bannerMessage = null;

    // Monument Spatial Mechanisms State
    this.pivot = stage.pivot
      ? {
          ...stage.pivot,
          targetAngle: stage.pivot.state * (Math.PI * 0.5),
          visAngle: stage.pivot.state * (Math.PI * 0.5)
        }
      : null;

    this.gliders = (stage.gliders || []).map((g) => {
      const cur = g.atB ? g.posB : g.posA;
      return {
        ...g,
        building: null,
        visGx: cur.gx,
        visGy: cur.gy,
        visGz: cur.gz
      };
    });

    this.initStageGrid(stage);
    this.onUiSync();
  }

  getActiveLanes() {
    if (this.stage.lanesByState) {
      const st = this.pivot ? this.pivot.state : 0;
      return this.stage.lanesByState[st] || this.stage.lanesByState[0];
    }
    return this.stage.lanes;
  }

  isAqueductActive() {
    return !!(this.stage.aqueducts?.length && this.pivot && !this.pivot.isIllusion && this.pivot.state === 1);
  }

  isPenroseRefractionActive() {
    return !!(this.pivot && this.pivot.isIllusion && this.pivot.state === 1);
  }

  initStageGrid(stage) {
    this.grid = [];
    const waterSet = new Set(stage.waterCut || []);

    for (let gy = 0; gy < GRID_SIZE; gy++) {
      const row = [];
      for (let gx = 0; gx < GRID_SIZE; gx++) {
        const key = `${gx},${gy}`;
        const isWater = waterSet.has(key);
        row.push({
          gx,
          gy,
          type: isWater ? TILE.WATER : TILE.GRASS,
          height: isWater ? 0 : 0.54,
          building: null,
          highGround: false,
          aqueductBuff: false,
          gliderId: null
        });
      }
      this.grid.push(row);
    }

    // Carve all possible road variants so road stone stays visible in all mechanism states
    const allLaneSets = stage.lanesByState
      ? Object.values(stage.lanesByState).flat()
      : stage.lanes;

    for (const wps of allLaneSets) {
      const cells = expandWaypoints(wps);
      for (let i = 0; i < cells.length; i++) {
        const { gx, gy, gz } = cells[i];
        const t = this.grid[gy][gx];
        t.type = i === 0 ? TILE.SPAWN : TILE.ROAD;
        t.height = gz !== undefined ? gz : 0.43;
      }
    }

    // Apply custom Monument Valley elevations
    if (stage.elevations) {
      for (const el of stage.elevations) {
        const t = this.grid[el.gy]?.[el.gx];
        if (t && t.type !== TILE.WATER) {
          t.height = el.gz;
        }
      }
    }

    // Carve Starlight Aqueduct channels
    if (stage.aqueducts) {
      for (const aq of stage.aqueducts) {
        const t = this.grid[aq.gy]?.[aq.gx];
        if (t) {
          t.type = TILE.AQUEDUCT;
          t.height = 0.5;
        }
      }
    }

    // Place Static Strategic Build Pads
    for (const pad of stage.pads) {
      const t = this.grid[pad.gy]?.[pad.gx];
      if (t && t.type !== TILE.WATER) {
        t.type = TILE.PAD;
        if (!stage.elevations?.some((e) => e.gx === pad.gx && e.gy === pad.gy)) {
          t.height = 0.55;
        }
        t.highGround = !!pad.highGround || t.height >= 0.9;
        t.aqueductBuff = !!pad.aqueductBuff;
      }
    }

    // Sync Glider Platform logical pad tiles
    this.syncGliderTiles();

    // Place Crystal Core
    const coreTile = this.grid[stage.corePos.gy][stage.corePos.gx];
    coreTile.type = TILE.CORE;
    coreTile.height = stage.corePos.gz || 0.74;

    this.expandedLanes = this.getActiveLanes().map((wps) => expandWaypoints(wps));
  }

  syncGliderTiles() {
    for (const gl of this.gliders) {
      const activePos = gl.atB ? gl.posB : gl.posA;
      const idlePos = gl.atB ? gl.posA : gl.posB;

      const idleTile = this.grid[idlePos.gy][idlePos.gx];
      idleTile.type = TILE.GRASS;
      idleTile.height = idlePos.gz - 0.1;
      idleTile.building = null;
      idleTile.gliderId = null;
      idleTile.highGround = false;

      const activeTile = this.grid[activePos.gy][activePos.gx];
      activeTile.type = TILE.PAD;
      activeTile.height = activePos.gz;
      activeTile.building = gl.building;
      activeTile.gliderId = gl.id;
      activeTile.highGround = !!activePos.highGround;
    }
  }

  canRerouteEnemyAtFork(e, nextWps) {
    if (!nextWps || nextWps.length < 2 || e.wpIdx !== 1) return false;
    const startWp = nextWps[0];
    const firstFork = nextWps[1];
    const segDx = firstFork.gx - startWp.gx;
    const segDy = firstFork.gy - startWp.gy;
    const segLenSq = segDx * segDx + segDy * segDy;
    if (segLenSq <= 0) return false;
    const proj = ((e.gx - startWp.gx) * segDx + (e.gy - startWp.gy) * segDy) / segLenSq;
    return proj < 0.98;
  }

  findSeamWaypointIndex(waypoints, seamFrom, seamTo) {
    if (!waypoints || waypoints.length < 2 || !seamFrom || !seamTo) return -1;
    for (let i = 0; i < waypoints.length - 1; i++) {
      if (
        waypoints[i].gx === seamFrom.gx &&
        waypoints[i].gy === seamFrom.gy &&
        waypoints[i + 1].gx === seamTo.gx &&
        waypoints[i + 1].gy === seamTo.gy
      ) {
        return i;
      }
    }
    return -1;
  }

  isPivotSeamOccupied() {
    if (!this.pivot) return false;

    if (this.pivot.isIllusion && this.pivot.seamFrom && this.pivot.seamTo) {
      if (this.pivot.state !== 1) return false;
      const sf = this.pivot.seamFrom;
      const st = this.pivot.seamTo;
      const altLanes = this.stage.lanesByState?.[0] || [];
      for (const e of this.enemies) {
        if (e.flying || e.dead) continue;
        const seamIdx = this.findSeamWaypointIndex(e.waypoints, sf, st);
        if (seamIdx < 0) continue;
        // Once past seamTo (wpIdx > seamIdx + 1), the enemy has already exited the illusion seam.
        if (e.wpIdx > seamIdx + 1) continue;
        // Still safely upstream of the fork and eligible for forward-only reroute without backtracking.
        if (this.canRerouteEnemyAtFork(e, altLanes[e.laneIndex])) continue;
        // Committed past the fork toward the seam, approaching the cliff lip, or actively crossing it.
        return true;
      }
      return false;
    }

    const bp = this.pivot.bridgePos;
    if (!bp) return false;
    const altState = this.pivot.state === 0 ? 1 : 0;
    const altLane = this.stage.lanesByState?.[altState]?.[0];

    for (const e of this.enemies) {
      if (e.flying || e.dead) continue;
      if (this.pivot.state === 1 && altLane && altLane.length >= 3) {
        const forkWp = altLane[1];
        const rejoinWp = altLane[altLane.length - 2];
        const vx = rejoinWp.gx - forkWp.gx;
        const vy = rejoinWp.gy - forkWp.gy;
        const lenSq = vx * vx + vy * vy;
        if (lenSq > 0) {
          const t = ((e.gx - forkWp.gx) * vx + (e.gy - forkWp.gy) * vy) / lenSq;
          const perp = Math.abs((e.gx - forkWp.gx) * vy - (e.gy - forkWp.gy) * vx) / Math.sqrt(lenSq);
          if (perp <= 0.45 && t >= -0.05 && t <= 1.0) {
            return true;
          }
        }
      } else if (Math.hypot(e.gx - bp.gx, e.gy - bp.gy) <= 0.85) {
        return true;
      }
    }
    return false;
  }

  /**
   * Rotates the Monument Crank Pivot Bridge (or Penrose Optical-Illusion Prism)!
   * Option A (Monument Valley lock): defers rotation while any ground enemy is actively crossing the bridge/seam.
   */
  togglePivot() {
    if (!this.pivot || this.phase === 'gameover' || this.phase === 'victory') return false;

    if (this.isPivotSeamOccupied()) {
      this.sound.playError();
      const lockAnchor = this.pivot.seamFrom || this.pivot.bridgePos || this.pivot.crankPos;
      this.spawnBurst(lockAnchor.gx, lockAnchor.gy, (lockAnchor.gz || 0.5) + 0.25, '#fb7185', 8);
      this.showBanner('桥面/接缝有魔物通行，离开后即可旋转');
      this.onUiSync();
      return false;
    }

    this.pivot.state = this.pivot.state === 0 ? 1 : 0;
    this.pivot.targetAngle += Math.PI * 0.5;
    this.expandedLanes = this.getActiveLanes().map((wps) => expandWaypoints(wps));

    // Forward-only reroute: only enemies still upstream of the first fork adopt the new route without backtracking!
    const newLanes = this.getActiveLanes();
    for (const e of this.enemies) {
      if (e.flying || e.dead) continue;
      const nextWps = newLanes[e.laneIndex];
      if (this.canRerouteEnemyAtFork(e, nextWps)) {
        e.waypoints = nextWps;
        e.wpIdx = 1;
      }
    }

    this.sound.playMechanism();
    const cp = this.pivot.crankPos;
    this.spawnBurst(cp.gx, cp.gy, cp.gz + 0.3, this.pivot.isIllusion ? '#f0abfc' : '#fde047', 14);
    this.showBanner(`机关切换：${this.pivot.labels[this.pivot.state]}`);
    this.onUiSync();
    return true;
  }

  /**
   * Slides & elevates a Monument Glider Platform (+ any tower built on it!) across the chasm!
   */
  toggleGlider(gliderId = null) {
    if (!this.gliders.length || this.phase === 'gameover' || this.phase === 'victory') return false;

    let targetGl = null;
    if (gliderId) {
      targetGl = this.gliders.find((g) => g.id === gliderId);
    } else if (this.selectedTile) {
      const st = this.grid[this.selectedTile.gy]?.[this.selectedTile.gx];
      if (st?.gliderId) targetGl = this.gliders.find((g) => g.id === st.gliderId);
    }
    if (!targetGl) {
      this._gliderCycle = ((this._gliderCycle || 0) + 1) % this.gliders.length;
      targetGl = this.gliders[this._gliderCycle];
    }

    targetGl.atB = !targetGl.atB;
    this.syncGliderTiles();

    const dest = targetGl.atB ? targetGl.posB : targetGl.posA;
    if (this.selectedTile) {
      this.selectedTile = { gx: dest.gx, gy: dest.gy };
    }

    this.sound.playMechanism();
    this.spawnBurst(dest.gx, dest.gy, dest.gz + 0.2, '#38bdf8', 12);
    this.showBanner(`浮台移至：${dest.label}`);
    this.onUiSync();
    return true;
  }

  /**
   * Checks if clicking (gx, gy) hits an interactive Monument Crank or Glider Destination Anchor!
   */
  tryInteractMechanismAt(gx, gy) {
    if (this.pivot) {
      const cp = this.pivot.crankPos;
      const bp = this.pivot.bridgePos;
      if ((cp.gx === gx && cp.gy === gy) || (bp.gx === gx && bp.gy === gy)) {
        return this.togglePivot();
      }
    }
    for (const gl of this.gliders) {
      const dest = gl.atB ? gl.posA : gl.posB;
      if (dest.gx === gx && dest.gy === gy) {
        return this.toggleGlider(gl.id);
      }
    }
    return false;
  }

  hasBlessing(id) {
    return this.blessings.has(id);
  }

  getStarfallMaxCd() {
    return this.hasBlessing('thunder_echo') ? 6.0 : 9.0;
  }

  getUpgradeCost(type, level) {
    const raw = BUILDINGS[type]?.tiers[level - 1]?.upgradeCost;
    if (!raw) return null;
    return this.hasBlessing('architect_grace') ? Math.round(raw * 0.8) : raw;
  }

  getFarmDawnYield(level = 1, tile = null) {
    const tier = BUILDINGS.farm.tiers[level - 1];
    let mult = this.hasBlessing('golden_harvest') ? 1.3 : 1.0;
    if (tile?.aqueductBuff && this.isAqueductActive()) {
      mult *= 1.5;
    }
    return Math.round(tier.dawnGold * mult);
  }

  getEffectiveTowerRange(tile) {
    const b = tile?.building;
    if (!b || b.type === 'farm') return 0;
    const base = BUILDINGS[b.type].tiers[b.level - 1].range || 0;
    return tile.highGround ? +(base * 1.2).toFixed(2) : base;
  }

  getCurrentWaveConfig() {
    const waves = this.stage.waves;
    if (this.waveIndex < waves.length) {
      return {
        wave: this.waveIndex + 1,
        ...waves[this.waveIndex]
      };
    }
    const extra = this.waveIndex - waves.length + 1;
    const hpScale = 1.3 + extra * 0.3;
    const laneCount = this.getActiveLanes().length;
    return {
      wave: this.waveIndex + 1,
      title: `无尽永夜 · 第 ${this.waveIndex + 1} 波`,
      hint: '无尽深渊魔潮持续增强！',
      hpScale,
      groups: [
        { type: 'goblin', count: 12 + extra * 3, interval: 0.55, lane: 0 },
        { type: 'bat', count: 8 + extra * 2, interval: 0.8, lane: 1 % laneCount },
        { type: 'golem', count: 5 + extra * 2, interval: 1.3, lane: 2 % laneCount },
        { type: 'boss', count: 1 + Math.floor(extra / 2), interval: 3.5, lane: 0 }
      ]
    };
  }

  getActiveBoss() {
    for (const e of this.enemies) {
      if (!e.dead && e.isBoss) return e;
    }
    return null;
  }

  getExpectedDawnSummary() {
    let goldIncome = 0;
    let farmCount = 0;
    for (let gy = 0; gy < GRID_SIZE; gy++) {
      for (let gx = 0; gx < GRID_SIZE; gx++) {
        const tile = this.grid[gy][gx];
        const b = tile.building;
        if (b?.type === 'farm') {
          farmCount++;
          goldIncome += this.getFarmDawnYield(b.level, tile);
        }
      }
    }
    const interest = this.hasBlessing('compound_vault')
      ? Math.min(100, Math.round(this.gold * 0.22))
      : 0;
    const coreHeal = this.hasBlessing('starlight_aegis') ? 15 : 0;
    const waveBonus = 22 + (this.waveIndex + 1) * 8;
    return { goldIncome, interest, waveBonus, coreHeal, farmCount };
  }

  placeBuildingOnPad(type, gx, gy) {
    if (!type || !this.isBuildingUnlocked(type)) return false;
    if (this.phase === 'gameover' || this.phase === 'victory') return false;

    const tile = this.grid[gy]?.[gx];
    if (!tile || tile.type !== TILE.PAD || tile.building) return false;

    const def = BUILDINGS[type];
    if (this.gold < def.cost) {
      this.sound.playError();
      this.addFloatingText(gx, gy, tile.height + 0.8, `需 ${def.cost} 金币`, '#fca5a5', 12);
      return false;
    }

    this.gold -= def.cost;
    const newB = {
      id: NEXT_ENTITY_ID++,
      type,
      level: 1,
      totalSpent: def.cost,
      targetMode: 'first',
      cooldown: 0,
      nightTimer: (def.tiers[0].nightInterval || 7) * 0.75,
      angle: 0,
      recoil: 0
    };
    tile.building = newB;
    if (tile.gliderId) {
      const gl = this.gliders.find((g) => g.id === tile.gliderId);
      if (gl) gl.building = newB;
    }

    this.sound.playBuild();
    this.spawnBurst(gx, gy, tile.height + 0.25, '#fde047', 10);
    this.onUiSync();
    return true;
  }

  cycleSelectedTowerTargetMode() {
    if (!this.selectedTile) return;
    const tile = this.grid[this.selectedTile.gy]?.[this.selectedTile.gx];
    const b = tile?.building;
    if (!b) return;
    const def = BUILDINGS[b.type];
    if (def.category !== 'defense') return;

    const modes = def.canTargetAir ? ['first', 'strong', 'air'] : ['first', 'strong'];
    const idx = modes.indexOf(b.targetMode || 'first');
    b.targetMode = modes[(idx + 1) % modes.length];
    this.sound.playBuild();
    this.onUiSync();
  }

  upgradeSelectedBuilding() {
    if (!this.selectedTile) return false;
    const tile = this.grid[this.selectedTile.gy]?.[this.selectedTile.gx];
    const b = tile?.building;
    if (!b) return false;

    const upgradeCost = this.getUpgradeCost(b.type, b.level);
    if (!upgradeCost) return false;

    if (this.gold < upgradeCost) {
      this.sound.playError();
      this.addFloatingText(tile.gx, tile.gy, tile.height + 0.85, '金币不足', '#fca5a5', 12);
      return false;
    }

    this.gold -= upgradeCost;
    b.totalSpent += upgradeCost;
    b.level += 1;

    this.sound.playUpgrade();
    this.spawnBurst(tile.gx, tile.gy, tile.height + 0.45, '#38bdf8', 14);
    this.addFloatingText(tile.gx, tile.gy, tile.height + 0.9, `Lv.${b.level}`, '#fef08a', 13);
    this.onUiSync();
    return true;
  }

  sellSelectedBuilding() {
    if (!this.selectedTile) return false;
    const tile = this.grid[this.selectedTile.gy]?.[this.selectedTile.gx];
    const b = tile?.building;
    if (!b) return false;

    const refund = Math.round(b.totalSpent * 0.75);
    this.gold += refund;
    tile.building = null;
    if (tile.gliderId) {
      const gl = this.gliders.find((g) => g.id === tile.gliderId);
      if (gl) gl.building = null;
    }
    this.selectedTile = null;

    this.sound.playCoin();
    this.spawnBurst(tile.gx, tile.gy, tile.height + 0.2, '#cbd5e1', 8);
    this.addFloatingText(tile.gx, tile.gy, tile.height + 0.75, `+${refund}`, '#4ade80', 13);
    this.onUiSync();
    return true;
  }

  rollDawnBlessings() {
    const armoryTier = this.getEffectiveArmoryTier();
    const available = DAWN_BLESSINGS.filter(
      (b) => !this.blessings.has(b.id) && (b.minStage || 1) <= armoryTier
    );
    if (!available.length) return;
    const pool = [...available];
    for (let i = pool.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [pool[i], pool[j]] = [pool[j], pool[i]];
    }
    this.pendingBlessingChoices = pool.slice(0, Math.min(3, pool.length));
  }

  chooseBlessing(id) {
    const found = this.pendingBlessingChoices.find((b) => b.id === id);
    if (!found) return false;

    this.blessings.add(id);
    this.pendingBlessingChoices = [];

    if (id === 'golden_harvest') {
      this.gold += 35;
      this.totalGoldEarned += 35;
    } else if (id === 'compound_vault') {
      this.gold += 25;
      this.totalGoldEarned += 25;
    } else if (id === 'architect_grace') {
      this.gold += 30;
      this.totalGoldEarned += 30;
    } else if (id === 'starlight_aegis') {
      this.coreMaxHp += 50;
      this.coreHp = Math.min(this.coreMaxHp, this.coreHp + 50);
    }

    this.sound.playBlessing();
    this.spawnBurst(this.corePos.gx, this.corePos.gy, 1.05, '#fde047', 18);
    this.showBanner(`获得赐福：${found.name}`);
    this.onUiSync();
    return true;
  }

  startNightWave() {
    if (this.phase !== 'day' || this.inCampaignMenu) return;
    if (this.pendingBlessingChoices.length > 0) return;

    this.phase = 'night';
    this.selectedTile = null;
    this.sound.playNightStart();

    const cfg = this.getCurrentWaveConfig();
    const hpScale = cfg.hpScale || 1.0;
    const activeLanes = this.getActiveLanes();

    this.spawnQueue = [];
    let cursorTime = 0.5;

    for (const grp of cfg.groups) {
      let t = cursorTime;
      const laneIdx = Math.min(activeLanes.length - 1, grp.lane || 0);
      for (let i = 0; i < grp.count; i++) {
        this.spawnQueue.push({
          delay: t,
          type: grp.type,
          laneIndex: laneIdx,
          hpScale
        });
        t += grp.interval;
      }
      cursorTime += Math.min(2.2, grp.count * grp.interval * 0.35);
    }
    this.spawnQueue.sort((a, b) => a.delay - b.delay);

    this.waveTotalEnemies = this.spawnQueue.length;
    this.showBanner(`第 ${cfg.wave} 夜 · ${cfg.title}`);
    this.onUiSync();
  }

  triggerStarfall(gx, gy) {
    if (!this.isStarfallUnlocked()) return false;
    if (this.starfallCooldown > 0) {
      this.sound.playError();
      return false;
    }

    this.starfallCooldown = this.getStarfallMaxCd();
    this.starfallArmed = false;
    this.sound.playStarfall();
    this.shakeTimer = 0.32;

    this.beams.push({
      kind: 'starfall',
      x1: gx - 1.1,
      y1: gy - 1.1,
      z1: 7.2,
      x2: gx,
      y2: gy,
      z2: 0.5,
      life: 0.42,
      maxLife: 0.42
    });

    this.spawnBurst(gx, gy, 0.65, '#fde047', 22);
    this.spawnBurst(gx, gy, 0.85, '#38bdf8', 14);

    const baseDmg = 125 + this.waveIndex * 22;
    const dmg = this.hasBlessing('thunder_echo') ? Math.round(baseDmg * 1.5) : baseDmg;
    const radius = 2.2;
    for (const enemy of this.enemies) {
      if (enemy.dead) continue;
      if (Math.hypot(enemy.gx - gx, enemy.gy - gy) <= radius) {
        this.damageEnemy(enemy, dmg, true, true);
        enemy.slowTimer = Math.max(enemy.slowTimer, 1.4);
        enemy.slowFactor = Math.min(enemy.slowFactor, 0.35);
      }
    }

    this.onUiSync();
    return true;
  }

  showBanner(text) {
    this.bannerMessage = { text, timer: 2.4 };
  }

  update(rawDt) {
    if (this.inCampaignMenu) {
      this.time += Math.min(0.05, rawDt) * 0.5;
      return;
    }

    const dt = Math.min(0.05, rawDt) * this.speedMultiplier;
    this.time += dt;

    // Smoothly animate Monument Crank rotation & Glider platform movement!
    if (this.pivot) {
      this.pivot.visAngle += (this.pivot.targetAngle - this.pivot.visAngle) * Math.min(1, rawDt * 12);
    }
    for (const gl of this.gliders) {
      const dest = gl.atB ? gl.posB : gl.posA;
      const lerp = Math.min(1, rawDt * 9);
      gl.visGx += (dest.gx - gl.visGx) * lerp;
      gl.visGy += (dest.gy - gl.visGy) * lerp;
      gl.visGz += (dest.gz - gl.visGz) * lerp;
    }

    const targetNight = this.phase === 'night' ? 1 : 0;
    this.nightBlend += (targetNight - this.nightBlend) * Math.min(1, dt * 2.2);

    if (this.shakeTimer > 0) {
      this.shakeTimer = Math.max(0, this.shakeTimer - rawDt);
      const mag = this.shakeTimer * 16;
      this.shakeOffset.x = (Math.random() - 0.5) * mag;
      this.shakeOffset.y = (Math.random() - 0.5) * mag;
    } else {
      this.shakeOffset.x = 0;
      this.shakeOffset.y = 0;
    }

    if (this.bannerMessage) {
      this.bannerMessage.timer -= rawDt;
      if (this.bannerMessage.timer <= 0) {
        this.bannerMessage = null;
        this.onUiSync();
      }
    }

    if (this.starfallCooldown > 0) {
      this.starfallCooldown = Math.max(0, this.starfallCooldown - dt);
    }

    if (this.phase === 'night') {
      this.updateWaveSpawns(dt);
      this.updateNightFarmIncome(dt);
      this.updateTowers(dt);
      this.updateEnemies(dt);
      if (this.phase === 'gameover') {
        this.updateEffects(dt);
        return;
      }
      this.updateProjectiles(dt);
      this.checkWaveCompletion();
    }

    this.updateEffects(dt);
  }

  updateWaveSpawns(dt) {
    if (!this.spawnQueue.length) return;
    for (const item of this.spawnQueue) {
      item.delay -= dt;
    }
    while (this.spawnQueue.length && this.spawnQueue[0].delay <= 0) {
      const next = this.spawnQueue.shift();
      this.spawnEnemy(next.type, next.laneIndex, next.hpScale);
    }
  }

  spawnEnemy(type, laneIndex, hpScale = 1) {
    const def = ENEMIES[type];
    const activeLanes = this.getActiveLanes();
    const waypoints = activeLanes[laneIndex] || activeLanes[0];
    const start = waypoints[0];
    const maxHp = Math.round(def.hp * hpScale);
    const jitterX = (Math.random() - 0.5) * 0.16;
    const jitterY = (Math.random() - 0.5) * 0.16;

    this.enemies.push({
      id: NEXT_ENTITY_ID++,
      type,
      name: def.name,
      laneIndex,
      waypoints,
      wpIdx: 1,
      gx: start.gx,
      gy: start.gy,
      groundZ: start.gz || 0.43,
      jitterX,
      jitterY,
      hp: maxHp,
      maxHp,
      speed: def.speed,
      armor: def.armor || 0,
      reward: def.reward,
      coreDmg: def.coreDmg,
      color: def.color,
      accent: def.accent,
      flying: !!def.flying,
      isBoss: !!def.isBoss,
      slowTimer: 0,
      slowFactor: 1,
      hitFlash: 0,
      dead: false
    });
    this.onUiSync();
  }

  updateNightFarmIncome(dt) {
    const blessMult = this.hasBlessing('golden_harvest') ? 1.3 : 1.0;
    const aqActive = this.isAqueductActive();

    for (let gy = 0; gy < GRID_SIZE; gy++) {
      for (let gx = 0; gx < GRID_SIZE; gx++) {
        const tile = this.grid[gy][gx];
        const b = tile.building;
        if (!b || b.type !== 'farm') continue;
        const tier = BUILDINGS.farm.tiers[b.level - 1];
        b.nightTimer -= dt;
        if (b.nightTimer <= 0) {
          b.nightTimer = tier.nightInterval;
          const aqMult = tile.aqueductBuff && aqActive ? 1.5 : 1.0;
          const gain = Math.round(tier.nightGold * blessMult * aqMult);
          this.gold += gain;
          this.totalGoldEarned += gain;
          this.sound.playCoin();
          this.spawnBurst(gx, gy, tile.height + 0.3, aqMult > 1 ? '#67e8f9' : '#fde047', 5);
          this.addFloatingText(gx, gy, tile.height + 0.72, `+${gain}`, '#fde047', 12);
          this.onUiSync();
        }
      }
    }
  }

  estimateRemainingPathDist(enemy) {
    if (enemy.flying) {
      return Math.hypot(enemy.gx - this.corePos.gx, enemy.gy - this.corePos.gy);
    }
    const wps = enemy.waypoints;
    const idx = Math.min(enemy.wpIdx, wps.length - 1);
    let d = Math.hypot(wps[idx].gx - enemy.gx, wps[idx].gy - enemy.gy);
    for (let i = idx; i < wps.length - 1; i++) {
      d += Math.hypot(wps[i + 1].gx - wps[i].gx, wps[i + 1].gy - wps[i].gy);
    }
    return d;
  }

  sortCandidatesByMode(candidates, mode) {
    candidates.sort((a, b) => {
      if (mode === 'air') {
        if (a.e.flying !== b.e.flying) return a.e.flying ? -1 : 1;
      } else if (mode === 'strong') {
        if (b.e.hp !== a.e.hp) return b.e.hp - a.e.hp;
      }
      return a.remDist - b.remDist;
    });
  }

  updateTowers(dt) {
    const hasPiercing = this.hasBlessing('piercing_bolts');
    const hasMagma = this.hasBlessing('magma_cataclysm');
    const hasBrittle = this.hasBlessing('brittle_frost');
    const aqActive = this.isAqueductActive();
    const refractionOn = this.isPenroseRefractionActive();

    for (let gy = 0; gy < GRID_SIZE; gy++) {
      for (let gx = 0; gx < GRID_SIZE; gx++) {
        const tile = this.grid[gy][gx];
        const b = tile.building;
        if (!b || b.type === 'farm') continue;

        if (b.recoil > 0) b.recoil = Math.max(0, b.recoil - dt * 3.5);
        b.cooldown -= dt;
        if (b.cooldown > 0) continue;

        const tier = BUILDINGS[b.type].tiers[b.level - 1];
        const effRange = this.getEffectiveTowerRange(tile);
        const highDmgMult = tile.highGround ? 1.15 : 1.0;
        const aqRateMult = tile.aqueductBuff && aqActive ? 0.8 : 1.0;

        const candidates = [];
        for (const e of this.enemies) {
          if (e.dead) continue;
          if (tier.onlyGround && e.flying) continue;
          const dist = Math.hypot(e.gx - gx, e.gy - gy);
          if (dist <= effRange) {
            candidates.push({ e, dist, remDist: this.estimateRemainingPathDist(e) });
          }
        }
        if (!candidates.length) continue;

        this.sortCandidatesByMode(candidates, b.targetMode || 'first');

        if (b.type === 'arrow') {
          const refractBonus = tile.highGround && refractionOn ? 1 : 0;
          const shots = Math.min((tier.multishot || 1) + refractBonus, candidates.length);
          const dmg = Math.round(tier.damage * highDmgMult * (hasPiercing ? 1.15 : 1.0));
          for (let s = 0; s < shots; s++) {
            const target = candidates[s].e;
            const screenDx = (target.gx - target.gy) - (gx - gy);
            const screenDy = ((target.gx + target.gy) - (gx + gy)) * 0.5;
            b.angle = Math.atan2(screenDy, screenDx);

            this.projectiles.push({
              kind: 'arrow',
              gx,
              gy,
              gz: tile.height + 0.92,
              prevGx: gx,
              prevGy: gy,
              prevGz: tile.height + 0.92,
              target,
              speed: tier.projSpeed,
              damage: dmg,
              pierce: hasPiercing,
              refracted: s >= (tier.multishot || 1)
            });
          }
          this.sound.playArrow();
          b.cooldown = tier.fireRate * (hasPiercing ? 0.8 : 1.0) * aqRateMult;
        } else if (b.type === 'mortar') {
          const target = candidates[0].e;
          b.recoil = 1.0;
          this.projectiles.push({
            kind: 'mortar',
            startGx: gx,
            startGy: gy,
            startGz: tile.height + 0.68,
            gx,
            gy,
            gz: tile.height + 0.68,
            targetGx: target.gx,
            targetGy: target.gy,
            progress: 0,
            flightTime: 0.64,
            damage: Math.round(tier.damage * highDmgMult * (hasMagma ? 1.3 : 1.0)),
            splash: hasMagma ? tier.splash * 1.25 : tier.splash
          });
          this.sound.playMortar();
          b.cooldown = tier.fireRate * aqRateMult;
        } else if (b.type === 'frost') {
          candidates.sort((a, b2) => {
            if (b.targetMode === 'air' && a.e.flying !== b2.e.flying) {
              return a.e.flying ? -1 : 1;
            }
            const aSlow = a.e.slowTimer > 0.2 ? 1 : 0;
            const bSlow = b2.e.slowTimer > 0.2 ? 1 : 0;
            if (aSlow !== bSlow) return aSlow - bSlow;
            return a.remDist - b2.remDist;
          });
          const refractBonus = tile.highGround && refractionOn ? 1 : 0;
          const chainMax = (tier.chain || 1) + (hasBrittle ? 1 : 0) + refractBonus;
          const count = Math.min(chainMax, candidates.length);
          const dmg = Math.round(tier.damage * highDmgMult);
          for (let c = 0; c < count; c++) {
            const target = candidates[c].e;
            target.slowTimer = Math.max(target.slowTimer, tier.slowDur);
            target.slowFactor = Math.min(target.slowFactor, tier.slowFactor);
            this.damageEnemy(target, dmg, true, false);
            this.beams.push({
              kind: 'frost',
              x1: gx,
              y1: gy,
              z1: tile.height + 1.0,
              x2: target.gx,
              y2: target.gy,
              z2: target.groundZ + (target.flying ? 0.88 : 0.28),
              life: 0.18,
              maxLife: 0.18
            });
          }
          this.sound.playFrost();
          b.cooldown = tier.fireRate * aqRateMult;
        }
      }
    }
  }

  updateProjectiles(dt) {
    for (let i = this.projectiles.length - 1; i >= 0; i--) {
      const p = this.projectiles[i];
      if (p.kind === 'arrow') {
        p.prevGx = p.gx;
        p.prevGy = p.gy;
        p.prevGz = p.gz;

        if (!p.target || p.target.dead) {
          this.projectiles.splice(i, 1);
          continue;
        }
        const tz = p.target.groundZ + (p.target.flying ? 0.82 : 0.24);
        const dx = p.target.gx - p.gx;
        const dy = p.target.gy - p.gy;
        const dz = tz - p.gz;
        const dist = Math.hypot(dx, dy, dz);
        const step = p.speed * dt;

        if (dist <= step + 0.15) {
          this.damageEnemy(p.target, p.damage, !!p.pierce, false);
          this.spawnBurst(p.target.gx, p.target.gy, tz, p.refracted ? '#f0abfc' : p.pierce ? '#38bdf8' : '#fef08a', 3);
          this.projectiles.splice(i, 1);
        } else {
          p.gx += (dx / dist) * step;
          p.gy += (dy / dist) * step;
          p.gz += (dz / dist) * step;
        }
      } else if (p.kind === 'mortar') {
        p.progress += dt / p.flightTime;
        const t = Math.min(1, p.progress);
        p.gx = p.startGx + (p.targetGx - p.startGx) * t;
        p.gy = p.startGy + (p.targetGy - p.startGy) * t;
        const arc = Math.sin(t * Math.PI) * 2.0;
        p.gz = p.startGz * (1 - t) + 0.45 * t + arc;

        if (t >= 1) {
          this.shakeTimer = Math.max(this.shakeTimer, 0.14);
          this.spawnBurst(p.targetGx, p.targetGy, 0.55, '#fb923c', 14);
          for (const e of this.enemies) {
            if (e.dead || e.flying) continue;
            const d = Math.hypot(e.gx - p.targetGx, e.gy - p.targetGy);
            if (d <= p.splash) {
              const falloff = d < p.splash * 0.58 ? 1 : 0.75;
              this.damageEnemy(e, Math.round(p.damage * falloff), true, false);
            }
          }
          this.projectiles.splice(i, 1);
        }
      }
    }
  }

  damageEnemy(enemy, rawDmg, ignoreArmor = false, showNumber = false) {
    if (enemy.dead) return;
    let dmg = Math.max(2, rawDmg - (ignoreArmor ? 0 : enemy.armor));
    if (enemy.slowTimer > 0 && this.hasBlessing('brittle_frost')) {
      dmg = Math.round(dmg * 1.3);
    }

    enemy.hp -= dmg;
    enemy.hitFlash = 0.09;

    if (showNumber) {
      this.addFloatingText(enemy.gx, enemy.gy, enemy.groundZ + 0.75, `-${dmg}`, '#fef08a', 13);
    }

    if (enemy.hp <= 0) {
      enemy.dead = true;
      this.totalKills += 1;
      this.gold += enemy.reward;
      this.totalGoldEarned += enemy.reward;
      this.spawnBurst(enemy.gx, enemy.gy, enemy.groundZ + 0.25, enemy.accent, enemy.isBoss ? 24 : 8);
      this.addFloatingText(
        enemy.gx,
        enemy.gy,
        enemy.groundZ + 0.75,
        `+${enemy.reward}`,
        '#fde047',
        enemy.isBoss ? 15 : 11.5
      );
      this.onUiSync();
    }
  }

  updateEnemies(dt) {
    for (let i = this.enemies.length - 1; i >= 0; i--) {
      const e = this.enemies[i];
      if (e.dead) {
        this.enemies.splice(i, 1);
        continue;
      }

      if (e.hitFlash > 0) e.hitFlash = Math.max(0, e.hitFlash - dt);
      if (e.slowTimer > 0) {
        e.slowTimer = Math.max(0, e.slowTimer - dt);
        if (e.slowTimer <= 0) e.slowFactor = 1;
      }

      const effSpeed = e.speed * (e.slowTimer > 0 ? e.slowFactor : 1);

      if (e.flying) {
        const dx = this.corePos.gx - e.gx;
        const dy = this.corePos.gy - e.gy;
        const dist = Math.hypot(dx, dy);
        if (dist <= 0.42) {
          this.onEnemyReachCore(e);
          if (this.phase === 'gameover') return;
          this.enemies.splice(i, 1);
          continue;
        }
        e.gx += (dx / dist) * effSpeed * dt;
        e.gy += (dy / dist) * effSpeed * dt;
      } else {
        const wps = e.waypoints;
        const prevWp = wps[Math.max(0, e.wpIdx - 1)];
        const targetWp = wps[Math.min(e.wpIdx, wps.length - 1)];
        const isLast = e.wpIdx >= wps.length - 1;
        const goalX = targetWp.gx + (isLast ? 0 : e.jitterX);
        const goalY = targetWp.gy + (isLast ? 0 : e.jitterY);
        const dx = goalX - e.gx;
        const dy = goalY - e.gy;
        const dist = Math.hypot(dx, dy);

        if (isLast && dist <= 0.42) {
          this.onEnemyReachCore(e);
          if (this.phase === 'gameover') return;
          this.enemies.splice(i, 1);
          continue;
        }

        if (dist <= 0.11) {
          e.wpIdx = Math.min(wps.length - 1, e.wpIdx + 1);
        } else {
          e.gx += (dx / dist) * effSpeed * dt;
          e.gy += (dy / dist) * effSpeed * dt;
        }

        // Smooth elevation interpolation across Penrose Sky Bridges & stairs!
        const segLen = Math.hypot(targetWp.gx - prevWp.gx, targetWp.gy - prevWp.gy) || 1;
        const prog = Math.max(0, Math.min(1, 1 - dist / segLen));
        if (prevWp.gz !== undefined && targetWp.gz !== undefined) {
          e.groundZ = prevWp.gz + (targetWp.gz - prevWp.gz) * prog;
        } else {
          const underTile = this.grid[Math.round(e.gy)]?.[Math.round(e.gx)];
          if (underTile && underTile.type !== TILE.WATER) {
            e.groundZ = underTile.height;
          }
        }
      }
    }
  }

  onEnemyReachCore(enemy) {
    this.coreHp = Math.max(0, this.coreHp - enemy.coreDmg);
    this.shakeTimer = Math.max(this.shakeTimer, 0.24);
    this.sound.playError();
    this.spawnBurst(this.corePos.gx, this.corePos.gy, 0.9, '#f43f5e', 16);
    this.addFloatingText(this.corePos.gx, this.corePos.gy, 1.4, `-${enemy.coreDmg}`, '#fb7185', 15);

    if (this.coreHp <= 0) {
      this.phase = 'gameover';
      this.enemies = [];
      this.spawnQueue = [];
      this.projectiles = [];
    }
    this.onUiSync();
  }

  checkWaveCompletion() {
    if (this.phase !== 'night') return;
    if (this.spawnQueue.length > 0 || this.enemies.length > 0) return;

    const totalStageWaves = this.stage.waves.length;

    if (this.waveIndex === totalStageWaves - 1 && !this.endlessMode) {
      const hpRatio = this.coreHp / this.coreMaxHp;
      const stars = hpRatio >= 0.85 ? 3 : hpRatio >= 0.5 ? 2 : 1;
      this.earnedStarsThisRun = stars;

      const prevBest = this.progress.starsByStage[this.stageId] || 0;
      if (stars > prevBest) {
        this.progress.starsByStage[this.stageId] = stars;
      }

      this.newlyUnlockedReward = null;
      if (this.stage.mode === 'normal' && this.stageId < NORMAL_STAGES.length && this.progress.unlockedStage <= this.stageId) {
        this.progress.unlockedStage = this.stageId + 1;
        this.newlyUnlockedReward = this.stage.unlockReward || null;
      }
      this.saveProgress();

      this.sound.playDawn();
      this.phase = 'victory';
      this.onUiSync();
      return;
    }

    const summary = this.getExpectedDawnSummary();
    let totalDawnGold = summary.waveBonus + summary.interest;

    for (let gy = 0; gy < GRID_SIZE; gy++) {
      for (let gx = 0; gx < GRID_SIZE; gx++) {
        const tile = this.grid[gy][gx];
        const b = tile.building;
        if (b?.type === 'farm') {
          const gain = this.getFarmDawnYield(b.level, tile);
          totalDawnGold += gain;
          this.spawnBurst(gx, gy, tile.height + 0.3, '#fde047', 6);
          this.addFloatingText(gx, gy, tile.height + 0.8, `+${gain}`, '#fde047', 13);
        }
      }
    }

    if (summary.coreHeal > 0 && this.coreHp < this.coreMaxHp) {
      this.coreHp = Math.min(this.coreMaxHp, this.coreHp + summary.coreHeal);
    }

    this.gold += totalDawnGold;
    this.totalGoldEarned += totalDawnGold;
    this.starfallCooldown = 0;
    this.sound.playDawn();

    this.waveIndex += 1;
    this.phase = 'day';
    this.rollDawnBlessings();
    this.showBanner(`破晓丰收 +${totalDawnGold} 金币`);
    this.onUiSync();
  }

  continueEndless() {
    if (this.phase !== 'victory') return;
    this.endlessMode = true;
    this.waveIndex += 1;
    this.phase = 'day';
    this.rollDawnBlessings();
    this.showBanner('进入无尽永夜挑战');
    this.onUiSync();
  }

  spawnBurst(gx, gy, gz, color, count = 8) {
    for (let i = 0; i < count; i++) {
      const ang = Math.random() * Math.PI * 2;
      const spd = 0.7 + Math.random() * 1.6;
      this.particles.push({
        gx,
        gy,
        gz,
        vx: Math.cos(ang) * spd,
        vy: Math.sin(ang) * spd,
        vz: 1.2 + Math.random() * 2.0,
        color,
        size: 2.0 + Math.random() * 2.2,
        life: 0.4 + Math.random() * 0.25,
        maxLife: 0.65
      });
    }
  }

  addFloatingText(gx, gy, gz, text, color = '#ffffff', size = 12) {
    this.floatingTexts.push({
      gx,
      gy,
      gz,
      text,
      color,
      size,
      life: 1.05,
      maxLife: 1.05
    });
  }

  updateEffects(dt) {
    for (let i = this.beams.length - 1; i >= 0; i--) {
      this.beams[i].life -= dt;
      if (this.beams[i].life <= 0) this.beams.splice(i, 1);
    }

    for (let i = this.particles.length - 1; i >= 0; i--) {
      const p = this.particles[i];
      p.life -= dt;
      if (p.life <= 0) {
        this.particles.splice(i, 1);
        continue;
      }
      p.gx += p.vx * dt;
      p.gy += p.vy * dt;
      p.gz += p.vz * dt;
      p.vz -= 6.5 * dt;
      if (p.gz < 0.42) {
        p.gz = 0.42;
        p.vz *= -0.35;
      }
    }

    for (let i = this.floatingTexts.length - 1; i >= 0; i--) {
      const ft = this.floatingTexts[i];
      ft.life -= dt;
      ft.gz += 0.6 * dt;
      if (ft.life <= 0) this.floatingTexts.splice(i, 1);
    }
  }
}
