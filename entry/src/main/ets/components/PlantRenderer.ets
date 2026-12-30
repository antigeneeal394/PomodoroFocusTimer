import { getPlantSpeciesMeta, PlantSpeciesId, PlantSpeciesMeta } from '../model/PomodoroModels';

function drawEllipsePath(
  ctx: CanvasRenderingContext2D,
  cx: number,
  cy: number,
  rx: number,
  ry: number
): void {
  ctx.beginPath();
  ctx.ellipse(cx, cy, Math.max(0.01, rx), Math.max(0.01, ry), 0, 0, Math.PI * 2);
}

function drawRoundedRectPath(
  ctx: CanvasRenderingContext2D,
  x: number,
  y: number,
  w: number,
  h: number,
  radius: number
): void {
  const r = Math.max(0, Math.min(radius, w / 2, h / 2));
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.lineTo(x + w - r, y);
  ctx.arcTo(x + w, y, x + w, y + r, r);
  ctx.lineTo(x + w, y + h - r);
  ctx.arcTo(x + w, y + h, x + w - r, y + h, r);
  ctx.lineTo(x + r, y + h);
  ctx.arcTo(x, y + h, x, y + h - r, r);
  ctx.lineTo(x, y + r);
  ctx.arcTo(x, y, x + r, y, r);
  ctx.closePath();
}

function drawGroundMound(
  ctx: CanvasRenderingContext2D,
  cx: number,
  groundY: number,
  s: number,
  isDark: boolean,
  withered: boolean
): void {
  ctx.save();
  drawEllipsePath(ctx, cx, groundY + 4 * s, 30 * s, 9 * s);
  ctx.fillStyle = withered
    ? (isDark ? 'rgba(130, 126, 118, 0.25)' : 'rgba(145, 138, 128, 0.24)')
    : (isDark ? 'rgba(92, 168, 130, 0.22)' : 'rgba(46, 125, 94, 0.14)');
  ctx.fill();

  drawEllipsePath(ctx, cx, groundY + 2 * s, 21 * s, 5.5 * s);
  ctx.fillStyle = withered
    ? (isDark ? '#4A4641' : '#B6AFA5')
    : (isDark ? '#2A4A3C' : '#A9CEB8');
  ctx.fill();
  ctx.restore();
}

function drawWitheredPlant(
  ctx: CanvasRenderingContext2D,
  cx: number,
  groundY: number,
  s: number,
  isDark: boolean
): void {
  const branchColor = isDark ? '#8C847B' : '#857A70';
  ctx.save();
  ctx.strokeStyle = branchColor;
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';

  // Main bent stem
  ctx.lineWidth = 3.2 * s;
  ctx.beginPath();
  ctx.moveTo(cx, groundY + 1 * s);
  ctx.quadraticCurveTo(cx - 2 * s, groundY - 22 * s, cx + 6 * s, groundY - 40 * s);
  ctx.stroke();

  // Bare twigs
  ctx.lineWidth = 2.0 * s;
  ctx.beginPath();
  ctx.moveTo(cx - 0.5 * s, groundY - 18 * s);
  ctx.lineTo(cx - 13 * s, groundY - 28 * s);
  ctx.moveTo(cx + 2 * s, groundY - 28 * s);
  ctx.lineTo(cx + 15 * s, groundY - 34 * s);
  ctx.moveTo(cx + 4 * s, groundY - 36 * s);
  ctx.lineTo(cx - 4 * s, groundY - 46 * s);
  ctx.stroke();

  // Fallen dry leaves on soil
  ctx.fillStyle = isDark ? '#70685F' : '#A69A8D';
  drawEllipsePath(ctx, cx - 12 * s, groundY + 1 * s, 4.5 * s, 2.2 * s);
  ctx.fill();
  drawEllipsePath(ctx, cx + 11 * s, groundY + 2 * s, 3.8 * s, 1.9 * s);
  ctx.fill();
  ctx.restore();
}

