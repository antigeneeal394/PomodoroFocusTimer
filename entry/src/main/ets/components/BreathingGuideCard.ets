@Component
export struct BreathingGuideCard {
  onClose?: () => void;

  @State phaseLabel: string = '缓慢吸气';
  @State phaseTip: string = '用鼻轻吸，让腹部自然鼓起';
  @State phaseCountdown: number = 4;
  @State orbScale: number = 0.76;
  @State cycleCount: number = 1;

  private timerId: number = -1;
  private initTimerId: number = -1;
  private tickInCycle: number = 0;
  private isCardVisible: boolean = true;

  aboutToAppear(): void {
    this.phaseLabel = '缓慢吸气';
    this.phaseTip = '用鼻深吸，放松双肩与眼周';
    this.phaseCountdown = 4;
    this.orbScale = 0.76;
    this.startBreathingLoop(true);
  }

  aboutToDisappear(): void {
    this.stopBreathingLoop();
  }

  private startBreathingLoop(withInitialPulse: boolean): void {
    this.stopBreathingLoop();
    if (withInitialPulse) {
      this.initTimerId = setTimeout(() => {
        this.initTimerId = -1;
        this.runOrbAnimation(3800, 1.12);
      }, 60);
    }
    this.timerId = setInterval(() => {
      this.tickInCycle = (this.tickInCycle + 1) % 14;
      if (this.tickInCycle === 0) {
        this.cycleCount += 1;
      }
      this.applyTick(this.tickInCycle);
    }, 1000);
  }

  private stopBreathingLoop(): void {
    if (this.initTimerId !== -1) {
      clearTimeout(this.initTimerId);
      this.initTimerId = -1;
    }
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  private runOrbAnimation(durationMs: number, targetScale: number): void {
    try {
      this.getUIContext().animateTo({ duration: durationMs, curve: Curve.EaseInOut }, () => {
        this.orbScale = targetScale;
      });
    } catch (err) {
      this.orbScale = targetScale;
    }
  }

  private applyTick(step: number): void {
    if (step < 4) {
      this.phaseLabel = '缓慢吸气';
      this.phaseTip = '用鼻深吸，放松双肩与眼周';
      this.phaseCountdown = 4 - step;
      if (step === 0) {
        this.runOrbAnimation(3800, 1.12);
      }
    } else if (step < 8) {
      this.phaseLabel = '轻柔屏息';
      this.phaseTip = '停留片刻，感受内心安静下来';
      this.phaseCountdown = 8 - step;
    } else {
      this.phaseLabel = '缓缓呼气';
      this.phaseTip = '匀速呼出，释放上一轮紧绷感';
      this.phaseCountdown = 14 - step;
      if (step === 8) {
        this.runOrbAnimation(5800, 0.76);
      }
    }
  }

  build() {
    Row({ space: 10 }) {
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width(48)
          .height(48)
          .borderRadius(24)
          .backgroundColor($r('app.color.accent_break_soft'))
          .scale({ x: this.orbScale, y: this.orbScale })

        Column() {
          Text(`${this.phaseCountdown}`)
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .fontFeature('"tnum" 1')
        }
        .width(34)
        .height(34)
        .borderRadius(17)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor($r('app.color.accent_break_fill'))
        .scale({ x: this.orbScale, y: this.orbScale })
      }
      .width(58)
      .height(58)
      .accessibilityGroup(true)
      .accessibilityText(`正念呼吸引导，当前${this.phaseLabel}，剩余 ${this.phaseCountdown} 秒`)

      Column({ space: 3 }) {
        Text(`4-4-6 正念呼吸 · 第 ${this.cycleCount} 轮`)
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.accent_break'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')

        Text(this.phaseLabel)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)

        Text(this.phaseTip)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Button('收起')
        .height(32)
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_secondary'))
        .backgroundColor($r('app.color.surface_pill'))
        .borderRadius(16)
        .padding({ left: 10, right: 10 })
        .responseRegion({ x: 0, y: -4, width: '100%', height: 40 })
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
        .onClick(() => {
          if (this.onClose) {
            this.onClose();
          }
        })
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 10, bottom: 10 })
    .borderRadius(20)
    .backgroundColor($r('app.color.surface_card_solid'))
    .border({ width: 0.8, color: $r('app.color.accent_break') })
    .onVisibleAreaChange([0.0, 0.01], (_isExpanding: boolean, currentRatio: number) => {
      const visible = currentRatio > 0;
      if (visible === this.isCardVisible) {
        return;
      }
      this.isCardVisible = visible;
      if (visible) {
        this.startBreathingLoop(false);
      } else {
        this.stopBreathingLoop();
      }
    })
  }
}
