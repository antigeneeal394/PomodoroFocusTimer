import { CURRENT_DATA_SCHEMA_VERSION } from '../model/PomodoroModels';

export interface PrivacyInfoSheetParams {
  appVersionLabel: string;
  bottomSafeVp: number;
  leftSafeVp: number;
  rightSafeVp: number;
  onClose: () => void;
}

@Builder
function privacyBulletRow(line: string) {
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
}

@Builder
function privacySectionCard(title: string, line1: string, line2: string) {
  Column({ space: 8 }) {
    Text(title)
      .fontSize(14)
      .fontWeight(FontWeight.Bold)
      .fontColor($r('app.color.text_primary'))
      .width('100%')

    privacyBulletRow(line1)
    privacyBulletRow(line2)
  }
  .width('100%')
  .padding(16)
  .borderRadius(18)
  .backgroundColor($r('app.color.surface_card_solid'))
  .border({ width: 0.5, color: $r('app.color.border_hairline') })
}

@Builder
export function PrivacyInfoSheetBuilder(params: PrivacyInfoSheetParams) {
  Column() {
    Row({ space: 10 }) {
      Column({ space: 2 }) {
        Text('隐私保护与权限说明')
          .fontSize(20)
          .minFontSize(16)
          .maxFontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
        Text(`拾光专注 ${params.appVersionLabel} · 数据架构 v${CURRENT_DATA_SCHEMA_VERSION}`)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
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
          params.onClose();
        })
    }
    .width('100%')
    .padding({
      left: Math.max(18, params.leftSafeVp + 10),
      right: Math.max(18, params.rightSafeVp + 10),
      top: 12,
      bottom: 12
    })

    Scroll() {
      Column({ space: 12 }) {
        privacySectionCard(
          '一、纯本地离线与零数据收集',
          '拾光专注为纯本地离线工具，无需注册账号，不含广告与任何第三方统计 SDK，不会上传或共享您的专注记录与个人偏好。',
          '所有花园植物、时光记录与偏好设置均存储在本机 HarmonyOS 安全沙箱（el2）中，并自动维护本地双写镜像防丢失。'
        )

        privacySectionCard(
          '二、最小化系统权限说明（仅 2 项）',
          '后台代理提醒（PUBLISH_AGENT_REMINDER）：仅在开启「后台倒计时提醒」并启动专注时按需申请通知授权，用于应用退至后台后准时发送结束提醒。',
          '触感震动（VIBRATE）：用于圆环调时微触感与专注完成提醒，可在设置中随时关闭。不申请相机、定位、通讯录、传感器或跨设备敏感权限。'
        )

        privacySectionCard(
          '三、您的数据掌控权',
          '已接入 HarmonyOS 原生 BackupExtensionAbility，是否参与系统云备份或手机克隆完全由您在系统设置中控制。',
          '您可随时导出标准 JSON 备份文件，或一键清空全部本地专注记录。'
        )
      }
      .width('100%')
      .padding({
        left: Math.max(18, params.leftSafeVp + 10),
        right: Math.max(18, params.rightSafeVp + 10),
        top: 4,
        bottom: Math.max(24, params.bottomSafeVp + 14)
      })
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
