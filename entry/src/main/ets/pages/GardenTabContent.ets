import {
  DailyStat,
  FocusRecord,
  formatMinutesReadable,
  formatTimeHM,
  GardenRange,
  getPlantSpeciesMeta,
  TagBreakdownItem,
  WeekComparisonSummary
} from '../model/PomodoroModels';
import {
  DailyGoalProgress,
  GardenSummary,
  TimelineDayGroup
} from '../model/PomodoroAnalytics';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { FocusGardenCanvas } from '../components/FocusGardenCanvas';
import { PlantThumbnailCanvas } from '../components/PlantRenderer';
import { RecordEditorSheet } from '../components/RecordEditorSheet';

@Component
struct GardenKpiCell {
  @Prop label: string = '';
  @Prop value: string = '';
  @Prop accent: ResourceColor = $r('app.color.accent_focus');

  build() {
    Column({ space: 3 }) {
      Text(this.value)
        .fontSize(20)
        .minFontSize(13)
        .maxFontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.accent)
        .fontFeature('"tnum" 1')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(this.label)
        .fontSize(11)
        .fontColor($r('app.color.text_secondary'))
        .maxLines(1)
    }
    .layoutWeight(1)
    .padding({ left: 6, right: 6, top: 10, bottom: 10 })
    .borderRadius(14)
    .backgroundColor($r('app.color.surface_pill'))
    .alignItems(HorizontalAlign.Center)
  }
}

@Component
export struct GardenTabContent {
  @StorageProp(StoreKeys.DATA_VERSION) @Watch('refreshAll') dataVersion: number = 0;
  @StorageProp(StoreKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.LEFT_SAFE_VP) leftSafeVp: number = 0;
  @StorageProp(StoreKeys.RIGHT_SAFE_VP) rightSafeVp: number = 0;

  @State selectedRange: GardenRange = GardenRange.TODAY;
  @State insightTab: number = 0; // 0: 近 7 日趋势, 1: 标签占比
  @State selectedDayIndex: number = 6;
  @State showRecordEditor: boolean = false;
  @State editingRecord: FocusRecord | null = null;
  @State gardenCanvasHeight: number = 204;

  @State gardenSummary: GardenSummary = { records: [], grownCount: 0, witheredCount: 0, totalMinutes: 0 };
  @State timelineGroups: TimelineDayGroup[] = [];
  @State weeklyStats: DailyStat[] = [];
  @State weekComparison: WeekComparisonSummary = {
    thisWeekMinutes: 0,
    lastWeekMinutes: 0,
    deltaMinutes: 0,
    deltaPercent: 0,
    hasLastWeekData: false
  };
  @State tagBreakdown: TagBreakdownItem[] = [];
  @State goalProgress: DailyGoalProgress = {
    completedMinutes: 0,
    goalMinutes: 120,
    percent: 0,
    isAchieved: false,
    remainingMinutes: 120
  };
  @State streakDays: number = 0;

  private controller: PomodoroController = PomodoroController.getInstance();

  aboutToAppear(): void {
    this.refreshAll();
  }

  private refreshAll(): void {
    this.gardenSummary = this.controller.getGardenSummary(this.selectedRange);
    this.timelineGroups = this.controller.getTimelineGroups(7);
    this.weeklyStats = this.controller.getWeeklyStats();
    this.weekComparison = this.controller.getWeekComparison();
    this.tagBreakdown = this.controller.getTagBreakdown();
    this.goalProgress = this.controller.getDailyGoalProgress();
    this.streakDays = this.controller.getCurrentStreak();
    if (this.weeklyStats.length > 0 && (this.selectedDayIndex < 0 || this.selectedDayIndex >= this.weeklyStats.length)) {
      this.selectedDayIndex = this.weeklyStats.length - 1;
    }
  }

  private switchGardenRange(range: GardenRange): void {
    if (this.selectedRange === range) {
      return;
    }
    this.selectedRange = range;
    this.gardenSummary = this.controller.getGardenSummary(range);
  }

