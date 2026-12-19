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
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.DAILY_GOAL_MIN) dailyGoalMinutes: number = 120;
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;

  private controller: PomodoroController = PomodoroController.getInstance();

  private getDailyGoalProgress(): DailyGoalProgress {
    const _v = this.dataVersion;
    const _g = this.dailyGoalMinutes;
    return (_v >= 0 && _g > 0) ? this.controller.getDailyGoalProgress() : this.controller.getDailyGoalProgress();
  }

  private getTodayMinutesText(): string {
    const _v = this.dataVersion;
    return _v >= 0 ? formatMinutesReadable(this.controller.getTodayMinutes()) : '0 分钟';
  }

  private getTodayPomodoros(): number {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getTodayPomodoros() : 0;
  }

  private getStreakDays(): number {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getCurrentStreakDays() : 0;
  }

  private getTotalPomodoros(): number {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getTotalPomodoros() : 0;
  }

  private getTotalMinutesText(): string {
    const _v = this.dataVersion;
    return _v >= 0 ? formatMinutesReadable(this.controller.getTotalMinutes()) : '0 分钟';
  }

  private getWeeklyStats(): DailyStat[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getWeeklyStats() : [];
  }

  private getMonthlyStats(): DailyStat[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getRangeStats(30) : [];
  }

  private getHeatmapCells(): HeatmapCell[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getHeatmapCells(12) : [];
  }

  private getQualitySummary(): QualitySummary {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getQualitySummary() : this.controller.getQualitySummary();
  }

  private getCategoryStats(): CategoryStat[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getCategoryStats() : [];
  }

  private getCategoryMetaFor(catId: string): CategoryMeta {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getCategoryById(catId) : this.controller.getCategoryById(catId);
  }

  private getRecentRecords(): FocusRecord[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getRecords().slice(0, 15) : [];
  }

  @Builder
  metricCard(label: string, value: string, subtitle: string, accent: string) {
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
              value: this.getDailyGoalProgress().percent,
              total: 100,
              type: ProgressType.Ring
            })
              .width(72)
              .height(72)
              .style({ strokeWidth: 7 })
              .color(this.getDailyGoalProgress().isAchieved ? '#1A9E86' : '#E54D3C')
              .backgroundColor($r('app.color.ring_track'))

            Text(`${this.getDailyGoalProgress().percent}%`)
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.getDailyGoalProgress().isAchieved ? '#1A9E86' : $r('app.color.text_primary'))
              .fontFeature('"tnum" 1')
          }

          Column({ space: 4 }) {
            Row({ space: 8 }) {
              Text('每日专注目标')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
              if (this.getDailyGoalProgress().isAchieved) {
                Text('已达标')
                  .fontSize(10)
                  .fontWeight(FontWeight.Medium)
                  .fontColor('#1A9E86')
                  .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                  .borderRadius(8)
                  .backgroundColor('#1A1A9E86')
              }
            }

            Text(`${this.getDailyGoalProgress().completedMinutes} / ${this.getDailyGoalProgress().goalMinutes} 分钟`)
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .fontFeature('"tnum" 1')

            Text(this.getDailyGoalProgress().isAchieved
              ? '今日目标已达成，保持节奏进入深度心流！'
              : `距今日目标还差 ${this.getDailyGoalProgress().remainingMinutes} 分钟`)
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
              this.metricCard('今日专注时长', this.getTodayMinutesText(), '持续投入心流', '#E54D3C')
            }
            .layoutWeight(1)

            Column() {
              this.metricCard('今日番茄数', `${this.getTodayPomodoros()} 个`, '已完成专注轮次', '#1A9E86')
            }
            .layoutWeight(1)
          }
          .width('100%')

          Row({ space: 12 }) {
            Column() {
              this.metricCard('连续专注天数', `${this.getStreakDays()} 天`, '保持每日专注节奏', '#EA580C')
            }
            .layoutWeight(1)

            Column() {
              this.metricCard('累计番茄数', `${this.getTotalPomodoros()} 个`, `共 ${this.getTotalMinutesText()}`, '#316CE6')
            }
            .layoutWeight(1)
          }
          .width('100%')
        }
        .width('100%')

        // 7-day / 30-day Interactive Trend Chart
        WeeklyBarChart({
          stats: this.getWeeklyStats(),
          monthStats: this.getMonthlyStats()
        })

        // 12-Week Focus Calendar Heatmap
        FocusHeatmapCard({ cells: this.getHeatmapCells() })

        // Focus Quality & Interruption Insights Card
        Column({ space: 12 }) {
          Row() {
            Text('专注质量分析')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Blank()
            Text(this.getQualitySummary().taggedTotal > 0
              ? `高效专注率 ${this.getQualitySummary().flowRatePercent}%`
              : '完成复盘后生成')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor('#1A9E86')
          }
          .width('100%')

          Row({ space: 10 }) {
            Column({ space: 4 }) {
              Text(`${this.getQualitySummary().flowCount}`)
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .fontColor('#1A9E86')
                .fontFeature('"tnum" 1')
              Text('心流满满')
                .fontSize(11)
                .fontColor($r('app.color.text_secondary'))
            }
            .layoutWeight(1)
            .padding({ top: 12, bottom: 12 })
            .borderRadius(16)
            .backgroundColor('#141A9E86')

            Column({ space: 4 }) {
              Text(`${this.getQualitySummary().steadyCount}`)
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .fontColor('#316CE6')
                .fontFeature('"tnum" 1')
              Text('平稳专注')
                .fontSize(11)
                .fontColor($r('app.color.text_secondary'))
            }
            .layoutWeight(1)
            .padding({ top: 12, bottom: 12 })
            .borderRadius(16)
            .backgroundColor('#14316CE6')

            Column({ space: 4 }) {
              Text(`${this.getQualitySummary().distractedCount}`)
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .fontColor('#EA580C')
                .fontFeature('"tnum" 1')
              Text('略有分心')
                .fontSize(11)
                .fontColor($r('app.color.text_secondary'))
            }
            .layoutWeight(1)
            .padding({ top: 12, bottom: 12 })
            .borderRadius(16)
            .backgroundColor('#14EA580C')
          }
          .width('100%')

          Row() {
            Text(`累计记录切出中断：${this.getQualitySummary().totalInterruptions} 次`)
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
            Blank()
            Text(`已复盘 ${this.getQualitySummary().taggedTotal} 轮`)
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
        if (this.getCategoryStats().length > 0) {
          Column({ space: 12 }) {
            Text('专注领域分布')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .width('100%')

            ForEach(this.getCategoryStats(), (cat: CategoryStat) => {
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
            }, (cat: CategoryStat) => `${cat.category}_${cat.label}_${cat.color}_${cat.totalMinutes}`)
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
            Text(`最近 ${this.getRecentRecords().length} 条`)
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
          }
          .width('100%')

          if (this.getRecentRecords().length === 0) {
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
            ForEach(this.getRecentRecords(), (rec: FocusRecord, idx: number) => {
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

                if (idx < this.getRecentRecords().length - 1) {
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
      .padding({ left: 20, right: 20 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }
}
