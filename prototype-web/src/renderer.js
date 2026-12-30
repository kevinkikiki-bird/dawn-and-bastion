import { GRID_SIZE, TILE, BUILDINGS } from './config.js';
import {
  gridToScreen,
  drawIsoBox,
  drawIsoPyramid,
  drawTileDiamondOutline
} from './iso.js';

export class WorldRenderer {
  constructor(canvas) {
    this.canvas = canvas;
    this.ctx = canvas.getContext('2d');
  }

  render(game) {
    const ctx = this.ctx;
    const dpr = window.devicePixelRatio || 1;
    const viewW = this.canvas.width / dpr;
    const viewH = this.canvas.height / dpr;
    const isMonument = game.stage.mode === 'monument';

    ctx.save();
    ctx.scale(dpr, dpr);

    // 1. Sky / Sea Backdrop (Monument dreamscape vs Classic turquoise sea)
    this.drawBackdrop(ctx, viewW, viewH, game, isMonument);

    const cam = {
      x: game.cam.x + game.shakeOffset.x,
      y: game.cam.y + game.shakeOffset.y,
      zoom: game.cam.zoom
    };

    // 2. Mist / Lagoon Halo beneath structure
    this.drawBaseHalo(ctx, cam, viewW, viewH, game, isMonument);

    // 3. Glider track rails (drawn behind/between monument blocks)
    if (game.gliders.length) {
      this.drawGliderTracks(ctx, cam, viewW, viewH, game);
    }

    // 4. Base 2.5D terrain / Monument Valley architecture blocks
    const orderedTiles = [];
    for (let gy = 0; gy < GRID_SIZE; gy++) {
      for (let gx = 0; gx < GRID_SIZE; gx++) {
        orderedTiles.push(game.grid[gy][gx]);
      }
    }
    orderedTiles.sort((a, b) => (a.gx + a.gy) - (b.gx + b.gy));

    for (const tile of orderedTiles) {
      if (tile.type === TILE.WATER) continue;
      this.drawTerrainTile(ctx, cam, viewW, viewH, tile, game, isMonument);
    }

    // 5. Penrose Optical-Illusion Bridge & Shimmering Seam (when aligned!)
    if (game.pivot && game.pivot.isIllusion) {
      this.drawPenroseIllusionBridge(ctx, cam, viewW, viewH, game);
    }

    // 6. Gentle directional pulse along active roads during Day
    if (game.phase === 'day') {
      this.drawSubtleRoadFlow(ctx, cam, viewW, viewH, game, isMonument);
    }

    // 7. Ground selection & tower range indicators
    this.drawGroundIndicators(ctx, cam, viewW, viewH, game);

    // 8. Depth-sorted 2.5D Core, Crank Wheels, Glider Platforms, Buildings, Enemies, Projectiles
    const renderables = [];

    for (const tile of orderedTiles) {
      if (tile.type === TILE.WATER) continue;

      if (tile.type === TILE.CORE) {
        renderables.push({
          depth: tile.gx + tile.gy + 0.15,
          draw: () => this.drawCrystalCore(ctx, cam, viewW, viewH, tile, game)
        });
      } else if (tile.type === TILE.SPAWN) {
        renderables.push({
          depth: tile.gx + tile.gy + 0.05,
          draw: () => this.drawSpawnPortal(ctx, cam, viewW, viewH, tile, game.time)
        });
      }

      // Static pad buildings (buildings riding an animated glider draw on the glider itself!)
      if (tile.building && !tile.gliderId) {
        renderables.push({
          depth: tile.gx + tile.gy + 0.12,
          draw: () => this.drawBuildingAt(ctx, cam, viewW, viewH, tile.gx, tile.gy, tile.height, tile.building, game, false, !!tile.highGround)
        });
      }
    }

    // Animated Gliding Monument Platforms (+ any tower riding on them!)
    for (const gl of game.gliders) {
      renderables.push({
        depth: gl.visGx + gl.visGy + 0.13,
        draw: () => this.drawGliderPlatform(ctx, cam, viewW, viewH, gl, game)
      });
    }

    // Monument 4-Spoke Crank Valve & Rotating Bridge Block!
    if (game.pivot) {
      const cp = game.pivot.crankPos;
      renderables.push({
        depth: cp.gx + cp.gy + 0.2,
        draw: () => this.drawMonumentCrank(ctx, cam, viewW, viewH, game)
      });
      if (!game.pivot.isIllusion) {
        const bp = game.pivot.bridgePos;
        renderables.push({
          depth: bp.gx + bp.gy + 0.11,
          draw: () => this.drawRotatingBridgeBlock(ctx, cam, viewW, viewH, game)
        });
      }
    }

    // Ghost preview on hovered empty pad
    if (game.hoverTile && game.selectedTool && !game.starfallArmed) {
      const ht = game.grid[game.hoverTile.gy]?.[game.hoverTile.gx];
      if (ht && ht.type === TILE.PAD && !ht.building) {
        renderables.push({
          depth: ht.gx + ht.gy + 0.14,
          draw: () => {
            ctx.save();
            ctx.globalAlpha = 0.6;
            this.drawBuildingAt(
              ctx,
              cam,
              viewW,
              viewH,
              ht.gx,
              ht.gy,
              ht.height,
              { type: game.selectedTool, level: 1, recoil: 0, angle: 0 },
              game,
              true,
              !!ht.highGround
            );
            ctx.restore();
          }
        });
      }
    }

    for (const enemy of game.enemies) {
      if (enemy.dead) continue;
      renderables.push({
        depth: enemy.gx + enemy.gy + (enemy.flying ? 0.58 : 0.22),
        draw: () => this.drawEnemy(ctx, cam, viewW, viewH, enemy, game.time)
      });
    }

    for (const proj of game.projectiles) {
      renderables.push({
        depth: proj.gx + proj.gy + 0.62,
        draw: () => this.drawProjectile(ctx, cam, viewW, viewH, proj)
      });
    }

    renderables.sort((a, b) => a.depth - b.depth);
    for (const item of renderables) {
      item.draw();
    }

    // 9. Beams, strikes, particles, night glow & crisp floating gold numbers
    this.drawBeamsAndStrikes(ctx, cam, viewW, viewH, game);
    this.drawParticles(ctx, cam, viewW, viewH, game);
    this.drawAtmosphereOverlay(ctx, cam, viewW, viewH, game);
    this.drawFloatingTexts(ctx, cam, viewW, viewH, game);

    ctx.restore();
  }

