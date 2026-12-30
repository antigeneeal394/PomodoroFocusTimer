import { FocusRecord, PlantSpeciesId } from '../model/PomodoroModels';
import { drawBotanicalPlant } from './PlantRenderer';

interface GardenPlotPoint {
  rx: number; // relative x (0..1)
  ry: number; // relative y (0..1)
  scale: number;
}

// 20 organic depth-sorted meadow slots (back row to front row for natural 3D canopy layering)
const MEADOW_SLOTS: GardenPlotPoint[] = [
  { rx: 0.24, ry: 0.56, scale: 0.58 },
  { rx: 0.41, ry: 0.54, scale: 0.60 },
  { rx: 0.59, ry: 0.54, scale: 0.60 },
  { rx: 0.76, ry: 0.56, scale: 0.58 },
  { rx: 0.16, ry: 0.64, scale: 0.64 },
  { rx: 0.33, ry: 0.63, scale: 0.66 },
  { rx: 0.50, ry: 0.62, scale: 0.68 },
  { rx: 0.67, ry: 0.63, scale: 0.66 },
  { rx: 0.84, ry: 0.64, scale: 0.64 },
  { rx: 0.22, ry: 0.73, scale: 0.72 },
  { rx: 0.38, ry: 0.72, scale: 0.74 },
  { rx: 0.54, ry: 0.72, scale: 0.74 },
  { rx: 0.70, ry: 0.73, scale: 0.72 },
  { rx: 0.86, ry: 0.75, scale: 0.70 },
  { rx: 0.14, ry: 0.80, scale: 0.76 },
  { rx: 0.30, ry: 0.82, scale: 0.80 },
  { rx: 0.47, ry: 0.83, scale: 0.82 },
  { rx: 0.64, ry: 0.82, scale: 0.80 },
  { rx: 0.80, ry: 0.83, scale: 0.78 },
  { rx: 0.50, ry: 0.90, scale: 0.84 }
];

@Component
export struct FocusGardenCanvas {
  @Prop @Watch('drawGarden') records: FocusRecord[] = [];
  @Prop @Watch('drawGarden') isDark: boolean = false;
  @Prop @Watch('drawGarden') canvasHeight: number = 196;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private ready: boolean = false;
  private isVisible: boolean = true;
  private pendingRedraw: boolean = false;
  private widthVp: number = 320;

