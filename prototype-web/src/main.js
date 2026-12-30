import {
  BUILDINGS,
  ULTIMATE_SKILL,
  DAWN_BLESSINGS,
  ENEMIES,
  TARGET_MODES,
  TILE,
  NORMAL_STAGES,
  EVENT_STAGES
} from './config.js';
import { pickTileAtScreen } from './iso.js';
import { SoundEngine } from './audio.js';
import { WorldRenderer } from './renderer.js';
import { IslandGame } from './game.js';
import { svgIcon } from './icons.js';

const canvas = document.getElementById('game-canvas');
const sound = new SoundEngine();
const renderer = new WorldRenderer(canvas);

let uiDirty = true;
let hoveredDockTool = null;
let intelPinned = false;

const game = new IslandGame(sound, () => {
  uiDirty = true;
});

// Hydrate static SVG icons
document.getElementById('ico-map-btn').innerHTML = svgIcon('map', 15);
document.getElementById('ico-coin-top').innerHTML = svgIcon('coin', 17);
document.getElementById('ico-crystal-top').innerHTML = svgIcon('crystal', 17);
document.getElementById('btn-toggle-intel').innerHTML = svgIcon('info', 14);
document.getElementById('btn-bgm').innerHTML = svgIcon('music', 15);
document.getElementById('btn-mute').innerHTML = svgIcon('sound_on', 15);
document.getElementById('btn-center').innerHTML = svgIcon('center', 15);
document.getElementById('btn-help').innerHTML = svgIcon('help', 15);
document.getElementById('btn-restart').innerHTML = svgIcon('restart', 15);
document.getElementById('ico-boss-crown').innerHTML = svgIcon('crown', 15);
document.getElementById('btn-close-insp').innerHTML = svgIcon('close', 13);
document.getElementById('ico-starfall-btn').innerHTML = svgIcon('starfall', 20);
document.getElementById('ico-glider-btn').innerHTML = svgIcon('glider', 20);
document.getElementById('ico-lobby-emblem').innerHTML = svgIcon('crystal', 26);
document.getElementById('ico-help-badge').innerHTML = svgIcon('shield', 28);
document.getElementById('ico-tab-normal').innerHTML = svgIcon('map', 17);
document.getElementById('ico-tab-monument').innerHTML = svgIcon('illusion', 18);

function autoFrameCamera() {
  const viewW = window.innerWidth;
  const viewH = window.innerHeight;
  const availW = Math.max(360, viewW - 56);
  const availH = Math.max(260, viewH - 180);

  const fitZoom = Math.min(availW / 805, availH / 465);
  game.cam.zoom = Math.max(0.5, Math.min(1.24, fitZoom));
  game.cam.x = 0;
  game.cam.y = -8;
}

function resizeCanvas() {
  const dpr = window.devicePixelRatio || 1;
  canvas.width = Math.floor(window.innerWidth * dpr);
  canvas.height = Math.floor(window.innerHeight * dpr);
}

window.addEventListener('resize', () => {
  resizeCanvas();
  autoFrameCamera();
});
resizeCanvas();
autoFrameCamera();

function renderStarsSvg(earned, total = 3, size = 15) {
  let html = '';
  for (let i = 1; i <= total; i++) {
    html += svgIcon(i <= earned ? 'star_full' : 'star_empty', size);
  }
  return html;
}

