import {
  AmbientSoundId,
  computeGrowthStage,
  formatEstimatedEndTime,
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
  @StorageProp(StoreKeys.FOCUS_MINUTES) focusMinutes: number = 25;
  @StorageProp(StoreKeys.STRICT_MODE) strictMode: boolean = false;
  @StorageProp(StoreKeys.DND_ENABLED) dndEnabled: boolean = false;
  @StorageProp(StoreKeys.SELECTED_PLANT) selectedPlant: string = PlantSpeciesId.PINE;
  @StorageProp(StoreKeys.SELECTED_TAG_LABEL) selectedTagLabel: string = '学习';
  @StorageProp(StoreKeys.SOUND_SCENE_ID) soundSceneId: string = AmbientSoundId.NONE;
  @StorageProp(StoreKeys.SOUND_SUMMARY) soundSummary: string = '静谧无声';
  @StorageProp(StoreKeys.SOUND_ACTIVE_COUNT) soundActiveCount: number = 0;
  @StorageProp(StoreKeys.EXIT_IMMERSIVE_TICK) @Watch('onExitImmersiveRequest') exitImmersiveTick: number = 0;
  @StorageProp(StoreKeys.TOAST_MESSAGE) toastMessage: string = '';
  @StorageProp(StoreKeys.TOAST_TICK) @Watch('onToastUpdate') toastTick: number = 0;
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.LEFT_SAFE_VP) leftSafeVp: number = 0;
  @StorageProp(StoreKeys.RIGHT_SAFE_VP) rightSafeVp: number = 0;

  // Enter directly into Landscape Desk Flip Clock mode (1-tap from Focus page)
  @State showControls: boolean = true;
  @State isFlipClockMode: boolean = true;
  @State preferLandscape: boolean = true;
  @State showSoundSheet: boolean = false;
  @State toastVisible: boolean = false;
  @State viewportW: number = 780;
  @State viewportH: number = 360;
  @State burnInX: number = 0;
  @State burnInY: number = 0;

  private controller: PomodoroController = PomodoroController.getInstance();
  private burnInTimerId: number = -1;
  private toastTimerId: number = -1;
  private burnInTick: number = 0;
  private lastHandledExitTick: number = 0;
  private lastHandledToastTick: number = 0;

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
    this.lastHandledToastTick = this.toastTick;
    this.controller.setImmersiveActive(true, this.preferLandscape);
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
    if (this.toastTimerId !== -1) {
      clearTimeout(this.toastTimerId);
      this.toastTimerId = -1;
    }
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

  private onToastUpdate(): void {
    if (this.toastTick <= this.lastHandledToastTick || !this.toastMessage) {
      return;
    }
    this.lastHandledToastTick = this.toastTick;
    try {
      this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
        this.toastVisible = true;
      });
    } catch (err) {
      this.toastVisible = true;
    }
    if (this.toastTimerId !== -1) {
      clearTimeout(this.toastTimerId);
    }
    this.toastTimerId = setTimeout(() => {
      this.toastTimerId = -1;
      try {
        this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
          this.toastVisible = false;
        });
      } catch (err) {
        this.toastVisible = false;
      }
    }, 2400);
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

  private isLandscapeView(): boolean {
    return this.viewportW > this.viewportH;
  }

  private isPristineFocus(): boolean {
    return this.currentPhase() === TimerPhase.FOCUS && !this.isRunning && this.remainingSeconds === this.totalSeconds;
  }

  private isPristineCountUp(): boolean {
    return this.currentPhase() === TimerPhase.COUNT_UP && !this.isRunning && this.elapsedSeconds === 0;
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

  private getCanFinishEarly(): boolean {
    if (this.currentPhase() === TimerPhase.FOCUS) {
      return (this.totalSeconds - this.remainingSeconds) >= 60;
    }
    if (this.currentPhase() === TimerPhase.COUNT_UP) {
      return this.elapsedSeconds >= 60;
    }
    return false;
  }

  private getAccentHex(): string {
    const cur = this.currentPhase();
    if (cur === TimerPhase.BREAK) {
      return '#6CCBE0';
    }
    if (cur === TimerPhase.COUNT_UP) {
      return '#96B5FF';
    }
    return '#6DD4A6';
  }

  private getPrimaryBtnFill(): string {
    if (this.isRunning) {
      return 'rgba(255, 255, 255, 0.16)';
    }
    const cur = this.currentPhase();
    if (cur === TimerPhase.BREAK) {
      return '#1D6478';
    }
    if (cur === TimerPhase.COUNT_UP) {
      return '#3B539B';
    }
    return '#236B52';
  }

  private getBadgeText(): string {
    const cur = this.currentPhase();
    if (cur === TimerPhase.BREAK) {
      return this.isLongBreak ? '长休恢复 · 放松远眺' : '轻休片刻 · 静心舒展';
    }
    if (cur === TimerPhase.COUNT_UP) {
      return `${this.selectedTagLabel} · 自由正计时`;
    }
    return `${this.selectedTagLabel} · ${getPlantSpeciesMeta(this.selectedPlant).name}`;
  }

  private getStatusSubtitle(): string {
    const cur = this.currentPhase();
    if (this.isRunning) {
      if (cur === TimerPhase.COUNT_UP) {
        return `${getPlantSpeciesMeta(this.selectedPlant).name}正在自由生长中`;
      }
      if (cur === TimerPhase.BREAK) {
        return `预计 ${formatEstimatedEndTime(this.remainingSeconds)} 结束休息`;
      }
      return `预计 ${formatEstimatedEndTime(this.remainingSeconds)} 收获「${getPlantSpeciesMeta(this.selectedPlant).name}」`;
    }
    if (this.isPristineFocus() || this.isPristineCountUp()) {
      return this.showControls ? '轻点空白处隐藏按钮 · 安心横放桌面计时' : '轻点屏幕唤出控制栏';
    }
    return cur === TimerPhase.BREAK ? '休息已暂停' : '专注已暂停';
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

  private isNarrowPortrait(): boolean {
    return !this.isLandscapeView() && this.viewportW < 380;
  }

  private getUsableHorizontalWidth(): number {
    return Math.max(180, this.viewportW - this.getHorizontalLeftPad() - this.getHorizontalRightPad());
  }

  private getFlipTileWidth(partCount: number): number {
    const usableW = this.getUsableHorizontalWidth();
    if (this.isLandscapeView()) {
      if (partCount >= 3) {
        const capW = Math.floor((usableW - 68) / 3);
        return Math.max(58, Math.min(156, capW, Math.round(Math.min(usableW * 0.24, this.viewportH * 0.38))));
      }
      const capW = Math.floor((usableW - 34) / 2);
      return Math.max(82, Math.min(204, capW, Math.round(Math.min(usableW * 0.34, this.viewportH * 0.48))));
    }
    if (partCount >= 3) {
      const capW = Math.floor((usableW - 38) / 3);
      return Math.max(52, Math.min(116, capW, Math.round(usableW * 0.265)));
    }
    const capW = Math.floor((usableW - 22) / 2);
    return Math.max(76, Math.min(168, capW, Math.round(usableW * 0.40)));
  }

  private getFlipTileHeight(partCount: number): number {
    if (this.isLandscapeView()) {
      const compactLand = this.viewportH < 345;
      if (partCount >= 3) {
        return Math.max(76, Math.min(152, Math.round(this.viewportH * (compactLand ? 0.33 : 0.37))));
      }
      const heightRatio = compactLand ? 0.33 : (this.viewportH >= 400 ? 0.40 : 0.37);
      return Math.max(84, Math.min(176, Math.round(this.viewportH * heightRatio)));
    }
    const usableW = this.getUsableHorizontalWidth();
    const maxByHeight = Math.round(this.viewportH * 0.30);
    if (partCount >= 3) {
      return Math.max(66, Math.min(132, maxByHeight, Math.round(usableW * 0.30)));
    }
    return Math.max(84, Math.min(188, maxByHeight, Math.round(usableW * 0.45)));
  }

  private getFlipFontSize(partCount: number): number {
    const h = this.getFlipTileHeight(partCount);
    return Math.max(30, Math.min(96, Math.round(h * 0.55)));
  }

  private getLandscapePlantSize(): number {
    return Math.max(96, Math.min(176, Math.round(this.viewportH * 0.42)));
  }

  private getPortraitPlantSize(): number {
    return Math.max(88, Math.min(212, Math.round(Math.min(this.viewportW * 0.44, this.viewportH * 0.28))));
  }

  private getPortraitClockFontSize(): number {
    const base = Math.max(44, Math.min(88, Math.round(Math.min(this.viewportW * 0.19, this.viewportH * 0.12))));
    return this.getDisplaySeconds() >= 3600 ? Math.max(36, Math.round(base * 0.80)) : base;
  }

  private getLandscapeBotanicalClockFontSize(): number {
    const base = Math.max(44, Math.min(82, Math.round(this.viewportH * 0.21)));
    return this.getDisplaySeconds() >= 3600 ? Math.max(36, Math.round(base * 0.80)) : base;
  }

  private getHorizontalLeftPad(): number {
    return this.isLandscapeView() ? Math.max(20, this.leftSafeVp + 10) : Math.max(14, this.leftSafeVp + 8);
  }

  private getHorizontalRightPad(): number {
    return this.isLandscapeView() ? Math.max(20, this.rightSafeVp + 10) : Math.max(14, this.rightSafeVp + 8);
  }

  private handleAbandonPress(): void {
    const cur = this.currentPhase();
    if (cur === TimerPhase.BREAK) {
      this.controller.abandonCurrentSession();
      return;
    }
    const focusedSec = cur === TimerPhase.COUNT_UP
      ? this.elapsedSeconds
      : Math.max(0, this.totalSeconds - this.remainingSeconds);
    if (focusedSec < 60) {
      this.controller.abandonCurrentSession();
      return;
    }
    const plantName = getPlantSpeciesMeta(this.selectedPlant).name;
    const msg = this.strictMode && cur === TimerPhase.FOCUS
      ? `深度专注已开启，现在放弃会导致这株「${plantName}」枯萎。确定放弃吗？`
      : `已专注 ${Math.max(1, Math.round(focusedSec / 60))} 分钟，放弃将不计入花园。也可选择「提前收成」。`;
    this.getUIContext().showAlertDialog({
      title: '放弃本次专注？',
      message: msg,
      primaryButton: {
        value: '继续专注',
        action: () => {}
      },
      secondaryButton: {
        value: this.strictMode && cur === TimerPhase.FOCUS ? '确认放弃' : '放弃本次',
        fontColor: $r('app.color.danger'),
        action: () => {
          this.controller.abandonCurrentSession();
        }
      }
    });
  }

  private handleEarlyFinishPress(): void {
    const focusedSec = this.currentPhase() === TimerPhase.COUNT_UP
      ? this.elapsedSeconds
      : Math.max(0, this.totalSeconds - this.remainingSeconds);
    const mins = Math.max(1, Math.round(focusedSec / 60));
    const plantName = getPlantSpeciesMeta(this.selectedPlant).name;
    this.getUIContext().showAlertDialog({
      title: '提前收成本次专注？',
      message: `将已专注的 ${mins} 分钟记入花园，并收获一株「${plantName}」。`,
      primaryButton: {
        value: '继续专注',
        action: () => {}
      },
      secondaryButton: {
        value: '收下成果',
        fontColor: $r('app.color.accent_focus'),
        action: () => {
          this.controller.finishEarlyAndSave();
        }
      }
    });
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
  flipColonSeparator() {
    Column({ space: 10 }) {
      Column()
        .width(6)
        .height(6)
        .borderRadius(3)
        .backgroundColor(this.getAccentHex())
      Column()
        .width(6)
        .height(6)
        .borderRadius(3)
        .backgroundColor(this.getAccentHex())
    }
    .margin({ bottom: 18 })
  }

  @Builder
  flipTileCard(slotIndex: number, unit: string, partCount: number) {
    Column({ space: 5 }) {
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width(this.getFlipTileWidth(partCount))
          .height(this.getFlipTileHeight(partCount))
          .borderRadius(22)
          .backgroundColor('#16211D')
          .border({ width: 0.9, color: 'rgba(234, 244, 238, 0.14)' })
          .shadow({
            radius: 20,
            color: '#66000000',
            offsetX: 0,
            offsetY: 8
          })

        // Subtle mechanical split-flap hinge line
        Divider()
          .width(this.getFlipTileWidth(partCount))
          .color('#B3000000')
          .strokeWidth(2)

        Text(splitClockParts(this.getDisplaySeconds())[slotIndex] || '00')
          .fontSize(this.getFlipFontSize(partCount))
          .minFontSize(22)
          .maxFontSize(this.getFlipFontSize(partCount))
          .fontWeight(FontWeight.Bold)
          .fontColor('#F1F7F4')
          .fontFeature('"tnum" 1')
          .letterSpacing(1)
          .maxLines(1)
      }

      Text(unit)
        .fontSize(11)
        .fontWeight(FontWeight.Medium)
        .fontColor('rgba(234, 244, 238, 0.56)')
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // Deep AMOLED-friendly night backdrop matching current Tide soundscape
      Column()
        .linearGradient({
          angle: 180,
          colors: [
            [getAmbientSoundOption(this.soundSceneId).darkGradTop, 0.0],
            ['#080C0A', 1.0]
          ]
        })
        .width('100%')
        .height('100%')
        .onClick(() => {
          this.getUIContext().animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => {
            this.showControls = !this.showControls;
          });
        })

      // Center Desk Clock Showcase — auto-adapts to actual Landscape vs Portrait viewport
      if (this.isLandscapeView() && !this.isFlipClockMode) {
        // Landscape Botanical Companion Clock (Left living plant, Right jumbo clock)
        Row({ space: Math.max(20, Math.min(36, Math.round(this.getUsableHorizontalWidth() * 0.045))) }) {
          PlantThumbnailCanvas({
            plantId: this.getShowcasePlant(),
            stage: this.getShowcaseStage(),
            withered: false,
            isDark: true,
            canvasSize: this.getLandscapePlantSize(),
            trackVisibility: true
          })

          Column({ space: 10 }) {
            Row({ space: 8 }) {
              Column()
                .width(7)
                .height(7)
                .borderRadius(4)
                .backgroundColor(this.getAccentHex())
                .flexShrink(0)
              Text(this.getBadgeText())
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor('rgba(234, 244, 238, 0.86)')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .flexShrink(1)
            }
            .padding({ left: 12, right: 12, top: 5, bottom: 5 })
            .borderRadius(15)
            .backgroundColor('rgba(255, 255, 255, 0.08)')
            .constraintSize({ maxWidth: '100%' })

            Text(formatSeconds(this.getDisplaySeconds()))
              .fontSize(this.getLandscapeBotanicalClockFontSize())
              .minFontSize(32)
              .maxFontSize(this.getLandscapeBotanicalClockFontSize())
              .fontWeight(FontWeight.Lighter)
              .fontColor('#F1F7F4')
              .fontFeature('"tnum" 1')
              .letterSpacing(this.getDisplaySeconds() >= 3600 ? 2 : 4)
              .maxLines(1)

            Text(this.getStatusSubtitle())
              .fontSize(12)
              .fontColor('rgba(234, 244, 238, 0.62)')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            Progress({
              value: Math.round(this.getProgress() * 100),
              total: 100,
              type: ProgressType.Linear
            })
              .width(Math.max(160, Math.min(260, Math.round(this.getUsableHorizontalWidth() * 0.38))))
              .height(4)
              .color(this.getAccentHex())
              .backgroundColor('rgba(234, 244, 238, 0.14)')
              .style({ strokeWidth: 4 })
          }
          .alignItems(HorizontalAlign.Start)
          .constraintSize({ maxWidth: Math.max(180, this.getUsableHorizontalWidth() - this.getLandscapePlantSize() - 40) })
        }
        .alignItems(VerticalAlign.Center)
        .padding({ left: this.getHorizontalLeftPad(), right: this.getHorizontalRightPad() })
        .translate({ x: this.burnInX, y: this.burnInY })
        .hitTestBehavior(HitTestMode.None)
      } else {
        // Giant Split-Flap Desk Clock (Landscape & Portrait) OR Portrait Botanical Clock
        Column({ space: this.isLandscapeView() ? (this.viewportH < 345 ? 6 : 10) : (this.viewportH < 500 ? 10 : 18) }) {
          Row({ space: 8 }) {
            Column()
              .width(7)
              .height(7)
              .borderRadius(4)
              .backgroundColor(this.getAccentHex())
              .flexShrink(0)
            Text(this.getBadgeText())
              .fontSize(this.isLandscapeView() ? 13 : 14)
              .fontWeight(FontWeight.Medium)
              .fontColor('rgba(234, 244, 238, 0.86)')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .flexShrink(1)
          }
          .padding({ left: 14, right: 14, top: 5, bottom: 5 })
          .borderRadius(15)
          .backgroundColor('rgba(255, 255, 255, 0.08)')
          .constraintSize({ maxWidth: Math.max(160, this.getUsableHorizontalWidth() - 24) })

          if (this.isFlipClockMode) {
            Row({ space: this.isLandscapeView() ? 14 : (this.isNarrowPortrait() ? 6 : 10) }) {
              if (splitClockParts(this.getDisplaySeconds()).length >= 3) {
                this.flipTileCard(0, '时', 3)
                this.flipColonSeparator()
                this.flipTileCard(1, '分', 3)
                this.flipColonSeparator()
                this.flipTileCard(2, '秒', 3)
              } else {
                this.flipTileCard(0, '分', 2)
                this.flipColonSeparator()
                this.flipTileCard(1, '秒', 2)
              }
            }
            .alignItems(VerticalAlign.Center)
          } else {
            Column({ space: this.viewportH < 500 ? 10 : 18 }) {
              PlantThumbnailCanvas({
                plantId: this.getShowcasePlant(),
                stage: this.getShowcaseStage(),
                withered: false,
                isDark: true,
                canvasSize: this.getPortraitPlantSize(),
                trackVisibility: true
              })

              Text(formatSeconds(this.getDisplaySeconds()))
                .fontSize(this.getPortraitClockFontSize())
                .minFontSize(30)
                .maxFontSize(this.getPortraitClockFontSize())
                .fontWeight(FontWeight.Lighter)
                .fontColor('#F1F7F4')
                .fontFeature('"tnum" 1')
                .letterSpacing(this.getDisplaySeconds() >= 3600 ? 1 : 3)
                .maxLines(1)
                .textAlign(TextAlign.Center)
                .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Center)
          }

          Column({ space: 6 }) {
            Progress({
              value: Math.round(this.getProgress() * 100),
              total: 100,
              type: ProgressType.Linear
            })
              .width(this.isLandscapeView()
                ? Math.max(180, Math.min(300, Math.round(this.getUsableHorizontalWidth() * 0.42)))
                : Math.max(140, Math.min(240, Math.round(this.getUsableHorizontalWidth() * 0.62))))
              .height(4)
              .color(this.getAccentHex())
              .backgroundColor('rgba(234, 244, 238, 0.14)')
              .style({ strokeWidth: 4 })

            Text(this.getStatusSubtitle())
              .fontSize(11)
              .fontColor('rgba(234, 244, 238, 0.58)')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .textAlign(TextAlign.Center)
              .constraintSize({ maxWidth: Math.max(160, this.getUsableHorizontalWidth() - 16) })
          }
          .alignItems(HorizontalAlign.Center)
        }
        .width('100%')
        .padding({ left: this.getHorizontalLeftPad(), right: this.getHorizontalRightPad() })
        .alignItems(HorizontalAlign.Center)
        .translate({ x: this.burnInX, y: this.burnInY })
        .hitTestBehavior(HitTestMode.None)
      }

      // Floating Top Bar (respects horizontal camera cutout in both left/right landscape and fits 320vp narrow portrait)
      if (this.showControls) {
        Row({ space: this.isLandscapeView() ? 8 : 5 }) {
          if (this.isNarrowPortrait()) {
            Button({ type: ButtonType.Circle }) {
              Image($r('app.media.ic_exit_fullscreen'))
                .width(15)
                .height(15)
                .fillColor('#EEF6F1')
            }
            .width(34)
            .height(34)
            .backgroundColor('rgba(255, 255, 255, 0.12)')
            .responseRegion({ x: -3, y: -3, width: 40, height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .accessibilityText('退出横屏专注时钟')
            .onClick(() => {
              this.exitImmersive();
            })
          } else {
            Button({ type: ButtonType.Capsule }) {
              Row({ space: 5 }) {
                Image($r('app.media.ic_exit_fullscreen'))
                  .width(15)
                  .height(15)
                  .fillColor('#EEF6F1')
                Text('退出')
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor('#EEF6F1')
              }
            }
            .height(34)
            .padding({ left: this.isLandscapeView() ? 12 : 9, right: this.isLandscapeView() ? 13 : 10 })
            .backgroundColor('rgba(255, 255, 255, 0.12)')
            .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .accessibilityText('退出横屏专注时钟')
            .onClick(() => {
              this.exitImmersive();
            })
          }

          Blank()

          Button(this.isNarrowPortrait()
            ? (this.isFlipClockMode ? '植物' : '翻页')
            : (this.isFlipClockMode ? '植物时钟' : '翻页时钟'))
            .height(34)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#EEF6F1')
            .backgroundColor('rgba(255, 255, 255, 0.12)')
            .borderRadius(17)
            .padding({ left: this.isLandscapeView() ? 12 : 9, right: this.isLandscapeView() ? 12 : 9 })
            .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .onClick(() => {
              this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                this.isFlipClockMode = !this.isFlipClockMode;
              });
            })

          Button(this.isNarrowPortrait()
            ? (this.preferLandscape ? '竖屏' : '横屏')
            : (this.preferLandscape ? '切竖屏' : '切横屏'))
            .height(34)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#EEF6F1')
            .backgroundColor('rgba(255, 255, 255, 0.12)')
            .borderRadius(17)
            .padding({ left: this.isLandscapeView() ? 12 : 9, right: this.isLandscapeView() ? 12 : 9 })
            .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .onClick(() => {
              this.preferLandscape = !this.preferLandscape;
              this.controller.setImmersiveActive(true, this.preferLandscape);
            })

          // Quick Focus DND toggle inside desk clock
          Button({ type: ButtonType.Circle }) {
            Image($r('app.media.ic_dnd'))
              .width(16)
              .height(16)
              .fillColor(this.dndEnabled ? '#96B5FF' : '#EEF6F1')
          }
          .backgroundColor(this.dndEnabled ? 'rgba(150, 181, 255, 0.22)' : 'rgba(255, 255, 255, 0.12)')
          .animation({ duration: 180, curve: Curve.FastOutSlowIn })
          .width(34)
          .height(34)
          .responseRegion({ x: -3, y: -3, width: 40, height: 40 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
          .accessibilityText(this.dndEnabled ? '关闭专注免打扰' : '开启专注免打扰')
          .onClick(() => {
            this.controller.toggleDndEnabled();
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
          .constraintSize({ maxWidth: this.isLandscapeView() ? 120 : 68 })
          .backgroundColor('rgba(255, 255, 255, 0.12)')
          .padding({ left: this.isLandscapeView() ? 12 : 9, right: this.isLandscapeView() ? 12 : 9 })
          .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
          .accessibilityText('潮汐白噪音场景')
          .onClick(() => {
            this.showSoundSheet = true;
          })
        }
        .width('100%')
        .padding({
          left: this.getHorizontalLeftPad(),
          right: this.getHorizontalRightPad(),
          top: this.isLandscapeView() ? Math.max(12, this.topSafeVp) : Math.max(16, this.topSafeVp)
        })
        .position({ x: 0, y: 0 })
        .hitTestBehavior(HitTestMode.Transparent)
        .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.FastOutSlowIn }))

        // Floating Bottom Controls (Flex wrap guarantees zero clipping on 320vp portrait & full single-row in landscape)
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center, alignItems: ItemAlign.Center }) {
          if (this.isPristineFocus()) {
            Button('-5分')
              .height(36)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor('#EEF6F1')
              .backgroundColor('rgba(255, 255, 255, 0.12)')
              .borderRadius(18)
              .padding({ left: this.isLandscapeView() ? 13 : 11, right: this.isLandscapeView() ? 13 : 11 })
              .margin({ left: 4, right: 4, top: 3, bottom: 3 })
              .enabled(this.focusMinutes > 5)
              .opacity(this.focusMinutes > 5 ? 1.0 : 0.4)
              .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
              .onClick(() => {
                this.controller.setDialFocusMinutes(this.focusMinutes - 5);
              })
          } else if (this.currentPhase() === TimerPhase.FOCUS && this.isRunning) {
            Button('+5分')
              .height(36)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor('#EEF6F1')
              .backgroundColor('rgba(255, 255, 255, 0.12)')
              .borderRadius(18)
              .padding({ left: this.isLandscapeView() ? 13 : 11, right: this.isLandscapeView() ? 13 : 11 })
              .margin({ left: 4, right: 4, top: 3, bottom: 3 })
              .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
              .onClick(() => {
                this.controller.addExtraFiveMinutes();
              })
          }

          Button(this.getPrimaryControlLabel())
            .backgroundColor(this.getPrimaryBtnFill())
            .animation({ duration: 180, curve: Curve.FastOutSlowIn })
            .height(44)
            .padding({ left: this.isLandscapeView() ? 26 : 20, right: this.isLandscapeView() ? 26 : 20 })
            .margin({ left: 4, right: 4, top: 3, bottom: 3 })
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .borderRadius(22)
            .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
            .onClick(() => {
              this.controller.toggleStartPause();
            })

          if (this.isPristineFocus()) {
            Button('+5分')
              .height(36)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor('#EEF6F1')
              .backgroundColor('rgba(255, 255, 255, 0.12)')
              .borderRadius(18)
              .padding({ left: this.isLandscapeView() ? 13 : 11, right: this.isLandscapeView() ? 13 : 11 })
              .margin({ left: 4, right: 4, top: 3, bottom: 3 })
              .enabled(this.focusMinutes < 120)
              .opacity(this.focusMinutes < 120 ? 1.0 : 0.4)
              .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
              .onClick(() => {
                this.controller.setDialFocusMinutes(this.focusMinutes + 5);
              })
          } else if (!this.isPristineCountUp()) {
            if (this.getCanFinishEarly()) {
              Button('提前收成')
                .height(36)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor('#6DD4A6')
                .backgroundColor('rgba(109, 212, 166, 0.18)')
                .borderRadius(18)
                .padding({ left: this.isLandscapeView() ? 13 : 11, right: this.isLandscapeView() ? 13 : 11 })
                .margin({ left: 4, right: 4, top: 3, bottom: 3 })
                .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                .onClick(() => {
                  this.handleEarlyFinishPress();
                })
            }

            Button(this.currentPhase() === TimerPhase.BREAK ? '跳过休息' : '放弃')
              .height(36)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.strictMode && this.currentPhase() === TimerPhase.FOCUS ? '#F0837B' : 'rgba(234, 244, 238, 0.85)')
              .backgroundColor('rgba(255, 255, 255, 0.12)')
              .borderRadius(18)
              .padding({ left: this.isLandscapeView() ? 13 : 11, right: this.isLandscapeView() ? 13 : 11 })
              .margin({ left: 4, right: 4, top: 3, bottom: 3 })
              .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
              .onClick(() => {
                this.handleAbandonPress();
              })
          }
        }
        .width('100%')
        .padding({
          left: this.getHorizontalLeftPad(),
          right: this.getHorizontalRightPad(),
          bottom: this.isLandscapeView() ? Math.max(10, this.bottomSafeVp) : Math.max(20, this.bottomSafeVp + 10)
        })
        .position({ x: 0, y: '100%' })
        .markAnchor({ x: 0, y: '100%' })
        .hitTestBehavior(HitTestMode.Transparent)
        .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.FastOutSlowIn }))
      }

      // Dark-glass Floating Toast Pill (ensures DND/+5m/strict alerts are immediately visible in desk clock)
      if (this.toastVisible && this.toastMessage.length > 0) {
        Row({ space: 8 }) {
          Column()
            .width(6)
            .height(6)
            .borderRadius(3)
            .backgroundColor('#6DD4A6')
            .flexShrink(0)
          Text(this.toastMessage)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor('#F1F7F4')
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .flexShrink(1)
        }
        .constraintSize({ maxWidth: '84%', minHeight: 40 })
        .padding({ left: 14, right: 16, top: 8, bottom: 8 })
        .borderRadius(20)
        .backgroundColor('rgba(22, 33, 29, 0.92)')
        .border({ width: 0.6, color: 'rgba(234, 244, 238, 0.16)' })
        .position({
          x: '50%',
          y: this.showControls
            ? (this.isLandscapeView() ? Math.max(54, this.topSafeVp + 44) : Math.max(60, this.topSafeVp + 46))
            : (this.isLandscapeView() ? Math.max(14, this.topSafeVp) : Math.max(18, this.topSafeVp))
        })
        .markAnchor({ x: '50%', y: 0 })
        .transition(TransitionEffect.OPACITY
          .combine(TransitionEffect.translate({ y: -8 }))
          .animation({ duration: 200, curve: Curve.FastOutSlowIn }))
        .zIndex(30)
        .accessibilityText(this.toastMessage)
        .onClick(() => {
          this.toastVisible = false;
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#080C0A')
    .onAreaChange((_oldVal: Area, newVal: Area) => {
      const w = Number(newVal.width);
      const h = Number(newVal.height);
      if (!isNaN(w) && !isNaN(h) && w > 0 && h > 0) {
        if (Math.abs(w - this.viewportW) >= 2 || Math.abs(h - this.viewportH) >= 2) {
          this.viewportW = w;
          this.viewportH = h;
        }
      }
    })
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