function drawSeedStage(
  ctx: CanvasRenderingContext2D,
  cx: number,
  groundY: number,
  s: number,
  meta: PlantSpeciesMeta
): void {
  ctx.save();
  // Nestled plump botanical seed with tiny hopeful shoot
  ctx.fillStyle = meta.trunkColor;
  drawEllipsePath(ctx, cx, groundY - 5 * s, 7.5 * s, 9.5 * s);
  ctx.fill();

  // Soft highlight on seed
  ctx.fillStyle = 'rgba(255,255,255,0.24)';
  drawEllipsePath(ctx, cx - 2.2 * s, groundY - 7.5 * s, 2.2 * s, 3.8 * s);
  ctx.fill();

  // Tiny emerging sprout tip
  ctx.strokeStyle = meta.secondaryColor;
  ctx.lineWidth = 2.2 * s;
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(cx, groundY - 14 * s);
  ctx.quadraticCurveTo(cx + 1 * s, groundY - 21 * s, cx + 6 * s, groundY - 24 * s);
  ctx.stroke();

  ctx.fillStyle = meta.secondaryColor;
  ctx.beginPath();
  ctx.ellipse(cx + 7 * s, groundY - 24 * s, 4.5 * s, 2.6 * s, -0.45, 0, Math.PI * 2);
  ctx.fill();
  ctx.restore();
}

function drawSproutStage(
  ctx: CanvasRenderingContext2D,
  cx: number,
  groundY: number,
  s: number,
  meta: PlantSpeciesMeta
): void {
  ctx.save();
  // Tender green stem
  ctx.strokeStyle = meta.primaryColor;
  ctx.lineWidth = 3.0 * s;
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(cx, groundY + 1 * s);
  ctx.quadraticCurveTo(cx - 2 * s, groundY - 14 * s, cx, groundY - 26 * s);
  ctx.stroke();

  // Left leaf
  ctx.fillStyle = meta.secondaryColor;
  ctx.beginPath();
  ctx.ellipse(cx - 10 * s, groundY - 25 * s, 10.5 * s, 5.5 * s, 0.45, 0, Math.PI * 2);
  ctx.fill();

  // Right leaf
  ctx.fillStyle = meta.primaryColor;
  ctx.beginPath();
  ctx.ellipse(cx + 10 * s, groundY - 27 * s, 10.5 * s, 5.5 * s, -0.42, 0, Math.PI * 2);
  ctx.fill();

  // Tiny glowing bud at center
  ctx.fillStyle = meta.accentColor;
  ctx.beginPath();
  ctx.arc(cx, groundY - 29 * s, 3.2 * s, 0, Math.PI * 2);
  ctx.fill();
  ctx.restore();
}

function drawPine(ctx: CanvasRenderingContext2D, cx: number, groundY: number, s: number, meta: PlantSpeciesMeta, full: boolean): void {
  const k = full ? 1.0 : 0.72;
  ctx.save();
  // Trunk
  ctx.fillStyle = meta.trunkColor;
  drawRoundedRectPath(ctx, cx - 4 * s * k, groundY - 18 * s * k, 8 * s * k, 19 * s * k, 3 * s);
  ctx.fill();

  // Lower tier
  ctx.fillStyle = meta.primaryColor;
  ctx.beginPath();
  ctx.moveTo(cx, groundY - 46 * s * k);
  ctx.lineTo(cx - 26 * s * k, groundY - 13 * s * k);
  ctx.lineTo(cx + 26 * s * k, groundY - 13 * s * k);
  ctx.closePath();
  ctx.fill();

  // Mid tier
  ctx.fillStyle = meta.secondaryColor;
  ctx.beginPath();
  ctx.moveTo(cx, groundY - 62 * s * k);
  ctx.lineTo(cx - 21 * s * k, groundY - 28 * s * k);
  ctx.lineTo(cx + 21 * s * k, groundY - 28 * s * k);
  ctx.closePath();
  ctx.fill();

  // Top crown tier
  if (full) {
    ctx.fillStyle = meta.primaryColor;
    ctx.beginPath();
    ctx.moveTo(cx, groundY - 76 * s);
    ctx.lineTo(cx - 14 * s, groundY - 45 * s);
    ctx.lineTo(cx + 14 * s, groundY - 45 * s);
    ctx.closePath();
    ctx.fill();

    // Soft sunlit highlight facets
    ctx.fillStyle = meta.accentColor;
    ctx.globalAlpha = 0.45;
    ctx.beginPath();
    ctx.moveTo(cx, groundY - 76 * s);
    ctx.lineTo(cx, groundY - 45 * s);
    ctx.lineTo(cx + 14 * s, groundY - 45 * s);
    ctx.closePath();
    ctx.fill();
  }
  ctx.restore();
}

