import { vibrator } from '@kit.SensorServiceKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0001;
const TAG = 'HapticService';

export class HapticService {
  private enabled: boolean = true;
  private interactiveMuted: boolean = false;
  private celebrateTimerId: number = -1;

  setEnabled(enabled: boolean): void {
    this.enabled = enabled;
  }

  setInteractiveMuted(muted: boolean): void {
    this.interactiveMuted = muted;
  }

  tapLight(): void {
    if (!this.enabled || this.interactiveMuted) {
      return;
    }
    this.vibrateMs(18);
  }

  tapMedium(): void {
    if (!this.enabled || this.interactiveMuted) {
      return;
    }
    this.vibrateMs(38);
  }

  celebrateCompletion(): void {
    if (!this.enabled) {
      return;
    }
    this.vibrateMs(120);
    if (this.celebrateTimerId !== -1) {
      clearTimeout(this.celebrateTimerId);
    }
    this.celebrateTimerId = setTimeout(() => {
      this.celebrateTimerId = -1;
      this.vibrateMs(180);
    }, 240);
  }

  release(): void {
    if (this.celebrateTimerId !== -1) {
      clearTimeout(this.celebrateTimerId);
      this.celebrateTimerId = -1;
    }
  }

  private vibrateMs(duration: number): void {
    if (!canIUse('SystemCapability.Sensors.MiscDevice')) {
      return;
    }
    try {
      const effect: vibrator.VibrateTime = {
        type: 'time',
        duration: duration
      };
      const attr: vibrator.VibrateAttribute = {
        id: 0,
        usage: 'touch'
      };
      vibrator.startVibration(effect, attr).catch((err: Error) => {
        hilog.debug(DOMAIN, TAG, `vibrate ignored: ${err.message}`);
      });
    } catch (err) {
      hilog.debug(DOMAIN, TAG, `vibrator unavailable: ${JSON.stringify(err)}`);
    }
  }
}
