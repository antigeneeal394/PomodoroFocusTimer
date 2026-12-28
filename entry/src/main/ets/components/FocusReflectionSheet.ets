import { FocusMoodTag, FocusThoughtItem, MOOD_LIST, MoodMeta } from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct FocusReflectionSheet {
  @Prop @Watch('onPropsChange') recordId: string = '';
  @Prop boundTaskId: string = '';
  @Prop durationMinutes: number = 25;
  @Prop taskTitle: string = '自由专注';
  @Prop interruptions: number = 0;
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  onClose?: () => void;

  @State selectedMood: FocusMoodTag = FocusMoodTag.FLOW;
  @State noteInput: string = '';
  @State markTaskDone: boolean = false;

  private controller: PomodoroController = PomodoroController.getInstance();

  aboutToAppear(): void {
    this.resetDraft();
  }

  private onPropsChange(): void {
    this.resetDraft();
  }

  private resetDraft(): void {
    this.selectedMood = this.interruptions > 0 ? FocusMoodTag.STEADY : FocusMoodTag.FLOW;
    this.noteInput = '';
    this.markTaskDone = false;
  }

  private handleSave(): void {
    if (this.recordId) {
      this.controller.saveSessionReflection(this.recordId, this.selectedMood, this.noteInput, this.markTaskDone);
    } else {
      this.controller.dismissPendingReflection();
    }
    if (this.onClose) {
      this.onClose();
    }
  }

  private getPendingThoughts(): FocusThoughtItem[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getThoughts().slice(0, 3) : [];
  }

  private getPendingThoughtTotal(): number {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getThoughts().length : 0;
  }

  private getMoodSelectedBg(moodId: FocusMoodTag): ResourceColor {
    if (moodId === FocusMoodTag.FLOW) {
      return $r('app.color.accent_break_fill');
    }
    if (moodId === FocusMoodTag.STEADY) {
      return $r('app.color.accent_countup_fill');
    }
    return $r('app.color.accent_focus_fill');
  }

  private getTodayCelebrationLabel(): string {
    const goal = this.controller.getDailyGoalProgress();
    const count = this.controller.getTodayPomodoros();
    return goal.isAchieved
      ? `今日第 ${count} 番茄 · 每日目标已达成 ✓`
      : `今日第 ${count} 番茄 · 目标进度 ${goal.percent}%`;
  }

  private handleSkip(): void {
    this.controller.dismissPendingReflection();
    if (this.onClose) {
      this.onClose();
    }
  }

  @Builder
  moodCard(mood: MoodMeta) {
    Column({ space: 6 }) {
      Column()
        .width(10)
        .height(10)
        .borderRadius(5)
        .backgroundColor(this.selectedMood === mood.id ? '#FFFFFF' : mood.color)

      Text(mood.label)
        .fontSize(13)
        .fontWeight(this.selectedMood === mood.id ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(this.selectedMood === mood.id ? '#FFFFFF' : $r('app.color.text_primary'))
        .maxLines(1)
    }
    .backgroundColor(this.selectedMood === mood.id ? this.getMoodSelectedBg(mood.id) : $r('app.color.surface_card_solid'))
    .border({
      width: this.selectedMood === mood.id ? 1.5 : 0.5,
      color: this.selectedMood === mood.id ? this.getMoodSelectedBg(mood.id) : $r('app.color.border_hairline')
    })
    .animation({ duration: 180, curve: Curve.FastOutSlowIn })
    .layoutWeight(1)
    .height(68)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .borderRadius(18)
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
    .accessibilityGroup(true)
    .onClick(() => {
      this.selectedMood = mood.id;
    })
  }

  build() {
    Column() {
      // Sticky Header
      Row({ space: 12 }) {
        Column({ space: 4 }) {
          Text('1 秒轻复盘')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text(`刚完成 ${this.durationMinutes} 分钟 · ${this.taskTitle || '自由专注'}`)
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button('跳过')
          .height(36)
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .backgroundColor($r('app.color.surface_pill'))
          .borderRadius(18)
          .padding({ left: 14, right: 14 })
          .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
          .onClick(() => {
            this.handleSkip();
          })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 12, bottom: 10 })

      // Scrollable Middle Content
      Scroll() {
        Column({ space: 16 }) {
          // Daily milestone micro-celebration strip
          Row({ space: 8 }) {
            Column()
              .width(8)
              .height(8)
              .borderRadius(4)
              .backgroundColor($r('app.color.accent_break'))
            Text(this.getTodayCelebrationLabel())
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_break'))
              .layoutWeight(1)
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 9, bottom: 9 })
          .borderRadius(14)
          .backgroundColor($r('app.color.accent_break_soft'))

          if (this.interruptions > 0) {
            Row({ space: 8 }) {
              Column()
                .width(8)
                .height(8)
                .borderRadius(4)
                .backgroundColor($r('app.color.accent_warn'))
              Text(`严格模式检测到本轮切出中断 ${this.interruptions} 次，建议记录干扰源`)
                .fontSize(12)
                .fontColor($r('app.color.accent_warn'))
                .layoutWeight(1)
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            .borderRadius(14)
            .backgroundColor($r('app.color.accent_warn_soft'))
          }

          // Mood Tag Picker (persistent nodes -> silky color/border transition)
          Column({ space: 10 }) {
            Text('刚才的专注状态如何？')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            Row({ space: 10 }) {
              this.moodCard(MOOD_LIST[0])
              this.moodCard(MOOD_LIST[1])
              this.moodCard(MOOD_LIST[2])
            }
            .width('100%')
          }
          .width('100%')

          // Quick Optional Note
          Column({ space: 6 }) {
            Text('一句话复盘（可选）')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            TextInput({ placeholder: '例如：思路顺畅 / 被消息打断一次', text: this.noteInput })
              .width('100%')
              .height(46)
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

          if (this.boundTaskId.length > 0) {
            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('顺手标记该任务已完成')
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                Text(`「${this.taskTitle}」将归档到已完成列表`)
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Toggle({ type: ToggleType.Switch, isOn: this.markTaskDone })
                .selectedColor($r('app.color.accent_break_fill'))
                .onChange((val: boolean) => {
                  this.markTaskDone = val;
                })
            }
            .width('100%')
            .padding({ left: 14, right: 14, top: 12, bottom: 12 })
            .borderRadius(16)
            .backgroundColor($r('app.color.surface_card_solid'))
            .border({ width: 0.5, color: $r('app.color.border_hairline') })
          }

          // Inline Captured Thoughts Triage (closes the Pomodoro interruption-capture loop cleanly)
          if (this.getPendingThoughtTotal() > 0) {
            Column({ space: 10 }) {
              Row() {
                Text(`待整理闪念（${this.getPendingThoughtTotal()} 条）`)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.accent_warn'))
                Blank()
                Text('一键转为任务或清除')
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .width('100%')

              ForEach(this.getPendingThoughts(), (thought: FocusThoughtItem) => {
                Row({ space: 8 }) {
                  Text(thought.content)
                    .fontSize(13)
                    .fontColor($r('app.color.text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)

                  Button('转任务')
                    .height(30)
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.accent_break'))
                    .backgroundColor($r('app.color.accent_break_soft'))
                    .borderRadius(15)
                    .padding({ left: 10, right: 10 })
                    .responseRegion({ x: 0, y: -5, width: '100%', height: 40 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.93 })
                    .onClick(() => {
                      this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                        this.controller.convertThoughtToTask(thought.id);
                      });
                    })

                  Button('×')
                    .width(30)
                    .height(30)
                    .padding(0)
                    .fontSize(14)
                    .fontColor($r('app.color.text_secondary'))
                    .backgroundColor($r('app.color.surface_pill'))
                    .borderRadius(15)
                    .responseRegion({ x: -5, y: -5, width: 40, height: 40 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.90 })
                    .accessibilityText(`清除闪念 ${thought.content}`)
                    .onClick(() => {
                      this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                        this.controller.dismissThought(thought.id);
                      });
                    })
                }
                .width('100%')
              }, (thought: FocusThoughtItem) => `rt_${thought.id}`)
            }
            .width('100%')
            .padding(14)
            .borderRadius(16)
            .backgroundColor($r('app.color.surface_card_solid'))
            .border({ width: 0.5, color: $r('app.color.border_hairline') })
          }
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 6, bottom: 16 })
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

      // Sticky Bottom Submit Footer
      Column() {
        Divider()
          .color($r('app.color.divider_subtle'))
          .strokeWidth(0.5)

        Button('保存复盘记录')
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
