import { media } from '@kit.MediaKit';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AmbientSoundId, getAmbientSoundOption } from '../model/PomodoroModels';

const DOMAIN = 0x0001;
const TAG = 'AmbientAudioService';

export class AmbientAudioService {
  private context: common.Context | null = null;
  private ambientPlayer: media.AVPlayer | null = null;
  private chimePlayer: media.AVPlayer | null = null;
  private currentSoundId: AmbientSoundId = AmbientSoundId.NONE;
  private currentRawFileName: string = '';
  private currentVolume: number = 0.65;
  private isPlayingAmbient: boolean = false;

  init(context: common.Context): void {
    this.context = context;
  }

  async playAmbient(soundId: AmbientSoundId, volume: number): Promise<void> {
    this.currentVolume = Math.max(0, Math.min(1, volume));
    if (soundId === AmbientSoundId.NONE) {
      await this.stopAmbient();
      return;
    }

    const option = getAmbientSoundOption(soundId);
    if (!option.rawFileName || !this.context) {
      return;
    }

    if (this.currentSoundId === soundId && this.ambientPlayer) {
      if (!this.isPlayingAmbient) {
        try {
          this.ambientPlayer.setVolume(this.currentVolume);
          await this.ambientPlayer.play();
          this.isPlayingAmbient = true;
        } catch (err) {
          hilog.warn(DOMAIN, TAG, `resume ambient failed: ${JSON.stringify(err)}`);
        }
      } else {
        this.setVolume(this.currentVolume);
      }
      return;
    }

    await this.stopAmbient();
    this.currentSoundId = soundId;
    this.currentRawFileName = option.rawFileName;

    if (canIUse('SystemCapability.Multimedia.Media.AVPlayer') && canIUse('SystemCapability.Multimedia.Media.Core')) {
      try {
        const player = await media.createAVPlayer();
        this.ambientPlayer = player;
        const fd = this.context.resourceManager.getRawFdSync(option.rawFileName);

        player.on('stateChange', async (state: string) => {
          if (this.ambientPlayer !== player) {
            return;
          }
          try {
            if (state === 'initialized') {
              await player.prepare();
            } else if (state === 'prepared') {
              player.loop = true;
              player.setVolume(this.currentVolume);
              await player.play();
              this.isPlayingAmbient = true;
            } else if (state === 'paused' || state === 'stopped' || state === 'released') {
              this.isPlayingAmbient = false;
            }
          } catch (stateErr) {
            hilog.warn(DOMAIN, TAG, `ambient stateChange error: ${JSON.stringify(stateErr)}`);
          }
        });

        player.on('error', (err: BusinessError) => {
          hilog.error(DOMAIN, TAG, `ambient AVPlayer error: ${err.code} ${err.message}`);
          this.isPlayingAmbient = false;
        });

        const avFileDescriptor: media.AVFileDescriptor = {
          fd: fd.fd,
          offset: fd.offset,
          length: fd.length
        };
        player.fdSrc = avFileDescriptor;
      } catch (err) {
        hilog.warn(DOMAIN, TAG, `playAmbient unavailable: ${JSON.stringify(err)}`);
        this.isPlayingAmbient = false;
      }
    }
  }

  async pauseAmbient(): Promise<void> {
    if (!this.ambientPlayer || !this.isPlayingAmbient) {
      return;
    }
    try {
      await this.ambientPlayer.pause();
      this.isPlayingAmbient = false;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `pauseAmbient error: ${JSON.stringify(err)}`);
    }
  }

  async stopAmbient(): Promise<void> {
    const player = this.ambientPlayer;
    const rawName = this.currentRawFileName;
    this.ambientPlayer = null;
    this.isPlayingAmbient = false;
    this.currentSoundId = AmbientSoundId.NONE;
    this.currentRawFileName = '';

    if (player) {
      try {
        await player.release();
      } catch (err) {
        hilog.warn(DOMAIN, TAG, `release ambient player error: ${JSON.stringify(err)}`);
      }
    }
    if (rawName && this.context) {
      try {
        this.context.resourceManager.closeRawFdSync(rawName);
      } catch (err) {
        // Ignore if already closed
      }
    }
  }

  setVolume(volume: number): void {
    this.currentVolume = Math.max(0, Math.min(1, volume));
    if (this.ambientPlayer) {
      try {
        this.ambientPlayer.setVolume(this.currentVolume);
      } catch (err) {
        hilog.warn(DOMAIN, TAG, `setVolume error: ${JSON.stringify(err)}`);
      }
    }
  }

  async playCompletionChime(): Promise<void> {
    if (!this.context) {
      return;
    }
    await this.releaseChime();
    if (canIUse('SystemCapability.Multimedia.Media.AVPlayer') && canIUse('SystemCapability.Multimedia.Media.Core')) {
      try {
        const player = await media.createAVPlayer();
        this.chimePlayer = player;
        const fd = this.context.resourceManager.getRawFdSync('chime_complete.wav');

        player.on('stateChange', async (state: string) => {
          if (this.chimePlayer !== player) {
            return;
          }
          try {
            if (state === 'initialized') {
              await player.prepare();
            } else if (state === 'prepared') {
              player.loop = false;
              player.setVolume(0.9);
              await player.play();
            } else if (state === 'completed') {
              await this.releaseChime();
            }
          } catch (err) {
            hilog.warn(DOMAIN, TAG, `chime state error: ${JSON.stringify(err)}`);
          }
        });

        player.on('error', (err: BusinessError) => {
          hilog.warn(DOMAIN, TAG, `chime error: ${err.code} ${err.message}`);
        });

        const avFileDescriptor: media.AVFileDescriptor = {
          fd: fd.fd,
          offset: fd.offset,
          length: fd.length
        };
        player.fdSrc = avFileDescriptor;
      } catch (err) {
        hilog.warn(DOMAIN, TAG, `playCompletionChime unavailable: ${JSON.stringify(err)}`);
      }
    }
  }

  private async releaseChime(): Promise<void> {
    const player = this.chimePlayer;
    this.chimePlayer = null;
    if (player) {
      try {
        await player.release();
      } catch (err) {
        // Ignore
      }
      if (this.context) {
        try {
          this.context.resourceManager.closeRawFdSync('chime_complete.wav');
        } catch (err) {
          // Ignore
        }
      }
    }
  }

  async releaseAll(): Promise<void> {
    await this.stopAmbient();
    await this.releaseChime();
  }
}