function renderCampaignLobby() {
  const modal = document.getElementById('campaign-modal');
  const battleHud = document.getElementById('battle-hud');

  if (!game.inCampaignMenu) {
    modal.classList.add('hidden');
    battleHud.classList.remove('hidden');
    return;
  }

  modal.classList.remove('hidden');
  battleHud.classList.add('hidden');

  const isEventTab = game.lobbyTab === 'monument';
  document.getElementById('tab-normal-mode').classList.toggle('active', !isEventTab);
  document.getElementById('tab-monument-mode').classList.toggle('active', isEventTab);
  document.getElementById('armory-section').classList.toggle('hidden', isEventTab);
  document.getElementById('event-banner-box').classList.toggle('hidden', !isEventTab);
  document.getElementById('btn-unlock-all').classList.toggle('hidden', isEventTab);

  const summary = game.getCampaignSummary(isEventTab ? 'monument' : 'normal');
  document.getElementById('camp-stage-count').textContent = isEventTab
    ? `秘境进度 ${summary.clearedStages} / ${summary.totalStages} 关`
    : `战役进度 ${summary.clearedStages} / ${summary.totalStages} 关`;
  document.getElementById('camp-star-count').innerHTML =
    `${svgIcon('star_full', 14)}<span>${summary.totalStars} / ${summary.maxStars}</span>`;
  document.getElementById('camp-progress-fill').style.width =
    `${(summary.totalStars / summary.maxStars) * 100}%`;

  if (!isEventTab) {
    const armoryItems = [
      ...Object.values(BUILDINGS).map((b) => ({
        name: b.shortName,
        iconId: b.iconId,
        unlockStage: b.unlockStage,
        unlocked: b.unlockStage <= (game.progress.unlockAllOverride ? 4 : game.progress.unlockedStage)
      })),
      {
        name: ULTIMATE_SKILL.name,
        iconId: ULTIMATE_SKILL.iconId,
        unlockStage: ULTIMATE_SKILL.unlockStage,
        unlocked: ULTIMATE_SKILL.unlockStage <= (game.progress.unlockAllOverride ? 4 : game.progress.unlockedStage)
      }
    ];

    const armoryEl = document.getElementById('armory-track');
    armoryEl.innerHTML = '';
    for (const item of armoryItems) {
      const div = document.createElement('div');
      div.className = `armory-item ${item.unlocked ? '' : 'locked'}`;
      div.innerHTML = `
        <span class="ico-slot">${svgIcon(item.unlocked ? item.iconId : 'lock', 20)}</span>
        <div class="armory-meta">
          <span class="armory-name">${item.name}</span>
          <span class="armory-status">${item.unlocked ? '已开放' : `通关第${item.unlockStage - 1}关`}</span>
        </div>
      `;
      armoryEl.appendChild(div);
    }
  }

  const stageList = isEventTab ? EVENT_STAGES : NORMAL_STAGES;
  const gridEl = document.getElementById('stage-cards-grid');
  gridEl.innerHTML = '';

  for (const st of stageList) {
    const playable = game.isStageSelectable(st);
    const stars = game.progress.starsByStage[st.id] || 0;
    const card = document.createElement('div');
    card.className = `stage-card ${playable ? 'playable' : 'locked'}`;

    let featureOrRewardHtml = '';
    if (st.mode === 'monument') {
      featureOrRewardHtml = `
        <div class="stage-reward-bar ${stars > 0 ? 'done' : ''}">
          ${svgIcon(st.mechanicIcon || 'illusion', 16)}
          <span>特色机关：${st.mechanicBadge}</span>
        </div>
      `;
    } else if (st.unlockReward) {
      const alreadyUnlocked = game.progress.unlockedStage > st.id;
      featureOrRewardHtml = `
        <div class="stage-reward-bar ${alreadyUnlocked ? 'done' : ''}">
          ${svgIcon(st.unlockReward.iconId, 16)}
          <span>${alreadyUnlocked ? `已解锁奖励：${st.unlockReward.name}` : `首通解锁：${st.unlockReward.name}`}</span>
        </div>
      `;
    } else {
      featureOrRewardHtml = `
        <div class="stage-reward-bar ${stars > 0 ? 'done' : ''}">
          ${svgIcon('crown', 16)}
          <span>${stars > 0 ? '已夺取星屿最高王冠' : '终章决战：解锁无尽挑战'}</span>
        </div>
      `;
    }

    card.innerHTML = `
      <div>
        <div class="stage-top-row">
          <span class="stage-num-badge">${st.orderLabel} · ${st.difficulty}</span>
          <span class="stage-stars">${renderStarsSvg(stars, 3, 15)}</span>
        </div>
        <div class="stage-title-row">
          <span class="stage-name">${st.name}</span>
          <span class="stage-waves-meta">${st.waves.length} 波魔潮</span>
        </div>
        <p class="stage-desc" style="margin-top:6px">${st.summary}</p>
      </div>
      <div style="display:flex;flex-direction:column;gap:8px">
        ${featureOrRewardHtml}
        <button class="stage-play-btn" ${playable ? '' : 'disabled'}>
          ${playable ? `${svgIcon('play', 13)}<span>进入关卡</span>` : `${svgIcon('lock', 14)}<span>通关第 ${st.id - 1} 关解锁</span>`}
        </button>
      </div>
    `;

    const playBtn = card.querySelector('.stage-play-btn');
    if (playable) {
      playBtn.addEventListener('click', () => {
        sound.ensure();
        game.loadStage(st.id, false);
        autoFrameCamera();
      });
    }
    gridEl.appendChild(card);
  }

  const unlockBtn = document.getElementById('btn-unlock-all');
  unlockBtn.textContent = game.progress.unlockAllOverride
    ? '常规全关卡自由体验：已开启'
    : '一键开启常规全关卡体验';
}

