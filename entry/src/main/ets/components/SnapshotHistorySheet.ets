import {
  AutoSnapshotFrequency,
  getAutoSnapshotFrequencyLabel,
  SNAPSHOT_TRIGGER_AUTO,
  SNAPSHOT_TRIGGER_PRE_UPGRADE,
  SnapshotEntryMeta
} from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct SnapshotHistorySheet {
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @State feedbackText: string = '';
  @State feedbackIsError: boolean = false;
  onClose?: () => void;

  private controller: PomodoroController = PomodoroController.getInstance();
  private readonly frequencies: AutoSnapshotFrequency[] = [
    AutoSnapshotFrequency.DAILY,
    AutoSnapshotFrequency.EVERY_3_DAYS,
    AutoSnapshotFrequency.OFF
  ];

  private currentFrequency(): AutoSnapshotFrequency {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getSettings().autoSnapshotFrequency : AutoSnapshotFrequency.DAILY;
  }

  private maxKeepCount(): number {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getSettings().autoSnapshotMaxKeep : 7;
  }

  private snapshotList(): SnapshotEntryMeta[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getSnapshots() : [];
  }

  private showInlineFeedback(msg: string, isError: boolean): void {
    this.feedbackText = msg;
    this.feedbackIsError = isError;
  }

  private getTriggerColor(trigger: string): ResourceColor {
    if (trigger === SNAPSHOT_TRIGGER_PRE_UPGRADE) {
      return $r('app.color.accent_warn');
    }
    if (trigger === SNAPSHOT_TRIGGER_AUTO) {
      return $r('app.color.accent_break');
    }
    return $r('app.color.accent_countup');
  }

  private getTriggerBg(trigger: string): ResourceColor {
    if (trigger === SNAPSHOT_TRIGGER_PRE_UPGRADE) {
      return $r('app.color.accent_warn_soft');
    }
    if (trigger === SNAPSHOT_TRIGGER_AUTO) {
      return $r('app.color.accent_break_soft');
    }
    return $r('app.color.accent_countup_soft');
  }

  private confirmRestore(snap: SnapshotEntryMeta): void {
    this.getUIContext().showAlertDialog({
      title: '回滚到历史快照',
      message: `确定将设置、任务分类、任务清单与专注记录恢复到「${snap.dateKey} ${snap.timeLabel}」（${snap.taskCount} 项任务 · ${snap.recordCount} 条记录）吗？当前未备份改动将被覆盖。`,
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '确认回滚',
        fontColor: $r('app.color.accent_focus'),
        action: () => {
          const ok = this.controller.restoreFromSnapshot(snap.id);
          if (ok) {
            this.showInlineFeedback(`已成功回滚至 ${snap.dateKey} ${snap.timeLabel} 快照`, false);
          } else {
            this.showInlineFeedback('回滚失败，请检查快照是否完整', true);
          }
        }
      }
    });
  }

  private confirmDelete(snap: SnapshotEntryMeta): void {
    this.getUIContext().showAlertDialog({
      title: '删除历史快照',
      message: `确定删除「${snap.dateKey} ${snap.timeLabel}」（${snap.trigger}）的本地快照吗？删除后将无法再回滚到该版本。`,
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '删除',
        fontColor: $r('app.color.danger'),
        action: () => {
          this.controller.deleteSnapshot(snap.id);
          this.showInlineFeedback(`已删除 ${snap.dateKey} ${snap.timeLabel} 快照`, false);
        }
      }
    });
  }

  build() {
    Column() {
      // Sticky Header
      Row({ space: 10 }) {
        Column({ space: 2 }) {
          Text('本地定时快照与回滚')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text(`循环保留最近 ${this.maxKeepCount()} 份 · 自动随鸿蒙云备份迁移`)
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
      Scroll() {
        Column({ space: 14 }) {
          // Auto Frequency & Manual Trigger Card
          Column({ space: 12 }) {
            Row() {
              Text('自动快照频率')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Blank()
              Text(`当前：${getAutoSnapshotFrequencyLabel(this.currentFrequency())}`)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.accent_break'))
            }
            .width('100%')

            Row({ space: 6 }) {
              ForEach(this.frequencies, (freq: AutoSnapshotFrequency) => {
                Button(getAutoSnapshotFrequencyLabel(freq))
                  .fontColor(this.currentFrequency() === freq ? '#FFFFFF' : $r('app.color.text_secondary'))
                  .backgroundColor(this.currentFrequency() === freq ? $r('app.color.accent_break_fill') : $r('app.color.surface_pill'))
                  .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                  .layoutWeight(1)
                  .height(36)
                  .fontSize(13)
                  .fontWeight(this.currentFrequency() === freq ? FontWeight.Medium : FontWeight.Regular)
                  .borderRadius(18)
                  .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                  .onClick(() => {
                    const createdNow = this.controller.setAutoSnapshotFrequency(freq);
                    this.showInlineFeedback(
                      createdNow
                        ? `已设为「${getAutoSnapshotFrequencyLabel(freq)}」，并自动生成今日快照`
                        : `已将自动快照频率设为「${getAutoSnapshotFrequencyLabel(freq)}」`,
                      false
                    );
                  })
              }, (freq: AutoSnapshotFrequency) => freq)
            }
            .width('100%')

            Text('开启后，每日首次打开应用或完成专注时会自动保存一份本地快照；版本升级前也会自动留存受保护的「升级前快照」，误删或升级异常时可随时一键回滚。')
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .lineHeight(17)
              .width('100%')

            Button('立即创建一份快照')
              .width('100%')
              .height(44)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
              .backgroundColor($r('app.color.accent_focus_fill'))
              .borderRadius(22)
              .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.96 })
              .onClick(() => {
                const created = this.controller.createManualSnapshot();
                this.showInlineFeedback(`已保存快照：${created.dateKey} ${created.timeLabel}（${created.taskCount} 任务 · ${created.recordCount} 记录）`, false);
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

          // Snapshot History List
          Column({ space: 10 }) {
            Row() {
              Text('已保存的历史快照')
                .fontSize(14)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
              Blank()
              Text(`${this.snapshotList().length} / ${this.maxKeepCount()} 份`)
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
                .fontFeature('"tnum" 1')
            }
            .width('100%')

            if (this.snapshotList().length === 0) {
              Column({ space: 6 }) {
                Text('暂无本地历史快照')
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_secondary'))
                Text('创建真实任务或完成专注后将按设定周期自动生成，也可点击上方按钮立即保存一份。')
                  .fontSize(12)
                  .fontColor($r('app.color.text_tertiary'))
                  .textAlign(TextAlign.Center)
                  .lineHeight(18)
              }
              .width('100%')
              .padding({ top: 24, bottom: 24, left: 12, right: 12 })
              .borderRadius(18)
              .backgroundColor($r('app.color.surface_card_solid'))
              .border({ width: 0.5, color: $r('app.color.border_hairline') })
              .alignItems(HorizontalAlign.Center)
            } else {
              ForEach(this.snapshotList(), (snap: SnapshotEntryMeta) => {
                Column({ space: 10 }) {
                  Row({ space: 8 }) {
                    Text(`${snap.dateKey} ${snap.timeLabel}`)
                      .fontSize(15)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary'))
                      .fontFeature('"tnum" 1')
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .layoutWeight(1)

                    Text(snap.trigger)
                      .fontSize(10)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.getTriggerColor(snap.trigger))
                      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                      .borderRadius(9)
                      .backgroundColor(this.getTriggerBg(snap.trigger))
                  }
                  .width('100%')

                  Text(`${snap.categoryCount} 个分类 · ${snap.taskCount} 项任务 · ${snap.recordCount} 条专注记录`)
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .width('100%')

                  Row({ space: 8 }) {
                    Button('回滚到此版本')
                      .layoutWeight(1)
                      .height(36)
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.accent_focus'))
                      .backgroundColor($r('app.color.accent_focus_soft'))
                      .borderRadius(18)
                      .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
                      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.95 })
                      .onClick(() => {
                        this.confirmRestore(snap);
                      })

                    Button('删除')
                      .height(36)
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.danger'))
                      .backgroundColor($r('app.color.danger_soft'))
                      .borderRadius(18)
                      .padding({ left: 16, right: 16 })
                      .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
                      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                      .onClick(() => {
                        this.confirmDelete(snap);
                      })
                  }
                  .width('100%')
                }
                .width('100%')
                .padding(14)
                .borderRadius(18)
                .backgroundColor($r('app.color.surface_card_solid'))
                .border({ width: 0.5, color: $r('app.color.border_hairline') })
              }, (snap: SnapshotEntryMeta) => snap.id)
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
