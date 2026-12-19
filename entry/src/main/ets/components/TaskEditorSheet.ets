import { CATEGORY_LIST, CategoryMeta, FocusTask, TaskCategory } from '../model/PomodoroModels';
import { PomodoroController } from '../viewmodel/PomodoroController';

@Component
export struct TaskEditorSheet {
  editingTask: FocusTask | null = null;
  defaultCategory: TaskCategory = TaskCategory.WORK;
  onClose?: () => void;

  @State titleInput: string = '';
  @State noteInput: string = '';
  @State selectedCategory: TaskCategory = TaskCategory.WORK;
  @State estimatedPomodoros: number = 2;
  @State isDailyRepeat: boolean = false;

  private controller: PomodoroController = PomodoroController.getInstance();

  aboutToAppear(): void {
    if (this.editingTask) {
      this.titleInput = this.editingTask.title;
      this.noteInput = this.editingTask.note;
      this.selectedCategory = this.editingTask.category;
      this.estimatedPomodoros = this.editingTask.estimatedPomodoros;
      this.isDailyRepeat = this.editingTask.isDailyRepeat === true;
    } else {
      this.selectedCategory = this.defaultCategory;
      this.isDailyRepeat = false;
    }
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
        this.isDailyRepeat
      );
    } else {
      this.controller.addTask(
        trimmed,
        this.noteInput,
        this.selectedCategory,
        this.estimatedPomodoros,
        this.isDailyRepeat
      );
    }
    if (this.onClose) {
      this.onClose();
    }
  }

  build() {
    Scroll() {
      Column({ space: 18 }) {
        Row() {
          Text(this.editingTask ? '编辑任务' : '新建专注任务')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Blank()
          Button('取消')
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
            .backgroundColor(Color.Transparent)
            .onClick(() => {
              if (this.onClose) {
                this.onClose();
              }
            })
        }
        .width('100%')

        // Title input
        Column({ space: 6 }) {
          Text('任务名称')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_secondary'))
          TextInput({ placeholder: '例如：撰写方案文档、复习高数第三章', text: this.titleInput })
            .height(48)
            .fontSize(15)
            .fontColor($r('app.color.text_primary'))
            .placeholderColor($r('app.color.text_tertiary'))
            .backgroundColor($r('app.color.surface_card_solid'))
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
            .fontSize(14)
            .fontColor($r('app.color.text_primary'))
            .placeholderColor($r('app.color.text_tertiary'))
            .backgroundColor($r('app.color.surface_card_solid'))
            .borderRadius(14)
            .padding({ left: 14, right: 14 })
            .onChange((val: string) => {
              this.noteInput = val;
            })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        // Category chips
        Column({ space: 8 }) {
          Text('任务分类')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_secondary'))
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
            ForEach(CATEGORY_LIST, (cat: CategoryMeta) => {
              Button(cat.label)
                .height(34)
                .fontSize(13)
                .fontWeight(this.selectedCategory === cat.id ? FontWeight.Medium : FontWeight.Regular)
                .fontColor(this.selectedCategory === cat.id ? '#FFFFFF' : $r('app.color.text_secondary'))
                .backgroundColor(this.selectedCategory === cat.id ? cat.color : $r('app.color.surface_card_solid'))
                .borderRadius(17)
                .padding({ left: 16, right: 16 })
                .margin({ right: 8, bottom: 8 })
                .onClick(() => {
                  this.selectedCategory = cat.id;
                })
            }, (cat: CategoryMeta) => `${cat.id}_${this.selectedCategory === cat.id}`)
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

          Row({ space: 14 }) {
            Button('-')
              .width(36)
              .height(36)
              .padding(0)
              .fontSize(18)
              .fontColor($r('app.color.text_primary'))
              .backgroundColor($r('app.color.surface_pill'))
              .borderRadius(18)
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
              .width(36)
              .height(36)
              .padding(0)
              .fontSize(18)
              .fontColor($r('app.color.text_primary'))
              .backgroundColor($r('app.color.surface_pill'))
              .borderRadius(18)
              .onClick(() => {
                if (this.estimatedPomodoros < 12) {
                  this.estimatedPomodoros += 1;
                }
              })
          }
        }
        .width('100%')
        .padding(14)
        .borderRadius(16)
        .backgroundColor($r('app.color.surface_card_solid'))

        // Daily Repeat Toggle Card
        Row({ space: 10 }) {
          Stack({ alignContent: Alignment.Center }) {
            Column()
              .width(34)
              .height(34)
              .borderRadius(17)
              .backgroundColor(this.isDailyRepeat ? '#1F1A9E86' : $r('app.color.surface_pill'))
            Image($r('app.media.ic_repeat'))
              .width(16)
              .height(16)
              .fillColor(this.isDailyRepeat ? '#1A9E86' : $r('app.color.text_tertiary'))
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
            .selectedColor('#1A9E86')
            .onChange((val: boolean) => {
              this.isDailyRepeat = val;
            })
        }
        .width('100%')
        .padding(14)
        .borderRadius(16)
        .backgroundColor($r('app.color.surface_card_solid'))

        Button(this.editingTask ? '保存修改' : '添加任务')
          .width('100%')
          .height(48)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .backgroundColor(this.titleInput.trim().length > 0 ? $r('app.color.accent_focus') : $r('app.color.ring_track'))
          .borderRadius(24)
          .enabled(this.titleInput.trim().length > 0)
          .onClick(() => {
            this.handleSave();
          })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 12, bottom: 28 })
    }
    .width('100%')
    .scrollBar(BarState.Off)
  }
}
