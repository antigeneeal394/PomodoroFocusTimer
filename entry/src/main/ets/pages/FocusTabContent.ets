import {
  FOCUS_SCENE_PRESETS,
  FocusScenePreset,
  formatEstimatedEndTime,
  getPhaseAccentHex,
  getPhaseFillHex,
  getPhaseTabLabel,
  getTimeGreeting,
  MINDFUL_QUOTES,
  SubtaskProgress,
  TaskSubtask,
  TimerPhase
} from '../model/PomodoroModels';
import { computeSubtaskProgress, DailyGoalProgress } from '../model/PomodoroAnalytics';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { TimerRingCanvas } from '../components/TimerRingCanvas';
import { SoundMixerSheet } from '../components/SoundMixerSheet';
import { TaskPickerSheet } from '../components/TaskPickerSheet';
import { DndControlSheet } from '../components/DndControlSheet';
import { BreathingGuideCard } from '../components/BreathingGuideCard';
import { QuickCaptureSheet } from '../components/QuickCaptureSheet';

@Component
export struct FocusTabContent {
  @StorageProp(StoreKeys.PHASE) phase: string = TimerPhase.FOCUS;
  @StorageProp(StoreKeys.RUNNING) isRunning: boolean = false;
  @StorageProp(StoreKeys.IS_LONG_BREAK) isLongBreak: boolean = false;
  @StorageProp(StoreKeys.REMAINING_SEC) remainingSeconds: number = 1500;
  @StorageProp(StoreKeys.TOTAL_SEC) totalSeconds: number = 1500;
  @StorageProp(StoreKeys.ELAPSED_SEC) elapsedSeconds: number = 0;
  @StorageProp(StoreKeys.ACTIVE_TASK_ID) @Watch('syncDerivedData') activeTaskId: string = '';
  @StorageProp(StoreKeys.ACTIVE_TASK_TITLE) activeTaskTitle: string = '';
  @StorageProp(StoreKeys.SOUND_MIX_LABEL) soundMixLabel: string = '静音';
  @StorageProp(StoreKeys.SOUND_ACTIVE_COUNT) soundActiveCount: number = 0;
  @StorageProp(StoreKeys.DAILY_GOAL_MIN) @Watch('syncDerivedData') dailyGoalMinutes: number = 120;
  @StorageProp(StoreKeys.THOUGHT_COUNT) thoughtCount: number = 0;
  @StorageProp(StoreKeys.DATA_VERSION) @Watch('syncDerivedData') dataVersion: number = 0;
  @StorageProp(StoreKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.DND_ENABLED) dndEnabled: boolean = true;
  @StorageProp(StoreKeys.DND_ACTIVE) dndActive: boolean = false;
  @StorageProp(StoreKeys.LANDSCAPE_ENABLED) landscapeEnabled: boolean = false;

  @State showSoundSheet: boolean = false;
  @State showTaskPicker: boolean = false;
  @State showDndSheet: boolean = false;
  @State showQuickCapture: boolean = false;
  @State showBreathingGuide: boolean = false;
  @State subtasksExpanded: boolean = false;
  @State quoteIndex: number = 0;
  @State dialSize: number = 244;

  // Cached derived state (recomputed ONLY when dataVersion/activeTaskId/dailyGoalMinutes changes, never on 1Hz ticks!)
  @State cachedTodayPomodoros: number = 0;
  @State cachedTodayCycleCount: number = 0;
  @State cachedFocusMinutes: number = 25;
  @State cachedHeaderSubtitle: string = '';
  @State cachedSubtasks: TaskSubtask[] = [];
  @State cachedSubtaskProgress: SubtaskProgress = {
    total: 0,
    completed: 0,
    allDone: false
  };
  @State cachedGoalProgress: DailyGoalProgress = {
    completedMinutes: 0,
    goalMinutes: 120,
    percent: 0,
    isAchieved: false,
    remainingMinutes: 120
  };

  private controller: PomodoroController = PomodoroController.getInstance();
  private headerDateObj: Date = new Date();

  aboutToAppear(): void {
    this.syncDerivedData();
  }

  private syncDerivedData(): void {
    this.cachedGoalProgress = this.controller.getDailyGoalProgress();
    const todayCount = this.controller.getTodayPomodoros();
    const todayMins = this.controller.getTodayMinutes();
    this.cachedTodayPomodoros = todayCount;
    if (todayCount <= 0) {
      this.cachedTodayCycleCount = 0;
    } else {
      const mod = todayCount % 4;
      this.cachedTodayCycleCount = mod === 0 ? 4 : mod;
    }
    this.cachedFocusMinutes = this.controller.getSettings().focusMinutes;
    if (todayCount > 0) {
      this.cachedHeaderSubtitle = `今日 ${todayCount} 番茄 · ${todayMins} 分钟`;
    } else {
      this.headerDateObj.setTime(Date.now());
      this.cachedHeaderSubtitle = getTimeGreeting(this.headerDateObj.getHours());
    }
    const activeTask = this.activeTaskId ? this.controller.getActiveTask() : null;
    const subs = activeTask && activeTask.subtasks && activeTask.subtasks.length > 0 ? activeTask.subtasks : [];
    this.cachedSubtasks = subs;
    this.cachedSubtaskProgress = computeSubtaskProgress(subs);
  }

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