  drawBackdrop(ctx, viewW, viewH, game, isMonument) {
    const n = game.nightBlend;
    const th = game.stage.theme;

    const dTop = th ? th.skyTopDay : [38, 168, 230];
    const dBot = th ? th.skyBotDay : [14, 104, 158];
    const nTop = th ? th.skyTopNight : [9, 17, 44];
    const nBot = th ? th.skyBotNight : [5, 10, 28];

    const topR = Math.round(dTop[0] * (1 - n) + nTop[0] * n);
    const topG = Math.round(dTop[1] * (1 - n) + nTop[1] * n);
    const topB = Math.round(dTop[2] * (1 - n) + nTop[2] * n);

    const botR = Math.round(dBot[0] * (1 - n) + nBot[0] * n);
    const botG = Math.round(dBot[1] * (1 - n) + nBot[1] * n);
    const botB = Math.round(dBot[2] * (1 - n) + nBot[2] * n);

    const grad = ctx.createLinearGradient(0, 0, 0, viewH);
    grad.addColorStop(0, `rgb(${topR},${topG},${topB})`);
    grad.addColorStop(1, `rgb(${botR},${botG},${botB})`);
    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, viewW, viewH);

    // Subtle geometric Monument Valley sacred-geometry background rings in Event Mode!
    if (isMonument) {
      ctx.save();
      ctx.strokeStyle = `rgba(255, 255, 255, ${0.07 - n * 0.03})`;
      ctx.lineWidth = 1.2;
      const cx = viewW * 0.5;
      const cy = viewH * 0.44;
      for (const rad of [230, 340, 450]) {
        ctx.beginPath();
        ctx.arc(cx, cy, rad, 0, Math.PI * 2);
        ctx.stroke();
      }
      ctx.restore();
    }

    if (n > 0.18 || isMonument) {
      const starAlphaBase = isMonument ? Math.max(0.28, n * 0.8) : (n - 0.15) * 0.75;
      ctx.save();
      for (let i = 0; i < 34; i++) {
        const sx = ((i * 197.3) % 1) * viewW;
        const sy = ((i * 83.7) % 1) * (viewH * 0.56);
        const twinkle = 0.4 + 0.6 * Math.sin(game.time * (1.8 + (i % 4) * 0.5) + i * 3.1);
        ctx.fillStyle = `rgba(240, 249, 255, ${starAlphaBase * twinkle})`;
        ctx.beginPath();
        ctx.arc(sx, sy, i % 4 === 0 ? 1.8 : 1.1, 0, Math.PI * 2);
        ctx.fill();
      }
      ctx.restore();
    }

