import { sensor } from '@kit.SensorServiceKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0001;
const TAG = 'FlipFocusService';

export class FlipFocusService {
  private isListening: boolean = false;
  private isFaceDownLatched: boolean = false;
  private faceDownSamples: number = 0;
  private faceUpSamples: number = 0;
  private statusText: string = '未开启';

  private onFaceDownCb: (() => void) | null = null;
  private onFaceUpCb: (() => void) | null = null;

  getStatusText(): string {
    return this.statusText;
  }

  start(onFaceDown: () => void, onFaceUp: () => void): void {
    this.onFaceDownCb = onFaceDown;
    this.onFaceUpCb = onFaceUp;
    if (this.isListening) {
      return;
    }
    if (!canIUse('SystemCapability.Sensors.Sensor')) {
      this.statusText = '当前设备不支持重力传感器';
      return;
    }
    try {
      this.faceDownSamples = 0;
      this.faceUpSamples = 0;
      this.isFaceDownLatched = false;
      sensor.on(sensor.SensorId.ACCELEROMETER, (data: sensor.AccelerometerResponse) => {
        this.handleAccelerometerSample(data.x, data.y, data.z);
      }, { interval: 200000000 });
      this.isListening = true;
      this.statusText = '监测中（扣放桌面自动专注）';
    } catch (err) {
      this.isListening = false;
      this.statusText = '待真机传感器就绪';
      hilog.debug(DOMAIN, TAG, `sensor.on unavailable: ${JSON.stringify(err)}`);
    }
  }

  private handleAccelerometerSample(x: number, y: number, z: number): void {
    // Face-down flat on table: z close to -9.8 m/s^2, x & y near 0
    const isDown = z < -8.0 && Math.abs(x) < 3.2 && Math.abs(y) < 3.2;
    const isUp = z > -2.5;

    if (isDown) {
      this.faceDownSamples += 1;
      this.faceUpSamples = 0;
      // 6 samples * 200ms = ~1.2s stable face-down debounce
      if (!this.isFaceDownLatched && this.faceDownSamples >= 6) {
        this.isFaceDownLatched = true;
        this.statusText = '已翻转扣放 · 专注触发中';
        if (this.onFaceDownCb) {
          this.onFaceDownCb();
        }
      }
    } else if (isUp) {
      this.faceUpSamples += 1;
      this.faceDownSamples = 0;
      if (this.isFaceDownLatched && this.faceUpSamples >= 5) {
        this.isFaceDownLatched = false;
        this.statusText = '监测中（扣放桌面自动专注）';
        if (this.onFaceUpCb) {
          this.onFaceUpCb();
        }
      }
    }
  }

  stop(): void {
    this.onFaceDownCb = null;
    this.onFaceUpCb = null;
    if (!this.isListening) {
      this.statusText = '未开启';
      return;
    }
    this.isListening = false;
    this.isFaceDownLatched = false;
    this.faceDownSamples = 0;
    this.faceUpSamples = 0;
    this.statusText = '未开启';
    try {
      sensor.off(sensor.SensorId.ACCELEROMETER);
    } catch (err) {
      // Ignore
    }
  }
}
