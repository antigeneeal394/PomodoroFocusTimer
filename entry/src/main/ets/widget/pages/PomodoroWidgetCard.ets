const widgetStorage = new LocalStorage();

@Entry(widgetStorage)
@Component
struct PomodoroWidgetCard {
  @LocalStorageProp('formId') formId: string = '';
  @LocalStorageProp('dimension') dimension: number = 2;
  @LocalStorageProp('phaseLabel') phaseLabel: string = '专注生长';
  @LocalStorageProp('timeText') timeText: string = '25:00';
  @LocalStorageProp('progressPercent') progressPercent: number = 0;
  @LocalStorageProp('isRunning') isRunning: boolean = false;
  @LocalStorageProp('activeTagLabel') activeTagLabel: string = '学习';
  @LocalStorageProp('todayGrownCount') todayGrownCount: number = 0;
  @LocalStorageProp('todayMinutes') todayMinutes: number = 0;
  @LocalStorageProp('accentHex') accentHex: string = '#236B52';

  private openAppWithAction(action: string): void {
    postCardAction(this, {
      action: 'router',
      abilityName: 'EntryAbility',
      params: {
        action: action
      }
    });
  }

  private refreshWidget(): void {
    postCardAction(this, {
      action: 'message',
      params: {
        formId: this.formId,
        type: 'refresh'
      }
    });
  }

  @Builder
  compactRing(ringSize: number, timeFontSize: number) {
    Stack({ alignContent: Alignment.Center }) {
      Progress({
        value: this.progressPercent,
        total: 100,
        type: ProgressType.Ring
      })
        .width(ringSize)
        .height(ringSize)
        .color(this.accentHex)
        .backgroundColor($r('app.color.ring_track'))
        .style({ strokeWidth: 7 })

      Column({ space: 2 }) {
        Text(this.timeText)
          .fontSize(timeFontSize)
          .minFontSize(11)
          .maxFontSize(timeFontSize)
          .maxLines(1)
          .width(Math.max(44, ringSize - 16))
          .textAlign(TextAlign.Center)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .fontFeature('"tnum" 1')
        Text(this.phaseLabel)
          .fontSize(10)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: Math.max(44, ringSize - 16) })
      }
      .alignItems(HorizontalAlign.Center)
    }
    .width(ringSize)
    .height(ringSize)
  }

  build() {
    if (this.dimension === 3) {
      // 2x4 Botanical Focus Card
      Row({ space: 12 }) {
        Column() {
          this.compactRing(92, 19)
        }
        .justifyContent(FlexAlign.Center)
        .height('100%')
        .accessibilityGroup(true)
        .accessibilityText(`${this.phaseLabel}，${this.timeText}，点击进入专注页`)
        .onClick(() => {
          this.openAppWithAction('open_focus');
        })

        Column({ space: 5 }) {
          Column({ space: 4 }) {
            Row({ space: 6 }) {
              Column()
                .width(7)
                .height(7)
                .borderRadius(4)
                .backgroundColor(this.accentHex)
                .flexShrink(0)
              Text('拾光专注')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .flexShrink(1)
              Blank()
              Text(`育成 ${this.todayGrownCount} 株`)
                .fontSize(11)
                .fontColor($r('app.color.text_tertiary'))
                .maxLines(1)
                .flexShrink(0)
            }
            .width('100%')

            Text(this.activeTagLabel)
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')

            Text(`今日已专注 ${this.todayMinutes} 分钟`)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
          }
          .width('100%')
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
          .onClick(() => {
            this.openAppWithAction('open_focus');
          })

          Row({ space: 8 }) {
            Button(this.isRunning ? '查看专注' : '开始种树')
              .height(30)
              .layoutWeight(1)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
              .backgroundColor(this.accentHex)
              .borderRadius(15)
              .padding({ left: 8, right: 8 })
              .responseRegion({ x: 0, y: -5, width: '100%', height: 40 })
              .onClick(() => {
                this.openAppWithAction(this.isRunning ? 'open_focus' : 'start_focus');
              })

            Button('刷新')
              .height(30)
              .fontSize(11)
              .fontColor($r('app.color.text_secondary'))
              .backgroundColor($r('app.color.surface_pill'))
              .borderRadius(15)
              .padding({ left: 10, right: 10 })
              .responseRegion({ x: 0, y: -5, width: '100%', height: 40 })
              .onClick(() => {
                this.refreshWidget();
              })
          }
          .width('100%')
        }
        .layoutWeight(1)
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .padding(12)
      .linearGradient({
        angle: 145,
        colors: [
          [$r('app.color.widget_bg_start'), 0.0],
          [$r('app.color.widget_bg_end'), 1.0]
        ]
      })
    } else {
      // 2x2 Compact Botanical Card (fits even dense 5x6 / 6x7 HarmonyOS home grids)
      Column({ space: 4 }) {
        Row({ space: 4 }) {
          Row({ space: 4 }) {
            Column()
              .width(6)
              .height(6)
              .borderRadius(3)
              .backgroundColor(this.accentHex)
              .flexShrink(0)
            Text('拾光专注')
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .flexShrink(1)
          }
          .layoutWeight(1)

          Text(`${this.todayGrownCount}株`)
            .fontSize(10)
            .fontColor($r('app.color.text_tertiary'))
            .maxLines(1)
            .flexShrink(0)
        }
        .width('100%')

        Blank()

        this.compactRing(76, 16)

        Blank()

        Text(this.activeTagLabel)
          .fontSize(11)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Center)
      }
      .width('100%')
      .height('100%')
      .padding(10)
      .alignItems(HorizontalAlign.Center)
      .accessibilityGroup(true)
      .accessibilityText(`拾光专注卡片，${this.activeTagLabel}，${this.timeText}，今日育成 ${this.todayGrownCount} 株`)
      .linearGradient({
        angle: 145,
        colors: [
          [$r('app.color.widget_bg_start'), 0.0],
          [$r('app.color.widget_bg_end'), 1.0]
        ]
      })
      .onClick(() => {
        this.openAppWithAction(this.isRunning ? 'open_focus' : 'start_focus');
      })
    }
  }
}
