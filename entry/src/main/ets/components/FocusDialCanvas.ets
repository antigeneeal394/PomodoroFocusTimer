import {
  computeDialMinutesFromPoint,
  computeGrowthStage,
  getPhaseFillHex,
  getPlantSpeciesMeta,
  PlantSpeciesId,
  TimerPhase
} from '../model/PomodoroModels';
import { drawBotanicalPlant } from './PlantRenderer';

interface TickCosSin {
  cos: number;
  sin: number;
  isQuarter: boolean;
}

function buildDialMarkers(): TickCosSin[] {
  const list: TickCosSin[] = [];
  for (let i = 0; i < 24; i++) {
    const angle = (i / 24) * Math.PI * 2 - Math.PI / 2;
    list.push({
      cos: Math.cos(angle),
      sin: Math.sin(angle),
      isQuarter: i % 6 === 0
    });
  }
  return list;
}

const DIAL_MARKERS: TickCosSin[] = buildDialMarkers();

@Component
export struct FocusDialCanvas {
  @Prop @Watch('drawDial') focusMinutes: number = 25;
  @Prop @Watch('drawDial') progress: number = 0;
  @Prop @Watch('drawDial') phase: string = TimerPhase.FOCUS;
  @Prop @Watch('drawDial') isRunning: boolean = false;
  @Prop @Watch('drawDial') isPristineFocus: boolean = true;
  @Prop @Watch('drawDial') plantId: PlantSpeciesId = PlantSpeciesId.PINE;
  @Prop @Watch('drawDial') isDark: boolean = false;
  @Prop @Watch('drawDial') dialSize: number = 264;
  onDurationChange?: (minutes: number) => void;
  onTapPlant?: () => void;
  onDragStateChange?: (dragging: boolean) => void;

  @State private isDraggingKnob: boolean = false;
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private ready: boolean = false;
  private isVisible: boolean = true;
  private pendingRedraw: boolean = false;
  private dragMode: string = ''; // 'ring' | 'center' | ''
  private lastEmittedMinutes: number = 25;
  private downX: number = 0;
  private downY: number = 0;
  private movedBeyondTap: boolean = false;

  aboutToDisappear(): void {
    this.dragMode = '';
    this.setRingDragActive(false);
  }

  private currentPhase(): TimerPhase {
    if (this.phase === TimerPhase.BREAK) {
      return TimerPhase.BREAK;
    }
    if (this.phase === TimerPhase.COUNT_UP) {
      return TimerPhase.COUNT_UP;
    }
    return TimerPhase.FOCUS;
  }

  private canDragDial(): boolean {
    return !this.isRunning && this.currentPhase() === TimerPhase.FOCUS && this.isPristineFocus;
  }

  private setRingDragActive(active: boolean): void {
    if (this.isDraggingKnob === active) {
      return;
    }
    this.isDraggingKnob = active;
    if (this.onDragStateChange) {
      this.onDragStateChange(active);
    }
    this.drawDial();
  }

  private applyDialPoint(localX: number, localY: number, isContinuousDrag: boolean): void {
    const mins = computeDialMinutesFromPoint(
      localX,
      localY,
      this.dialSize,
      this.lastEmittedMinutes,
      isContinuousDrag
    );
    if (mins !== this.lastEmittedMinutes) {
      this.lastEmittedMinutes = mins;
      if (this.onDurationChange) {
        this.onDurationChange(mins);
      }
    }
  }

  private applyPanGesturePoint(event: GestureEvent): void {
    if (!event || !event.fingerList || event.fingerList.length === 0) {
      return;
    }
    const finger = event.fingerList[0];
    if (finger) {
      this.applyDialPoint(finger.localX, finger.localY, true);
    }
  }

