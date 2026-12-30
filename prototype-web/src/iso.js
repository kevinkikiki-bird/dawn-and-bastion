import { GRID_SIZE } from './config.js';

export const TILE_W = 72;
export const TILE_H = 36;
export const UNIT_Z = 24;

export function gridToScreen(gx, gy, gz, cam, viewW, viewH) {
  const halfGrid = GRID_SIZE - 1;
  const isoX = (gx - gy) * (TILE_W * 0.5);
  const isoY = (gx + gy - halfGrid) * (TILE_H * 0.5) - gz * UNIT_Z;

  return {
    x: viewW * 0.5 + (isoX + cam.x) * cam.zoom,
    y: viewH * 0.48 + (isoY + cam.y) * cam.zoom
  };
}

export function screenToWorldGridApprox(sx, sy, gz, cam, viewW, viewH) {
  const halfGrid = GRID_SIZE - 1;
  const isoX = (sx - viewW * 0.5) / cam.zoom - cam.x;
  const isoY = (sy - viewH * 0.48) / cam.zoom - cam.y + gz * UNIT_Z;

  const a = isoX / (TILE_W * 0.5); // gx - gy
  const b = isoY / (TILE_H * 0.5) + halfGrid; // gx + gy

  return {
    gx: (a + b) * 0.5,
    gy: (b - a) * 0.5
  };
}

/**
 * Exact front-to-back 2.5D tile top-face picking so elevated tiles pick accurately under cursor.
 */
export function pickTileAtScreen(sx, sy, grid, cam, viewW, viewH) {
  const hw = (TILE_W * 0.5) * cam.zoom;
  const hh = (TILE_H * 0.5) * cam.zoom;

  const tiles = [];
  for (let gy = 0; gy < GRID_SIZE; gy++) {
    for (let gx = 0; gx < GRID_SIZE; gx++) {
      tiles.push(grid[gy][gx]);
    }
  }
  // Front-to-back order (highest gx + gy + height first)
  tiles.sort((a, b) => (b.gx + b.gy + b.height * 0.2) - (a.gx + a.gy + a.height * 0.2));

  for (const tile of tiles) {
    const center = gridToScreen(tile.gx, tile.gy, tile.height, cam, viewW, viewH);
    const dx = Math.abs(sx - center.x);
    const dy = Math.abs(sy - center.y);
    if (dx / hw + dy / hh <= 1.02) {
      return { gx: tile.gx, gy: tile.gy };
    }
  }
  return null;
}

/**
 * Draws a 2.5D isometric block centered on (gx, gy) spanning footprint [sizeX, sizeY]
 * from base elevation z0 up to z0 + thickness.
 */
export function drawIsoBox(ctx, cam, viewW, viewH, gx, gy, z0, sizeX, sizeY, thickness, colors) {
  const hx = sizeX * 0.5;
  const hy = sizeY * 0.5;

  // Top 4 corners: North (gx-hx, gy-hy), East (gx+hx, gy-hy), South (gx+hx, gy+hy), West (gx-hx, gy+hy)
  const zTop = z0 + thickness;
  const topN = gridToScreen(gx - hx, gy - hy, zTop, cam, viewW, viewH);
  const topE = gridToScreen(gx + hx, gy - hy, zTop, cam, viewW, viewH);
  const topS = gridToScreen(gx + hx, gy + hy, zTop, cam, viewW, viewH);
  const topW = gridToScreen(gx - hx, gy + hy, zTop, cam, viewW, viewH);

  const botE = gridToScreen(gx + hx, gy - hy, z0, cam, viewW, viewH);
  const botS = gridToScreen(gx + hx, gy + hy, z0, cam, viewW, viewH);
  const botW = gridToScreen(gx - hx, gy + hy, z0, cam, viewW, viewH);

  // Left visible face (West -> South)
  if (thickness > 0 && colors.left) {
    ctx.fillStyle = colors.left;
    ctx.beginPath();
    ctx.moveTo(topW.x, topW.y);
    ctx.lineTo(topS.x, topS.y);
    ctx.lineTo(botS.x, botS.y);
    ctx.lineTo(botW.x, botW.y);
    ctx.closePath();
    ctx.fill();
  }

  // Right visible face (South -> East)
  if (thickness > 0 && colors.right) {
    ctx.fillStyle = colors.right;
    ctx.beginPath();
    ctx.moveTo(topS.x, topS.y);
    ctx.lineTo(topE.x, topE.y);
    ctx.lineTo(botE.x, botE.y);
    ctx.lineTo(botS.x, botS.y);
    ctx.closePath();
    ctx.fill();
  }

  // Top diamond face
  ctx.fillStyle = colors.top;
  ctx.beginPath();
  ctx.moveTo(topN.x, topN.y);
  ctx.lineTo(topE.x, topE.y);
  ctx.lineTo(topS.x, topS.y);
  ctx.lineTo(topW.x, topW.y);
  ctx.closePath();
  ctx.fill();

  if (colors.stroke) {
    ctx.strokeStyle = colors.stroke;
    ctx.lineWidth = Math.max(1, 1.1 * cam.zoom);
    ctx.stroke();
  }
}

