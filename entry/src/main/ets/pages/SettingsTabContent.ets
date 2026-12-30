import { cloneSettings, TimerSettings } from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { PrivacyInfoSheetBuilder } from '../components/PrivacyInfoSheet';

@Component
struct CleanStepperRow {
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop valueText: string = '';
  @Prop canMinus: boolean = true;
  @Prop canPlus: boolean = true;
  onMinus?: () => void;
  onPlus?: () => void;

  build() {
    Row({ space: 8 }) {
      Column({ space: 2 }) {
        Text(this.title)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.subtitle)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Row({ space: 6 }) {
        Button('-')
          .width(34)
          .height(34)
          .padding(0)
          .fontSize(17)
          .fontColor($r('app.color.text_primary'))
          .backgroundColor($r('app.color.surface_pill'))
          .borderRadius(17)
          .enabled(this.canMinus)
          .opacity(this.canMinus ? 1.0 : 0.35)
          .responseRegion({ x: -3, y: -3, width: 40, height: 40 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.90 })
          .accessibilityText(`减少${this.title}`)
          .onClick(() => {
            if (this.onMinus) {
              this.onMinus();
            }
          })

        Text(this.valueText)
          .fontSize(14)
          .minFontSize(11)
          .maxFontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .fontFeature('"tnum" 1')
          .width(50)
          .maxLines(1)
          .textAlign(TextAlign.Center)

        Button('+')
          .width(34)
          .height(34)
          .padding(0)
          .fontSize(17)
          .fontColor($r('app.color.text_primary'))
          .backgroundColor($r('app.color.surface_pill'))
          .borderRadius(17)
          .enabled(this.canPlus)
          .opacity(this.canPlus ? 1.0 : 0.35)
          .responseRegion({ x: -3, y: -3, width: 40, height: 40 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.90 })
          .accessibilityText(`增加${this.title}`)
          .onClick(() => {
            if (this.onPlus) {
              this.onPlus();
            }
          })
      }
    }
    .width('100%')
    .constraintSize({ minHeight: 52 })
    .padding({ top: 10, bottom: 10 })
  }
}

@Component
struct CleanToggleRow {
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop checked: boolean = false;
  onToggle?: (val: boolean) => void;

  build() {
    Row({ space: 10 }) {
      Column({ space: 2 }) {
        Text(this.title)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Text(this.subtitle)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Toggle({ type: ToggleType.Switch, isOn: this.checked })
        .selectedColor($r('app.color.accent_focus_fill'))
        .accessibilityText(this.title)
        .onChange((val: boolean) => {
          if (this.onToggle) {
            this.onToggle(val);
          }
        })
    }
    .width('100%')
    .constraintSize({ minHeight: 52 })
    .padding({ top: 10, bottom: 10 })
  }
}

@Component
export struct SettingsTabContent {
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.LEFT_SAFE_VP) leftSafeVp: number = 0;
  @StorageProp(StoreKeys.RIGHT_SAFE_VP) rightSafeVp: number = 0;
  @State showPrivacySheet: boolean = false;

  private controller: PomodoroController = PomodoroController.getInstance();

  private current(): TimerSettings {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getSettings() : this.controller.getSettings();
  }

  private patch(mutator: (draft: TimerSettings) => void): void {
    const next = cloneSettings(this.controller.getSettings());
    mutator(next);
    this.controller.updateSettings(next);
  }

