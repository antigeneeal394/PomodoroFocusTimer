import { DailyStat } from '../model/PomodoroModels';

@Component
export struct WeeklyBarChart {
  @Prop stats: DailyStat[] = [];
  @State selectedIndex: number = 6;

  private getMaxMinutes(): number {
    let maxVal = 25;
    for (let i = 0; i < this.stats.length; i++) {
      if (this.stats[i].totalMinutes > maxVal) {
        maxVal = this.stats[i].totalMinutes;
      }
    }
    return maxVal;
  }

  private getBarHeight(minutes: number): number {
    if (minutes <= 0) {
      return 6;
    }
    const maxVal = this.getMaxMinutes();
    const ratio = minutes / maxVal;
    return Math.max(14, Math.round(ratio * 116));
  }

  private getSelectedStat(): DailyStat | null {
    if (this.stats.length === 0) {
      return null;
    }
    const idx = Math.max(0, Math.min(this.stats.length - 1, this.selectedIndex));
    return this.stats[idx];
  }

  build() {
    Column({ space: 14 }) {
      Row() {
        Column({ space: 2 }) {
          Text('近 7 日专注趋势')
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          if (this.getSelectedStat()) {
            Text(`${this.getSelectedStat()!.shortDate} (${this.getSelectedStat()!.weekdayLabel}) · ${this.getSelectedStat()!.totalMinutes} 分钟 · ${this.getSelectedStat()!.pomodoroCount} 番茄`)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
          }
        }
        .alignItems(HorizontalAlign.Start)
        Blank()
      }
      .width('100%')

      // Interactive Bar Columns
      Row({ space: 8 }) {
        ForEach(this.stats, (item: DailyStat, index: number) => {
          Column({ space: 8 }) {
            // Minute label above selected bar
            Text(item.totalMinutes > 0 ? `${item.totalMinutes}` : '')
              .fontSize(10)
              .fontWeight(this.selectedIndex === index ? FontWeight.Bold : FontWeight.Regular)
              .fontColor(this.selectedIndex === index ? $r('app.color.accent_focus') : $r('app.color.text_tertiary'))
              .fontFeature('"tnum" 1')
              .height(14)

            // Bar container
            Column() {
              Blank()
              Column()
                .width(22)
                .height(this.getBarHeight(item.totalMinutes))
                .borderRadius({ topLeft: 9, topRight: 9, bottomLeft: 4, bottomRight: 4 })
                .linearGradient({
                  angle: 180,
                  colors: this.selectedIndex === index
                    ? [['#FF7E5F', 0.0], ['#E54D3C', 1.0]]
                    : (item.totalMinutes > 0
                      ? [['#80E54D3C', 0.0], ['#4DE54D3C', 1.0]]
                      : [['#1A8E95A3', 0.0], ['#1A8E95A3', 1.0]])
                })
                .animation({ duration: 260, curve: Curve.EaseOut })
            }
            .height(120)
            .justifyContent(FlexAlign.End)

            Text(item.weekdayLabel)
              .fontSize(11)
              .fontWeight(this.selectedIndex === index || item.isToday ? FontWeight.Medium : FontWeight.Regular)
              .fontColor(this.selectedIndex === index ? $r('app.color.accent_focus') : $r('app.color.text_secondary'))
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Center)
          .onClick(() => {
            this.selectedIndex = index;
          })
        }, (item: DailyStat, index: number) => `${item.dateKey}_${item.totalMinutes}_${this.selectedIndex === index}`)
      }
      .width('100%')
      .padding({ top: 4 })
    }
    .width('100%')
    .padding(18)
    .borderRadius(24)
    .backgroundColor($r('app.color.surface_card'))
    .backgroundBlurStyle(BlurStyle.Thin)
    .border({ width: 0.5, color: $r('app.color.border_hairline') })
  }
}