  private drawGarden(): void {
    if (!this.ready || this.widthVp <= 0) {
      return;
    }
    if (!this.isVisible) {
      this.pendingRedraw = true;
      return;
    }
    this.pendingRedraw = false;
    const w = this.widthVp;
    const h = this.canvasHeight;
    const clearW = Math.max(w, this.ctx.width > 0 ? this.ctx.width : w);
    const clearH = Math.max(h, this.ctx.height > 0 ? this.ctx.height : h);
    this.ctx.clearRect(0, 0, clearW, clearH);

    // 1. Sky gradient (warm morning mist in light, quiet starry pine night in dark)
    const skyGrad = this.ctx.createLinearGradient(0, 0, 0, h);
    if (this.isDark) {
      skyGrad.addColorStop(0, '#12221D');
      skyGrad.addColorStop(0.6, '#182C25');
      skyGrad.addColorStop(1, '#1C362C');
    } else {
      skyGrad.addColorStop(0, '#DFF0E7');
      skyGrad.addColorStop(0.58, '#EEF6F0');
      skyGrad.addColorStop(1, '#DDEEE2');
    }
    this.ctx.fillStyle = skyGrad;
    this.ctx.fillRect(0, 0, w, h);

    // 2. Soft sun or crescent moon glow
    if (this.isDark) {
      this.ctx.save();
      this.ctx.fillStyle = 'rgba(243, 224, 168, 0.16)';
      this.ctx.beginPath();
      this.ctx.arc(w * 0.82, h * 0.24, 24, 0, Math.PI * 2);
      this.ctx.fill();
      this.ctx.fillStyle = '#F6E7B8';
      this.ctx.beginPath();
      this.ctx.arc(w * 0.82, h * 0.24, 10, 0, Math.PI * 2);
      this.ctx.fill();
      this.ctx.fillStyle = '#14251F';
      this.ctx.beginPath();
      this.ctx.arc(w * 0.82 + 4.5, h * 0.24 - 2.5, 8.8, 0, Math.PI * 2);
      this.ctx.fill();

      // Subtle stars
      this.ctx.fillStyle = 'rgba(234, 244, 238, 0.45)';
      const starCoords: number[][] = [
        [0.14, 0.18], [0.28, 0.12], [0.46, 0.20], [0.64, 0.14], [0.72, 0.28]
      ];
      for (let i = 0; i < starCoords.length; i++) {
        this.ctx.beginPath();
        this.ctx.arc(w * starCoords[i][0], h * starCoords[i][1], 1.2, 0, Math.PI * 2);
        this.ctx.fill();
      }
      this.ctx.restore();
    } else {
      this.ctx.save();
      this.ctx.fillStyle = 'rgba(245, 206, 128, 0.24)';
      this.ctx.beginPath();
      this.ctx.arc(w * 0.82, h * 0.24, 26, 0, Math.PI * 2);
      this.ctx.fill();
      this.ctx.fillStyle = 'rgba(248, 212, 134, 0.72)';
      this.ctx.beginPath();
      this.ctx.arc(w * 0.82, h * 0.24, 12, 0, Math.PI * 2);
      this.ctx.fill();
      this.ctx.restore();
    }

    // 3. Layered distant & foreground botanical hills
    this.ctx.save();
    this.ctx.fillStyle = this.isDark ? '#1D372D' : '#C7E2D2';
    this.ctx.beginPath();
    this.ctx.moveTo(0, h * 0.62);
    this.ctx.quadraticCurveTo(w * 0.28, h * 0.44, w * 0.56, h * 0.56);
    this.ctx.quadraticCurveTo(w * 0.80, h * 0.65, w, h * 0.52);
    this.ctx.lineTo(w, h);
    this.ctx.lineTo(0, h);
    this.ctx.closePath();
    this.ctx.fill();

    // Foreground meadow terrace
    this.ctx.fillStyle = this.isDark ? '#234236' : '#B4D7C2';
    this.ctx.beginPath();
    this.ctx.moveTo(0, h * 0.68);
    this.ctx.quadraticCurveTo(w * 0.50, h * 0.55, w, h * 0.68);
    this.ctx.lineTo(w, h);
    this.ctx.lineTo(0, h);
    this.ctx.closePath();
    this.ctx.fill();
    this.ctx.restore();

    // 4. Plant the grown/withered records in back-to-front visual depth order
    const displayList = this.records.slice(0, MEADOW_SLOTS.length);
    if (displayList.length === 0) {
      // Quiet inviting seed waiting in the center of the meadow
      drawBotanicalPlant(
        this.ctx,
        w * 0.50,
        h * 0.78,
        0.95,
        PlantSpeciesId.PINE,
        0,
        false,
        this.isDark,
        true
      );
      return;
    }

    if (displayList.length === 1) {
      const only = displayList[0];
      drawBotanicalPlant(
        this.ctx,
        w * 0.50,
        h * 0.82,
        1.05,
        only.plantId,
        3,
        only.withered,
        this.isDark,
        true
      );
      return;
    }

    // Spread plants harmoniously starting from center slots when count is small
    const startOffset = displayList.length <= 6
      ? 5
      : (displayList.length <= 12 ? 3 : 0);

    for (let i = 0; i < displayList.length; i++) {
      const slotIndex = Math.min(MEADOW_SLOTS.length - 1, startOffset + i);
      const slot = MEADOW_SLOTS[slotIndex];
      const rec = displayList[i];
      const px = w * slot.rx;
      const py = h * slot.ry;
      drawBotanicalPlant(
        this.ctx,
        px,
        py,
        slot.scale,
        rec.plantId,
        3,
        rec.withered,
        this.isDark,
        true
      );
    }
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height(this.canvasHeight)
      .borderRadius(20)
      .clip(true)
      .accessibilityText(this.records.length > 0
        ? `专注花园景观，当前展示 ${Math.min(20, this.records.length)} 株专注植物`
        : '专注花园景观，等待种下第一颗种子')
      .onReady(() => {
        this.ready = true;
        this.drawGarden();
      })
      .onVisibleAreaChange([0.0, 0.01], (_isExpanding: boolean, currentRatio: number) => {
        const nextVisible = currentRatio > 0;
        this.isVisible = nextVisible;
        if (nextVisible && this.ready && this.pendingRedraw) {
          this.drawGarden();
        }
      })
      .onAreaChange((_oldVal: Area, newVal: Area) => {
        const w = Number(newVal.width);
        if (!isNaN(w) && w > 0) {
          this.widthVp = w;
          if (this.ready) {
            this.drawGarden();
          }
        }
      })
  }
}