function updateDockTooltip() {
  const tipEl = document.getElementById('active-tool-tip');

  if (game.starfallArmed) {
    tipEl.textContent = '星陨雷击已瞄准：左键点击任意区域降下范围天雷 · 右键取消';
    tipEl.classList.remove('hidden');
    return;
  }

  if (hoveredDockTool && BUILDINGS[hoveredDockTool]) {
    const def = BUILDINGS[hoveredDockTool];
    tipEl.textContent = `${def.name} (${def.cost}金) — ${def.desc}`;
    tipEl.classList.remove('hidden');
    return;
  }

  tipEl.classList.add('hidden');
}

const dockEl = document.getElementById('build-dock');
function renderDock() {
  dockEl.innerHTML = '';
  const unlockedKeys = game.getUnlockedBuildingIds();

  unlockedKeys.forEach((toolKey, idx) => {
    const def = BUILDINGS[toolKey];
    const btn = document.createElement('button');
    btn.className = 'dock-item';
    if (game.selectedTool === toolKey && !game.starfallArmed) {
      btn.classList.add('active');
    }
    if (game.gold < def.cost) {
      btn.classList.add('unaffordable');
    }

    btn.title = `${def.name} (${def.cost}金 · 快捷键 ${idx + 1})`;
    btn.innerHTML = `
      <span class="dock-num">${idx + 1}</span>
      <span class="ico-slot">${svgIcon(def.iconId, 21)}</span>
      <span class="dock-name">${def.shortName}</span>
      <span class="dock-price">${def.cost}</span>
    `;

    btn.addEventListener('mouseenter', () => {
      hoveredDockTool = toolKey;
      updateDockTooltip();
    });
    btn.addEventListener('mouseleave', () => {
      hoveredDockTool = null;
      updateDockTooltip();
    });
    btn.addEventListener('click', () => {
      game.starfallArmed = false;
      game.selectedTool = game.selectedTool === toolKey ? null : toolKey;
      game.selectedTile = null;
      uiDirty = true;
    });
    dockEl.appendChild(btn);
  });

  const nextTeaser = game.getNextLockedBuildingTeaser();
  if (nextTeaser) {
    const teaser = document.createElement('div');
    teaser.className = 'dock-item locked-teaser';
    teaser.title = `通关第 ${nextTeaser.unlockStage - 1} 关后解锁：${nextTeaser.name}`;
    teaser.innerHTML = `
      <span class="ico-slot">${svgIcon('lock', 15)}</span>
      <div class="teaser-lines">
        <span class="teaser-top">通第${nextTeaser.unlockStage - 1}关解锁</span>
        <span class="teaser-name">${nextTeaser.shortName || nextTeaser.name}</span>
      </div>
    `;
    dockEl.appendChild(teaser);
  }

  // Monument Mechanism Quick-Action Buttons (ONLY visible on stages that feature them!)
  const pivotBtn = document.getElementById('btn-pivot-mech');
  if (game.pivot) {
    pivotBtn.classList.remove('hidden');
    document.getElementById('ico-pivot-btn').innerHTML = svgIcon(game.pivot.isIllusion ? 'illusion' : 'crank', 20);
    document.getElementById('pivot-btn-title').textContent = game.pivot.isIllusion ? '视错觉棱镜' : '旋转石桥';
    document.getElementById('pivot-btn-sub').textContent = game.pivot.state === 1 ? '已接通 · R' : '已断开 · R';
  } else {
    pivotBtn.classList.add('hidden');
  }

  const gliderBtn = document.getElementById('btn-glider-mech');
  gliderBtn.classList.toggle('hidden', !game.gliders.length);

  const sfBtn = document.getElementById('btn-starfall');
  sfBtn.classList.toggle('hidden', !game.isStarfallUnlocked());
}

function renderBlessingsStrip() {
  const strip = document.getElementById('blessings-strip');
  strip.innerHTML = '';
  for (const id of game.blessings) {
    const def = DAWN_BLESSINGS.find((b) => b.id === id);
    if (!def) continue;
    const pill = document.createElement('div');
    pill.className = 'blessing-pill';
    pill.title = `${def.name}：${def.desc}`;
    pill.innerHTML = `${svgIcon(def.iconId, 14)}<span>${def.name}</span>`;
    strip.appendChild(pill);
  }
}