  private getMaxBarMinutes(): number {
    let maxVal = 25;
    for (let i = 0; i < this.weeklyStats.length; i++) {
      if (this.weeklyStats[i].totalMinutes > maxVal) {
        maxVal = this.weeklyStats[i].totalMinutes;
      }
    }
    return maxVal;
  }

  private getBarHeight(minutes: number): number {
    if (minutes <= 0) {
      return 6;
    }
    return Math.max(14, Math.round((minutes / this.getMaxBarMinutes()) * 96));
  }

  private getComparisonText(): string {
    const base = `近 7 天累计 ${formatMinutesReadable(this.weekComparison.thisWeekMinutes)}`;
    if (!this.weekComparison.hasLastWeekData) {
      return base;
    }
    const sign = this.weekComparison.deltaPercent >= 0 ? '+' : '';
    return `${base} · 较前 7 天 ${sign}${this.weekComparison.deltaPercent}%`;
  }

  private getRangeTitle(): string {
    if (this.selectedRange === GardenRange.WEEK) {
      return '本周植物园';
    }
    if (this.selectedRange === GardenRange.MONTH) {
      return '本月植物园';
    }
    return '今日植物园';
  }

  @Builder
  recordEditorBuilder() {
    RecordEditorSheet({
      record: this.editingRecord,
      onClose: () => {
        this.showRecordEditor = false;
      }
    })
  }

  @Builder
  rangePill(range: GardenRange, label: string) {
    Button(label)
      .fontColor(this.selectedRange === range ? '#FFFFFF' : $r('app.color.text_secondary'))
      .backgroundColor(this.selectedRange === range ? $r('app.color.accent_focus_fill') : Color.Transparent)
      .animation({ duration: 180, curve: Curve.FastOutSlowIn })
      .height(32)
      .fontSize(12)
      .fontWeight(this.selectedRange === range ? FontWeight.Medium : FontWeight.Regular)
      .borderRadius(16)
      .padding({ left: 10, right: 10 })
      .responseRegion({ x: 0, y: -4, width: '100%', height: 40 })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
      .onClick(() => {
        this.switchGardenRange(range);
      })
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        // Header + Range Switcher
        Row({ space: 8 }) {
          Column({ space: 2 }) {
            Text('专注花园')
              .fontSize(26)
              .minFontSize(16)
              .maxFontSize(26)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
            Text('每一段全神贯注，都会在这里生根发芽')
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Row({ space: 2 }) {
            this.rangePill(GardenRange.TODAY, '今日')
            this.rangePill(GardenRange.WEEK, '本周')
            this.rangePill(GardenRange.MONTH, '本月')
          }
          .padding(3)
          .borderRadius(19)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })
          .flexShrink(0)
        }
        .width('100%')
        .padding({ top: this.topSafeVp + 10 })

