import {
  AmbientSoundId,
  formatSeconds,
  getAmbientSoundOption,
  getPhaseAccentHex,
  getPhaseLabel,
  splitClockParts,
  TimerPhase
} from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { SoundMixerSheet } from '../components/SoundMixerSheet';

interface ImmersiveRouteParams {
  forceLandscape?: boolean;
}

@Entry
@Component
struct ImmersivePage {
  @StorageProp(StoreKeys.PHASE) phase: string = TimerPhase.FOCUS;
  @StorageProp(StoreKeys.RUNNING) isRunning: boolean = false;
  @StorageProp(StoreKeys.REMAINING_SEC) remainingSeconds: number = 1500;
  @StorageProp(StoreKeys.TOTAL_SEC) totalSeconds: number = 1500;
  @StorageProp(StoreKeys.ELAPSED_SEC) elapsedSeconds: number = 0;
  @StorageProp(StoreKeys.ACTIVE_TASK_TITLE) activeTaskTitle: string = '';
  @StorageProp(StoreKeys.SELECTED_SOUND) selectedSound: string = AmbientSoundId.NONE;
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.DND_ENABLED) dndEnabled: boolean = true;
  @StorageProp(StoreKeys.DND_ACTIVE) dndActive: boolean = false;

  @State controlsVisible: boolean = true;
  @State showSoundSheet: boolean = false;
  @State breathScale: number = 1.0;
  @State preferLandscape: boolean = false;
  @State isLandscapeLayout: boolean = false;
  @State viewportWidth: number = 360;

  private controller: PomodoroController = PomodoroController.getInstance();
  private hideControlsTimer: number = -1;

  private getCurrentPhase(): TimerPhase {
    if (this.phase === TimerPhase.BREAK) {
      return TimerPhase.BREAK;
    }
    if (this.phase === TimerPhase.COUNT_UP) {
      return TimerPhase.COUNT_UP;
    }
    return TimerPhase.FOCUS;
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

  onPageShow(): void {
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
    this.controller.setImmersiveActive(true, this.preferLandscape);
    this.scheduleAutoHideControls();
    this.startBreathAnimation();
  }

  private startBreathAnimation(): void {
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
    this.controller.setImmersiveActive(false, false);
    this.clearHideTimer();
  }

  aboutToDisappear(): void {
    this.controller.setImmersiveActive(false, false);
    this.clearHideTimer();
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
    this.preferLandscape = !this.preferLandscape;
    this.isLandscapeLayout = this.preferLandscape;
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
    return partCount > 2 ? 104 : 122;
  }

  private getTileFontSize(partCount: number): number {
    return partCount > 2 ? 64 : 84;
  }

  @Builder
  landscapeDeskClockView() {
    Column({ space: 10 }) {
      // Phase pill
      Row({ space: 6 }) {
        Column()
          .width(7)
          .height(7)
          .borderRadius(4)
          .backgroundColor(getPhaseAccentHex(this.getCurrentPhase()))
        Text(this.getCurrentPhase() === TimerPhase.COUNT_UP ? '横屏正计时' : `${getPhaseLabel(this.getCurrentPhase())} · 倒计时`)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor('#B3FFFFFF')
          .letterSpacing(1.2)
      }
      .padding({ left: 14, right: 14, top: 4, bottom: 4 })
      .borderRadius(14)
      .backgroundColor('#14FFFFFF')

      // Flip-clock inspired frosted glass digit tiles (auto-scaled to viewportWidth)
      Row({ space: 10 }) {
        ForEach(splitClockParts(this.getDisplaySeconds()), (part: string, idx: number) => {
          Row({ space: 10 }) {
            if (idx > 0) {
              Text(':')
                .fontSize(splitClockParts(this.getDisplaySeconds()).length > 2 ? 54 : 64)
                .fontWeight(FontWeight.Lighter)
                .fontColor('#73FFFFFF')
            }
            Stack({ alignContent: Alignment.Center }) {
              Text(part)
                .fontSize(this.getTileFontSize(splitClockParts(this.getDisplaySeconds()).length))
                .fontWeight(FontWeight.Medium)
                .fontColor('#F5FFFFFF')
                .fontFeature('"tnum" 1')
                .letterSpacing(2)

              // Subtle flip-clock horizontal center hairline
              Divider()
                .color('#14000000')
                .strokeWidth(1.5)
                .width('100%')
            }
            .width(this.getTileWidth(splitClockParts(this.getDisplaySeconds()).length))
            .height(this.getTileHeight(splitClockParts(this.getDisplaySeconds()).length))
            .borderRadius(22)
            .backgroundColor('#14FFFFFF')
            .border({ width: 0.8, color: '#1FFFFFFF' })
          }
          .alignItems(VerticalAlign.Center)
        }, (part: string, idx: number) => `tile_${idx}_${part}_${this.viewportWidth}`)
      }
      .alignItems(VerticalAlign.Center)

      // Progress bar + task & status strip
      Progress({ value: this.getProgressPercent(), total: 100, type: ProgressType.Linear })
        .width(240)
        .height(3)
        .color(getPhaseAccentHex(this.getCurrentPhase()))
        .backgroundColor('#1AFFFFFF')

      Row({ space: 14 }) {
        Text(this.activeTaskTitle ? this.activeTaskTitle : '专注当下，屏蔽外界喧嚣')
          .fontSize(13)
          .fontColor('#80FFFFFF')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        if (this.dndActive) {
          Row({ space: 4 }) {
            Image($r('app.media.ic_dnd'))
              .width(12)
              .height(12)
              .fillColor('#A5B4FC')
            Text('免打扰中')
              .fontSize(11)
              .fontColor('#A5B4FC')
          }
        }

        if (this.selectedSound !== AmbientSoundId.NONE) {
          Row({ space: 4 }) {
            Image($r('app.media.ic_sound'))
              .width(12)
              .height(12)
              .fillColor('#80FFFFFF')
            Text(getAmbientSoundOption(this.selectedSound as AmbientSoundId).name)
              .fontSize(11)
              .fontColor('#66FFFFFF')
          }
        }
      }
    }
    .alignItems(HorizontalAlign.Center)
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  portraitClockView() {
    Column({ space: 18 }) {
      // Phase pill
      Row({ space: 6 }) {
        Column()
          .width(7)
          .height(7)
          .borderRadius(4)
          .backgroundColor(getPhaseAccentHex(this.getCurrentPhase()))
        Text(getPhaseLabel(this.getCurrentPhase()))
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#B3FFFFFF')
          .letterSpacing(1.5)
      }
      .padding({ left: 14, right: 14, top: 6, bottom: 6 })
      .borderRadius(16)
      .backgroundColor('#14FFFFFF')

      // Giant ultra-legible tabular clock
      Text(formatSeconds(this.getDisplaySeconds()))
        .fontSize(this.getDisplaySeconds() >= 3600 ? 64 : 84)
        .fontWeight(FontWeight.Lighter)
        .fontColor('#F5FFFFFF')
        .fontFeature('"tnum" 1')
        .letterSpacing(2)

      // Subtle thin progress bar
      Progress({ value: this.getProgressPercent(), total: 100, type: ProgressType.Linear })
        .width(210)
        .height(3)
        .color(getPhaseAccentHex(this.getCurrentPhase()))
        .backgroundColor('#1AFFFFFF')

      // Active task caption
      Text(this.activeTaskTitle ? this.activeTaskTitle : '专注当下，屏蔽外界喧嚣')
        .fontSize(15)
        .fontColor('#80FFFFFF')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .padding({ left: 32, right: 32 })

      if (this.dndActive || this.selectedSound !== AmbientSoundId.NONE) {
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
          if (this.selectedSound !== AmbientSoundId.NONE) {
            Row({ space: 5 }) {
              Image($r('app.media.ic_sound'))
                .width(13)
                .height(13)
                .fillColor('#80FFFFFF')
              Text(getAmbientSoundOption(this.selectedSound as AmbientSoundId).name)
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
          colors: [
            ['#06080D', 0.0],
            ['#0B0F18', 0.5],
            ['#06080D', 1.0]
          ]
        })
        .onClick(() => {
          this.toggleControlsVisibility();
        })

      // Ambient breathing halo behind clock (non-interactive)
      Column()
        .width(this.isLandscapeLayout ? 360 : 300)
        .height(this.isLandscapeLayout ? 240 : 300)
        .borderRadius(150)
        .backgroundColor(getPhaseAccentHex(this.getCurrentPhase()))
        .opacity(this.isRunning ? 0.14 : 0.07)
        .blur(85)
        .scale({ x: this.breathScale, y: this.breathScale })
        .hitTestBehavior(HitTestMode.None)

      // Adaptive Clock Centerpiece
      if (this.isLandscapeLayout) {
        this.landscapeDeskClockView()
      } else {
        this.portraitClockView()
      }

      // Independent compact top & bottom control bars (zero event bubbling!)
      if (this.controlsVisible) {
        // Top control bar (compact pills fit comfortably on 360vp portrait and wide landscape)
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
            .onClick(() => {
              this.toggleClockCountMode();
            })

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
          .height(34)
          .padding({ left: 10, right: 11 })
          .borderRadius(17)
          .backgroundColor(this.dndEnabled ? '#336366F1' : '#1AFFFFFF')
          .onClick(() => {
            this.controller.toggleDndEnabled();
            this.scheduleAutoHideControls();
          })

          Blank()

          // Orientation switch pill
          Button(this.preferLandscape ? '竖屏' : '横屏')
            .height(34)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#E6FFFFFF')
            .backgroundColor('#1FFFFFFF')
            .borderRadius(17)
            .padding({ left: 11, right: 11 })
            .onClick(() => {
              this.toggleOrientation();
            })

          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.ic_exit_fullscreen'))
              .width(19)
              .height(19)
              .fillColor('#E6FFFFFF')
          }
          .width(38)
          .height(38)
          .backgroundColor('#1AFFFFFF')
          .onClick(() => {
            this.getUIContext().getRouter().back();
          })
        }
        .width('100%')
        .padding({ left: 16, right: 16 })
        .position({ x: 0, y: this.isLandscapeLayout ? 14 : Math.max(24, this.topSafeVp + 8) })
        .transition(TransitionEffect.OPACITY.animation({ duration: 240 }))

        // Bottom immersive transport controls
        Row({ space: 18 }) {
          Button({ type: ButtonType.Circle }) {
            Image(this.selectedSound === AmbientSoundId.NONE ? $r('app.media.ic_sound_off') : $r('app.media.ic_sound'))
              .width(20)
              .height(20)
              .fillColor(this.selectedSound === AmbientSoundId.NONE ? '#B3FFFFFF' : getPhaseAccentHex(this.getCurrentPhase()))
          }
          .width(48)
          .height(48)
          .backgroundColor('#1AFFFFFF')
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
          .width(132)
          .height(48)
          .borderRadius(24)
          .backgroundColor(getPhaseAccentHex(this.getCurrentPhase()))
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
          .onClick(() => {
            this.controller.resetTimer();
            this.scheduleAutoHideControls();
          })

          if (this.getCurrentPhase() === TimerPhase.COUNT_UP) {
            Button({ type: ButtonType.Circle }) {
              Image($r('app.media.ic_check'))
                .width(20)
                .height(20)
                .fillColor(this.elapsedSeconds >= 60 ? '#FFFFFF' : '#66FFFFFF')
            }
            .width(48)
            .height(48)
            .backgroundColor(this.elapsedSeconds >= 60 ? '#1A9E86' : '#1AFFFFFF')
            .onClick(() => {
              this.controller.finishCountUpSession();
              this.scheduleAutoHideControls();
            })
          }
        }
        .justifyContent(FlexAlign.Center)
        .width('100%')
        .padding({ bottom: this.isLandscapeLayout ? 18 : Math.max(36, this.bottomSafeVp + 20) })
        .position({ x: 0, y: '100%' })
        .markAnchor({ x: 0, y: '100%' })
        .transition(TransitionEffect.OPACITY.animation({ duration: 240 }))
      }
    }
    .width('100%')
    .height('100%')
    .onAreaChange((_oldArea: Area, newArea: Area) => {
      const w = Number(newArea.width);
      const h = Number(newArea.height);
      if (w > 0 && h > 0) {
        this.viewportWidth = w;
        this.isLandscapeLayout = w > h;
      }
    })
    .bindSheet($$this.showSoundSheet, this.soundSheetBuilder(), {
      detents: [SheetSize.MEDIUM, SheetSize.LARGE],
      backgroundColor: $r('app.color.page_bg'),
      blurStyle: BlurStyle.Thick,
      showClose: false,
      onDisappear: () => {
        this.scheduleAutoHideControls();
      }
    })
  }
}
