import { CATEGORY_COLOR_PALETTE, CategoryMeta } from '../model/PomodoroModels';
import { filterCategoriesByQuery } from '../model/PomodoroAnalytics';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct CategoryManagerSheet {
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  onClose?: () => void;

  @State editingId: string = '';
  @State nameInput: string = '';
  @State selectedColor: string = CATEGORY_COLOR_PALETTE[0];
  @State searchQuery: string = '';
  @State feedbackText: string = '';
  @State feedbackIsError: boolean = false;

  private controller: PomodoroController = PomodoroController.getInstance();
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.resetEditor();
  }

  private allCategories(): CategoryMeta[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getCategories() : [];
  }

  private visibleCategories(): CategoryMeta[] {
    return filterCategoriesByQuery(this.allCategories(), this.searchQuery);
  }

  private taskCount(catId: string): number {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getTaskCountByCategory(catId) : 0;
  }

  private resetEditor(): void {
    this.editingId = '';
    this.nameInput = '';
    const nextIdx = this.allCategories().length % CATEGORY_COLOR_PALETTE.length;
    this.selectedColor = CATEGORY_COLOR_PALETTE[nextIdx];
  }

  private startEdit(cat: CategoryMeta): void {
    this.editingId = cat.id;
    this.nameInput = cat.label;
    this.selectedColor = cat.color;
    this.feedbackText = '';
    this.scroller.scrollEdge(Edge.Top);
  }

  private showInlineFeedback(msg: string, isError: boolean): void {
    this.feedbackText = msg;
    this.feedbackIsError = isError;
  }

  private handleSubmit(): void {
    const trimmed = this.nameInput.trim();
    if (!trimmed) {
      this.showInlineFeedback('请输入分类名称', true);
      return;
    }
    if (this.editingId.length > 0) {
      const ok = this.controller.updateCategory(this.editingId, trimmed, this.selectedColor);
      if (ok) {
        this.showInlineFeedback(`已更新分类「${trimmed}」`, false);
        this.resetEditor();
      } else {
        this.showInlineFeedback(`分类「${trimmed}」已存在或无法更新`, true);
      }
    } else {
      const created = this.controller.addCategory(trimmed, this.selectedColor);
      if (created) {
        this.showInlineFeedback(`已新建分类「${created.label}」`, false);
        this.resetEditor();
      } else {
        this.showInlineFeedback(`分类「${trimmed}」已存在`, true);
      }
    }
  }

  private confirmDelete(cat: CategoryMeta): void {
    const totalCats = this.allCategories().length;
    if (totalCats <= 1) {
      this.showInlineFeedback('至少保留 1 个任务分类', true);
      return;
    }
    const count = this.taskCount(cat.id);
    const remaining = this.allCategories().filter((c: CategoryMeta) => c.id !== cat.id);
    const fallbackLabel = remaining.length > 0 ? remaining[0].label : '默认分类';
    const msg = count > 0
      ? `确定删除分类「${cat.label}」吗？该分类下有 ${count} 项任务，将自动安全迁移至「${fallbackLabel}」。`
      : `确定删除分类「${cat.label}」吗？`;

    this.getUIContext().showAlertDialog({
      title: '删除任务分类',
      message: msg,
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '删除',
        fontColor: $r('app.color.danger'),
        action: () => {
          if (this.editingId === cat.id) {
            this.resetEditor();
          }
          const ok = this.controller.deleteCategory(cat.id);
          if (ok) {
            this.showInlineFeedback(
              count > 0 ? `已删除「${cat.label}」，${count} 项任务已移至「${fallbackLabel}」` : `已删除分类「${cat.label}」`,
              false
            );
          }
        }
      }
    });
  }

  build() {
    Column() {
      // Sticky Header
      Row({ space: 10 }) {
        Column({ space: 2 }) {
          Text('管理任务分类')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text(`共 ${this.allCategories().length} 个分类 · 支持新增、编辑、查找与删除`)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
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
      .padding({ left: 20, right: 20, top: 12, bottom: 12 })

      // Scrollable Body
      Scroll(this.scroller) {
        Column({ space: 14 }) {
          // Create / Edit Form Card
          Column({ space: 12 }) {
            Row() {
              Text(this.editingId.length > 0 ? '编辑分类' : '新增分类')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Blank()
              if (this.editingId.length > 0) {
                Button('取消编辑')
                  .height(32)
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
                  .backgroundColor($r('app.color.surface_pill'))
                  .borderRadius(16)
                  .padding({ left: 12, right: 12 })
                  .responseRegion({ x: 0, y: -4, width: '100%', height: 40 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                  .onClick(() => {
                    this.resetEditor();
                  })
              }
            }
            .width('100%')

            TextInput({ placeholder: '输入分类名称（如：项目、英语、健身）', text: this.nameInput })
              .width('100%')
              .height(44)
              .maxLength(10)
              .fontSize(14)
              .fontColor($r('app.color.text_primary'))
              .placeholderColor($r('app.color.text_tertiary'))
              .backgroundColor($r('app.color.surface_pill'))
              .borderRadius(14)
              .padding({ left: 12, right: 12 })
              .onChange((val: string) => {
                this.nameInput = val;
                if (this.feedbackIsError) {
                  this.feedbackText = '';
                }
              })

            // Color Palette Picker
            Column({ space: 6 }) {
              Text('标签颜色')
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')

              Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
                ForEach(CATEGORY_COLOR_PALETTE, (hex: string) => {
                  Stack({ alignContent: Alignment.Center }) {
                    Column()
                      .backgroundColor(hex)
                      .border({
                        width: this.selectedColor === hex ? 2.5 : 0.0,
                        color: $r('app.color.text_primary')
                      })
                      .scale({
                        x: this.selectedColor === hex ? 1.08 : 1.0,
                        y: this.selectedColor === hex ? 1.08 : 1.0
                      })
                      .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                      .width(32)
                      .height(32)
                      .borderRadius(16)

                    if (this.selectedColor === hex) {
                      Image($r('app.media.ic_check'))
                        .width(14)
                        .height(14)
                        .fillColor('#FFFFFF')
                    }
                  }
                  .width(40)
                  .height(40)
                  .margin({ right: 6, bottom: 4 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
                  .accessibilityText(`选择分类颜色 ${hex}`)
                  .onClick(() => {
                    this.selectedColor = hex;
                  })
                }, (hex: string) => hex)
              }
              .width('100%')
            }
            .width('100%')

            Button(this.editingId.length > 0 ? '保存分类修改' : '添加新分类')
              .fontColor(this.nameInput.trim().length > 0 ? '#FFFFFF' : $r('app.color.text_tertiary'))
              .backgroundColor(this.nameInput.trim().length > 0 ? this.selectedColor : $r('app.color.surface_pill'))
              .animation({ duration: 180, curve: Curve.FastOutSlowIn })
              .width('100%')
              .height(42)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .borderRadius(21)
              .enabled(this.nameInput.trim().length > 0)
              .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.96 })
              .onClick(() => {
                this.handleSubmit();
              })

            if (this.feedbackText.length > 0) {
              Text(this.feedbackText)
                .fontSize(12)
                .fontColor(this.feedbackIsError ? $r('app.color.danger') : $r('app.color.accent_break'))
                .width('100%')
            }
          }
          .width('100%')
          .padding(16)
          .borderRadius(20)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })

          // Query / Filter Categories Bar
          Row({ space: 8 }) {
            Image($r('app.media.ic_search'))
              .width(15)
              .height(15)
              .fillColor($r('app.color.text_tertiary'))

            TextInput({ placeholder: '查找已有分类...', text: this.searchQuery })
              .layoutWeight(1)
              .height(36)
              .maxLength(20)
              .fontSize(13)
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
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
                .accessibilityText('清空分类搜索')
                .onClick(() => {
                  this.searchQuery = '';
                })
            }
          }
          .width('100%')
          .height(42)
          .padding({ left: 14, right: 8 })
          .borderRadius(16)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })

          // Category List
          Column({ space: 10 }) {
            if (this.visibleCategories().length === 0) {
              Text(`未找到包含「${this.searchQuery.trim()}」的分类`)
                .fontSize(13)
                .fontColor($r('app.color.text_tertiary'))
                .padding({ top: 18, bottom: 18 })
            } else {
              ForEach(this.visibleCategories(), (cat: CategoryMeta) => {
                Row({ space: 10 }) {
                  Column()
                    .width(12)
                    .height(12)
                    .borderRadius(6)
                    .backgroundColor(cat.color)

                  Column({ space: 2 }) {
                    Text(cat.label)
                      .fontSize(15)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary'))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(`${this.taskCount(cat.id)} 项任务`)
                      .fontSize(11)
                      .fontColor($r('app.color.text_secondary'))
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Button('编辑')
                    .height(34)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(cat.color)
                    .backgroundColor(cat.softBg)
                    .borderRadius(17)
                    .padding({ left: 12, right: 12 })
                    .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                    .onClick(() => {
                      this.startEdit(cat);
                    })

                  Button('删除')
                    .height(34)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.allCategories().length > 1 ? $r('app.color.danger') : $r('app.color.text_tertiary'))
                    .backgroundColor(this.allCategories().length > 1 ? $r('app.color.danger_soft') : $r('app.color.surface_pill'))
                    .borderRadius(17)
                    .padding({ left: 12, right: 12 })
                    .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                    .onClick(() => {
                      this.confirmDelete(cat);
                    })
                }
                .border({
                  width: this.editingId === cat.id ? 1.5 : 0.5,
                  color: this.editingId === cat.id ? cat.color : $r('app.color.border_hairline')
                })
                .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                .width('100%')
                .padding({ left: 14, right: 12, top: 12, bottom: 12 })
                .borderRadius(18)
                .backgroundColor($r('app.color.surface_card_solid'))
              }, (cat: CategoryMeta) => `${cat.id}_${cat.label}_${cat.color}`)
            }
          }
          .width('100%')
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 4, bottom: Math.max(24, this.bottomSafeVp + 14) })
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
