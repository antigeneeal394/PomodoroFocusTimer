import { formatSeconds, getPhaseEndHex, getPhaseAccentHex, getPhaseLabel, TimerPhase } from '../model/PomodoroModels';

interface DialTickVector {
  cos: number;
  sin: number;
  isMajor: boolean;
}

function buildDialTickVectors(): DialTickVector[] {
  const vectors: DialTickVector[] = [];
  for (let i = 0; i < 60; i++) {
    const angle = (i / 60) * Math.PI * 2 - Math.PI / 2;
    vectors.push({
      cos: Math.cos(angle),
      sin: Math.sin(angle),
      isMajor: i % 5 === 0
    });
  }
  return vectors;
}

const DIAL_TICK_VECTORS: DialTickVector[] = buildDialTickVectors();

@Component
export struct TimerRingCanvas {
  @Prop @Watch('drawDial') progress: number = 0;
  @Prop @Watch('drawDial') phase: string = TimerPhase.FOCUS;
  @Prop @Watch('drawDial') isDark: boolean = false;
  @Prop @Watch('drawDial') isRunning: boolean = false;
  @Prop isLongBreak: boolean = false;
  @Prop displaySeconds: number = 1500;
  @Prop captionText: string = '';
  @Prop @Watch('drawDial') dialSize: number = 248;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private canvasReady: boolean = false;

  private getCurrentPhase(): TimerPhase {
    if (this.phase === TimerPhase.BREAK) {
      return TimerPhase.BREAK;
    }
    if (this.phase === TimerPhase.COUNT_UP) {
      return TimerPhase.COUNT_UP;
    }
    return TimerPhase.FOCUS;
  }

  private drawDial(): void {
    if (!this.canvasReady) {
      return;
    }
    const size = this.dialSize;
    const cx = size / 2;
    const cy = size / 2;
    const outerTickR = size * 0.48;
    const ringR = size * 0.41;
    const phaseEnum = this.getCurrentPhase();
    const startHex = getPhaseAccentHex(phaseEnum);
    const endHex = getPhaseEndHex(phaseEnum);

    this.ctx.clearRect(0, 0, size, size);

    // 1. Batched 60-tick precision watch dial (2 stroke calls total instead of 60 per second!)
    this.ctx.lineCap = 'round';
    const majorInnerR = outerTickR - 7.0;
    this.ctx.beginPath();
    for (let i = 0; i < DIAL_TICK_VECTORS.length; i++) {
      const v = DIAL_TICK_VECTORS[i];
      if (v.isMajor) {
        this.ctx.moveTo(cx + v.cos * majorInnerR, cy + v.sin * majorInnerR);
        this.ctx.lineTo(cx + v.cos * outerTickR, cy + v.sin * outerTickR);
      }
    }
    this.ctx.lineWidth = 1.6;
    this.ctx.strokeStyle = this.isDark ? 'rgba(255,255,255,0.28)' : 'rgba(17,20,26,0.22)';
    this.ctx.stroke();

    const minorInnerR = outerTickR - 3.5;
    this.ctx.beginPath();
    for (let i = 0; i < DIAL_TICK_VECTORS.length; i++) {
      const v = DIAL_TICK_VECTORS[i];
      if (!v.isMajor) {
        this.ctx.moveTo(cx + v.cos * minorInnerR, cy + v.sin * minorInnerR);
        this.ctx.lineTo(cx + v.cos * outerTickR, cy + v.sin * outerTickR);
      }
    }
    this.ctx.lineWidth = 1.0;
    this.ctx.strokeStyle = this.isDark ? 'rgba(255,255,255,0.11)' : 'rgba(17,20,26,0.09)';
    this.ctx.stroke();

    // 2. Soft recessed background track ring
    this.ctx.beginPath();
    this.ctx.arc(cx, cy, ringR, 0, Math.PI * 2);
    this.ctx.lineWidth = 11;
    this.ctx.strokeStyle = this.isDark ? 'rgba(255,255,255,0.10)' : 'rgba(15,23,42,0.08)';
    this.ctx.stroke();

    // 3. Active gradient progress arc
    const clampedProgress = Math.max(0, Math.min(1, this.progress));
    if (clampedProgress > 0.0001) {
      const startAngle = -Math.PI / 2;
      const endAngle = startAngle + clampedProgress * Math.PI * 2;

      const grad = this.ctx.createLinearGradient(cx - ringR, cy - ringR, cx + ringR, cy + ringR);
      grad.addColorStop(0, startHex);
      grad.addColorStop(1, endHex);

      // Soft ambient glow behind active arc
      this.ctx.save();
      this.ctx.beginPath();
      this.ctx.arc(cx, cy, ringR, startAngle, endAngle, false);
      this.ctx.lineWidth = 17;
      this.ctx.lineCap = 'round';
      this.ctx.globalAlpha = this.isDark ? 0.24 : 0.16;
      this.ctx.strokeStyle = startHex;
      this.ctx.stroke();
      this.ctx.restore();

      // Main crisp gradient arc
      this.ctx.beginPath();
      this.ctx.arc(cx, cy, ringR, startAngle, endAngle, false);
      this.ctx.lineWidth = 11;
      this.ctx.lineCap = 'round';
      this.ctx.strokeStyle = grad;
      this.ctx.stroke();

      // Glowing tip dot
      const tipX = cx + Math.cos(endAngle) * ringR;
      const tipY = cy + Math.sin(endAngle) * ringR;
      this.ctx.beginPath();
      this.ctx.arc(tipX, tipY, 5, 0, Math.PI * 2);
      this.ctx.fillStyle = '#FFFFFF';
      this.ctx.fill();
      this.ctx.lineWidth = 2.5;
      this.ctx.strokeStyle = endHex;
      this.ctx.stroke();
    }
  }

