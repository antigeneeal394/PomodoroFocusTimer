import { FocusThoughtItem, formatTimeHM } from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct QuickCaptureSheet {
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @State thoughtInput: string = '';
  onClose?: () => void;

  private controller: PomodoroController = PomodoroController.getInstance();

  private getThoughts(): FocusThoughtItem[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getThoughts() : [];
  }

  private handleCapture(): void {
    const trimmed = this.thoughtInput.trim();
    if (!trimmed) {
      return;
    }
    const created = this.controller.addThought(trimmed);
    if (created) {
      this.thoughtInput = '';
      try {
        this.getUIContext().getFocusController().clearFocus();
      } catch (err) {
        // Ignore in previewer
      }
    }
  }

  build() {
    Column() {
      // Sticky Header
      Row({ space: 10 }) {
        Column({ space: 3 }) {
          Text('闪念暂存箱')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text('把突然冒出的杂念先记在这里，不中断当前心流')
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        if (this.getThoughts().length > 0) {
          Button('清空')
            .height(34)
            .fontSize(13)
            .fontColor($r('app.color.danger'))
            .backgroundColor($r('app.color.danger_soft'))
            .borderRadius(17)
            .padding({ left: 12, right: 12 })
            .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .onClick(() => {
              this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                this.controller.clearAllThoughts();
              });
            })
        }

        Button('完成')
          .height(34)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.accent_focus'))
          .backgroundColor($r('app.color.accent_focus_soft'))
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
      .padding({ left: 20, right: 20, top: 12, bottom: 10 })

      // Quick 1-Line Capture Input Bar
      Column() {
        Row({ space: 8 }) {
          TextInput({ placeholder: '例如：稍后回复邮件、买咖啡豆、查接口日志...', text: this.thoughtInput })
            .layoutWeight(1)
            .height(42)
            .maxLength(120)
            .fontSize(14)
            .fontColor($r('app.color.text_primary'))
            .placeholderColor($r('app.color.text_tertiary'))
            .backgroundColor(Color.Transparent)
            .padding({ left: 2, right: 4 })
            .enterKeyType(EnterKeyType.Done)
            .onChange((val: string) => {
              this.thoughtInput = val;
            })
            .onSubmit(() => {
              this.handleCapture();
            })

          Button('暂存')
            .fontColor(this.thoughtInput.trim().length > 0 ? '#FFFFFF' : $r('app.color.text_tertiary'))
            .backgroundColor(this.thoughtInput.trim().length > 0
              ? $r('app.color.accent_focus_fill')
              : $r('app.color.surface_pill'))
            .animation({ duration: 160, curve: Curve.FastOutSlowIn })
            .height(34)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .borderRadius(17)
            .padding({ left: 14, right: 14 })
            .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .enabled(this.thoughtInput.trim().length > 0)
            .onClick(() => {
              this.handleCapture();
            })
        }
        .width('100%')
        .height(48)
        .padding({ left: 14, right: 8 })
        .borderRadius(16)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })
      }
      .width('100%')
      .padding({ left: 20, right: 20, bottom: 10 })

      // Scrollable Captured Thoughts List
      Scroll() {
        Column({ space: 10 }) {
          if (this.getThoughts().length === 0) {
            Column({ space: 8 }) {
              Text('暂无待整理闪念')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
              Text('专注时冒出的灵感或临时事务可快速暂存，结束后一键转为正式任务')
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
                .textAlign(TextAlign.Center)
                .lineHeight(18)
            }
            .width('100%')
            .padding({ top: 36, bottom: 36, left: 16, right: 16 })
            .alignItems(HorizontalAlign.Center)
          } else {
            ForEach(this.getThoughts(), (item: FocusThoughtItem) => {
              Column({ space: 10 }) {
                Row({ space: 8 }) {
                  Column()
                    .width(7)
                    .height(7)
                    .borderRadius(4)
                    .backgroundColor($r('app.color.accent_warn'))
                    .margin({ top: 6 })

                  Column({ space: 4 }) {
                    Text(item.content)
                      .fontSize(14)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary'))
                      .lineHeight(20)
                      .width('100%')

                    Text(`记录于 ${formatTimeHM(item.createdAt)}`)
                      .fontSize(11)
                      .fontColor($r('app.color.text_tertiary'))
                      .fontFeature('"tnum" 1')
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                }
                .width('100%')
                .alignItems(VerticalAlign.Top)

                Row({ space: 8 }) {
                  Blank()

                  Button('已处理')
                    .height(34)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_secondary'))
                    .backgroundColor($r('app.color.surface_pill'))
                    .borderRadius(17)
                    .padding({ left: 13, right: 13 })
                    .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                    .onClick(() => {
                      this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                        this.controller.dismissThought(item.id);
                      });
                    })

                  Button('转为任务')
                    .height(34)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.accent_break'))
                    .backgroundColor($r('app.color.accent_break_soft'))
                    .borderRadius(17)
                    .padding({ left: 13, right: 13 })
                    .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                    .onClick(() => {
                      this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                        this.controller.convertThoughtToTask(item.id);
                      });
                    })
                }
                .width('100%')
              }
              .width('100%')
              .padding(14)
              .borderRadius(18)
              .backgroundColor($r('app.color.surface_card_solid'))
              .border({ width: 0.5, color: $r('app.color.border_hairline') })
            }, (item: FocusThoughtItem) => item.id)
          }
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 4, bottom: Math.max(24, this.bottomSafeVp + 14) })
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
    }
    .width('100%')
    .height('100%')
  }
}
