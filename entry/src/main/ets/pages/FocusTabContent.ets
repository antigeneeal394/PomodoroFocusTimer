import {
  AmbientSoundId,
  FOCUS_QUICK_MINUTES,
  formatEstimatedEndTime,
  formatSeconds,
  getAmbientSoundOption,
  getPlantSpeciesMeta,
  normalizePlantSpecies,
  PlantSpeciesId,
  SERENE_WHISPERS,
  TimerPhase
} from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { FocusDialCanvas } from '../components/FocusDialCanvas';
import { SoundSceneSheet } from '../components/SoundSceneSheet';
import { PlantPickerSheet } from '../components/PlantPickerSheet';
import { FocusTagSheet } from '../components/FocusTagSheet';
import { CountdownGoalSheet } from '../components/CountdownGoalSheet';
import { BreathingGuideCard } from '../components/BreathingGuideCard';
import { DndControlSheet } from '../components/DndControlSheet';

@Component
export struct FocusTabContent {
  @StorageProp(StoreKeys.PHASE) @Watch('onPhaseChanged') phase: string = TimerPhase.FOCUS;
  @StorageProp(StoreKeys.RUNNING) isRunning: boolean = false;
  @StorageProp(StoreKeys.IS_LONG_BREAK) isLongBreak: boolean = false;
  @StorageProp(StoreKeys.REMAINING_SEC) remainingSeconds: number = 1500;
  @StorageProp(StoreKeys.TOTAL_SEC) totalSeconds: number = 1500;
  @StorageProp(StoreKeys.ELAPSED_SEC) elapsedSeconds: number = 0;
  @StorageProp(StoreKeys.FOCUS_MINUTES) focusMinutes: number = 25;
  @StorageProp(StoreKeys.SELECTED_PLANT) selectedPlant: string = PlantSpeciesId.PINE;
  @StorageProp(StoreKeys.SELECTED_TAG_LABEL) selectedTagLabel: string = '学习';
  @StorageProp(StoreKeys.SELECTED_TAG_COLOR) selectedTagColor: string = '#236B52';
  @StorageProp(StoreKeys.SOUND_SCENE_ID) soundSceneId: string = AmbientSoundId.NONE;
  @StorageProp(StoreKeys.SOUND_ACTIVE_COUNT) soundActiveCount: number = 0;
  @StorageProp(StoreKeys.COUNTDOWN_BADGE) countdownBadge: string = '';
  @StorageProp(StoreKeys.STRICT_MODE) strictMode: boolean = false;
  @StorageProp(StoreKeys.DND_ENABLED) dndEnabled: boolean = false;
  @StorageProp(StoreKeys.DND_ACTIVE) dndActive: boolean = false;
  @StorageProp(StoreKeys.DATA_VERSION) @Watch('syncTodayHeader') dataVersion: number = 0;
  @StorageProp(StoreKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.LEFT_SAFE_VP) leftSafeVp: number = 0;
  @StorageProp(StoreKeys.RIGHT_SAFE_VP) rightSafeVp: number = 0;
  @StorageLink(StoreKeys.DIAL_DRAGGING) isDialDragging: boolean = false;

  @State showSoundSheet: boolean = false;
  @State showDndSheet: boolean = false;
  @State showPlantSheet: boolean = false;
  @State showTagSheet: boolean = false;
  @State showCountdownSheet: boolean = false;
  @State showBreathingGuide: boolean = false;
  @State isLandscapeLayout: boolean = false;
  @State viewportW: number = 390;
  @State viewportH: number = 0;
  @State dialSize: number = 280;
  @State whisperIndex: number = 0;
  @State cachedTodayGrown: number = 0;
  @State cachedTodayMinutes: number = 0;

  private controller: PomodoroController = PomodoroController.getInstance();

  aboutToAppear(): void {
    this.syncTodayHeader();
  }

  aboutToDisappear(): void {
    if (this.isDialDragging) {
      this.isDialDragging = false;
    }
  }

  private effectiveHeight(): number {
    return this.viewportH > 0 ? this.viewportH : 780;
  }

