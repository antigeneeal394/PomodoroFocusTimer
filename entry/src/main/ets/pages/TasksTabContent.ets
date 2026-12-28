import {
  CategoryMeta,
  FocusTask,
  formatMinutesReadable,
  normalizePriority,
  SubtaskProgress,
  TaskPlanSummary,
  TaskPriority
} from '../model/PomodoroModels';
import {
  computeSubtaskProgress,
  filterTasksByQuery,
  groupTasksByCategory,
  sortTasksByPriority,
  TaskCategoryGroup
} from '../model/PomodoroAnalytics';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { TaskEditorSheet } from '../components/TaskEditorSheet';
import { CategoryManagerSheet } from '../components/CategoryManagerSheet';

@Component
export struct TasksTabContent {
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.ACTIVE_TASK_ID) activeTaskId: string = '';
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;

  @State showCompleted: boolean = false;
  @State selectedCategory: string = 'all';
  @State searchQuery: string = '';
  @State quickAddText: string = '';
  @State showEditorSheet: boolean = false;
  @State showCategoryManager: boolean = false;
  @State editingTask: FocusTask | null = null;

  private controller: PomodoroController = PomodoroController.getInstance();

  private getCategories(): CategoryMeta[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getCategories() : [];
  }

  private getCategoryMetaFor(categoryId: string): CategoryMeta {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getCategoryById(categoryId) : this.controller.getCategoryById(categoryId);
  }

  private getEffectiveSelectedCategory(): string {
    if (this.selectedCategory === 'all') {
      return 'all';
    }
    const cats = this.getCategories();
    const exists = cats.some((c: CategoryMeta) => c.id === this.selectedCategory);
    return exists ? this.selectedCategory : 'all';
  }

  private ensureSelectedCategoryValid(): void {
    const effective = this.getEffectiveSelectedCategory();
    if (effective !== this.selectedCategory) {
      this.selectedCategory = effective;
    }
  }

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
    const activeCat = this.getEffectiveSelectedCategory();
    const narrowed = activeCat === 'all'
      ? scoped
      : scoped.filter((t: FocusTask) => t.category === activeCat);
    return sortTasksByPriority(narrowed);
  }

  private getTaskPlanSummary(): TaskPlanSummary {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getTaskPlanSummary() : {
      openCount: 0,
      completedCount: 0,
      remainingPomodoros: 0,
      remainingMinutes: 0
    };
  }

  private getPlanHeaderSummaryText(): string {
    const plan = this.getTaskPlanSummary();
    if (plan.openCount === 0) {
      return `进行中 0 项 · 已完成 ${plan.completedCount} 项`;
    }
    return `待办 ${plan.openCount} 项 · 预计 ${formatMinutesReadable(plan.remainingMinutes)}（${plan.remainingPomodoros} 番茄）`;
  }

  private submitQuickAddTask(): void {
    const trimmed = this.quickAddText.trim();
    if (!trimmed) {
      return;
    }
    this.controller.addTask(trimmed, '', this.getDefaultCategoryForNewTask(), 2, false, TaskPriority.MEDIUM);
    this.quickAddText = '';
    if (this.showCompleted) {
      this.showCompleted = false;
    }
    try {
      this.getUIContext().getFocusController().clearFocus();
    } catch (err) {
      // Ignore in previewer
    }
  }

  private getGroupedTasks(): TaskCategoryGroup[] {
    return groupTasksByCategory(this.getFilteredTasks(), this.getCategories());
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

  private getDefaultCategoryForNewTask(): string {
    const activeCat = this.getEffectiveSelectedCategory();
    if (activeCat !== 'all') {
      return activeCat;
    }
    return this.controller.getDefaultCategoryId();
  }

  private getTaskRenderKey(task: FocusTask): string {
    const sub = computeSubtaskProgress(task.subtasks);
    const catMeta = this.getCategoryMetaFor(task.category);
    return `${task.id}_${task.title}_${task.note}_${task.category}_${catMeta.label}_${catMeta.color}_${normalizePriority(task.priority)}_${task.completedPomodoros}_${task.estimatedPomodoros}_${task.isCompleted}_${task.isDailyRepeat}_${sub.completed}_${sub.total}`;
  }

  @Builder
  progressDot(task: FocusTask, threshold: number) {
    Column()
      .width(5)
      .height(5)
      .borderRadius(3)
      .backgroundColor(task.completedPomodoros >= threshold ? this.getCategoryMetaFor(task.category).color : $r('app.color.ring_track'))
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
  categoryManagerBuilder() {
    CategoryManagerSheet({
      onClose: () => {
        this.showCategoryManager = false;
        this.ensureSelectedCategoryValid();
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
      .fontColor('#FFFFFF')
      .backgroundColor($r('app.color.danger_fill'))
      .borderRadius(16)
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
      .accessibilityText('删除任务')
      .onClick(() => {
        this.controller.deleteTask(taskId);
      })
    }
    .height('100%')
    .padding({ left: 10 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  subtaskProgressBadge(progress: SubtaskProgress) {
    Text(`步骤 ${progress.completed}/${progress.total}`)
      .fontSize(10)
      .fontWeight(FontWeight.Medium)
      .fontColor(progress.allDone
        ? $r('app.color.accent_break')
        : $r('app.color.accent_countup'))
      .fontFeature('"tnum" 1')
      .padding({ left: 7, right: 7, top: 2, bottom: 2 })
      .borderRadius(8)
      .backgroundColor(progress.allDone
        ? $r('app.color.accent_break_soft')
        : $r('app.color.accent_countup_soft'))
      .margin({ right: 6, top: 2, bottom: 2 })
  }

  @Builder
  taskCardItem(task: FocusTask) {
    Row({ space: 6 }) {
      // Completion check circle with generous 40x40 touch target
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .backgroundColor(task.isCompleted ? this.getCategoryMetaFor(task.category).color : Color.Transparent)
          .border({
            width: 1.8,
            color: task.isCompleted ? this.getCategoryMetaFor(task.category).color : $r('app.color.text_tertiary')
          })
          .animation({ duration: 180, curve: Curve.FastOutSlowIn })
          .width(22)
          .height(22)
          .borderRadius(11)

        if (task.isCompleted) {
          Image($r('app.media.ic_check'))
            .width(12)
            .height(12)
            .fillColor('#FFFFFF')
        }
      }
      .width(40)
      .height(40)
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.90 })
      .accessibilityGroup(true)
      .accessibilityText(task.isCompleted ? '取消完成任务' : '标记任务已完成')
      .onClick(() => {
        this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
          this.controller.toggleTaskCompleted(task.id);
        });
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
          } else if (normalizePriority(task.priority) === TaskPriority.HIGH && !task.isCompleted) {
            Text('高优先')
              .fontSize(10)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_warn'))
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(8)
              .backgroundColor($r('app.color.accent_warn_soft'))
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
          Text(this.getCategoryMetaFor(task.category).label)
            .fontSize(11)
            .fontColor(this.getCategoryMetaFor(task.category).color)
            .padding({ left: 8, right: 8, top: 2, bottom: 2 })
            .borderRadius(8)
            .backgroundColor(this.getCategoryMetaFor(task.category).softBg)
            .margin({ right: 6, top: 2, bottom: 2 })

          if (task.isDailyRepeat) {
            Row({ space: 3 }) {
              Image($r('app.media.ic_repeat'))
                .width(11)
                .height(11)
                .fillColor($r('app.color.accent_break'))
              Text('每日')
                .fontSize(10)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.accent_break'))
            }
            .padding({ left: 6, right: 7, top: 2, bottom: 2 })
            .borderRadius(8)
            .backgroundColor($r('app.color.accent_break_soft'))
            .margin({ right: 6, top: 2, bottom: 2 })
          }

          if (task.subtasks && task.subtasks.length > 0) {
            this.subtaskProgressBadge(computeSubtaskProgress(task.subtasks))
          }

          Row({ space: 4 }) {
            this.progressDot(task, 1)
            if (task.estimatedPomodoros >= 2) {
              this.progressDot(task, 2)
            }
            if (task.estimatedPomodoros >= 3) {
              this.progressDot(task, 3)
            }
            if (task.estimatedPomodoros >= 4) {
              this.progressDot(task, 4)
            }
            if (task.estimatedPomodoros >= 5) {
              this.progressDot(task, 5)
            }
            if (task.estimatedPomodoros >= 6) {
              this.progressDot(task, 6)
            }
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
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
      .accessibilityGroup(true)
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
            .fillColor(this.getCategoryMetaFor(task.category).color)
        }
        .width(40)
        .height(40)
        .backgroundColor(this.getCategoryMetaFor(task.category).softBg)
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.90 })
        .accessibilityText(`开始专注任务 ${task.title}`)
        .onClick(() => {
          this.controller.startFocusForTask(task.id);
        })
      }
    }
    .width('100%')
    .padding({ left: 8, right: 12 })
    .borderRadius(20)
    .backgroundColor($r('app.color.surface_card_solid'))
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
    .padding({ top: 6, bottom: 4 })
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Column({ space: 10 }) {
        // Header
        Row({ space: 8 }) {
          Column({ space: 3 }) {
            Text('任务清单')
              .fontSize(24)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
            Text(this.getPlanHeaderSummaryText())
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          // Category CRUD Manager trigger
          Button('分类')
            .height(40)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.surface_card_solid'))
            .border({ width: 0.5, color: $r('app.color.border_hairline') })
            .borderRadius(20)
            .padding({ left: 14, right: 14 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .onClick(() => {
              this.showCategoryManager = true;
            })
            .bindSheet($$this.showCategoryManager, this.categoryManagerBuilder(), {
              detents: [SheetSize.LARGE, SheetSize.MEDIUM],
              backgroundColor: $r('app.color.page_bg'),
              blurStyle: BlurStyle.Thick,
              scrollSizeMode: ScrollSizeMode.CONTINUOUS,
              showClose: false,
              onDisappear: () => {
                this.ensureSelectedCategoryValid();
              }
            })

          // New Task trigger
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
          .height(40)
          .padding({ left: 14, right: 16 })
          .borderRadius(20)
          .fontColor('#FFFFFF')
          .backgroundColor($r('app.color.accent_focus_fill'))
          .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.94 })
          .onClick(() => {
            this.editingTask = null;
            this.showEditorSheet = true;
          })
          .bindSheet($$this.showEditorSheet, this.editorSheetBuilder(), {
            detents: [SheetSize.LARGE, SheetSize.MEDIUM],
            backgroundColor: $r('app.color.page_bg'),
            blurStyle: BlurStyle.Thick,
            scrollSizeMode: ScrollSizeMode.CONTINUOUS,
            showClose: false,
            onDisappear: () => {
              this.editingTask = null;
            }
          })
        }
        .width('100%')
        .padding({ top: this.topSafeVp + 8, left: 20, right: 20 })

        // Top controls wrapped in clean 20vp padded container
        Column({ space: 10 }) {
          // One-line Inline Quick Add Bar
          Row({ space: 8 }) {
            TextInput({ placeholder: '一句快速添加任务，回车即创建...', text: this.quickAddText })
              .layoutWeight(1)
              .height(40)
              .maxLength(60)
              .fontSize(14)
              .fontColor($r('app.color.text_primary'))
              .placeholderColor($r('app.color.text_tertiary'))
              .backgroundColor(Color.Transparent)
              .padding({ left: 2, right: 4 })
              .enterKeyType(EnterKeyType.Done)
              .onChange((val: string) => {
                this.quickAddText = val;
              })
              .onSubmit(() => {
                this.submitQuickAddTask();
              })

            Button('添加')
              .fontColor(this.quickAddText.trim().length > 0 ? '#FFFFFF' : $r('app.color.text_tertiary'))
              .backgroundColor(this.quickAddText.trim().length > 0
                ? $r('app.color.accent_focus_fill')
                : $r('app.color.surface_pill'))
              .animation({ duration: 160, curve: Curve.FastOutSlowIn })
              .height(34)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .borderRadius(17)
              .padding({ left: 12, right: 12 })
              .responseRegion({ x: -2, y: -3, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
              .enabled(this.quickAddText.trim().length > 0)
              .onClick(() => {
                this.submitQuickAddTask();
              })
          }
          .width('100%')
          .height(46)
          .padding({ left: 14, right: 8 })
          .borderRadius(16)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })

          // Compact Search Bar
          Row({ space: 8 }) {
            Image($r('app.media.ic_search'))
              .width(16)
              .height(16)
              .fillColor($r('app.color.text_tertiary'))

            TextInput({ placeholder: '搜索任务名称或备注...', text: this.searchQuery })
              .layoutWeight(1)
              .height(40)
              .maxLength(40)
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
                .responseRegion({ x: -3, y: -3, width: 40, height: 40 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.90 })
                .accessibilityText('清空搜索关键词')
                .onClick(() => {
                  this.searchQuery = '';
                })
            }
          }
          .width('100%')
          .height(44)
          .padding({ left: 14, right: 10 })
          .borderRadius(16)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })

          // Status filter segmented capsule
          Row({ space: 4 }) {
            Button(`进行中 (${this.getActiveCount()})`)
              .fontColor(!this.showCompleted ? $r('app.color.text_primary') : $r('app.color.text_secondary'))
              .backgroundColor(!this.showCompleted ? $r('app.color.surface_card_solid') : Color.Transparent)
              .animation({ duration: 200, curve: Curve.FastOutSlowIn })
              .layoutWeight(1)
              .height(36)
              .fontSize(14)
              .fontWeight(!this.showCompleted ? FontWeight.Medium : FontWeight.Regular)
              .borderRadius(18)
              .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.95 })
              .onClick(() => {
                if (this.showCompleted) {
                  this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                    this.showCompleted = false;
                  });
                }
              })

            Button(`已完成 (${this.getCompletedCount()})`)
              .fontColor(this.showCompleted ? $r('app.color.text_primary') : $r('app.color.text_secondary'))
              .backgroundColor(this.showCompleted ? $r('app.color.surface_card_solid') : Color.Transparent)
              .animation({ duration: 200, curve: Curve.FastOutSlowIn })
              .layoutWeight(1)
              .height(36)
              .fontSize(14)
              .fontWeight(this.showCompleted ? FontWeight.Medium : FontWeight.Regular)
              .borderRadius(18)
              .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.95 })
              .onClick(() => {
                if (!this.showCompleted) {
                  this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                    this.showCompleted = true;
                  });
                }
              })
          }
          .width('100%')
          .padding(4)
          .borderRadius(22)
          .backgroundColor($r('app.color.surface_pill'))
        }
        .width('100%')
        .padding({ left: 20, right: 20 })

        // Dynamic Horizontal Category Filter Strip + Manage pill
        Scroll() {
          Row({ space: 8 }) {
            Button(`全部 ${this.getCategoryCountInTab('all')}`)
              .fontColor(this.getEffectiveSelectedCategory() === 'all' ? '#FFFFFF' : $r('app.color.text_secondary'))
              .backgroundColor(this.getEffectiveSelectedCategory() === 'all'
                ? $r('app.color.accent_focus_fill')
                : $r('app.color.surface_card_solid'))
              .border({
                width: 0.5,
                color: this.getEffectiveSelectedCategory() === 'all' ? $r('app.color.accent_focus_fill') : $r('app.color.border_hairline')
              })
              .animation({ duration: 180, curve: Curve.FastOutSlowIn })
              .height(36)
              .fontSize(12)
              .fontWeight(this.getEffectiveSelectedCategory() === 'all' ? FontWeight.Medium : FontWeight.Regular)
              .borderRadius(18)
              .padding({ left: 13, right: 13 })
              .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
              .onClick(() => {
                this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                  this.selectedCategory = 'all';
                });
              })

            ForEach(this.getCategories(), (cat: CategoryMeta) => {
              Button() {
                Row({ space: 6 }) {
                  Column()
                    .width(7)
                    .height(7)
                    .borderRadius(4)
                    .backgroundColor(this.getEffectiveSelectedCategory() === cat.id ? '#FFFFFF' : cat.color)
                  Text(`${cat.label} ${this.getCategoryCountInTab(cat.id)}`)
                    .fontSize(12)
                    .fontWeight(this.getEffectiveSelectedCategory() === cat.id ? FontWeight.Medium : FontWeight.Regular)
                    .fontColor(this.getEffectiveSelectedCategory() === cat.id ? '#FFFFFF' : $r('app.color.text_secondary'))
                    .maxLines(1)
                }
              }
              .backgroundColor(this.getEffectiveSelectedCategory() === cat.id ? cat.color : $r('app.color.surface_card_solid'))
              .border({
                width: 0.5,
                color: this.getEffectiveSelectedCategory() === cat.id ? cat.color : $r('app.color.border_hairline')
              })
              .animation({ duration: 180, curve: Curve.FastOutSlowIn })
              .height(36)
              .borderRadius(18)
              .padding({ left: 12, right: 12 })
              .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
              .onClick(() => {
                this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                  this.selectedCategory = cat.id;
                });
              })
            }, (cat: CategoryMeta) => `${cat.id}_${cat.label}_${cat.color}`)

            Button('+ 管理')
              .height(36)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_countup'))
              .backgroundColor($r('app.color.accent_countup_soft'))
              .borderRadius(18)
              .padding({ left: 12, right: 12 })
              .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
              .onClick(() => {
                this.showCategoryManager = true;
              })
          }
          .padding({ left: 20, right: 20, top: 2, bottom: 2 })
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
                .height(40)
                .fontSize(13)
                .fontColor($r('app.color.accent_focus'))
                .backgroundColor($r('app.color.accent_focus_soft'))
                .borderRadius(20)
                .padding({ left: 16, right: 16 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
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
            if (this.getEffectiveSelectedCategory() === 'all') {
              ForEach(this.getGroupedTasks(), (group: TaskCategoryGroup) => {
                ListItemGroup({ header: this.groupHeaderBuilder(group), space: 10 }) {
                  ForEach(group.tasks, (task: FocusTask) => {
                    ListItem() {
                      this.taskCardItem(task)
                    }
                    .swipeAction({ end: this.swipeDeleteBuilder(task.id) })
                  }, (task: FocusTask) => this.getTaskRenderKey(task))
                }
              }, (group: TaskCategoryGroup) => `grp_${group.category}_${group.label}_${group.color}_${group.tasks.length}`)
            } else {
              ForEach(this.getFilteredTasks(), (task: FocusTask) => {
                ListItem() {
                  this.taskCardItem(task)
                }
                .swipeAction({ end: this.swipeDeleteBuilder(task.id) })
              }, (task: FocusTask) => this.getTaskRenderKey(task))
            }
          }
          .width('100%')
          .layoutWeight(1)
          .cachedCount(4)
          .padding({ left: 20, right: 20 })
          .contentEndOffset(96 + this.bottomSafeVp)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
        }
      }
      .width('100%')
      .height('100%')
      .constraintSize({ maxWidth: 680 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
  }
}
