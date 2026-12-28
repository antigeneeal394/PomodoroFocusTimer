import {
  cloneSettings,
  CURRENT_DATA_SCHEMA_VERSION,
  getAutoSnapshotFrequencyLabel,
  getClockStyleLabel,
  LandscapeClockMode,
  LandscapeClockStyle,
  TimerSettings
} from '../model/PomodoroModels';
import {
  stepBreakMinutesValue,
  stepDailyGoalMinutes,
  stepFocusMinutesValue,
  stepLongBreakMinutesValue
} from '../model/PomodoroAnalytics';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { SnapshotHistorySheet } from '../components/SnapshotHistorySheet';
import { PrivacyInfoSheetBuilder } from '../components/PrivacyInfoSheet';

@Component
export struct SettingsTabContent {
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.REMINDER_STATUS) reminderStatus: string = '待检测';
  @StorageProp(StoreKeys.LIVE_VIEW_STATUS) liveViewStatus: string = '未检测';
  @StorageProp(StoreKeys.WIDGET_COUNT) widgetCount: number = 0;
  @StorageProp(StoreKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.DND_ENABLED) dndEnabled: boolean = true;
  @StorageProp(StoreKeys.DND_ACTIVE) dndActive: boolean = false;
  @StorageProp(StoreKeys.DND_RINGER_STATUS) dndRingerStatus: string = '未检测';
  @StorageProp(StoreKeys.FLIP_STATUS) flipStatus: string = '未开启';
  @StorageProp(StoreKeys.DIST_SYNC_STATUS) distSyncStatus: string = '未开启';
  @StorageProp(StoreKeys.CLOUD_BACKUP_INFO) cloudBackupInfo: string = '已接入 · 随系统云备份与手机克隆自动迁移';
  @StorageProp(StoreKeys.DATA_PROTECTION_INFO) dataProtectionInfo: string = `数据架构 v${CURRENT_DATA_SCHEMA_VERSION} · 双写镜像与升级前快照保护中`;
  @StorageProp(StoreKeys.APP_VERSION_LABEL) appVersionLabel: string = 'v1.0.0';
  @StorageProp(StoreKeys.SNAPSHOT_COUNT) snapshotCount: number = 0;
  @StorageProp(StoreKeys.LAST_SNAPSHOT_TIME) lastSnapshotTime: string = '';

  @State showSnapshotSheet: boolean = false;
  @State showPrivacySheet: boolean = false;

  private controller: PomodoroController = PomodoroController.getInstance();
  private readonly clockStyles: LandscapeClockStyle[] = [
    LandscapeClockStyle.FLIP,
    LandscapeClockStyle.DUAL,
    LandscapeClockStyle.AURORA
  ];

  private currentSettings(): TimerSettings {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getSettings() : this.controller.getSettings();
  }

  private patchSettings(mutator: (draft: TimerSettings) => void): void {
    const next = cloneSettings(this.controller.getSettings());
    mutator(next);
    this.controller.updateSettings(next);
  }

  @Builder
  snapshotSheetBuilder() {
    SnapshotHistorySheet({
      onClose: () => {
        this.showSnapshotSheet = false;
      }
    })
  }

  @Builder
  privacySheetBuilder() {
    PrivacyInfoSheetBuilder({
      appVersionLabel: this.appVersionLabel,
      bottomSafeVp: this.bottomSafeVp,
      onClose: () => {
        this.showPrivacySheet = false;
      }
    })
  }

  @Builder
  stepperRow(
    title: string,
    subtitle: string,
    valueText: string,
    canMinus: boolean,
    canPlus: boolean,
    onMinus: () => void,
    onPlus: () => void,
    showDivider: boolean
  ) {
    Column() {
      Row() {
        Column({ space: 2 }) {
          Text(title)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text(subtitle)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .padding({ right: 8 })

        Row({ space: 8 }) {
          Button('-')
            .width(36)
            .height(36)
            .padding(0)
            .fontSize(18)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.surface_pill'))
            .borderRadius(18)
            .enabled(canMinus)
            .opacity(canMinus ? 1.0 : 0.4)
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.90 })
            .accessibilityText(`减少${title}`)
            .onClick(onMinus)

          Text(valueText)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .fontFeature('"tnum" 1')
            .width(64)
            .maxLines(1)
            .textAlign(TextAlign.Center)

          Button('+')
            .width(36)
            .height(36)
            .padding(0)
            .fontSize(18)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.surface_pill'))
            .borderRadius(18)
            .enabled(canPlus)
            .opacity(canPlus ? 1.0 : 0.4)
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.90 })
            .accessibilityText(`增加${title}`)
            .onClick(onPlus)
        }
      }
      .width('100%')
      .padding({ top: 12, bottom: 12 })

      if (showDivider) {
        Divider()
          .color($r('app.color.divider_subtle'))
          .strokeWidth(0.5)
      }
    }
  }

  @Builder
  toggleRow(title: string, subtitle: string, checked: boolean, onChange: (val: boolean) => void, showDivider: boolean) {
    Column() {
      Row() {
        Column({ space: 2 }) {
          Text(title)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Text(subtitle)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .padding({ right: 12 })

        Toggle({ type: ToggleType.Switch, isOn: checked })
          .selectedColor($r('app.color.accent_focus'))
          .onChange((val: boolean) => {
            onChange(val);
          })
      }
      .width('100%')
      .padding({ top: 12, bottom: 12 })

      if (showDivider) {
        Divider()
          .color($r('app.color.divider_subtle'))
          .strokeWidth(0.5)
      }
    }
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        // Header
        Column({ space: 3 }) {
          Text('偏好设置')
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text(`外观自动适配系统（当前：${this.isDark ? '深色模式' : '浅色模式'}）`)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding({ top: this.topSafeVp + 8 })

        // Section 1: Duration & Daily Goal Settings
        Column() {
          Text('时长与目标')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_secondary'))
            .width('100%')
            .padding({ bottom: 4 })

          this.stepperRow(
            '专注时长',
            '推荐 25 ~ 45 分钟保持高效心流',
            `${this.currentSettings().focusMinutes} 分钟`,
            this.currentSettings().focusMinutes > 1,
            this.currentSettings().focusMinutes < 90,
            () => {
              this.patchSettings((d: TimerSettings) => {
                d.focusMinutes = stepFocusMinutesValue(d.focusMinutes, false);
              });
            },
            () => {
              this.patchSettings((d: TimerSettings) => {
                d.focusMinutes = stepFocusMinutesValue(d.focusMinutes, true);
              });
            },
            true
          )

          this.stepperRow(
            '休息时长',
            '单轮专注结束后的短暂恢复时长',
            `${this.currentSettings().breakMinutes} 分钟`,
            this.currentSettings().breakMinutes > 1,
            this.currentSettings().breakMinutes < 60,
            () => {
              this.patchSettings((d: TimerSettings) => {
                d.breakMinutes = stepBreakMinutesValue(d.breakMinutes, false);
              });
            },
            () => {
              this.patchSettings((d: TimerSettings) => {
                d.breakMinutes = stepBreakMinutesValue(d.breakMinutes, true);
              });
            },
            true
          )

          this.toggleRow(
            '每 4 轮自动长休息',
            '完成第 4 个番茄后自动进入深度长休息，无需额外模式标签',
            this.currentSettings().longBreakEnabled,
            (val: boolean) => {
              if (val !== this.controller.getSettings().longBreakEnabled) {
                this.getUIContext().animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
                  this.patchSettings((d: TimerSettings) => { d.longBreakEnabled = val; });
                });
              }
            },
            true
          )

          if (this.currentSettings().longBreakEnabled) {
            Column() {
              this.stepperRow(
                '长休息时长',
                '推荐 15 ~ 25 分钟充分恢复专注精力',
                `${this.currentSettings().longBreakMinutes} 分钟`,
                this.currentSettings().longBreakMinutes > 10,
                this.currentSettings().longBreakMinutes < 60,
                () => {
                  this.patchSettings((d: TimerSettings) => {
                    d.longBreakMinutes = stepLongBreakMinutesValue(d.longBreakMinutes, false);
                  });
                },
                () => {
                  this.patchSettings((d: TimerSettings) => {
                    d.longBreakMinutes = stepLongBreakMinutesValue(d.longBreakMinutes, true);
                  });
                },
                true
              )
            }
            .width('100%')
            .transition(TransitionEffect.OPACITY
              .combine(TransitionEffect.translate({ y: -4 }))
              .animation({ duration: 200, curve: Curve.FastOutSlowIn }))
          }

          this.stepperRow(
            '每日专注目标',
            '达成目标时弹出庆祝激励（30 ~ 480 分钟）',
            `${this.currentSettings().dailyGoalMinutes} 分钟`,
            this.currentSettings().dailyGoalMinutes > 30,
            this.currentSettings().dailyGoalMinutes < 480,
            () => {
              this.patchSettings((d: TimerSettings) => {
                d.dailyGoalMinutes = stepDailyGoalMinutes(d.dailyGoalMinutes, false);
              });
            },
            () => {
              this.patchSettings((d: TimerSettings) => {
                d.dailyGoalMinutes = stepDailyGoalMinutes(d.dailyGoalMinutes, true);
              });
            },
            false
          )
        }
        .width('100%')
        .padding({ left: 18, right: 18, top: 16, bottom: 8 })
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // Section 1.5: Landscape Desk Clock (Countdown/Count-Up + 3 Styles + OLED Burn-in)
        Column() {
          Row() {
            Text('横屏专注时钟')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
            Blank()
            Text(getClockStyleLabel(this.currentSettings().landscapeClockStyle))
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_countup'))
          }
          .width('100%')
          .padding({ bottom: 4 })

          this.toggleRow(
            '默认以横屏进入全屏时钟',
            '已内置 60 秒 OLED 防烧屏微位移保护',
            this.currentSettings().landscapeClockEnabled,
            (val: boolean) => {
              if (val !== this.controller.getSettings().landscapeClockEnabled) {
                this.patchSettings((d: TimerSettings) => { d.landscapeClockEnabled = val; });
              }
            },
            true
          )

          // Mode Selector: Countdown vs Count-Up
          Column({ space: 8 }) {
            Text('横屏默认计时方式')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .width('100%')

            Row({ space: 6 }) {
              Button('倒计时')
                .layoutWeight(1)
                .height(34)
                .fontSize(13)
                .fontWeight(this.currentSettings().landscapeClockMode === LandscapeClockMode.COUNTDOWN
                  ? FontWeight.Medium : FontWeight.Regular)
                .fontColor(this.currentSettings().landscapeClockMode === LandscapeClockMode.COUNTDOWN
                  ? '#FFFFFF' : $r('app.color.text_secondary'))
                .backgroundColor(this.currentSettings().landscapeClockMode === LandscapeClockMode.COUNTDOWN
                  ? $r('app.color.accent_focus_fill') : $r('app.color.surface_pill'))
                .borderRadius(17)
                .onClick(() => {
                  this.patchSettings((d: TimerSettings) => {
                    d.landscapeClockMode = LandscapeClockMode.COUNTDOWN;
                  });
                })

              Button('正计时')
                .layoutWeight(1)
                .height(34)
                .fontSize(13)
                .fontWeight(this.currentSettings().landscapeClockMode === LandscapeClockMode.COUNT_UP
                  ? FontWeight.Medium : FontWeight.Regular)
                .fontColor(this.currentSettings().landscapeClockMode === LandscapeClockMode.COUNT_UP
                  ? '#FFFFFF' : $r('app.color.text_secondary'))
                .backgroundColor(this.currentSettings().landscapeClockMode === LandscapeClockMode.COUNT_UP
                  ? $r('app.color.accent_countup_fill') : $r('app.color.surface_pill'))
                .borderRadius(17)
                .onClick(() => {
                  this.patchSettings((d: TimerSettings) => {
                    d.landscapeClockMode = LandscapeClockMode.COUNT_UP;
                  });
                })
            }
            .width('100%')

            // 3 Desk Clock Face Styles
            Text('横屏表盘风格')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .width('100%')
              .padding({ top: 4 })

            Row({ space: 6 }) {
              ForEach(this.clockStyles, (st: LandscapeClockStyle) => {
                Button(getClockStyleLabel(st))
                  .layoutWeight(1)
                  .height(34)
                  .fontSize(12)
                  .fontWeight(this.currentSettings().landscapeClockStyle === st ? FontWeight.Medium : FontWeight.Regular)
                  .fontColor(this.currentSettings().landscapeClockStyle === st ? '#FFFFFF' : $r('app.color.text_secondary'))
                  .backgroundColor(this.currentSettings().landscapeClockStyle === st ? $r('app.color.accent_countup_fill') : $r('app.color.surface_pill'))
                  .borderRadius(17)
                  .padding({ left: 4, right: 4 })
                  .onClick(() => {
                    this.controller.setLandscapeClockStyle(st);
                  })
              }, (st: LandscapeClockStyle) => `${st}_${this.currentSettings().landscapeClockStyle === st}`)
            }
            .width('100%')

            Button('立即开启横屏时钟')
              .width('100%')
              .height(40)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_countup'))
              .backgroundColor($r('app.color.accent_countup_soft'))
              .borderRadius(20)
              .margin({ top: 4 })
              .onClick(() => {
                this.controller.prepareLandscapeClockEntry();
                this.getUIContext().getRouter().pushUrl({
                  url: 'pages/ImmersivePage',
                  params: { forceLandscape: true }
                }).catch(() => {});
              })
          }
          .width('100%')
          .padding({ top: 10, bottom: 10 })
        }
        .width('100%')
        .padding({ left: 18, right: 18, top: 16, bottom: 10 })
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // Section 2: Focus Experience (including Strict Mode & Reflection)
        Column() {
          Text('专注体验与纪律')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_secondary'))
            .width('100%')
            .padding({ bottom: 4 })

          this.toggleRow(
            '专注严格模式',
            `切出应用超过 ${this.currentSettings().strictAwayThresholdSec} 秒自动记录分心中断`,
            this.currentSettings().strictModeEnabled,
            (val: boolean) => {
              if (val !== this.controller.getSettings().strictModeEnabled) {
                this.patchSettings((d: TimerSettings) => { d.strictModeEnabled = val; });
              }
            },
            true
          )

          this.toggleRow(
            '专注完成 1 秒轻复盘',
            '结束时弹出心流状态标签，沉淀专注质量洞察',
            this.currentSettings().reflectionPromptEnabled,
            (val: boolean) => {
              if (val !== this.controller.getSettings().reflectionPromptEnabled) {
                this.patchSettings((d: TimerSettings) => { d.reflectionPromptEnabled = val; });
              }
            },
            true
          )

          this.toggleRow(
            '完成提示音',
            '专注或休息结束时播放钵音提示',
            this.currentSettings().soundEnabled,
            (val: boolean) => {
              if (val !== this.controller.getSettings().soundEnabled) {
                this.patchSettings((d: TimerSettings) => { d.soundEnabled = val; });
              }
            },
            true
          )

          this.toggleRow(
            '触感震动反馈',
            '操作按钮与结束时刻提供清晰震动',
            this.currentSettings().vibrationEnabled,
            (val: boolean) => {
              if (val !== this.controller.getSettings().vibrationEnabled) {
                this.patchSettings((d: TimerSettings) => { d.vibrationEnabled = val; });
              }
            },
            true
          )

          this.toggleRow(
            '自动开始休息',
            '专注结束后自动启动休息倒计时',
            this.currentSettings().autoStartBreak,
            (val: boolean) => {
              if (val !== this.controller.getSettings().autoStartBreak) {
                this.patchSettings((d: TimerSettings) => { d.autoStartBreak = val; });
              }
            },
            true
          )

          this.toggleRow(
            '自动开始下一轮专注',
            '休息结束后无缝进入下一番茄钟',
            this.currentSettings().autoStartFocus,
            (val: boolean) => {
              if (val !== this.controller.getSettings().autoStartFocus) {
                this.patchSettings((d: TimerSettings) => { d.autoStartFocus = val; });
              }
            },
            true
          )

          this.toggleRow(
            '专注时屏幕常亮',
            '倒计时或正计时运行期间避免自动息屏',
            this.currentSettings().keepScreenOn,
            (val: boolean) => {
              if (val !== this.controller.getSettings().keepScreenOn) {
                this.patchSettings((d: TimerSettings) => { d.keepScreenOn = val; });
              }
            },
            true
          )

          this.toggleRow(
            '暂停时静音白噪音',
            '暂停或结束专注时同步暂停背景环境音',
            this.currentSettings().pauseSoundWithTimer,
            (val: boolean) => {
              if (val !== this.controller.getSettings().pauseSoundWithTimer) {
                this.patchSettings((d: TimerSettings) => { d.pauseSoundWithTimer = val; });
              }
            },
            false
          )
        }
        .width('100%')
        .padding({ left: 18, right: 18, top: 16, bottom: 8 })
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // Section 2.5: Focus Do Not Disturb Mode
        Column() {
          Row() {
            Text('专注免打扰')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
            Blank()
            Text(this.dndActive ? '生效中' : (this.dndEnabled ? '待专注启用' : '已关闭'))
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.dndEnabled ? $r('app.color.accent_dnd') : $r('app.color.text_tertiary'))
          }
          .width('100%')
          .padding({ bottom: 4 })

          this.toggleRow(
            '使用时自动启动免打扰',
            '开始专注或正计时后自动开启，暂停或休息自动恢复',
            this.currentSettings().dndEnabled,
            (val: boolean) => {
              if (val !== this.controller.getSettings().dndEnabled) {
                this.controller.setDndEnabled(val);
              }
            },
            true
          )

          if (this.currentSettings().dndEnabled) {
            this.toggleRow(
              '隐藏顶部系统状态栏',
              '专注期间隔绝消息图标与横幅视觉打扰',
              this.currentSettings().dndHideStatusBar,
              (val: boolean) => {
                if (val !== this.controller.getSettings().dndHideStatusBar) {
                  this.patchSettings((d: TimerSettings) => { d.dndHideStatusBar = val; });
                }
              },
              true
            )

            this.toggleRow(
              '静默非必要交互震动',
              '专注运行中减少按钮触感打断心流',
              this.currentSettings().dndMuteInteractiveFeedback,
              (val: boolean) => {
                if (val !== this.controller.getSettings().dndMuteInteractiveFeedback) {
                  this.patchSettings((d: TimerSettings) => { d.dndMuteInteractiveFeedback = val; });
                }
              },
              true
            )
          }

          Row() {
            Column({ space: 2 }) {
              Text('系统声音与全局免打扰')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text(this.dndRingerStatus)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            .padding({ right: 12 })

            Button('去设置')
              .height(34)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_dnd'))
              .backgroundColor($r('app.color.accent_dnd_soft'))
              .borderRadius(17)
              .padding({ left: 14, right: 14 })
              .onClick(() => {
                this.controller.openSystemDndSettings().then((ok: boolean) => {
                  if (!ok) {
                    this.controller.showBanner('请在系统设置 -> 声音和振动中开启免打扰');
                  }
                }).catch(() => {
                  this.controller.showBanner('请在系统设置 -> 声音和振动中开启免打扰');
                });
              })
          }
          .width('100%')
          .padding({ top: 12, bottom: 12 })
        }
        .width('100%')
        .padding({ left: 18, right: 18, top: 16, bottom: 8 })
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // Section 3: HarmonyOS NEXT Native Capabilities
        Column() {
          Text('鸿蒙特色能力')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_secondary'))
            .width('100%')
            .padding({ bottom: 4 })

          this.toggleRow(
            '翻转手机自动专注',
            `SensorServiceKit · ${this.flipStatus}`,
            this.currentSettings().flipToFocusEnabled,
            (val: boolean) => {
              if (val !== this.controller.getSettings().flipToFocusEnabled) {
                this.patchSettings((d: TimerSettings) => { d.flipToFocusEnabled = val; });
              }
            },
            true
          )

          this.toggleRow(
            '跨设备分布式同步',
            `ArkData · ${this.distSyncStatus}`,
            this.currentSettings().distributedSyncEnabled,
            (val: boolean) => {
              if (val !== this.controller.getSettings().distributedSyncEnabled) {
                this.controller.setDistributedSyncEnabled(val);
              }
            },
            true
          )

          this.toggleRow(
            '后台代理倒计时提醒',
            `BackgroundTasksKit · ${this.reminderStatus}`,
            this.currentSettings().reminderEnabled,
            (val: boolean) => {
              if (val !== this.controller.getSettings().reminderEnabled) {
                this.patchSettings((d: TimerSettings) => { d.reminderEnabled = val; });
              }
            },
            true
          )

          this.toggleRow(
            '状态栏实况窗胶囊',
            `LiveViewKit · ${this.liveViewStatus}`,
            this.currentSettings().liveViewEnabled,
            (val: boolean) => {
              if (val !== this.controller.getSettings().liveViewEnabled) {
                this.patchSettings((d: TimerSettings) => { d.liveViewEnabled = val; });
              }
            },
            true
          )

          Row() {
            Column({ space: 2 }) {
              Text('桌面万能服务卡片')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text(`支持 2×2 / 2×4 规格 · 当前已添加 ${this.widgetCount} 张卡片`)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Button('立即同步')
              .height(34)
              .fontSize(12)
              .fontColor($r('app.color.accent_focus'))
              .backgroundColor($r('app.color.accent_focus_soft'))
              .borderRadius(17)
              .padding({ left: 12, right: 12 })
              .onClick(() => {
                this.controller.refreshSystemStatuses();
                this.controller.syncWidgetsNow().then((count: number) => {
                  this.controller.showBanner(count > 0 ? `已刷新 ${count} 张桌面卡片` : '卡片数据已更新，可在桌面长按图标添加卡片');
                }).catch(() => {});
              })
          }
          .width('100%')
          .padding({ top: 12, bottom: 12 })
        }
        .width('100%')
        .padding({ left: 18, right: 18, top: 16, bottom: 8 })
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // Section 3.5: Native System Cloud Backup / Phone Clone + Local JSON/CSV Export
        Column({ space: 12 }) {
          Row() {
            Text('数据备份与迁移')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
            Blank()
            Text('鸿蒙原生备份')
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_break'))
          }
          .width('100%')

          Row({ space: 10 }) {
            Column({ space: 3 }) {
              Text('版本升级数据保护')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text(this.dataProtectionInfo)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .lineHeight(17)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Text('保护中')
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_warn'))
              .padding({ left: 9, right: 9, top: 4, bottom: 4 })
              .borderRadius(10)
              .backgroundColor($r('app.color.accent_warn_soft'))
          }
          .width('100%')

          Divider()
            .color($r('app.color.divider_subtle'))
            .strokeWidth(0.5)

          Row({ space: 10 }) {
            Column({ space: 3 }) {
              Text('鸿蒙整机云备份 & 手机克隆')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text(this.cloudBackupInfo)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .lineHeight(17)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Text('已就绪')
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_break'))
              .padding({ left: 9, right: 9, top: 4, bottom: 4 })
              .borderRadius(10)
              .backgroundColor($r('app.color.accent_break_soft'))
          }
          .width('100%')

          Divider()
            .color($r('app.color.divider_subtle'))
            .strokeWidth(0.5)

          // Rolling Local Auto-Snapshots & Rollback Entry
          Row({ space: 10 }) {
            Column({ space: 3 }) {
              Text('本地定时快照与回滚')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text(`频率：${getAutoSnapshotFrequencyLabel(this.currentSettings().autoSnapshotFrequency)} · 已留存 ${this.snapshotCount} 份${this.lastSnapshotTime.length > 0 ? `（最近 ${this.lastSnapshotTime}）` : ''}`)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .lineHeight(17)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Button('管理 / 回滚')
              .height(34)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_break'))
              .backgroundColor($r('app.color.accent_break_soft'))
              .borderRadius(17)
              .padding({ left: 12, right: 12 })
              .onClick(() => {
                this.showSnapshotSheet = true;
              })
              .bindSheet($$this.showSnapshotSheet, this.snapshotSheetBuilder(), {
                detents: [SheetSize.LARGE, SheetSize.MEDIUM],
                backgroundColor: $r('app.color.page_bg'),
                blurStyle: BlurStyle.Thick,
                showClose: false
              })
          }
          .width('100%')

          Divider()
            .color($r('app.color.divider_subtle'))
            .strokeWidth(0.5)

          Text('除系统整机备份与本地自动快照外，也可随时手动导出 JSON 完整备份或 CSV 统计表格。')
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(17)
            .width('100%')

          Row({ space: 10 }) {
            Button('导出 JSON 备份')
              .layoutWeight(1)
              .height(40)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent_focus'))
              .backgroundColor($r('app.color.accent_focus_soft'))
              .borderRadius(20)
              .onClick(() => {
                this.controller.exportJsonBackup();
              })

            Button('导入 JSON 恢复')
              .layoutWeight(1)
              .height(40)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .backgroundColor($r('app.color.surface_pill'))
              .borderRadius(20)
              .onClick(() => {
                this.controller.importJsonBackup();
              })
          }
          .width('100%')

          Button('导出专注历史 CSV 表格')
            .width('100%')
            .height(40)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.accent_break'))
            .backgroundColor($r('app.color.accent_break_soft'))
            .borderRadius(20)
            .onClick(() => {
              this.controller.exportCsvRecords();
            })
        }
        .width('100%')
        .padding(18)
        .borderRadius(24)
        .backgroundColor($r('app.color.surface_card_solid'))
        .border({ width: 0.5, color: $r('app.color.border_hairline') })

        // Section 4: Maintenance & Reset
        Column({ space: 10 }) {
          Button('恢复默认时长与体验设置')
            .width('100%')
            .height(44)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.surface_card'))
            .borderRadius(18)
            .border({ width: 0.5, color: $r('app.color.border_hairline') })
            .onClick(() => {
              this.getUIContext().showAlertDialog({
                title: '恢复默认配置',
                message: '确定将专注时长、免打扰、白噪音配方及各项体验开关恢复为初始默认值吗？您的任务列表与专注历史不会被删除。',
                primaryButton: {
                  value: '取消',
                  action: () => {}
                },
                secondaryButton: {
                  value: '确认恢复',
                  fontColor: '#E54D3C',
                  action: () => {
                    this.controller.resetSettingsToDefault();
                  }
                }
              });
            })

          Button('清空专注历史统计数据')
            .width('100%')
            .height(44)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.danger'))
            .backgroundColor($r('app.color.surface_card'))
            .borderRadius(18)
            .border({ width: 0.5, color: $r('app.color.border_hairline') })
            .onClick(() => {
              this.getUIContext().showAlertDialog({
                title: '清空历史记录',
                message: '确定要清空所有已记录的专注时长与趋势统计吗？任务列表不会被删除。',
                primaryButton: {
                  value: '取消',
                  action: () => {}
                },
                secondaryButton: {
                  value: '清空',
                  fontColor: '#E03E3E',
                  action: () => {
                    this.controller.clearAllRecords();
                  }
                }
              });
            })

          Button('隐私保护与权限说明')
            .width('100%')
            .height(44)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.surface_card'))
            .borderRadius(18)
            .border({ width: 0.5, color: $r('app.color.border_hairline') })
            .onClick(() => {
              this.showPrivacySheet = true;
            })
            .bindSheet($$this.showPrivacySheet, this.privacySheetBuilder(), {
              detents: [SheetSize.LARGE, SheetSize.MEDIUM],
              backgroundColor: $r('app.color.page_bg'),
              blurStyle: BlurStyle.Thick,
              showClose: false
            })

          Text(`番茄专注 ${this.appVersionLabel} · 数据架构 v${CURRENT_DATA_SCHEMA_VERSION}`)
            .fontSize(11)
            .fontColor($r('app.color.text_tertiary'))
            .textAlign(TextAlign.Center)
            .width('100%')
            .padding({ top: 6 })
        }
        .width('100%')
        .padding({ bottom: 96 + this.bottomSafeVp })
      }
      .width('100%')
      .constraintSize({ maxWidth: 680 })
      .padding({ left: 20, right: 20 })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .backgroundColor($r('app.color.page_bg'))
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }
}
