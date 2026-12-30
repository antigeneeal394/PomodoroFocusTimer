import { cloneSettings, TimerSettings } from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct DndControlSheet {
  onClose?: () => void;

  @StorageProp(StoreKeys.DND_ENABLED) dndEnabled: boolean = false;
  @StorageProp(StoreKeys.DND_ACTIVE) dndActive: boolean = false;
  @StorageProp(StoreKeys.RINGER_STATUS) ringerStatus: string = '未检测';
  @StorageProp(StoreKeys.SYSTEM_QUIET) systemQuiet: boolean = false;
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.LEFT_SAFE_VP) leftSafeVp: number = 0;
  @StorageProp(StoreKeys.RIGHT_SAFE_VP) rightSafeVp: number = 0;

  @State inlineTip: string = '';

  private controller: PomodoroController = PomodoroController.getInstance();

  aboutToAppear(): void {
    this.controller.refreshRingerStatus();
  }

  private currentSettings(): TimerSettings {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getSettings() : this.controller.getSettings();
  }

  private patchSettings(mutator: (draft: TimerSettings) => void): void {
    const next = cloneSettings(this.controller.getSettings());
    mutator(next);
    this.controller.updateSettings(next);
  }

  private getStatusSummary(): string {
    if (this.dndActive) {
      return '免打扰生效中 · 暂停或休息时自动恢复';
    }
    if (this.dndEnabled) {
      return '已开启 · 开始专注或正计时后自动启动';
    }
    return '已关闭 · 开启后专注期间自动减少视觉与触感干扰';
  }

  build() {
    Column() {
      // Header
      Row({ space: 10 }) {
        Column({ space: 2 }) {
          Row({ space: 8 }) {
            Text('专注免打扰')
              .fontSize(19)
              .minFontSize(16)
              .maxFontSize(19)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .flexShrink(1)
            if (this.dndActive) {
              Text('生效中')
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.accent_countup'))
                .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                .borderRadius(9)
                .backgroundColor($r('app.color.accent_countup_soft'))
                .maxLines(1)
                .flexShrink(0)
            } else if (this.dndEnabled) {
              Text('待命')
                .fontSize(11)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.accent_focus'))
                .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                .borderRadius(9)
                .backgroundColor($r('app.color.accent_focus_soft'))
                .maxLines(1)
                .flexShrink(0)
            }
          }

          Text(this.getStatusSummary())
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button('完成')
          .height(34)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.accent_countup'))
          .backgroundColor($r('app.color.accent_countup_soft'))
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
      .padding({
        left: Math.max(18, this.leftSafeVp + 10),
        right: Math.max(18, this.rightSafeVp + 10),
        top: 14,
        bottom: 12
      })

      // Scrollable Body
      Scroll() {
        Column({ space: 14 }) {
          // 1. Master Focus DND Switch Card
          Row({ space: 12 }) {
            Stack({ alignContent: Alignment.Center }) {
              Column()
                .backgroundColor(this.dndEnabled ? $r('app.color.accent_countup_fill') : $r('app.color.surface_pill'))
                .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                .width(40)
                .height(40)
                .borderRadius(20)
              Image($r('app.media.ic_dnd'))
                .width(19)
                .height(19)
                .fillColor(this.dndEnabled ? '#FFFFFF' : $r('app.color.text_tertiary'))
            }

            Column({ space: 2 }) {
              Text('专注时自动启动免打扰')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text('仅在专注与自由正计时运行期生效，暂停或休息自动恢复')
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Toggle({ type: ToggleType.Switch, isOn: this.dndEnabled })
              .selectedColor($r('app.color.accent_countup_fill'))
              .accessibilityText('专注时自动启动免打扰')
              .onChange((val: boolean) => {
                if (val !== this.controller.getSettings().dndEnabled) {
                  this.controller.setDndEnabled(val, false);
                }
              })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 14, bottom: 14 })
          .borderRadius(20)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({
            width: this.dndEnabled ? 1.2 : 0.5,
            color: this.dndEnabled ? $r('app.color.accent_countup') : $r('app.color.border_hairline')
          })

          // 2. Fine-Grained DND Behavior Card
          Column() {
            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('隐藏顶部状态栏')
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                Text('屏蔽消息角标与顶部视觉干扰，退出专注自动恢复')
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Toggle({ type: ToggleType.Switch, isOn: this.currentSettings().hideStatusBarInFocus })
                .selectedColor($r('app.color.accent_countup_fill'))
                .enabled(this.dndEnabled)
                .accessibilityText('隐藏顶部状态栏')
                .onChange((val: boolean) => {
                  if (val !== this.controller.getSettings().hideStatusBarInFocus) {
                    this.patchSettings((d: TimerSettings) => {
                      d.hideStatusBarInFocus = val;
                    });
                  }
                })
            }
            .width('100%')
            .constraintSize({ minHeight: 54 })
            .padding({ top: 10, bottom: 10 })

            Divider().color($r('app.color.divider_subtle')).strokeWidth(0.5)

            Row({ space: 10 }) {
              Column({ space: 2 }) {
                Text('静默非必要交互震动')
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                Text('专注期间暂停按键微触感，完成时的收获提醒仍保留')
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Toggle({ type: ToggleType.Switch, isOn: this.currentSettings().dndMuteInteractiveFeedback })
                .selectedColor($r('app.color.accent_countup_fill'))
                .enabled(this.dndEnabled)
                .accessibilityText('静默非必要交互震动')
                .onChange((val: boolean) => {
                  if (val !== this.controller.getSettings().dndMuteInteractiveFeedback) {
                    this.patchSettings((d: TimerSettings) => {
                      d.dndMuteInteractiveFeedback = val;
                    });
                  }
                })
            }
            .width('100%')
            .constraintSize({ minHeight: 54 })
            .padding({ top: 10, bottom: 10 })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 4, bottom: 4 })
          .borderRadius(20)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })
          .opacity(this.dndEnabled ? 1.0 : 0.48)

          // 3. System Ringer & Global DND Companion Card
          Column({ space: 10 }) {
            Row({ space: 8 }) {
              Column()
                .width(8)
                .height(8)
                .borderRadius(4)
                .backgroundColor(this.systemQuiet ? $r('app.color.accent_focus') : $r('app.color.accent_warn'))
              Text(this.ringerStatus)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
            }
            .width('100%')

            Text('受鸿蒙三方应用安全规范限制，如需屏蔽系统来电与第三方消息弹窗，可一键前往系统设置开启全局免打扰。')
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .lineHeight(18)
              .width('100%')

            Button('前往系统声音与免打扰设置')
              .width('100%')
              .height(44)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_countup'))
              .backgroundColor($r('app.color.accent_countup_soft'))
              .borderRadius(22)
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
              .onClick(() => {
                this.inlineTip = '';
                this.controller.openSystemDndSettings().then((ok: boolean) => {
                  if (ok) {
                    if (this.onClose) {
                      this.onClose();
                    }
                  } else {
                    this.inlineTip = '当前预览环境无法跳转，请在真机「系统设置 -> 声音和振动」中开启免打扰';
                  }
                }).catch(() => {
                  this.inlineTip = '当前预览环境无法跳转，请在真机「系统设置 -> 声音和振动」中开启免打扰';
                });
              })

            if (this.inlineTip.length > 0) {
              Text(this.inlineTip)
                .fontSize(12)
                .fontColor($r('app.color.accent_warn'))
                .width('100%')
            }
          }
          .width('100%')
          .padding(16)
          .borderRadius(20)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })
        }
        .width('100%')
        .padding({
          left: Math.max(18, this.leftSafeVp + 10),
          right: Math.max(18, this.rightSafeVp + 10),
          top: 4,
          bottom: Math.max(24, this.bottomSafeVp + 14)
        })
      }
      .width('100%')
      .layoutWeight(1)
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)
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
