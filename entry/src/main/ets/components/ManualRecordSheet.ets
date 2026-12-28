import {
  CategoryMeta,
  FocusMoodTag,
  FocusTask
} from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct ManualRecordSheet {
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  onClose?: () => void;

  @State selectedTaskId: string = '';
  @State selectedCategory: string = 'work';
  @State durationMinutes: number = 25;
  @State selectedMood: FocusMoodTag = FocusMoodTag.FLOW;
  @State noteInput: string = '';

  private controller: PomodoroController = PomodoroController.getInstance();

  aboutToAppear(): void {
    this.selectedCategory = this.controller.getDefaultCategoryId();
    const active = this.controller.getActiveTask();
    if (active && !active.isCompleted) {
      this.selectedTaskId = active.id;
      this.selectedCategory = active.category;
    }
  }

  private getCategories(): CategoryMeta[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getCategories() : [];
  }

  private getOpenTasks(): FocusTask[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getSortedTasks().filter((t: FocusTask) => !t.isCompleted) : [];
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
    this.controller.addManualFocusRecord(
      this.selectedTaskId,
      this.selectedCategory,
      this.durationMinutes,
      this.selectedMood,
      this.noteInput
    );
    if (this.onClose) {
      this.onClose();
    }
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
  moodChoiceButton(moodId: FocusMoodTag, label: string) {
    Button(label)
      .fontColor(this.selectedMood === moodId ? '#FFFFFF' : $r('app.color.text_primary'))
      .backgroundColor(this.selectedMood === moodId
        ? this.getMoodFillColor(moodId)
        : $r('app.color.surface_card_solid'))
      .border({
        width: 0.5,
        color: this.selectedMood === moodId
          ? this.getMoodFillColor(moodId)
          : $r('app.color.border_hairline')
      })
      .animation({ duration: 180, curve: Curve.FastOutSlowIn })
      .layoutWeight(1)
      .height(38)
      .fontSize(13)
      .fontWeight(this.selectedMood === moodId ? FontWeight.Medium : FontWeight.Regular)
      .borderRadius(19)
      .responseRegion({ x: 0, y: -1, width: '100%', height: 40 })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
      .onClick(() => {
        this.selectedMood = moodId;
      })
  }

  build() {
    Column() {
      // Sticky Header
      Row({ space: 12 }) {
        Column({ space: 3 }) {
          Text('补录离线专注')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text('把纸笔学习、阅读等线下沉浸时长计入今日统计与热力图')
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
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
          // Duration picker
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
              this.durationPresetButton(90)
            }
            .width('100%')

            Row({ space: 12 }) {
              Button('-5分')
                .height(36)
                .layoutWeight(1)
                .fontSize(13)
                .fontColor($r('app.color.text_primary'))
                .backgroundColor($r('app.color.surface_pill'))
                .borderRadius(18)
                .enabled(this.durationMinutes > 5)
                .opacity(this.durationMinutes > 5 ? 1.0 : 0.45)
                .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                .onClick(() => {
                  this.durationMinutes = Math.max(5, this.durationMinutes - 5);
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

          // Optional Task Association
          if (this.getOpenTasks().length > 0) {
            Column({ space: 8 }) {
              Text('关联任务（可选）')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')

              Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
                Button('不关联任务')
                  .fontColor(this.selectedTaskId === '' ? '#FFFFFF' : $r('app.color.text_secondary'))
                  .backgroundColor(this.selectedTaskId === ''
                    ? $r('app.color.accent_focus_fill')
                    : $r('app.color.surface_pill'))
                  .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                  .height(34)
                  .fontSize(12)
                  .fontWeight(this.selectedTaskId === '' ? FontWeight.Medium : FontWeight.Regular)
                  .borderRadius(17)
                  .padding({ left: 12, right: 12 })
                  .margin({ right: 8, bottom: 8 })
                  .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                  .onClick(() => {
                    this.getUIContext().animateTo({ duration: 180, curve: Curve.FastOutSlowIn }, () => {
                      this.selectedTaskId = '';
                    });
                  })

                ForEach(this.getOpenTasks().slice(0, 8), (task: FocusTask) => {
                  Button() {
                    Text(task.title)
                      .fontSize(12)
                      .fontWeight(this.selectedTaskId === task.id ? FontWeight.Medium : FontWeight.Regular)
                      .fontColor(this.selectedTaskId === task.id ? '#FFFFFF' : $r('app.color.text_primary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .fontColor(this.selectedTaskId === task.id ? '#FFFFFF' : $r('app.color.text_primary'))
                  .backgroundColor(this.selectedTaskId === task.id
                    ? $r('app.color.accent_focus_fill')
                    : $r('app.color.surface_pill'))
                  .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                  .height(34)
                  .borderRadius(17)
                  .padding({ left: 12, right: 12 })
                  .constraintSize({ maxWidth: 200 })
                  .margin({ right: 8, bottom: 8 })
                  .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                  .onClick(() => {
                    this.getUIContext().animateTo({ duration: 180, curve: Curve.FastOutSlowIn }, () => {
                      this.selectedTaskId = task.id;
                      this.selectedCategory = task.category;
                    });
                  })
                }, (task: FocusTask) => `${task.id}_${task.title}`)
              }
              .width('100%')
            }
            .width('100%')
          }

          // Category selector when no task bound
          if (this.selectedTaskId === '') {
            Column({ space: 8 }) {
              Text('专注分类')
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
          }

          // Focus mood selector
          Column({ space: 8 }) {
            Text('专注状态')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            Row({ space: 8 }) {
              this.moodChoiceButton(FocusMoodTag.FLOW, '心流沉浸')
              this.moodChoiceButton(FocusMoodTag.STEADY, '平稳完成')
              this.moodChoiceButton(FocusMoodTag.DISTRACTED, '略微走神')
            }
            .width('100%')
          }
          .width('100%')

          // Optional note
          Column({ space: 6 }) {
            Text('记录备注（可选）')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            TextInput({ placeholder: '例如：纸质书精读两章、图书馆手写笔记', text: this.noteInput })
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

      // Sticky Bottom Footer
      Column() {
        Divider()
          .color($r('app.color.divider_subtle'))
          .strokeWidth(0.5)

        Button(`计入 ${this.durationMinutes} 分钟专注记录`)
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