  private getFocusElapsedSeconds(): number {
    if (this.getCurrentPhase() !== TimerPhase.FOCUS) {
      return 0;
    }
    return Math.max(0, this.totalSeconds - this.remainingSeconds);
  }

  private canFinishFocusEarly(): boolean {
    return this.getCurrentPhase() === TimerPhase.FOCUS && this.getFocusElapsedSeconds() >= 60;
  }

  private getProgress(): number {
    if (this.getCurrentPhase() === TimerPhase.COUNT_UP) {
      if (this.elapsedSeconds <= 0) {
        return 0;
      }
      const mod = this.elapsedSeconds % 60;
      return mod === 0 ? 1 : mod / 60;
    }
    if (this.totalSeconds <= 0) {
      return 0;
    }
    const elapsed = Math.max(0, this.totalSeconds - this.remainingSeconds);
    return Math.min(1, elapsed / this.totalSeconds);
  }

  private getDialCaption(): string {
    const cur = this.getCurrentPhase();
    if (this.isRunning && cur !== TimerPhase.COUNT_UP && this.remainingSeconds > 0) {
      const endHM = formatEstimatedEndTime(this.remainingSeconds);
      if (cur === TimerPhase.BREAK && this.isLongBreak) {
        return `4 轮长休息 · 预计 ${endHM} 结束`;
      }
      return `预计 ${endHM} 结束`;
    }
    if (cur === TimerPhase.BREAK) {
      return this.isLongBreak ? '已完成 4 轮周期 · 享受长休息恢复精力' : '放松双眼与肩颈，恢复专注能量';
    }
    if (cur === TimerPhase.COUNT_UP) {
      return this.elapsedSeconds >= 60 ? '点击右下角 ✓ 即可结束并入账' : '正计时满 1 分钟可计入专注统计';
    }
    return this.cachedTodayPomodoros > 0 ? `今日已完成 ${this.cachedTodayPomodoros} 个番茄` : '开启今天第一段深度专注';
  }

  private handleResetRequest(): void {
    const cur = this.getCurrentPhase();
    const activeElapsed = cur === TimerPhase.COUNT_UP
      ? this.elapsedSeconds
      : (cur === TimerPhase.FOCUS ? this.getFocusElapsedSeconds() : 0);
    if (activeElapsed >= 60) {
      const mins = Math.max(1, Math.round(activeElapsed / 60));
      const saveHint = cur === TimerPhase.COUNT_UP
        ? '如已完成，可点击右下角 ✓ 结束并入账。'
        : '如已完成，可点击「提前完成」保存时长。';
      this.getUIContext().showAlertDialog({
        title: '重置当前专注？',
        message: `当前已专注约 ${mins} 分钟，重置将清空本轮进度且不计入统计。${saveHint}`,
        primaryButton: {
          value: '继续专注',
          action: () => {}
        },
        secondaryButton: {
          value: '确认重置',
          fontColor: $r('app.color.danger'),
          action: () => {
            this.controller.resetTimer();
          }
        }
      });
      return;
    }
    this.controller.resetTimer();
  }

  private handleEarlyFinishRequest(): void {
    const elapsedSec = this.getFocusElapsedSeconds();
    if (elapsedSec < 60) {
      this.controller.showBanner('专注满 1 分钟才可提前计入统计');
      return;
    }
    const mins = Math.max(1, Math.round(elapsedSec / 60));
    this.getUIContext().showAlertDialog({
      title: '提前完成本次专注？',
      message: `已专注 ${mins} 分钟，确认后将计入今日统计与任务进度，并进入休息阶段。`,
      primaryButton: {
        value: '继续专注',
        action: () => {}
      },
      secondaryButton: {
        value: '提前结算',
        fontColor: $r('app.color.accent_break'),
        action: () => {
          this.controller.finishFocusEarly();
        }
      }
    });
  }