  private handleTouchEvent(event: TouchEvent): void {
    if (!event.touches || event.touches.length === 0) {
      return;
    }
    const pt = event.touches[0];
    const cx = this.dialSize / 2;
    const cy = this.dialSize / 2;
    const dx = pt.x - cx;
    const dy = pt.y - cy;
    const dist = Math.sqrt(dx * dx + dy * dy);
    const radius = this.dialSize * 0.43;

    if (event.type === TouchType.Down) {
      this.downX = pt.x;
      this.downY = pt.y;
      this.movedBeyondTap = false;
      if (this.canDragDial() && dist >= radius * 0.60) {
        this.dragMode = 'ring';
        this.lastEmittedMinutes = this.focusMinutes;
        this.setRingDragActive(true);
        this.applyDialPoint(pt.x, pt.y, false);
      } else if (dist < radius * 0.60) {
        this.dragMode = 'center';
      } else {
        this.dragMode = '';
      }
      return;
    }

    if (event.type === TouchType.Move) {
      const mdx = pt.x - this.downX;
      const mdy = pt.y - this.downY;
      if (Math.sqrt(mdx * mdx + mdy * mdy) > 12) {
        this.movedBeyondTap = true;
      }
      if (this.dragMode === 'ring' && this.canDragDial()) {
        this.applyDialPoint(pt.x, pt.y, true);
      }
      return;
    }

    if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      const prevMode = this.dragMode;
      const wasTap = !this.movedBeyondTap;
      this.dragMode = '';
      this.setRingDragActive(false);
      if (event.type === TouchType.Up && prevMode === 'center' && wasTap && !this.isRunning && this.currentPhase() !== TimerPhase.BREAK) {
        if (this.onTapPlant) {
          this.onTapPlant();
        }
      }
    }
  }

  private drawDial(): void {
    if (!this.ready) {
      return;
    }
    if (!this.isVisible) {
      this.pendingRedraw = true;
      return;
    }
    this.pendingRedraw = false;
    const size = this.dialSize;
    const clearW = Math.max(size, this.ctx.width > 0 ? this.ctx.width : size);
    const clearH = Math.max(size, this.ctx.height > 0 ? this.ctx.height : size);
    const cx = size / 2;
    const cy = size / 2;
    const ringR = size * 0.425;
    const innerR = size * 0.345;
    const phaseEnum = this.currentPhase();
    const plantMeta = getPlantSpeciesMeta(this.plantId);
    const accentHex = phaseEnum === TimerPhase.FOCUS
      ? (this.isDark ? '#6DD4A6' : plantMeta.primaryColor)
      : (this.isDark ? (phaseEnum === TimerPhase.BREAK ? '#6CCBE0' : '#96B5FF') : getPhaseFillHex(phaseEnum));

    this.ctx.clearRect(0, 0, clearW, clearH);

    // 1. Soft atmospheric inner botanical sanctuary disc
    const discGrad = this.ctx.createLinearGradient(cx, cy - innerR, cx, cy + innerR);
    if (this.isDark) {
      discGrad.addColorStop(0, phaseEnum === TimerPhase.BREAK ? 'rgba(28, 60, 72, 0.72)' : 'rgba(28, 46, 39, 0.78)');
      discGrad.addColorStop(1, 'rgba(18, 26, 23, 0.92)');
    } else {
      discGrad.addColorStop(0, phaseEnum === TimerPhase.BREAK ? '#EDF7FA' : '#F2F8F3');
      discGrad.addColorStop(1, '#FFFFFF');
    }
    this.ctx.beginPath();
    this.ctx.arc(cx, cy, innerR, 0, Math.PI * 2);
    this.ctx.fillStyle = discGrad;
    this.ctx.fill();

    // Subtle hairline inner rim
    this.ctx.beginPath();
    this.ctx.arc(cx, cy, innerR, 0, Math.PI * 2);
    this.ctx.lineWidth = 1;
    this.ctx.strokeStyle = this.isDark ? 'rgba(234, 244, 238, 0.08)' : 'rgba(24, 38, 28, 0.06)';
    this.ctx.stroke();

    // 2. 24 delicate dial markers (representing 5-minute steps around the 120m dial)
    this.ctx.lineCap = 'round';
    const outerDotR = size * 0.482;
    for (let i = 0; i < DIAL_MARKERS.length; i++) {
      const m = DIAL_MARKERS[i];
      const dotR = m.isQuarter ? 2.1 : 1.1;
      this.ctx.beginPath();
      this.ctx.arc(cx + m.cos * outerDotR, cy + m.sin * outerDotR, dotR, 0, Math.PI * 2);
      this.ctx.fillStyle = m.isQuarter
        ? (this.isDark ? 'rgba(234, 244, 238, 0.34)' : 'rgba(24, 38, 28, 0.22)')
        : (this.isDark ? 'rgba(234, 244, 238, 0.14)' : 'rgba(24, 38, 28, 0.10)');
      this.ctx.fill();
    }

    const strokeScale = Math.max(0.78, Math.min(1.18, size / 280));
    const ringLineW = 9.5 * strokeScale;

    // 3. Recessed ring track
    this.ctx.beginPath();
    this.ctx.arc(cx, cy, ringR, 0, Math.PI * 2);
    this.ctx.lineWidth = ringLineW;
    this.ctx.strokeStyle = this.isDark ? 'rgba(234, 244, 238, 0.10)' : 'rgba(24, 48, 36, 0.08)';
    this.ctx.stroke();

    // 4. Active arc:
    //    - When idle in FOCUS: shows selected duration fraction (focusMinutes / 120) with draggable knob!
    //    - When running / paused mid-session / break / count-up: shows live session progress!
    const isDialSettingMode = this.canDragDial();
    const arcFraction = isDialSettingMode
      ? Math.max(5 / 120, Math.min(1, this.focusMinutes / 120))
      : Math.max(0, Math.min(1, this.progress));

    const startAngle = -Math.PI / 2;
    const endAngle = startAngle + arcFraction * Math.PI * 2;

    if (arcFraction > 0.001) {
      // Ambient soft halo under active arc
      this.ctx.save();
      this.ctx.beginPath();
      this.ctx.arc(cx, cy, ringR, startAngle, endAngle, false);
      this.ctx.lineWidth = 16 * strokeScale;
      this.ctx.lineCap = 'round';
      this.ctx.globalAlpha = this.isDark ? 0.22 : 0.16;
      this.ctx.strokeStyle = accentHex;
      this.ctx.stroke();
      this.ctx.restore();

      // Main crisp progress / dial arc
      this.ctx.beginPath();
      this.ctx.arc(cx, cy, ringR, startAngle, endAngle, false);
      this.ctx.lineWidth = ringLineW;
      this.ctx.lineCap = 'round';
      this.ctx.strokeStyle = accentHex;
      this.ctx.stroke();

      // Tip knob (larger tactile handle when draggable; delicate glowing dot when running)
      const tipX = cx + Math.cos(endAngle) * ringR;
      const tipY = cy + Math.sin(endAngle) * ringR;
      if (isDialSettingMode) {
        const knobR = (this.isDraggingKnob ? 12.5 : 10.5) * strokeScale;
        this.ctx.save();
        this.ctx.beginPath();
        this.ctx.arc(tipX, tipY, knobR + 4 * strokeScale, 0, Math.PI * 2);
        this.ctx.fillStyle = this.isDark ? 'rgba(109, 212, 166, 0.22)' : 'rgba(35, 107, 82, 0.18)';
        this.ctx.fill();

        this.ctx.beginPath();
        this.ctx.arc(tipX, tipY, knobR, 0, Math.PI * 2);
        this.ctx.fillStyle = '#FFFFFF';
        this.ctx.fill();
        this.ctx.lineWidth = 3 * strokeScale;
        this.ctx.strokeStyle = accentHex;
        this.ctx.stroke();
        this.ctx.restore();
      } else {
        this.ctx.beginPath();
        this.ctx.arc(tipX, tipY, 5.5 * strokeScale, 0, Math.PI * 2);
        this.ctx.fillStyle = '#FFFFFF';
        this.ctx.fill();
        this.ctx.lineWidth = 2.6 * strokeScale;
        this.ctx.strokeStyle = accentHex;
        this.ctx.stroke();
      }
    }

    // 5. Center living botanical plant illustration!
    //    - In idle FOCUS preview: show full-bloom preview of chosen species so user immediately sees what they will grow!
    //    - While running/paused in FOCUS or COUNT_UP: show dynamic 4-stage growth (Seed -> Sprout -> Sapling -> Bloom)!
    //    - In BREAK: draw calm floating water ripples & gentle breathing lotus/orb aesthetic!
    if (phaseEnum === TimerPhase.BREAK) {
      drawBotanicalPlant(
        this.ctx,
        cx,
        cy + innerR * 0.42,
        (size / 264) * 1.45,
        PlantSpeciesId.LOTUS,
        3,
        false,
        this.isDark,
        true
      );
    } else {
      const stage = isDialSettingMode
        ? 3
        : computeGrowthStage(this.progress, this.isRunning, this.progress >= 0.99);
      const plantScale = (size / 264) * (isDialSettingMode ? 1.55 : (1.35 + stage * 0.1));
      drawBotanicalPlant(
        this.ctx,
        cx,
        cy + innerR * 0.50,
        plantScale,
        this.plantId,
        stage,
        false,
        this.isDark,
        true
      );
    }
  }

  build() {
    Canvas(this.ctx)
      .width(this.dialSize)
      .height(this.dialSize)
      .accessibilityText(this.canDragDial()
        ? `专注时长拨盘，当前 ${this.focusMinutes} 分钟，沿圆环拖动调节时长，点击中央更换植物`
        : `专注生长表盘，当前进度 ${Math.round(this.progress * 100)}%`)
      .onReady(() => {
        this.ready = true;
        this.drawDial();
      })
      .onVisibleAreaChange([0.0, 0.01], (_isExpanding: boolean, currentRatio: number) => {
        const nextVisible = currentRatio > 0;
        this.isVisible = nextVisible;
        if (nextVisible && this.ready && this.pendingRedraw) {
          this.drawDial();
        }
      })
      .onAreaChange(() => {
        if (this.ready) {
          this.drawDial();
        }
      })
      .onTouch((event: TouchEvent) => {
        this.handleTouchEvent(event);
      })
      .gesture(
        PanGesture({ fingers: 1, direction: PanDirection.All, distance: 1 })
          .onActionStart((event: GestureEvent) => {
            if (this.dragMode === 'ring' && this.canDragDial()) {
              this.setRingDragActive(true);
              this.applyPanGesturePoint(event);
            }
          })
          .onActionUpdate((event: GestureEvent) => {
            if (this.dragMode === 'ring' && this.canDragDial()) {
              this.applyPanGesturePoint(event);
            }
          })
          .onActionEnd(() => {
            this.dragMode = '';
            this.setRingDragActive(false);
          })
          .onActionCancel(() => {
            this.dragMode = '';
            this.setRingDragActive(false);
          })
      )
      .onGestureJudgeBegin((gestureInfo: GestureInfo, _event: BaseGestureEvent): GestureJudgeResult => {
        if (gestureInfo.type === GestureControl.GestureType.PAN_GESTURE) {
          return (this.canDragDial() && this.dragMode === 'ring')
            ? GestureJudgeResult.CONTINUE
            : GestureJudgeResult.REJECT;
        }
        return GestureJudgeResult.CONTINUE;
      })
  }
}