function renderBlessingModal() {
  const modal = document.getElementById('blessing-modal');
  const container = document.getElementById('blessing-cards');
  if (game.inCampaignMenu || !game.pendingBlessingChoices.length || game.phase !== 'day') {
    modal.classList.add('hidden');
    return;
  }

  modal.classList.remove('hidden');
  container.innerHTML = '';
  game.pendingBlessingChoices.forEach((b, idx) => {
    const card = document.createElement('button');
    card.className = 'blessing-card';
    card.innerHTML = `
      <span class="blessing-key">[${idx + 1}]</span>
      <span class="ico-slot">${svgIcon(b.iconId, 32)}</span>
      <span class="blessing-tag">${b.tag}</span>
      <div class="blessing-name">${b.name}</div>
      <div class="blessing-desc">${b.desc}</div>
    `;
    card.addEventListener('click', () => game.chooseBlessing(b.id));
    container.appendChild(card);
  });
}

function syncRealtimeBars() {
  if (game.inCampaignMenu) return;

  if (game.isStarfallUnlocked()) {
    const sfBtn = document.getElementById('btn-starfall');
    const sfSub = document.getElementById('starfall-sub');
    if (game.starfallCooldown > 0) {
      sfBtn.disabled = true;
      sfBtn.classList.remove('armed');
      sfSub.textContent = `充能 ${game.starfallCooldown.toFixed(1)}s`;
    } else {
      sfBtn.disabled = false;
      sfBtn.classList.toggle('armed', game.starfallArmed);
      sfSub.textContent = game.starfallArmed ? '点击地图!' : '就绪 · Space';
    }
  }

  const progWrap = document.getElementById('night-progress-wrap');
  const ctaSub = document.getElementById('night-cta-sub');
  if (game.phase === 'night' && game.waveTotalEnemies > 0) {
    progWrap.classList.remove('hidden');
    const remaining = game.enemies.length + game.spawnQueue.length;
    const cleared = Math.max(0, game.waveTotalEnemies - remaining);
    document.getElementById('night-progress-text').textContent = `${cleared}/${game.waveTotalEnemies}`;
    document.getElementById('night-progress-fill').style.width = `${(cleared / game.waveTotalEnemies) * 100}%`;
    ctaSub.textContent = `剩余 ${remaining} 敌`;
  } else {
    progWrap.classList.add('hidden');
  }

  const bossCard = document.getElementById('boss-bar-card');
  const boss = game.getActiveBoss();
  if (boss && game.phase === 'night') {
    bossCard.classList.remove('hidden');
    document.getElementById('boss-name-label').textContent = boss.name;
    document.getElementById('boss-hp-label').textContent = `${Math.max(0, boss.hp)} / ${boss.maxHp}`;
    document.getElementById('boss-hp-fill').style.width = `${Math.max(0, (boss.hp / boss.maxHp) * 100)}%`;
  } else {
    bossCard.classList.add('hidden');
  }
}

function syncSpeedButton() {
  const speedBtn = document.getElementById('btn-speed');
  if (!speedBtn) return;
  speedBtn.textContent = `${game.speedMultiplier}x`;
  speedBtn.classList.toggle('active-toggle', game.speedMultiplier === 2);
}

function syncUI() {
  syncSpeedButton();
  renderCampaignLobby();
  if (game.inCampaignMenu) {
    document.getElementById('end-modal').classList.add('hidden');
    document.getElementById('blessing-modal').classList.add('hidden');
    return;
  }

  const waveCfg = game.getCurrentWaveConfig();
  const totalWaves = game.stage.waves.length;

  document.getElementById('ico-phase').innerHTML = svgIcon(game.phase === 'night' ? 'moon' : 'sun', 16);
  document.getElementById('phase-label').textContent =
    `${game.stage.name} · ${game.phase === 'night' ? `第 ${waveCfg.wave} 夜` : `第 ${waveCfg.wave} 日`}`;
  document.getElementById('wave-progress-tag').textContent = game.endlessMode
    ? `#${waveCfg.wave}`
    : `${Math.min(waveCfg.wave, totalWaves)}/${totalWaves}`;

  document.getElementById('gold-val').textContent = game.gold;
  const summary = game.getExpectedDawnSummary();
  const totalDawn = summary.goldIncome + summary.waveBonus + summary.interest;
  document.getElementById('income-preview').textContent = `+${totalDawn}/波`;

  document.getElementById('core-hp-text').textContent = `${game.coreHp}/${game.coreMaxHp}`;
  document.getElementById('core-hp-fill').style.width = `${(game.coreHp / game.coreMaxHp) * 100}%`;

  document.getElementById('wave-hint').textContent = waveCfg.hint;
  const chipsEl = document.getElementById('wave-enemies-list');
  chipsEl.innerHTML = '';
  for (const grp of waveCfg.groups) {
    const eDef = ENEMIES[grp.type];
    const span = document.createElement('span');
    span.className = 'enemy-chip';
    span.innerHTML = `${svgIcon(grp.type, 14)}<span>${eDef.name} ×${grp.count}</span>`;
    chipsEl.appendChild(span);
  }

  const startNightBtn = document.getElementById('btn-start-night');
  const ctaIcon = document.getElementById('night-cta-icon');
  const ctaTitle = document.getElementById('night-cta-title');
  const ctaSub = document.getElementById('night-cta-sub');
  startNightBtn.disabled = game.phase !== 'day' || game.pendingBlessingChoices.length > 0;
  if (game.phase === 'day') {
    ctaIcon.innerHTML = svgIcon('moon', 18);
    ctaTitle.textContent = '迎战夜晚';
    ctaSub.textContent = '开始战斗';
  } else {
    ctaIcon.innerHTML = svgIcon('shield', 18);
    ctaTitle.textContent = '守卫中';
    ctaSub.textContent = `剩余 ${game.enemies.length + game.spawnQueue.length} 敌`;
  }

  const bannerEl = document.getElementById('center-banner');
  if (game.bannerMessage) {
    bannerEl.textContent = game.bannerMessage.text;
    bannerEl.classList.remove('hidden');
  } else {
    bannerEl.classList.add('hidden');
  }

  updateDockTooltip();
  renderBlessingsStrip();
  renderBlessingModal();
  renderDock();
  renderInspector();
  renderEndModal();
}