  private computeDialSize(w: number, h: number, landscape: boolean): number {
    if (landscape) {
      const availH = Math.max(140, h - this.topSafeVp - this.bottomSafeVp - 108);
      return Math.max(156, Math.min(256, Math.round(Math.min(w * 0.34, availH * 0.90))));
    }
    const maxByWidth = w * (w < 350 ? 0.74 : 0.78);
    const maxByHeight = h < 660 ? h * 0.31 : (h <= 740 ? h * 0.33 : (h >= 840 ? h * 0.36 : h * 0.345));
    return Math.max(176, Math.min(340, Math.round(Math.min(maxByWidth, maxByHeight))));
  }

  private isCompactPortrait(): boolean {
    return !this.isLandscapeLayout && this.effectiveHeight() <= 740;
  }

  private getSidePad(): number {
    return Math.max(14, Math.min(24, Math.round(this.viewportW * 0.046)));
  }

  private getClockFontSize(): number {
    const h = this.effectiveHeight();
    const isLongClock = this.getDisplaySeconds() >= 3600;
    const base = this.isLandscapeLayout
      ? Math.max(38, Math.min(54, Math.round(h * 0.12)))
      : Math.max(44, Math.min(64, Math.round(Math.min(h * 0.068, this.viewportW * 0.155))));
    return isLongClock ? Math.max(32, Math.round(base * 0.84)) : base;
  }

  private getPrimaryBtnWidth(): number {
    if (this.isLandscapeLayout) {
      return Math.max(176, Math.min(232, Math.round(this.viewportW * 0.28)));
    }
    return Math.max(200, Math.min(276, Math.round(this.viewportW * 0.64)));
  }

  private getPrimaryBtnHeight(): number {
    if (this.isLandscapeLayout) {
      return 44;
    }
    return this.effectiveHeight() <= 740 ? 50 : 56;
  }

  private onPhaseChanged(): void {
    if (this.phase !== TimerPhase.BREAK && this.showBreathingGuide) {
      this.showBreathingGuide = false;
    }
  }

