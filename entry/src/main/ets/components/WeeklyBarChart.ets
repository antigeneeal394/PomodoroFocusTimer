import { DailyStat, formatMinutesReadable, WeekComparisonSummary } from '../model/PomodoroModels';

@Component
export struct WeeklyBarChart {
  @Prop stats: DailyStat[] = [];
  @Prop monthStats: DailyStat[] = [];
  @Prop weekComparison: WeekComparisonSummary = {
    thisWeekMinutes: 0,
    lastWeekMinutes: 0,
    deltaMinutes: 0,
    deltaPercent: 0,
    hasLastWeekData: false
  };
  @State rangeDays: number = 7;
  @State selectedIndex: number = 6;
  private monthScroller: Scroller = new Scroller();
  private scrollTimerId: number = -1;

  aboutToDisappear(): void {
    this.clearScrollTimer();
  }

  private clearScrollTimer(): void {
    if (this.scrollTimerId !== -1) {
      clearTimeout(this.scrollTimerId);
      this.scrollTimerId = -1;
    }
  }

  private activeStats(): DailyStat[] {
    if (this.rangeDays === 30 && this.monthStats.length > 0) {
      return this.monthStats;
    }
    return this.stats;
  }

  private getEffectiveIndex(): number {
    const list = this.activeStats();
    if (list.length === 0) {
      return -1;
    }
    if (this.selectedIndex < 0 || this.selectedIndex >= list.length) {
      return list.length - 1;
    }
    return this.selectedIndex;
  }

