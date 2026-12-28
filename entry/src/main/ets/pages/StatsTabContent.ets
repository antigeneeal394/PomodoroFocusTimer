import {
  CategoryMeta,
  CategoryStat,
  DailyStat,
  FocusBadgeItem,
  FocusMoodTag,
  FocusRecord,
  formatMinutesReadable,
  formatTimeHM,
  getMoodMeta,
  HeatmapCell,
  QualitySummary,
  TimeOfDaySummary,
  TimeSlotStat,
  WeekComparisonSummary
} from '../model/PomodoroModels';
import { DailyGoalProgress } from '../model/PomodoroAnalytics';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { WeeklyBarChart } from '../components/WeeklyBarChart';
import { FocusHeatmapCard } from '../components/FocusHeatmapCard';
import { ManualRecordSheet } from '../components/ManualRecordSheet';
import { RecordEditorSheet } from '../components/RecordEditorSheet';

@Component
struct StatMetricCard {
  @Prop label: string = '';
  @Prop value: string = '';
  @Prop subtitle: string = '';
  @Prop accent: ResourceColor = $r('app.color.accent_focus');

  build() {
    Column({ space: 6 }) {
      Text(this.label)
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
      Text(this.value)
        .fontSize(22)
        .minFontSize(14)
        .maxFontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.accent)
        .fontFeature('"tnum" 1')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(this.subtitle)
        .fontSize(11)
        .fontColor($r('app.color.text_tertiary'))
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(16)
    .borderRadius(20)
    .backgroundColor($r('app.color.surface_card_solid'))
    .border({ width: 0.5, color: $r('app.color.border_hairline') })
  }
}

@Component
export struct StatsTabContent {
  @StorageProp(StoreKeys.DATA_VERSION) @Watch('refreshStats') dataVersion: number = 0;
  @StorageProp(StoreKeys.DAILY_GOAL_MIN) @Watch('refreshStats') dailyGoalMinutes: number = 120;
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;

  @State goalProgress: DailyGoalProgress = {
    completedMinutes: 0,
    goalMinutes: 120,
    percent: 0,
    isAchieved: false,
    remainingMinutes: 120
  };
  @State todayMinutesText: string = '0 分钟';
  @State todayPomodoros: number = 0;
  @State streakDays: number = 0;
  @State totalPomodoros: number = 0;
  @State totalMinutesText: string = '0 分钟';
  @State weeklyStats: DailyStat[] = [];
  @State monthlyStats: DailyStat[] = [];
  @State weekComparison: WeekComparisonSummary = {
    thisWeekMinutes: 0,
    lastWeekMinutes: 0,
    deltaMinutes: 0,
    deltaPercent: 0,
    hasLastWeekData: false
  };
  @State heatmapCells: HeatmapCell[] = [];
  @State qualitySummary: QualitySummary = {
    flowCount: 0,
    steadyCount: 0,
    distractedCount: 0,
    taggedTotal: 0,
    totalInterruptions: 0,
    flowRatePercent: 0
  };
  @State categoryStats: CategoryStat[] = [];
  @State recentRecords: FocusRecord[] = [];
  @State totalRecordCount: number = 0;
  @State showAllRecords: boolean = false;
  @State timeOfDaySummary: TimeOfDaySummary = {
    slots: [],
    peakSlotLabel: '待探索',
    peakRangeText: '完成专注后生成',
    peakPercent: 0,
    totalMinutes: 0
  };
  @State focusBadges: FocusBadgeItem[] = [];
  @State showManualRecordSheet: boolean = false;
  @State editingRecord: FocusRecord | null = null;
  @State showRecordEditor: boolean = false;

  private controller: PomodoroController = PomodoroController.getInstance();

  aboutToAppear(): void {
    this.refreshStats();
  }

  private refreshStats(): void {
    this.goalProgress = this.controller.getDailyGoalProgress();
    this.todayMinutesText = formatMinutesReadable(this.controller.getTodayMinutes());
    this.todayPomodoros = this.controller.getTodayPomodoros();
    this.streakDays = this.controller.getCurrentStreakDays();
    this.totalPomodoros = this.controller.getTotalPomodoros();
    this.totalMinutesText = formatMinutesReadable(this.controller.getTotalMinutes());
    this.weeklyStats = this.controller.getWeeklyStats();
    this.monthlyStats = this.controller.getRangeStats(30);
    this.weekComparison = this.controller.getWeekOverWeekSummary();
    this.heatmapCells = this.controller.getHeatmapCells(12);
    this.qualitySummary = this.controller.getQualitySummary();
    this.categoryStats = this.controller.getCategoryStats();
    const allRecords = this.controller.getRecords();
    this.totalRecordCount = allRecords.length;
    this.recentRecords = allRecords.slice(0, this.showAllRecords ? 60 : 15);
    this.timeOfDaySummary = this.controller.getTimeOfDaySummary();
    this.focusBadges = this.controller.getFocusBadges();
  }

