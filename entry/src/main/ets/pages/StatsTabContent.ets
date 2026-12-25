import {
  CategoryMeta,
  CategoryStat,
  DailyStat,
  FocusMoodTag,
  FocusRecord,
  formatMinutesReadable,
  formatTimeHM,
  getMoodMeta,
  HeatmapCell,
  QualitySummary
} from '../model/PomodoroModels';
import { DailyGoalProgress } from '../model/PomodoroAnalytics';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { WeeklyBarChart } from '../components/WeeklyBarChart';
import { FocusHeatmapCard } from '../components/FocusHeatmapCard';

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
    this.heatmapCells = this.controller.getHeatmapCells(12);
    this.qualitySummary = this.controller.getQualitySummary();
    this.categoryStats = this.controller.getCategoryStats();
    this.recentRecords = this.controller.getRecords().slice(0, 15);
  }

  private getCategoryMetaFor(catId: string): CategoryMeta {
    return this.controller.getCategoryById(catId);
  }

  @Builder
  metricCard(label: string, value: string, subtitle: string, accent: ResourceColor) {
    Column({ space: 6 }) {
      Text(label)
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))
      Text(value)
        .fontSize(22)
        .minFontSize(14)
        .maxFontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor(accent)
        .fontFeature('"tnum" 1')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(subtitle)
        .fontSize(11)
        .fontColor($r('app.color.text_tertiary'))
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(16)
    .borderRadius(20)
    .backgroundColor($r('app.color.surface_card'))
    .backgroundBlurStyle(BlurStyle.Thin)
    .border({ width: 0.5, color: $r('app.color.border_hairline') })
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        // Header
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
        .backgroundColor($r('app.color.surface_card'))
        .backgroundBlurStyle(BlurStyle.Thin)
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // 2x2 Summary Metrics
        Column({ space: 12 }) {
          Row({ space: 12 }) {
            Column() {
              this.metricCard('今日专注时长', this.todayMinutesText, '持续投入心流', $r('app.color.accent_focus'))
            }
            .layoutWeight(1)

            Column() {
              this.metricCard('今日番茄数', `${this.todayPomodoros} 个`, '已完成专注轮次', $r('app.color.accent_break'))
            }
            .layoutWeight(1)
          }
          .width('100%')

          Row({ space: 12 }) {
            Column() {
              this.metricCard('连续专注天数', `${this.streakDays} 天`, '保持每日专注节奏', $r('app.color.accent_warn'))
            }
            .layoutWeight(1)

            Column() {
              this.metricCard('累计番茄数', `${this.totalPomodoros} 个`, `共 ${this.totalMinutesText}`, $r('app.color.accent_countup'))
            }
            .layoutWeight(1)
          }
          .width('100%')
        }
        .width('100%')

        // 7-day / 30-day Interactive Trend Chart
        WeeklyBarChart({
          stats: this.weeklyStats,
          monthStats: this.monthlyStats
        })

        // 12-Week Focus Calendar Heatmap
        FocusHeatmapCard({ cells: this.heatmapCells })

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
        .backgroundColor($r('app.color.surface_card'))
        .backgroundBlurStyle(BlurStyle.Thin)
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
          .backgroundColor($r('app.color.surface_card'))
          .backgroundBlurStyle(BlurStyle.Thin)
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
            Text(`最近 ${this.recentRecords.length} 条`)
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
                Row({ space: 12 }) {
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
                }
                .width('100%')
                .padding({ top: 10, bottom: 10 })

                if (this.recentRecords.length > 0 && rec.id !== this.recentRecords[this.recentRecords.length - 1].id) {
                  Divider()
                    .color($r('app.color.divider_subtle'))
                    .strokeWidth(0.5)
                }
              }
            }, (rec: FocusRecord) => `${rec.id}_${rec.moodTag || ''}_${rec.reflectionNote || ''}_${this.dataVersion}`)
          }
        }
        .width('100%')
        .padding(18)
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card'))
        .backgroundBlurStyle(BlurStyle.Thin)
        .border({ width: 0.5, color: $r('app.color.border_hairline') })
        .margin({ bottom: 96 + this.bottomSafeVp })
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
