import { formatSeconds, getPhaseEndHex, getPhaseAccentHex, getPhaseLabel, TimerPhase } from '../model/PomodoroModels';

@Component
export struct TimerRingCanvas {
  @Prop @Watch('drawDial') progress: number = 0;
  @Prop @Watch('drawDial') phase: string = TimerPhase.FOCUS;
  @Prop @Watch('drawDial') isDark: boolean = false;
  @Prop @Watch('drawDial') isRunning: boolean = false;
  @Prop remainingSeconds: number = 1500;
  @Prop completedCycles: number = 0;
  @Prop longBreakInterval: number = 4;
  @Prop dialSize: number = 276;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private canvasReady: boolean = false;

  private getCurrentPhase(): TimerPhase {
    if (this.phase === TimerPhase.SHORT_BREAK) {
      return TimerPhase.SHORT_BREAK;
    }
    if (this.phase === TimerPhase.LONG_BREAK) {
      return TimerPhase.LONG_BREAK;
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

    // 1. Subtle 60-tick precision watch dial on outer perimeter
    for (let i = 0; i < 60; i++) {
      const angle = (i / 60) * Math.PI * 2 - Math.PI / 2;
      const isMajor = i % 5 === 0;
      const tickLen = isMajor ? 7 : 3.5;
      const r1 = outerTickR - tickLen;
      const r2 = outerTickR;
      const x1 = cx + Math.cos(angle) * r1;
      const y1 = cy + Math.sin(angle) * r1;
      const x2 = cx + Math.cos(angle) * r2;
      const y2 = cy + Math.sin(angle) * r2;

      this.ctx.beginPath();
      this.ctx.moveTo(x1, y1);
      this.ctx.lineTo(x2, y2);
      this.ctx.lineWidth = isMajor ? 1.6 : 1.0;
      this.ctx.lineCap = 'round';
      if (this.isDark) {
        this.ctx.strokeStyle = isMajor ? 'rgba(255,255,255,0.28)' : 'rgba(255,255,255,0.11)';
      } else {
        this.ctx.strokeStyle = isMajor ? 'rgba(17,20,26,0.22)' : 'rgba(17,20,26,0.09)';
      }
      this.ctx.stroke();
    }

    // 2. Soft recessed background track ring
    this.ctx.beginPath();
    this.ctx.arc(cx, cy, ringR, 0, Math.PI * 2);
    this.ctx.lineWidth = 12;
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
      this.ctx.lineWidth = 18;
      this.ctx.lineCap = 'round';
      this.ctx.globalAlpha = this.isDark ? 0.24 : 0.16;
      this.ctx.strokeStyle = startHex;
      this.ctx.stroke();
      this.ctx.restore();

      // Main crisp gradient arc
      this.ctx.beginPath();
      this.ctx.arc(cx, cy, ringR, startAngle, endAngle, false);
      this.ctx.lineWidth = 12;
      this.ctx.lineCap = 'round';
      this.ctx.strokeStyle = grad;
      this.ctx.stroke();

      // Glowing tip dot
      const tipX = cx + Math.cos(endAngle) * ringR;
      const tipY = cy + Math.sin(endAngle) * ringR;
      this.ctx.beginPath();
      this.ctx.arc(tipX, tipY, 5.5, 0, Math.PI * 2);
      this.ctx.fillStyle = '#FFFFFF';
      this.ctx.fill();
      this.ctx.lineWidth = 2.5;
      this.ctx.strokeStyle = endHex;
      this.ctx.stroke();
    }
  }

  private getCycleDots(): number[] {
    const count = Math.max(2, Math.min(8, this.longBreakInterval));
    const arr: number[] = [];
    for (let i = 0; i < count; i++) {
      arr.push(i);
    }
    return arr;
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

      Column({ space: 8 }) {
        // Phase status badge
        Row({ space: 6 }) {
          Column()
            .width(7)
            .height(7)
            .borderRadius(4)
            .backgroundColor(getPhaseAccentHex(this.getCurrentPhase()))
            .opacity(this.isRunning ? 1 : 0.45)

          Text(this.isRunning ? getPhaseLabel(this.getCurrentPhase()) : `${getPhaseLabel(this.getCurrentPhase())} · 待开始`)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_secondary'))
        }
        .padding({ left: 12, right: 12, top: 5, bottom: 5 })
        .borderRadius(16)
        .backgroundColor($r('app.color.surface_pill'))

        // Crisp tabular countdown
        Text(formatSeconds(this.remainingSeconds))
          .fontSize(54)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .fontFeature('"tnum" 1')
          .letterSpacing(1)

        // Cycle progress dots toward long break
        Row({ space: 7 }) {
          ForEach(this.getCycleDots(), (idx: number) => {
            Column()
              .width(idx < this.completedCycles ? 8 : 6)
              .height(idx < this.completedCycles ? 8 : 6)
              .borderRadius(4)
              .backgroundColor(idx < this.completedCycles
                ? getPhaseAccentHex(this.getCurrentPhase())
                : $r('app.color.ring_track'))
          }, (idx: number) => `cycle_${idx}`)
        }
        .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Center)
    }
    .width(this.dialSize)
    .height(this.dialSize)
  }
}
