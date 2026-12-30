import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import BuildProfile from 'BuildProfile';
import { TimerPhase } from '../model/PomodoroModels';

const DOMAIN = 0x0001;
const TAG = 'ReminderService';

export class ReminderService {
  private activeReminderId: number = -1;
  private hasCleanedStaleReminders: boolean = false;
  private notificationGranted: boolean = false;
  private hasRequestedOnce: boolean = false;
  private statusText: string = '待开启专注后按需授权';

  getStatusText(): string {
    return this.statusText;
  }

  // Silent status check on cold start — never pops a system permission dialog unprompted (AppGallery compliance)
  async checkNotificationStatus(): Promise<boolean> {
    if (!canIUse('SystemCapability.Notification.Notification')) {
      this.notificationGranted = false;
      this.statusText = '当前设备不支持通知能力';
      return false;
    }
    try {
      const enabled = await notificationManager.isNotificationEnabled();
      this.notificationGranted = enabled;
      this.statusText = enabled ? '已就绪（通知已授权）' : '未授权（开启专注时按需申请）';
      return enabled;
    } catch (err) {
      const bizErr = err as BusinessError;
      this.notificationGranted = false;
      this.statusText = `待真机检测 (${bizErr.code})`;
      hilog.debug(DOMAIN, TAG, `checkNotificationStatus skipped: ${bizErr.code} ${bizErr.message}`);
      return false;
    }
  }

  // On-demand notification authorization triggered only by explicit user action
  async ensureNotificationPermission(context: common.UIAbilityContext | null, forcePrompt: boolean = false): Promise<boolean> {
    if (!context) {
      return false;
    }
    if (!canIUse('SystemCapability.Notification.Notification')) {
      this.notificationGranted = false;
      this.statusText = '当前设备不支持通知能力';
      return false;
    }
    try {
      const enabled = await notificationManager.isNotificationEnabled();
      if (enabled) {
        this.notificationGranted = true;
        this.statusText = '已就绪（通知已授权）';
        return true;
      }
      if (!forcePrompt && this.hasRequestedOnce) {
        this.notificationGranted = false;
        this.statusText = '未授权（可在系统设置开启通知）';
        return false;
      }
      this.hasRequestedOnce = true;
      await notificationManager.requestEnableNotification(context);
      this.notificationGranted = true;
      this.statusText = '已就绪（通知已授权）';
      return true;
    } catch (err) {
      const bizErr = err as BusinessError;
      this.notificationGranted = false;
      this.statusText = `未授权 (${bizErr.code})`;
      hilog.warn(DOMAIN, TAG, `requestEnableNotification failed: ${bizErr.code} ${bizErr.message}`);
      return false;
    }
  }

  async scheduleTimerReminder(seconds: number, phase: TimerPhase, taskTitle: string): Promise<void> {
    await this.cancelActiveReminder();
    if (seconds <= 1) {
      return;
    }
    if (!canIUse('SystemCapability.Notification.ReminderAgent')) {
      this.statusText = '当前设备不支持后台代理提醒';
      return;
    }
    if (!canIUse('SystemCapability.Notification.Notification')) {
      this.statusText = '当前设备不支持通知能力';
      return;
    }

    const title = phase === TimerPhase.FOCUS ? '专注时光已收获' : '休息结束，准备开始专注';
    const content = phase === TimerPhase.FOCUS
      ? (taskTitle ? `「${taskTitle}」收获了一株新植物，起身放松片刻吧` : '收获了一株新植物，起身放松片刻吧')
      : '休息时间已到，点击回到拾光专注继续下一段时光';

    const timerRequest: reminderAgentManager.ReminderRequestTimer = {
      reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_TIMER,
      triggerTimeInSeconds: Math.max(2, Math.floor(seconds)),
      title: title,
      content: content,
      expiredContent: '专注倒计时已结束',
      ringDuration: 4,
      snoozeTimes: 0,
      slotType: notificationManager.SlotType.SOCIAL_COMMUNICATION,
      actionButton: [
        {
          title: '知道了',
          type: reminderAgentManager.ActionButtonType.ACTION_BUTTON_TYPE_CLOSE
        }
      ],
      wantAgent: {
        pkgName: BuildProfile.BUNDLE_NAME,
        abilityName: 'EntryAbility'
      }
    };

    try {
      const id = await reminderAgentManager.publishReminder(timerRequest);
      this.activeReminderId = id;
      this.statusText = `后台代理提醒运行中 (#${id})`;
      hilog.info(DOMAIN, TAG, `Published background timer reminder id=${id}, sec=${seconds}`);
    } catch (err) {
      const bizErr = err as BusinessError;
      this.statusText = this.notificationGranted ? '当前设备受限' : '需开启通知权限';
      hilog.warn(DOMAIN, TAG, `publishReminder failed: ${bizErr.code} ${bizErr.message}`);
    }
  }

  async cancelActiveReminder(): Promise<void> {
    if (!canIUse('SystemCapability.Notification.ReminderAgent')) {
      this.activeReminderId = -1;
      return;
    }
    if (this.activeReminderId >= 0) {
      const id = this.activeReminderId;
      this.activeReminderId = -1;
      try {
        await reminderAgentManager.cancelReminder(id);
        this.statusText = this.notificationGranted ? '已就绪（通知已授权）' : '待授权';
        hilog.info(DOMAIN, TAG, `Cancelled background reminder id=${id}`);
      } catch (err) {
        hilog.debug(DOMAIN, TAG, `cancelReminder ignored: ${JSON.stringify(err)}`);
      }
      return;
    }
    // Clear any orphaned reminder left over from a previous killed app process (prevents ghost alarms after restart)
    if (!this.hasCleanedStaleReminders) {
      this.hasCleanedStaleReminders = true;
      try {
        await reminderAgentManager.cancelAllReminders();
        hilog.info(DOMAIN, TAG, 'Cleared orphaned reminders from previous process');
      } catch (err) {
        hilog.debug(DOMAIN, TAG, `cancelAllReminders skipped: ${JSON.stringify(err)}`);
      }
    }
  }
}
