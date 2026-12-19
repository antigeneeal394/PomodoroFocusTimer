import { FocusTask, getCategoryMeta } from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { TaskEditorSheet } from '../components/TaskEditorSheet';

@Component
export struct TasksTabContent {
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.ACTIVE_TASK_ID) activeTaskId: string = '';
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;

  @State showCompleted: boolean = false;
  @State showEditorSheet: boolean = false;
  @State editingTask: FocusTask | null = null;

  private controller: PomodoroController = PomodoroController.getInstance();

  private getFilteredTasks(): FocusTask[] {
    const _v = this.dataVersion;
    const all = this.controller.getTasks();
    if (_v < 0) {
      return [];
    }
    return all.filter((t: FocusTask) => this.showCompleted ? t.isCompleted : !t.isCompleted);
  }

  private getActiveCount(): number {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getTasks().filter((t: FocusTask) => !t.isCompleted).length : 0;
  }

  private getCompletedCount(): number {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getTasks().filter((t: FocusTask) => t.isCompleted).length : 0;
  }

  private getProgressDotIndices(count: number): number[] {
    const safe = Math.min(8, Math.max(1, count));
    const arr: number[] = [];
    for (let i = 0; i < safe; i++) {
      arr.push(i);
    }
    return arr;
  }

  @Builder
  editorSheetBuilder() {
    TaskEditorSheet({
      editingTask: this.editingTask,
      onClose: () => {
        this.showEditorSheet = false;
        this.editingTask = null;
      }
    })
  }

  @Builder
  swipeDeleteBuilder(taskId: string) {
    Row() {
      Button() {
        Image($r('app.media.ic_trash'))
          .width(20)
          .height(20)
          .fillColor('#FFFFFF')
      }
      .width(52)
      .height(52)
      .backgroundColor($r('app.color.danger'))
      .borderRadius(16)
      .onClick(() => {
        this.controller.deleteTask(taskId);
      })
    }
    .height('100%')
    .padding({ left: 10 })
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Column({ space: 16 }) {
      // Header
      Row() {
        Column({ space: 3 }) {
          Text('任务清单')
            .fontSize(26)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text(`进行中 ${this.getActiveCount()} 项 · 已完成 ${this.getCompletedCount()} 项`)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Button() {
          Row({ space: 5 }) {
            Image($r('app.media.ic_add'))
              .width(16)
              .height(16)
              .fillColor('#FFFFFF')
            Text('新建')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
          }
        }
        .height(38)
        .padding({ left: 14, right: 16 })
        .borderRadius(19)
        .backgroundColor($r('app.color.accent_focus'))
        .onClick(() => {
          this.editingTask = null;
          this.showEditorSheet = true;
        })
        .bindSheet($$this.showEditorSheet, this.editorSheetBuilder(), {
          detents: [SheetSize.MEDIUM, SheetSize.LARGE],
          backgroundColor: $r('app.color.page_bg'),
          blurStyle: BlurStyle.Thick,
          showClose: false,
          onDisappear: () => {
            this.editingTask = null;
          }
        })
      }
      .width('100%')
      .padding({ top: this.topSafeVp + 8, left: 20, right: 20 })

      // Filter segmented capsule
      Row() {
        Row({ space: 4 }) {
          Button(`进行中 (${this.getActiveCount()})`)
            .layoutWeight(1)
            .height(36)
            .fontSize(14)
            .fontWeight(!this.showCompleted ? FontWeight.Medium : FontWeight.Regular)
            .fontColor(!this.showCompleted ? $r('app.color.text_primary') : $r('app.color.text_secondary'))
            .backgroundColor(!this.showCompleted ? $r('app.color.surface_card_solid') : Color.Transparent)
            .borderRadius(18)
            .onClick(() => {
              this.showCompleted = false;
            })

          Button(`已完成 (${this.getCompletedCount()})`)
            .layoutWeight(1)
            .height(36)
            .fontSize(14)
            .fontWeight(this.showCompleted ? FontWeight.Medium : FontWeight.Regular)
            .fontColor(this.showCompleted ? $r('app.color.text_primary') : $r('app.color.text_secondary'))
            .backgroundColor(this.showCompleted ? $r('app.color.surface_card_solid') : Color.Transparent)
            .borderRadius(18)
            .onClick(() => {
              this.showCompleted = true;
            })
        }
        .width('100%')
        .padding(4)
        .borderRadius(22)
        .backgroundColor($r('app.color.surface_pill'))
      }
      .width('100%')
      .padding({ left: 20, right: 20 })

      // Task List
      if (this.getFilteredTasks().length === 0) {
        Column({ space: 12 }) {
          Stack({ alignContent: Alignment.Center }) {
            Column()
              .width(68)
              .height(68)
              .borderRadius(34)
              .backgroundColor($r('app.color.surface_pill'))
            Image($r('app.media.ic_tasks'))
              .width(30)
              .height(30)
              .fillColor($r('app.color.text_tertiary'))
          }
          Text(this.showCompleted ? '还没有已完成的任务' : '清单空空如也')
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text(this.showCompleted ? '专注完成任务后点击勾选即可归档到这里' : '点击右上角“新建”，规划下一个专注目标')
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding({ bottom: 100 })
      } else {
        List({ space: 12 }) {
          ForEach(this.getFilteredTasks(), (task: FocusTask) => {
            ListItem() {
              Row({ space: 6 }) {
                // Completion check circle with generous 40x40 touch target
                Stack({ alignContent: Alignment.Center }) {
                  Column()
                    .width(22)
                    .height(22)
                    .borderRadius(11)
                    .backgroundColor(task.isCompleted ? getCategoryMeta(task.category).color : Color.Transparent)
                    .border({
                      width: 1.8,
                      color: task.isCompleted ? getCategoryMeta(task.category).color : $r('app.color.text_tertiary')
                    })

                  if (task.isCompleted) {
                    Image($r('app.media.ic_check'))
                      .width(12)
                      .height(12)
                      .fillColor('#FFFFFF')
                  }
                }
                .width(40)
                .height(40)
                .onClick(() => {
                  this.controller.toggleTaskCompleted(task.id);
                })

                // Task body (full vertical hit region for editing)
                Column({ space: 5 }) {
                  Row({ space: 8 }) {
                    Text(task.title)
                      .fontSize(15)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(task.isCompleted ? $r('app.color.text_tertiary') : $r('app.color.text_primary'))
                      .decoration({ type: task.isCompleted ? TextDecorationType.LineThrough : TextDecorationType.None })
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .layoutWeight(1)

                    if (this.activeTaskId === task.id && !task.isCompleted) {
                      Text('当前专注')
                        .fontSize(10)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.accent_focus'))
                        .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                        .borderRadius(8)
                        .backgroundColor($r('app.color.accent_focus_soft'))
                    }
                  }
                  .width('100%')

                  if (task.note) {
                    Text(task.note)
                      .fontSize(12)
                      .fontColor($r('app.color.text_secondary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }

                  Row({ space: 10 }) {
                    // Category badge
                    Text(getCategoryMeta(task.category).label)
                      .fontSize(11)
                      .fontColor(getCategoryMeta(task.category).color)
                      .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                      .borderRadius(8)
                      .backgroundColor(getCategoryMeta(task.category).softBg)

                    // Mini pomodoro progress dots
                    Row({ space: 4 }) {
                      ForEach(this.getProgressDotIndices(task.estimatedPomodoros), (dotIdx: number) => {
                        Column()
                          .width(6)
                          .height(6)
                          .borderRadius(3)
                          .backgroundColor(dotIdx < task.completedPomodoros
                            ? getCategoryMeta(task.category).color
                            : $r('app.color.ring_track'))
                      }, (dotIdx: number) => `${task.id}_dot_${dotIdx}`)
                    }

                    Text(`${task.completedPomodoros}/${task.estimatedPomodoros} 番茄`)
                      .fontSize(11)
                      .fontColor($r('app.color.text_secondary'))
                      .fontFeature('"tnum" 1')
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                .padding({ top: 14, bottom: 14, right: 6 })
                .onClick(() => {
                  this.editingTask = task;
                  this.showEditorSheet = true;
                })

                // Quick start focus button for active tasks
                if (!task.isCompleted) {
                  Button({ type: ButtonType.Circle }) {
                    Image($r('app.media.ic_play'))
                      .width(16)
                      .height(16)
                      .fillColor(getCategoryMeta(task.category).color)
                  }
                  .width(40)
                  .height(40)
                  .backgroundColor(getCategoryMeta(task.category).softBg)
                  .onClick(() => {
                    this.controller.startFocusForTask(task.id);
                  })
                }
              }
              .width('100%')
              .padding({ left: 8, right: 12 })
              .borderRadius(20)
              .backgroundColor($r('app.color.surface_card'))
              .backgroundBlurStyle(BlurStyle.Thin)
              .border({
                width: this.activeTaskId === task.id && !task.isCompleted ? 1.2 : 0.5,
                color: this.activeTaskId === task.id && !task.isCompleted
                  ? $r('app.color.accent_focus')
                  : $r('app.color.border_hairline')
              })
            }
            .swipeAction({ end: this.swipeDeleteBuilder(task.id) })
          }, (task: FocusTask) => `${task.id}_${task.title}_${task.completedPomodoros}_${task.isCompleted}_${this.activeTaskId}`)
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 20, right: 20 })
        .contentEndOffset(96 + this.bottomSafeVp)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
  }
}
