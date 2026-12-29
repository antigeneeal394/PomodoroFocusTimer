import {
  AmbientSoundId,
  computeGrowthStage,
  formatSeconds,
  getAmbientSoundOption,
  getPlantSpeciesMeta,
  normalizePlantSpecies,
  PlantSpeciesId,
  splitClockParts,
  TimerPhase
} from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { PlantThumbnailCanvas } from '../components/PlantRenderer';
import { SoundSceneSheet } from '../components/SoundSceneSheet';

@Entry
@Component
struct ImmersivePage {
  @StorageProp(StoreKeys.PHASE) phase: string = TimerPhase.FOCUS;
  @StorageProp(StoreKeys.RUNNING) isRunning: boolean = false;
  @StorageProp(StoreKeys.REMAINING_SEC) remainingSeconds: number = 1500;
  @StorageProp(StoreKeys.TOTAL_SEC) totalSeconds: number = 1500;
  @StorageProp(StoreKeys.ELAPSED_SEC) elapsedSeconds: number = 0;
  @StorageProp(StoreKeys.SELECTED_PLANT) selectedPlant: string = PlantSpeciesId.PINE;
  @StorageProp(StoreKeys.SELECTED_TAG_LABEL) selectedTagLabel: string = '学习';
  @StorageProp(StoreKeys.SOUND_SCENE_ID) soundSceneId: string = AmbientSoundId.NONE;
  @StorageProp(StoreKeys.SOUND_SUMMARY) soundSummary: string = '静谧无声';
  @StorageProp(StoreKeys.SOUND_ACTIVE_COUNT) soundActiveCount: number = 0;
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;

  @State showControls: boolean = true;
  @State isFlipClockMode: boolean = false;
  @State preferLandscape: boolean = false;
  @State showSoundSheet: boolean = false;
  @State burnInX: number = 0;
  @State burnInY: number = 0;

  private controller: PomodoroController = PomodoroController.getInstance();
  private burnInTimerId: number = -1;
  private burnInTick: number = 0;

  pageTransition(): void {
    PageTransitionEnter({ type: RouteType.Push, duration: 240, curve: Curve.FastOutSlowIn })
      .opacity(0)
      .scale({ x: 0.96, y: 0.96 });
    PageTransitionExit({ type: RouteType.Pop, duration: 200, curve: Curve.FastOutSlowIn })
      .opacity(0)
      .scale({ x: 0.96, y: 0.96 });
  }

  onPageShow(): void {
    this.controller.setImmersiveActive(true, this.preferLandscape);
    this.startBurnInShift();
  }

  onPageHide(): void {
    this.stopBurnInShift();
    this.controller.setImmersiveActive(false, false);
  }

  aboutToDisappear(): void {
    this.stopBurnInShift();
    this.controller.setImmersiveActive(false, false);
  }

  private startBurnInShift(): void {
    this.stopBurnInShift();
    this.burnInTimerId = setInterval(() => {
      this.burnInTick = (this.burnInTick + 1) % 4;
      const offsets: number[][] = [[0, 0], [3, -2], [-3, 2], [2, 3]];
      this.burnInX = offsets[this.burnInTick][0];
      this.burnInY = offsets[this.burnInTick][1];
    }, 60000);
  }

