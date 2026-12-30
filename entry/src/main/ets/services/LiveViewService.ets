import { liveViewManager } from '@kit.LiveViewKit';
import { wantAgent, WantAgent } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import BuildProfile from 'BuildProfile';
import { getPhaseFillHex, getPhaseLabel, TimerPhase } from '../model/PomodoroModels';

const DOMAIN = 0x0001;
const TAG = 'LiveViewService';
const LIVE_VIEW_ID = 202601;

export class LiveViewService {
  private isActive: boolean = false;
  private sequence: number = 0;
  private statusText: string = '未检测';

  getStatusText(): string {
    return this.statusText;
  }

  hasActiveLiveView(): boolean {
    return this.isActive;
  }

  async checkEnabled(): Promise<boolean> {
    if (!canIUse('SystemCapability.LiveView.LiveViewService')) {
      this.statusText = '当前设备不支持实况窗';
      return false;
    }
    try {
      const enabled = await liveViewManager.isLiveViewEnabled();
      this.statusText = enabled ? '系统实况窗已启用' : '系统实况窗未开启';
      return enabled;
    } catch (err) {
      const bizErr = err as BusinessError;
      this.statusText = `需真机签名权限 (${bizErr.code})`;
      hilog.debug(DOMAIN, TAG, `isLiveViewEnabled unavailable: ${bizErr.code} ${bizErr.message}`);
      return false;
    }
  }

  private async buildClickWantAgent(): Promise<WantAgent | undefined> {
    try {
      const info: wantAgent.WantAgentInfo = {
        wants: [
          {
            bundleName: BuildProfile.BUNDLE_NAME,
            abilityName: 'EntryAbility'
          }
        ],
        actionType: wantAgent.OperationType.START_ABILITY,
        requestCode: 1001,
        actionFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
      };
      return await wantAgent.getWantAgent(info);
    } catch (err) {
      return undefined;
    }
  }

  private buildArgbColor(hex6: string): string {
    if (hex6.startsWith('#') && hex6.length === 7) {
      return `#FF${hex6.substring(1)}`;
    }
    return '#FF236B52';
  }

  async startOrUpdate(
    phase: TimerPhase,
    displaySeconds: number,
    totalSeconds: number,
    isRunning: boolean,
    taskTitle: string
  ): Promise<void> {
    if (!canIUse('SystemCapability.LiveView.LiveViewService')) {
      this.statusText = '当前设备不支持实况窗';
      return;
    }
    try {
      const enabled = await liveViewManager.isLiveViewEnabled();
      if (!enabled) {
        this.statusText = '系统实况窗未开启';
        return;
      }

      this.sequence += 1;
      const isCountdown = phase !== TimerPhase.COUNT_UP;
      const progress = isCountdown
        ? (totalSeconds > 0 ? Math.min(100, Math.max(0, Math.round(((totalSeconds - displaySeconds) / totalSeconds) * 100))) : 0)
        : Math.min(100, Math.round(((displaySeconds % 3600) / 3600) * 100));
      const accentArgb = this.buildArgbColor(getPhaseFillHex(phase));
      const phaseTitle = isRunning ? getPhaseLabel(phase) : `${getPhaseLabel(phase)} · 已暂停`;
      const timePrefix = isCountdown ? '剩余 ' : '已计时 ';
      const subtitleText = taskTitle ? `${taskTitle} · ${timePrefix}` : timePrefix;
      const clickAction = await this.buildClickWantAgent();

      const progressLayout: liveViewManager.ProgressLayout = {
        layoutType: liveViewManager.LayoutType.LAYOUT_TYPE_PROGRESS,
        progress: progress,
        color: accentArgb,
        backgroundColor: '#1F000000',
        lineType: liveViewManager.LineType.LINE_TYPE_NORMAL_SOLID_LINE
      };

      const capsuleLabel = phase === TimerPhase.BREAK ? '休息' : (phase === TimerPhase.COUNT_UP ? '自由计时' : '专注');
      const capsule: liveViewManager.TimerCapsule = {
        type: liveViewManager.CapsuleType.CAPSULE_TYPE_TIMER,
        status: 1,
        icon: 'liveview_tomato.png',
        backgroundColor: accentArgb,
        content: capsuleLabel,
        time: Math.max(0, displaySeconds) * 1000,
        isCountdown: isCountdown,
        isPaused: !isRunning
      };

      const liveView: liveViewManager.LiveView = {
        id: LIVE_VIEW_ID,
        event: 'TIMER',
        sequence: this.sequence,
        isMute: true,
        timer: {
          time: Math.max(0, displaySeconds) * 1000,
          isCountdown: isCountdown,
          isPaused: !isRunning
        },
        liveViewData: {
          primary: {
            title: phaseTitle,
            content: [
              { text: subtitleText },
              { text: '${placeholder.timer}', textColor: accentArgb }
            ],
            keepTime: 0,
            clickAction: clickAction,
            layoutData: progressLayout
          },
          capsule: capsule
        }
      };

      if (!this.isActive) {
        await liveViewManager.startLiveView(liveView);
        this.isActive = true;
      } else {
        try {
          await liveViewManager.updateLiveView(liveView);
        } catch (updateErr) {
          // If the user dismissed the live view from status bar/notification panel, recreate it cleanly
          this.isActive = false;
          this.sequence += 1;
          liveView.sequence = this.sequence;
          await liveViewManager.startLiveView(liveView);
          this.isActive = true;
        }
      }
      this.statusText = isRunning ? '实况窗实时同步中' : '实况窗已暂停同步';
    } catch (err) {
      const bizErr = err as BusinessError;
      this.statusText = `真机签名后自动激活 (${bizErr.code})`;
      hilog.debug(DOMAIN, TAG, `LiveView startOrUpdate skipped: ${bizErr.code} ${bizErr.message}`);
    }
  }

  async stop(completed: boolean, phase: TimerPhase): Promise<void> {
    if (!this.isActive) {
      return;
    }
    this.isActive = false;
    if (!canIUse('SystemCapability.LiveView.LiveViewService')) {
      return;
    }
    this.sequence += 1;
    try {
      const accentArgb = this.buildArgbColor(getPhaseFillHex(phase));
      const endLiveView: liveViewManager.LiveView = {
        id: LIVE_VIEW_ID,
        event: 'TIMER',
        sequence: this.sequence,
        isMute: true,
        liveViewData: {
          primary: {
            title: completed ? '本轮专注已收获' : '专注已结束',
            content: [
              { text: completed ? '新的植物已收入花园，休息片刻吧' : '随时可重新开启专注' }
            ],
            keepTime: completed ? 15 : 0
          },
          capsule: {
            type: liveViewManager.CapsuleType.CAPSULE_TYPE_TEXT,
            status: -1,
            icon: 'liveview_tomato.png',
            backgroundColor: accentArgb,
            title: completed ? '已收获' : '已结束'
          }
        }
      };
      await liveViewManager.stopLiveView(endLiveView);
      this.statusText = '系统实况窗已启用';
    } catch (err) {
      hilog.debug(DOMAIN, TAG, `stopLiveView ignored: ${JSON.stringify(err)}`);
    }
  }
}
