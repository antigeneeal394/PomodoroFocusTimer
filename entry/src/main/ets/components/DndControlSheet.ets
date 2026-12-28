import { cloneSettings, TimerSettings } from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct DndControlSheet {
  @StorageProp(StoreKeys.DND_ENABLED) dndEnabled: boolean = true;
  @StorageProp(StoreKeys.DND_ACTIVE) dndActive: boolean = false;
  @StorageProp(StoreKeys.DND_RINGER_STATUS) ringerStatus: string = '未检测';
  @StorageProp(StoreKeys.DND_SYSTEM_QUIET) systemQuiet: boolean = false;
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @State inlineTip: string = '';
  onClose?: () => void;

  private controller: PomodoroController = PomodoroController.getInstance();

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
    if (!this.dndEnabled) {
      return '当前已关闭 · 专注期间保持正常提醒';
    }
    if (this.dndActive) {
      return '免打扰生效中 · 专注结束或暂停自动恢复';
    }
    return '已开启 · 开始专注倒计时后自动启动';
  }

  build() {
    Column() {
      // Sticky Header
      Row({ space: 12 }) {
        Column({ space: 3 }) {
          Row({ space: 8 }) {
            Text('专注免打扰')
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))

            Text(this.dndActive ? '生效中' : (this.dndEnabled ? '已开启' : '已关闭'))
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.dndEnabled ? $r('app.color.accent_dnd') : $r('app.color.text_tertiary'))
              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
              .borderRadius(10)
              .backgroundColor(this.dndEnabled ? $r('app.color.accent_dnd_soft') : $r('app.color.surface_pill'))
          }

          Text(this.getStatusSummary())
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button('完成')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.accent_dnd'))
          .backgroundColor($r('app.color.accent_dnd_soft'))
          .height(34)
          .padding({ left: 16, right: 16 })
          .borderRadius(17)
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
          // Master Switch Card
          Row() {
            Row({ space: 12 }) {
              Stack({ alignContent: Alignment.Center }) {
                Column()
                  .backgroundColor(this.dndEnabled ? $r('app.color.accent_dnd_fill') : $r('app.color.surface_pill'))
                  .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                  .width(38)
                  .height(38)
                  .borderRadius(19)
                Image($r('app.media.ic_dnd'))
                  .width(18)
                  .height(18)
                  .fillColor(this.dndEnabled ? '#FFFFFF' : $r('app.color.text_tertiary'))
              }

              Column({ space: 2 }) {
                Text('专注时自动启动免打扰')
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                Text('仅在专注运行期间生效，休息时自动恢复')
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
            }
            .layoutWeight(1)
            .padding({ right: 10 })

            Toggle({ type: ToggleType.Switch, isOn: this.dndEnabled })
              .selectedColor($r('app.color.accent_dnd_fill'))
              .onChange((val: boolean) => {
                if (val !== this.controller.getSettings().dndEnabled) {
                  this.controller.setDndEnabled(val, false);
                }
              })
          }
          .border({
            width: this.dndEnabled ? 1.2 : 0.5,
            color: this.dndEnabled ? $r('app.color.accent_dnd') : $r('app.color.border_hairline')
          })
          .animation({ duration: 180, curve: Curve.FastOutSlowIn })
          .width('100%')
          .padding({ left: 14, right: 14, top: 14, bottom: 14 })
          .borderRadius(18)
          .backgroundColor($r('app.color.surface_card_solid'))

          // Sub-options Card
          Column() {
            Row() {
              Column({ space: 2 }) {
                Text('隐藏顶部状态栏')
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                Text('屏蔽状态栏消息图标与顶部横幅视觉干扰')
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              .padding({ right: 12 })

              Toggle({ type: ToggleType.Switch, isOn: this.currentSettings().dndHideStatusBar })
                .selectedColor($r('app.color.accent_dnd_fill'))
                .enabled(this.dndEnabled)
                .onChange((val: boolean) => {
                  if (val !== this.controller.getSettings().dndHideStatusBar) {
                    this.patchSettings((d: TimerSettings) => {
                      d.dndHideStatusBar = val;
                    });
                  }
                })
            }
            .width('100%')
            .padding({ top: 12, bottom: 12 })

            Divider()
              .color($r('app.color.divider_subtle'))
              .strokeWidth(0.5)

            Row() {
              Column({ space: 2 }) {
                Text('静默非必要交互震动')
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_primary'))
                Text('专注期间减少按钮触感震动，完成提示仍保留')
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              .padding({ right: 12 })

              Toggle({ type: ToggleType.Switch, isOn: this.currentSettings().dndMuteInteractiveFeedback })
                .selectedColor($r('app.color.accent_dnd_fill'))
                .enabled(this.dndEnabled)
                .onChange((val: boolean) => {
                  if (val !== this.controller.getSettings().dndMuteInteractiveFeedback) {
                    this.patchSettings((d: TimerSettings) => {
                      d.dndMuteInteractiveFeedback = val;
                    });
                  }
                })
            }
            .width('100%')
            .padding({ top: 12, bottom: 12 })
          }
          .opacity(this.dndEnabled ? 1.0 : 0.5)
          .animation({ duration: 180, curve: Curve.FastOutSlowIn })
          .width('100%')
          .padding({ left: 16, right: 16, top: 4, bottom: 4 })
          .borderRadius(18)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })

          // System Sound & DND Companion Card
          Column({ space: 10 }) {
            Row({ space: 8 }) {
              Column()
                .width(8)
                .height(8)
                .borderRadius(4)
                .backgroundColor(this.systemQuiet ? $r('app.color.accent_break') : $r('app.color.accent_warn'))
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
              .height(42)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_dnd'))
              .backgroundColor($r('app.color.accent_dnd_soft'))
              .borderRadius(21)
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
          .borderRadius(18)
          .backgroundColor($r('app.color.surface_card_solid'))
          .border({ width: 0.5, color: $r('app.color.border_hairline') })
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
