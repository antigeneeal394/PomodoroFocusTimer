import {
  formatEstimatedEndTime,
  formatSeconds,
  formatTimeHMS,
  getClockStyleLabel,
  getPhaseAccentHex,
  getPhaseEndHex,
  getPhaseFillHex,
  getPhaseLabel,
  getWeekdayShort,
  LandscapeClockStyle,
  splitClockParts,
  TimerPhase
} from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { SoundMixerSheet } from '../components/SoundMixerSheet';

interface ImmersiveRouteParams {
  forceLandscape?: boolean;
}

interface OffsetPoint {
  x: number;
  y: number;
}

@Entry
@Component
struct ImmersivePage {
  pageTransition() {
    PageTransitionEnter({ type: RouteType.Push, duration: 240, curve: Curve.FastOutSlowIn })
      .opacity(0)
      .scale({ x: 0.96, y: 0.96 });
    PageTransitionExit({ type: RouteType.Pop, duration: 200, curve: Curve.FastOutSlowIn })
      .opacity(0)
      .scale({ x: 0.96, y: 0.96 });
  }

  @StorageProp(StoreKeys.PHASE) phase: string = TimerPhase.FOCUS;
  @StorageProp(StoreKeys.RUNNING) isRunning: boolean = false;
  @StorageProp(StoreKeys.IS_LONG_BREAK) isLongBreak: boolean = false;
  @StorageProp(StoreKeys.REMAINING_SEC) remainingSeconds: number = 1500;
  @StorageProp(StoreKeys.TOTAL_SEC) totalSeconds: number = 1500;
  @StorageProp(StoreKeys.ELAPSED_SEC) elapsedSeconds: number = 0;
  @StorageProp(StoreKeys.ACTIVE_TASK_TITLE) activeTaskTitle: string = '';
  @StorageProp(StoreKeys.SOUND_MIX_LABEL) soundMixLabel: string = '静音';
  @StorageProp(StoreKeys.SOUND_ACTIVE_COUNT) soundActiveCount: number = 0;
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.DND_ENABLED) dndEnabled: boolean = true;
  @StorageProp(StoreKeys.DND_ACTIVE) dndActive: boolean = false;
  @StorageProp(StoreKeys.LANDSCAPE_STYLE) landscapeStyle: string = LandscapeClockStyle.FLIP;

  @State controlsVisible: boolean = true;
  @State showSoundSheet: boolean = false;
  @State breathScale: number = 1.0;
  @State preferLandscape: boolean = false;
  @State isLandscapeLayout: boolean = false;
  @State viewportWidth: number = 360;
  @State viewportHeight: number = 780;
  @State burnInOffsetX: number = 0;
  @State burnInOffsetY: number = 0;
  @State wallClockTime: string = formatTimeHMS(Date.now());
  @State wallClockDate: string = '';

  private controller: PomodoroController = PomodoroController.getInstance();
  private hideControlsTimer: number = -1;
  private burnInTimer: number = -1;
  private wallClockTimer: number = -1;
  private burnInIndex: number = 0;
  private hasInitializedOrientation: boolean = false;
  private clockDateObj: Date = new Date();
  private readonly burnInPoints: OffsetPoint[] = [
    { x: 0, y: 0 },
    { x: 4, y: -3 },
    { x: -3, y: -4 },
    { x: -4, y: 3 },
    { x: 3, y: 4 },
    { x: 5, y: 0 },
    { x: -5, y: 0 },
    { x: 0, y: 4 }
  ];

  private getCurrentPhase(): TimerPhase {
    if (this.phase === TimerPhase.BREAK) {
      return TimerPhase.BREAK;
    }
    if (this.phase === TimerPhase.COUNT_UP) {
      return TimerPhase.COUNT_UP;
    }
    return TimerPhase.FOCUS;
  }

  private getActivePhaseDisplayLabel(): string {
    const cur = this.getCurrentPhase();
    if (cur === TimerPhase.BREAK && this.isLongBreak) {
      return '长休息中';
    }
    return getPhaseLabel(cur);
  }

  private getFocusElapsedSeconds(): number {
    if (this.getCurrentPhase() !== TimerPhase.FOCUS) {
      return 0;
    }
    return Math.max(0, this.totalSeconds - this.remainingSeconds);
  }

  private canFinishFocusEarly(): boolean {
    return this.getCurrentPhase() === TimerPhase.FOCUS && this.getFocusElapsedSeconds() >= 60;
  }

  private getCurrentClockStyle(): LandscapeClockStyle {
    if (this.landscapeStyle === LandscapeClockStyle.DUAL) {
      return LandscapeClockStyle.DUAL;
    }
    if (this.landscapeStyle === LandscapeClockStyle.AURORA) {
      return LandscapeClockStyle.AURORA;
    }
    return LandscapeClockStyle.FLIP;
  }

  private getDisplaySeconds(): number {
    return this.getCurrentPhase() === TimerPhase.COUNT_UP ? this.elapsedSeconds : this.remainingSeconds;
  }

  private getProgressPercent(): number {
    if (this.getCurrentPhase() === TimerPhase.COUNT_UP) {
      return Math.min(100, Math.round(((this.elapsedSeconds % 60) / 60) * 100));
    }
    if (this.totalSeconds <= 0) {
      return 0;
    }
    const elapsed = Math.max(0, this.totalSeconds - this.remainingSeconds);
    return Math.min(100, Math.round((elapsed / this.totalSeconds) * 100));
  }

  private handleResetRequest(): void {
    const cur = this.getCurrentPhase();
    const activeElapsed = cur === TimerPhase.COUNT_UP
      ? this.elapsedSeconds
      : (cur === TimerPhase.FOCUS ? this.getFocusElapsedSeconds() : 0);
    if (activeElapsed >= 60) {
      this.clearHideTimer();
      const mins = Math.max(1, Math.round(activeElapsed / 60));
      this.getUIContext().showAlertDialog({
        title: '重置当前专注？',
        message: `当前已专注约 ${mins} 分钟，重置将清空本轮进度不计入统计。`,
        primaryButton: {
          value: '继续专注',
          action: () => {
            this.scheduleAutoHideControls();
          }
        },
        secondaryButton: {
          value: '确认重置',
          fontColor: $r('app.color.danger'),
          action: () => {
            this.controller.resetTimer();
            this.scheduleAutoHideControls();
          }
        }
      });
      return;
    }
    this.controller.resetTimer();
    this.scheduleAutoHideControls();
  }

  private handleEarlyFinishRequest(): void {
    const elapsedSec = this.getFocusElapsedSeconds();
    if (elapsedSec < 60) {
      return;
    }
    this.clearHideTimer();
    const mins = Math.max(1, Math.round(elapsedSec / 60));
    this.getUIContext().showAlertDialog({
      title: '提前完成本次专注？',
      message: `已专注 ${mins} 分钟，确认后将计入统计并进入休息阶段。`,
      primaryButton: {
        value: '继续专注',
        action: () => {
          this.scheduleAutoHideControls();
        }
      },
      secondaryButton: {
        value: '提前结算',
        fontColor: $r('app.color.accent_break'),
        action: () => {
          this.controller.finishFocusEarly();
          this.scheduleAutoHideControls();
        }
      }
    });
  }

  private updateWallClock(): void {
    const nowMs = Date.now();
    this.clockDateObj.setTime(nowMs);
    const nextTime = formatTimeHMS(nowMs);
    if (nextTime !== this.wallClockTime) {
      this.wallClockTime = nextTime;
    }
    const nextDate = `${this.clockDateObj.getMonth() + 1}月${this.clockDateObj.getDate()}日 · ${getWeekdayShort(this.clockDateObj)}`;
    if (nextDate !== this.wallClockDate) {
      this.wallClockDate = nextDate;
    }
  }

  private startCompanionTimers(): void {
    this.stopCompanionTimers();
    this.updateWallClock();
    // 250ms polling with change guard guarantees crisp second transitions without phase drift
    this.wallClockTimer = setInterval(() => {
      this.updateWallClock();
    }, 250);
    // OLED anti-burn-in gentle pixel micro-shift every 60 seconds
    this.burnInTimer = setInterval(() => {
      this.burnInIndex = (this.burnInIndex + 1) % this.burnInPoints.length;
      const pt = this.burnInPoints[this.burnInIndex];
      this.getUIContext().animateTo({ duration: 1200, curve: Curve.EaseInOut }, () => {
        this.burnInOffsetX = pt.x;
        this.burnInOffsetY = pt.y;
      });
    }, 60000);
  }

  private stopCompanionTimers(): void {
    if (this.wallClockTimer !== -1) {
      clearInterval(this.wallClockTimer);
      this.wallClockTimer = -1;
    }
    if (this.burnInTimer !== -1) {
      clearInterval(this.burnInTimer);
      this.burnInTimer = -1;
    }
  }

  aboutToAppear(): void {
    this.startCompanionTimers();
  }

  onPageShow(): void {
    if (!this.hasInitializedOrientation) {
      let wantLandscape = this.controller.getSettings().landscapeClockEnabled;
      try {
        const rawParams = this.getUIContext().getRouter().getParams() as ImmersiveRouteParams | undefined;
        if (rawParams && typeof rawParams.forceLandscape === 'boolean') {
          wantLandscape = rawParams.forceLandscape;
        }
      } catch (err) {
        // Fallback to settings preference
      }
      this.preferLandscape = wantLandscape;
      this.isLandscapeLayout = wantLandscape;
      this.hasInitializedOrientation = true;
    }
    this.controller.setImmersiveActive(true, this.preferLandscape);
    this.scheduleAutoHideControls();
    this.startBreathAnimation();
    this.startCompanionTimers();
  }

  private startBreathAnimation(): void {
    this.breathScale = 1.0;
    this.getUIContext().animateTo({
      duration: 3400,
      curve: Curve.EaseInOut,
      iterations: -1,
      playMode: PlayMode.Alternate
    }, () => {
      this.breathScale = 1.14;
    });
  }

  onPageHide(): void {
    // Only pause local companion timers when backgrounded/locked; keep immersive state intact
    this.breathScale = 1.0;
    this.clearHideTimer();
    this.stopCompanionTimers();
  }

  aboutToDisappear(): void {
    this.controller.setImmersiveActive(false, false);
    this.clearHideTimer();
    this.stopCompanionTimers();
  }

  private clearHideTimer(): void {
    if (this.hideControlsTimer !== -1) {
      clearTimeout(this.hideControlsTimer);
      this.hideControlsTimer = -1;
    }
  }

  private scheduleAutoHideControls(): void {
    this.clearHideTimer();
    this.hideControlsTimer = setTimeout(() => {
      if (this.isRunning && !this.showSoundSheet) {
        this.getUIContext().animateTo({ duration: 320, curve: Curve.EaseInOut }, () => {
          this.controlsVisible = false;
        });
      }
    }, 4500);
  }

  private toggleControlsVisibility(): void {
    this.getUIContext().animateTo({ duration: 260, curve: Curve.EaseInOut }, () => {
      this.controlsVisible = !this.controlsVisible;
    });
    if (this.controlsVisible) {
      this.scheduleAutoHideControls();
    } else {
      this.clearHideTimer();
    }
  }

  private toggleOrientation(): void {
    const nextLandscape = !this.isLandscapeLayout;
    this.preferLandscape = nextLandscape;
    this.isLandscapeLayout = nextLandscape;
    this.controller.setImmersiveActive(true, this.preferLandscape);
    this.scheduleAutoHideControls();
  }

  private toggleClockCountMode(): void {
    const cur = this.getCurrentPhase();
    if (cur === TimerPhase.COUNT_UP) {
      this.controller.switchPhase(TimerPhase.FOCUS);
    } else {
      this.controller.switchPhase(TimerPhase.COUNT_UP);
    }
    this.scheduleAutoHideControls();
  }

  @Builder
  soundSheetBuilder() {
    SoundMixerSheet({
      onClose: () => {
        this.showSoundSheet = false;
      }
    })
  }

  private getTileWidth(partCount: number): number {
    if (partCount > 2) {
      return Math.max(88, Math.min(136, Math.floor((this.viewportWidth - 130) / 3)));
    }
    return Math.max(118, Math.min(172, Math.floor((this.viewportWidth - 110) / 2)));
  }

  private getTileHeight(partCount: number): number {
    const maxSafe = Math.max(76, Math.min(126, Math.floor(this.viewportHeight - 235)));
    const preferred = partCount > 2 ? 104 : 122;
    return Math.min(preferred, maxSafe);
  }

  private getTileFontSize(partCount: number): number {
    const h = this.getTileHeight(partCount);
    const preferred = partCount > 2 ? 64 : 84;
    return Math.min(preferred, Math.max(42, Math.floor(h * 0.68)));
  }

  @Builder
  statusStripBuilder() {
    Row({ space: 12 }) {
      Text(this.activeTaskTitle ? this.activeTaskTitle : '专注当下，屏蔽外界喧嚣')
        .fontSize(13)
        .fontColor('#80FFFFFF')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: Math.max(120, Math.min(240, Math.floor(this.viewportWidth * 0.40))) })

      if (this.isRunning && this.getCurrentPhase() !== TimerPhase.COUNT_UP && this.remainingSeconds > 0) {
        Text(`预计 ${formatEstimatedEndTime(this.remainingSeconds)} 结束`)
          .fontSize(11)
          .fontColor('#99FFFFFF')
          .fontFeature('"tnum" 1')
          .maxLines(1)
      }

      if (this.dndActive) {
        Row({ space: 4 }) {
          Image($r('app.media.ic_dnd'))
            .width(12)
            .height(12)
            .fillColor('#A5B4FC')
          Text('免打扰中')
            .fontSize(11)
            .fontColor('#A5B4FC')
            .maxLines(1)
        }
      }

      if (this.soundActiveCount > 0) {
        Row({ space: 4 }) {
          Image($r('app.media.ic_sound'))
            .width(12)
            .height(12)
            .fillColor('#80FFFFFF')
          Text(this.soundMixLabel)
            .fontSize(11)
            .fontColor('#66FFFFFF')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ maxWidth: 100 })
        }
      }
    }
    .justifyContent(FlexAlign.Center)
    .constraintSize({ maxWidth: '92%' })
  }

  @Builder
  flipTileCard(slotIndex: number, unit: string, partCount: number) {
    Stack({ alignContent: Alignment.Center }) {
      Text(splitClockParts(this.getDisplaySeconds())[slotIndex] || '00')
        .fontSize(this.getTileFontSize(partCount))
        .fontWeight(FontWeight.Medium)
        .fontColor('#F5FFFFFF')
        .fontFeature('"tnum" 1')
        .letterSpacing(2)

      Divider()
        .color('#14000000')
        .strokeWidth(1.5)
        .width('100%')

      Text(unit)
        .fontSize(10)
        .fontColor('#59FFFFFF')
        .position({ x: '100%', y: '100%' })
        .markAnchor({ x: 20, y: 20 })
    }
    .width(this.getTileWidth(partCount))
    .height(this.getTileHeight(partCount))
    .borderRadius(22)
    .backgroundColor('#14FFFFFF')
    .border({ width: 0.8, color: '#1FFFFFFF' })
  }

  // Style 1: FLIP (Classic Flip-Clock Frosted Tiles)
  @Builder
  landscapeFlipView() {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        Column()
          .width(7)
          .height(7)
          .borderRadius(4)
          .backgroundColor(getPhaseAccentHex(this.getCurrentPhase()))
        Text(this.getCurrentPhase() === TimerPhase.COUNT_UP ? '横屏正计时' : `${this.getActivePhaseDisplayLabel()} · 倒计时`)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor('#B3FFFFFF')
          .letterSpacing(1.2)
        Text('·')
          .fontSize(12)
          .fontColor('#4DFFFFFF')
        Text(this.wallClockTime)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor('#CCFFFFFF')
          .fontFeature('"tnum" 1')
      }
      .padding({ left: 14, right: 14, top: 4, bottom: 4 })
      .borderRadius(14)
      .backgroundColor('#14FFFFFF')

      Row({ space: 10 }) {
        if (this.getDisplaySeconds() >= 3600) {
          this.flipTileCard(0, '时', 3)
          Text(':')
            .fontSize(54)
            .fontWeight(FontWeight.Lighter)
            .fontColor('#73FFFFFF')
          this.flipTileCard(1, '分', 3)
          Text(':')
            .fontSize(54)
            .fontWeight(FontWeight.Lighter)
            .fontColor('#73FFFFFF')
          this.flipTileCard(2, '秒', 3)
        } else {
          this.flipTileCard(0, '分', 2)
          Text(':')
            .fontSize(64)
            .fontWeight(FontWeight.Lighter)
            .fontColor('#73FFFFFF')
          this.flipTileCard(1, '秒', 2)
        }
      }
      .alignItems(VerticalAlign.Center)

      Progress({ value: this.getProgressPercent(), total: 100, type: ProgressType.Linear })
        .width(240)
        .height(3)
        .color(getPhaseAccentHex(this.getCurrentPhase()))
        .backgroundColor('#1AFFFFFF')

      this.statusStripBuilder()
    }
    .alignItems(HorizontalAlign.Center)
    .hitTestBehavior(HitTestMode.None)
  }

  // Style 2: DUAL (Left System Wall Clock HH:MM:SS + Right Focus Timer)
  @Builder
  landscapeDualView() {
    Row({ space: 18 }) {
      // Left: System Wall Clock & Date (precise to seconds)
      Column({ space: 6 }) {
        Text('当前时间')
          .fontSize(12)
          .fontColor('#66FFFFFF')
          .letterSpacing(1.5)
        Text(this.wallClockTime)
          .fontSize(48)
          .minFontSize(26)
          .maxFontSize(48)
          .maxLines(1)
          .fontWeight(FontWeight.Lighter)
          .fontColor('#E6FFFFFF')
          .fontFeature('"tnum" 1')
          .letterSpacing(1.5)
        Text(this.wallClockDate)
          .fontSize(13)
          .fontColor('#80FFFFFF')
      }
      .alignItems(HorizontalAlign.Center)
      .layoutWeight(1)

      // Subtle vertical separator
      Column()
        .width(1)
        .height(110)
        .backgroundColor('#1FFFFFFF')

      // Right: Pomodoro / Count-Up Timer
      Column({ space: 8 }) {
        Row({ space: 6 }) {
          Column()
            .width(7)
            .height(7)
            .borderRadius(4)
            .backgroundColor(getPhaseAccentHex(this.getCurrentPhase()))
          Text(this.getActivePhaseDisplayLabel())
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#CCFFFFFF')
        }
        .padding({ left: 12, right: 12, top: 4, bottom: 4 })
        .borderRadius(12)
        .backgroundColor('#14FFFFFF')

        Text(formatSeconds(this.getDisplaySeconds()))
          .fontSize(this.getDisplaySeconds() >= 3600 ? 48 : 62)
          .minFontSize(28)
          .maxFontSize(62)
          .maxLines(1)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFFFF')
          .fontFeature('"tnum" 1')
          .letterSpacing(1.5)

        Progress({ value: this.getProgressPercent(), total: 100, type: ProgressType.Linear })
          .width('78%')
          .constraintSize({ maxWidth: 190 })
          .height(4)
          .color(getPhaseAccentHex(this.getCurrentPhase()))
          .backgroundColor('#1AFFFFFF')

        Text(this.isRunning && this.getCurrentPhase() !== TimerPhase.COUNT_UP && this.remainingSeconds > 0
          ? `${this.activeTaskTitle ? `${this.activeTaskTitle} · ` : ''}预计 ${formatEstimatedEndTime(this.remainingSeconds)} 结束`
          : (this.activeTaskTitle ? this.activeTaskTitle : '双显桌面时钟'))
          .fontSize(12)
          .fontColor('#80FFFFFF')
          .fontFeature('"tnum" 1')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Center)
      .layoutWeight(1)
    }
    .width('90%')
    .padding({ left: 18, right: 18, top: 20, bottom: 20 })
    .borderRadius(28)
    .backgroundColor('#0DFFFFFF')
    .border({ width: 0.8, color: '#1AFFFFFF' })
    .alignItems(VerticalAlign.Center)
    .hitTestBehavior(HitTestMode.None)
  }

  // Style 3: AURORA (Ultra-Minimal Oversized Digits + Luminous Aurora Bar)
  @Builder
  landscapeAuroraView() {
    Column({ space: 12 }) {
      Text(this.getCurrentPhase() === TimerPhase.COUNT_UP
        ? `AURORA · 正计时心流 · ${this.wallClockTime}`
        : `AURORA · ${this.getActivePhaseDisplayLabel()} · ${this.wallClockTime}`)
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(getPhaseEndHex(this.getCurrentPhase()))
        .fontFeature('"tnum" 1')
        .letterSpacing(2)

      Text(formatSeconds(this.getDisplaySeconds()))
        .fontSize(this.getDisplaySeconds() >= 3600 ? 74 : 98)
        .minFontSize(46)
        .maxFontSize(98)
        .maxLines(1)
        .fontWeight(FontWeight.Lighter)
        .fontColor('#FAFFFFFF')
        .fontFeature('"tnum" 1')
        .letterSpacing(4)

      // Luminous gradient aurora bar
      Stack({ alignContent: Alignment.Start }) {
        Column()
          .width(280)
          .height(6)
          .borderRadius(3)
          .backgroundColor('#1AFFFFFF')

        Column()
          .width(Math.max(12, Math.round((this.getProgressPercent() / 100) * 280)))
          .height(6)
          .borderRadius(3)
          .linearGradient({
            angle: 90,
            colors: [
              [getPhaseAccentHex(this.getCurrentPhase()), 0.0],
              [getPhaseEndHex(this.getCurrentPhase()), 1.0]
            ]
          })
          .shadow({
            radius: 14,
            color: getPhaseAccentHex(this.getCurrentPhase()),
            offsetX: 0,
            offsetY: 0
          })
      }

      this.statusStripBuilder()
    }
    .alignItems(HorizontalAlign.Center)
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  portraitClockView() {
    Column({ space: 16 }) {
      // Live System Clock precise to seconds (HH:MM:SS) + Date
      Column({ space: 4 }) {
        Text(this.wallClockTime)
          .fontSize(28)
          .fontWeight(FontWeight.Lighter)
          .fontColor('#CCFFFFFF')
          .fontFeature('"tnum" 1')
          .letterSpacing(2)
          .maxLines(1)
        if (this.wallClockDate.length > 0) {
          Text(this.wallClockDate)
            .fontSize(12)
            .fontColor('#66FFFFFF')
        }
      }
      .alignItems(HorizontalAlign.Center)

      Row({ space: 6 }) {
        Column()
          .width(7)
          .height(7)
          .borderRadius(4)
          .backgroundColor(getPhaseAccentHex(this.getCurrentPhase()))
        Text(this.getActivePhaseDisplayLabel())
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#B3FFFFFF')
          .letterSpacing(1.5)
      }
      .padding({ left: 14, right: 14, top: 6, bottom: 6 })
      .borderRadius(16)
      .backgroundColor('#14FFFFFF')

      Text(formatSeconds(this.getDisplaySeconds()))
        .fontSize(this.getDisplaySeconds() >= 3600 ? 64 : 84)
        .minFontSize(42)
        .maxFontSize(84)
        .maxLines(1)
        .fontWeight(FontWeight.Lighter)
        .fontColor('#F5FFFFFF')
        .fontFeature('"tnum" 1')
        .letterSpacing(2)

      Progress({ value: this.getProgressPercent(), total: 100, type: ProgressType.Linear })
        .width(210)
        .height(3)
        .color(getPhaseAccentHex(this.getCurrentPhase()))
        .backgroundColor('#1AFFFFFF')

      Text(this.activeTaskTitle ? this.activeTaskTitle : '专注当下，屏蔽外界喧嚣')
        .fontSize(15)
        .fontColor('#80FFFFFF')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .padding({ left: 32, right: 32 })

      if (this.isRunning && this.getCurrentPhase() !== TimerPhase.COUNT_UP && this.remainingSeconds > 0) {
        Text(`预计 ${formatEstimatedEndTime(this.remainingSeconds)} 结束`)
          .fontSize(12)
          .fontColor('#99FFFFFF')
          .fontFeature('"tnum" 1')
      }

      if (this.dndActive || this.soundActiveCount > 0) {
        Row({ space: 14 }) {
          if (this.dndActive) {
            Row({ space: 5 }) {
              Image($r('app.media.ic_dnd'))
                .width(13)
                .height(13)
                .fillColor('#A5B4FC')
              Text('免打扰中')
                .fontSize(12)
                .fontColor('#A5B4FC')
            }
          }
          if (this.soundActiveCount > 0) {
            Row({ space: 5 }) {
              Image($r('app.media.ic_sound'))
                .width(13)
                .height(13)
                .fillColor('#80FFFFFF')
              Text(this.soundMixLabel)
                .fontSize(12)
                .fontColor('#66FFFFFF')
            }
          }
        }
      }
    }
    .alignItems(HorizontalAlign.Center)
    .hitTestBehavior(HitTestMode.None)
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // Dedicated background tap layer (sits BEHIND controls so button taps never bubble)
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 180,
          colors: this.isLandscapeLayout && this.getCurrentClockStyle() === LandscapeClockStyle.AURORA
            ? [['#050712', 0.0], ['#0C1226', 0.5], ['#050712', 1.0]]
            : [['#06080D', 0.0], ['#0B0F18', 0.5], ['#06080D', 1.0]]
        })
        .onClick(() => {
          this.toggleControlsVisibility();
        })

      // Ambient breathing halo behind clock (GPU-friendly radialGradient, zero dynamic Gaussian blur overhead)
      Column()
        .width(this.isLandscapeLayout ? 480 : 380)
        .height(this.isLandscapeLayout ? 320 : 380)
        .borderRadius(240)
        .radialGradient({
          center: ['50%', '50%'],
          radius: this.isLandscapeLayout ? 230 : 190,
          colors: [
            [getPhaseAccentHex(this.getCurrentPhase()), 0.0],
            [getPhaseAccentHex(this.getCurrentPhase()), 0.22],
            ['#00000000', 1.0]
          ]
        })
        .opacity(this.getCurrentClockStyle() === LandscapeClockStyle.AURORA && this.isLandscapeLayout
          ? (this.isRunning ? 0.28 : 0.14)
          : (this.isRunning ? 0.18 : 0.09))
        .scale({ x: this.breathScale, y: this.breathScale })
        .hitTestBehavior(HitTestMode.None)

      // Adaptive Clock Centerpiece with OLED Anti-Burn-in Micro-Shift
      Column() {
        if (this.isLandscapeLayout) {
          if (this.getCurrentClockStyle() === LandscapeClockStyle.DUAL) {
            this.landscapeDualView()
          } else if (this.getCurrentClockStyle() === LandscapeClockStyle.AURORA) {
            this.landscapeAuroraView()
          } else {
            this.landscapeFlipView()
          }
        } else {
          this.portraitClockView()
        }
      }
      .offset({ x: this.burnInOffsetX, y: this.burnInOffsetY })
      .hitTestBehavior(HitTestMode.None)

      // Independent compact top & bottom control bars (zero event bubbling!)
      if (this.controlsVisible) {
        Row({ space: 6 }) {
          // Mode switch pill: Countdown <-> Count-Up
          Button(this.getCurrentPhase() === TimerPhase.COUNT_UP ? '倒计时' : '正计时')
            .height(34)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#E6FFFFFF')
            .backgroundColor('#24FFFFFF')
            .borderRadius(17)
            .padding({ left: 11, right: 11 })
            .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.93 })
            .onClick(() => {
              this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                this.toggleClockCountMode();
              });
            })

          // Landscape style cycle pill (shown in landscape where horizontal space is ample)
          if (this.isLandscapeLayout && this.viewportWidth >= 440) {
            Button(getClockStyleLabel(this.getCurrentClockStyle()))
              .height(34)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(getPhaseEndHex(this.getCurrentPhase()))
              .backgroundColor('#1FFFFFFF')
              .borderRadius(17)
              .padding({ left: 11, right: 11 })
              .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.93 })
              .onClick(() => {
                this.getUIContext().animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => {
                  this.controller.cycleLandscapeClockStyle();
                });
                this.scheduleAutoHideControls();
              })
          }

          // DND quick toggle
          Button() {
            Row({ space: 4 }) {
              Image($r('app.media.ic_dnd'))
                .width(14)
                .height(14)
                .fillColor(this.dndEnabled ? '#A5B4FC' : '#99FFFFFF')
              Text(this.dndEnabled ? '免打扰' : '免打扰关')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.dndEnabled ? '#E0E7FF' : '#99FFFFFF')
            }
          }
          .backgroundColor(this.dndEnabled ? '#336366F1' : '#1AFFFFFF')
          .animation({ duration: 180, curve: Curve.FastOutSlowIn })
          .height(34)
          .padding({ left: 10, right: 11 })
          .borderRadius(17)
          .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.93 })
          .onClick(() => {
            this.controller.toggleDndEnabled();
            this.scheduleAutoHideControls();
          })

          Blank()

          // Orientation switch pill
          Button(this.isLandscapeLayout ? '竖屏' : '横屏')
            .height(34)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#E6FFFFFF')
            .backgroundColor('#1FFFFFFF')
            .borderRadius(17)
            .padding({ left: 11, right: 11 })
            .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.93 })
            .onClick(() => {
              this.toggleOrientation();
            })

          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.ic_exit_fullscreen'))
              .width(19)
              .height(19)
              .fillColor('#E6FFFFFF')
          }
          .width(40)
          .height(40)
          .backgroundColor('#1AFFFFFF')
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
          .accessibilityText('退出全屏专注')
          .onClick(() => {
            this.getUIContext().getRouter().back();
          })
        }
        .width('100%')
        .padding({ left: 16, right: 16 })
        .position({ x: 0, y: this.isLandscapeLayout ? 14 : Math.max(24, this.topSafeVp + 8) })
        .hitTestBehavior(HitTestMode.Transparent)
        .transition(TransitionEffect.OPACITY
          .combine(TransitionEffect.translate({ y: -10 }))
          .animation({ duration: 220, curve: Curve.FastOutSlowIn }))

        // Bottom immersive transport controls
        Row({ space: 14 }) {
          Button({ type: ButtonType.Circle }) {
            Image(this.soundActiveCount > 0 ? $r('app.media.ic_sound') : $r('app.media.ic_sound_off'))
              .width(20)
              .height(20)
              .fillColor(this.soundActiveCount > 0 ? getPhaseAccentHex(this.getCurrentPhase()) : '#B3FFFFFF')
          }
          .width(48)
          .height(48)
          .backgroundColor('#1AFFFFFF')
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
          .accessibilityText('打开白噪音混音台')
          .onClick(() => {
            this.clearHideTimer();
            this.showSoundSheet = true;
          })

          Button() {
            Row({ space: 8 }) {
              Image(this.isRunning ? $r('app.media.ic_pause') : $r('app.media.ic_play'))
                .width(19)
                .height(19)
                .fillColor('#FFFFFF')
              Text(this.isRunning ? '暂停' : '开始')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor('#FFFFFF')
            }
          }
          .backgroundColor(getPhaseFillHex(this.getCurrentPhase()))
          .animation({ duration: 200, curve: Curve.FastOutSlowIn })
          .width(132)
          .height(48)
          .borderRadius(24)
          .fontColor('#FFFFFF')
          .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
          .onClick(() => {
            this.controller.toggleStartPause();
            this.scheduleAutoHideControls();
          })

          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.ic_reset'))
              .width(20)
              .height(20)
              .fillColor('#B3FFFFFF')
          }
          .width(48)
          .height(48)
          .backgroundColor('#1AFFFFFF')
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
          .accessibilityText('重置当前计时')
          .onClick(() => {
            this.handleResetRequest();
          })

          if (this.getCurrentPhase() === TimerPhase.COUNT_UP) {
            Button({ type: ButtonType.Circle }) {
              Image($r('app.media.ic_check'))
                .width(20)
                .height(20)
                .fillColor(this.elapsedSeconds >= 60 ? '#FFFFFF' : '#66FFFFFF')
            }
            .backgroundColor(this.elapsedSeconds >= 60 ? '#0F7460' : '#1AFFFFFF')
            .animation({ duration: 200, curve: Curve.FastOutSlowIn })
            .width(48)
            .height(48)
            .fontColor('#FFFFFF')
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
            .accessibilityText('结束并保存正计时')
            .onClick(() => {
              this.controller.finishCountUpSession();
              this.scheduleAutoHideControls();
            })
          } else if (this.canFinishFocusEarly()) {
            Button({ type: ButtonType.Circle }) {
              Image($r('app.media.ic_check'))
                .width(20)
                .height(20)
                .fillColor('#FFFFFF')
            }
            .width(48)
            .height(48)
            .fontColor('#FFFFFF')
            .backgroundColor('#0F7460')
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
            .accessibilityText('提前完成并保存专注')
            .onClick(() => {
              this.handleEarlyFinishRequest();
            })
          }
        }
        .justifyContent(FlexAlign.Center)
        .width('100%')
        .padding({ bottom: this.isLandscapeLayout ? 18 : Math.max(36, this.bottomSafeVp + 20) })
        .position({ x: 0, y: '100%' })
        .markAnchor({ x: 0, y: '100%' })
        .hitTestBehavior(HitTestMode.Transparent)
        .transition(TransitionEffect.OPACITY
          .combine(TransitionEffect.translate({ y: 12 }))
          .animation({ duration: 220, curve: Curve.FastOutSlowIn }))
      }
    }
    .width('100%')
    .height('100%')
    .onAreaChange((_oldArea: Area, newArea: Area) => {
      const w = Number(newArea.width);
      const h = Number(newArea.height);
      if (w > 0 && h > 0) {
        this.viewportWidth = w;
        this.viewportHeight = h;
        this.isLandscapeLayout = w > h;
      }
    })
    .bindSheet($$this.showSoundSheet, this.soundSheetBuilder(), {
      detents: [SheetSize.MEDIUM, SheetSize.LARGE],
      backgroundColor: $r('app.color.page_bg'),
      blurStyle: BlurStyle.Thick,
      scrollSizeMode: ScrollSizeMode.CONTINUOUS,
      showClose: false,
      onDisappear: () => {
        this.scheduleAutoHideControls();
      }
    })
  }
}