        // 1. Visual Botanical Garden Hero Card
        Column({ space: 14 }) {
          Row({ space: 8 }) {
            Text(this.getRangeTitle())
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .flexShrink(0)
            Blank()
            Text(this.gardenSummary.witheredCount > 0
              ? `育成 ${this.gardenSummary.grownCount} 株 · 枯萎 ${this.gardenSummary.witheredCount} 株`
              : `育成 ${this.gardenSummary.grownCount} 株植物`)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .flexShrink(1)
          }
          .width('100%')

          FocusGardenCanvas({
            records: this.gardenSummary.records,
            isDark: this.isDark,
            canvasHeight: this.gardenCanvasHeight
          })

          // 3 Clean Core KPI Cells
          Row({ space: 10 }) {
            GardenKpiCell({
              label: '专注时长',
              value: formatMinutesReadable(this.gardenSummary.totalMinutes),
              accent: $r('app.color.accent_focus')
            })
            GardenKpiCell({
              label: '育成植物',
              value: `${this.gardenSummary.grownCount} 株`,
              accent: $r('app.color.accent_break')
            })
            GardenKpiCell({
              label: '连续打卡',
              value: `${this.streakDays} 天`,
              accent: $r('app.color.accent_warn')
            })
          }
          .width('100%')

          // Clean Daily Goal Strip
          Column({ space: 6 }) {
            Row({ space: 8 }) {
              Text(this.goalProgress.isAchieved
                ? `今日目标已达成 · ${this.goalProgress.completedMinutes}/${this.goalProgress.goalMinutes} 分钟`
                : `今日目标 ${this.goalProgress.completedMinutes}/${this.goalProgress.goalMinutes} 分钟`)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.goalProgress.isAchieved ? $r('app.color.accent_focus') : $r('app.color.text_secondary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
              Text(`${this.goalProgress.percent}%`)
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.accent_focus'))
                .fontFeature('"tnum" 1')
                .maxLines(1)
                .flexShrink(0)
            }
            .width('100%')

            Progress({
              value: this.goalProgress.percent,
              total: 100,
              type: ProgressType.Linear
            })
              .width('100%')
              .height(6)
              .color($r('app.color.accent_focus'))
              .backgroundColor($r('app.color.ring_track'))
              .style({ strokeWidth: 6 })
          }
          .width('100%')
        }
        .width('100%')
        .padding(16)
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // 2. Focus Timeline (Daily Chronological Flow)
        Column({ space: 12 }) {
          Row() {
            Text('时光轴')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Blank()
            Text('点击条目可编辑或删除')
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
          }
          .width('100%')

          if (this.timelineGroups.length === 0) {
            Column({ space: 6 }) {
              Text('你的花园还在等待第一颗种子')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
              Text('回到专注页拖动圆环，完成一轮专注即可点亮时光轴')
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
            }
            .width('100%')
            .padding({ top: 24, bottom: 24 })
            .alignItems(HorizontalAlign.Center)
          } else {
            ForEach(this.timelineGroups, (group: TimelineDayGroup) => {
              Column({ space: 8 }) {
                Row() {
                  Text(group.label)
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                  Blank()
                  Text(`${group.grownCount} 株 · ${formatMinutesReadable(group.totalMinutes)}`)
                    .fontSize(11)
                    .fontColor($r('app.color.text_tertiary'))
                    .fontFeature('"tnum" 1')
                }
                .width('100%')
                .padding({ top: 4 })

                ForEach(group.items, (rec: FocusRecord) => {
                  Row({ space: 8 }) {
                    // Time span column
                    Column({ space: 2 }) {
                      Text(formatTimeHM(rec.startedAt))
                        .fontSize(12)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_primary'))
                        .fontFeature('"tnum" 1')
                        .maxLines(1)
                      Text(formatTimeHM(rec.completedAt))
                        .fontSize(11)
                        .fontColor($r('app.color.text_tertiary'))
                        .fontFeature('"tnum" 1')
                        .maxLines(1)
                    }
                    .width(40)
                    .alignItems(HorizontalAlign.End)

                    // Vertical timeline accent rail
                    Column()
                      .width(3)
                      .height(38)
                      .borderRadius(2)
                      .backgroundColor(rec.withered ? $r('app.color.text_tertiary') : rec.tagColor)

                    // Plant mini illustration
                    PlantThumbnailCanvas({
                      plantId: rec.plantId,
                      stage: 3,
                      withered: rec.withered,
                      isDark: this.isDark,
                      canvasSize: 36
                    })

                    // Tag, Plant name & optional journal note
                    Column({ space: 3 }) {
                      Row({ space: 5 }) {
                        Text(rec.tagLabel)
                          .fontSize(14)
                          .fontWeight(FontWeight.Medium)
                          .fontColor($r('app.color.text_primary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .flexShrink(1)
                        Text(rec.withered ? '已枯萎' : getPlantSpeciesMeta(rec.plantId).name)
                          .fontSize(11)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(rec.withered ? $r('app.color.danger') : $r('app.color.accent_focus'))
                          .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                          .borderRadius(7)
                          .backgroundColor(rec.withered ? $r('app.color.danger_soft') : $r('app.color.accent_focus_soft'))
                          .maxLines(1)
                          .flexShrink(0)
                      }
                      .width('100%')

                      if (rec.note.length > 0) {
                        Text(rec.note)
                          .fontSize(12)
                          .fontColor($r('app.color.text_secondary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .width('100%')
                      }
                    }
                    .alignItems(HorizontalAlign.Start)
                    .layoutWeight(1)

                    Text(`${rec.durationMinutes}m`)
                      .fontSize(13)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(rec.withered ? $r('app.color.text_tertiary') : $r('app.color.text_primary'))
                      .fontFeature('"tnum" 1')
                      .maxLines(1)
                  }
                  .width('100%')
                  .constraintSize({ minHeight: 54 })
                  .padding({ left: 8, right: 12, top: 8, bottom: 8 })
                  .borderRadius(16)
                  .backgroundColor($r('app.color.surface_pill'))
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
                  .onClick(() => {
                    this.editingRecord = rec;
                    this.showRecordEditor = true;
                  })
                }, (rec: FocusRecord) => `${rec.id}_${rec.durationMinutes}_${rec.tagId}_${rec.tagLabel}_${rec.note}_${rec.withered}`)
              }
              .width('100%')
            }, (group: TimelineDayGroup) => `${group.dateKey}_${group.items.length}_${group.totalMinutes}`)
          }
        }
        .width('100%')
        .padding(16)
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })
        .bindSheet($$this.showRecordEditor, this.recordEditorBuilder(), {
          detents: [SheetSize.MEDIUM, SheetSize.LARGE],
          dragBar: true,
          scrollSizeMode: ScrollSizeMode.CONTINUOUS,
          backgroundColor: $r('app.color.page_bg'),
          blurStyle: BlurStyle.NONE,
          preferType: SheetType.CENTER,
          onDisappear: () => {
            this.editingRecord = null;
          }
        })

        // 3. Restrained Dual-View Insight Card (7-Day Trend / Tag Breakdown)
        Column({ space: 14 }) {
          Row() {
            Text(this.insightTab === 0 ? '近 7 日节奏' : '标签分布')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Blank()
            Row({ space: 2 }) {
              Button('趋势')
                .fontColor(this.insightTab === 0 ? '#FFFFFF' : $r('app.color.text_secondary'))
                .backgroundColor(this.insightTab === 0 ? $r('app.color.accent_focus_fill') : Color.Transparent)
                .animation({ duration: 160, curve: Curve.FastOutSlowIn })
                .height(30)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .borderRadius(15)
                .padding({ left: 11, right: 11 })
                .responseRegion({ x: 0, y: -5, width: '100%', height: 40 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                .onClick(() => {
                  this.insightTab = 0;
                })

              Button('标签')
                .fontColor(this.insightTab === 1 ? '#FFFFFF' : $r('app.color.text_secondary'))
                .backgroundColor(this.insightTab === 1 ? $r('app.color.accent_focus_fill') : Color.Transparent)
                .animation({ duration: 160, curve: Curve.FastOutSlowIn })
                .height(30)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .borderRadius(15)
                .padding({ left: 11, right: 11 })
                .responseRegion({ x: 0, y: -5, width: '100%', height: 40 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                .onClick(() => {
                  this.insightTab = 1;
                })
            }
            .padding(2)
            .borderRadius(17)
            .backgroundColor($r('app.color.surface_pill'))
          }
          .width('100%')

          if (this.insightTab === 0) {
            Text(this.getComparisonText())
              .fontSize(12)
              .fontColor($r('app.color.accent_focus'))
              .width('100%')

            Row({ space: 2 }) {
              ForEach(this.weeklyStats, (item: DailyStat, index: number) => {
                Column({ space: 6 }) {
                  Text(item.totalMinutes > 0 ? `${item.totalMinutes}` : '')
                    .fontSize(10)
                    .fontWeight(this.selectedDayIndex === index ? FontWeight.Bold : FontWeight.Regular)
                    .fontColor(this.selectedDayIndex === index ? $r('app.color.accent_focus') : $r('app.color.text_tertiary'))
                    .fontFeature('"tnum" 1')
                    .maxLines(1)
                    .height(14)

                  Column() {
                    Blank()
                    Column()
                      .height(this.getBarHeight(item.totalMinutes))
                      .backgroundColor(this.selectedDayIndex === index
                        ? $r('app.color.accent_focus')
                        : (item.totalMinutes > 0 ? $r('app.color.accent_focus_soft') : $r('app.color.ring_track')))
                      .animation({ duration: 200, curve: Curve.FastOutSlowIn })
                      .width(20)
                      .borderRadius({ topLeft: 8, topRight: 8, bottomLeft: 4, bottomRight: 4 })
                  }
                  .height(100)
                  .justifyContent(FlexAlign.End)

                  Text(item.weekdayLabel)
                    .fontSize(11)
                    .fontWeight(this.selectedDayIndex === index || item.isToday ? FontWeight.Bold : FontWeight.Regular)
                    .fontColor(this.selectedDayIndex === index ? $r('app.color.accent_focus') : $r('app.color.text_secondary'))
                    .maxLines(1)
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Center)
                .accessibilityGroup(true)
                .accessibilityText(`${item.shortDate} 专注 ${item.totalMinutes} 分钟`)
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                .onClick(() => {
                  this.selectedDayIndex = index;
                })
              }, (item: DailyStat) => `${item.dateKey}_${item.totalMinutes}`)
            }
            .width('100%')
          } else {
            if (this.tagBreakdown.length === 0) {
              Text('完成专注后将展示各标签的时间占比')
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
                .padding({ top: 14, bottom: 14 })
            } else {
              Column({ space: 12 }) {
                ForEach(this.tagBreakdown, (item: TagBreakdownItem) => {
                  Column({ space: 5 }) {
                    Row({ space: 8 }) {
                      Row({ space: 6 }) {
                        Column()
                          .width(8)
                          .height(8)
                          .borderRadius(4)
                          .backgroundColor(item.color)
                          .flexShrink(0)
                        Text(item.label)
                          .fontSize(13)
                          .fontWeight(FontWeight.Medium)
                          .fontColor($r('app.color.text_primary'))
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .flexShrink(1)
                      }
                      .layoutWeight(1)

                      Text(`${formatMinutesReadable(item.minutes)} · ${item.percent}%`)
                        .fontSize(12)
                        .fontColor($r('app.color.text_secondary'))
                        .fontFeature('"tnum" 1')
                        .maxLines(1)
                        .flexShrink(0)
                    }
                    .width('100%')

                    Progress({
                      value: item.percent,
                      total: 100,
                      type: ProgressType.Linear
                    })
                      .width('100%')
                      .height(6)
                      .color(item.color)
                      .backgroundColor($r('app.color.ring_track'))
                      .style({ strokeWidth: 6 })
                  }
                  .width('100%')
                }, (item: TagBreakdownItem) => `${item.tagId}_${item.minutes}_${item.percent}`)
              }
              .width('100%')
            }
          }
        }
        .width('100%')
        .padding(16)
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })
      }
      .width('100%')
      .constraintSize({ maxWidth: 680 })
      .padding({
        left: Math.max(18, this.leftSafeVp + 10),
        right: Math.max(18, this.rightSafeVp + 10),
        bottom: 112 + this.bottomSafeVp
      })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .backgroundColor($r('app.color.page_bg'))
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    .onAreaChange((_oldVal: Area, newVal: Area) => {
      const h = Number(newVal.height);
      if (!isNaN(h) && h > 0) {
        const nextH = Math.max(176, Math.min(240, Math.round(h * 0.25)));
        if (Math.abs(nextH - this.gardenCanvasHeight) >= 6) {
          this.gardenCanvasHeight = nextH;
        }
      }
    })
  }
}