function renderInspector() {
  const card = document.getElementById('inspector-card');
  const targetWrap = document.getElementById('insp-target-wrap');
  targetWrap.innerHTML = '';
  targetWrap.classList.add('hidden');

  if (!game.selectedTile) {
    card.classList.add('hidden');
    return;
  }
  const tile = game.grid[game.selectedTile.gy]?.[game.selectedTile.gx];
  if (!tile?.building) {
    card.classList.add('hidden');
    return;
  }

  const b = tile.building;
  const def = BUILDINGS[b.type];
  const tier = def.tiers[b.level - 1];
  card.classList.remove('hidden');

  document.getElementById('insp-ico').innerHTML = svgIcon(def.iconId, 18);
  document.getElementById('insp-title').textContent = `${def.name} · Lv.${b.level}`;
  document.getElementById('insp-desc').textContent = def.desc;

  const statsEl = document.getElementById('insp-stats');
  const actionsEl = document.getElementById('insp-actions');
  statsEl.innerHTML = '';
  actionsEl.innerHTML = '';

  const rows = [];
  if (b.type === 'farm') {
    const yieldGold = game.getFarmDawnYield(b.level, tile);
    const aqBonus = tile.aqueductBuff && game.isAqueductActive();
    rows.push(['破晓丰收', `+${yieldGold} 金${aqBonus ? ' (星渠+50%)' : ''}`]);
  } else {
    const highMult = tile.highGround ? 1.15 : 1.0;
    let dmgVal = Math.round(tier.damage * highMult);
    if (b.type === 'arrow' && game.hasBlessing('piercing_bolts')) dmgVal = Math.round(dmgVal * 1.15);
    if (b.type === 'mortar' && game.hasBlessing('magma_cataclysm')) dmgVal = Math.round(dmgVal * 1.3);
    const effRange = game.getEffectiveTowerRange(tile);
    rows.push(['伤害 / 射程', `${dmgVal} / ${effRange}格${tile.highGround ? ' (高台加成)' : ''}`]);
    if (tile.highGround && game.isPenroseRefractionActive() && b.type !== 'mortar') {
      rows.push(['视错觉共鸣', '幻境折射 (+1 弹射目标)']);
    }

    targetWrap.classList.remove('hidden');
    const curModeObj = TARGET_MODES.find((m) => m.id === (b.targetMode || 'first')) || TARGET_MODES[0];
    const modeBtn = document.createElement('button');
    modeBtn.className = 'target-mode-btn';
    modeBtn.innerHTML = `${svgIcon('target', 13)}<span>${curModeObj.label} (点击切换)</span>`;
    modeBtn.addEventListener('click', () => game.cycleSelectedTowerTargetMode());
    targetWrap.appendChild(modeBtn);
  }

  // If riding on a Monument Glider Platform, add a 1-click Slide Platform button!
  if (tile.gliderId) {
    targetWrap.classList.remove('hidden');
    const slideBtn = document.createElement('button');
    slideBtn.className = 'target-mode-btn';
    slideBtn.style.marginTop = '5px';
    slideBtn.innerHTML = `${svgIcon('glider', 14)}<span>横移升降此浮台 [M]</span>`;
    slideBtn.addEventListener('click', () => game.toggleGlider(tile.gliderId));
    targetWrap.appendChild(slideBtn);
  }

  for (const [k, v] of rows) {
    const r = document.createElement('div');
    r.className = 'insp-stat-row';
    r.innerHTML = `<span>${k}</span><strong>${v}</strong>`;
    statsEl.appendChild(r);
  }

  const upgradeCost = game.getUpgradeCost(b.type, b.level);
  if (upgradeCost) {
    const upBtn = document.createElement('button');
    upBtn.className = 'insp-btn upgrade';
    upBtn.disabled = game.gold < upgradeCost;
    upBtn.innerHTML = `${svgIcon('upgrade', 13)}<span>升级 (${upgradeCost})</span><kbd>U</kbd>`;
    upBtn.addEventListener('click', () => game.upgradeSelectedBuilding());
    actionsEl.appendChild(upBtn);
  } else {
    const maxBtn = document.createElement('button');
    maxBtn.className = 'insp-btn upgrade';
    maxBtn.disabled = true;
    maxBtn.textContent = '已满级';
    actionsEl.appendChild(maxBtn);
  }

  const refund = Math.round(b.totalSpent * 0.75);
  const sellBtn = document.createElement('button');
  sellBtn.className = 'insp-btn sell';
  sellBtn.innerHTML = `${svgIcon('sell', 13)}<span>拆 (+${refund})</span><kbd>X</kbd>`;
  sellBtn.addEventListener('click', () => game.sellSelectedBuilding());
  actionsEl.appendChild(sellBtn);
}

