import { CURRENT_DATA_SCHEMA_VERSION } from '../model/PomodoroModels';
import { StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct PrivacyInfoSheet {
  @StorageProp(StoreKeys.APP_VERSION_LABEL) appVersionLabel: string = 'v1.0.0';
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  onClose?: () => void;

  @Builder
  sectionCard(title: string, items: string[]) {
    Column({ space: 8 }) {
      Text(title)
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

      ForEach(items, (line: string, idx: number) => {
        Row({ space: 8 }) {
          Column()
            .width(5)
            .height(5)
            .borderRadius(3)
            .backgroundColor($r('app.color.accent_focus'))
            .margin({ top: 6 })
          Text(line)
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .lineHeight(18)
            .layoutWeight(1)
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
      }, (line: string, idx: number) => `${title}_${idx}`)
    }
    .width('100%')
    .padding(16)
    .borderRadius(18)
    .backgroundColor($r('app.color.surface_card_solid'))
    .border({ width: 0.5, color: $r('app.color.border_hairline') })
  }

  build() {
    Column() {
      // Sticky Header
      Row({ space: 10 }) {
        Column({ space: 2 }) {
          Text('隐私保护与权限说明')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text(`番茄专注 ${this.appVersionLabel} · 数据架构 v${CURRENT_DATA_SCHEMA_VERSION}`)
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
        Column({ space: 12 }) {
          this.sectionCard('一、本地优先与零数据收集承诺', [
            '本应用为纯本地离线效率工具，不要求注册登录账号，不内置第三方广告或行为统计 SDK，不会向任何开发者服务器收集、上传或共享您的任务、专注统计与个人偏好。',
            '您的任务清单、自定义分类、专注历史与设置均加密存储在本机 HarmonyOS 应用沙箱（el2）中，并仅在本地留存双写镜像与定时快照以防升级丢失数据。'
          ])

          this.sectionCard('二、系统权限最小化使用说明', [
            '通知与后台代理提醒（PUBLISH_AGENT_REMINDER）：仅在开启「后台代理倒计时提醒」并启动专注时按需申请，用于在应用退至后台后准时发送计时结束提醒。',
            '触感震动（VIBRATE）：用于按键微震动与番茄钟结束震动提示，可在设置中随时关闭。',
            '加速度传感器（ACCELEROMETER）：仅在您主动开启「翻转手机自动专注」时在本地实时检测扣放/拿起姿态，关闭开关即停止监听，不记录或上传任何传感器数据。',
            '跨设备分布式协同（DISTRIBUTED_DATASYNC）：仅在您主动开启「跨设备分布式同步」时按需向您弹窗申请授权，仅在同一华为账号的局域可信设备间同步当前计时状态，随时可关闭。'
          ])

          this.sectionCard('三、您的数据掌控权', [
            '云备份与手机克隆：已接入 HarmonyOS 原生 BackupExtensionAbility，是否参与系统云备份或手机克隆完全由您在系统设置中自主控制。',
            '导出与清空：您可以随时在设置中导出标准 JSON 完整备份或 CSV 统计表格，也可随时删除任意快照或一键清空本地专注历史记录。'
          ])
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
