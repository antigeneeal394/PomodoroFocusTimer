import {
  CATEGORY_COLOR_PALETTE,
  CategoryMeta,
  cloneSubtasks,
  FocusTask,
  normalizePriority,
  PRIORITY_LIST,
  PriorityMeta,
  TaskCategory,
  TaskPriority,
  TaskSubtask
} from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct TaskEditorSheet {
  editingTask: FocusTask | null = null;
  defaultCategory: string = TaskCategory.WORK;
  onClose?: () => void;

  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;

  @State titleInput: string = '';
  @State noteInput: string = '';
  @State selectedCategory: string = TaskCategory.WORK;
  @State selectedPriority: TaskPriority = TaskPriority.MEDIUM;
  @State estimatedPomodoros: number = 2;
  @State isDailyRepeat: boolean = false;
  @State subtasks: TaskSubtask[] = [];
  @State newSubtaskInput: string = '';

  // Inline quick-add category inside editor (avoids nested bindSheet stacking issues)
  @State showQuickAddCategory: boolean = false;
  @State newCategoryName: string = '';
  @State newCategoryColor: string = CATEGORY_COLOR_PALETTE[5];
  @State categoryErrorTip: string = '';

  private controller: PomodoroController = PomodoroController.getInstance();

  aboutToAppear(): void {
    const cats = this.controller.getCategories();
    const fallbackId = cats.length > 0 ? cats[0].id : TaskCategory.WORK;
    if (this.editingTask) {
      this.titleInput = this.editingTask.title;
      this.noteInput = this.editingTask.note;
      this.selectedCategory = this.editingTask.category || fallbackId;
      this.selectedPriority = normalizePriority(this.editingTask.priority);
      this.estimatedPomodoros = this.editingTask.estimatedPomodoros;
      this.isDailyRepeat = this.editingTask.isDailyRepeat === true;
      this.subtasks = cloneSubtasks(this.editingTask.subtasks);
    } else {
      const validDefault = cats.some((c: CategoryMeta) => c.id === this.defaultCategory);
      this.selectedCategory = validDefault ? this.defaultCategory : fallbackId;
      this.selectedPriority = TaskPriority.MEDIUM;
      this.isDailyRepeat = false;
      this.subtasks = [];
    }
  }

  private getCategories(): CategoryMeta[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getCategories() : [];
  }

  private handleAddSubtask(): void {
    const trimmed = this.newSubtaskInput.trim();
    if (!trimmed || this.subtasks.length >= 12) {
      return;
    }
    const item: TaskSubtask = {
      id: `sub_${Date.now()}_${this.subtasks.length}`,
      title: trimmed.length > 50 ? trimmed.substring(0, 50) : trimmed,
      done: false
    };
    this.subtasks = this.subtasks.concat([item]);
    this.newSubtaskInput = '';
    try {
      this.getUIContext().getFocusController().clearFocus();
    } catch (err) {
      // Ignore in previewer
    }
  }

  private handleToggleSubtask(subId: string): void {
    const next: TaskSubtask[] = [];
    for (let i = 0; i < this.subtasks.length; i++) {
      const s = this.subtasks[i];
      next.push({
        id: s.id,
        title: s.title,
        done: s.id === subId ? !s.done : s.done
      });
    }
    this.subtasks = next;
  }

  private handleRemoveSubtask(subId: string): void {
    this.subtasks = this.subtasks.filter((s: TaskSubtask) => s.id !== subId);
  }

  private handleQuickAddCategory(): void {
    const trimmed = this.newCategoryName.trim();
    if (!trimmed) {
      this.categoryErrorTip = '请输入新分类名称';
      return;
    }
    const created = this.controller.addCategory(trimmed, this.newCategoryColor);
    if (!created) {
      this.categoryErrorTip = `分类「${trimmed}」已存在`;
      return;
    }
    this.selectedCategory = created.id;
    this.newCategoryName = '';
    this.categoryErrorTip = '';
    this.showQuickAddCategory = false;
  }

  private handleSave(): void {
    const trimmed = this.titleInput.trim();
    if (!trimmed) {
      return;
    }
    if (this.editingTask) {
      this.controller.updateTask(
        this.editingTask.id,
        trimmed,
        this.noteInput,
        this.selectedCategory,
        this.estimatedPomodoros,
        this.isDailyRepeat,
        this.selectedPriority,
        this.subtasks
      );
    } else {
      this.controller.addTask(
        trimmed,
        this.noteInput,
        this.selectedCategory,
        this.estimatedPomodoros,
        this.isDailyRepeat,
        this.selectedPriority,
        this.subtasks
      );
    }
    if (this.onClose) {
      this.onClose();
    }
  }

  build() {
    Column() {
      // Sticky Top Header
      Row() {
        Text(this.editingTask ? '编辑任务' : '新建专注任务')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Button('取消')
          .height(34)
          .fontSize(14)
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

      // Scrollable Form Body (constrained via layoutWeight(1) so scrolling ALWAYS works in any sheet detent!)
      Scroll() {
        Column({ space: 16 }) {
          // Title input
          Column({ space: 6 }) {
            Text('任务名称')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
            TextInput({ placeholder: '例如：撰写方案文档、复习高数第三章', text: this.titleInput })
              .height(46)
              .maxLength(60)
              .fontSize(15)
              .fontColor($r('app.color.text_primary'))
              .placeholderColor($r('app.color.text_tertiary'))
              .backgroundColor($r('app.color.surface_card_solid'))
              .border({ width: 0.5, color: $r('app.color.border_hairline') })
              .borderRadius(14)
              .padding({ left: 14, right: 14 })
              .onChange((val: string) => {
                this.titleInput = val;
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          // Note input
          Column({ space: 6 }) {
            Text('备注（可选）')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
            TextInput({ placeholder: '记录关键目标或拆解步骤', text: this.noteInput })
              .height(44)
              .maxLength(200)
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
          .alignItems(HorizontalAlign.Start)

          // Subtasks Checklist (Optional, up to 12 items)
          Column({ space: 8 }) {
            Row() {
              Text('子步骤清单（可选）')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
              Blank()
              Text(`${this.subtasks.length}/12`)
                .fontSize(11)
                .fontColor($r('app.color.text_tertiary'))
                .fontFeature('"tnum" 1')
            }
            .width('100%')

            if (this.subtasks.length > 0) {
              Column({ space: 6 }) {
                ForEach(this.subtasks, (sub: TaskSubtask) => {
                  Row({ space: 8 }) {
                    Stack({ alignContent: Alignment.Center }) {
                      Column()
                        .width(18)
                        .height(18)
                        .borderRadius(9)
                        .backgroundColor(sub.done ? $r('app.color.accent_break_fill') : Color.Transparent)
                        .border({
                          width: 1.5,
                          color: sub.done ? $r('app.color.accent_break_fill') : $r('app.color.text_tertiary')
                        })
                      if (sub.done) {
                        Image($r('app.media.ic_check'))
                          .width(10)
                          .height(10)
                          .fillColor('#FFFFFF')
                      }
                    }
                    .width(40)
                    .height(40)
                    .accessibilityGroup(true)
                    .accessibilityText(sub.done ? `取消完成步骤 ${sub.title}` : `完成步骤 ${sub.title}`)
                    .onClick(() => {
                      this.handleToggleSubtask(sub.id);
                    })

                    Text(sub.title)
                      .fontSize(14)
                      .fontColor(sub.done ? $r('app.color.text_tertiary') : $r('app.color.text_primary'))
                      .decoration({ type: sub.done ? TextDecorationType.LineThrough : TextDecorationType.None })
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .layoutWeight(1)
                      .onClick(() => {
                        this.handleToggleSubtask(sub.id);
                      })

                    Button('×')
                      .width(30)
                      .height(30)
                      .padding(0)
                      .fontSize(15)
                      .fontColor($r('app.color.text_secondary'))
                      .backgroundColor($r('app.color.surface_pill'))
                      .borderRadius(15)
                      .responseRegion({ x: -5, y: -5, width: 40, height: 40 })
                      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.90 })
                      .accessibilityText(`移除步骤 ${sub.title}`)
                      .onClick(() => {
                        this.getUIContext().animateTo({ duration: 180, curve: Curve.FastOutSlowIn }, () => {
                          this.handleRemoveSubtask(sub.id);
                        });
                      })
                  }
                  .width('100%')
                  .padding({ left: 4, right: 8, top: 2, bottom: 2 })
                  .borderRadius(12)
                  .backgroundColor($r('app.color.surface_card_solid'))
                  .border({ width: 0.5, color: $r('app.color.border_hairline') })
                }, (sub: TaskSubtask) => `${sub.id}_${sub.done}_${sub.title}`)
              }
              .width('100%')
            }

            if (this.subtasks.length < 12) {
              Row({ space: 8 }) {
                TextInput({ placeholder: '添加一个子步骤，回车即创建...', text: this.newSubtaskInput })
                  .layoutWeight(1)
                  .height(40)
                  .maxLength(50)
                  .fontSize(13)
                  .fontColor($r('app.color.text_primary'))
                  .placeholderColor($r('app.color.text_tertiary'))
                  .backgroundColor($r('app.color.surface_card_solid'))
                  .border({ width: 0.5, color: $r('app.color.border_hairline') })
                  .borderRadius(12)
                  .padding({ left: 12, right: 12 })
                  .enterKeyType(EnterKeyType.Done)
                  .onChange((val: string) => {
                    this.newSubtaskInput = val;
                  })
                  .onSubmit(() => {
                    this.handleAddSubtask();
                  })

                Button('添加')
                  .fontColor(this.newSubtaskInput.trim().length > 0 ? '#FFFFFF' : $r('app.color.text_tertiary'))
                  .backgroundColor(this.newSubtaskInput.trim().length > 0
                    ? $r('app.color.accent_countup_fill')
                    : $r('app.color.surface_pill'))
                  .animation({ duration: 160, curve: Curve.FastOutSlowIn })
                  .height(40)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .borderRadius(12)
                  .padding({ left: 14, right: 14 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                  .enabled(this.newSubtaskInput.trim().length > 0)
                  .onClick(() => {
                    this.getUIContext().animateTo({ duration: 180, curve: Curve.FastOutSlowIn }, () => {
                      this.handleAddSubtask();
                    });
                  })
              }
              .width('100%')
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          // Dynamic Category Chips + Inline Quick-Add
          Column({ space: 8 }) {
            Row() {
              Text('任务分类')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
              Blank()
              Button(this.showQuickAddCategory ? '收起新建' : '+ 新建分类')
                .height(32)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.accent_countup'))
                .backgroundColor($r('app.color.accent_countup_soft'))
                .borderRadius(16)
                .padding({ left: 12, right: 12 })
                .responseRegion({ x: 0, y: -4, width: '100%', height: 40 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                .onClick(() => {
                  this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                    this.showQuickAddCategory = !this.showQuickAddCategory;
                    this.categoryErrorTip = '';
                  });
                })
            }
            .width('100%')

            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
              ForEach(this.getCategories(), (cat: CategoryMeta) => {
                Button() {
                  Row({ space: 5 }) {
                    Column()
                      .width(7)
                      .height(7)
                      .borderRadius(4)
                      .backgroundColor(this.selectedCategory === cat.id ? '#FFFFFF' : cat.color)
                    Text(cat.label)
                      .fontSize(13)
                      .fontWeight(this.selectedCategory === cat.id ? FontWeight.Medium : FontWeight.Regular)
                      .fontColor(this.selectedCategory === cat.id ? '#FFFFFF' : $r('app.color.text_primary'))
                      .maxLines(1)
                  }
                }
                .backgroundColor(this.selectedCategory === cat.id ? cat.color : $r('app.color.surface_pill'))
                .border({
                  width: 0.5,
                  color: this.selectedCategory === cat.id ? cat.color : $r('app.color.border_hairline')
                })
                .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                .height(34)
                .borderRadius(17)
                .padding({ left: 12, right: 14 })
                .margin({ right: 8, bottom: 8 })
                .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                .onClick(() => {
                  this.selectedCategory = cat.id;
                })
              }, (cat: CategoryMeta) => `${cat.id}_${cat.label}_${cat.color}`)
            }
            .width('100%')

            if (this.showQuickAddCategory) {
              Column({ space: 10 }) {
                Row({ space: 8 }) {
                  TextInput({ placeholder: '新分类名称（最多 10 字）', text: this.newCategoryName })
                    .layoutWeight(1)
                    .height(40)
                    .maxLength(10)
                    .fontSize(13)
                    .fontColor($r('app.color.text_primary'))
                    .placeholderColor($r('app.color.text_tertiary'))
                    .backgroundColor($r('app.color.surface_pill'))
                    .borderRadius(12)
                    .padding({ left: 12, right: 12 })
                    .onChange((val: string) => {
                      this.newCategoryName = val;
                      this.categoryErrorTip = '';
                    })

                  Button('添加')
                    .height(40)
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.newCategoryName.trim().length > 0 ? '#FFFFFF' : $r('app.color.text_tertiary'))
                    .backgroundColor(this.newCategoryName.trim().length > 0 ? this.newCategoryColor : $r('app.color.surface_pill'))
                    .borderRadius(12)
                    .padding({ left: 14, right: 14 })
                    .enabled(this.newCategoryName.trim().length > 0)
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                    .onClick(() => {
                      this.handleQuickAddCategory();
                    })
                }
                .width('100%')

                Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
                  ForEach(CATEGORY_COLOR_PALETTE, (hex: string) => {
                    Stack({ alignContent: Alignment.Center }) {
                      Column()
                        .backgroundColor(hex)
                        .border({
                          width: this.newCategoryColor === hex ? 2 : 0,
                          color: $r('app.color.text_primary')
                        })
                        .animation({ duration: 160, curve: Curve.FastOutSlowIn })
                        .width(26)
                        .height(26)
                        .borderRadius(13)
                      if (this.newCategoryColor === hex) {
                        Image($r('app.media.ic_check'))
                          .width(12)
                          .height(12)
                          .fillColor('#FFFFFF')
                      }
                    }
                    .width(40)
                    .height(40)
                    .margin({ right: 4, bottom: 4 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
                    .accessibilityText(`选择标签颜色 ${hex}`)
                    .onClick(() => {
                      this.newCategoryColor = hex;
                    })
                  }, (hex: string) => `q_${hex}`)
                }
                .width('100%')

                if (this.categoryErrorTip.length > 0) {
                  Text(this.categoryErrorTip)
                    .fontSize(12)
                    .fontColor($r('app.color.danger'))
                    .width('100%')
                }
              }
              .width('100%')
              .padding(12)
              .borderRadius(16)
              .backgroundColor($r('app.color.surface_card_solid'))
              .border({ width: 0.5, color: $r('app.color.border_hairline') })
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          // Priority Picker
          Column({ space: 8 }) {
            Text('任务优先级')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            Row({ space: 8 }) {
              ForEach(PRIORITY_LIST, (meta: PriorityMeta) => {
                Button(meta.label)
                  .fontColor(this.selectedPriority === meta.id ? '#FFFFFF' : $r('app.color.text_primary'))
                  .backgroundColor(this.selectedPriority === meta.id
                    ? (meta.id === TaskPriority.HIGH
                      ? $r('app.color.accent_focus_fill')
                      : (meta.id === TaskPriority.MEDIUM ? $r('app.color.accent_countup_fill') : $r('app.color.accent_break_fill')))
                    : $r('app.color.surface_pill'))
                  .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                  .layoutWeight(1)
                  .height(36)
                  .fontSize(13)
                  .fontWeight(this.selectedPriority === meta.id ? FontWeight.Medium : FontWeight.Regular)
                  .borderRadius(18)
                  .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                  .onClick(() => {
                    this.selectedPriority = meta.id;
                  })
              }, (meta: PriorityMeta) => `prio_${meta.id}`)
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          // Estimated Pomodoros Stepper
          Row() {
            Column({ space: 2 }) {
              Text('预计番茄数')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text(`约 ${this.estimatedPomodoros * this.controller.getSettings().focusMinutes} 分钟专注时长`)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Row({ space: 12 }) {
              Button('-')
                .width(40)
                .height(40)
                .padding(0)
                .fontSize(18)
                .fontColor($r('app.color.text_primary'))
                .backgroundColor($r('app.color.surface_pill'))
                .borderRadius(20)
                .enabled(this.estimatedPomodoros > 1)
                .opacity(this.estimatedPomodoros > 1 ? 1.0 : 0.4)
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.90 })
                .accessibilityText('减少预计番茄数')
                .onClick(() => {
                  if (this.estimatedPomodoros > 1) {
                    this.estimatedPomodoros -= 1;
                  }
                })

              Text(`${this.estimatedPomodoros}`)
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
                .fontFeature('"tnum" 1')
                .width(28)
                .textAlign(TextAlign.Center)

              Button('+')
                .width(40)
                .height(40)
                .padding(0)
                .fontSize(18)
                .fontColor($r('app.color.text_primary'))
                .backgroundColor($r('app.color.surface_pill'))
                .borderRadius(20)
                .enabled(this.estimatedPomodoros < 16)
                .opacity(this.estimatedPomodoros < 16 ? 1.0 : 0.4)
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.90 })
                .accessibilityText('增加预计番茄数')
                .onClick(() => {
                  if (this.estimatedPomodoros < 16) {
                    this.estimatedPomodoros += 1;
                  }
                })
            }
          }
          .width('100%')
          .padding(14)
          .borderRadius(16)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })

          // Daily Repeat Toggle Card
          Row({ space: 10 }) {
            Stack({ alignContent: Alignment.Center }) {
              Column()
                .backgroundColor(this.isDailyRepeat ? $r('app.color.accent_break_soft') : $r('app.color.surface_pill'))
                .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                .width(34)
                .height(34)
                .borderRadius(17)
              Image($r('app.media.ic_repeat'))
                .width(16)
                .height(16)
                .fillColor(this.isDailyRepeat ? $r('app.color.accent_break') : $r('app.color.text_tertiary'))
            }

            Column({ space: 2 }) {
              Text('每日重复任务')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text('每天自动重置打卡进度，适合背单词、晨读等习惯')
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Toggle({ type: ToggleType.Switch, isOn: this.isDailyRepeat })
              .selectedColor($r('app.color.accent_break_fill'))
              .onChange((val: boolean) => {
                this.isDailyRepeat = val;
              })
          }
          .width('100%')
          .padding(14)
          .borderRadius(16)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 4, bottom: 18 })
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

      // Sticky Bottom Action Footer (always accessible above gesture bar!)
      Column() {
        Divider()
          .color($r('app.color.divider_subtle'))
          .strokeWidth(0.5)

        Button(this.editingTask ? '保存修改' : '添加任务')
          .fontColor(this.titleInput.trim().length > 0 ? '#FFFFFF' : $r('app.color.text_tertiary'))
          .backgroundColor(this.titleInput.trim().length > 0 ? $r('app.color.accent_focus_fill') : $r('app.color.surface_pill'))
          .animation({ duration: 160, curve: Curve.FastOutSlowIn })
          .width('100%')
          .height(48)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .borderRadius(24)
          .enabled(this.titleInput.trim().length > 0)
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
