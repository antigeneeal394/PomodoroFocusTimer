import { HeatmapCell } from '../model/PomodoroModels';

@Component
export struct FocusHeatmapCard {
  @Prop cells: HeatmapCell[] = [];
  @State selectedIndex: number = -1;

  private getEffectiveIndex(): number {
    if (this.cells.length === 0) {
      return -1;
    }
    if (this.selectedIndex < 0 || this.selectedIndex >= this.cells.length) {
      return this.cells.length - 1;
    }
    return this.selectedIndex;
  }

  private getSelectedCell(): HeatmapCell | null {
    const idx = this.getEffectiveIndex();
    if (idx < 0) {
      return null;
    }
    return this.cells[idx];
  }

  private getWeekIndices(): number[] {
    const count = Math.ceil(this.cells.length / 7);
    const list: number[] = [];
    for (let i = 0; i < count; i++) {
      list.push(i);
    }
    return list;
  }

  private getDayIndicesForWeek(weekIdx: number): number[] {
    const list: number[] = [];
    const start = weekIdx * 7;
    for (let d = 0; d < 7; d++) {
      const idx = start + d;
      if (idx < this.cells.length) {
        list.push(idx);
      }
    }
    return list;
  }

  private getLevelColor(level: number): string {
    if (level >= 4) {
      return '#E54D3C';
    }
    if (level === 3) {
      return '#BFE54D3C';
    }
    if (level === 2) {
      return '#80E54D3C';
    }
    if (level === 1) {
      return '#45E54D3C';
    }
    return '#1A8E95A3';
  }

  build() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text('近 12 周专注热力图')
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          if (this.getSelectedCell()) {
            Text(`${this.getSelectedCell()!.dateKey} · ${this.getSelectedCell()!.totalMinutes} 分钟 · ${this.getSelectedCell()!.pomodoroCount} 番茄`)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        // Legend
        Row({ space: 3 }) {
          Text('少')
            .fontSize(10)
            .fontColor($r('app.color.text_tertiary'))
          ForEach([0, 1, 2, 3, 4], (lv: number) => {
            Column()
              .width(9)
              .height(9)
              .borderRadius(2.5)
              .backgroundColor(this.getLevelColor(lv))
          }, (lv: number) => `legend_${lv}`)
          Text('多')
            .fontSize(10)
            .fontColor($r('app.color.text_tertiary'))
        }
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')

      // 12-week x 7-day Grid
      Row({ space: 4 }) {
        ForEach(this.getWeekIndices(), (weekIdx: number) => {
          Column({ space: 4 }) {
            ForEach(this.getDayIndicesForWeek(weekIdx), (cellIdx: number) => {
              Column()
                .width('100%')
                .aspectRatio(1)
                .borderRadius(4)
                .backgroundColor(this.getLevelColor(this.cells[cellIdx].level))
                .border({
                  width: this.getEffectiveIndex() === cellIdx ? 1.5 : 0.0,
                  color: $r('app.color.text_primary')
                })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.88 })
                .onClick(() => {
                  this.selectedIndex = cellIdx;
                })
            }, (cellIdx: number) => `cell_${cellIdx}_${this.cells[cellIdx].level}_${this.getEffectiveIndex() === cellIdx}`)
          }
          .layoutWeight(1)
        }, (weekIdx: number) => `week_${weekIdx}_${this.cells.length}`)
      }
      .width('100%')
    }
    .width('100%')
    .padding(18)
    .borderRadius(24)
    .backgroundColor($r('app.color.surface_card_solid'))
    .border({ width: 0.5, color: $r('app.color.border_hairline') })
  }
}