  private syncTodayHeader(): void {
    this.cachedTodayGrown = this.controller.getTodayGrownCount();
    this.cachedTodayMinutes = this.controller.getTodayMinutes();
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

  private isPristineFocus(): boolean {
    return this.currentPhase() === TimerPhase.FOCUS && !this.isRunning && this.remainingSeconds === this.totalSeconds;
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

  private getTopStatusLabel(): string {
    if (this.countdownBadge.length > 0) {
      return this.countdownBadge;
    }
    if (this.cachedTodayGrown > 0) {
      return `今日育成 ${this.cachedTodayGrown} 株 · ${this.cachedTodayMinutes} 分钟`;
    }
    return '设定目标倒数日';
  }

  private getSceneTopColor(): string {
    const opt = getAmbientSoundOption(this.soundSceneId);
    return this.isDark ? opt.darkGradTop : opt.lightGradTop;
  }

  private getSceneBottomColor(): string {
    const opt = getAmbientSoundOption(this.soundSceneId);
    return this.isDark ? opt.darkGradBottom : opt.lightGradBottom;
  }

  private getPrimaryActionLabel(): string {
    const cur = this.currentPhase();
    if (this.isRunning) {
      return '暂停';
    }
    if (cur === TimerPhase.BREAK) {
      return this.remainingSeconds < this.totalSeconds ? '继续休息' : '开始休息';
    }
    if (cur === TimerPhase.COUNT_UP) {
      return this.elapsedSeconds > 0 ? '继续计时' : '开始自由计时';
    }
    return this.remainingSeconds < this.totalSeconds ? '继续专注' : '开始专注';
  }

  private getPrimaryFillColor(): ResourceColor {
    const cur = this.currentPhase();
    if (cur === TimerPhase.BREAK) {
      return $r('app.color.accent_break_fill');
    }
    if (cur === TimerPhase.COUNT_UP) {
      return $r('app.color.accent_countup_fill');
    }
    return $r('app.color.accent_focus_fill');
  }

  private handleAbandonPress(): void {
    const cur = this.currentPhase();
    if (cur === TimerPhase.BREAK) {
      this.showBreathingGuide = false;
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

  private openImmersiveZen(): void {
    try {
      this.getUIContext().getRouter().pushUrl({
        url: 'pages/ImmersivePage'
      }).catch(() => {});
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
  plantSheetBuilder() {
    PlantPickerSheet({
      onClose: () => {
        this.showPlantSheet = false;
      }
    })
  }

  @Builder
  tagSheetBuilder() {
    FocusTagSheet({
      onClose: () => {
        this.showTagSheet = false;
      }
    })
  }

  @Builder
  countdownSheetBuilder() {
    CountdownGoalSheet({
      onClose: () => {
        this.showCountdownSheet = false;
      }
    })
  }

  @Builder
  dndSheetBuilder() {
    DndControlSheet({
      onClose: () => {
        this.showDndSheet = false;
      }
    })
  }

  @Builder
  quickMinutePill(mins: number) {
    Button(`${mins}分`)
      .fontColor(this.focusMinutes === mins ? '#FFFFFF' : $r('app.color.text_secondary'))
      .backgroundColor(this.focusMinutes === mins ? $r('app.color.accent_focus_fill') : $r('app.color.surface_card'))
      .animation({ duration: 160, curve: Curve.FastOutSlowIn })
      .layoutWeight(1)
      .height(this.isCompactPortrait() || this.isLandscapeLayout ? 32 : 36)
      .fontSize(this.viewportW < 360 || this.isLandscapeLayout ? 12 : 13)
      .fontWeight(this.focusMinutes === mins ? FontWeight.Medium : FontWeight.Regular)
      .borderRadius(18)
      .padding({ left: 4, right: 4 })
      .responseRegion({ x: 0, y: -4, width: '100%', height: 40 })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
      .onClick(() => {
        this.controller.setDialFocusMinutes(mins);
      })
  }

  @Builder
  tagAndModeRow() {
    Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center, alignItems: ItemAlign.Center }) {
      Row({ space: 6 }) {
        Column()
          .width(8)
          .height(8)
          .borderRadius(4)
          .backgroundColor(this.selectedTagColor)
          .flexShrink(0)
        Text(this.selectedTagLabel)
          .fontSize(this.isCompactPortrait() || this.isLandscapeLayout ? 13 : 14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .flexShrink(1)
        if (!this.isRunning) {
          Text('▾')
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .flexShrink(0)
        }
      }
      .height(this.isCompactPortrait() || this.isLandscapeLayout ? 34 : 36)
      .padding({ left: 13, right: 13 })
      .margin({ left: 4, right: 4, top: 2, bottom: 2 })
      .constraintSize({ maxWidth: this.isLandscapeLayout ? 190 : Math.max(120, Math.min(200, Math.round(this.viewportW * 0.50))) })
      .borderRadius(18)
      .backgroundColor($r('app.color.surface_card'))
      .border({ width: 0.5, color: $r('app.color.border_hairline') })
      .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
      .clickEffect(this.isRunning ? null : { level: ClickEffectLevel.LIGHT, scale: 0.95 })
      .accessibilityText(this.isRunning ? `当前专注标签 ${this.selectedTagLabel}` : `切换专注标签，当前 ${this.selectedTagLabel}`)
      .onClick(() => {
        if (!this.isRunning) {
          this.showTagSheet = true;
        }
      })

      if (this.dndActive) {
        Row({ space: 5 }) {
          Image($r('app.media.ic_dnd'))
            .width(13)
            .height(13)
            .fillColor($r('app.color.accent_countup'))
          Text('免打扰中')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.accent_countup'))
            .maxLines(1)
        }
        .height(this.isCompactPortrait() || this.isLandscapeLayout ? 34 : 36)
        .padding({ left: 10, right: 11 })
        .margin({ left: 4, right: 4, top: 2, bottom: 2 })
        .borderRadius(18)
        .backgroundColor($r('app.color.accent_countup_soft'))
        .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
        .accessibilityText('专注免打扰生效中，点击调整')
        .onClick(() => {
          this.showDndSheet = true;
        })
      }

      if (!this.isRunning && this.currentPhase() !== TimerPhase.BREAK) {
        Button(this.currentPhase() === TimerPhase.FOCUS ? '正计时' : '倒计时')
          .height(this.isCompactPortrait() || this.isLandscapeLayout ? 34 : 36)
          .fontSize(this.isCompactPortrait() || this.isLandscapeLayout ? 12 : 13)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_secondary'))
          .backgroundColor($r('app.color.surface_card'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })
          .borderRadius(18)
          .padding({ left: 12, right: 12 })
          .margin({ left: 4, right: 4, top: 2, bottom: 2 })
          .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
          .onClick(() => {
            const target = this.currentPhase() === TimerPhase.FOCUS ? TimerPhase.COUNT_UP : TimerPhase.FOCUS;
            this.controller.switchPhase(target);
          })
      }
    }
    .width('100%')
  }

  @Builder
  clockReadoutBlock() {
    Column({ space: this.isLandscapeLayout ? 2 : 5 }) {
      Text(formatSeconds(this.getDisplaySeconds()))
        .fontSize(this.getClockFontSize())
        .minFontSize(28)
        .maxFontSize(this.getClockFontSize())
        .fontWeight(FontWeight.Lighter)
        .fontColor($r('app.color.text_primary'))
        .fontFeature('"tnum" 1')
        .letterSpacing(this.getDisplaySeconds() >= 3600 ? 1 : 2)
        .maxLines(1)
        .textAlign(TextAlign.Center)
        .width('100%')

      if (this.isRunning) {
        Text(this.currentPhase() === TimerPhase.COUNT_UP
          ? `${getPlantSpeciesMeta(this.selectedPlant).name}正在自由生长中...`
          : (this.currentPhase() === TimerPhase.BREAK
            ? (this.isLongBreak ? '长休息中 · 放松肩颈与双眼' : '轻休息片刻 · 预计 ' + formatEstimatedEndTime(this.remainingSeconds) + ' 结束')
            : `预计 ${formatEstimatedEndTime(this.remainingSeconds)} 收获「${getPlantSpeciesMeta(this.selectedPlant).name}」`))
          .fontSize(this.isLandscapeLayout || this.viewportW < 370 ? 12 : 13)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.Center)
          .width('100%')
      } else if (this.isPristineFocus()) {
        Text(`拖动圆环调时长 · 点击中央换植物（${getPlantSpeciesMeta(this.selectedPlant).name}）`)
          .fontSize(this.viewportW < 370 ? 12 : 13)
          .fontColor($r('app.color.text_tertiary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.Center)
          .width('100%')
      } else if (this.currentPhase() === TimerPhase.COUNT_UP && this.elapsedSeconds === 0) {
        Text(`不限时长自由专注 · 点击中央换植物（${getPlantSpeciesMeta(this.selectedPlant).name}）`)
          .fontSize(this.viewportW < 370 ? 12 : 13)
          .fontColor($r('app.color.text_tertiary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.Center)
          .width('100%')
      } else {
        Text(SERENE_WHISPERS[this.whisperIndex % SERENE_WHISPERS.length])
          .fontSize(this.viewportW < 370 ? 12 : 13)
          .fontColor($r('app.color.text_tertiary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.Center)
          .width('100%')
          .responseRegion({ x: 0, y: -12, width: '100%', height: 40 })
          .onClick(() => {
            this.whisperIndex = (this.whisperIndex + 1) % SERENE_WHISPERS.length;
          })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  quickMinuteRow() {
    Row({ space: this.viewportW < 360 || this.isLandscapeLayout ? 6 : 10 }) {
      this.quickMinutePill(FOCUS_QUICK_MINUTES[0])
      this.quickMinutePill(FOCUS_QUICK_MINUTES[1])
      this.quickMinutePill(FOCUS_QUICK_MINUTES[2])
      this.quickMinutePill(FOCUS_QUICK_MINUTES[3])
    }
    .width('100%')
    .constraintSize({ maxWidth: this.isLandscapeLayout ? 290 : 324 })
  }

  private hasContextualSecondaryActions(): boolean {
    if (this.currentPhase() === TimerPhase.BREAK) {
      return true;
    }
    if (this.isRunning) {
      return true;
    }
    if (this.currentPhase() === TimerPhase.COUNT_UP) {
      return this.elapsedSeconds > 0;
    }
    return !this.isPristineFocus();
  }

  @Builder
  actionControlsBlock() {
    Column({ space: this.isLandscapeLayout ? 8 : 12 }) {
      Button(this.getPrimaryActionLabel())
        .backgroundColor(this.getPrimaryFillColor())
        .animation({ duration: 200, curve: Curve.FastOutSlowIn })
        .width(this.getPrimaryBtnWidth())
        .height(this.getPrimaryBtnHeight())
        .fontSize(this.isLandscapeLayout ? 15 : 16)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .borderRadius(Math.round(this.getPrimaryBtnHeight() / 2))
        .shadow({
          radius: 18,
          color: this.isDark ? '#44000000' : '#26236B52',
          offsetX: 0,
          offsetY: 8
        })
        .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
        .onClick(() => {
          this.controller.toggleStartPause();
        })

      // Quiet contextual actions (Flex wrap guarantees zero clipping on 320vp screens or large fonts)
      if (this.hasContextualSecondaryActions()) {
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center, alignItems: ItemAlign.Center }) {
          if (this.currentPhase() === TimerPhase.BREAK) {
            Button(this.showBreathingGuide ? '收起呼吸' : '正念呼吸')
              .height(36)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_break'))
              .backgroundColor($r('app.color.accent_break_soft'))
              .borderRadius(18)
              .padding({ left: 13, right: 13 })
              .margin({ left: 4, right: 4, bottom: 4 })
              .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
              .onClick(() => {
                this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                  this.showBreathingGuide = !this.showBreathingGuide;
                });
              })
          }

          if (this.currentPhase() === TimerPhase.FOCUS && this.isRunning) {
            Button('+5分')
              .height(36)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .backgroundColor($r('app.color.surface_card'))
              .border({ width: 0.5, color: $r('app.color.border_hairline') })
              .borderRadius(18)
              .padding({ left: 13, right: 13 })
              .margin({ left: 4, right: 4, bottom: 4 })
              .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
              .onClick(() => {
                this.controller.addExtraFiveMinutes();
              })
          }

          if (this.getCanFinishEarly()) {
            Button('提前收成')
              .height(36)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_focus'))
              .backgroundColor($r('app.color.accent_focus_soft'))
              .borderRadius(18)
              .padding({ left: 13, right: 13 })
              .margin({ left: 4, right: 4, bottom: 4 })
              .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
              .onClick(() => {
                this.handleEarlyFinishPress();
              })
          }

          Button(this.currentPhase() === TimerPhase.BREAK ? '跳过休息' : '放弃')
            .height(36)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.strictMode && this.currentPhase() === TimerPhase.FOCUS ? $r('app.color.danger') : $r('app.color.text_secondary'))
            .backgroundColor($r('app.color.surface_card'))
            .border({ width: 0.5, color: $r('app.color.border_hairline') })
            .borderRadius(18)
            .padding({ left: 13, right: 13 })
            .margin({ left: 4, right: 4, bottom: 4 })
            .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .onClick(() => {
              this.handleAbandonPress();
            })
        }
        .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      // Tide atmospheric full-bleed backdrop
      Column()
        .linearGradient({
          angle: 180,
          colors: [
            [this.getSceneTopColor(), 0.0],
            [this.getSceneBottomColor(), 1.0]
          ]
        })
        .animation({ duration: 380, curve: Curve.FastOutSlowIn })
        .width('100%')
        .height('100%')
        .hitTestBehavior(HitTestMode.None)

      Scroll() {
        Column() {
          // 1. Ultra-clean Top Bar (Left: flexible Countdown/Today pill, Right: DND + Sound + 1-Tap Landscape Clock)
          Row({ space: 6 }) {
            Row() {
              Row({ space: 6 }) {
                Column()
                  .width(7)
                  .height(7)
                  .borderRadius(4)
                  .backgroundColor(this.countdownBadge.length > 0 ? $r('app.color.accent_warn') : $r('app.color.accent_focus'))
                  .flexShrink(0)
                Text(this.getTopStatusLabel())
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_secondary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .flexShrink(1)
              }
              .height(38)
              .padding({ left: 11, right: 12 })
              .borderRadius(19)
              .backgroundColor($r('app.color.surface_card'))
              .border({ width: 0.5, color: $r('app.color.border_hairline') })
              .constraintSize({ maxWidth: '100%' })
              .responseRegion({ x: 0, y: -1, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.95 })
              .onClick(() => {
                this.showCountdownSheet = true;
              })
              .bindSheet($$this.showCountdownSheet, this.countdownSheetBuilder(), {
                detents: [SheetSize.MEDIUM, SheetSize.LARGE],
                dragBar: true,
                scrollSizeMode: ScrollSizeMode.CONTINUOUS,
                backgroundColor: $r('app.color.page_bg'),
                blurStyle: BlurStyle.NONE,
                preferType: SheetType.CENTER
              })
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Start)

            // Focus Do Not Disturb (免打扰) button (always-mounted host for DndControlSheet)
            Stack({ alignContent: Alignment.TopEnd }) {
              Button({ type: ButtonType.Circle }) {
                Image($r('app.media.ic_dnd'))
                  .width(18)
                  .height(18)
                  .fillColor(this.dndEnabled ? $r('app.color.accent_countup') : $r('app.color.text_primary'))
              }
              .backgroundColor(this.dndEnabled ? $r('app.color.accent_countup_soft') : $r('app.color.surface_card'))
              .animation({ duration: 180, curve: Curve.FastOutSlowIn })
              .width(38)
              .height(38)
              .border({
                width: this.dndEnabled ? 0.9 : 0.5,
                color: this.dndEnabled ? $r('app.color.accent_countup') : $r('app.color.border_hairline')
              })
              .responseRegion({ x: -1, y: -1, width: 40, height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
              .accessibilityText(this.dndActive
                ? '专注免打扰生效中，点击调整'
                : (this.dndEnabled ? '专注免打扰已开启，点击调整' : '专注免打扰设置'))
              .onClick(() => {
                this.showDndSheet = true;
              })

              if (this.dndEnabled) {
                Column()
                  .width(8)
                  .height(8)
                  .borderRadius(4)
                  .backgroundColor(this.dndActive ? $r('app.color.accent_countup') : $r('app.color.accent_focus'))
                  .margin({ top: 2, right: 2 })
                  .hitTestBehavior(HitTestMode.None)
              }
            }
            .bindSheet($$this.showDndSheet, this.dndSheetBuilder(), {
              detents: [SheetSize.MEDIUM, SheetSize.LARGE],
              dragBar: true,
              scrollSizeMode: ScrollSizeMode.CONTINUOUS,
              backgroundColor: $r('app.color.page_bg'),
              blurStyle: BlurStyle.NONE,
              preferType: SheetType.CENTER
            })

            // Soundscape button
            Stack({ alignContent: Alignment.TopEnd }) {
              Button({ type: ButtonType.Circle }) {
                Image(this.soundActiveCount > 0 ? $r('app.media.ic_sound') : $r('app.media.ic_sound_off'))
                  .width(18)
                  .height(18)
                  .fillColor(this.soundActiveCount > 0 ? $r('app.color.accent_focus') : $r('app.color.text_primary'))
              }
              .backgroundColor(this.soundActiveCount > 0 ? $r('app.color.accent_focus_soft') : $r('app.color.surface_card'))
              .animation({ duration: 180, curve: Curve.FastOutSlowIn })
              .width(38)
              .height(38)
              .border({ width: 0.5, color: $r('app.color.border_hairline') })
              .responseRegion({ x: -1, y: -1, width: 40, height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
              .accessibilityText('潮汐白噪音场景')
              .onClick(() => {
                this.showSoundSheet = true;
              })

              if (this.soundActiveCount > 0) {
                Column()
                  .width(8)
                  .height(8)
                  .borderRadius(4)
                  .backgroundColor($r('app.color.accent_focus'))
                  .margin({ top: 2, right: 2 })
                  .hitTestBehavior(HitTestMode.None)
              }
            }
            .bindSheet($$this.showSoundSheet, this.soundSheetBuilder(), {
              detents: [SheetSize.MEDIUM, SheetSize.LARGE],
              dragBar: true,
              scrollSizeMode: ScrollSizeMode.CONTINUOUS,
              backgroundColor: $r('app.color.page_bg'),
              blurStyle: BlurStyle.NONE,
              preferType: SheetType.CENTER
            })

            // 1-Tap Landscape Desk Clock capsule button (also unconditionally hosts tagSheet across orientation switches)
            Button({ type: ButtonType.Capsule }) {
              Row({ space: 4 }) {
                Image($r('app.media.ic_fullscreen'))
                  .width(15)
                  .height(15)
                  .fillColor($r('app.color.accent_focus'))
                Text('横屏')
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
              }
            }
            .height(38)
            .padding({ left: 10, right: 11 })
            .backgroundColor($r('app.color.surface_card'))
            .border({ width: 0.5, color: $r('app.color.border_hairline') })
            .responseRegion({ x: 0, y: -1, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
            .accessibilityText('进入横屏专注大时钟')
            .onClick(() => {
              this.openImmersiveZen();
            })
            .bindSheet($$this.showTagSheet, this.tagSheetBuilder(), {
              detents: [SheetSize.MEDIUM, SheetSize.LARGE],
              dragBar: true,
              scrollSizeMode: ScrollSizeMode.CONTINUOUS,
              backgroundColor: $r('app.color.page_bg'),
              blurStyle: BlurStyle.NONE,
              preferType: SheetType.CENTER
            })
          }
          .width('100%')
          .padding({
            left: Math.max(this.getSidePad(), this.leftSafeVp + 8),
            right: Math.max(this.getSidePad(), this.rightSafeVp + 8),
            top: this.isLandscapeLayout ? Math.max(8, this.topSafeVp) : this.topSafeVp + 10,
            bottom: 4
          })

          // 2. Responsive Centerpiece — Vertically centered 2-Column in Landscape, Full-Viewport Balanced Rhythm in Portrait
          if (this.isLandscapeLayout) {
            Row({ space: Math.max(24, Math.min(44, Math.round(this.viewportW * 0.04))) }) {
              // Left Column: Interactive Draggable Growth Dial
              Column() {
                FocusDialCanvas({
                  focusMinutes: this.focusMinutes,
                  progress: this.getProgress(),
                  phase: this.phase,
                  isRunning: this.isRunning,
                  isPristineFocus: this.isPristineFocus(),
                  plantId: normalizePlantSpecies(this.selectedPlant),
                  isDark: this.isDark,
                  dialSize: this.dialSize,
                  onDurationChange: (mins: number) => {
                    this.controller.setDialFocusMinutes(mins);
                  },
                  onTapPlant: () => {
                    this.showPlantSheet = true;
                  },
                  onDragStateChange: (dragging: boolean) => {
                    this.isDialDragging = dragging;
                  }
                })
              }
              .alignItems(HorizontalAlign.Center)
              .justifyContent(FlexAlign.Center)

              // Right Column: Tag, Clock Readout, Quick Presets & Actions
              Column({ space: 8 }) {
                this.tagAndModeRow()
                this.clockReadoutBlock()

                if (this.isPristineFocus()) {
                  this.quickMinuteRow()
                }

                if (this.currentPhase() === TimerPhase.BREAK && this.showBreathingGuide) {
                  BreathingGuideCard({
                    onClose: () => {
                      this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                        this.showBreathingGuide = false;
                      });
                    }
                  })
                    .width('100%')
                }

                this.actionControlsBlock()
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Center)
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            .padding({
              left: Math.max(24, this.leftSafeVp + 12),
              right: Math.max(24, this.rightSafeVp + 12),
              top: 4,
              bottom: 4
            })

            // Bottom floating tab bar clearance spacer so the 2-column centerpiece sits optically centered
            Column()
              .width('100%')
              .height(60 + this.bottomSafeVp)
          } else {
            // Portrait Focal Group (Tag + Scalable Dial + Tabular Clock + Quick Presets)
            Column({ space: this.isCompactPortrait() ? 10 : 16 }) {
              this.tagAndModeRow()

              // Interactive Draggable Circular Growth Dial
              FocusDialCanvas({
                focusMinutes: this.focusMinutes,
                progress: this.getProgress(),
                phase: this.phase,
                isRunning: this.isRunning,
                isPristineFocus: this.isPristineFocus(),
                plantId: normalizePlantSpecies(this.selectedPlant),
                isDark: this.isDark,
                dialSize: this.dialSize,
                onDurationChange: (mins: number) => {
                  this.controller.setDialFocusMinutes(mins);
                },
                onTapPlant: () => {
                  this.showPlantSheet = true;
                },
                onDragStateChange: (dragging: boolean) => {
                  this.isDialDragging = dragging;
                }
              })

              this.clockReadoutBlock()

              if (this.isPristineFocus()) {
                this.quickMinuteRow()
              }

              if (this.currentPhase() === TimerPhase.BREAK && this.showBreathingGuide) {
                BreathingGuideCard({
                  onClose: () => {
                    this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                      this.showBreathingGuide = false;
                    });
                  }
                })
                  .width('100%')
                  .padding({ left: 4, right: 4 })
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Center)
            .padding({
              left: Math.max(this.getSidePad(), this.leftSafeVp + 8),
              right: Math.max(this.getSidePad(), this.rightSafeVp + 8),
              top: 8,
              bottom: 8
            })

            // Ergonomic Thumb-Zone Primary CTA & Secondary Pills (anchored cleanly above the floating tab bar)
            Column() {
              this.actionControlsBlock()
            }
            .width('100%')
            .alignItems(HorizontalAlign.Center)
            .padding({
              left: Math.max(this.getSidePad(), this.leftSafeVp + 8),
              right: Math.max(this.getSidePad(), this.rightSafeVp + 8),
              top: 10,
              bottom: (this.viewportH > 0 && this.viewportH < 500 ? 68 : 92) + this.bottomSafeVp
            })
          }
        }
        .width('100%')
        .constraintSize({
          maxWidth: this.isLandscapeLayout ? 860 : 640,
          minHeight: this.viewportH > 0 ? this.viewportH : '100%'
        })
        .justifyContent(FlexAlign.SpaceBetween)
        .bindSheet($$this.showPlantSheet, this.plantSheetBuilder(), {
          detents: [SheetSize.MEDIUM, SheetSize.LARGE],
          dragBar: true,
          scrollSizeMode: ScrollSizeMode.CONTINUOUS,
          backgroundColor: $r('app.color.page_bg'),
          blurStyle: BlurStyle.NONE,
          preferType: SheetType.CENTER
        })
      }
      .width('100%')
      .height('100%')
      .align(Alignment.Top)
      .enableScrollInteraction(!this.isDialDragging)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .onAreaChange((_oldVal: Area, newVal: Area) => {
      const w = Number(newVal.width);
      const h = Number(newVal.height);
      if (!isNaN(w) && !isNaN(h) && w > 0 && h > 0) {
        if (Math.abs(w - this.viewportW) >= 2) {
          this.viewportW = w;
        }
        if (Math.abs(h - this.viewportH) >= 2) {
          this.viewportH = h;
        }
        const landscape = w > h && w >= 520;
        if (landscape !== this.isLandscapeLayout) {
          this.isLandscapeLayout = landscape;
          if (this.isDialDragging) {
            this.isDialDragging = false;
          }
        }
        const nextSize = this.computeDialSize(w, h, landscape);
        if (Math.abs(nextSize - this.dialSize) >= 4) {
          this.dialSize = nextSize;
        }
      }
    })
  }
}
