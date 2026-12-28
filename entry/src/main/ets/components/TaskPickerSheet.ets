import { CategoryMeta, FocusTask, normalizePriority, TaskPriority } from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct TaskPickerSheet {
  @StorageProp(StoreKeys.ACTIVE_TASK_ID) activeTaskId: string = '';
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  onClose?: () => void;

  private controller: PomodoroController = PomodoroController.getInstance();

  private getOpenTasks(): FocusTask[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getSortedTasks().filter((t: FocusTask) => !t.isCompleted) : [];
  }

  private getCategoryMeta(catId: string): CategoryMeta {
    return this.controller.getCategoryById(catId);
  }

  private closeSheet(): void {
    if (this.onClose) {
      this.onClose();
    }
  }

  build() {
    Column({ space: 14 }) {
      Row() {
        Column({ space: 2 }) {
          Text('选择当前专注任务')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text('完成番茄钟后将自动累计该任务的番茄数')
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button('关闭')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_secondary'))
          .backgroundColor($r('app.color.surface_pill'))
          .height(34)
          .padding({ left: 14, right: 14 })
          .borderRadius(17)
          .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
          .onClick(() => {
            this.closeSheet();
          })
      }
      .width('100%')

      List({ space: 10 }) {
        // Free focus option
        ListItem() {
          Row({ space: 12 }) {
            Column()
              .width(10)
              .height(10)
              .borderRadius(5)
              .backgroundColor($r('app.color.text_tertiary'))

            Column({ space: 2 }) {
              Text('自由专注（不绑定任务）')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text('仅记录本次专注时长与番茄数')
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            if (this.activeTaskId === '') {
              Image($r('app.media.ic_check'))
                .width(20)
                .height(20)
                .fillColor($r('app.color.accent_focus'))
            }
          }
          .width('100%')
          .padding(14)
          .borderRadius(16)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({
            width: this.activeTaskId === '' ? 1.5 : 0.5,
            color: this.activeTaskId === '' ? $r('app.color.accent_focus') : $r('app.color.border_hairline')
          })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
          .onClick(() => {
            this.controller.selectActiveTask('');
            this.closeSheet();
          })
        }

        ForEach(this.getOpenTasks(), (task: FocusTask) => {
          ListItem() {
            Row({ space: 12 }) {
              Column()
                .width(10)
                .height(10)
                .borderRadius(5)
                .backgroundColor(this.getCategoryMeta(task.category).color)

              Column({ space: 3 }) {
                Text(task.title)
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Row({ space: 8 }) {
                  if (normalizePriority(task.priority) === TaskPriority.HIGH) {
                    Text('高优先')
                      .fontSize(10)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.accent_warn'))
                      .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                      .borderRadius(6)
                      .backgroundColor($r('app.color.accent_warn_soft'))
                  }
                  Text(this.getCategoryMeta(task.category).label)
                    .fontSize(11)
                    .fontColor(this.getCategoryMeta(task.category).color)
                  if (task.isDailyRepeat) {
                    Text('每日')
                      .fontSize(10)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.accent_break'))
                      .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                      .borderRadius(6)
                      .backgroundColor($r('app.color.accent_break_soft'))
                  }
                  Text(`进度 ${task.completedPomodoros}/${task.estimatedPomodoros} 番茄`)
                    .fontSize(11)
                    .fontColor($r('app.color.text_secondary'))
                }
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              if (this.activeTaskId === task.id) {
                Image($r('app.media.ic_check'))
                  .width(20)
                  .height(20)
                  .fillColor($r('app.color.accent_focus'))
              }
            }
            .width('100%')
            .padding(14)
            .borderRadius(16)
            .backgroundColor($r('app.color.surface_card_solid'))
            .border({
              width: this.activeTaskId === task.id ? 1.5 : 0.5,
              color: this.activeTaskId === task.id ? $r('app.color.accent_focus') : $r('app.color.border_hairline')
            })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
            .onClick(() => {
              this.controller.selectActiveTask(task.id);
              this.closeSheet();
            })
          }
        }, (task: FocusTask) => `${task.id}_${task.title}_${task.completedPomodoros}_${task.estimatedPomodoros}_${task.category}_${task.priority}_${task.isDailyRepeat}`)
      }
      .width('100%')
      .layoutWeight(1)
      .cachedCount(4)
      .contentEndOffset(Math.max(18, this.bottomSafeVp + 8))
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring)
      .nestedScroll({
        scrollForward: NestedScrollMode.PARENT_FIRST,
        scrollBackward: NestedScrollMode.SELF_FIRST
      })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 20, right: 20, top: 12 })
  }
}
