import { media } from '@kit.MediaKit';
import { audio } from '@kit.AudioKit';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AmbientSoundId, getAmbientSoundOption, SoundMixTrack } from '../model/PomodoroModels';

const DOMAIN = 0x0001;
const TAG = 'AmbientAudioService';

interface TrackPlayerSlot {
  soundId: AmbientSoundId;
  rawFileName: string;
  player: media.AVPlayer;
  volume: number;
  isPlaying: boolean;
}

export class AmbientAudioService {
  private context: common.Context | null = null;
  private trackSlots: Map<AmbientSoundId, TrackPlayerSlot> = new Map();
  private pendingTrackIds: Set<AmbientSoundId> = new Set();
  private desiredVolumes: Map<AmbientSoundId, number> = new Map();
  private shouldPlayDesired: boolean = false;
  private chimePlayer: media.AVPlayer | null = null;

  init(context: common.Context): void {
    this.context = context;
  }

  async syncMixTracks(tracks: SoundMixTrack[], shouldPlay: boolean): Promise<void> {
    this.shouldPlayDesired = shouldPlay;
    const desiredMap: Map<AmbientSoundId, number> = new Map();
    const noneSound = AmbientSoundId.NONE;
    for (let i = 0; i < tracks.length; i++) {
      const t = tracks[i];
      if (t.soundId !== noneSound && t.volume > 0.01) {
        desiredMap.set(t.soundId, Math.max(0.05, Math.min(1, t.volume)));
      }
    }
    this.desiredVolumes = desiredMap;

    // Release removed tracks
    const existingKeys: AmbientSoundId[] = Array.from(this.trackSlots.keys());
    for (let i = 0; i < existingKeys.length; i++) {
      const id = existingKeys[i];
      if (!desiredMap.has(id)) {
        await this.releaseSingleTrack(id);
      }
    }

    if (!shouldPlay) {
      await this.pauseAmbient();
      return;
    }

    // Start or update active tracks
    const desiredEntries: [AmbientSoundId, number][] = Array.from(desiredMap.entries());
    for (let i = 0; i < desiredEntries.length; i++) {
      const id = desiredEntries[i][0];
      const vol = desiredEntries[i][1];
      await this.ensureTrackPlaying(id, vol);
    }
  }

