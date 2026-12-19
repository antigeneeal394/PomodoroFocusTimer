import {
  AmbientSoundId,
  formatSeconds,
  getAmbientSoundOption,
  getPhaseAccentHex,
  getPhaseLabel,
  TimerPhase
} from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { SoundMixerSheet } from '../components/SoundMixerSheet';

@Entry
@Component
struct ImmersivePage {
  @StorageProp(StoreKeys.PHASE) phase: string = TimerPhase.FOCUS;
  @StorageProp(StoreKeys.RUNNING) isRunning: boolean = false;
  @StorageProp(StoreKeys.REMAINING_SEC) remainingSeconds: number = 1500;
  @StorageProp(StoreKeys.TOTAL_SEC) totalSeconds: number = 1500;
  @StorageProp(StoreKeys.ACTIVE_TASK_TITLE) activeTaskTitle: string = '';
  @StorageProp(StoreKeys.SELECTED_SOUND) selectedSound: string = AmbientSoundId.NONE;
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.DND_ENABLED) dndEnabled: boolean = true;
  @StorageProp(StoreKeys.DND_ACTIVE) dndActive: boolean = false;

  @State controlsVisible: boolean = true;
  @State showSoundSheet: boolean = false;
  @State breathScale: number = 1.0;

  private controller: PomodoroController = PomodoroController.getInstance();
  private hideControlsTimer: number = -1;

  private getCurrentPhase(): TimerPhase {
    if (this.phase === TimerPhase.SHORT_BREAK) {
      return TimerPhase.SHORT_BREAK;
    }
    if (this.phase === TimerPhase.LONG_BREAK) {
      return TimerPhase.LONG_BREAK;
    }
    return TimerPhase.FOCUS;
  }

  private getProgressPercent(): number {
    if (this.totalSeconds <= 0) {
      return 0;
    }
    const elapsed = Math.max(0, this.totalSeconds - this.remainingSeconds);
    return Math.min(100, Math.round((elapsed / this.totalSeconds) * 100));
  }

  onPageShow(): void {
    this.controller.setImmersiveActive(true);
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
    this.controller.setImmersiveActive(false);
    this.clearHideTimer();
  }

  aboutToDisappear(): void {
    this.controller.setImmersiveActive(false);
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

  @Builder
  soundSheetBuilder() {
    SoundMixerSheet({
      onClose: () => {
        this.showSoundSheet = false;
      }
    })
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

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // Dedicated background tap layer (sits BEHIND controls so button taps never bubble to toggle controls)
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

      // Ambient breathing halo behind the giant clock (non-interactive)
      Column()
        .width(310)
        .height(310)
        .borderRadius(155)
        .backgroundColor(getPhaseAccentHex(this.getCurrentPhase()))
        .opacity(this.isRunning ? 0.14 : 0.07)
        .blur(85)
        .scale({ x: this.breathScale, y: this.breathScale })
        .hitTestBehavior(HitTestMode.None)

      // Center Giant Minimalist Clock (passes taps through to background toggle layer)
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

        // Giant ultra-legible tabular countdown
        Text(formatSeconds(this.remainingSeconds))
          .fontSize(84)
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

      // Tap-to-reveal floating controls as independent compact top/bottom bars
      // (occupy only their own height, so middle screen taps reach background layer and button taps never bubble)
      if (this.controlsVisible) {
        // Top control bar (DND quick toggle + Exit fullscreen)
        Row() {
          Button() {
            Row({ space: 6 }) {
              Image($r('app.media.ic_dnd'))
                .width(15)
                .height(15)
                .fillColor(this.dndEnabled ? '#A5B4FC' : '#99FFFFFF')
              Text(this.dndEnabled ? '免打扰 已开' : '免打扰 已关')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.dndEnabled ? '#E0E7FF' : '#99FFFFFF')
            }
          }
          .height(36)
          .padding({ left: 13, right: 14 })
          .borderRadius(18)
          .backgroundColor(this.dndEnabled ? '#336366F1' : '#1AFFFFFF')
          .onClick(() => {
            this.controller.toggleDndEnabled();
            this.scheduleAutoHideControls();
          })

          Blank()

          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.ic_exit_fullscreen'))
              .width(20)
              .height(20)
              .fillColor('#E6FFFFFF')
          }
          .width(42)
          .height(42)
          .backgroundColor('#1AFFFFFF')
          .onClick(() => {
            this.getUIContext().getRouter().back();
          })
        }
        .width('100%')
        .padding({ left: 24, right: 24 })
        .position({ x: 0, y: Math.max(24, this.topSafeVp + 8) })
        .transition(TransitionEffect.OPACITY.animation({ duration: 240 }))

        // Bottom immersive transport controls
        Row({ space: 20 }) {
          Button({ type: ButtonType.Circle }) {
            Image(this.selectedSound === AmbientSoundId.NONE ? $r('app.media.ic_sound_off') : $r('app.media.ic_sound'))
              .width(20)
              .height(20)
              .fillColor(this.selectedSound === AmbientSoundId.NONE ? '#B3FFFFFF' : getPhaseAccentHex(this.getCurrentPhase()))
          }
          .width(50)
          .height(50)
          .backgroundColor('#1AFFFFFF')
          .onClick(() => {
            this.clearHideTimer();
            this.showSoundSheet = true;
          })

          Button() {
            Row({ space: 8 }) {
              Image(this.isRunning ? $r('app.media.ic_pause') : $r('app.media.ic_play'))
                .width(20)
                .height(20)
                .fillColor('#FFFFFF')
              Text(this.isRunning ? '暂停' : '开始')
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor('#FFFFFF')
            }
          }
          .width(136)
          .height(52)
          .borderRadius(26)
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
          .width(50)
          .height(50)
          .backgroundColor('#1AFFFFFF')
          .onClick(() => {
            this.controller.resetTimer();
            this.scheduleAutoHideControls();
          })
        }
        .justifyContent(FlexAlign.Center)
        .width('100%')
        .padding({ bottom: Math.max(36, this.bottomSafeVp + 20) })
        .position({ x: 0, y: '100%' })
        .markAnchor({ x: 0, y: '100%' })
        .transition(TransitionEffect.OPACITY.animation({ duration: 240 }))
      }
    }
    .width('100%')
    .height('100%')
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
