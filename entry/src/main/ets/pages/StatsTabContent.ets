import {
  CategoryStat,
  DailyStat,
  FocusRecord,
  formatMinutesReadable,
  formatTimeHM,
  getCategoryMeta
} from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { WeeklyBarChart } from '../components/WeeklyBarChart';

@Component
export struct StatsTabContent {
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;

  private controller: PomodoroController = PomodoroController.getInstance();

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

  private getCategoryStats(): CategoryStat[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getCategoryStats() : [];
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

        // 2x2 Summary Metrics (auto-sizing layout safe for all font scales)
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

        // Weekly Interactive Trend Chart
        WeeklyBarChart({ stats: this.getWeeklyStats() })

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
            }, (cat: CategoryStat) => `${cat.category}_${cat.totalMinutes}`)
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
                    .backgroundColor(getCategoryMeta(rec.category).color)

                  Column({ space: 2 }) {
                    Text(rec.taskTitle)
                      .fontSize(14)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(`${rec.dateKey} · ${formatTimeHM(rec.completedAt)} · ${getCategoryMeta(rec.category).label}`)
                      .fontSize(11)
                      .fontColor($r('app.color.text_tertiary'))
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Text(`+${rec.durationMinutes}m`)
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(getCategoryMeta(rec.category).color)
                    .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                    .borderRadius(12)
                    .backgroundColor(getCategoryMeta(rec.category).softBg)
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
            }, (rec: FocusRecord) => rec.id)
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
