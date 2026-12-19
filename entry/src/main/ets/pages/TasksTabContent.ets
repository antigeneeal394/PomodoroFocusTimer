import { CATEGORY_LIST, CategoryMeta, FocusTask, getCategoryMeta, TaskCategory } from '../model/PomodoroModels';
import { filterTasksByQuery, groupTasksByCategory, TaskCategoryGroup } from '../model/PomodoroAnalytics';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { TaskEditorSheet } from '../components/TaskEditorSheet';

@Component
export struct TasksTabContent {
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.ACTIVE_TASK_ID) activeTaskId: string = '';
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;

  @State showCompleted: boolean = false;
  @State selectedCategory: string = 'all';
  @State searchQuery: string = '';
  @State showEditorSheet: boolean = false;
  @State editingTask: FocusTask | null = null;

  private controller: PomodoroController = PomodoroController.getInstance();

  private getTabScopedTasks(): FocusTask[] {
    const _v = this.dataVersion;
    const all = this.controller.getTasks();
    if (_v < 0) {
      return [];
    }
    const statusFiltered = all.filter((t: FocusTask) => this.showCompleted ? t.isCompleted : !t.isCompleted);
    return filterTasksByQuery(statusFiltered, this.searchQuery);
  }

  private getFilteredTasks(): FocusTask[] {
    const scoped = this.getTabScopedTasks();
    if (this.selectedCategory === 'all') {
      return scoped;
    }
    return scoped.filter((t: FocusTask) => t.category === this.selectedCategory);
  }

  private getGroupedTasks(): TaskCategoryGroup[] {
    return groupTasksByCategory(this.getFilteredTasks());
  }

  private getCategoryCountInTab(catId: string): number {
    const scoped = this.getTabScopedTasks();
    if (catId === 'all') {
      return scoped.length;
    }
    let count = 0;
    for (let i = 0; i < scoped.length; i++) {
      if (scoped[i].category === catId) {
        count += 1;
      }
    }
    return count;
  }

  private getActiveCount(): number {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getTasks().filter((t: FocusTask) => !t.isCompleted).length : 0;
  }

  private getCompletedCount(): number {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getTasks().filter((t: FocusTask) => t.isCompleted).length : 0;
  }

  private getDefaultCategoryForNewTask(): TaskCategory {
    if (this.selectedCategory !== 'all') {
      return this.selectedCategory as TaskCategory;
    }
    return TaskCategory.WORK;
  }

  private getProgressDotIndices(count: number): number[] {
    const safe = Math.min(6, Math.max(1, count));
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
      defaultCategory: this.getDefaultCategoryForNewTask(),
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

  @Builder
  taskCardItem(task: FocusTask) {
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

        Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
          Text(getCategoryMeta(task.category).label)
            .fontSize(11)
            .fontColor(getCategoryMeta(task.category).color)
            .padding({ left: 8, right: 8, top: 2, bottom: 2 })
            .borderRadius(8)
            .backgroundColor(getCategoryMeta(task.category).softBg)
            .margin({ right: 6, top: 2, bottom: 2 })

          if (task.isDailyRepeat) {
            Row({ space: 3 }) {
              Image($r('app.media.ic_repeat'))
                .width(11)
                .height(11)
                .fillColor('#1A9E86')
              Text('每日')
                .fontSize(10)
                .fontWeight(FontWeight.Medium)
                .fontColor('#1A9E86')
            }
            .padding({ left: 6, right: 7, top: 2, bottom: 2 })
            .borderRadius(8)
            .backgroundColor('#1A1A9E86')
            .margin({ right: 6, top: 2, bottom: 2 })
          }

          Row({ space: 4 }) {
            ForEach(this.getProgressDotIndices(task.estimatedPomodoros), (dotIdx: number) => {
              Column()
                .width(5)
                .height(5)
                .borderRadius(3)
                .backgroundColor(dotIdx < task.completedPomodoros
                  ? getCategoryMeta(task.category).color
                  : $r('app.color.ring_track'))
            }, (dotIdx: number) => `${task.id}_dot_${dotIdx}_${task.completedPomodoros}`)
          }
          .margin({ right: 6, top: 2, bottom: 2 })

          Text(`${task.completedPomodoros}/${task.estimatedPomodoros}`)
            .fontSize(11)
            .fontColor($r('app.color.text_secondary'))
            .fontFeature('"tnum" 1')
            .margin({ top: 2, bottom: 2 })
        }
        .width('100%')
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

  @Builder
  groupHeaderBuilder(group: TaskCategoryGroup) {
    Row({ space: 8 }) {
      Column()
        .width(8)
        .height(8)
        .borderRadius(4)
        .backgroundColor(group.color)
      Text(group.label)
        .fontSize(13)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
      Text(`${group.tasks.length} 项`)
        .fontSize(11)
        .fontColor($r('app.color.text_tertiary'))
      Blank()
    }
    .width('100%')
    .padding({ top: 6, bottom: 6, left: 4, right: 4 })
  }

  build() {
    Column({ space: 10 }) {
      // Header
      Row() {
        Column({ space: 3 }) {
          Text('任务清单')
            .fontSize(24)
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

      // Compact Search Bar
      Row() {
        Row({ space: 8 }) {
          Image($r('app.media.ic_search'))
            .width(16)
            .height(16)
            .fillColor($r('app.color.text_tertiary'))

          TextInput({ placeholder: '搜索任务名称或备注...', text: this.searchQuery })
            .layoutWeight(1)
            .height(38)
            .fontSize(14)
            .fontColor($r('app.color.text_primary'))
            .placeholderColor($r('app.color.text_tertiary'))
            .backgroundColor(Color.Transparent)
            .padding({ left: 0, right: 4 })
            .onChange((val: string) => {
              this.searchQuery = val;
            })

          if (this.searchQuery.length > 0) {
            Button('×')
              .width(34)
              .height(34)
              .padding(0)
              .fontSize(16)
              .fontColor($r('app.color.text_secondary'))
              .backgroundColor($r('app.color.surface_pill'))
              .borderRadius(17)
              .onClick(() => {
                this.searchQuery = '';
              })
          }
        }
        .width('100%')
        .height(42)
        .padding({ left: 14, right: 10 })
        .borderRadius(16)
        .backgroundColor($r('app.color.surface_card'))
        .backgroundBlurStyle(BlurStyle.Thin)
        .border({ width: 0.5, color: $r('app.color.border_hairline') })
      }
      .width('100%')
      .padding({ left: 20, right: 20 })

      // Status filter segmented capsule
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

      // Horizontal Category Filter Strip
      Scroll() {
        Row({ space: 8 }) {
          Button(`全部 ${this.getCategoryCountInTab('all')}`)
            .height(34)
            .fontSize(12)
            .fontWeight(this.selectedCategory === 'all' ? FontWeight.Medium : FontWeight.Regular)
            .fontColor(this.selectedCategory === 'all' ? '#FFFFFF' : $r('app.color.text_secondary'))
            .backgroundColor(this.selectedCategory === 'all'
              ? $r('app.color.accent_focus')
              : $r('app.color.surface_card'))
            .border({
              width: 0.5,
              color: this.selectedCategory === 'all' ? $r('app.color.accent_focus') : $r('app.color.border_hairline')
            })
            .borderRadius(17)
            .padding({ left: 13, right: 13 })
            .onClick(() => {
              this.selectedCategory = 'all';
            })

          ForEach(CATEGORY_LIST, (cat: CategoryMeta) => {
            Button() {
              Row({ space: 6 }) {
                Column()
                  .width(7)
                  .height(7)
                  .borderRadius(4)
                  .backgroundColor(this.selectedCategory === cat.id ? '#FFFFFF' : cat.color)
                Text(`${cat.label} ${this.getCategoryCountInTab(cat.id)}`)
                  .fontSize(12)
                  .fontWeight(this.selectedCategory === cat.id ? FontWeight.Medium : FontWeight.Regular)
                  .fontColor(this.selectedCategory === cat.id ? '#FFFFFF' : $r('app.color.text_secondary'))
              }
            }
            .height(34)
            .backgroundColor(this.selectedCategory === cat.id ? cat.color : $r('app.color.surface_card'))
            .border({
              width: 0.5,
              color: this.selectedCategory === cat.id ? cat.color : $r('app.color.border_hairline')
            })
            .borderRadius(17)
            .padding({ left: 12, right: 12 })
            .onClick(() => {
              this.selectedCategory = cat.id;
            })
          }, (cat: CategoryMeta) => `${cat.id}_${this.selectedCategory === cat.id}_${this.getCategoryCountInTab(cat.id)}`)
        }
        .padding({ left: 20, right: 20 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')

      // Task List (Grouped by category when viewing All, flat list when filtered)
      if (this.getFilteredTasks().length === 0) {
        Column({ space: 12 }) {
          Stack({ alignContent: Alignment.Center }) {
            Column()
              .width(68)
              .height(68)
              .borderRadius(34)
              .backgroundColor($r('app.color.surface_pill'))
            Image(this.searchQuery.trim().length > 0 ? $r('app.media.ic_search') : $r('app.media.ic_tasks'))
              .width(30)
              .height(30)
              .fillColor($r('app.color.text_tertiary'))
          }
          Text(this.searchQuery.trim().length > 0
            ? `未找到匹配「${this.searchQuery.trim()}」的任务`
            : (this.showCompleted ? '该分类下暂无已完成任务' : '该分类下暂无待办任务'))
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          if (this.searchQuery.trim().length > 0) {
            Button('清除搜索关键词')
              .height(36)
              .fontSize(13)
              .fontColor($r('app.color.accent_focus'))
              .backgroundColor($r('app.color.accent_focus_soft'))
              .borderRadius(18)
              .padding({ left: 16, right: 16 })
              .onClick(() => {
                this.searchQuery = '';
              })
          } else {
            Text(this.showCompleted ? '完成任务后点击勾选即可归档到这里' : '点击右上角“新建”，规划下一个专注目标')
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
          }
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding({ bottom: 100 })
      } else {
        List({ space: 10 }) {
          if (this.selectedCategory === 'all') {
            ForEach(this.getGroupedTasks(), (group: TaskCategoryGroup) => {
              ListItemGroup({ header: this.groupHeaderBuilder(group), space: 10 }) {
                ForEach(group.tasks, (task: FocusTask) => {
                  ListItem() {
                    this.taskCardItem(task)
                  }
                  .swipeAction({ end: this.swipeDeleteBuilder(task.id) })
                }, (task: FocusTask) => `${task.id}_${task.title}_${task.category}_${task.completedPomodoros}_${task.isCompleted}_${task.isDailyRepeat ? 1 : 0}_${this.activeTaskId}`)
              }
            }, (group: TaskCategoryGroup) => `grp_${group.category}_${group.tasks.length}_${this.dataVersion}_${this.activeTaskId}_${this.searchQuery}`)
          } else {
            ForEach(this.getFilteredTasks(), (task: FocusTask) => {
              ListItem() {
                this.taskCardItem(task)
              }
              .swipeAction({ end: this.swipeDeleteBuilder(task.id) })
            }, (task: FocusTask) => `${task.id}_${task.title}_${task.category}_${task.completedPomodoros}_${task.isCompleted}_${task.isDailyRepeat ? 1 : 0}_${this.activeTaskId}`)
          }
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