function drawSakura(ctx: CanvasRenderingContext2D, cx: number, groundY: number, s: number, meta: PlantSpeciesMeta, full: boolean): void {
  const k = full ? 1.0 : 0.74;
  ctx.save();
  // Graceful curved trunk
  ctx.strokeStyle = meta.trunkColor;
  ctx.lineWidth = 6.5 * s * k;
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(cx, groundY + 1 * s);
  ctx.quadraticCurveTo(cx - 4 * s * k, groundY - 22 * s * k, cx + 2 * s * k, groundY - 42 * s * k);
  ctx.stroke();

  ctx.lineWidth = 3.5 * s * k;
  ctx.beginPath();
  ctx.moveTo(cx - 1 * s * k, groundY - 28 * s * k);
  ctx.lineTo(cx - 14 * s * k, groundY - 40 * s * k);
  ctx.moveTo(cx + 1 * s * k, groundY - 31 * s * k);
  ctx.lineTo(cx + 15 * s * k, groundY - 41 * s * k);
  ctx.stroke();

  // Layered blossom clouds
  ctx.fillStyle = meta.primaryColor;
  ctx.beginPath();
  ctx.arc(cx - 14 * s * k, groundY - 45 * s * k, 15 * s * k, 0, Math.PI * 2);
  ctx.arc(cx + 15 * s * k, groundY - 46 * s * k, 14 * s * k, 0, Math.PI * 2);
  ctx.fill();

  ctx.fillStyle = meta.secondaryColor;
  ctx.beginPath();
  ctx.arc(cx, groundY - 56 * s * k, 18 * s * k, 0, Math.PI * 2);
  ctx.arc(cx - 10 * s * k, groundY - 51 * s * k, 13 * s * k, 0, Math.PI * 2);
  ctx.arc(cx + 11 * s * k, groundY - 52 * s * k, 13 * s * k, 0, Math.PI * 2);
  ctx.fill();

  if (full) {
    ctx.fillStyle = meta.accentColor;
    ctx.beginPath();
    ctx.arc(cx - 5 * s, groundY - 60 * s, 9 * s, 0, Math.PI * 2);
    ctx.arc(cx + 9 * s, groundY - 55 * s, 7.5 * s, 0, Math.PI * 2);
    ctx.fill();

    // Floating cherry petals
    ctx.fillStyle = meta.accentColor;
    ctx.beginPath();
    ctx.ellipse(cx - 24 * s, groundY - 26 * s, 3.2 * s, 1.8 * s, 0.6, 0, Math.PI * 2);
    ctx.ellipse(cx + 25 * s, groundY - 31 * s, 2.8 * s, 1.6 * s, -0.5, 0, Math.PI * 2);
    ctx.ellipse(cx + 19 * s, groundY - 14 * s, 2.6 * s, 1.5 * s, 0.3, 0, Math.PI * 2);
    ctx.fill();
  }
  ctx.restore();
}