  private getMaxMinutes(): number {
    const list = this.activeStats();
    let maxVal = 25;
    for (let i = 0; i < list.length; i++) {
      if (list[i].totalMinutes > maxVal) {
        maxVal = list[i].totalMinutes;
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
    return Math.max(14, Math.round(ratio * 112));
  }

  private getSelectedStat(): DailyStat | null {
    const list = this.activeStats();
    const idx = this.getEffectiveIndex();
    if (idx < 0) {
      return null;
    }
    return list[idx];
  }

  private getRangeTotalMinutes(): number {
    const list = this.activeStats();
    let sum = 0;
    for (let i = 0; i < list.length; i++) {
      sum += list[i].totalMinutes;
    }
    return sum;
  }

  private getComparisonBadgeText(): string {
    if (this.rangeDays === 30) {
      return `近 30 天共 ${formatMinutesReadable(this.getRangeTotalMinutes())}`;
    }
    const base = `近 7 天 ${formatMinutesReadable(this.weekComparison.thisWeekMinutes)}`;
    if (!this.weekComparison.hasLastWeekData) {
      return base;
    }
    const sign = this.weekComparison.deltaPercent >= 0 ? '+' : '';
    return `${base} · 较前 7 天 ${sign}${this.weekComparison.deltaPercent}%`;
  }

  private isComparisonPositive(): boolean {
    if (this.rangeDays === 30 || !this.weekComparison.hasLastWeekData) {
      return true;
    }
    return this.weekComparison.deltaMinutes >= 0;
  }

  private switchRange(days: number): void {
    if (this.rangeDays === days) {
      return;
    }
    this.rangeDays = days;
    const nextList = days === 30 && this.monthStats.length > 0 ? this.monthStats : this.stats;
    this.selectedIndex = Math.max(0, nextList.length - 1);
    this.clearScrollTimer();
    if (days === 30) {
      this.scrollTimerId = setTimeout(() => {
        this.scrollTimerId = -1;
        this.monthScroller.scrollEdge(Edge.End);
      }, 60);
    }
  }

  build() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text(this.rangeDays === 30 ? '近 30 日专注趋势' : '近 7 日专注趋势')
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          if (this.getSelectedStat()) {
            Text(`${this.getSelectedStat()!.shortDate} (${this.getSelectedStat()!.weekdayLabel}) · ${this.getSelectedStat()!.totalMinutes} 分钟 · ${this.getSelectedStat()!.pomodoroCount} 番茄`)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        // 7-day / 30-day Segmented Toggle
        Row({ space: 2 }) {
          Button('7天')
            .fontColor(this.rangeDays === 7 ? '#FFFFFF' : $r('app.color.text_secondary'))
            .backgroundColor(this.rangeDays === 7 ? $r('app.color.accent_focus_fill') : Color.Transparent)
            .animation({ duration: 180, curve: Curve.FastOutSlowIn })
            .height(32)
            .fontSize(12)
            .fontWeight(this.rangeDays === 7 ? FontWeight.Medium : FontWeight.Regular)
            .borderRadius(16)
            .padding({ left: 11, right: 11 })
            .responseRegion({ x: 0, y: -4, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.93 })
            .onClick(() => {
              this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                this.switchRange(7);
              });
            })

          Button('30天')
            .fontColor(this.rangeDays === 30 ? '#FFFFFF' : $r('app.color.text_secondary'))
            .backgroundColor(this.rangeDays === 30 ? $r('app.color.accent_focus_fill') : Color.Transparent)
            .animation({ duration: 180, curve: Curve.FastOutSlowIn })
            .height(32)
            .fontSize(12)
            .fontWeight(this.rangeDays === 30 ? FontWeight.Medium : FontWeight.Regular)
            .borderRadius(16)
            .padding({ left: 11, right: 11 })
            .responseRegion({ x: 0, y: -4, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.93 })
            .onClick(() => {
              this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                this.switchRange(30);
              });
            })
        }
        .padding(3)
        .borderRadius(19)
        .backgroundColor($r('app.color.surface_pill'))
      }
      .width('100%')

      // Compact Period Summary & Week-over-Week Comparison Strip
      Row({ space: 6 }) {
        Column()
          .width(6)
          .height(6)
          .borderRadius(3)
          .backgroundColor(this.isComparisonPositive() ? $r('app.color.accent_break') : $r('app.color.accent_warn'))
        Text(this.getComparisonBadgeText())
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.isComparisonPositive() ? $r('app.color.accent_break') : $r('app.color.accent_warn'))
          .fontFeature('"tnum" 1')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 10, right: 10, top: 6, bottom: 6 })
      .borderRadius(12)
      .backgroundColor(this.isComparisonPositive() ? $r('app.color.accent_break_soft') : $r('app.color.accent_warn_soft'))

      if (this.rangeDays === 7) {
        Row({ space: 8 }) {
          ForEach(this.activeStats(), (item: DailyStat, index: number) => {
            Column({ space: 8 }) {
              Text(item.totalMinutes > 0 ? `${item.totalMinutes}` : '')
                .fontSize(10)
                .fontWeight(this.getEffectiveIndex() === index ? FontWeight.Bold : FontWeight.Regular)
                .fontColor(this.getEffectiveIndex() === index ? $r('app.color.accent_focus') : $r('app.color.text_tertiary'))
                .fontFeature('"tnum" 1')
                .height(14)

              Column() {
                Blank()
                Column()
                  .height(this.getBarHeight(item.totalMinutes))
                  .linearGradient({
                    angle: 180,
                    colors: this.getEffectiveIndex() === index
                      ? [['#FF7E5F', 0.0], ['#E54D3C', 1.0]]
                      : (item.totalMinutes > 0
                        ? [['#80E54D3C', 0.0], ['#4DE54D3C', 1.0]]
                        : [['#1A8E95A3', 0.0], ['#1A8E95A3', 1.0]])
                  })
                  .animation({ duration: 220, curve: Curve.FastOutSlowIn })
                  .width(22)
                  .borderRadius({ topLeft: 9, topRight: 9, bottomLeft: 4, bottomRight: 4 })
              }
              .height(116)
              .justifyContent(FlexAlign.End)

              Text(item.weekdayLabel)
                .fontSize(11)
                .fontWeight(this.getEffectiveIndex() === index || item.isToday ? FontWeight.Medium : FontWeight.Regular)
                .fontColor(this.getEffectiveIndex() === index ? $r('app.color.accent_focus') : $r('app.color.text_secondary'))
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Center)
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .onClick(() => {
              this.selectedIndex = index;
            })
          }, (item: DailyStat) => `w7_${item.dateKey}_${item.totalMinutes}`)
        }
        .width('100%')
        .padding({ top: 4 })
      } else {
        Scroll(this.monthScroller) {
          Row({ space: 6 }) {
            ForEach(this.activeStats(), (item: DailyStat, index: number) => {
              Column({ space: 6 }) {
                Text(this.getEffectiveIndex() === index && item.totalMinutes > 0 ? `${item.totalMinutes}` : '')
                  .fontSize(10)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.accent_focus'))
                  .fontFeature('"tnum" 1')
                  .height(14)

                Column() {
                  Blank()
                  Column()
                    .width(14)
                    .height(this.getBarHeight(item.totalMinutes))
                    .borderRadius({ topLeft: 6, topRight: 6, bottomLeft: 3, bottomRight: 3 })
                    .linearGradient({
                      angle: 180,
                      colors: this.getEffectiveIndex() === index
                        ? [['#FF7E5F', 0.0], ['#E54D3C', 1.0]]
                        : (item.totalMinutes > 0
                          ? [['#80E54D3C', 0.0], ['#4DE54D3C', 1.0]]
                          : [['#1A8E95A3', 0.0], ['#1A8E95A3', 1.0]])
                    })
                }
                .height(116)
                .justifyContent(FlexAlign.End)

                Text(item.isToday || index % 5 === 0 ? item.shortDate : '')
                  .fontSize(10)
                  .fontWeight(this.getEffectiveIndex() === index || item.isToday ? FontWeight.Medium : FontWeight.Regular)
                  .fontColor(this.getEffectiveIndex() === index ? $r('app.color.accent_focus') : $r('app.color.text_tertiary'))
                  .maxLines(1)
                  .height(14)
              }
              .width(30)
              .alignItems(HorizontalAlign.Center)
              .responseRegion({ x: -5, y: 0, width: 40, height: '100%' })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
              .onClick(() => {
                this.selectedIndex = index;
              })
            }, (item: DailyStat) => `m30_${item.dateKey}_${item.totalMinutes}`)
          }
          .padding({ top: 4, left: 2, right: 4 })
        }
        .width('100%')
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .padding(18)
    .borderRadius(24)
    .backgroundColor($r('app.color.surface_card_solid'))
    .border({ width: 0.5, color: $r('app.color.border_hairline') })
  }
}
