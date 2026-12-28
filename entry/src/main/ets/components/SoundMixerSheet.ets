import {
  AmbientSoundId,
  AmbientSoundOption,
  PLAYABLE_AMBIENT_SOUNDS,
  SoundMixPreset
} from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct SoundMixerSheet {
  @StorageProp(StoreKeys.SOUND_MIX_LABEL) soundMixLabel: string = '静音';
  @StorageProp(StoreKeys.SOUND_ACTIVE_COUNT) activeCount: number = 0;
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @State presetNameInput: string = '';
  onClose?: () => void;

  private controller: PomodoroController = PomodoroController.getInstance();

  private trackVolume(soundId: AmbientSoundId): number {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getTrackVolume(soundId) : 0;
  }

  private allPresets(): SoundMixPreset[] {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getAllSoundPresets() : [];
  }

  private isPresetActive(preset: SoundMixPreset): boolean {
    const current = this.controller.getSoundMixTracks();
    if (current.length !== preset.tracks.length) {
      return false;
    }
    for (let i = 0; i < preset.tracks.length; i++) {
      const target = preset.tracks[i];
      const vol = this.controller.getTrackVolume(target.soundId);
      if (Math.abs(vol - target.volume) > 0.08) {
        return false;
      }
    }
    return true;
  }

  build() {
    Column() {
      // Sticky Header
      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text('白噪音混音台')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text(this.activeCount > 0 ? `当前混音（${this.activeCount} 音轨）：${this.soundMixLabel}` : '多音轨自由叠加，打造专属心流氛围')
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        if (this.activeCount > 0) {
          Button('静音')
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .backgroundColor($r('app.color.surface_pill'))
            .height(34)
            .padding({ left: 12, right: 12 })
            .borderRadius(17)
            .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .onClick(() => {
              this.controller.muteAllAmbient();
            })
        }

        Button('完成')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.accent_focus'))
          .backgroundColor($r('app.color.accent_focus_soft'))
          .height(34)
          .padding({ left: 14, right: 14 })
          .borderRadius(17)
          .responseRegion({ x: 0, y: -3, width: '100%', height: 40 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
          .onClick(() => {
            if (this.onClose) {
              this.onClose();
            }
          })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 12, bottom: 12 })

      // Scrollable Mixer Content
      Scroll() {
        Column({ space: 16 }) {
          // Curated & Custom Presets
          Column({ space: 8 }) {
            Text('氛围配方')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')

            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
              ForEach(this.allPresets(), (preset: SoundMixPreset) => {
                Row({ space: 4 }) {
                  Text(preset.name)
                    .fontSize(13)
                    .fontWeight(this.dataVersion >= 0 && this.isPresetActive(preset) ? FontWeight.Medium : FontWeight.Regular)
                    .fontColor(this.dataVersion >= 0 && this.isPresetActive(preset) ? '#FFFFFF' : $r('app.color.text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .constraintSize({ maxWidth: 180 })
                    .padding({
                      left: 12,
                      right: preset.isCustom ? 4 : 12,
                      top: 8,
                      bottom: 8
                    })
                    .responseRegion({ x: 0, y: -2, width: '100%', height: 40 })
                    .onClick(() => {
                      this.controller.applySoundPreset(preset);
                    })

                  if (preset.isCustom) {
                    Stack({ alignContent: Alignment.Center }) {
                      Text('×')
                        .fontSize(14)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(this.dataVersion >= 0 && this.isPresetActive(preset) ? '#FFFFFF' : $r('app.color.text_tertiary'))
                    }
                    .width(34)
                    .height(36)
                    .responseRegion({ x: -3, y: -2, width: 40, height: 40 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
                    .accessibilityText(`删除自定义配方 ${preset.name}`)
                    .onClick(() => {
                      this.controller.deleteCustomPreset(preset.id);
                    })
                  }
                }
                .backgroundColor(this.dataVersion >= 0 && this.isPresetActive(preset) ? $r('app.color.accent_focus_fill') : $r('app.color.surface_card_solid'))
                .border({
                  width: 0.5,
                  color: this.dataVersion >= 0 && this.isPresetActive(preset) ? $r('app.color.accent_focus_fill') : $r('app.color.border_hairline')
                })
                .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                .height(36)
                .borderRadius(18)
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                .margin({ right: 8, bottom: 8 })
              }, (preset: SoundMixPreset) => preset.id)
            }
            .width('100%')
          }
          .width('100%')

          // Individual Playable Tracks with Independent Sliders
          Column({ space: 10 }) {
            ForEach(PLAYABLE_AMBIENT_SOUNDS, (item: AmbientSoundOption) => {
              Column({ space: 6 }) {
                Row({ space: 12 }) {
                  Stack({ alignContent: Alignment.Center }) {
                    Column()
                      .backgroundColor(this.trackVolume(item.id) > 0.01 ? item.accentColor : $r('app.color.surface_pill'))
                      .animation({ duration: 180, curve: Curve.FastOutSlowIn })
                      .width(40)
                      .height(40)
                      .borderRadius(20)

                    Image(this.trackVolume(item.id) > 0.01 ? $r('app.media.ic_sound') : $r('app.media.ic_sound_off'))
                      .width(18)
                      .height(18)
                      .fillColor(this.trackVolume(item.id) > 0.01 ? '#FFFFFF' : item.accentColor)
                  }

                  Column({ space: 2 }) {
                    Text(item.name)
                      .fontSize(15)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary'))
                    Text(item.subtitle)
                      .fontSize(12)
                      .fontColor($r('app.color.text_secondary'))
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Text(this.trackVolume(item.id) > 0.01 ? `${Math.round(this.trackVolume(item.id) * 100)}%` : '关闭')
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.trackVolume(item.id) > 0.01 ? item.accentColor : $r('app.color.text_tertiary'))
                    .fontFeature('"tnum" 1')
                }
                .width('100%')
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
                .onClick(() => {
                  this.controller.toggleSoundTrack(item.id);
                })

                Slider({
                  value: Math.round(this.trackVolume(item.id) * 100),
                  min: 0,
                  max: 100,
                  step: 5,
                  style: SliderStyle.OutSet
                })
                  .width('100%')
                  .blockColor(this.trackVolume(item.id) > 0.01 ? item.accentColor : $r('app.color.text_tertiary'))
                  .selectedColor(item.accentColor)
                  .trackColor($r('app.color.ring_track'))
                  .onChange((val: number, mode: SliderChangeMode) => {
                    if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click || mode === SliderChangeMode.Moving) {
                      const nextVol = val / 100;
                      const currentVol = this.controller.getTrackVolume(item.id);
                      if ((val === 0 && currentVol > 0) || Math.abs(nextVol - currentVol) >= 0.04) {
                        this.controller.setSoundTrackVolume(item.id, nextVol);
                      }
                    }
                  })
              }
              .border({
                width: this.trackVolume(item.id) > 0.01 ? 1.2 : 0.5,
                color: this.trackVolume(item.id) > 0.01 ? item.accentColor : $r('app.color.border_hairline')
              })
              .animation({ duration: 180, curve: Curve.FastOutSlowIn })
              .width('100%')
              .padding({ left: 14, right: 14, top: 12, bottom: 8 })
              .borderRadius(18)
              .backgroundColor($r('app.color.surface_card_solid'))
            }, (item: AmbientSoundOption) => item.id)
          }
          .width('100%')

          // Save Custom Mix Preset
          if (this.activeCount > 0) {
            Column({ space: 10 }) {
              Text('保存当前混音为配方')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')

              Row({ space: 8 }) {
                TextInput({ placeholder: '例如：深夜编码、午后雨茶', text: this.presetNameInput })
                  .layoutWeight(1)
                  .height(42)
                  .maxLength(16)
                  .fontSize(14)
                  .fontColor($r('app.color.text_primary'))
                  .placeholderColor($r('app.color.text_tertiary'))
                  .backgroundColor($r('app.color.surface_pill'))
                  .borderRadius(14)
                  .padding({ left: 12, right: 12 })
                  .onChange((val: string) => {
                    this.presetNameInput = val;
                  })

                Button('保存')
                  .height(42)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.presetNameInput.trim().length > 0 ? '#FFFFFF' : $r('app.color.text_tertiary'))
                  .backgroundColor(this.presetNameInput.trim().length > 0 ? $r('app.color.accent_focus_fill') : $r('app.color.surface_pill'))
                  .borderRadius(14)
                  .padding({ left: 16, right: 16 })
                  .enabled(this.presetNameInput.trim().length > 0)
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                  .onClick(() => {
                    if (this.controller.saveCurrentMixAsPreset(this.presetNameInput)) {
                      this.presetNameInput = '';
                    }
                  })
              }
              .width('100%')
            }
            .width('100%')
            .padding(14)
            .borderRadius(18)
            .backgroundColor($r('app.color.surface_card_solid'))
            .border({ width: 0.5, color: $r('app.color.border_hairline') })
          }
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