function renderEndModal() {
  const modal = document.getElementById('end-modal');
  if (game.inCampaignMenu || (game.phase !== 'victory' && game.phase !== 'gameover')) {
    modal.classList.add('hidden');
    return;
  }
  modal.classList.remove('hidden');

  const isWin = game.phase === 'victory';
  document.getElementById('end-icon').innerHTML = svgIcon(isWin ? 'crown' : 'shield_break', 30);
  document.getElementById('end-title').textContent = isWin
    ? `「${game.stage.name}」守护成功`
    : '星核失守 · 防线陷落';

  const starsRow = document.getElementById('end-stars-row');
  starsRow.innerHTML = isWin ? renderStarsSvg(game.earnedStarsThisRun, 3, 26) : '';
  starsRow.classList.toggle('hidden', !isWin);

  document.getElementById('end-desc').textContent = isWin
    ? `星核剩余耐久 ${game.coreHp}/${game.coreMaxHp}，获得 ${game.earnedStarsThisRun} 星通关评价！`
    : `在第 ${game.waveIndex + 1} 夜力战不敌，可尝试灵活调配灵田经济或空间机关再来一局。`;

  const spotEl = document.getElementById('unlock-spotlight');
  if (isWin && game.newlyUnlockedReward) {
    const rw = game.newlyUnlockedReward;
    spotEl.classList.remove('hidden');
    spotEl.innerHTML = `
      <span class="ico-slot">${svgIcon(rw.iconId, 34)}</span>
      <div>
        <div class="unlock-spot-tag">新装备已解锁</div>
        <div class="unlock-spot-name">${rw.name}</div>
        <div class="unlock-spot-desc">${rw.desc}</div>
      </div>
    `;
  } else {
    spotEl.classList.add('hidden');
  }

  document.getElementById('end-stats').innerHTML = `
    <div class="end-stat-box"><div class="val">${game.waveIndex + (isWin ? 1 : 0)}</div><div class="lbl">完成波次</div></div>
    <div class="end-stat-box"><div class="val">${game.totalGoldEarned}</div><div class="lbl">累计金币</div></div>
    <div class="end-stat-box"><div class="val">${game.totalKills}</div><div class="lbl">击退魔物</div></div>
  `;

  const list = game.stage.mode === 'monument' ? EVENT_STAGES : NORMAL_STAGES;
  const curIdx = list.findIndex((s) => s.id === game.stageId);
  const hasNextStage = isWin && curIdx >= 0 && curIdx < list.length - 1;

  document.getElementById('btn-next-stage').classList.toggle('hidden', !hasNextStage);
  document.getElementById('btn-endless').classList.toggle('hidden', !(isWin && !hasNextStage));
  document.getElementById('btn-retry-stage').classList.toggle('hidden', isWin);
}

let isRightDragging = false;
let rightDownPos = { x: 0, y: 0 };
let rightMoved = false;
const keysPressed = new Set();

canvas.addEventListener('contextmenu', (e) => e.preventDefault());