/**
 * Draws a 4-sided pyramid roof centered at (gx, gy) starting at base z0 with height roofH.
 */
export function drawIsoPyramid(ctx, cam, viewW, viewH, gx, gy, z0, size, roofH, colors) {
  const h = size * 0.5;
  const apex = gridToScreen(gx, gy, z0 + roofH, cam, viewW, viewH);
  const pN = gridToScreen(gx - h, gy - h, z0, cam, viewW, viewH);
  const pE = gridToScreen(gx + h, gy - h, z0, cam, viewW, viewH);
  const pS = gridToScreen(gx + h, gy + h, z0, cam, viewW, viewH);
  const pW = gridToScreen(gx - h, gy + h, z0, cam, viewW, viewH);

  // Back-left & back-right (for completeness when tall)
  ctx.fillStyle = colors.left;
  ctx.beginPath();
  ctx.moveTo(apex.x, apex.y);
  ctx.lineTo(pN.x, pN.y);
  ctx.lineTo(pW.x, pW.y);
  ctx.closePath();
  ctx.fill();

  ctx.fillStyle = colors.right;
  ctx.beginPath();
  ctx.moveTo(apex.x, apex.y);
  ctx.lineTo(pE.x, pE.y);
  ctx.lineTo(pN.x, pN.y);
  ctx.closePath();
  ctx.fill();

  // Front-left face (West -> South -> Apex)
  ctx.fillStyle = colors.frontLeft || colors.left;
  ctx.beginPath();
  ctx.moveTo(apex.x, apex.y);
  ctx.lineTo(pW.x, pW.y);
  ctx.lineTo(pS.x, pS.y);
  ctx.closePath();
  ctx.fill();

  // Front-right face (South -> East -> Apex)
  ctx.fillStyle = colors.frontRight || colors.right;
  ctx.beginPath();
  ctx.moveTo(apex.x, apex.y);
  ctx.lineTo(pS.x, pS.y);
  ctx.lineTo(pE.x, pE.y);
  ctx.closePath();
  ctx.fill();
}

export function drawTileDiamondOutline(ctx, cam, viewW, viewH, gx, gy, gz, scale, strokeStyle, fillStyle = null, lineWidth = 2) {
  const h = scale * 0.5;
  const pN = gridToScreen(gx - h, gy - h, gz, cam, viewW, viewH);
  const pE = gridToScreen(gx + h, gy - h, gz, cam, viewW, viewH);
  const pS = gridToScreen(gx + h, gy + h, gz, cam, viewW, viewH);
  const pW = gridToScreen(gx - h, gy + h, gz, cam, viewW, viewH);

  ctx.beginPath();
  ctx.moveTo(pN.x, pN.y);
  ctx.lineTo(pE.x, pE.y);
  ctx.lineTo(pS.x, pS.y);
  ctx.lineTo(pW.x, pW.y);
  ctx.closePath();

  if (fillStyle) {
    ctx.fillStyle = fillStyle;
    ctx.fill();
  }
  if (strokeStyle) {
    ctx.strokeStyle = strokeStyle;
    ctx.lineWidth = lineWidth * cam.zoom;
    ctx.stroke();
  }
}
