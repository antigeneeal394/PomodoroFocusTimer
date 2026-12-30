import { FocusTag, TAG_COLOR_PALETTE } from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct FocusTagSheet {
  @StorageProp(StoreKeys.SELECTED_TAG_ID) selectedTagId: string = 'study';
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.LEFT_SAFE_VP) leftSafeVp: number = 0;
  @StorageProp(StoreKeys.RIGHT_SAFE_VP) rightSafeVp: number = 0;
  @State newTagInput: string = '';
  @State newTagColor: string = TAG_COLOR_PALETTE[0];
  @State errorTip: string = '';
  onClose?: () => void;

  private controller: PomodoroController = PomodoroController.getInstance();

  private allTags(): FocusTag[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getTags() : [];
  }

  private handleCreateTag(): void {
    const trimmed = this.newTagInput.trim();
    if (!trimmed) {
      return;
    }
    const created = this.controller.addTag(trimmed, this.newTagColor);
    if (!created) {
      this.errorTip = `标签「${trimmed}」已存在`;
      return;
    }
    this.newTagInput = '';
    this.errorTip = '';
    if (this.onClose) {
      this.onClose();
    }
  }

  build() {
    Column() {
      Row({ space: 10 }) {
        Column({ space: 3 }) {
          Text('专注标签')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
          Text('给这段时光贴一个轻标签，花园与时间轴将自动归类')
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button('完成')
          .height(34)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.accent_focus'))
          .backgroundColor($r('app.color.accent_focus_soft'))
          .borderRadius(17)
          .padding({ left: 16, right: 16 })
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
        Column({ space: 16 }) {
          // 1-tap tag pills
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
            ForEach(this.allTags(), (tag: FocusTag) => {
              Row({ space: 0 }) {
                Row({ space: 6 }) {
                  Column()
                    .width(8)
                    .height(8)
                    .borderRadius(4)
                    .backgroundColor(this.selectedTagId === tag.id ? '#FFFFFF' : tag.color)
                    .flexShrink(0)
                  Text(tag.label)
                    .fontSize(14)
                    .fontWeight(this.selectedTagId === tag.id ? FontWeight.Bold : FontWeight.Medium)
                    .fontColor(this.selectedTagId === tag.id ? '#FFFFFF' : $r('app.color.text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .constraintSize({ maxWidth: 168 })
                }
                .height(38)
                .padding({ left: 14, right: this.allTags().length > 1 ? 10 : 14 })
                .responseRegion({ x: 0, y: -1, width: '100%', height: 40 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.95 })
                .onClick(() => {
                  this.controller.selectTag(tag.id);
                  if (this.onClose) {
                    this.onClose();
                  }
                })

                if (this.allTags().length > 1) {
                  Column()
                    .width(0.5)
                    .height(14)
                    .backgroundColor(this.selectedTagId === tag.id ? 'rgba(255,255,255,0.32)' : $r('app.color.divider_subtle'))

                  Stack({ alignContent: Alignment.Center }) {
                    Text('×')
                      .fontSize(14)
                      .fontColor(this.selectedTagId === tag.id ? 'rgba(255,255,255,0.90)' : $r('app.color.text_tertiary'))
                  }
                  .width(34)
                  .height(38)
                  .responseRegion({ x: 0, y: -1, width: 40, height: 40 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.88 })
                  .accessibilityText(`删除标签 ${tag.label}`)
                  .onClick(() => {
                    this.controller.deleteTag(tag.id);
                  })
                }
              }
              .backgroundColor(this.selectedTagId === tag.id ? tag.color : $r('app.color.surface_card_solid'))
              .border({
                width: 0.6,
                color: this.selectedTagId === tag.id ? tag.color : $r('app.color.border_hairline')
              })
              .animation({ duration: 180, curve: Curve.FastOutSlowIn })
              .height(38)
              .borderRadius(19)
              .margin({ right: 8, bottom: 10 })
            }, (tag: FocusTag) => `${tag.id}_${tag.label}_${tag.color}`)
          }
          .width('100%')

          // Inline quick add tag card
          Column({ space: 12 }) {
            Text('新建自定义标签')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            Row({ space: 8 }) {
              TextInput({ placeholder: '例如：英语、设计、论文...', text: this.newTagInput })
                .layoutWeight(1)
                .height(42)
                .maxLength(10)
                .fontSize(14)
                .fontColor($r('app.color.text_primary'))
                .placeholderColor($r('app.color.text_tertiary'))
                .backgroundColor($r('app.color.surface_pill'))
                .borderRadius(14)
                .padding({ left: 12, right: 12 })
                .enterKeyType(EnterKeyType.Done)
                .onChange((val: string) => {
                  this.newTagInput = val;
                  this.errorTip = '';
                })
                .onSubmit(() => {
                  this.handleCreateTag();
                })

              Button('添加')
                .fontColor(this.newTagInput.trim().length > 0 ? '#FFFFFF' : $r('app.color.text_tertiary'))
                .backgroundColor(this.newTagInput.trim().length > 0 ? this.newTagColor : $r('app.color.surface_pill'))
                .animation({ duration: 160, curve: Curve.FastOutSlowIn })
                .height(42)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .borderRadius(14)
                .padding({ left: 16, right: 16 })
                .enabled(this.newTagInput.trim().length > 0)
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                .onClick(() => {
                  this.handleCreateTag();
                })
            }
            .width('100%')

            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
              ForEach(TAG_COLOR_PALETTE, (hex: string) => {
                Stack({ alignContent: Alignment.Center }) {
                  Column()
                    .backgroundColor(hex)
                    .border({
                      width: this.newTagColor === hex ? 2.5 : 0,
                      color: $r('app.color.text_primary')
                    })
                    .scale({
                      x: this.newTagColor === hex ? 1.08 : 1.0,
                      y: this.newTagColor === hex ? 1.08 : 1.0
                    })
                    .animation({ duration: 160, curve: Curve.FastOutSlowIn })
                    .width(28)
                    .height(28)
                    .borderRadius(14)
                  if (this.newTagColor === hex) {
                    Image($r('app.media.ic_check'))
                      .width(12)
                      .height(12)
                      .fillColor('#FFFFFF')
                  }
                }
                .width(40)
                .height(40)
                .margin({ right: 4, bottom: 2 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
                .accessibilityText(`选择标签色 ${hex}`)
                .onClick(() => {
                  this.newTagColor = hex;
                })
              }, (hex: string) => hex)
            }
            .width('100%')

            if (this.errorTip.length > 0) {
              Text(this.errorTip)
                .fontSize(12)
                .fontColor($r('app.color.danger'))
                .width('100%')
            }
          }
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
          bottom: Math.max(24, this.bottomSafeVp + 14)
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
    }
    .width('100%')
    .height('100%')
  }
}