function drawGinkgo(ctx: CanvasRenderingContext2D, cx: number, groundY: number, s: number, meta: PlantSpeciesMeta, full: boolean): void {
  const k = full ? 1.0 : 0.74;
  ctx.save();
  // Slender straight trunk
  ctx.fillStyle = meta.trunkColor;
  drawRoundedRectPath(ctx, cx - 3.5 * s * k, groundY - 36 * s * k, 7 * s * k, 37 * s * k, 3 * s);
  ctx.fill();

  // Golden layered autumn canopy
  ctx.fillStyle = meta.primaryColor;
  drawEllipsePath(ctx, cx, groundY - 46 * s * k, 25 * s * k, 18 * s * k);
  ctx.fill();

  ctx.fillStyle = meta.secondaryColor;
  ctx.beginPath();
  ctx.arc(cx - 12 * s * k, groundY - 50 * s * k, 14 * s * k, 0, Math.PI * 2);
  ctx.arc(cx + 12 * s * k, groundY - 50 * s * k, 14 * s * k, 0, Math.PI * 2);
  ctx.arc(cx, groundY - 60 * s * k, 16 * s * k, 0, Math.PI * 2);
  ctx.fill();

  if (full) {
    ctx.fillStyle = meta.accentColor;
    ctx.beginPath();
    ctx.arc(cx - 4 * s, groundY - 62 * s, 8.5 * s, 0, Math.PI * 2);
    ctx.arc(cx + 10 * s, groundY - 53 * s, 6.5 * s, 0, Math.PI * 2);
    ctx.fill();

    // Golden fallen ginkgo leaves
    ctx.fillStyle = meta.secondaryColor;
    ctx.beginPath();
    ctx.ellipse(cx - 18 * s, groundY - 2 * s, 3.5 * s, 2 * s, 0.3, 0, Math.PI * 2);
    ctx.ellipse(cx + 17 * s, groundY - 1 * s, 3.2 * s, 1.8 * s, -0.4, 0, Math.PI * 2);
    ctx.fill();
  }
  ctx.restore();
}