  private getPrimaryButtonText(): string {
    const cur = this.getCurrentPhase();
    if (this.isRunning) {
      if (cur === TimerPhase.BREAK) {
        return this.isLongBreak ? '暂停长休息' : '暂停休息';
      }
      if (cur === TimerPhase.COUNT_UP) {
        return '暂停计时';
      }
      return '暂停专注';
    }
    if (cur === TimerPhase.COUNT_UP) {
      return this.elapsedSeconds > 0 ? '继续正计时' : '开始正计时';
    }
    if (cur === TimerPhase.BREAK) {
      if (this.isLongBreak) {
        return this.remainingSeconds < this.totalSeconds ? '继续长休息' : '开始长休息';
      }
      return this.remainingSeconds < this.totalSeconds ? '继续休息' : '开始休息';
    }
    return this.remainingSeconds < this.totalSeconds ? '继续专注' : '开始专注';
  }

  private getCurrentQuote(): string {
    const idx = this.quoteIndex % MINDFUL_QUOTES.length;
    return MINDFUL_QUOTES[idx];
  }

  @Builder
  phaseTabButton(item: TimerPhase) {
    Button(getPhaseTabLabel(item))
      .fontColor(this.phase === item ? '#FFFFFF' : $r('app.color.text_secondary'))
      .backgroundColor(this.phase === item ? getPhaseFillHex(item) : Color.Transparent)
      .animation({ duration: 200, curve: Curve.FastOutSlowIn })
      .layoutWeight(1)
      .height(38)
      .fontSize(14)
      .fontWeight(this.phase === item ? FontWeight.Medium : FontWeight.Regular)
      .borderRadius(19)
      .responseRegion({ x: 0, y: -2, width: '100%', height: 42 })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
      .onClick(() => {
        this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
          if (item !== TimerPhase.BREAK) {
            this.showBreathingGuide = false;
          }
          this.controller.switchPhase(item);
        });
      })
  }

  @Builder
  scenePresetButton(scene: FocusScenePreset) {
    Button() {
      Column({ space: 1 }) {
        Text(scene.label)
          .fontSize(11)
          .minFontSize(9)
          .maxFontSize(11)
          .fontWeight(this.cachedFocusMinutes === scene.minutes ? FontWeight.Bold : FontWeight.Medium)
          .fontColor(this.cachedFocusMinutes === scene.minutes
            ? $r('app.color.accent_focus')
            : $r('app.color.text_primary'))
          .maxLines(1)
        Text(`${scene.minutes}分钟`)
          .fontSize(10)
          .minFontSize(8)
          .maxFontSize(10)
          .fontColor(this.cachedFocusMinutes === scene.minutes
            ? $r('app.color.accent_focus')
            : $r('app.color.text_tertiary'))
          .fontFeature('"tnum" 1')
          .maxLines(1)
      }
      .alignItems(HorizontalAlign.Center)
    }
    .backgroundColor(this.cachedFocusMinutes === scene.minutes
      ? $r('app.color.accent_focus_soft')
      : $r('app.color.surface_pill'))
    .border({
      width: this.cachedFocusMinutes === scene.minutes ? 1.0 : 0.0,
      color: $r('app.color.accent_focus')
    })
    .animation({ duration: 180, curve: Curve.FastOutSlowIn })
    .layoutWeight(1)
    .height(42)
    .fontColor(this.cachedFocusMinutes === scene.minutes
      ? $r('app.color.accent_focus')
      : $r('app.color.text_primary'))
    .borderRadius(16)
    .padding({ left: 4, right: 4 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
    .onClick(() => {
      this.controller.applyQuickFocusMinutes(scene.minutes);
    })
  }

  @Builder
  cycleDot(threshold: number) {
    Column()
      .width(this.cachedTodayCycleCount >= threshold ? 14 : 6)
      .backgroundColor(this.cachedTodayCycleCount >= threshold ? $r('app.color.accent_focus') : $r('app.color.ring_track'))
      .animation({ duration: 220, curve: Curve.FastOutSlowIn })
      .height(6)
      .borderRadius(3)
  }

  private getPhaseShadowColor(): string {
    if (this.isDark) {
      return '#4D000000';
    }
    const cur = this.getCurrentPhase();
    if (cur === TimerPhase.BREAK) {
      return '#331A9E86';
    }
    if (cur === TimerPhase.COUNT_UP) {
      return '#33316CE6';
    }
    return '#33E54D3C';
  }

  @Builder
  soundSheetBuilder() {
    SoundMixerSheet({
      onClose: () => {
        this.showSoundSheet = false;
      }
    })
  }

  @Builder
  taskPickerBuilder() {
    TaskPickerSheet({
      onClose: () => {
        this.showTaskPicker = false;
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
  quickCaptureBuilder() {
    QuickCaptureSheet({
      onClose: () => {
        this.showQuickCapture = false;
      }
    })
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      // Subtle ambient radial halo matching current phase (non-interactive)
      Column()
        .width('100%')
        .height(340)
        .linearGradient({
          angle: 180,
          colors: [
            [getPhaseAccentHex(this.getCurrentPhase()), 0.0],
            ['#00000000', 1.0]
          ]
        })
        .opacity(this.isDark ? 0.16 : 0.10)
        .hitTestBehavior(HitTestMode.None)

      Scroll() {
        Column({ space: 12 }) {
          // Top header bar
          Row() {
            Column({ space: 3 }) {
              Text('番茄专注')
                .fontSize(24)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Text(this.cachedHeaderSubtitle)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            .padding({ right: 8 })

            Row({ space: 8 }) {
              // Do Not Disturb quick button
              Stack({ alignContent: Alignment.TopEnd }) {
                Button({ type: ButtonType.Circle }) {
                  Image($r('app.media.ic_dnd'))
                    .width(19)
                    .height(19)
                    .fillColor(this.dndEnabled ? $r('app.color.accent_dnd') : $r('app.color.text_primary'))
                }
                .backgroundColor(this.dndActive ? $r('app.color.accent_dnd_soft') : $r('app.color.surface_card_solid'))
                .border({
                  width: this.dndActive ? 1.0 : 0.5,
                  color: this.dndActive ? $r('app.color.accent_dnd') : $r('app.color.border_hairline')
                })
                .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                .width(40)
                .height(40)
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
                .accessibilityText('专注免打扰设置')
                .onClick(() => {
                  this.showDndSheet = true;
                })
                .bindSheet($$this.showDndSheet, this.dndSheetBuilder(), {
                  detents: [SheetSize.MEDIUM, SheetSize.LARGE],
                  backgroundColor: $r('app.color.page_bg'),
                  blurStyle: BlurStyle.Thick,
                  scrollSizeMode: ScrollSizeMode.CONTINUOUS,
                  showClose: false
                })

                if (this.dndEnabled) {
                  Column()
                    .width(8)
                    .height(8)
                    .borderRadius(4)
                    .backgroundColor($r('app.color.accent_dnd'))
                    .margin({ top: 3, right: 3 })
                    .hitTestBehavior(HitTestMode.None)
                }
              }

              // Multi-track white noise mixer button
              Stack({ alignContent: Alignment.TopEnd }) {
                Button({ type: ButtonType.Circle }) {
                  Image(this.soundActiveCount > 0 ? $r('app.media.ic_sound') : $r('app.media.ic_sound_off'))
                    .width(19)
                    .height(19)
                    .fillColor(this.soundActiveCount > 0
                      ? getPhaseAccentHex(this.getCurrentPhase())
                      : $r('app.color.text_primary'))
                }
                .width(40)
                .height(40)
                .backgroundColor($r('app.color.surface_card_solid'))
                .border({ width: 0.5, color: $r('app.color.border_hairline') })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
                .accessibilityText('白噪音混音台')
                .onClick(() => {
                  this.showSoundSheet = true;
                })
                .bindSheet($$this.showSoundSheet, this.soundSheetBuilder(), {
                  detents: [SheetSize.MEDIUM, SheetSize.LARGE],
                  backgroundColor: $r('app.color.page_bg'),
                  blurStyle: BlurStyle.Thick,
                  scrollSizeMode: ScrollSizeMode.CONTINUOUS,
                  showClose: false
                })

                if (this.soundActiveCount > 0) {
                  Column()
                    .width(8)
                    .height(8)
                    .borderRadius(4)
                    .backgroundColor(getPhaseAccentHex(this.getCurrentPhase()))
                    .margin({ top: 3, right: 3 })
                    .hitTestBehavior(HitTestMode.None)
                }
              }

              // Immersive / Landscape fullscreen button
              Button({ type: ButtonType.Circle }) {
                Image($r('app.media.ic_fullscreen'))
                  .width(19)
                  .height(19)
                  .fillColor($r('app.color.text_primary'))
              }
              .width(40)
              .height(40)
              .backgroundColor($r('app.color.surface_card_solid'))
              .border({ width: 0.5, color: $r('app.color.border_hairline') })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
              .accessibilityText('进入全屏专注时钟')
              .onClick(() => {
                if (this.landscapeEnabled && !this.isRunning) {
                  this.controller.prepareLandscapeClockEntry();
                }
                this.getUIContext().getRouter().pushUrl({
                  url: 'pages/ImmersivePage',
                  params: { forceLandscape: this.landscapeEnabled }
                }).catch(() => {
                  // Ignore navigation errors in previewer
                });
              })
            }
          }
          .width('100%')
          .padding({ top: this.topSafeVp + 8 })

          // Daily Focus Goal Progress Strip (tappable to jump to Stats)
          Column({ space: 6 }) {
            Row() {
              Text(`今日目标 ${this.cachedGoalProgress.completedMinutes}/${this.cachedGoalProgress.goalMinutes} 分钟`)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .fontFeature('"tnum" 1')
              Blank()
              Text(this.cachedGoalProgress.isAchieved ? '已达标 ✓' : `${this.cachedGoalProgress.percent}%`)
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.cachedGoalProgress.isAchieved ? $r('app.color.accent_break') : $r('app.color.accent_focus'))
                .fontFeature('"tnum" 1')
            }
            .width('100%')

            Progress({ value: this.cachedGoalProgress.percent, total: 100, type: ProgressType.Linear })
              .width('100%')
              .height(4)
              .color(this.cachedGoalProgress.isAchieved ? $r('app.color.accent_break') : getPhaseAccentHex(this.getCurrentPhase()))
              .backgroundColor($r('app.color.ring_track'))
          }
          .opacity(this.isRunning ? 0.86 : 1.0)
          .animation({ duration: 240, curve: Curve.FastOutSlowIn })
          .width('100%')
          .constraintSize({ minHeight: 44 })
          .padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .borderRadius(16)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
          .onClick(() => {
            AppStorage.setOrCreate<number>(StoreKeys.REQUESTED_TAB, 2);
          })

          // Segmented mode capsule: persistent nodes -> silky color morph without node teardown
          Row({ space: 4 }) {
            this.phaseTabButton(TimerPhase.FOCUS)
            this.phaseTabButton(TimerPhase.BREAK)
            this.phaseTabButton(TimerPhase.COUNT_UP)
          }
          .opacity(this.isRunning ? 0.88 : 1.0)
          .animation({ duration: 240, curve: Curve.FastOutSlowIn })
          .width('100%')
          .padding(4)
          .borderRadius(23)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })

          // Bound task selector card + optional inline subtask checklist (sibling click targets, zero bubbling)
          Column({ space: 0 }) {
            Row({ space: 6 }) {
              Row({ space: 10 }) {
                Column()
                  .width(8)
                  .height(8)
                  .borderRadius(4)
                  .backgroundColor(getPhaseAccentHex(this.getCurrentPhase()))

                Text(this.activeTaskTitle ? this.activeTaskTitle : '点击关联一个专注任务')
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.activeTaskTitle ? $r('app.color.text_primary') : $r('app.color.text_secondary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)

                Image($r('app.media.ic_chevron_right'))
                  .width(16)
                  .height(16)
                  .fillColor($r('app.color.text_tertiary'))
              }
              .layoutWeight(1)
              .constraintSize({ minHeight: 42 })
              .padding({
                left: 16,
                right: this.cachedSubtaskProgress.total > 0 ? 6 : 14,
                top: 11,
                bottom: 11
              })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
              .accessibilityText(this.activeTaskTitle ? `当前专注任务 ${this.activeTaskTitle}，点击切换` : '点击关联一个专注任务')
              .onClick(() => {
                this.showTaskPicker = true;
              })

              if (this.cachedSubtaskProgress.total > 0) {
                Button() {
                  Row({ space: 4 }) {
                    Text(`步骤 ${this.cachedSubtaskProgress.completed}/${this.cachedSubtaskProgress.total}`)
                      .fontSize(11)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.cachedSubtaskProgress.allDone
                        ? $r('app.color.accent_break')
                        : $r('app.color.accent_focus'))
                      .fontFeature('"tnum" 1')
                      .maxLines(1)
                    Text(this.subtasksExpanded ? '▴' : '▾')
                      .fontSize(10)
                      .fontColor(this.cachedSubtaskProgress.allDone
                        ? $r('app.color.accent_break')
                        : $r('app.color.accent_focus'))
                  }
                }
                .backgroundColor(this.cachedSubtaskProgress.allDone
                  ? $r('app.color.accent_break_soft')
                  : $r('app.color.accent_focus_soft'))
                .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                .height(30)
                .padding({ left: 10, right: 10 })
                .margin({ right: 10 })
                .borderRadius(15)
                .responseRegion({ x: -2, y: -5, width: '100%', height: 40 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.93 })
                .accessibilityText(this.subtasksExpanded ? '收起子任务清单' : '展开子任务清单')
                .onClick(() => {
                  this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                    this.subtasksExpanded = !this.subtasksExpanded;
                  });
                })
              }
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            if (this.subtasksExpanded && this.cachedSubtasks.length > 0) {
              Column({ space: 0 }) {
                Divider()
                  .color($r('app.color.divider_subtle'))
                  .strokeWidth(0.5)
                  .margin({ left: 16, right: 16 })

                Column({ space: 2 }) {
                  ForEach(this.cachedSubtasks, (sub: TaskSubtask) => {
                    Row({ space: 10 }) {
                      Stack({ alignContent: Alignment.Center }) {
                        Column()
                          .backgroundColor(sub.done ? $r('app.color.accent_break_fill') : Color.Transparent)
                          .border({
                            width: 1.5,
                            color: sub.done ? $r('app.color.accent_break_fill') : $r('app.color.text_tertiary')
                          })
                          .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                          .width(18)
                          .height(18)
                          .borderRadius(9)
                        if (sub.done) {
                          Image($r('app.media.ic_check'))
                            .width(10)
                            .height(10)
                            .fillColor('#FFFFFF')
                        }
                      }

                      Text(sub.title)
                        .fontSize(13)
                        .fontColor(sub.done ? $r('app.color.text_tertiary') : $r('app.color.text_primary'))
                        .decoration({ type: sub.done ? TextDecorationType.LineThrough : TextDecorationType.None })
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .layoutWeight(1)
                    }
                    .width('100%')
                    .constraintSize({ minHeight: 40 })
                    .padding({ left: 16, right: 16, top: 8, bottom: 8 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
                    .accessibilityGroup(true)
                    .accessibilityText(`${sub.title}，${sub.done ? '已完成' : '未完成'}`)
                    .onClick(() => {
                      if (this.activeTaskId) {
                        this.controller.toggleTaskSubtask(this.activeTaskId, sub.id);
                      }
                    })
                  }, (sub: TaskSubtask) => `${sub.id}_${sub.done}_${sub.title}`)
                }
                .width('100%')
                .padding({ top: 4, bottom: 8 })
              }
              .width('100%')
              .transition(TransitionEffect.OPACITY
                .combine(TransitionEffect.translate({ y: -6 }))
                .animation({ duration: 200, curve: Curve.FastOutSlowIn }))
            }
          }
          .width('100%')
          .borderRadius(20)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })
          .bindSheet($$this.showTaskPicker, this.taskPickerBuilder(), {
            detents: [SheetSize.MEDIUM, SheetSize.LARGE],
            backgroundColor: $r('app.color.page_bg'),
            blurStyle: BlurStyle.Thick,
            scrollSizeMode: ScrollSizeMode.CONTINUOUS,
            showClose: false
          })

          // Center Hero Glass Dial Card (the single hero frosted surface sitting over the soft phase halo)
          Column({ space: 12 }) {
            // Top micro-row: 4-pomodoro cycle dots + tappable mindful quote
            Row({ space: 8 }) {
              Row({ space: 4 }) {
                this.cycleDot(1)
                this.cycleDot(2)
                this.cycleDot(3)
                this.cycleDot(4)
              }
              .accessibilityGroup(true)
              .accessibilityText(`本周期已完成 ${this.cachedTodayCycleCount} 轮，共 4 轮`)

              Text(this.getCurrentQuote())
                .fontSize(11)
                .fontColor($r('app.color.text_tertiary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .textAlign(TextAlign.End)
                .layoutWeight(1)
                .responseRegion({ x: 0, y: -12, width: '100%', height: 40 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
                .onClick(() => {
                  this.quoteIndex = (this.quoteIndex + 1) % MINDFUL_QUOTES.length;
                })
            }
            .width('100%')
            .padding({ left: 2, right: 2 })

            TimerRingCanvas({
              progress: this.getProgress(),
              phase: this.phase,
              isDark: this.isDark,
              isRunning: this.isRunning,
              isLongBreak: this.isLongBreak,
              displaySeconds: this.getDisplaySeconds(),
              captionText: this.getDialCaption(),
              dialSize: this.dialSize
            })

            // Contextual pills row inside dial card (persistent scene presets when idle & untouched)
            if (!this.isRunning && this.getCurrentPhase() === TimerPhase.FOCUS && this.remainingSeconds === this.totalSeconds) {
              Column({ space: 8 }) {
                Row({ space: 6 }) {
                  this.scenePresetButton(FOCUS_SCENE_PRESETS[0])
                  this.scenePresetButton(FOCUS_SCENE_PRESETS[1])
                  this.scenePresetButton(FOCUS_SCENE_PRESETS[2])
                  this.scenePresetButton(FOCUS_SCENE_PRESETS[3])
                }
                .width('100%')

                if (this.thoughtCount > 0) {
                  Button(`闪念暂存箱 · ${this.thoughtCount} 条待整理`)
                    .height(32)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.accent_focus'))
                    .backgroundColor($r('app.color.accent_focus_soft'))
                    .borderRadius(16)
                    .padding({ left: 14, right: 14 })
                    .responseRegion({ x: 0, y: -4, width: '100%', height: 40 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                    .onClick(() => {
                      this.showQuickCapture = true;
                    })
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Center)
            } else {
              Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center, alignItems: ItemAlign.Center }) {
                if (this.getCurrentPhase() === TimerPhase.BREAK) {
                  Button(this.showBreathingGuide ? '收起呼吸引导' : '正念呼吸引导')
                    .height(34)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.accent_break'))
                    .backgroundColor($r('app.color.accent_break_soft'))
                    .borderRadius(17)
                    .padding({ left: 13, right: 13 })
                    .margin({ left: 4, right: 4, top: 2, bottom: 2 })
                    .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                    .onClick(() => {
                      this.getUIContext().animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => {
                        this.showBreathingGuide = !this.showBreathingGuide;
                      });
                    })
                }

                if (this.canFinishFocusEarly()) {
                  Button('提前完成')
                    .height(34)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.accent_break'))
                    .backgroundColor($r('app.color.accent_break_soft'))
                    .borderRadius(17)
                    .padding({ left: 13, right: 13 })
                    .margin({ left: 4, right: 4, top: 2, bottom: 2 })
                    .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                    .onClick(() => {
                      this.handleEarlyFinishRequest();
                    })
                }

                if (this.getCurrentPhase() !== TimerPhase.BREAK || this.thoughtCount > 0) {
                  Button(this.thoughtCount > 0 ? `闪念 · ${this.thoughtCount}` : '记闪念')
                    .fontColor(this.thoughtCount > 0 ? $r('app.color.accent_focus') : $r('app.color.text_secondary'))
                    .backgroundColor(this.thoughtCount > 0 ? $r('app.color.accent_focus_soft') : $r('app.color.surface_pill'))
                    .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                    .height(34)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .borderRadius(17)
                    .padding({ left: 13, right: 13 })
                    .margin({ left: 4, right: 4, top: 2, bottom: 2 })
                    .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                    .accessibilityText('打开闪念暂存箱')
                    .onClick(() => {
                      this.showQuickCapture = true;
                    })
                }

                if (this.dndActive) {
                  Row({ space: 5 }) {
                    Image($r('app.media.ic_dnd'))
                      .width(13)
                      .height(13)
                      .fillColor($r('app.color.accent_dnd'))
                    Text('免打扰中')
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.accent_dnd'))
                      .maxLines(1)
                  }
                  .height(34)
                  .padding({ left: 12, right: 12 })
                  .borderRadius(17)
                  .backgroundColor($r('app.color.accent_dnd_soft'))
                  .margin({ left: 4, right: 4, top: 2, bottom: 2 })
                  .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                  .onClick(() => {
                    this.showDndSheet = true;
                  })
                }

                if (this.soundActiveCount > 0) {
                  Row({ space: 5 }) {
                    Image($r('app.media.ic_sound'))
                      .width(14)
                      .height(14)
                      .fillColor(getPhaseAccentHex(this.getCurrentPhase()))
                    Text(this.soundMixLabel)
                      .fontSize(12)
                      .fontColor($r('app.color.text_secondary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .constraintSize({ maxWidth: 140 })
                  }
                  .height(34)
                  .padding({ left: 12, right: 12 })
                  .borderRadius(17)
                  .backgroundColor($r('app.color.surface_pill'))
                  .margin({ left: 4, right: 4, top: 2, bottom: 2 })
                  .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                  .onClick(() => {
                    this.showSoundSheet = true;
                  })
                }

                if (this.getCurrentPhase() !== TimerPhase.COUNT_UP) {
                  Button('+5 分钟')
                    .height(34)
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .backgroundColor($r('app.color.surface_pill'))
                    .borderRadius(17)
                    .padding({ left: 13, right: 13 })
                    .margin({ left: 4, right: 4, top: 2, bottom: 2 })
                    .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                    .onClick(() => {
                      this.controller.extendCurrentTimer(5);
                    })
                } else {
                  Button('横屏大钟')
                    .height(34)
                    .fontSize(12)
                    .fontColor($r('app.color.accent_countup'))
                    .backgroundColor($r('app.color.accent_countup_soft'))
                    .borderRadius(17)
                    .padding({ left: 13, right: 13 })
                    .margin({ left: 4, right: 4, top: 2, bottom: 2 })
                    .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                    .onClick(() => {
                      this.getUIContext().getRouter().pushUrl({
                        url: 'pages/ImmersivePage',
                        params: { forceLandscape: true }
                      }).catch(() => {});
                    })
                }
              }
              .width('100%')
            }
          }
          .border({
            width: this.isRunning ? 1.0 : 0.5,
            color: this.isRunning ? getPhaseAccentHex(this.getCurrentPhase()) : $r('app.color.border_hairline')
          })
          .animation({ duration: 220, curve: Curve.FastOutSlowIn })
          .width('100%')
          .padding({ top: 14, bottom: 14, left: 16, right: 16 })
          .borderRadius(28)
          .backgroundColor($r('app.color.surface_card'))
          .backgroundBlurStyle(BlurStyle.Thin)
          .alignItems(HorizontalAlign.Center)
          .bindSheet($$this.showQuickCapture, this.quickCaptureBuilder(), {
            detents: [SheetSize.MEDIUM, SheetSize.LARGE],
            backgroundColor: $r('app.color.page_bg'),
            blurStyle: BlurStyle.Thick,
            scrollSizeMode: ScrollSizeMode.CONTINUOUS,
            showClose: false
          })

          // Break-phase 4-4-6 mindful breathing companion card
          if (this.getCurrentPhase() === TimerPhase.BREAK && this.showBreathingGuide) {
            Column() {
              BreathingGuideCard({
                onClose: () => {
                  this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                    this.showBreathingGuide = false;
                  });
                }
              })
            }
            .width('100%')
            .transition(TransitionEffect.OPACITY
              .combine(TransitionEffect.translate({ y: -8 }))
              .animation({ duration: 220, curve: Curve.FastOutSlowIn }))
          }

          // Primary Transport Control Dock
          Row({ space: 22 }) {
            // Reset
            Button({ type: ButtonType.Circle }) {
              Image($r('app.media.ic_reset'))
                .width(22)
                .height(22)
                .fillColor($r('app.color.text_secondary'))
            }
            .width(54)
            .height(54)
            .backgroundColor($r('app.color.surface_card_solid'))
            .border({ width: 0.5, color: $r('app.color.border_hairline') })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
            .accessibilityText('重置计时器')
            .onClick(() => {
              this.handleResetRequest();
            })

            // Play / Pause Hero Pill
            Button() {
              Row({ space: 10 }) {
                Image(this.isRunning ? $r('app.media.ic_pause') : $r('app.media.ic_play'))
                  .width(22)
                  .height(22)
                  .fillColor('#FFFFFF')
                Text(this.getPrimaryButtonText())
                  .fontSize(17)
                  .fontWeight(FontWeight.Medium)
                  .fontColor('#FFFFFF')
              }
            }
            .backgroundColor(getPhaseFillHex(this.getCurrentPhase()))
            .linearGradient({
              angle: 135,
              colors: [
                [getPhaseFillHex(this.getCurrentPhase()), 0.0],
                [getPhaseAccentHex(this.getCurrentPhase()), 1.0]
              ]
            })
            .shadow({
              radius: 22,
              color: this.getPhaseShadowColor(),
              offsetX: 0,
              offsetY: 8
            })
            .animation({ duration: 200, curve: Curve.FastOutSlowIn })
            .height(60)
            .layoutWeight(1)
            .borderRadius(30)
            .fontColor('#FFFFFF')
            .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.96 })
            .onClick(() => {
              this.controller.toggleStartPause();
            })

            // Right Action: Finish & Save (for Count-Up) or Skip Phase (for Countdown)
            if (this.getCurrentPhase() === TimerPhase.COUNT_UP) {
              Button({ type: ButtonType.Circle }) {
                Image($r('app.media.ic_check'))
                  .width(22)
                  .height(22)
                  .fillColor(this.elapsedSeconds >= 60 ? '#FFFFFF' : $r('app.color.text_tertiary'))
              }
              .backgroundColor(this.elapsedSeconds >= 60 ? $r('app.color.accent_break_fill') : $r('app.color.surface_card_solid'))
              .border({
                width: 0.5,
                color: this.elapsedSeconds >= 60 ? $r('app.color.accent_break_fill') : $r('app.color.border_hairline')
              })
              .animation({ duration: 200, curve: Curve.FastOutSlowIn })
              .width(54)
              .height(54)
              .fontColor('#FFFFFF')
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
              .accessibilityText('结束并保存正计时')
              .onClick(() => {
                this.controller.finishCountUpSession();
              })
            } else {
              Button({ type: ButtonType.Circle }) {
                Image($r('app.media.ic_skip'))
                  .width(22)
                  .height(22)
                  .fillColor($r('app.color.text_secondary'))
              }
              .width(54)
              .height(54)
              .backgroundColor($r('app.color.surface_card_solid'))
              .border({ width: 0.5, color: $r('app.color.border_hairline') })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
              .accessibilityText('切换下一阶段')
              .onClick(() => {
                this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                  this.controller.skipToNextPhase();
                });
              })
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .padding({ top: 2, bottom: 96 + this.bottomSafeVp })
        }
        .width('100%')
        .constraintSize({ maxWidth: 680 })
        .padding({ left: 20, right: 20 })
      }
      .width('100%')
      .height('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
    .onAreaChange((_oldArea: Area, newArea: Area) => {
      const w = Number(newArea.width);
      if (w > 0) {
        const nextDial = Math.max(196, Math.min(244, Math.floor(w - 92)));
        if (nextDial !== this.dialSize) {
          this.dialSize = nextDial;
        }
      }
    })
  }
}
