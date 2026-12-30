/**
 * [Legacy v1.0 Archive]
 * Early free-grid BFS flow-field pathfinder retained for historical reference.
 * Not imported by the v1.2 fixed-pad & waypoint prototype (`src/main.js` / `src/game.js`),
 * where `CORE_POS` moved to per-stage `stage.corePos` in `src/config.js`.
 */
import { GRID_SIZE, CORE_POS, TILE } from './config.js';

const DIRS = [
  { dx: 1, dy: 0 },
  { dx: -1, dy: 0 },
  { dx: 0, dy: 1 },
  { dx: 0, dy: -1 }
];

export function isInside(gx, gy) {
  return gx >= 0 && gy >= 0 && gx < GRID_SIZE && gy < GRID_SIZE;
}

export function isTileWalkable(tile, blockedOverride = null) {
  if (!tile) return false;
  if (blockedOverride && blockedOverride.gx === tile.gx && blockedOverride.gy === tile.gy) {
    return false;
  }
  if (tile.type === TILE.WATER || tile.type === TILE.TREE) return false;
  if (tile.building) return false;
  return true;
}

export function computeFlowField(grid, blockedOverride = null) {
  const dist = Array.from({ length: GRID_SIZE }, () => Array(GRID_SIZE).fill(Infinity));
  const queue = [];

  dist[CORE_POS.gy][CORE_POS.gx] = 0;
  queue.push({ gx: CORE_POS.gx, gy: CORE_POS.gy });

  let head = 0;
  while (head < queue.length) {
    const cur = queue[head++];
    const nextDist = dist[cur.gy][cur.gx] + 1;

    for (const { dx, dy } of DIRS) {
      const nx = cur.gx + dx;
      const ny = cur.gy + dy;
      if (!isInside(nx, ny)) continue;
      if (dist[ny][nx] <= nextDist) continue;
      const tile = grid[ny][nx];
      if (!isTileWalkable(tile, blockedOverride) && !(nx === CORE_POS.gx && ny === CORE_POS.gy)) {
        continue;
      }
      dist[ny][nx] = nextDist;
      queue.push({ gx: nx, gy: ny });
    }
  }

  return dist;
}

/**
 * Validates that placing an obstacle at (gx, gy) leaves at least one valid path
 * from every spawn point to the Crystal Core, and neither overlaps nor traps any ground enemy
 * (including the enemy's current sub-tile target step!).
 */
export function canBlockTile(grid, spawnPoints, enemies, gx, gy) {
  const dist = computeFlowField(grid, { gx, gy });
  for (const sp of spawnPoints) {
    if (!Number.isFinite(dist[sp.gy][sp.gx])) {
      return false;
    }
  }
  for (const enemy of enemies) {
    if (enemy.flying || enemy.dead) continue;
    const ex = Math.round(enemy.gx);
    const ey = Math.round(enemy.gy);
    const tx = Math.round(enemy.targetGx ?? enemy.gx);
    const ty = Math.round(enemy.targetGy ?? enemy.gy);
    if ((ex === gx && ey === gy) || (tx === gx && ty === gy)) return false;
    if (isInside(ex, ey) && !Number.isFinite(dist[ey][ex])) {
      return false;
    }
  }
  return true;
}

export function tracePathFromSpawn(dist, startGx, startGy) {
  if (!isInside(startGx, startGy) || !Number.isFinite(dist[startGy][startGx])) {
    return [];
  }
  const path = [{ gx: startGx, gy: startGy }];
  let cx = startGx;
  let cy = startGy;
  let guard = 0;

  while ((cx !== CORE_POS.gx || cy !== CORE_POS.gy) && guard++ < 150) {
    let bestX = cx;
    let bestY = cy;
    let bestVal = dist[cy][cx];
    let bestEuclid = Infinity;

    for (const { dx, dy } of DIRS) {
      const nx = cx + dx;
      const ny = cy + dy;
      if (!isInside(nx, ny)) continue;
      const val = dist[ny][nx];
      const euclid = Math.hypot(nx - CORE_POS.gx, ny - CORE_POS.gy);
      if (val < bestVal || (val === bestVal && val < Infinity && euclid < bestEuclid)) {
        bestVal = val;
        bestEuclid = euclid;
        bestX = nx;
        bestY = ny;
      }
    }

    if (bestX === cx && bestY === cy) break;
    cx = bestX;
    cy = bestY;
    path.push({ gx: cx, gy: cy });
  }
  return path;
}
