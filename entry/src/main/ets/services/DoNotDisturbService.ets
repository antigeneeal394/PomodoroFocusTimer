import { audio } from '@kit.AudioKit';
import { common, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0001;
const TAG = 'DoNotDisturbService';

export interface RingerStatusInfo {
  label: string;
  isSilentOrVibrate: boolean;
}

export class DoNotDisturbService {
  private volumeGroupManager: audio.AudioVolumeGroupManager | null = null;
  private ringerLabel: string = '未检测';
  private systemQuiet: boolean = false;
  private onRingerChangeCb: ((info: RingerStatusInfo) => void) | null = null;
  private lastAppliedOrientation: window.Orientation | null = null;
  private restoreAutoRotateTimerId: number = -1;

  private clearRestoreAutoRotateTimer(): void {
    if (this.restoreAutoRotateTimerId !== -1) {
      clearTimeout(this.restoreAutoRotateTimerId);
      this.restoreAutoRotateTimerId = -1;
    }
  }

  init(onRingerChange: (info: RingerStatusInfo) => void): void {
    this.release();
    this.onRingerChangeCb = onRingerChange;
    this.initAudioRingerMonitor();
  }

  private initAudioRingerMonitor(): void {
    if (!canIUse('SystemCapability.Multimedia.Audio.Core')) {
      this.ringerLabel = '设备不支持检测';
      return;
    }
    if (!canIUse('SystemCapability.Multimedia.Audio.Volume')) {
      this.ringerLabel = '设备不支持检测';
      return;
    }
    try {
      const audioManager = audio.getAudioManager();
      const volumeManager = audioManager.getVolumeManager();
      const groupManager = volumeManager.getVolumeGroupManagerSync(audio.DEFAULT_VOLUME_GROUP_ID);
      this.volumeGroupManager = groupManager;

      const currentMode = groupManager.getRingerModeSync();
      this.updateRingerMode(currentMode);

      groupManager.on('ringerModeChange', (mode: audio.AudioRingMode) => {
        this.updateRingerMode(mode);
      });
    } catch (err) {
      this.ringerLabel = '当前环境待真机检测';
      hilog.debug(DOMAIN, TAG, `initAudioRingerMonitor skipped: ${JSON.stringify(err)}`);
    }
  }

  private updateRingerMode(mode: audio.AudioRingMode): void {
    if (canIUse('SystemCapability.Multimedia.Audio.Core')) {
      if (canIUse('SystemCapability.Multimedia.Audio.Volume')) {
        if (mode === audio.AudioRingMode.RINGER_MODE_SILENT) {
          this.ringerLabel = '系统当前为静音模式';
          this.systemQuiet = true;
        } else if (mode === audio.AudioRingMode.RINGER_MODE_VIBRATE) {
          this.ringerLabel = '系统当前为震动模式';
          this.systemQuiet = true;
        } else {
          this.ringerLabel = '系统当前为响铃模式';
          this.systemQuiet = false;
        }
      }
    }
    if (this.onRingerChangeCb) {
      this.onRingerChangeCb({
        label: this.ringerLabel,
        isSilentOrVibrate: this.systemQuiet
      });
    }
  }

  refreshRingerStatus(): RingerStatusInfo {
    if (this.volumeGroupManager) {
      if (canIUse('SystemCapability.Multimedia.Audio.Volume')) {
        try {
          const mode = this.volumeGroupManager.getRingerModeSync();
          this.updateRingerMode(mode);
        } catch (err) {
          hilog.debug(DOMAIN, TAG, `refreshRingerStatus skipped: ${JSON.stringify(err)}`);
        }
      }
    }
    return {
      label: this.ringerLabel,
      isSilentOrVibrate: this.systemQuiet
    };
  }

  resetWindowState(): void {
    this.clearRestoreAutoRotateTimer();
    this.lastAppliedOrientation = null;
  }

  applyWindowDndState(
    active: boolean,
    hideStatusBar: boolean,
    isInImmersivePage: boolean,
    preferLandscape: boolean,
    isDark: boolean,
    win: window.Window | null
  ): void {
    if (!win) {
      return;
    }
    try {
      const barContentColor = (isInImmersivePage || isDark) ? '#E6FFFFFF' : '#E611141A';
      const barProps: window.SystemBarProperties = {
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
        statusBarContentColor: barContentColor,
        navigationBarContentColor: barContentColor
      };
      win.setWindowSystemBarProperties(barProps).catch(() => {});

      if (isInImmersivePage) {
        this.clearRestoreAutoRotateTimer();
        win.setWindowSystemBarEnable([]).catch(() => {});
        // Inside ImmersivePage, honor the user's explicit Landscape / Portrait toggle immediately
        // AUTO_ROTATION_LANDSCAPE ignores rotation lock and allows both left & right landscape desk placement
        const targetOrientation = preferLandscape
          ? window.Orientation.AUTO_ROTATION_LANDSCAPE
          : window.Orientation.PORTRAIT;
        if (this.lastAppliedOrientation !== targetOrientation) {
          this.lastAppliedOrientation = targetOrientation;
          win.setPreferredOrientation(targetOrientation).catch(() => {});
        }
      } else {
        // If returning from forced landscape ImmersivePage, snap back to portrait first so rotation-locked
        // phones do not remain stuck sideways, then relax to AUTO_ROTATION_RESTRICTED so free rotation still works
        if (this.lastAppliedOrientation === window.Orientation.AUTO_ROTATION_LANDSCAPE) {
          this.clearRestoreAutoRotateTimer();
          this.lastAppliedOrientation = window.Orientation.PORTRAIT;
          win.setPreferredOrientation(window.Orientation.PORTRAIT).catch(() => {});
          this.restoreAutoRotateTimerId = setTimeout(() => {
            this.restoreAutoRotateTimerId = -1;
            if (this.lastAppliedOrientation === window.Orientation.PORTRAIT) {
              this.lastAppliedOrientation = window.Orientation.AUTO_ROTATION_RESTRICTED;
              win.setPreferredOrientation(window.Orientation.AUTO_ROTATION_RESTRICTED).catch(() => {});
            }
          }, 320);
        } else if (
          this.restoreAutoRotateTimerId === -1 &&
          this.lastAppliedOrientation !== null &&
          this.lastAppliedOrientation !== window.Orientation.AUTO_ROTATION_RESTRICTED
        ) {
          this.lastAppliedOrientation = window.Orientation.AUTO_ROTATION_RESTRICTED;
          win.setPreferredOrientation(window.Orientation.AUTO_ROTATION_RESTRICTED).catch(() => {});
        }
        if (active && hideStatusBar) {
          // Hide top status bar during active Focus DND to block notification icons/banners
          win.setWindowSystemBarEnable(['navigation']).catch(() => {});
        } else {
          win.setWindowSystemBarEnable(['status', 'navigation']).catch(() => {});
        }
      }
    } catch (err) {
      hilog.debug(DOMAIN, TAG, `applyWindowDndState skipped: ${JSON.stringify(err)}`);
    }
  }

  async openSystemDndSettings(context: common.UIAbilityContext | null): Promise<boolean> {
    if (!context) {
      return false;
    }
    const volumeWant: Want = {
      bundleName: 'com.huawei.hmos.settings',
      abilityName: 'com.huawei.hmos.settings.MainAbility',
      uri: 'volume_settings'
    };
    try {
      await context.startAbility(volumeWant);
      return true;
    } catch (err) {
      const bizErr = err as BusinessError;
      hilog.warn(DOMAIN, TAG, `open volume_settings failed (${bizErr.code}), fallback to settings home`);
      const fallbackWant: Want = {
        bundleName: 'com.huawei.hmos.settings',
        abilityName: 'com.huawei.hmos.settings.MainAbility'
      };
      try {
        await context.startAbility(fallbackWant);
        return true;
      } catch (fallbackErr) {
        hilog.warn(DOMAIN, TAG, `open settings fallback failed: ${JSON.stringify(fallbackErr)}`);
        return false;
      }
    }
  }

  release(): void {
    this.clearRestoreAutoRotateTimer();
    if (this.volumeGroupManager) {
      if (canIUse('SystemCapability.Multimedia.Audio.Volume')) {
        try {
          this.volumeGroupManager.off('ringerModeChange');
        } catch (err) {
          // Ignore
        }
      }
      this.volumeGroupManager = null;
    }
    this.onRingerChangeCb = null;
  }
}