  private getStatusBadgeText(): string {
    const cur = this.getCurrentPhase();
    const baseLabel = cur === TimerPhase.BREAK && this.isLongBreak ? '长休息中' : getPhaseLabel(cur);
    if (this.isRunning) {
      return baseLabel;
    }
    if (cur === TimerPhase.COUNT_UP) {
      return this.displaySeconds > 0 ? '正计时 · 已暂停' : '正计时 · 待开始';
    }
    if (this.progress > 0.0001) {
      return `${baseLabel} · 已暂停`;
    }
    return `${baseLabel} · 待开始`;
  }

  private getTimeFontSize(): number {
    const scale = Math.max(0.76, Math.min(1.0, this.dialSize / 244.0));
    const base = this.displaySeconds >= 3600 ? 38 : 50;
    return Math.round(base * scale);
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Canvas(this.ctx)
        .width(this.dialSize)
        .height(this.dialSize)
        .onReady(() => {
          this.canvasReady = true;
          this.drawDial();
        })
        .onAreaChange(() => {
          if (this.canvasReady) {
            this.drawDial();
          }
        })

      Column({ space: 6 }) {
        // Phase status badge
        Row({ space: 6 }) {
          Column()
            .width(7)
            .height(7)
            .borderRadius(4)
            .backgroundColor(getPhaseAccentHex(this.getCurrentPhase()))
            .opacity(this.isRunning ? 1.0 : 0.45)

          Text(this.getStatusBadgeText())
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(1)
        }
        .padding({ left: 12, right: 12, top: 4, bottom: 4 })
        .borderRadius(16)
        .backgroundColor($r('app.color.surface_pill'))

        // Crisp tabular time display (scales safely with dialSize and H:MM:SS)
        Text(formatSeconds(this.displaySeconds))
          .fontSize(this.getTimeFontSize())
          .minFontSize(24)
          .maxFontSize(this.getTimeFontSize())
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .fontFeature('"tnum" 1')
          .letterSpacing(1)
          .maxLines(1)
          .constraintSize({ maxWidth: Math.round(this.dialSize * 0.72) })

        if (this.captionText.length > 0) {
          Text(this.captionText)
            .fontSize(11)
            .fontColor($r('app.color.text_tertiary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ maxWidth: Math.round(this.dialSize * 0.66) })
            .textAlign(TextAlign.Center)
        }
      }
      .alignItems(HorizontalAlign.Center)
    }
    .width(this.dialSize)
    .height(this.dialSize)
  }
}
