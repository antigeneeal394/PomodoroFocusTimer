import { abilityAccessCtrl, common } from '@kit.AbilityKit';
import { distributedDataObject } from '@kit.ArkData';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0001;
const TAG = 'DistributedSyncService';
const SYNC_SESSION_ID = 'pomodoro_focus_harmony_sync_v1';

export class DistributedSyncPayload {
  phase: string = 'focus';
  isRunning: boolean = false;
  remainingSeconds: number = 1500;
  elapsedSeconds: number = 0;
  activeTaskTitle: string = '';
  todayPomodoros: number = 0;
  todayMinutes: number = 0;
  updatedAt: number = 0;
}

export class DistributedSyncService {
  private dataObj: distributedDataObject.DataObject | null = null;
  private statusText: string = '未开启';
  private isEnabled: boolean = false;

  getStatusText(): string {
    return this.statusText;
  }

  async enable(
    context: common.UIAbilityContext | null,
    onRemoteChange: (payload: DistributedSyncPayload) => void,
    onStatusChange?: (statusText: string) => void
  ): Promise<boolean> {
    if (!context) {
      this.statusText = '当前预览环境暂不支持跨端组网';
      if (onStatusChange) {
        onStatusChange(this.statusText);
      }
      return false;
    }
    if (!canIUse('SystemCapability.DistributedDataManager.DataObject.DistributedObject')) {
      this.statusText = '当前设备不支持分布式数据对象';
      if (onStatusChange) {
        onStatusChange(this.statusText);
      }
      return false;
    }

    try {
      if (this.dataObj) {
        await this.disable();
      }
      const atManager = abilityAccessCtrl.createAtManager();
      const permResult = await atManager.requestPermissionsFromUser(context, ['ohos.permission.DISTRIBUTED_DATASYNC']);
      let granted = permResult.authResults.length > 0 && permResult.authResults[0] === 0;
      // Second-time authorization guidance: if user previously denied and system did not pop a dialog, open permission setting sheet
      if (!granted && permResult.dialogShownResults && permResult.dialogShownResults.length > 0
        && !permResult.dialogShownResults[0]) {
        try {
          const settingResults = await atManager.requestPermissionOnSetting(
            context,
            ['ohos.permission.DISTRIBUTED_DATASYNC']
          );
          granted = settingResults.length > 0
            && settingResults[0] === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
        } catch (settingErr) {
          hilog.debug(DOMAIN, TAG, `requestPermissionOnSetting skipped: ${JSON.stringify(settingErr)}`);
        }
      }
      if (!granted) {
        this.statusText = '未授予多设备协同权限';
        if (onStatusChange) {
          onStatusChange(this.statusText);
        }
        return false;
      }

      const initial = new DistributedSyncPayload();
      const obj = distributedDataObject.create(context, initial);
      this.dataObj = obj;

      obj.on('status', (_sessionId: string, _networkId: string, status: 'online' | 'offline') => {
        this.statusText = status === 'online' ? '已连接同账号鸿蒙设备 · 实时同步' : '已加入组网 · 等待附近设备';
        if (onStatusChange) {
          onStatusChange(this.statusText);
        }
      });

      obj.on('change', (_sessionId: string, _fields: Array<string>) => {
        const snapshot = new DistributedSyncPayload();
        const raw = obj as Object as DistributedSyncPayload;
        if (typeof raw.phase === 'string') {
          snapshot.phase = raw.phase;
          snapshot.isRunning = raw.isRunning === true;
          snapshot.remainingSeconds = typeof raw.remainingSeconds === 'number' ? raw.remainingSeconds : 1500;
          snapshot.elapsedSeconds = typeof raw.elapsedSeconds === 'number' ? raw.elapsedSeconds : 0;
          snapshot.activeTaskTitle = typeof raw.activeTaskTitle === 'string' ? raw.activeTaskTitle : '';
          snapshot.todayPomodoros = typeof raw.todayPomodoros === 'number' ? raw.todayPomodoros : 0;
          snapshot.todayMinutes = typeof raw.todayMinutes === 'number' ? raw.todayMinutes : 0;
          snapshot.updatedAt = typeof raw.updatedAt === 'number' ? raw.updatedAt : 0;
          onRemoteChange(snapshot);
        }
      });

      await obj.setSessionId(SYNC_SESSION_ID);
      this.isEnabled = true;
      this.statusText = '已加入组网 · 等待附近同账号设备';
      if (onStatusChange) {
        onStatusChange(this.statusText);
      }
      return true;
    } catch (err) {
      await this.disable();
      this.statusText = '真机登录同华为账号后自动组网';
      if (onStatusChange) {
        onStatusChange(this.statusText);
      }
      hilog.debug(DOMAIN, TAG, `enable distributed sync skipped: ${JSON.stringify(err)}`);
      return false;
    }
  }

  publishState(payload: DistributedSyncPayload): void {
    if (!this.isEnabled || !this.dataObj) {
      return;
    }
    try {
      const target = this.dataObj as Object as DistributedSyncPayload;
      target.phase = payload.phase;
      target.isRunning = payload.isRunning;
      target.remainingSeconds = payload.remainingSeconds;
      target.elapsedSeconds = payload.elapsedSeconds;
      target.activeTaskTitle = payload.activeTaskTitle;
      target.todayPomodoros = payload.todayPomodoros;
      target.todayMinutes = payload.todayMinutes;
      target.updatedAt = payload.updatedAt;
    } catch (err) {
      hilog.debug(DOMAIN, TAG, `publishState skipped: ${JSON.stringify(err)}`);
    }
  }

  async disable(): Promise<void> {
    this.isEnabled = false;
    this.statusText = '未开启';
    if (this.dataObj) {
      try {
        this.dataObj.off('change');
        this.dataObj.off('status');
        await this.dataObj.setSessionId('');
      } catch (err) {
        // Ignore
      }
      this.dataObj = null;
    }
  }
}
