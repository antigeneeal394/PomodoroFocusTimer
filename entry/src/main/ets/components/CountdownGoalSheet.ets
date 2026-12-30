import { computeCountdownDays, getDateKeyOffset } from '../model/PomodoroAnalytics';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct CountdownGoalSheet {
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.LEFT_SAFE_VP) leftSafeVp: number = 0;
  @StorageProp(StoreKeys.RIGHT_SAFE_VP) rightSafeVp: number = 0;
  @State enabledFlag: boolean = false;
  @State titleInput: string = '';
  @State dateInput: string = '';
  @State tipText: string = '';
  onClose?: () => void;

  private controller: PomodoroController = PomodoroController.getInstance();

  aboutToAppear(): void {
    const goal = this.controller.getSettings().countdownGoal;
    this.enabledFlag = goal.enabled;
    this.titleInput = goal.title;
    this.dateInput = goal.targetDateKey || getDateKeyOffset(30);
  }

  private previewDaysText(): string {
    const days = computeCountdownDays(this.dateInput);
    if (days === null) {
      return '日期格式需为 YYYY-MM-DD（例如 2027-06-07）';
    }
    if (days > 0) {
      return `距离目标日还有 ${days} 天`;
    }
    if (days === 0) {
      return '目标日就在今天';
    }
    return `目标日已过去 ${Math.abs(days)} 天`;
  }

  private applyOffsetDays(days: number): void {
    this.dateInput = getDateKeyOffset(days);
    this.enabledFlag = true;
    this.tipText = '';
  }

  private handleSave(): void {
    if (!this.enabledFlag) {
      this.controller.updateCountdownGoal(false, this.titleInput, this.dateInput);
      if (this.onClose) {
        this.onClose();
      }
      return;
    }
    const cleanTitle = this.titleInput.trim();
    if (!cleanTitle) {
      this.tipText = '请输入目标名称（例如：考研、四六级、作品集）';
      return;
    }
    if (computeCountdownDays(this.dateInput) === null) {
      this.tipText = '请输入有效日期，格式如 2027-06-07';
      return;
    }
    this.controller.updateCountdownGoal(true, cleanTitle, this.dateInput);
    if (this.onClose) {
      this.onClose();
    }
  }

  @Builder
  horizonChip(days: number, label: string) {
    Button(label)
      .height(34)
      .fontSize(12)
      .fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.accent_focus'))
      .backgroundColor($r('app.color.accent_focus_soft'))
      .borderRadius(17)
      .padding({ left: 12, right: 12 })
      .margin({ right: 8, bottom: 8 })
      .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
      .onClick(() => {
        this.applyOffsetDays(days);
      })
  }

  build() {
    Column() {
      Row({ space: 10 }) {
        Column({ space: 3 }) {
          Text('目标倒数日')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
          Text('在专注首页顶部轻盈提醒你最重要的日子')
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button('取消')
          .height(34)
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .backgroundColor($r('app.color.surface_pill'))
          .borderRadius(17)
          .padding({ left: 14, right: 14 })
          .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
          .onClick(() => {
            if (this.onClose) {
              this.onClose();
            }
          })
      }
      .width('100%')
      .padding({
        left: Math.max(18, this.leftSafeVp + 10),
        right: Math.max(18, this.rightSafeVp + 10),
        top: 12,
        bottom: 12
      })

      Scroll() {
        Column({ space: 14 }) {
          Row() {
            Column({ space: 2 }) {
              Text('在首页显示倒数日')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text('关闭后首页仅展示今日已种植物与时长')
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Toggle({ type: ToggleType.Switch, isOn: this.enabledFlag })
              .selectedColor($r('app.color.accent_focus_fill'))
              .onChange((val: boolean) => {
                this.enabledFlag = val;
              })
          }
          .width('100%')
          .padding(14)
          .borderRadius(18)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })

          Column({ space: 10 }) {
            Text('目标名称')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            TextInput({ placeholder: '例如：考研初试、雅思首考、项目上线', text: this.titleInput })
              .width('100%')
              .height(44)
              .maxLength(16)
              .fontSize(14)
              .fontColor($r('app.color.text_primary'))
              .placeholderColor($r('app.color.text_tertiary'))
              .backgroundColor($r('app.color.surface_pill'))
              .borderRadius(14)
              .padding({ left: 12, right: 12 })
              .onChange((val: string) => {
                this.titleInput = val;
                if (val.trim().length > 0 && !this.enabledFlag) {
                  this.enabledFlag = true;
                }
                this.tipText = '';
              })

            Text('目标日期')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
              .margin({ top: 4 })

            TextInput({ placeholder: 'YYYY-MM-DD', text: this.dateInput })
              .width('100%')
              .height(44)
              .maxLength(10)
              .fontSize(14)
              .fontColor($r('app.color.text_primary'))
              .placeholderColor($r('app.color.text_tertiary'))
              .backgroundColor($r('app.color.surface_pill'))
              .borderRadius(14)
              .padding({ left: 12, right: 12 })
              .onChange((val: string) => {
                this.dateInput = val;
                this.tipText = '';
              })

            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
              this.horizonChip(7, '7 天后')
              this.horizonChip(14, '14 天后')
              this.horizonChip(30, '30 天后')
              this.horizonChip(90, '90 天后')
              this.horizonChip(180, '180 天后')
            }
            .width('100%')

            Text(this.previewDaysText())
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(computeCountdownDays(this.dateInput) !== null ? $r('app.color.accent_focus') : $r('app.color.danger'))
              .width('100%')

            if (this.tipText.length > 0) {
              Text(this.tipText)
                .fontSize(12)
                .fontColor($r('app.color.danger'))
                .width('100%')
            }
          }
          .opacity(this.enabledFlag ? 1.0 : 0.55)
          .animation({ duration: 180, curve: Curve.FastOutSlowIn })
          .width('100%')
          .padding(14)
          .borderRadius(18)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })
        }
        .width('100%')
        .padding({
          left: Math.max(18, this.leftSafeVp + 10),
          right: Math.max(18, this.rightSafeVp + 10),
          top: 4,
          bottom: 16
        })
      }
      .width('100%')
      .layoutWeight(1)
      .align(Alignment.TopStart)
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring)
      .nestedScroll({
        scrollForward: NestedScrollMode.PARENT_FIRST,
        scrollBackward: NestedScrollMode.SELF_FIRST
      })

      Column() {
        Divider()
          .color($r('app.color.divider_subtle'))
          .strokeWidth(0.5)
        Button('保存设置')
          .width('100%')
          .height(48)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .backgroundColor($r('app.color.accent_focus_fill'))
          .borderRadius(24)
          .margin({ top: 12 })
          .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.96 })
          .onClick(() => {
            this.handleSave();
          })
      }
      .width('100%')
      .padding({
        left: Math.max(18, this.leftSafeVp + 10),
        right: Math.max(18, this.rightSafeVp + 10),
        bottom: Math.max(18, this.bottomSafeVp + 8)
      })
    }
    .width('100%')
    .height('100%')
  }
}