    if (!isMonument) {
      ctx.save();
      for (let i = 0; i < 16; i++) {
        const seed = i * 157.3;
        const wx = ((seed * 11 + game.time * 10 * (i % 2 === 0 ? 1 : -0.6)) % (viewW + 160) + (viewW + 160)) % (viewW + 160) - 80;
        const wy = ((i + 0.5) / 16) * viewH;
        const alpha = (0.1 - n * 0.04) * (0.6 + 0.4 * Math.sin(game.time * 1.8 + i));
        ctx.strokeStyle = `rgba(255, 255, 255, ${Math.max(0.02, alpha)})`;
        ctx.lineWidth = 1.6;
        ctx.beginPath();
        ctx.moveTo(wx - 20, wy);
        ctx.quadraticCurveTo(wx, wy - 3.5, wx + 20, wy);
        ctx.stroke();
      }
      ctx.restore();
    }
  }

  drawBaseHalo(ctx, cam, viewW, viewH, game, isMonument) {
    const center = gridToScreen(5, 5, isMonument ? -0.9 : -0.5, cam, viewW, viewH);
    const rx = 420 * cam.zoom;
    const ry = 225 * cam.zoom;
    const n = game.nightBlend;

    ctx.save();
    ctx.translate(center.x, center.y);
    ctx.scale(1, ry / rx);
    const grad = ctx.createRadialGradient(0, 0, rx * 0.22, 0, 0, rx);
    if (isMonument) {
      grad.addColorStop(0, game.stage.theme?.mistColor || 'rgba(255, 255, 255, 0.24)');
      grad.addColorStop(1, 'rgba(0, 0, 0, 0)');
    } else {
      grad.addColorStop(0, n > 0.5 ? 'rgba(56, 189, 248, 0.16)' : 'rgba(125, 211, 252, 0.42)');
      grad.addColorStop(0.7, n > 0.5 ? 'rgba(14, 116, 144, 0.08)' : 'rgba(56, 189, 248, 0.18)');
      grad.addColorStop(1, 'rgba(0, 0, 0, 0)');
    }
    ctx.fillStyle = grad;
    ctx.beginPath();
    ctx.arc(0, 0, rx, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  drawTerrainTile(ctx, cam, viewW, viewH, tile, game, isMonument) {
    const subtleAlt = (tile.gx + tile.gy) % 2 === 0;
    const th = game.stage.theme;

    const frontLeftExposed = tile.gy === GRID_SIZE - 1 || game.grid[tile.gy + 1]?.[tile.gx]?.type === TILE.WATER;
    const frontRightExposed = tile.gx === GRID_SIZE - 1 || game.grid[tile.gy]?.[tile.gx + 1]?.type === TILE.WATER;

    if (isMonument) {
      // Tall slender Monument Valley architectural columns plunging into clouds!
      if (frontLeftExposed || frontRightExposed || tile.height > 0.85) {
        const colBottom = frontLeftExposed || frontRightExposed ? -1.45 : 0.35;
        drawIsoBox(ctx, cam, viewW, viewH, tile.gx, tile.gy, colBottom, 0.84, 0.84, tile.height - colBottom - 0.18, {
          top: th.wallTop,
          left: th.pillarLeft,
          right: th.pillarRight
        });

        // Carved hollow dark arch window on exposed tall monument walls!
        if ((frontLeftExposed || frontRightExposed) && (tile.gx + tile.gy) % 2 === 0) {
          const faceGx = frontLeftExposed ? tile.gx : tile.gx + 0.43;
          const faceGy = frontLeftExposed ? tile.gy + 0.43 : tile.gy;
          const archTop = gridToScreen(faceGx, faceGy, tile.height - 0.45, cam, viewW, viewH);
          const archBot = gridToScreen(faceGx, faceGy, tile.height - 1.05, cam, viewW, viewH);
          ctx.strokeStyle = 'rgba(15, 23, 42, 0.48)';
          ctx.lineWidth = 5.5 * cam.zoom;
          ctx.lineCap = 'round';
          ctx.beginPath();
          ctx.moveTo(archTop.x, archTop.y);
          ctx.lineTo(archBot.x, archBot.y);
          ctx.stroke();
        }
      }

      let colors;
      if (tile.type === TILE.CORE) {
        colors = { top: '#fde68a', left: '#d97706', right: '#b45309', stroke: 'rgba(251, 191, 36, 0.5)' };
      } else if (tile.type === TILE.ROAD || tile.type === TILE.SPAWN) {
        colors = {
          top: subtleAlt ? th.roadTopA : th.roadTopB,
          left: th.roadLeft,
          right: th.roadRight,
          stroke: 'rgba(255, 255, 255, 0.22)'
        };
      } else if (tile.type === TILE.AQUEDUCT) {
        const active = game.isAqueductActive();
        colors = {
          top: active ? '#67e8f9' : '#334155',
          left: th.wallLeft,
          right: th.wallRight,
          stroke: active ? 'rgba(165, 243, 252, 0.8)' : null
        };
      } else {
        colors = {
          top: th.wallTop,
          left: th.wallLeft,
          right: th.wallRight,
          stroke: 'rgba(255, 255, 255, 0.1)'
        };
      }

      drawIsoBox(ctx, cam, viewW, viewH, tile.gx, tile.gy, tile.height - 0.26, 1, 1, 0.26, colors);

      // Animated starlight sparkles along active Aqueduct!
      if (tile.type === TILE.AQUEDUCT && game.isAqueductActive()) {
        const pulse = 0.5 + 0.5 * Math.sin(game.time * 5 + tile.gx + tile.gy);
        const pt = gridToScreen(tile.gx, tile.gy, tile.height + 0.03, cam, viewW, viewH);
        ctx.fillStyle = `rgba(254, 240, 138, ${0.45 + 0.45 * pulse})`;
        ctx.beginPath();
        ctx.ellipse(pt.x, pt.y, 7 * cam.zoom, 3.5 * cam.zoom, 0, 0, Math.PI * 2);
        ctx.fill();
      }

      // Draw miniature Monument Escher stairs when an elevated road meets a lower road!
      if (tile.type === TILE.ROAD && tile.height > 0.65) {
        const southNeighbor = game.grid[tile.gy + 1]?.[tile.gx];
        if (southNeighbor && southNeighbor.type === TILE.ROAD && southNeighbor.height < tile.height - 0.1) {
          for (let s = 1; s <= 3; s++) {
            const frac = s / 4;
            const sz = tile.height - (tile.height - southNeighbor.height) * frac;
            drawIsoBox(ctx, cam, viewW, viewH, tile.gx, tile.gy + 0.35 + frac * 0.25, sz - 0.08, 0.72, 0.16, 0.08, {
              top: '#ffffff',
              left: th.roadLeft,
              right: th.roadRight
            });
          }
        }
      }
    } else {
      // Classic Normal Mode: Serene Emerald Island + Warm Sandstone Road
      if (frontLeftExposed || frontRightExposed) {
        drawIsoBox(ctx, cam, viewW, viewH, tile.gx, tile.gy, -0.78, 1, 1, 0.54, {
          top: '#475569',
          left: frontLeftExposed ? '#475569' : null,
          right: frontRightExposed ? '#334155' : null
        });
      }

      let colors;
      if (tile.type === TILE.CORE) {
        colors = { top: '#fde68a', left: '#b45309', right: '#92400e', stroke: 'rgba(251, 191, 36, 0.45)' };
      } else if (tile.type === TILE.ROAD || tile.type === TILE.SPAWN) {
        colors = {
          top: subtleAlt ? '#dfd8cc' : '#d5cec0',
          left: '#78716c',
          right: '#57534e',
          stroke: 'rgba(120, 113, 108, 0.22)'
        };
      } else {
        colors = {
          top: subtleAlt ? '#68a814' : '#619e12',
          left: '#8f5530',
          right: '#704020',
          stroke: null
        };
      }

      drawIsoBox(ctx, cam, viewW, viewH, tile.gx, tile.gy, -0.24, 1, 1, tile.height + 0.24, colors);
    }

    // Strategic Build Pad plinth (static pads; glider pads render via drawGliderPlatform!)
    if (tile.type === TILE.PAD && !tile.building && !tile.gliderId) {
      const canAfford = game.selectedTool && game.gold >= (BUILDINGS[game.selectedTool]?.cost || 999);
      const aqBuff = tile.aqueductBuff && game.isAqueductActive();
      const pulse = 0.55 + 0.25 * Math.sin(game.time * 2.6 + tile.gx + tile.gy);

      drawIsoBox(ctx, cam, viewW, viewH, tile.gx, tile.gy, tile.height, 0.76, 0.76, 0.05, {
        top: aqBuff ? '#a5f3fc' : tile.highGround ? '#fef3c7' : '#cbd5e1',
        left: aqBuff ? '#06b6d4' : '#94a3b8',
        right: aqBuff ? '#0891b2' : '#64748b',
        stroke: canAfford ? `rgba(250, 204, 21, ${pulse})` : 'rgba(255, 255, 255, 0.3)'
      });

      const pt = gridToScreen(tile.gx, tile.gy, tile.height + 0.055, cam, viewW, viewH);
      ctx.fillStyle = aqBuff
        ? '#0891b2'
        : canAfford
          ? 'rgba(234, 179, 8, 0.85)'
          : 'rgba(100, 116, 139, 0.65)';
      ctx.beginPath();
      ctx.ellipse(pt.x, pt.y, 5.5 * cam.zoom, 2.8 * cam.zoom, 0, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  /**
   * Draws Monument Valley Glider Track Rails & clickable destination anchor rings!
   */
  drawGliderTracks(ctx, cam, viewW, viewH, game) {
    ctx.save();
    for (const gl of game.gliders) {
      const a = gridToScreen(gl.posA.gx, gl.posA.gy, gl.posA.gz - 0.04, cam, viewW, viewH);
      const b = gridToScreen(gl.posB.gx, gl.posB.gy, gl.posB.gz - 0.04, cam, viewW, viewH);

      // Glowing suspension track beam across chasm
      ctx.strokeStyle = 'rgba(253, 224, 71, 0.45)';
      ctx.lineWidth = 4 * cam.zoom;
      ctx.setLineDash([8 * cam.zoom, 6 * cam.zoom]);
      ctx.beginPath();
      ctx.moveTo(a.x, a.y);
      ctx.lineTo(b.x, b.y);
      ctx.stroke();
      ctx.setLineDash([]);

      // Clickable empty anchor target at the opposite end!
      const dest = gl.atB ? gl.posA : gl.posB;
      const pulse = 0.65 + 0.35 * Math.sin(game.time * 4);
      drawTileDiamondOutline(
        ctx,
        cam,
        viewW,
        viewH,
        dest.gx,
        dest.gy,
        dest.gz + 0.02,
        0.78,
        `rgba(56, 189, 248, ${pulse})`,
        'rgba(56, 189, 248, 0.16)',
        2.2
      );
    }
    ctx.restore();
  }

  drawGliderPlatform(ctx, cam, viewW, viewH, gl, game) {
    const bob = Math.sin(game.time * 3.2) * 0.025;
    const z = gl.visGz + bob;

    // Gilded levitating Monument Platform block
    drawIsoBox(ctx, cam, viewW, viewH, gl.visGx, gl.visGy, z - 0.14, 0.86, 0.86, 0.18, {
      top: '#fef9c3',
      left: '#38bdf8',
      right: '#0284c7',
      stroke: '#fde047'
    });

    if (gl.building) {
      const high = (gl.atB ? gl.posB.highGround : gl.posA.highGround);
      this.drawBuildingAt(ctx, cam, viewW, viewH, gl.visGx, gl.visGy, z + 0.04, gl.building, game, false, !!high);
    } else {
      const pt = gridToScreen(gl.visGx, gl.visGy, z + 0.05, cam, viewW, viewH);
      ctx.fillStyle = '#0284c7';
      ctx.beginPath();
      ctx.ellipse(pt.x, pt.y, 6 * cam.zoom, 3 * cam.zoom, 0, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  /**
   * Draws Monument Valley's iconic 4-Spoke Golden Crank Wheel!
   */
  drawMonumentCrank(ctx, cam, viewW, viewH, game) {
    const cp = game.pivot.crankPos;
    const isIllusion = !!game.pivot.isIllusion;

    // Slender crank pedestal
    drawIsoBox(ctx, cam, viewW, viewH, cp.gx, cp.gy, cp.gz - 0.4, 0.48, 0.48, 0.46, {
      top: '#fef3c7',
      left: isIllusion ? '#c084fc' : '#f59e0b',
      right: isIllusion ? '#7e22ce' : '#b45309'
    });

    const hub = gridToScreen(cp.gx, cp.gy, cp.gz + 0.34, cam, viewW, viewH);
    const r = 15 * cam.zoom;
    const pulse = 0.55 + 0.45 * Math.sin(game.time * 3.5);

    // Subtle interactive halo ring
    ctx.save();
    ctx.translate(hub.x, hub.y);
    ctx.strokeStyle = isIllusion
      ? `rgba(240, 171, 252, ${0.45 + 0.4 * pulse})`
      : `rgba(253, 224, 71, ${0.45 + 0.4 * pulse})`;
    ctx.lineWidth = 1.8 * cam.zoom;
    ctx.beginPath();
    ctx.arc(0, 0, r * 1.32, 0, Math.PI * 2);
    ctx.stroke();

    // Smoothly animated 4-spoke crank wheel with 4 end knobs!
    ctx.rotate(game.pivot.visAngle);
    ctx.strokeStyle = '#fde047';
    ctx.lineWidth = 3 * cam.zoom;
    for (let i = 0; i < 4; i++) {
      ctx.rotate(Math.PI * 0.5);
      ctx.beginPath();
      ctx.moveTo(0, 0);
      ctx.lineTo(r, 0);
      ctx.stroke();

      ctx.fillStyle = isIllusion ? '#f5d0fe' : '#fffbeb';
      ctx.strokeStyle = '#d97706';
      ctx.lineWidth = 1.4 * cam.zoom;
      ctx.beginPath();
      ctx.arc(r, 0, 3.4 * cam.zoom, 0, Math.PI * 2);
      ctx.fill();
      ctx.stroke();
      ctx.strokeStyle = '#fde047';
      ctx.lineWidth = 3 * cam.zoom;
    }

    ctx.fillStyle = '#f59e0b';
    ctx.beginPath();
    ctx.arc(0, 0, 4.5 * cam.zoom, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  drawRotatingBridgeBlock(ctx, cam, viewW, viewH, game) {
    const bp = game.pivot.bridgePos;
    const connected = game.pivot.state === 1;
    // State 1 bridges East-West road (4,5)&(5,5); State 0 rotates perpendicular as an ornamental divider!
    if (connected) {
      drawIsoBox(ctx, cam, viewW, viewH, bp.gx + 0.5, bp.gy, bp.gz - 0.2, 2.0, 0.92, 0.22, {
        top: '#fef08a',
        left: '#f59e0b',
        right: '#d97706',
        stroke: '#fffbeb'
      });
    } else {
      drawIsoBox(ctx, cam, viewW, viewH, bp.gx + 0.5, bp.gy, bp.gz - 0.1, 0.52, 1.4, 0.36, {
        top: '#fde68a',
        left: '#d97706',
        right: '#92400e',
        stroke: 'rgba(255,255,255,0.4)'
      });
    }
  }

  /**
   * Draws the Penrose Optical-Illusion Impossible Bridge connecting low cliff to z=1.34 Sky Promenade!
   */
  drawPenroseIllusionBridge(ctx, cam, viewW, viewH, game) {
    const pv = game.pivot;
    const aligned = pv.state === 1;
    const fromPt = gridToScreen(pv.seamFrom.gx, pv.seamFrom.gy, pv.seamFrom.gz + 0.04, cam, viewW, viewH);
    const toPt = gridToScreen(pv.seamTo.gx, pv.seamTo.gy, pv.seamTo.gz + 0.04, cam, viewW, viewH);

    if (aligned) {
      // Shimmering impossible perspective ribbon seamlessly linking z=0.43 and z=1.34 on screen!
      ctx.save();
      const grad = ctx.createLinearGradient(fromPt.x, fromPt.y, toPt.x, toPt.y);
      grad.addColorStop(0, 'rgba(253, 224, 71, 0.85)');
      grad.addColorStop(0.5, 'rgba(240, 171, 252, 0.92)');
      grad.addColorStop(1, 'rgba(165, 243, 252, 0.88)');

      ctx.strokeStyle = grad;
      ctx.lineWidth = 15 * cam.zoom;
      ctx.lineCap = 'round';
      ctx.beginPath();
      ctx.moveTo(fromPt.x, fromPt.y);
      ctx.lineTo(toPt.x, toPt.y);
      ctx.stroke();

      // Crisp inner white-gold optical alignment seam line
      ctx.strokeStyle = '#ffffff';
      ctx.lineWidth = 2.4 * cam.zoom;
      ctx.setLineDash([6 * cam.zoom, 5 * cam.zoom]);
      ctx.lineDashOffset = -game.time * 24 * cam.zoom;
      ctx.beginPath();
      ctx.moveTo(fromPt.x, fromPt.y);
      ctx.lineTo(toPt.x, toPt.y);
      ctx.stroke();
      ctx.restore();
    } else {
      // Disconnected floating prism keystone shifted out of perspective alignment
      drawIsoBox(ctx, cam, viewW, viewH, pv.bridgePos.gx, pv.bridgePos.gy, pv.bridgePos.gz + 0.35, 0.65, 0.65, 0.25, {
        top: '#e9d5ff',
        left: '#a855f7',
        right: '#6b21a8'
      });
    }
  }

  drawSubtleRoadFlow(ctx, cam, viewW, viewH, game, isMonument) {
    ctx.save();
    for (let l = 0; l < game.expandedLanes.length; l++) {
      const cells = game.expandedLanes[l];
      if (cells.length < 2) continue;
      const headIdx = (game.time * 3.4 + l * 3) % cells.length;
      for (let k = 0; k < 3; k++) {
        const idx = Math.floor((headIdx - k + cells.length) % cells.length);
        const cell = cells[idx];
        const t = game.grid[cell.gy]?.[cell.gx];
        if (!t || t.type === TILE.CORE) continue;
        const z = cell.gz !== undefined ? cell.gz : t.height;
        const pt = gridToScreen(cell.gx, cell.gy, z + 0.03, cam, viewW, viewH);
        const alpha = 0.4 - k * 0.11;
        ctx.fillStyle = isMonument ? `rgba(244, 63, 94, ${alpha})` : `rgba(250, 204, 21, ${alpha})`;
        ctx.beginPath();
        ctx.ellipse(pt.x, pt.y, (5.2 - k) * cam.zoom, (2.6 - k * 0.5) * cam.zoom, 0, 0, Math.PI * 2);
        ctx.fill();
      }
    }
    ctx.restore();
  }

  drawGroundIndicators(ctx, cam, viewW, viewH, game) {
    if (game.selectedTile) {
      const st = game.grid[game.selectedTile.gy]?.[game.selectedTile.gx];
      if (st?.building) {
        drawTileDiamondOutline(
          ctx,
          cam,
          viewW,
          viewH,
          st.gx,
          st.gy,
          st.height + 0.06,
          0.9,
          '#fbbf24',
          'rgba(251, 191, 36, 0.18)',
          2.4
        );
        const effRange = game.getEffectiveTowerRange(st);
        if (effRange > 0) {
          this.drawIsoRangeCircle(ctx, cam, viewW, viewH, st.gx, st.gy, st.height + 0.05, effRange, 'rgba(56, 189, 248, 0.75)', 'rgba(56, 189, 248, 0.08)');
        }
      }
    }

    if (game.hoverTile) {
      const ht = game.grid[game.hoverTile.gy]?.[game.hoverTile.gx];
      if (!ht || ht.type === TILE.WATER) return;

      if (game.starfallArmed) {
        this.drawIsoRangeCircle(
          ctx,
          cam,
          viewW,
          viewH,
          ht.gx,
          ht.gy,
          ht.height + 0.06,
          2.2,
          '#fde047',
          'rgba(250, 204, 21, 0.22)'
        );
      } else if (ht.type === TILE.PAD && !ht.building && game.selectedTool) {
        const def = BUILDINGS[game.selectedTool];
        const affordable = game.gold >= (def?.cost || 999);
        drawTileDiamondOutline(
          ctx,
          cam,
          viewW,
          viewH,
          ht.gx,
          ht.gy,
          ht.height + 0.06,
          0.86,
          affordable ? '#4ade80' : '#f87171',
          affordable ? 'rgba(74, 222, 128, 0.24)' : 'rgba(248, 113, 113, 0.24)',
          2.2
        );
        if (def?.tiers[0]?.range) {
          const previewRange = def.tiers[0].range * (ht.highGround ? 1.2 : 1.0);
          this.drawIsoRangeCircle(
            ctx,
            cam,
            viewW,
            viewH,
            ht.gx,
            ht.gy,
            ht.height + 0.05,
            previewRange,
            affordable ? 'rgba(74, 222, 128, 0.62)' : 'rgba(248, 113, 113, 0.45)',
            affordable ? 'rgba(74, 222, 128, 0.07)' : null
          );
        }
      } else if (ht.building) {
        drawTileDiamondOutline(
          ctx,
          cam,
          viewW,
          viewH,
          ht.gx,
          ht.gy,
          ht.height + 0.05,
          0.88,
          'rgba(255, 255, 255, 0.78)',
          null,
          1.8
        );
      }
    }
  }

  drawIsoRangeCircle(ctx, cam, viewW, viewH, gx, gy, gz, radiusTiles, stroke, fill) {
    ctx.save();
    ctx.beginPath();
    const steps = 44;
    for (let i = 0; i <= steps; i++) {
      const ang = (i / steps) * Math.PI * 2;
      const px = gx + Math.cos(ang) * radiusTiles;
      const py = gy + Math.sin(ang) * radiusTiles;
      const s = gridToScreen(px, py, gz, cam, viewW, viewH);
      if (i === 0) ctx.moveTo(s.x, s.y);
      else ctx.lineTo(s.x, s.y);
    }
    ctx.closePath();
    if (fill) {
      ctx.fillStyle = fill;
      ctx.fill();
    }
    if (stroke) {
      ctx.strokeStyle = stroke;
      ctx.lineWidth = 1.6 * cam.zoom;
      ctx.setLineDash([6 * cam.zoom, 4 * cam.zoom]);
      ctx.stroke();
    }
    ctx.restore();
  }

  drawCastShadow(ctx, cam, viewW, viewH, gx, gy, gz, rx, ry, nightBlend) {
    const pt = gridToScreen(gx + 0.14, gy + 0.08, gz + 0.015, cam, viewW, viewH);
    const alpha = 0.22 * (1 - nightBlend * 0.45);
    ctx.fillStyle = `rgba(15, 23, 42, ${alpha})`;
    ctx.beginPath();
    ctx.ellipse(pt.x, pt.y, rx * cam.zoom, ry * cam.zoom, -0.2, 0, Math.PI * 2);
    ctx.fill();
  }

  drawSpawnPortal(ctx, cam, viewW, viewH, tile, time) {
    const pt = gridToScreen(tile.gx, tile.gy, tile.height + 0.04, cam, viewW, viewH);
    const r = 14 * cam.zoom;
    const pulse = 0.86 + 0.14 * Math.sin(time * 3.8 + tile.gx);

    ctx.save();
    ctx.translate(pt.x, pt.y);
    ctx.scale(1, 0.5);
    const grad = ctx.createRadialGradient(0, 0, 2, 0, 0, r * 1.4);
    grad.addColorStop(0, 'rgba(244, 63, 94, 0.88)');
    grad.addColorStop(0.65, 'rgba(190, 18, 60, 0.45)');
    grad.addColorStop(1, 'rgba(190, 18, 60, 0)');
    ctx.fillStyle = grad;
    ctx.beginPath();
    ctx.arc(0, 0, r * 1.4 * pulse, 0, Math.PI * 2);
    ctx.fill();

    ctx.strokeStyle = '#fda4af';
    ctx.lineWidth = 2 * cam.zoom;
    ctx.beginPath();
    ctx.arc(0, 0, r * 0.82, 0, Math.PI * 2);
    ctx.stroke();
    ctx.restore();
  }

  drawCrystalCore(ctx, cam, viewW, viewH, tile, game) {
    const z = tile.height;
    this.drawCastShadow(ctx, cam, viewW, viewH, tile.gx, tile.gy, z, 26, 13, game.nightBlend);

    drawIsoBox(ctx, cam, viewW, viewH, tile.gx, tile.gy, z, 0.86, 0.86, 0.2, {
      top: '#fef3c7',
      left: '#d97706',
      right: '#b45309'
    });
    drawIsoBox(ctx, cam, viewW, viewH, tile.gx, tile.gy, z + 0.2, 0.58, 0.58, 0.16, {
      top: '#fffbeb',
      left: '#f59e0b',
      right: '#d97706'
    });

    const bob = Math.sin(game.time * 2.6) * 0.12;
    const crystalBase = z + 0.65 + bob;
    const centerScreen = gridToScreen(tile.gx, tile.gy, crystalBase + 0.34, cam, viewW, viewH);

    const glow = ctx.createRadialGradient(
      centerScreen.x,
      centerScreen.y,
      3 * cam.zoom,
      centerScreen.x,
      centerScreen.y,
      38 * cam.zoom
    );
    glow.addColorStop(0, 'rgba(56, 189, 248, 0.75)');
    glow.addColorStop(0.55, 'rgba(250, 204, 21, 0.25)');
    glow.addColorStop(1, 'rgba(56, 189, 248, 0)');
    ctx.fillStyle = glow;
    ctx.beginPath();
    ctx.arc(centerScreen.x, centerScreen.y, 38 * cam.zoom, 0, Math.PI * 2);
    ctx.fill();

    drawIsoPyramid(ctx, cam, viewW, viewH, tile.gx, tile.gy, crystalBase + 0.34, 0.42, 0.54, {
      frontLeft: '#7dd3fc',
      frontRight: '#38bdf8',
      left: '#bae6fd',
      right: '#0284c7'
    });
    drawIsoPyramid(ctx, cam, viewW, viewH, tile.gx, tile.gy, crystalBase + 0.34, 0.42, -0.36, {
      frontLeft: '#0284c7',
      frontRight: '#0369a1',
      left: '#38bdf8',
      right: '#075985'
    });

    if (game.coreHp < game.coreMaxHp) {
      this.drawWorldBar(
        ctx,
        centerScreen.x,
        centerScreen.y - 34 * cam.zoom,
        48 * cam.zoom,
        5.5 * cam.zoom,
        game.coreHp / game.coreMaxHp,
        '#38bdf8'
      );
    }
  }

  drawBuildingAt(ctx, cam, viewW, viewH, gx, gy, z, b, game, isGhost = false, isHighGround = false) {
    const lv = b.level || 1;

    if (!isGhost && b.type !== 'farm') {
      this.drawCastShadow(ctx, cam, viewW, viewH, gx, gy, z, 21, 10.5, game.nightBlend);
    }

    drawIsoBox(ctx, cam, viewW, viewH, gx, gy, z, 0.8, 0.8, 0.06, {
      top: lv === 3 ? '#fef08a' : isHighGround ? '#fde68a' : '#cbd5e1',
      left: lv === 3 ? '#d97706' : '#94a3b8',
      right: lv === 3 ? '#b45309' : '#64748b'
    });
    const bz = z + 0.06;

    switch (b.type) {
      case 'farm': {
        drawIsoBox(ctx, cam, viewW, viewH, gx, gy, bz, 0.76, 0.76, 0.1, {
          top: '#5c3a21',
          left: '#92400e',
          right: '#78350f'
        });
        for (let r = -1; r <= 1; r++) {
          for (let c = -1; c <= 1; c++) {
            const wx = gx + r * 0.21;
            const wy = gy + c * 0.21;
            const base = gridToScreen(wx, wy, bz + 0.1, cam, viewW, viewH);
            const sway = Math.sin(game.time * 3.0 + wx * 2 + wy) * 3 * cam.zoom;
            const stalkH = (10 + lv * 3.5) * cam.zoom;

            ctx.strokeStyle = '#eab308';
            ctx.lineWidth = (1.8 + lv * 0.25) * cam.zoom;
            ctx.beginPath();
            ctx.moveTo(base.x, base.y);
            ctx.quadraticCurveTo(base.x + sway * 0.5, base.y - stalkH * 0.5, base.x + sway, base.y - stalkH);
            ctx.stroke();

            ctx.fillStyle = lv >= 2 ? '#fef08a' : '#facc15';
            ctx.beginPath();
            ctx.arc(base.x + sway, base.y - stalkH, (2.2 + lv * 0.4) * cam.zoom, 0, Math.PI * 2);
            ctx.fill();
          }
        }
        break;
      }

      case 'arrow': {
        const towerH = 0.56 + (lv - 1) * 0.16;
        drawIsoBox(ctx, cam, viewW, viewH, gx, gy, bz, 0.52, 0.52, towerH, {
          top: '#d97706',
          left: '#b45309',
          right: '#78350f'
        });
        const topZ = bz + towerH;
        drawIsoBox(ctx, cam, viewW, viewH, gx, gy, topZ, 0.64, 0.64, 0.11, {
          top: '#e2e8f0',
          left: '#94a3b8',
          right: '#64748b'
        });
        const turretPos = gridToScreen(gx, gy, topZ + 0.16, cam, viewW, viewH);
        const ang = b.angle ?? Math.PI * 0.25;
        ctx.save();
        ctx.translate(turretPos.x, turretPos.y);
        ctx.rotate(ang);
        ctx.strokeStyle = '#fef08a';
        ctx.lineWidth = 2.4 * cam.zoom;
        ctx.beginPath();
        ctx.arc(3 * cam.zoom, 0, 8 * cam.zoom, -1.1, 1.1);
        ctx.stroke();
        ctx.strokeStyle = '#38bdf8';
        ctx.lineWidth = 2.6 * cam.zoom;
        ctx.beginPath();
        ctx.moveTo(-5 * cam.zoom, 0);
        ctx.lineTo(12 * cam.zoom, 0);
        ctx.stroke();
        ctx.restore();
        break;
      }

      case 'mortar': {
        drawIsoBox(ctx, cam, viewW, viewH, gx, gy, bz, 0.72, 0.72, 0.22, {
          top: '#64748b',
          left: '#475569',
          right: '#334155'
        });
        drawIsoBox(ctx, cam, viewW, viewH, gx, gy, bz + 0.22, 0.52, 0.52, 0.18, {
          top: '#f97316',
          left: '#c2410c',
          right: '#9a3412'
        });
        const recoil = (b.recoil || 0) * 5 * cam.zoom;
        const barrel = gridToScreen(gx, gy, bz + 0.5, cam, viewW, viewH);
        ctx.save();
        ctx.translate(barrel.x, barrel.y + recoil * 0.4);
        ctx.fillStyle = '#1e293b';
        ctx.beginPath();
        ctx.ellipse(0, 0, 10 * cam.zoom, 12.5 * cam.zoom, 0, 0, Math.PI * 2);
        ctx.fill();
        ctx.strokeStyle = '#fb923c';
        ctx.lineWidth = 2.3 * cam.zoom;
        ctx.beginPath();
        ctx.ellipse(0, -4.5 * cam.zoom, 7 * cam.zoom, 4 * cam.zoom, 0, 0, Math.PI * 2);
        ctx.stroke();
        ctx.fillStyle = '#fde047';
        ctx.beginPath();
        ctx.ellipse(0, -4.5 * cam.zoom, 4 * cam.zoom, 2.2 * cam.zoom, 0, 0, Math.PI * 2);
        ctx.fill();
        ctx.restore();
        break;
      }

      case 'frost': {
        drawIsoBox(ctx, cam, viewW, viewH, gx, gy, bz, 0.38, 0.38, 0.5 + lv * 0.1, {
          top: '#e0f2fe',
          left: '#7dd3fc',
          right: '#0369a1'
        });
        const floatZ = bz + 0.65 + lv * 0.1 + Math.sin(game.time * 3.6 + gx) * 0.07;
        drawIsoPyramid(ctx, cam, viewW, viewH, gx, gy, floatZ, 0.34, 0.42, {
          frontLeft: '#ecfeff',
          frontRight: '#67e8f9',
          left: '#cffafe',
          right: '#06b6d4'
        });
        break;
      }
    }

    if (!isGhost && lv > 1) {
      const pipCenter = gridToScreen(gx + 0.32, gy + 0.32, z + 0.08, cam, viewW, viewH);
      for (let i = 0; i < lv; i++) {
        const offset = (i - (lv - 1) * 0.5) * 6.5 * cam.zoom;
        ctx.fillStyle = '#facc15';
        ctx.strokeStyle = '#0f172a';
        ctx.lineWidth = 1.2 * cam.zoom;
        ctx.beginPath();
        ctx.arc(pipCenter.x + offset, pipCenter.y, 2.4 * cam.zoom, 0, Math.PI * 2);
        ctx.fill();
        ctx.stroke();
      }
    }
  }

  drawEnemy(ctx, cam, viewW, viewH, enemy, time) {
    const groundZ = enemy.groundZ || 0.43;
    const shadowPt = gridToScreen(enemy.gx, enemy.gy, groundZ + 0.02, cam, viewW, viewH);

    const shadowR = (enemy.isBoss ? 15 : 8.5) * cam.zoom;
    ctx.fillStyle = 'rgba(15, 23, 42, 0.34)';
    ctx.beginPath();
    ctx.ellipse(shadowPt.x, shadowPt.y, shadowR, shadowR * 0.5, 0, 0, Math.PI * 2);
    ctx.fill();

    const hopPhase = Math.sin(time * (enemy.speed * 4.2) + enemy.id);
    const hop = enemy.flying
      ? 0.8 + Math.sin(time * 7 + enemy.id) * 0.09
      : Math.abs(hopPhase) * 0.12;
    const bodyZ = groundZ + hop;

    const slowed = enemy.slowTimer > 0;
    const flash = enemy.hitFlash > 0;

    if (enemy.isBoss) {
      drawIsoBox(ctx, cam, viewW, viewH, enemy.gx, enemy.gy, bodyZ, 0.6, 0.6, 0.68, {
        top: flash ? '#ffffff' : slowed ? '#7dd3fc' : '#f59e0b',
        left: flash ? '#fecaca' : slowed ? '#0284c7' : '#991b1b',
        right: flash ? '#fca5a5' : slowed ? '#0369a1' : '#450a0a'
      });
      drawIsoPyramid(ctx, cam, viewW, viewH, enemy.gx - 0.14, enemy.gy + 0.1, bodyZ + 0.68, 0.2, 0.32, {
        frontLeft: '#fde047', frontRight: '#f59e0b', left: '#fef08a', right: '#d97706'
      });
      drawIsoPyramid(ctx, cam, viewW, viewH, enemy.gx + 0.1, enemy.gy - 0.14, bodyZ + 0.68, 0.2, 0.32, {
        frontLeft: '#fde047', frontRight: '#f59e0b', left: '#fef08a', right: '#d97706'
      });
    } else if (enemy.type === 'golem') {
      drawIsoBox(ctx, cam, viewW, viewH, enemy.gx, enemy.gy, bodyZ, 0.45, 0.45, 0.48, {
        top: flash ? '#ffffff' : slowed ? '#bae6fd' : '#94a3b8',
        left: flash ? '#e2e8f0' : slowed ? '#38bdf8' : '#475569',
        right: flash ? '#cbd5e1' : slowed ? '#0284c7' : '#1e293b'
      });
      const corePt = gridToScreen(enemy.gx + 0.15, enemy.gy + 0.15, bodyZ + 0.26, cam, viewW, viewH);
      ctx.fillStyle = '#38bdf8';
      ctx.beginPath();
      ctx.arc(corePt.x, corePt.y, 3 * cam.zoom, 0, Math.PI * 2);
      ctx.fill();
    } else if (enemy.flying) {
      const pt = gridToScreen(enemy.gx, enemy.gy, bodyZ + 0.18, cam, viewW, viewH);
      const wingFlap = Math.sin(time * 15 + enemy.id) * 7.5 * cam.zoom;
      ctx.fillStyle = flash ? '#ffffff' : slowed ? '#38bdf8' : '#ec4899';

      ctx.beginPath();
      ctx.moveTo(pt.x, pt.y);
      ctx.lineTo(pt.x - 14 * cam.zoom, pt.y - wingFlap - 2 * cam.zoom);
      ctx.lineTo(pt.x - 8 * cam.zoom, pt.y + 4 * cam.zoom - wingFlap * 0.4);
      ctx.closePath();
      ctx.fill();

      ctx.beginPath();
      ctx.moveTo(pt.x, pt.y);
      ctx.lineTo(pt.x + 14 * cam.zoom, pt.y - wingFlap - 2 * cam.zoom);
      ctx.lineTo(pt.x + 8 * cam.zoom, pt.y + 4 * cam.zoom - wingFlap * 0.4);
      ctx.closePath();
      ctx.fill();

      ctx.fillStyle = flash ? '#ffffff' : slowed ? '#0284c7' : enemy.color;
      ctx.beginPath();
      ctx.arc(pt.x, pt.y, 6.2 * cam.zoom, 0, Math.PI * 2);
      ctx.fill();
    } else if (enemy.type === 'goblin') {
      drawIsoBox(ctx, cam, viewW, viewH, enemy.gx, enemy.gy, bodyZ, 0.3, 0.3, 0.38, {
        top: flash ? '#ffffff' : slowed ? '#bae6fd' : '#fca5a5',
        left: flash ? '#ffffff' : slowed ? '#38bdf8' : '#dc2626',
        right: flash ? '#e2e8f0' : slowed ? '#0284c7' : '#991b1b'
      });
      const headPt = gridToScreen(enemy.gx, enemy.gy, bodyZ + 0.32, cam, viewW, viewH);
      ctx.fillStyle = slowed ? '#7dd3fc' : '#4ade80';
      ctx.beginPath();
      ctx.moveTo(headPt.x - 4.5 * cam.zoom, headPt.y);
      ctx.lineTo(headPt.x - 10 * cam.zoom, headPt.y - 2.5 * cam.zoom);
      ctx.lineTo(headPt.x - 4.5 * cam.zoom, headPt.y + 2.5 * cam.zoom);
      ctx.moveTo(headPt.x + 4.5 * cam.zoom, headPt.y);
      ctx.lineTo(headPt.x + 10 * cam.zoom, headPt.y - 2.5 * cam.zoom);
      ctx.lineTo(headPt.x + 4.5 * cam.zoom, headPt.y + 2.5 * cam.zoom);
      ctx.fill();
    } else {
      const stretch = 1 + Math.abs(hopPhase) * 0.14;
      const squash = 1 / Math.sqrt(stretch);
      drawIsoBox(ctx, cam, viewW, viewH, enemy.gx, enemy.gy, bodyZ, 0.36 * squash, 0.36 * squash, 0.29 * stretch, {
        top: flash ? '#ffffff' : slowed ? '#bae6fd' : enemy.accent,
        left: flash ? '#ffffff' : slowed ? '#38bdf8' : enemy.color,
        right: flash ? '#e2e8f0' : slowed ? '#0284c7' : '#4c1d95'
      });
    }

    const topScreen = gridToScreen(
      enemy.gx,
      enemy.gy,
      bodyZ + (enemy.isBoss ? 1.02 : 0.54),
      cam,
      viewW,
      viewH
    );
    if (enemy.hp < enemy.maxHp || enemy.isBoss) {
      this.drawWorldBar(
        ctx,
        topScreen.x,
        topScreen.y,
        (enemy.isBoss ? 46 : 24) * cam.zoom,
        (enemy.isBoss ? 5 : 3.5) * cam.zoom,
        enemy.hp / enemy.maxHp,
        enemy.isBoss ? '#f59e0b' : slowed ? '#38bdf8' : '#ef4444'
      );
    }
  }

  drawProjectile(ctx, cam, viewW, viewH, proj) {
    const pt = gridToScreen(proj.gx, proj.gy, proj.gz, cam, viewW, viewH);
    if (proj.kind === 'mortar') {
      const gPt = gridToScreen(proj.gx, proj.gy, 0.45, cam, viewW, viewH);
      ctx.fillStyle = 'rgba(15, 23, 42, 0.25)';
      ctx.beginPath();
      ctx.ellipse(gPt.x, gPt.y, 5 * cam.zoom, 2.5 * cam.zoom, 0, 0, Math.PI * 2);
      ctx.fill();

      ctx.fillStyle = '#f97316';
      ctx.beginPath();
      ctx.arc(pt.x, pt.y, 5.2 * cam.zoom, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = '#fef08a';
      ctx.beginPath();
      ctx.arc(pt.x - 1.2 * cam.zoom, pt.y - 1.2 * cam.zoom, 2.4 * cam.zoom, 0, Math.PI * 2);
      ctx.fill();
    } else {
      const prev = gridToScreen(proj.prevGx, proj.prevGy, proj.prevGz, cam, viewW, viewH);
      ctx.strokeStyle = proj.refracted ? '#f0abfc' : proj.pierce ? '#38bdf8' : '#fef08a';
      ctx.lineWidth = 2.5 * cam.zoom;
      ctx.beginPath();
      ctx.moveTo(prev.x, prev.y);
      ctx.lineTo(pt.x, pt.y);
      ctx.stroke();
    }
  }

  drawBeamsAndStrikes(ctx, cam, viewW, viewH, game) {
    for (const beam of game.beams) {
      const alpha = Math.max(0, beam.life / beam.maxLife);
      const a = gridToScreen(beam.x1, beam.y1, beam.z1, cam, viewW, viewH);
      const b = gridToScreen(beam.x2, beam.y2, beam.z2, cam, viewW, viewH);

      ctx.save();
      ctx.strokeStyle = beam.kind === 'starfall'
        ? `rgba(253, 224, 71, ${alpha})`
        : `rgba(103, 232, 249, ${alpha})`;
      ctx.lineWidth = (beam.kind === 'starfall' ? 16 : 3.2) * alpha * cam.zoom;
      ctx.beginPath();
      ctx.moveTo(a.x, a.y);
      ctx.lineTo(b.x, b.y);
      ctx.stroke();

      if (beam.kind === 'starfall') {
        ctx.strokeStyle = `rgba(255, 255, 255, ${alpha})`;
        ctx.lineWidth = 6 * alpha * cam.zoom;
        ctx.beginPath();
        ctx.moveTo(a.x, a.y);
        ctx.lineTo(b.x, b.y);
        ctx.stroke();
      }
      ctx.restore();
    }
  }

  drawParticles(ctx, cam, viewW, viewH, game) {
    for (const p of game.particles) {
      const alpha = Math.max(0, p.life / p.maxLife);
      const pt = gridToScreen(p.gx, p.gy, p.gz, cam, viewW, viewH);
      ctx.save();
      ctx.globalAlpha = alpha;
      ctx.fillStyle = p.color;
      ctx.beginPath();
      ctx.arc(pt.x, pt.y, p.size * cam.zoom, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
    }
  }

  drawAtmosphereOverlay(ctx, cam, viewW, viewH, game) {
    if (game.nightBlend <= 0.02) return;
    const n = game.nightBlend;

    ctx.save();
    ctx.fillStyle = `rgba(8, 15, 40, ${0.22 * n})`;
    ctx.fillRect(0, 0, viewW, viewH);

    ctx.globalCompositeOperation = 'lighter';
    for (let gy = 0; gy < GRID_SIZE; gy++) {
      for (let gx = 0; gx < GRID_SIZE; gx++) {
        const tile = game.grid[gy][gx];
        if (tile.type === TILE.CORE || tile.building) {
          const pt = gridToScreen(gx, gy, tile.height + 0.4, cam, viewW, viewH);
          const rad = (tile.type === TILE.CORE ? 80 : 40) * cam.zoom;
          const g = ctx.createRadialGradient(pt.x, pt.y, 2, pt.x, pt.y, rad);
          const col = tile.building?.type === 'frost' || tile.type === TILE.CORE
            ? `rgba(56, 189, 248, ${0.14 * n})`
            : `rgba(251, 191, 36, ${0.12 * n})`;
          g.addColorStop(0, col);
          g.addColorStop(1, 'rgba(0, 0, 0, 0)');
          ctx.fillStyle = g;
          ctx.beginPath();
          ctx.arc(pt.x, pt.y, rad, 0, Math.PI * 2);
          ctx.fill();
        }
      }
    }
    ctx.restore();
  }

  drawFloatingTexts(ctx, cam, viewW, viewH, game) {
    ctx.save();
    for (const ft of game.floatingTexts) {
      const alpha = Math.min(1, (ft.life / ft.maxLife) * 1.4);
      const pt = gridToScreen(ft.gx, ft.gy, ft.gz, cam, viewW, viewH);
      ctx.globalAlpha = alpha;
      ctx.font = `800 ${Math.round((ft.size || 12) * Math.max(0.85, cam.zoom * 0.9))}px system-ui, -apple-system, sans-serif`;
      ctx.textAlign = 'center';
      ctx.strokeStyle = 'rgba(15, 23, 42, 0.85)';
      ctx.lineWidth = 2.6;
      ctx.strokeText(ft.text, pt.x, pt.y);
      ctx.fillStyle = ft.color;
      ctx.fillText(ft.text, pt.x, pt.y);
    }
    ctx.restore();
  }

  drawWorldBar(ctx, cx, cy, w, h, ratio, color) {
    const clamped = Math.max(0, Math.min(1, ratio));
    ctx.fillStyle = 'rgba(15, 23, 42, 0.84)';
    ctx.fillRect(cx - w * 0.5 - 1, cy - h * 0.5 - 1, w + 2, h + 2);
    ctx.fillStyle = color;
    ctx.fillRect(cx - w * 0.5, cy - h * 0.5, w * clamped, h);
  }
}