  private stopBurnInShift(): void {
    if (this.burnInTimerId !== -1) {
      clearInterval(this.burnInTimerId);
      this.burnInTimerId = -1;
    }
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

  private getDisplaySeconds(): number {
    return this.currentPhase() === TimerPhase.COUNT_UP ? this.elapsedSeconds : this.remainingSeconds;
  }

  private getProgress(): number {
    if (this.currentPhase() === TimerPhase.COUNT_UP) {
      return (this.elapsedSeconds % 3600) / 3600;
    }
    if (this.totalSeconds <= 0) {
      return 0;
    }
    return Math.max(0, Math.min(1, (this.totalSeconds - this.remainingSeconds) / this.totalSeconds));
  }

  private exitImmersive(): void {
    this.controller.setImmersiveActive(false, false);
    try {
      this.getUIContext().getRouter().back();
    } catch (err) {
      // Ignore in previewer
    }
  }

  @Builder
  soundSheetBuilder() {
    SoundSceneSheet({
      onClose: () => {
        this.showSoundSheet = false;
      }
    })
  }

  @Builder
  flipTileCard(slotIndex: number, unit: string, partCount: number) {
    Column({ space: 6 }) {
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width(partCount >= 3 ? 88 : 118)
          .height(partCount >= 3 ? 98 : 128)
          .borderRadius(20)
          .backgroundColor('#182420')
          .border({ width: 0.8, color: 'rgba(234, 244, 238, 0.14)' })

        Divider()
          .width(partCount >= 3 ? 88 : 118)
          .color('#99000000')
          .strokeWidth(1.5)

        Text(splitClockParts(this.getDisplaySeconds())[slotIndex] || '00')
          .fontSize(partCount >= 3 ? 46 : 62)
          .fontWeight(FontWeight.Bold)
          .fontColor('#EEF6F1')
          .fontFeature('"tnum" 1')
          .maxLines(1)
      }

      Text(unit)
        .fontSize(11)
        .fontColor('rgba(234, 244, 238, 0.55)')
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // Deep atmospheric night backdrop matching current soundscape
      Column()
        .linearGradient({
          angle: 180,
          colors: [
            [getAmbientSoundOption(this.soundSceneId).darkGradTop, 0.0],
            ['#090D0B', 1.0]
          ]
        })
        .width('100%')
        .height('100%')
        .onClick(() => {
          this.getUIContext().animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => {
            this.showControls = !this.showControls;
          });
        })

      // Center Zen Showcase (Botanical Growth or Flip Clock)
      Column({ space: 18 }) {
        Row({ space: 8 }) {
          Column()
            .width(7)
            .height(7)
            .borderRadius(4)
            .backgroundColor('#6DD4A6')
          Text(`${this.selectedTagLabel} · ${getPlantSpeciesMeta(this.selectedPlant).name}`)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor('rgba(234, 244, 238, 0.82)')
        }
        .padding({ left: 14, right: 14, top: 6, bottom: 6 })
        .borderRadius(16)
        .backgroundColor('rgba(255, 255, 255, 0.08)')

        if (this.isFlipClockMode) {
          Row({ space: 12 }) {
            if (splitClockParts(this.getDisplaySeconds()).length >= 3) {
              this.flipTileCard(0, '时', 3)
              this.flipTileCard(1, '分', 3)
              this.flipTileCard(2, '秒', 3)
            } else {
              this.flipTileCard(0, '分', 2)
              this.flipTileCard(1, '秒', 2)
            }
          }
        } else {
          Column({ space: 16 }) {
            PlantThumbnailCanvas({
              plantId: normalizePlantSpecies(this.selectedPlant),
              stage: this.isRunning ? computeGrowthStage(this.getProgress(), true, false) : 3,
              withered: false,
              isDark: true,
              canvasSize: this.preferLandscape ? 116 : 154
            })

            Text(formatSeconds(this.getDisplaySeconds()))
              .fontSize(this.preferLandscape ? 66 : 74)
              .fontWeight(FontWeight.Lighter)
              .fontColor('#F0F7F3')
              .fontFeature('"tnum" 1')
              .letterSpacing(3)
              .maxLines(1)
          }
          .alignItems(HorizontalAlign.Center)
        }

        // Minimal progress hairline
        Progress({
          value: Math.round(this.getProgress() * 100),
          total: 100,
          type: ProgressType.Linear
        })
          .width(200)
          .height(4)
          .color('#6DD4A6')
          .backgroundColor('rgba(234, 244, 238, 0.14)')
          .style({ strokeWidth: 4 })
      }
      .alignItems(HorizontalAlign.Center)
      .translate({ x: this.burnInX, y: this.burnInY })
      .hitTestBehavior(HitTestMode.None)

      // Floating Top Bar (tap backdrop to show/hide)
      if (this.showControls) {
        Row({ space: 10 }) {
          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.ic_exit_fullscreen'))
              .width(18)
              .height(18)
              .fillColor('#EEF6F1')
          }
          .width(40)
          .height(40)
          .backgroundColor('rgba(255, 255, 255, 0.12)')
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
          .accessibilityText('退出全屏禅境')
          .onClick(() => {
            this.exitImmersive();
          })

          Blank()

          Button(this.isFlipClockMode ? '植物视图' : '翻页时钟')
            .height(34)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#EEF6F1')
            .backgroundColor('rgba(255, 255, 255, 0.12)')
            .borderRadius(17)
            .padding({ left: 13, right: 13 })
            .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .onClick(() => {
              this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                this.isFlipClockMode = !this.isFlipClockMode;
              });
            })

          Button(this.preferLandscape ? '竖屏' : '横屏')
            .height(34)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#EEF6F1')
            .backgroundColor('rgba(255, 255, 255, 0.12)')
            .borderRadius(17)
            .padding({ left: 13, right: 13 })
            .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .onClick(() => {
              this.preferLandscape = !this.preferLandscape;
              this.controller.setImmersiveActive(true, this.preferLandscape);
            })

          Button(this.soundActiveCount > 0 ? this.soundSummary : '声景')
            .height(34)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.soundActiveCount > 0 ? '#6DD4A6' : '#EEF6F1')
            .backgroundColor('rgba(255, 255, 255, 0.12)')
            .borderRadius(17)
            .padding({ left: 13, right: 13 })
            .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .onClick(() => {
              this.showSoundSheet = true;
            })
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: Math.max(18, this.topSafeVp) })
        .position({ x: 0, y: 0 })
        .hitTestBehavior(HitTestMode.Transparent)
        .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.FastOutSlowIn }))

        // Floating Bottom Play/Pause Control
        Row({ space: 14 }) {
          Button(this.isRunning ? '暂停专注' : '继续专注')
            .backgroundColor(this.isRunning ? 'rgba(255, 255, 255, 0.16)' : '#236B52')
            .animation({ duration: 180, curve: Curve.FastOutSlowIn })
            .height(48)
            .padding({ left: 28, right: 28 })
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .borderRadius(24)
            .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
            .onClick(() => {
              this.controller.toggleStartPause();
            })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ bottom: Math.max(24, this.bottomSafeVp + 12) })
        .position({ x: 0, y: '100%' })
        .markAnchor({ x: 0, y: '100%' })
        .hitTestBehavior(HitTestMode.Transparent)
        .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.FastOutSlowIn }))
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#090D0B')
    .bindSheet($$this.showSoundSheet, this.soundSheetBuilder(), {
      detents: [SheetSize.MEDIUM, SheetSize.LARGE],
      dragBar: true,
      scrollSizeMode: ScrollSizeMode.CONTINUOUS,
      backgroundColor: $r('app.color.page_bg'),
      blurStyle: BlurStyle.NONE,
      preferType: SheetType.CENTER
    })
  }
}