  private confirmClearRecords(): void {
    this.getUIContext().showAlertDialog({
      title: '清空全部专注记录',
      message: '将移除花园中的全部植物与时光轴记录（标签和设置会保留），且无法撤销。确定清空吗？',
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '确认清空',
        fontColor: $r('app.color.danger'),
        action: () => {
          this.controller.clearAllRecords();
        }
      }
    });
  }

  @Builder
  privacySheetBuilder() {
    PrivacyInfoSheetBuilder({
      appVersionLabel: this.controller.getAppVersionLabel(),
      bottomSafeVp: this.bottomSafeVp,
      leftSafeVp: this.leftSafeVp,
      rightSafeVp: this.rightSafeVp,
      onClose: () => {
        this.showPrivacySheet = false;
      }
    })
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        // Clean Header
        Column({ space: 2 }) {
          Text('设置')
            .fontSize(26)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text('专注时长可在首页圆环直接拖动，这里仅保留常用偏好')
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding({ top: this.topSafeVp + 10 })

        // Group 1: Focus Rhythm
        Column() {
          Text('专注节奏')
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.accent_focus'))
            .width('100%')
            .margin({ bottom: 4 })

          CleanStepperRow({
            title: '短休息时长',
            subtitle: '每轮专注结束后的轻休息',
            valueText: `${this.current().breakMinutes} 分钟`,
            canMinus: this.current().breakMinutes > 1,
            canPlus: this.current().breakMinutes < 30,
            onMinus: () => {
              this.patch((d: TimerSettings) => {
                d.breakMinutes = Math.max(1, d.breakMinutes - 1);
              });
            },
            onPlus: () => {
              this.patch((d: TimerSettings) => {
                d.breakMinutes = Math.min(30, d.breakMinutes + 1);
              });
            }
          })

          Divider().color($r('app.color.divider_subtle')).strokeWidth(0.5)

          CleanToggleRow({
            title: '自动长休息',
            subtitle: `每完成 4 轮专注，自动切换为 ${this.current().longBreakMinutes} 分钟长休息`,
            checked: this.current().longBreakEnabled,
            onToggle: (val: boolean) => {
              if (val !== this.controller.getSettings().longBreakEnabled) {
                this.patch((d: TimerSettings) => {
                  d.longBreakEnabled = val;
                });
              }
            }
          })

          if (this.current().longBreakEnabled) {
            Divider().color($r('app.color.divider_subtle')).strokeWidth(0.5)

            CleanStepperRow({
              title: '长休息时长',
              subtitle: '深度恢复精力，适合远眺与拉伸',
              valueText: `${this.current().longBreakMinutes} 分钟`,
              canMinus: this.current().longBreakMinutes > 10,
              canPlus: this.current().longBreakMinutes < 45,
              onMinus: () => {
                this.patch((d: TimerSettings) => {
                  d.longBreakMinutes = Math.max(10, d.longBreakMinutes - 5);
                });
              },
              onPlus: () => {
                this.patch((d: TimerSettings) => {
                  d.longBreakMinutes = Math.min(45, d.longBreakMinutes + 5);
                });
              }
            })
          }

          Divider().color($r('app.color.divider_subtle')).strokeWidth(0.5)

          CleanStepperRow({
            title: '每日专注目标',
            subtitle: '在专注花园展示今日达成进度',
            valueText: `${this.current().dailyGoalMinutes} 分钟`,
            canMinus: this.current().dailyGoalMinutes > 30,
            canPlus: this.current().dailyGoalMinutes < 480,
            onMinus: () => {
              this.patch((d: TimerSettings) => {
                d.dailyGoalMinutes = Math.max(30, d.dailyGoalMinutes - 30);
              });
            },
            onPlus: () => {
              this.patch((d: TimerSettings) => {
                d.dailyGoalMinutes = Math.min(480, d.dailyGoalMinutes + 30);
              });
            }
          })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 6 })
        .borderRadius(22)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // Group 2: Focus Experience
        Column() {
          Text('专注体验')
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.accent_focus'))
            .width('100%')
            .margin({ bottom: 4 })

          CleanToggleRow({
            title: '深度专注模式',
            subtitle: '专注满 1 分钟后中途放弃，当前植物将枯萎留痕',
            checked: this.current().strictModeEnabled,
            onToggle: (val: boolean) => {
              if (val !== this.controller.getSettings().strictModeEnabled) {
                this.patch((d: TimerSettings) => {
                  d.strictModeEnabled = val;
                });
              }
            }
          })

          Divider().color($r('app.color.divider_subtle')).strokeWidth(0.5)

          CleanToggleRow({
            title: '专注后自动开始休息',
            subtitle: '无需手动确认，顺滑进入休息倒计时',
            checked: this.current().autoStartBreak,
            onToggle: (val: boolean) => {
              if (val !== this.controller.getSettings().autoStartBreak) {
                this.patch((d: TimerSettings) => {
                  d.autoStartBreak = val;
                });
              }
            }
          })

          Divider().color($r('app.color.divider_subtle')).strokeWidth(0.5)

          CleanToggleRow({
            title: '专注时保持屏幕常亮',
            subtitle: '置于桌面陪伴学习，防止自动息屏',
            checked: this.current().keepScreenOn,
            onToggle: (val: boolean) => {
              if (val !== this.controller.getSettings().keepScreenOn) {
                this.patch((d: TimerSettings) => {
                  d.keepScreenOn = val;
                });
              }
            }
          })

          Divider().color($r('app.color.divider_subtle')).strokeWidth(0.5)

          CleanToggleRow({
            title: '专注免打扰模式',
            subtitle: '专注期间自动隐藏顶部状态栏并静默非必要交互震动',
            checked: this.current().dndEnabled,
            onToggle: (val: boolean) => {
              if (val !== this.controller.getSettings().dndEnabled) {
                this.controller.setDndEnabled(val, false);
              }
            }
          })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 6 })
        .borderRadius(22)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // Group 3: Sound & Native HarmonyOS Reminders
        Column() {
          Text('声音与系统提醒')
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.accent_focus'))
            .width('100%')
            .margin({ bottom: 4 })

          CleanToggleRow({
            title: '白噪音随计时自动暂停',
            subtitle: '计时暂停或结束时同步静音自然声景',
            checked: this.current().pauseSoundWithTimer,
            onToggle: (val: boolean) => {
              if (val !== this.controller.getSettings().pauseSoundWithTimer) {
                this.patch((d: TimerSettings) => {
                  d.pauseSoundWithTimer = val;
                });
              }
            }
          })

          Divider().color($r('app.color.divider_subtle')).strokeWidth(0.5)

          CleanToggleRow({
            title: '完成提示音与触感震动',
            subtitle: '拨盘刻度微触感与收获植物的清脆钟声',
            checked: this.current().soundEnabled || this.current().vibrationEnabled,
            onToggle: (val: boolean) => {
              const prev = this.controller.getSettings().soundEnabled || this.controller.getSettings().vibrationEnabled;
              if (val !== prev) {
                this.patch((d: TimerSettings) => {
                  d.soundEnabled = val;
                  d.vibrationEnabled = val;
                });
              }
            }
          })

          Divider().color($r('app.color.divider_subtle')).strokeWidth(0.5)

          CleanToggleRow({
            title: '后台倒计时提醒',
            subtitle: `退至后台也能准时提醒（${this.controller.getReminderStatus()}）`,
            checked: this.current().reminderEnabled,
            onToggle: (val: boolean) => {
              if (val !== this.controller.getSettings().reminderEnabled) {
                this.patch((d: TimerSettings) => {
                  d.reminderEnabled = val;
                });
              }
            }
          })

          Divider().color($r('app.color.divider_subtle')).strokeWidth(0.5)

          CleanToggleRow({
            title: '鸿蒙实况窗同步',
            subtitle: `状态栏与锁屏实时展示倒计时（${this.controller.getLiveViewStatus()}）`,
            checked: this.current().liveViewEnabled,
            onToggle: (val: boolean) => {
              if (val !== this.controller.getSettings().liveViewEnabled) {
                this.patch((d: TimerSettings) => {
                  d.liveViewEnabled = val;
                });
              }
            }
          })

          Divider().color($r('app.color.divider_subtle')).strokeWidth(0.5)

          Row({ space: 8 }) {
            Column({ space: 2 }) {
              Text('系统声音与全局免打扰')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text('如需屏蔽来电与三方弹窗，可一键前往系统设置')
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Image($r('app.media.ic_chevron_right'))
              .width(16)
              .height(16)
              .fillColor($r('app.color.text_tertiary'))
          }
          .width('100%')
          .constraintSize({ minHeight: 52 })
          .padding({ top: 10, bottom: 10 })
          .accessibilityGroup(true)
          .accessibilityText('系统声音与全局免打扰，前往系统设置')
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
          .onClick(() => {
            this.controller.openSystemDndSettings().catch(() => {});
          })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 6 })
        .borderRadius(22)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // Group 4: Data & About
        Column({ space: 10 }) {
          Text('数据与隐私')
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.accent_focus'))
            .width('100%')

          Row({ space: 10 }) {
            Button('导出 JSON 备份')
              .layoutWeight(1)
              .height(42)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_focus'))
              .backgroundColor($r('app.color.accent_focus_soft'))
              .borderRadius(16)
              .padding({ left: 8, right: 8 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
              .onClick(() => {
                this.controller.exportJsonBackup().catch(() => {});
              })

            Button('导入备份恢复')
              .layoutWeight(1)
              .height(42)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .backgroundColor($r('app.color.surface_pill'))
              .borderRadius(16)
              .padding({ left: 8, right: 8 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
              .onClick(() => {
                this.controller.importJsonBackup().catch(() => {});
              })
          }
          .width('100%')

          Row({ space: 8 }) {
            Column({ space: 2 }) {
              Text('隐私保护与权限说明')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(`纯本地离线 · 桌面卡片 ${this.controller.getWidgetCount()} 张 · ${this.controller.getAppVersionLabel()}`)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Image($r('app.media.ic_chevron_right'))
              .width(16)
              .height(16)
              .fillColor($r('app.color.text_tertiary'))
          }
          .width('100%')
          .constraintSize({ minHeight: 48 })
          .padding({ top: 6, bottom: 4 })
          .accessibilityGroup(true)
          .accessibilityText('隐私保护与权限说明')
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
          .onClick(() => {
            this.showPrivacySheet = true;
          })
          .bindSheet($$this.showPrivacySheet, this.privacySheetBuilder(), {
            detents: [SheetSize.MEDIUM, SheetSize.LARGE],
            dragBar: true,
            scrollSizeMode: ScrollSizeMode.CONTINUOUS,
            backgroundColor: $r('app.color.page_bg'),
            blurStyle: BlurStyle.NONE,
            preferType: SheetType.CENTER
          })

          Button('清空全部专注记录')
            .width('100%')
            .height(42)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.danger'))
            .backgroundColor($r('app.color.danger_soft'))
            .borderRadius(16)
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
            .onClick(() => {
              this.confirmClearRecords();
            })
        }
        .width('100%')
        .padding(16)
        .borderRadius(22)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })
      }
      .width('100%')
      .constraintSize({ maxWidth: 680 })
      .padding({
        left: Math.max(18, this.leftSafeVp + 10),
        right: Math.max(18, this.rightSafeVp + 10),
        bottom: 112 + this.bottomSafeVp
      })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .backgroundColor($r('app.color.page_bg'))
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }
}