canvas.addEventListener('mousemove', (e) => {
  if (game.inCampaignMenu) return;
  const viewW = window.innerWidth;
  const viewH = window.innerHeight;

  if (isRightDragging) {
    const dx = e.clientX - rightDownPos.x;
    const dy = e.clientY - rightDownPos.y;
    if (Math.hypot(dx, dy) > 4) rightMoved = true;
    game.cam.x += dx / game.cam.zoom;
    game.cam.y += dy / game.cam.zoom;
    rightDownPos = { x: e.clientX, y: e.clientY };
    return;
  }

  game.hoverTile = pickTileAtScreen(e.clientX, e.clientY, game.grid, game.cam, viewW, viewH);
});

canvas.addEventListener('mousedown', (e) => {
  if (game.inCampaignMenu) return;
  sound.ensure();
  if (e.button === 2) {
    isRightDragging = true;
    rightMoved = false;
    rightDownPos = { x: e.clientX, y: e.clientY };
    return;
  }
  if (e.button !== 0) return;

  const picked = pickTileAtScreen(e.clientX, e.clientY, game.grid, game.cam, window.innerWidth, window.innerHeight);
  if (!picked) {
    if (game.selectedTile) {
      game.selectedTile = null;
      uiDirty = true;
    }
    return;
  }

  if (game.starfallArmed) {
    game.triggerStarfall(picked.gx, picked.gy);
    return;
  }

  // 1) Check Monument Crank Wheel or Glider Anchor interaction on map!
  if (game.tryInteractMechanismAt(picked.gx, picked.gy)) {
    return;
  }

  const tile = game.grid[picked.gy][picked.gx];
  if (!tile || tile.type === TILE.WATER) {
    game.selectedTile = null;
    uiDirty = true;
    return;
  }

  // 2) Existing building -> open inspector
  if (tile.building) {
    game.selectedTile = { gx: picked.gx, gy: picked.gy };
    uiDirty = true;
    return;
  }

  // 3) Empty Strategic Build Pad -> place active building
  if (tile.type === TILE.PAD) {
    if (!game.selectedTool) {
      game.selectedTool = 'farm';
    }
    game.selectedTile = null;
    game.placeBuildingOnPad(game.selectedTool, picked.gx, picked.gy);
    return;
  }

  if (game.selectedTile) {
    game.selectedTile = null;
    uiDirty = true;
  }
});

window.addEventListener('mouseup', (e) => {
  if (e.button === 2 && isRightDragging) {
    isRightDragging = false;
    if (!rightMoved) {
      game.starfallArmed = false;
      game.selectedTool = null;
      game.selectedTile = null;
      uiDirty = true;
    }
  }
});

canvas.addEventListener('wheel', (e) => {
  if (game.inCampaignMenu) return;
  e.preventDefault();
  const factor = e.deltaY < 0 ? 1.09 : 0.92;
  game.cam.zoom = Math.max(0.45, Math.min(1.8, game.cam.zoom * factor));
}, { passive: false });

window.addEventListener('keydown', (e) => {
  if (game.inCampaignMenu) return;
  const key = e.key.toLowerCase();
  keysPressed.add(key);

  if (game.pendingBlessingChoices.length > 0 && game.phase === 'day') {
    if (e.key >= '1' && e.key <= '3') {
      const choice = game.pendingBlessingChoices[Number(e.key) - 1];
      if (choice) game.chooseBlessing(choice.id);
      return;
    }
  }

  if (e.key === 'Escape') {
    game.starfallArmed = false;
    game.selectedTool = null;
    game.selectedTile = null;
    intelPinned = false;
    document.getElementById('wave-intel-drawer').classList.remove('open');
    document.getElementById('btn-toggle-intel').classList.remove('pinned');
    document.getElementById('help-modal').classList.add('hidden');
    uiDirty = true;
  } else if (e.key >= '1' && e.key <= '4') {
    const unlocked = game.getUnlockedBuildingIds();
    const chosen = unlocked[Number(e.key) - 1];
    if (chosen) {
      game.starfallArmed = false;
      game.selectedTool = chosen;
      game.selectedTile = null;
      uiDirty = true;
    }
  } else if (key === 'r') {
    game.togglePivot();
  } else if (key === 'm') {
    game.toggleGlider();
  } else if (key === 'u') {
    game.upgradeSelectedBuilding();
  } else if (key === 'x' || e.key === 'Backspace' || e.key === 'Delete') {
    if (game.selectedTile) game.sellSelectedBuilding();
  } else if (e.key === 'Enter') {
    if (game.phase === 'day' && !game.pendingBlessingChoices.length) game.startNightWave();
  } else if (e.code === 'Space') {
    if (!game.isStarfallUnlocked()) return;
    e.preventDefault();
    if (game.starfallCooldown <= 0) {
      if (game.hoverTile) {
        game.triggerStarfall(game.hoverTile.gx, game.hoverTile.gy);
      } else {
        game.starfallArmed = !game.starfallArmed;
        uiDirty = true;
      }
    }
  }
});

