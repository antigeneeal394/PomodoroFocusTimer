import {
  CategoryMeta,
  FocusMoodTag,
  FocusRecord,
  formatTimeHM,
  MOOD_LIST,
  MoodMeta,
  normalizeMoodTag
} from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct RecordEditorSheet {
  record: FocusRecord | null = null;
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  onClose?: () => void;

  @State durationMinutes: number = 25;
  @State selectedCategory: string = 'work';
  @State selectedMood: FocusMoodTag = FocusMoodTag.NONE;
  @State noteInput: string = '';

  private controller: PomodoroController = PomodoroController.getInstance();

  aboutToAppear(): void {
    if (this.record) {
      this.durationMinutes = Math.max(1, Math.min(180, this.record.durationMinutes));
      this.selectedCategory = this.record.category || this.controller.getDefaultCategoryId();
      this.selectedMood = normalizeMoodTag(this.record.moodTag);
      this.noteInput = this.record.reflectionNote ? this.record.reflectionNote : '';
    } else {
      this.selectedCategory = this.controller.getDefaultCategoryId();
    }
  }

  private getCategories(): CategoryMeta[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getCategories() : [];
  }

  private getMoodFillColor(moodId: FocusMoodTag): ResourceColor {
    if (moodId === FocusMoodTag.FLOW) {
      return $r('app.color.accent_break_fill');
    }
    if (moodId === FocusMoodTag.STEADY) {
      return $r('app.color.accent_countup_fill');
    }
    return $r('app.color.accent_focus_fill');
  }

  private handleSave(): void {
    if (!this.record) {
      return;
    }
    this.controller.updateFocusRecord(
      this.record.id,
      this.durationMinutes,
      this.selectedCategory,
      this.selectedMood,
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
    const targetTitle = this.record.taskTitle || '自由专注';
    const targetMins = this.record.durationMinutes;
    this.getUIContext().showAlertDialog({
      title: '删除专注记录',
      message: `确定删除「${targetTitle}」（${targetMins} 分钟）这条记录吗？统计时长和热力图将同步更新。`,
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
    Button(`${mins}m`)
      .fontColor(this.durationMinutes === mins ? '#FFFFFF' : $r('app.color.text_secondary'))
      .backgroundColor(this.durationMinutes === mins
        ? $r('app.color.accent_focus_fill')
        : $r('app.color.surface_pill'))
      .animation({ duration: 180, curve: Curve.FastOutSlowIn })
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

  @Builder
  moodOptionButton(mood: MoodMeta) {
    Button(mood.label)
      .fontColor(this.selectedMood === mood.id ? '#FFFFFF' : $r('app.color.text_primary'))
      .backgroundColor(this.selectedMood === mood.id
        ? this.getMoodFillColor(mood.id)
        : $r('app.color.surface_card_solid'))
      .border({
        width: 0.5,
        color: this.selectedMood === mood.id
          ? this.getMoodFillColor(mood.id)
          : $r('app.color.border_hairline')
      })
      .animation({ duration: 180, curve: Curve.FastOutSlowIn })
      .layoutWeight(1)
      .height(38)
      .fontSize(13)
      .fontWeight(this.selectedMood === mood.id ? FontWeight.Medium : FontWeight.Regular)
      .borderRadius(19)
      .responseRegion({ x: 0, y: -1, width: '100%', height: 40 })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
      .onClick(() => {
        this.selectedMood = mood.id;
      })
  }

  build() {
    Column() {
      // Sticky Header
      Row({ space: 12 }) {
        Column({ space: 3 }) {
          Text('专注记录详情')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          if (this.record) {
            Text(`${this.record.taskTitle} · ${this.record.dateKey} ${formatTimeHM(this.record.completedAt)}`)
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
      .padding({ left: 20, right: 20, top: 12, bottom: 10 })

      // Scrollable Body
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
                .enabled(this.durationMinutes < 180)
                .opacity(this.durationMinutes < 180 ? 1.0 : 0.45)
                .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                .onClick(() => {
                  this.durationMinutes = Math.min(180, this.durationMinutes + 5);
                })
            }
            .width('100%')
          }
          .width('100%')
          .padding(14)
          .borderRadius(18)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })

          // Category Picker
          Column({ space: 8 }) {
            Text('归属分类')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
              ForEach(this.getCategories(), (cat: CategoryMeta) => {
                Button(cat.label)
                  .fontColor(this.selectedCategory === cat.id ? '#FFFFFF' : $r('app.color.text_primary'))
                  .backgroundColor(this.selectedCategory === cat.id
                    ? $r('app.color.accent_focus_fill')
                    : $r('app.color.surface_pill'))
                  .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                  .height(34)
                  .fontSize(12)
                  .fontWeight(this.selectedCategory === cat.id ? FontWeight.Medium : FontWeight.Regular)
                  .borderRadius(17)
                  .padding({ left: 13, right: 13 })
                  .margin({ right: 8, bottom: 8 })
                  .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                  .onClick(() => {
                    this.selectedCategory = cat.id;
                  })
              }, (cat: CategoryMeta) => `${cat.id}_${cat.label}`)
            }
            .width('100%')
          }
          .width('100%')

          // Mood Tag Selector
          Column({ space: 8 }) {
            Row() {
              Text('专注状态')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
              Blank()
              if (this.selectedMood !== FocusMoodTag.NONE) {
                Button('清除标记')
                  .height(30)
                  .fontSize(11)
                  .fontColor($r('app.color.text_secondary'))
                  .backgroundColor($r('app.color.surface_pill'))
                  .borderRadius(15)
                  .padding({ left: 10, right: 10 })
                  .responseRegion({ x: 0, y: -5, width: '100%', height: 40 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.93 })
                  .onClick(() => {
                    this.selectedMood = FocusMoodTag.NONE;
                  })
              }
            }
            .width('100%')

            Row({ space: 8 }) {
              this.moodOptionButton(MOOD_LIST[0])
              this.moodOptionButton(MOOD_LIST[1])
              this.moodOptionButton(MOOD_LIST[2])
            }
            .width('100%')
          }
          .width('100%')

          // Reflection Note Input
          Column({ space: 6 }) {
            Text('复盘备注（可选）')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            TextInput({ placeholder: '补记本次专注收获或干扰来源...', text: this.noteInput })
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

          // Delete Record Action
          Button('删除此条专注记录')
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
        .padding({ left: 20, right: 20, top: 6, bottom: 18 })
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

      // Sticky Bottom Save Footer
      Column() {
        Divider()
          .color($r('app.color.divider_subtle'))
          .strokeWidth(0.5)

        Button('保存记录修改')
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
      .padding({ left: 20, right: 20, bottom: Math.max(18, this.bottomSafeVp + 8) })
    }
    .width('100%')
    .height('100%')
  }
}
