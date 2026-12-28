const widgetStorage = new LocalStorage();

@Entry(widgetStorage)
@Component
struct PomodoroWidgetCard {
  @LocalStorageProp('formId') formId: string = '';
  @LocalStorageProp('dimension') dimension: number = 2;
  @LocalStorageProp('phaseLabel') phaseLabel: string = '准备专注';
  @LocalStorageProp('timeText') timeText: string = '25:00';
  @LocalStorageProp('progressPercent') progressPercent: number = 0;
  @LocalStorageProp('isRunning') isRunning: boolean = false;
  @LocalStorageProp('activeTaskTitle') activeTaskTitle: string = '自由专注';
  @LocalStorageProp('todayPomodoros') todayPomodoros: number = 0;
  @LocalStorageProp('todayMinutes') todayMinutes: number = 0;
  @LocalStorageProp('accentHex') accentHex: string = '#C43323';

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
          .minFontSize(12)
          .maxFontSize(timeFontSize)
          .maxLines(1)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .fontFeature('"tnum" 1')
        Text(this.phaseLabel)
          .fontSize(10)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
      }
      .alignItems(HorizontalAlign.Center)
    }
    .width(ringSize)
    .height(ringSize)
  }

  build() {
    if (this.dimension === 3) {
      // 2x4 Wide Focus Card (isolate action buttons from card click to avoid event bubbling)
      Row({ space: 14 }) {
        Column() {
          this.compactRing(104, 21)
        }
        .justifyContent(FlexAlign.Center)
        .height('100%')
        .onClick(() => {
          this.openAppWithAction('open_focus');
        })

        Column({ space: 6 }) {
          Column({ space: 5 }) {
            Row({ space: 6 }) {
              Column()
                .width(7)
                .height(7)
                .borderRadius(4)
                .backgroundColor(this.accentHex)
              Text('番茄专注')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
              Blank()
              Text(`今日 ${this.todayPomodoros} 番茄`)
                .fontSize(11)
                .fontColor($r('app.color.text_tertiary'))
            }
            .width('100%')

            Text(this.activeTaskTitle)
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')

            Text(`已累计专注 ${this.todayMinutes} 分钟`)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
          }
          .width('100%')
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
          .onClick(() => {
            this.openAppWithAction('open_focus');
          })

          Row({ space: 8 }) {
            Button(this.isRunning ? '查看专注' : '一键开始专注')
              .height(30)
              .layoutWeight(1)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
              .backgroundColor(this.accentHex)
              .borderRadius(15)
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
      .padding(14)
      .linearGradient({
        angle: 145,
        colors: [
          [$r('app.color.widget_bg_start'), 0.0],
          [$r('app.color.widget_bg_end'), 1.0]
        ]
      })
    } else {
      // 2x2 Compact Square Card
      Column({ space: 6 }) {
        Row() {
          Row({ space: 5 }) {
            Column()
              .width(6)
              .height(6)
              .borderRadius(3)
              .backgroundColor(this.accentHex)
            Text('番茄专注')
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
          }
          Blank()
          Text(`${this.todayPomodoros}🍅`)
            .fontSize(11)
            .fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')

        Blank()

        this.compactRing(86, 18)

        Blank()

        Text(this.activeTaskTitle)
          .fontSize(11)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Center)
      }
      .width('100%')
      .height('100%')
      .padding(12)
      .alignItems(HorizontalAlign.Center)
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