window.addEventListener('keyup', (e) => {
  keysPressed.delete(e.key.toLowerCase());
});

// Lobby Mode Switcher & Buttons
document.getElementById('tab-normal-mode').addEventListener('click', () => {
  game.setLobbyTab('normal');
});
document.getElementById('tab-monument-mode').addEventListener('click', () => {
  game.setLobbyTab('monument');
});
document.getElementById('btn-open-map').addEventListener('click', () => {
  game.openCampaignMenu();
});
document.getElementById('btn-unlock-all').addEventListener('click', () => {
  game.toggleUnlockAllStages();
});
document.getElementById('btn-reset-save').addEventListener('click', () => {
  game.resetCampaignProgress();
});

document.getElementById('btn-pivot-mech').addEventListener('click', () => game.togglePivot());
document.getElementById('btn-glider-mech').addEventListener('click', () => game.toggleGlider());

document.getElementById('btn-toggle-intel').addEventListener('click', (e) => {
  intelPinned = !intelPinned;
  document.getElementById('wave-intel-drawer').classList.toggle('open', intelPinned);
  e.currentTarget.classList.toggle('pinned', intelPinned);
});

document.getElementById('btn-start-night').addEventListener('click', () => game.startNightWave());
document.getElementById('btn-starfall').addEventListener('click', () => {
  if (game.isStarfallUnlocked() && game.starfallCooldown <= 0) {
    game.starfallArmed = !game.starfallArmed;
    uiDirty = true;
  }
});
document.getElementById('btn-close-insp').addEventListener('click', () => {
  game.selectedTile = null;
  uiDirty = true;
});
document.getElementById('btn-speed').addEventListener('click', () => {
  game.speedMultiplier = game.speedMultiplier === 1 ? 2 : 1;
  syncSpeedButton();
});
document.getElementById('btn-bgm').addEventListener('click', (e) => {
  const on = sound.toggleBgm();
  e.currentTarget.classList.toggle('active-toggle', on);
});
document.getElementById('btn-mute').addEventListener('click', (e) => {
  const muted = sound.toggleMute();
  e.currentTarget.innerHTML = svgIcon(muted ? 'sound_off' : 'sound_on', 15);
});
document.getElementById('btn-center').addEventListener('click', () => {
  autoFrameCamera();
});
document.getElementById('btn-help').addEventListener('click', () => {
  document.getElementById('help-modal').classList.remove('hidden');
});
document.getElementById('btn-close-help').addEventListener('click', () => {
  document.getElementById('help-modal').classList.add('hidden');
});
document.getElementById('btn-restart').addEventListener('click', () => {
  game.loadStage(game.stageId, false);
  autoFrameCamera();
});
document.getElementById('btn-retry-stage').addEventListener('click', () => {
  game.loadStage(game.stageId, false);
  autoFrameCamera();
});
document.getElementById('btn-next-stage').addEventListener('click', () => {
  const list = game.stage.mode === 'monument' ? EVENT_STAGES : NORMAL_STAGES;
  const curIdx = list.findIndex((s) => s.id === game.stageId);
  const nextStage = list[Math.min(list.length - 1, curIdx + 1)];
  if (nextStage) {
    game.loadStage(nextStage.id, false);
    autoFrameCamera();
  }
});
document.getElementById('btn-back-lobby').addEventListener('click', () => {
  game.openCampaignMenu();
});
document.getElementById('btn-endless').addEventListener('click', () => {
  game.continueEndless();
});

let lastTime = performance.now();
function loop(now) {
  const rawDt = (now - lastTime) / 1000;
  lastTime = now;

  if (!game.inCampaignMenu) {
    const panSpeed = (320 * Math.min(0.05, rawDt)) / game.cam.zoom;
    if (keysPressed.has('w') || keysPressed.has('arrowup')) game.cam.y += panSpeed;
    if (keysPressed.has('s') || keysPressed.has('arrowdown')) game.cam.y -= panSpeed;
    if (keysPressed.has('a') || keysPressed.has('arrowleft')) game.cam.x += panSpeed;
    if (keysPressed.has('d') || keysPressed.has('arrowright')) game.cam.x -= panSpeed;
  }

  game.update(rawDt);
  renderer.render(game);

  syncRealtimeBars();
  if (uiDirty) {
    uiDirty = false;
    syncUI();
  }

  requestAnimationFrame(loop);
}

syncUI();
requestAnimationFrame(loop);
