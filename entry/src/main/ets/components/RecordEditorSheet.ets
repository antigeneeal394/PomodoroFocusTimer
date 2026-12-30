import {
  FocusRecord,
  FocusTag,
  formatTimeHM,
  getPlantSpeciesMeta
} from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct RecordEditorSheet {
  record: FocusRecord | null = null;
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.LEFT_SAFE_VP) leftSafeVp: number = 0;
  @StorageProp(StoreKeys.RIGHT_SAFE_VP) rightSafeVp: number = 0;
  onClose?: () => void;

  @State durationMinutes: number = 25;
  @State selectedTagId: string = 'study';
  @State noteInput: string = '';

  private controller: PomodoroController = PomodoroController.getInstance();

  aboutToAppear(): void {
    if (this.record) {
      this.durationMinutes = Math.max(1, Math.min(240, this.record.durationMinutes));
      this.selectedTagId = this.record.tagId || this.controller.getActiveTag().id;
      this.noteInput = this.record.note || '';
    } else {
      this.selectedTagId = this.controller.getActiveTag().id;
    }
  }

  private getTags(): FocusTag[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getTags() : [];
  }

  private handleSave(): void {
    if (!this.record) {
      return;
    }
    this.controller.updateFocusRecord(
      this.record.id,
      this.durationMinutes,
      this.selectedTagId,
      this.noteInput
    );
    if (this.onClose) {
      this.onClose();
    }
  }

  private handleDelete(): void {
    if (!this.record) {
      return;
    }
    const targetId = this.record.id;
    const plantName = getPlantSpeciesMeta(this.record.plantId).name;
    this.getUIContext().showAlertDialog({
      title: '删除这条时光记录',
      message: `确定移除「${this.record.tagLabel} · ${plantName}」（${this.record.durationMinutes} 分钟）吗？花园与趋势统计将同步更新。`,
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '确认删除',
        fontColor: $r('app.color.danger'),
        action: () => {
          this.controller.deleteFocusRecord(targetId);
          if (this.onClose) {
            this.onClose();
          }
        }
      }
    });
  }

  @Builder
  durationPresetButton(mins: number) {
    Button(`${mins}分`)
      .fontColor(this.durationMinutes === mins ? '#FFFFFF' : $r('app.color.text_secondary'))
      .backgroundColor(this.durationMinutes === mins ? $r('app.color.accent_focus_fill') : $r('app.color.surface_pill'))
      .animation({ duration: 160, curve: Curve.FastOutSlowIn })
      .layoutWeight(1)
      .height(34)
      .fontSize(12)
      .fontWeight(this.durationMinutes === mins ? FontWeight.Medium : FontWeight.Regular)
      .borderRadius(17)
      .padding({ left: 4, right: 4 })
      .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
      .onClick(() => {
        this.durationMinutes = mins;
      })
  }

  build() {
    Column() {
      Row({ space: 12 }) {
        Column({ space: 3 }) {
          Text('编辑时光记录')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
          if (this.record) {
            Text(`${this.record.dateKey} · ${formatTimeHM(this.record.startedAt)}–${formatTimeHM(this.record.completedAt)} · ${getPlantSpeciesMeta(this.record.plantId).name}`)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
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
        bottom: 10
      })

      Scroll() {
        Column({ space: 16 }) {
          // Duration Adjuster
          Column({ space: 10 }) {
            Row() {
              Text('专注时长')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
              Blank()
              Text(`${this.durationMinutes} 分钟`)
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.accent_focus'))
                .fontFeature('"tnum" 1')
            }
            .width('100%')

            Row({ space: 8 }) {
              this.durationPresetButton(15)
              this.durationPresetButton(25)
              this.durationPresetButton(45)
              this.durationPresetButton(60)
            }
            .width('100%')

            Row({ space: 10 }) {
              Button('-5分')
                .height(36)
                .layoutWeight(1)
                .fontSize(13)
                .fontColor($r('app.color.text_primary'))
                .backgroundColor($r('app.color.surface_pill'))
                .borderRadius(18)
                .enabled(this.durationMinutes > 1)
                .opacity(this.durationMinutes > 1 ? 1.0 : 0.45)
                .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                .onClick(() => {
                  this.durationMinutes = Math.max(1, this.durationMinutes - 5);
                })

              Button('+5分')
                .height(36)
                .layoutWeight(1)
                .fontSize(13)
                .fontColor($r('app.color.text_primary'))
                .backgroundColor($r('app.color.surface_pill'))
                .borderRadius(18)
                .enabled(this.durationMinutes < 240)
                .opacity(this.durationMinutes < 240 ? 1.0 : 0.45)
                .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                .onClick(() => {
                  this.durationMinutes = Math.min(240, this.durationMinutes + 5);
                })
            }
            .width('100%')
          }
          .width('100%')
          .padding(14)
          .borderRadius(18)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })

          // Tag Picker
          Column({ space: 8 }) {
            Text('专注标签')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
              ForEach(this.getTags(), (tag: FocusTag) => {
                Button(tag.label)
                  .fontColor(this.selectedTagId === tag.id ? '#FFFFFF' : $r('app.color.text_primary'))
                  .backgroundColor(this.selectedTagId === tag.id ? tag.color : $r('app.color.surface_pill'))
                  .animation({ duration: 160, curve: Curve.FastOutSlowIn })
                  .height(34)
                  .fontSize(12)
                  .fontWeight(this.selectedTagId === tag.id ? FontWeight.Medium : FontWeight.Regular)
                  .borderRadius(17)
                  .padding({ left: 13, right: 13 })
                  .margin({ right: 8, bottom: 8 })
                  .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                  .onClick(() => {
                    this.selectedTagId = tag.id;
                  })
              }, (tag: FocusTag) => `${tag.id}_${tag.label}`)
            }
            .width('100%')
          }
          .width('100%')

          // Note Input
          Column({ space: 6 }) {
            Text('时光备注（可选）')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            TextInput({ placeholder: '记录这段专注的小收获...', text: this.noteInput })
              .width('100%')
              .height(44)
              .maxLength(120)
              .fontSize(14)
              .fontColor($r('app.color.text_primary'))
              .placeholderColor($r('app.color.text_tertiary'))
              .backgroundColor($r('app.color.surface_card_solid'))
              .border({ width: 0.5, color: $r('app.color.border_hairline') })
              .borderRadius(14)
              .padding({ left: 14, right: 14 })
              .onChange((val: string) => {
                this.noteInput = val;
              })
          }
          .width('100%')

          Button('删除此条记录')
            .width('100%')
            .height(42)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.danger'))
            .backgroundColor($r('app.color.danger_soft'))
            .borderRadius(18)
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
            .onClick(() => {
              this.handleDelete();
            })
        }
        .width('100%')
        .padding({
          left: Math.max(18, this.leftSafeVp + 10),
          right: Math.max(18, this.rightSafeVp + 10),
          top: 6,
          bottom: 18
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

        Button('保存修改')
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
