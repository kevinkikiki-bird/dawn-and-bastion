// Run with node godot/tests/web_regression.mjs. No browser, audio or user saves.
import assert from 'node:assert/strict';
import { IslandGame } from '../../prototype-web/src/game.js';
import { ALL_STAGES } from '../../prototype-web/src/config.js';

const muted = new Proxy({}, { get: () => () => {} });
const originalRandom = Math.random;

function seeded(seed) {
  return () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 4294967296;
  };
}

function gameAt(id) {
  const game = new IslandGame(muted);
  game.loadStage(id);
  return game;
}

function runDefeat(id, speed, seed) {
  Math.random = seeded(seed);
  const game = gameAt(id);
  game.speedMultiplier = speed;
  for (let frame = 0; frame < 60 * 180 && game.phase !== 'gameover'; frame++) {
    if (game.phase === 'day') {
      const pick = game.pendingBlessingChoices.find(b => b.id !== 'starlight_aegis');
      if (pick) game.chooseBlessing(pick.id);
      game.startNightWave();
    }
    game.update(1 / 60);
  }
  assert.equal(game.phase, 'gameover', 'defeat ' + [id, speed, seed]);
  assert.equal(game.coreHp, 0);
  assert.equal(game.enemies.length + game.spawnQueue.length + game.projectiles.length, 0);
  game.loadStage(id);
  assert.equal(game.coreHp, game.coreMaxHp);
  game.startNightWave();
  for (let i = 0; i < 60; i++) game.update(1 / 60);
  assert.equal(game.phase, 'night');
  assert.ok(game.enemies.length);
  game.openCampaignMenu();
  assert.equal(game.lobbyTab, game.stage.mode);
}

function fatalHit(type) {
  const game = gameAt(101);
  game.startNightWave();
  game.spawnEnemy('slime', 0);
  game.spawnEnemy(type, 0);
  const enemy = game.enemies[1];
  enemy.wpIdx = enemy.waypoints.length - 1;
  Object.assign(enemy, game.corePos);
  game.coreHp = 1;
  game.projectiles.push({});
  game.updateProjectiles = () => assert.fail('Projectiles ran after defeat');
  game.update(1 / 60);
  assert.equal(game.phase, 'gameover');
  assert.equal(game.projectiles.length, 0);
}

function onBridge(id, type = 'slime') {
  const game = gameAt(id);
  if (!game.pivot.state) assert.ok(game.togglePivot());
  game.spawnEnemy(type, 0);
  const enemy = game.enemies[0];
  enemy.jitterX = enemy.jitterY = 0;
  return { game, enemy };
}

function testPivot(id) {
  const { game, enemy } = onBridge(id);
  // An upstream unit takes the next turn without rewinding to the spawn.
  game.updateEnemies(0.1);
  const x = enemy.gx;
  assert.ok(game.togglePivot());
  assert.equal(enemy.waypoints, game.getActiveLanes()[0]);
  game.updateEnemies(1 / 60);
  assert.ok(enemy.gx > x);
  assert.ok(game.togglePivot());

  const onDeck = () => id === 101 ? enemy.gx >= 4.5 : enemy.wpIdx === 2;
  for (let i = 0; i < 300 && !onDeck(); i++) game.updateEnemies(1 / 60);
  assert.ok(onDeck());
  // At 103, wpIdx advances one frame before the actor moves toward the lip.
  assert.equal(game.togglePivot(), false, 'unsafe disconnect at ' + id);
  assert.equal(game.pivot.state, 1);
  if (id === 103) {
    const edge = onBridge(id);
    edge.enemy.jitterX = 0.12;
    for (let i = 0; i < 120 && edge.enemy.gx < 1.96; i++) edge.game.updateEnemies(1 / 60);
    assert.equal(edge.enemy.wpIdx, 1);
    assert.ok(edge.enemy.gx >= 1.96);
    assert.equal(edge.game.togglePivot(), false, '103 committed at the 98% boundary');
    for (let i = 0; i < 120 && enemy.wpIdx === 2; i++) game.updateEnemies(1 / 60);
    assert.equal(enemy.wpIdx, 3);
    assert.equal(game.togglePivot(), false);
  }
  for (let i = 0; i < 240 && game.isPivotSeamOccupied(); i++) game.updateEnemies(1 / 60);
  assert.ok(game.togglePivot());
  const previousIndex = enemy.wpIdx;
  game.updateEnemies(1 / 60);
  assert.ok(enemy.wpIdx >= previousIndex);
  for (const type of ['bat', 'slime']) {
    const sample = onBridge(id, type);
    Object.assign(sample.enemy, { gx: id === 101 ? 4.5 : 2, gy: 5, wpIdx: id === 101 ? 1 : 3, dead: type === 'slime' });
    assert.ok(sample.game.togglePivot());
  }
}

try {
  let cases = 0;
  for (const { id } of ALL_STAGES) {
    for (const speed of [1, 2]) {
      for (let seed = 1; seed <= 7; seed++) {
        runDefeat(id, speed, seed);
        cases++;
      }
    }
  }
  assert.equal(cases, 98);
  console.log('PASS: 98 defeat/restart simulations across 7 stages');
  for (const type of ['slime', 'bat']) fatalHit(type);
  console.log('PASS: lethal ground and flying hits, projectile suppression');
  for (const id of [101, 103]) testPivot(id);
  console.log('PASS: 101/103 junction, occupancy, release and dead/flying exclusions');
} finally {
  Math.random = originalRandom;
}