  private async ensureTrackPlaying(soundId: AmbientSoundId, volume: number): Promise<void> {
    const clampedVol = Math.max(0.05, Math.min(1, volume));
    const existing = this.trackSlots.get(soundId);
    if (existing) {
      existing.volume = clampedVol;
      try {
        existing.player.setVolume(clampedVol);
        if (!existing.isPlaying) {
          await existing.player.play();
          existing.isPlaying = true;
        }
      } catch (err) {
        hilog.debug(DOMAIN, TAG, `update track ${soundId} skipped: ${JSON.stringify(err)}`);
      }
      return;
    }

    // Prevent concurrent AVPlayer creation / FD leak when slider moves rapidly
    if (this.pendingTrackIds.has(soundId)) {
      return;
    }

    const option = getAmbientSoundOption(soundId);
    if (!option.rawFileName || !this.context) {
      return;
    }
    if (!(canIUse('SystemCapability.Multimedia.Media.AVPlayer') && canIUse('SystemCapability.Multimedia.Media.Core'))) {
      return;
    }

    this.pendingTrackIds.add(soundId);
    let createdPlayer: media.AVPlayer | null = null;
    try {
      if (canIUse('SystemCapability.Multimedia.Media.AVPlayer') && canIUse('SystemCapability.Multimedia.Media.Core')) {
        createdPlayer = await media.createAVPlayer();
      }
      if (!createdPlayer) {
        return;
      }
      const player = createdPlayer;

      // Re-check latest desired intent after async await
      const latestVol = this.desiredVolumes.get(soundId);
      if (latestVol === undefined || !this.shouldPlayDesired || !this.context) {
        await player.release();
        createdPlayer = null;
        return;
      }

      const fd = this.context.resourceManager.getRawFdSync(option.rawFileName);
      const slot: TrackPlayerSlot = {
        soundId: soundId,
        rawFileName: option.rawFileName,
        player: player,
        volume: latestVol,
        isPlaying: false
      };
      this.trackSlots.set(soundId, slot);

      player.on('stateChange', async (state: string) => {
        const current = this.trackSlots.get(soundId);
        if (!current || current.player !== player) {
          return;
        }
        try {
          if (state === 'initialized') {
            await player.prepare();
          } else if (state === 'prepared') {
            if (!this.shouldPlayDesired || !this.desiredVolumes.has(soundId)) {
              await this.releaseSingleTrack(soundId);
              return;
            }
            const targetVol = this.desiredVolumes.get(soundId);
            if (targetVol !== undefined) {
              current.volume = targetVol;
            }
            player.loop = true;
            player.setVolume(current.volume);
            await player.play();
            current.isPlaying = true;
          } else if (state === 'paused' || state === 'stopped' || state === 'released') {
            current.isPlaying = false;
          }
        } catch (stateErr) {
          hilog.warn(DOMAIN, TAG, `track ${soundId} stateChange error: ${JSON.stringify(stateErr)}`);
        }
      });

      player.on('audioInterrupt', (event: audio.InterruptEvent) => {
        const current = this.trackSlots.get(soundId);
        if (!current || current.player !== player) {
          return;
        }
        if (event.hintType === audio.InterruptHint.INTERRUPT_HINT_PAUSE
          || event.hintType === audio.InterruptHint.INTERRUPT_HINT_STOP) {
          current.isPlaying = false;
          player.pause().catch(() => {});
        } else if (event.hintType === audio.InterruptHint.INTERRUPT_HINT_DUCK) {
          try {
            player.setVolume(Math.max(0.05, current.volume * 0.3));
          } catch (volErr) {
            // Ignore
          }
        } else if (event.hintType === audio.InterruptHint.INTERRUPT_HINT_UNDUCK) {
          try {
            player.setVolume(current.volume);
          } catch (volErr) {
            // Ignore
          }
        } else if (event.hintType === audio.InterruptHint.INTERRUPT_HINT_RESUME && this.shouldPlayDesired) {
          player.play().then(() => {
            current.isPlaying = true;
          }).catch(() => {});
        }
      });

      player.on('audioOutputDeviceChangeWithInfo', (info: audio.AudioStreamDeviceChangeInfo) => {
        if (info.changeReason === audio.AudioStreamDeviceChangeReason.REASON_OLD_DEVICE_UNAVAILABLE) {
          hilog.info(DOMAIN, TAG, 'Audio output device disconnected; auto-pausing ambient playback');
          this.pauseAmbient();
        }
      });

      player.on('error', (err: BusinessError) => {
        hilog.error(DOMAIN, TAG, `track ${soundId} AVPlayer error: ${err.code} ${err.message}`);
        slot.isPlaying = false;
        this.releaseSingleTrack(soundId);
      });

      const avFileDescriptor: media.AVFileDescriptor = {
        fd: fd.fd,
        offset: fd.offset,
        length: fd.length
      };
      player.fdSrc = avFileDescriptor;
      createdPlayer = null;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `start track ${soundId} unavailable: ${JSON.stringify(err)}`);
      if (this.trackSlots.has(soundId)) {
        await this.releaseSingleTrack(soundId);
      } else if (createdPlayer) {
        try {
          await createdPlayer.release();
        } catch (releaseErr) {
          // Ignore
        }
      }
    } finally {
      this.pendingTrackIds.delete(soundId);
    }
  }

  async pauseAmbient(): Promise<void> {
    this.shouldPlayDesired = false;
    const slots: TrackPlayerSlot[] = Array.from(this.trackSlots.values());
    for (let i = 0; i < slots.length; i++) {
      const slot = slots[i];
      if (slot.isPlaying) {
        try {
          await slot.player.pause();
          slot.isPlaying = false;
        } catch (err) {
          hilog.debug(DOMAIN, TAG, `pause track ${slot.soundId} ignored`);
        }
      }
    }
  }

  async stopAmbient(): Promise<void> {
    this.shouldPlayDesired = false;
    this.desiredVolumes.clear();
    const keys: AmbientSoundId[] = Array.from(this.trackSlots.keys());
    for (let i = 0; i < keys.length; i++) {
      await this.releaseSingleTrack(keys[i]);
    }
  }

  private async releaseSingleTrack(soundId: AmbientSoundId): Promise<void> {
    const slot = this.trackSlots.get(soundId);
    if (!slot) {
      return;
    }
    this.trackSlots.delete(soundId);
    try {
      slot.player.off('stateChange');
      slot.player.off('audioInterrupt');
      slot.player.off('audioOutputDeviceChangeWithInfo');
      slot.player.off('error');
    } catch (offErr) {
      // Ignore
    }
    try {
      await slot.player.release();
    } catch (err) {
      // Ignore
    }
    if (this.context && slot.rawFileName) {
      try {
        this.context.resourceManager.closeRawFdSync(slot.rawFileName);
      } catch (err) {
        // Ignore
      }
    }
  }

  async playCompletionChime(): Promise<void> {
    if (!this.context) {
      return;
    }
    await this.releaseChime();
    if (!(canIUse('SystemCapability.Multimedia.Media.AVPlayer') && canIUse('SystemCapability.Multimedia.Media.Core'))) {
      return;
    }
    try {
      let player: media.AVPlayer | null = null;
      if (canIUse('SystemCapability.Multimedia.Media.AVPlayer') && canIUse('SystemCapability.Multimedia.Media.Core')) {
        player = await media.createAVPlayer();
      }
      if (!player) {
        return;
      }
      const activePlayer = player;
      this.chimePlayer = activePlayer;
      const fd = this.context.resourceManager.getRawFdSync('chime_complete.wav');

      activePlayer.on('stateChange', async (state: string) => {
        if (this.chimePlayer !== activePlayer) {
          activePlayer.release().catch(() => {});
          return;
        }
        try {
          if (state === 'initialized') {
            await activePlayer.prepare();
          } else if (state === 'prepared') {
            activePlayer.loop = false;
            activePlayer.setVolume(0.9);
            await activePlayer.play();
          } else if (state === 'completed') {
            await this.releaseChime();
          }
        } catch (err) {
          hilog.warn(DOMAIN, TAG, `chime state error: ${JSON.stringify(err)}`);
        }
      });

      activePlayer.on('audioInterrupt', (event: audio.InterruptEvent) => {
        if (this.chimePlayer !== activePlayer) {
          return;
        }
        if (event.hintType === audio.InterruptHint.INTERRUPT_HINT_PAUSE
          || event.hintType === audio.InterruptHint.INTERRUPT_HINT_STOP) {
          this.releaseChime();
        }
      });

      activePlayer.on('audioOutputDeviceChangeWithInfo', (info: audio.AudioStreamDeviceChangeInfo) => {
        if (info.changeReason === audio.AudioStreamDeviceChangeReason.REASON_OLD_DEVICE_UNAVAILABLE) {
          this.releaseChime();
        }
      });

      activePlayer.on('error', (err: BusinessError) => {
        hilog.warn(DOMAIN, TAG, `chime error: ${err.code} ${err.message}`);
        this.releaseChime();
      });

      const avFileDescriptor: media.AVFileDescriptor = {
        fd: fd.fd,
        offset: fd.offset,
        length: fd.length
      };
      activePlayer.fdSrc = avFileDescriptor;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `playCompletionChime unavailable: ${JSON.stringify(err)}`);
      await this.releaseChime();
    }
  }

  private async releaseChime(): Promise<void> {
    const player = this.chimePlayer;
    this.chimePlayer = null;
    if (player) {
      try {
        player.off('stateChange');
        player.off('audioInterrupt');
        player.off('audioOutputDeviceChangeWithInfo');
        player.off('error');
      } catch (offErr) {
        // Ignore
      }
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