function drawLotus(ctx: CanvasRenderingContext2D, cx: number, groundY: number, s: number, meta: PlantSpeciesMeta, full: boolean): void {
  const k = full ? 1.0 : 0.74;
  ctx.save();
  // Serene water ripple & twin lily pads
  ctx.fillStyle = meta.primaryColor;
  drawEllipsePath(ctx, cx - 14 * s * k, groundY - 2 * s, 14 * s * k, 5.5 * s * k);
  ctx.fill();
  ctx.fillStyle = meta.secondaryColor;
  drawEllipsePath(ctx, cx + 13 * s * k, groundY - 1 * s, 13 * s * k, 5.0 * s * k);
  ctx.fill();

  // Stem
  ctx.strokeStyle = meta.trunkColor;
  ctx.lineWidth = 3.2 * s * k;
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(cx, groundY - 2 * s);
  ctx.lineTo(cx, groundY - 26 * s * k);
  ctx.stroke();

  // Blooming lotus petals
  const flowerY = groundY - 30 * s * k;
  const angles: number[] = full ? [-0.95, -0.5, 0, 0.5, 0.95] : [-0.45, 0, 0.45];
  for (let i = 0; i < angles.length; i++) {
    const a = angles[i];
    ctx.save();
    ctx.translate(cx, flowerY);
    ctx.rotate(a);
    ctx.fillStyle = i === Math.floor(angles.length / 2) ? '#FFF0F4' : meta.accentColor;
    ctx.beginPath();
    ctx.ellipse(0, -14 * s * k, 7.5 * s * k, 16 * s * k, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  // Warm golden heart
  if (full) {
    ctx.fillStyle = '#F5C451';
    ctx.beginPath();
    ctx.arc(cx, flowerY - 10 * s, 4.5 * s, 0, Math.PI * 2);
    ctx.fill();
  }
  ctx.restore();
}

function drawSunflower(ctx: CanvasRenderingContext2D, cx: number, groundY: number, s: number, meta: PlantSpeciesMeta, full: boolean): void {
  const k = full ? 1.0 : 0.75;
  ctx.save();
  // Tall green stalk
  ctx.strokeStyle = meta.trunkColor;
  ctx.lineWidth = 4.5 * s * k;
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(cx, groundY + 1 * s);
  ctx.quadraticCurveTo(cx + 2 * s, groundY - 24 * s * k, cx, groundY - 46 * s * k);
  ctx.stroke();

  // Twin stalk leaves
  ctx.fillStyle = '#4B9667';
  ctx.beginPath();
  ctx.ellipse(cx - 11 * s * k, groundY - 22 * s * k, 11 * s * k, 5.5 * s * k, 0.45, 0, Math.PI * 2);
  ctx.ellipse(cx + 11 * s * k, groundY - 28 * s * k, 10.5 * s * k, 5.2 * s * k, -0.45, 0, Math.PI * 2);
  ctx.fill();

  const headY = groundY - 50 * s * k;
  const petalCount = full ? 12 : 8;
  for (let i = 0; i < petalCount; i++) {
    const angle = (i / petalCount) * Math.PI * 2;
    ctx.save();
    ctx.translate(cx, headY);
    ctx.rotate(angle);
    ctx.fillStyle = i % 2 === 0 ? meta.secondaryColor : meta.primaryColor;
    ctx.beginPath();
    ctx.ellipse(0, -15 * s * k, 4.4 * s * k, 9.5 * s * k, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  // Rich cocoa seed center
  ctx.fillStyle = meta.accentColor;
  ctx.beginPath();
  ctx.arc(cx, headY, 10.5 * s * k, 0, Math.PI * 2);
  ctx.fill();

  ctx.fillStyle = 'rgba(255, 224, 150, 0.35)';
  ctx.beginPath();
  ctx.arc(cx - 3 * s * k, headY - 3 * s * k, 3.2 * s * k, 0, Math.PI * 2);
  ctx.fill();
  ctx.restore();
}

function drawCactus(ctx: CanvasRenderingContext2D, cx: number, groundY: number, s: number, meta: PlantSpeciesMeta, full: boolean): void {
  const k = full ? 1.0 : 0.74;
  ctx.save();
  // Main cactus pillar
  ctx.fillStyle = meta.primaryColor;
  drawRoundedRectPath(ctx, cx - 10 * s * k, groundY - 56 * s * k, 20 * s * k, 57 * s * k, 10 * s * k);
  ctx.fill();

  // Soft rib highlight
  ctx.fillStyle = meta.secondaryColor;
  drawRoundedRectPath(ctx, cx - 3.5 * s * k, groundY - 52 * s * k, 7 * s * k, 50 * s * k, 3.5 * s * k);
  ctx.fill();

  // Left arm
  ctx.strokeStyle = meta.primaryColor;
  ctx.lineWidth = 9.5 * s * k;
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  ctx.beginPath();
  ctx.moveTo(cx - 9 * s * k, groundY - 26 * s * k);
  ctx.lineTo(cx - 21 * s * k, groundY - 26 * s * k);
  ctx.lineTo(cx - 21 * s * k, groundY - 40 * s * k);
  ctx.stroke();

  // Right arm
  if (full) {
    ctx.beginPath();
    ctx.moveTo(cx + 9 * s, groundY - 33 * s);
    ctx.lineTo(cx + 21 * s, groundY - 33 * s);
    ctx.lineTo(cx + 21 * s, groundY - 46 * s);
    ctx.stroke();

    // Coral desert blossom on crown
    ctx.fillStyle = meta.accentColor;
    ctx.beginPath();
    ctx.arc(cx - 4 * s, groundY - 58 * s, 4.5 * s, 0, Math.PI * 2);
    ctx.arc(cx + 4 * s, groundY - 58 * s, 4.5 * s, 0, Math.PI * 2);
    ctx.arc(cx, groundY - 62 * s, 5.0 * s, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = '#FDE68A';
    ctx.beginPath();
    ctx.arc(cx, groundY - 59 * s, 2.5 * s, 0, Math.PI * 2);
    ctx.fill();
  }
  ctx.restore();
}

export function drawBotanicalPlant(
  ctx: CanvasRenderingContext2D,
  cx: number,
  groundY: number,
  scale: number,
  speciesId: PlantSpeciesId,
  stage: number,
  withered: boolean,
  isDark: boolean,
  includeMound: boolean = true
): void {
  const meta = getPlantSpeciesMeta(speciesId);
  if (includeMound) {
    drawGroundMound(ctx, cx, groundY, scale, isDark, withered);
  }
  if (withered) {
    drawWitheredPlant(ctx, cx, groundY, scale, isDark);
    return;
  }
  if (stage <= 0) {
    drawSeedStage(ctx, cx, groundY, scale, meta);
    return;
  }
  if (stage === 1) {
    drawSproutStage(ctx, cx, groundY, scale, meta);
    return;
  }
  const full = stage >= 3;
  if (speciesId === PlantSpeciesId.SAKURA) {
    drawSakura(ctx, cx, groundY, scale, meta, full);
  } else if (speciesId === PlantSpeciesId.GINKGO) {
    drawGinkgo(ctx, cx, groundY, scale, meta, full);
  } else if (speciesId === PlantSpeciesId.LOTUS) {
    drawLotus(ctx, cx, groundY, scale, meta, full);
  } else if (speciesId === PlantSpeciesId.SUNFLOWER) {
    drawSunflower(ctx, cx, groundY, scale, meta, full);
  } else if (speciesId === PlantSpeciesId.CACTUS) {
    drawCactus(ctx, cx, groundY, scale, meta, full);
  } else {
    drawPine(ctx, cx, groundY, scale, meta, full);
  }
}

@Component
export struct PlantThumbnailCanvas {
  @Prop @Watch('redraw') plantId: PlantSpeciesId = PlantSpeciesId.PINE;
  @Prop @Watch('redraw') stage: number = 3;
  @Prop @Watch('redraw') withered: boolean = false;
  @Prop @Watch('redraw') isDark: boolean = false;
  @Prop @Watch('redraw') canvasSize: number = 64;
  @Prop trackVisibility: boolean = false;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private ready: boolean = false;
  private isVisible: boolean = true;
  private pendingRedraw: boolean = false;

  private redraw(): void {
    if (!this.ready) {
      return;
    }
    if (this.trackVisibility && !this.isVisible) {
      this.pendingRedraw = true;
      return;
    }
    this.pendingRedraw = false;
    const size = this.canvasSize;
    const clearW = Math.max(size, this.ctx.width > 0 ? this.ctx.width : size);
    const clearH = Math.max(size, this.ctx.height > 0 ? this.ctx.height : size);
    this.ctx.clearRect(0, 0, clearW, clearH);
    const scale = size / 92.0;
    drawBotanicalPlant(
      this.ctx,
      size / 2,
      size * 0.84,
      scale,
      this.plantId,
      this.stage,
      this.withered,
      this.isDark,
      true
    );
  }

  build() {
    if (this.trackVisibility) {
      Canvas(this.ctx)
        .width(this.canvasSize)
        .height(this.canvasSize)
        .onReady(() => {
          this.ready = true;
          this.redraw();
        })
        .onVisibleAreaChange([0.0, 0.01], (_isExpanding: boolean, currentRatio: number) => {
          const nextVisible = currentRatio > 0;
          this.isVisible = nextVisible;
          if (nextVisible && this.ready && this.pendingRedraw) {
            this.redraw();
          }
        })
        .onAreaChange(() => {
          if (this.ready) {
            this.redraw();
          }
        })
    } else {
      Canvas(this.ctx)
        .width(this.canvasSize)
        .height(this.canvasSize)
        .onReady(() => {
          this.ready = true;
          this.redraw();
        })
        .onAreaChange(() => {
          if (this.ready) {
            this.redraw();
          }
        })
    }
  }
}