  private getUnlockedBadgeCount(): number {
    let count = 0;
    for (let i = 0; i < this.focusBadges.length; i++) {
      if (this.focusBadges[i].unlocked) {
        count += 1;
      }
    }
    return count;
  }

  @Builder
  manualRecordSheetBuilder() {
    ManualRecordSheet({
      onClose: () => {
        this.showManualRecordSheet = false;
      }
    })
  }

  @Builder
  recordEditorSheetBuilder() {
    RecordEditorSheet({
      record: this.editingRecord,
      onClose: () => {
        this.showRecordEditor = false;
        this.editingRecord = null;
      }
    })
  }

  private getCategoryMetaFor(catId: string): CategoryMeta {
    return this.controller.getCategoryById(catId);
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        // Header with offline manual record button (inspired by TickTick / Pomodoro To-Do)
        Row({ space: 10 }) {
          Column({ space: 3 }) {
            Text('专注统计')
              .fontSize(26)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Text('每一段沉浸时光都在为你积蓄力量')
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Button('+ 补录专注')
            .height(40)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.accent_focus'))
            .backgroundColor($r('app.color.accent_focus_soft'))
            .borderRadius(20)
            .padding({ left: 14, right: 14 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .onClick(() => {
              this.showManualRecordSheet = true;
            })
            .bindSheet($$this.showManualRecordSheet, this.manualRecordSheetBuilder(), {
              detents: [SheetSize.LARGE, SheetSize.MEDIUM],
              backgroundColor: $r('app.color.page_bg'),
              blurStyle: BlurStyle.Thick,
              scrollSizeMode: ScrollSizeMode.CONTINUOUS,
              showClose: false
            })
        }
        .width('100%')
        .padding({ top: this.topSafeVp + 8 })

        // Daily Focus Goal Ring Hero Card
        Row({ space: 16 }) {
          Stack({ alignContent: Alignment.Center }) {
            Progress({
              value: this.goalProgress.percent,
              total: 100,
              type: ProgressType.Ring
            })
              .width(72)
              .height(72)
              .style({ strokeWidth: 7 })
              .color(this.goalProgress.isAchieved ? $r('app.color.accent_break') : $r('app.color.accent_focus'))
              .backgroundColor($r('app.color.ring_track'))

            Text(`${this.goalProgress.percent}%`)
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.goalProgress.isAchieved ? $r('app.color.accent_break') : $r('app.color.text_primary'))
              .fontFeature('"tnum" 1')
          }

          Column({ space: 4 }) {
            Row({ space: 8 }) {
              Text('每日专注目标')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
              if (this.goalProgress.isAchieved) {
                Text('已达标')
                  .fontSize(10)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.accent_break'))
                  .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                  .borderRadius(8)
                  .backgroundColor($r('app.color.accent_break_soft'))
              }
            }

            Text(`${this.goalProgress.completedMinutes} / ${this.dailyGoalMinutes} 分钟`)
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .fontFeature('"tnum" 1')

            Text(this.goalProgress.isAchieved
              ? '今日目标已达成，保持节奏进入深度心流！'
              : `距今日目标还差 ${this.goalProgress.remainingMinutes} 分钟`)
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
        }
        .width('100%')
        .padding(18)
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // 2x2 Summary Metrics (reactive @Component cards so Tabs retention always updates live)
        Column({ space: 12 }) {
          Row({ space: 12 }) {
            Column() {
              StatMetricCard({
                label: '今日专注时长',
                value: this.todayMinutesText,
                subtitle: '持续投入心流',
                accent: $r('app.color.accent_focus')
              })
            }
            .layoutWeight(1)

            Column() {
              StatMetricCard({
                label: '今日番茄数',
                value: `${this.todayPomodoros} 个`,
                subtitle: '已完成专注轮次',
                accent: $r('app.color.accent_break')
              })
            }
            .layoutWeight(1)
          }
          .width('100%')

          Row({ space: 12 }) {
            Column() {
              StatMetricCard({
                label: '连续专注天数',
                value: `${this.streakDays} 天`,
                subtitle: '保持每日专注节奏',
                accent: $r('app.color.accent_warn')
              })
            }
            .layoutWeight(1)

            Column() {
              StatMetricCard({
                label: '累计番茄数',
                value: `${this.totalPomodoros} 个`,
                subtitle: `共 ${this.totalMinutesText}`,
                accent: $r('app.color.accent_countup')
              })
            }
            .layoutWeight(1)
          }
          .width('100%')
        }
        .width('100%')

        // 7-day / 30-day Interactive Trend Chart
        WeeklyBarChart({
          stats: this.weeklyStats,
          monthStats: this.monthlyStats,
          weekComparison: this.weekComparison
        })

        // 12-Week Focus Calendar Heatmap
        FocusHeatmapCard({ cells: this.heatmapCells })

        // Peak Focus Time-of-Day Distribution Card (inspired by Session)
        Column({ space: 12 }) {
          Row() {
            Text('黄金专注时段')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Blank()
            Text(this.timeOfDaySummary.totalMinutes > 0
              ? `高效窗口：${this.timeOfDaySummary.peakSlotLabel} (${this.timeOfDaySummary.peakPercent}%)`
              : '完成专注后生成')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_countup'))
          }
          .width('100%')

          Row({ space: 8 }) {
            ForEach(this.timeOfDaySummary.slots, (slot: TimeSlotStat) => {
              Column({ space: 5 }) {
                Text(`${Math.round(slot.ratio * 100)}%`)
                  .fontSize(11)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(slot.minutes > 0 && slot.label === this.timeOfDaySummary.peakSlotLabel
                    ? $r('app.color.accent_countup')
                    : $r('app.color.text_secondary'))
                  .fontFeature('"tnum" 1')

                Progress({
                  value: Math.round(slot.ratio * 100),
                  total: 100,
                  type: ProgressType.Linear
                })
                  .width('100%')
                  .height(6)
                  .color(slot.minutes > 0 && slot.label === this.timeOfDaySummary.peakSlotLabel
                    ? $r('app.color.accent_countup')
                    : $r('app.color.accent_focus'))
                  .backgroundColor($r('app.color.ring_track'))

                Text(slot.label)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))

                Text(slot.minutes > 0 ? `${slot.minutes}m` : slot.rangeText)
                  .fontSize(10)
                  .minFontSize(8)
                  .maxFontSize(10)
                  .fontColor($r('app.color.text_tertiary'))
                  .fontFeature('"tnum" 1')
                  .maxLines(1)
              }
              .layoutWeight(1)
              .padding({ left: 8, right: 8, top: 10, bottom: 10 })
              .borderRadius(16)
              .backgroundColor(slot.minutes > 0 && slot.label === this.timeOfDaySummary.peakSlotLabel
                ? $r('app.color.accent_countup_soft')
                : $r('app.color.surface_pill'))
              .alignItems(HorizontalAlign.Center)
            }, (slot: TimeSlotStat) => `${slot.slotId}_${slot.minutes}_${this.timeOfDaySummary.totalMinutes}`)
          }
          .width('100%')
        }
        .width('100%')
        .padding(18)
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // Focus Achievement Milestone Badges Wall (inspired by Forest & Pomodoro To-Do)
        Column({ space: 12 }) {
          Row() {
            Text('专注成就勋章')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Blank()
            Text(`已解锁 ${this.getUnlockedBadgeCount()} / ${this.focusBadges.length}`)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_warn'))
              .fontFeature('"tnum" 1')
          }
          .width('100%')

          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
            ForEach(this.focusBadges, (badge: FocusBadgeItem) => {
              Column({ space: 6 }) {
                Row({ space: 6 }) {
                  Column()
                    .width(8)
                    .height(8)
                    .borderRadius(4)
                    .backgroundColor(badge.unlocked ? $r('app.color.accent_break') : $r('app.color.ring_track'))
                  Text(badge.title)
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(badge.unlocked ? $r('app.color.text_primary') : $r('app.color.text_secondary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)
                  Text(badge.unlocked ? '已达成' : badge.progressText)
                    .fontSize(10)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(badge.unlocked ? $r('app.color.accent_break') : $r('app.color.text_tertiary'))
                    .fontFeature('"tnum" 1')
                }
                .width('100%')

                Text(badge.subtitle)
                  .fontSize(11)
                  .fontColor($r('app.color.text_secondary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')

                Progress({ value: badge.progressPercent, total: 100, type: ProgressType.Linear })
                  .width('100%')
                  .height(4)
                  .color(badge.unlocked ? $r('app.color.accent_break') : $r('app.color.accent_focus'))
                  .backgroundColor($r('app.color.ring_track'))
              }
              .width('48.5%')
              .padding(12)
              .margin({ bottom: 10 })
              .borderRadius(16)
              .backgroundColor(badge.unlocked ? $r('app.color.accent_break_soft') : $r('app.color.surface_pill'))
              .border({
                width: badge.unlocked ? 0.8 : 0.0,
                color: $r('app.color.accent_break')
              })
            }, (badge: FocusBadgeItem) => `${badge.id}_${badge.unlocked}_${badge.progressPercent}`)
          }
          .width('100%')
        }
        .width('100%')
        .padding({ left: 18, right: 18, top: 18, bottom: 8 })
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // Focus Quality & Interruption Insights Card
        Column({ space: 12 }) {
          Row() {
            Text('专注质量分析')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Blank()
            Text(this.qualitySummary.taggedTotal > 0
              ? `高效专注率 ${this.qualitySummary.flowRatePercent}%`
              : '完成复盘后生成')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_break'))
          }
          .width('100%')

          Row({ space: 10 }) {
            Column({ space: 4 }) {
              Text(`${this.qualitySummary.flowCount}`)
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.accent_break'))
                .fontFeature('"tnum" 1')
              Text('心流满满')
                .fontSize(11)
                .fontColor($r('app.color.text_secondary'))
            }
            .layoutWeight(1)
            .padding({ top: 12, bottom: 12 })
            .borderRadius(16)
            .backgroundColor($r('app.color.accent_break_soft'))

            Column({ space: 4 }) {
              Text(`${this.qualitySummary.steadyCount}`)
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.accent_countup'))
                .fontFeature('"tnum" 1')
              Text('平稳专注')
                .fontSize(11)
                .fontColor($r('app.color.text_secondary'))
            }
            .layoutWeight(1)
            .padding({ top: 12, bottom: 12 })
            .borderRadius(16)
            .backgroundColor($r('app.color.accent_countup_soft'))

            Column({ space: 4 }) {
              Text(`${this.qualitySummary.distractedCount}`)
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.accent_warn'))
                .fontFeature('"tnum" 1')
              Text('略有分心')
                .fontSize(11)
                .fontColor($r('app.color.text_secondary'))
            }
            .layoutWeight(1)
            .padding({ top: 12, bottom: 12 })
            .borderRadius(16)
            .backgroundColor($r('app.color.accent_warn_soft'))
          }
          .width('100%')

          Row() {
            Text(`累计记录切出中断：${this.qualitySummary.totalInterruptions} 次`)
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
            Blank()
            Text(`已复盘 ${this.qualitySummary.taggedTotal} 轮`)
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }
          .width('100%')
        }
        .width('100%')
        .padding(18)
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // Category Breakdown Card
        if (this.categoryStats.length > 0) {
          Column({ space: 12 }) {
            Text('专注领域分布')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .width('100%')

            ForEach(this.categoryStats, (cat: CategoryStat) => {
              Column({ space: 6 }) {
                Row() {
                  Row({ space: 8 }) {
                    Column()
                      .width(8)
                      .height(8)
                      .borderRadius(4)
                      .backgroundColor(cat.color)
                    Text(cat.label)
                      .fontSize(14)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary'))
                  }
                  Blank()
                  Text(`${cat.totalMinutes} 分钟 · ${Math.round(cat.ratio * 100)}%`)
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .fontFeature('"tnum" 1')
                }
                .width('100%')

                Progress({ value: Math.round(cat.ratio * 100), total: 100, type: ProgressType.Linear })
                  .width('100%')
                  .height(6)
                  .color(cat.color)
                  .backgroundColor($r('app.color.ring_track'))
              }
            }, (cat: CategoryStat) => `${cat.category}_${cat.label}_${cat.color}_${cat.totalMinutes}_${Math.round(cat.ratio * 100)}`)
          }
          .width('100%')
          .padding(18)
          .borderRadius(24)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })
        }

        // Recent History Timeline
        Column({ space: 12 }) {
          Row() {
            Text('最近专注记录')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Blank()
            Text(this.totalRecordCount > 0 ? `共 ${this.totalRecordCount} 条 · 点击可编辑` : '最近 0 条')
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }
          .width('100%')

          if (this.recentRecords.length === 0) {
            Column({ space: 8 }) {
              Text('暂无专注记录')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
              Text('完成第一个番茄钟后，系统会自动记录并生成你的专属趋势图表')
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
                .textAlign(TextAlign.Center)
            }
            .width('100%')
            .padding({ top: 20, bottom: 20 })
            .alignItems(HorizontalAlign.Center)
          } else {
            ForEach(this.recentRecords, (rec: FocusRecord) => {
              Column() {
                Row({ space: 10 }) {
                  Column()
                    .width(9)
                    .height(9)
                    .borderRadius(5)
                    .backgroundColor(this.getCategoryMetaFor(rec.category).color)

                  Column({ space: 3 }) {
                    Row({ space: 6 }) {
                      Text(rec.taskTitle)
                        .fontSize(14)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.text_primary'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .layoutWeight(1)

                      if (rec.moodTag && rec.moodTag !== FocusMoodTag.NONE && getMoodMeta(rec.moodTag)) {
                        Text(getMoodMeta(rec.moodTag)!.label)
                          .fontSize(10)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(getMoodMeta(rec.moodTag)!.color)
                          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                          .borderRadius(8)
                          .backgroundColor(getMoodMeta(rec.moodTag)!.softBg)
                      }
                    }
                    .width('100%')

                    Text(`${rec.dateKey} · ${formatTimeHM(rec.completedAt)} · ${this.getCategoryMetaFor(rec.category).label}${rec.interruptions && rec.interruptions > 0 ? ` · 中断 ${rec.interruptions} 次` : ''}`)
                      .fontSize(11)
                      .fontColor($r('app.color.text_tertiary'))

                    if (rec.reflectionNote && rec.reflectionNote.length > 0) {
                      Text(rec.reflectionNote)
                        .fontSize(12)
                        .fontColor($r('app.color.text_secondary'))
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Text(`+${rec.durationMinutes}m`)
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.getCategoryMetaFor(rec.category).color)
                    .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                    .borderRadius(12)
                    .backgroundColor(this.getCategoryMetaFor(rec.category).softBg)
                    .fontFeature('"tnum" 1')

                  Image($r('app.media.ic_chevron_right'))
                    .width(14)
                    .height(14)
                    .fillColor($r('app.color.text_tertiary'))
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)
                .padding({ top: 10, bottom: 10 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
                .accessibilityGroup(true)
                .accessibilityText(`编辑专注记录 ${rec.taskTitle}，${rec.durationMinutes} 分钟`)
                .onClick(() => {
                  this.editingRecord = rec;
                  this.showRecordEditor = true;
                })

                if (this.recentRecords.length > 0 && rec.id !== this.recentRecords[this.recentRecords.length - 1].id) {
                  Divider()
                    .color($r('app.color.divider_subtle'))
                    .strokeWidth(0.5)
                }
              }
            }, (rec: FocusRecord) => `${rec.id}_${rec.taskTitle}_${rec.durationMinutes}_${rec.category}_${rec.moodTag || ''}_${rec.reflectionNote || ''}`)

            if (this.totalRecordCount > 15) {
              Button(this.showAllRecords
                ? '收起至最近 15 条'
                : `展开更多记录（显示最近 ${Math.min(60, this.totalRecordCount)} 条）`)
                .width('100%')
                .height(40)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.accent_focus'))
                .backgroundColor($r('app.color.accent_focus_soft'))
                .borderRadius(14)
                .margin({ top: 4 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
                .onClick(() => {
                  this.getUIContext().animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => {
                    this.showAllRecords = !this.showAllRecords;
                    this.refreshStats();
                  });
                })
            }
          }
        }
        .width('100%')
        .padding(18)
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })
        .margin({ bottom: 96 + this.bottomSafeVp })
        .bindSheet($$this.showRecordEditor, this.recordEditorSheetBuilder(), {
          detents: [SheetSize.LARGE, SheetSize.MEDIUM],
          backgroundColor: $r('app.color.page_bg'),
          blurStyle: BlurStyle.Thick,
          scrollSizeMode: ScrollSizeMode.CONTINUOUS,
          showClose: false,
          onDisappear: () => {
            this.editingRecord = null;
          }
        })
      }
      .width('100%')
      .constraintSize({ maxWidth: 680 })
      .padding({ left: 20, right: 20 })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .backgroundColor($r('app.color.page_bg'))
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }
}
