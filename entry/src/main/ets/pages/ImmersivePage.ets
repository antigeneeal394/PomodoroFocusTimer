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
  @StorageProp(StoreKeys.IS_LONG_BREAK) isLongBreak: boolean = false;
  @StorageProp(StoreKeys.REMAINING_SEC) remainingSeconds: number = 1500;
  @StorageProp(StoreKeys.TOTAL_SEC) totalSeconds: number = 1500;
  @StorageProp(StoreKeys.ELAPSED_SEC) elapsedSeconds: number = 0;
  @StorageProp(StoreKeys.SELECTED_PLANT) selectedPlant: string = PlantSpeciesId.PINE;
  @StorageProp(StoreKeys.SELECTED_TAG_LABEL) selectedTagLabel: string = '学习';
  @StorageProp(StoreKeys.SOUND_SCENE_ID) soundSceneId: string = AmbientSoundId.NONE;
  @StorageProp(StoreKeys.SOUND_SUMMARY) soundSummary: string = '静谧无声';
  @StorageProp(StoreKeys.SOUND_ACTIVE_COUNT) soundActiveCount: number = 0;
  @StorageProp(StoreKeys.EXIT_IMMERSIVE_TICK) @Watch('onExitImmersiveRequest') exitImmersiveTick: number = 0;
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
  private lastHandledExitTick: number = 0;

  pageTransition(): void {
    PageTransitionEnter({ type: RouteType.Push, duration: 240, curve: Curve.FastOutSlowIn })
      .opacity(0)
      .scale({ x: 0.96, y: 0.96 });
    PageTransitionExit({ type: RouteType.Pop, duration: 200, curve: Curve.FastOutSlowIn })
      .opacity(0)
      .scale({ x: 0.96, y: 0.96 });
  }

  aboutToAppear(): void {
    this.lastHandledExitTick = this.exitImmersiveTick;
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

  onBackPress(): boolean {
    this.controller.setImmersiveActive(false, false);
    return false;
  }

  private onExitImmersiveRequest(): void {
    if (this.exitImmersiveTick > this.lastHandledExitTick) {
      this.lastHandledExitTick = this.exitImmersiveTick;
      this.showSoundSheet = false;
      this.exitImmersive();
    }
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

  private getBadgeText(): string {
    const cur = this.currentPhase();
    if (cur === TimerPhase.BREAK) {
      return this.isLongBreak ? '长休恢复 · 放松远眺' : '轻休片刻 · 静心舒展';
    }
    return `${this.selectedTagLabel} · ${getPlantSpeciesMeta(this.selectedPlant).name}`;
  }

  private getPrimaryControlLabel(): string {
    const cur = this.currentPhase();
    if (cur === TimerPhase.BREAK) {
      if (this.isRunning) {
        return '暂停休息';
      }
      return this.remainingSeconds < this.totalSeconds ? '继续休息' : '开始休息';
    }
    if (cur === TimerPhase.COUNT_UP) {
      if (this.isRunning) {
        return '暂停计时';
      }
      return this.elapsedSeconds > 0 ? '继续计时' : '开始自由计时';
    }
    if (this.isRunning) {
      return '暂停专注';
    }
    return this.remainingSeconds < this.totalSeconds ? '继续专注' : '开始专注';
  }

  private getShowcasePlant(): PlantSpeciesId {
    return this.currentPhase() === TimerPhase.BREAK
      ? PlantSpeciesId.LOTUS
      : normalizePlantSpecies(this.selectedPlant);
  }

  private getShowcaseStage(): number {
    if (this.currentPhase() === TimerPhase.BREAK) {
      return 3;
    }
    return this.isRunning ? computeGrowthStage(this.getProgress(), true, false) : 3;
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
    Column({ space: this.preferLandscape ? 4 : 6 }) {
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width(partCount >= 3 ? (this.preferLandscape ? 82 : 88) : (this.preferLandscape ? 104 : 118))
          .height(partCount >= 3 ? (this.preferLandscape ? 86 : 98) : (this.preferLandscape ? 98 : 128))
          .borderRadius(20)
          .backgroundColor('#182420')
          .border({ width: 0.8, color: 'rgba(234, 244, 238, 0.14)' })

        Divider()
          .width(partCount >= 3 ? (this.preferLandscape ? 82 : 88) : (this.preferLandscape ? 104 : 118))
          .color('#99000000')
          .strokeWidth(1.5)

        Text(splitClockParts(this.getDisplaySeconds())[slotIndex] || '00')
          .fontSize(partCount >= 3 ? (this.preferLandscape ? 42 : 46) : (this.preferLandscape ? 54 : 62))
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

      // Center Zen Showcase — adapts cleanly to Landscape (horizontal Row) vs Portrait (vertical Column)
      if (this.preferLandscape && !this.isFlipClockMode) {
        Row({ space: 28 }) {
          PlantThumbnailCanvas({
            plantId: this.getShowcasePlant(),
            stage: this.getShowcaseStage(),
            withered: false,
            isDark: true,
            canvasSize: 122,
            trackVisibility: true
          })

          Column({ space: 10 }) {
            Row({ space: 8 }) {
              Column()
                .width(7)
                .height(7)
                .borderRadius(4)
                .backgroundColor(this.currentPhase() === TimerPhase.BREAK ? '#6CCBE0' : '#6DD4A6')
              Text(this.getBadgeText())
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor('rgba(234, 244, 238, 0.84)')
                .maxLines(1)
            }
            .padding({ left: 12, right: 12, top: 5, bottom: 5 })
            .borderRadius(15)
            .backgroundColor('rgba(255, 255, 255, 0.08)')

            Text(formatSeconds(this.getDisplaySeconds()))
              .fontSize(64)
              .fontWeight(FontWeight.Lighter)
              .fontColor('#F0F7F3')
              .fontFeature('"tnum" 1')
              .letterSpacing(3)
              .maxLines(1)

            Progress({
              value: Math.round(this.getProgress() * 100),
              total: 100,
              type: ProgressType.Linear
            })
              .width(210)
              .height(4)
              .color(this.currentPhase() === TimerPhase.BREAK ? '#6CCBE0' : '#6DD4A6')
              .backgroundColor('rgba(234, 244, 238, 0.14)')
              .style({ strokeWidth: 4 })
          }
          .alignItems(HorizontalAlign.Start)
        }
        .alignItems(VerticalAlign.Center)
        .translate({ x: this.burnInX, y: this.burnInY })
        .hitTestBehavior(HitTestMode.None)
      } else {
        Column({ space: this.preferLandscape ? 12 : 18 }) {
          Row({ space: 8 }) {
            Column()
              .width(7)
              .height(7)
              .borderRadius(4)
              .backgroundColor(this.currentPhase() === TimerPhase.BREAK ? '#6CCBE0' : '#6DD4A6')
            Text(this.getBadgeText())
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor('rgba(234, 244, 238, 0.82)')
              .maxLines(1)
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
                plantId: this.getShowcasePlant(),
                stage: this.getShowcaseStage(),
                withered: false,
                isDark: true,
                canvasSize: 154,
                trackVisibility: true
              })

              Text(formatSeconds(this.getDisplaySeconds()))
                .fontSize(74)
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
            .color(this.currentPhase() === TimerPhase.BREAK ? '#6CCBE0' : '#6DD4A6')
            .backgroundColor('rgba(234, 244, 238, 0.14)')
            .style({ strokeWidth: 4 })
        }
        .alignItems(HorizontalAlign.Center)
        .translate({ x: this.burnInX, y: this.burnInY })
        .hitTestBehavior(HitTestMode.None)
      }

      // Floating Top Bar (tap backdrop to show/hide)
      if (this.showControls) {
        Row({ space: 8 }) {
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
            .padding({ left: 12, right: 12 })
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
            .padding({ left: 12, right: 12 })
            .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .onClick(() => {
              this.preferLandscape = !this.preferLandscape;
              this.controller.setImmersiveActive(true, this.preferLandscape);
            })

          Button({ type: ButtonType.Capsule }) {
            Text(this.soundActiveCount > 0 ? this.soundSummary : '声景')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.soundActiveCount > 0 ? '#6DD4A6' : '#EEF6F1')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .height(34)
          .constraintSize({ maxWidth: 108 })
          .backgroundColor('rgba(255, 255, 255, 0.12)')
          .padding({ left: 12, right: 12 })
          .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
          .accessibilityText('潮汐白噪音场景')
          .onClick(() => {
            this.showSoundSheet = true;
          })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: Math.max(16, this.topSafeVp) })
        .position({ x: 0, y: 0 })
        .hitTestBehavior(HitTestMode.Transparent)
        .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.FastOutSlowIn }))

        // Floating Bottom Play/Pause Control
        Row({ space: 14 }) {
          Button(this.getPrimaryControlLabel())
            .backgroundColor(this.isRunning
              ? 'rgba(255, 255, 255, 0.16)'
              : (this.currentPhase() === TimerPhase.BREAK ? '#1D6478' : '#236B52'))
            .animation({ duration: 180, curve: Curve.FastOutSlowIn })
            .height(46)
            .padding({ left: 28, right: 28 })
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .borderRadius(23)
            .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
            .onClick(() => {
              this.controller.toggleStartPause();
            })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ bottom: this.preferLandscape ? Math.max(14, this.bottomSafeVp) : Math.max(24, this.bottomSafeVp + 12) })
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
