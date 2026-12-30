import {
  AMBIENT_SOUNDS,
  AmbientSoundId,
  AmbientSoundOption,
  PLAYABLE_AMBIENT_SOUNDS
} from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct SoundSceneSheet {
  @StorageProp(StoreKeys.SOUND_SCENE_ID) primarySceneId: string = AmbientSoundId.NONE;
  @StorageProp(StoreKeys.SOUND_SUMMARY) soundSummary: string = '静谧无声';
  @StorageProp(StoreKeys.SOUND_ACTIVE_COUNT) @Watch('onActiveCountChanged') activeCount: number = 0;
  @StorageProp(StoreKeys.DATA_VERSION) dataVersion: number = 0;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.LEFT_SAFE_VP) leftSafeVp: number = 0;
  @StorageProp(StoreKeys.RIGHT_SAFE_VP) rightSafeVp: number = 0;
  @State mixerExpanded: boolean = false;
  onClose?: () => void;

  private controller: PomodoroController = PomodoroController.getInstance();

  aboutToAppear(): void {
    this.mixerExpanded = this.activeCount > 0;
  }

  private onActiveCountChanged(): void {
    if (this.activeCount > 0) {
      this.mixerExpanded = true;
    }
  }

  private trackVolume(soundId: AmbientSoundId): number {
    const _v = this.dataVersion;
    return _v >= 0 ? this.controller.getTrackVolume(soundId) : 0;
  }

  private isSceneSelected(id: AmbientSoundId): boolean {
    if (id === AmbientSoundId.NONE) {
      return this.activeCount === 0;
    }
    return this.trackVolume(id) > 0.01;
  }

  build() {
    Column() {
      // Sticky Header
      Row({ space: 10 }) {
        Column({ space: 3 }) {
          Text('潮汐声景')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
          Text(this.activeCount > 0 ? `正在伴奏 · ${this.soundSummary}` : '选一处自然声音，营造专属专注氛围')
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
            if (this.onClose) {
              this.onClose();
            }
          })
      }
      .width('100%')
      .padding({
        left: Math.max(18, this.leftSafeVp + 10),
        right: Math.max(18, this.rightSafeVp + 10),
        top: 12,
        bottom: 12
      })

      Scroll() {
        Column({ space: 14 }) {
          // 2-column Tide atmospheric scene cards (1 tap switches soundscape & Focus backdrop tint)
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
            ForEach(AMBIENT_SOUNDS, (scene: AmbientSoundOption) => {
              Column({ space: 6 }) {
                Row() {
                  Column()
                    .width(10)
                    .height(10)
                    .borderRadius(5)
                    .backgroundColor(this.isSceneSelected(scene.id) ? '#FFFFFF' : scene.accentColor)
                  Blank()
                  if (this.isSceneSelected(scene.id)) {
                    Image($r('app.media.ic_check'))
                      .width(14)
                      .height(14)
                      .fillColor('#FFFFFF')
                  }
                }
                .width('100%')

                Text(scene.name)
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.isSceneSelected(scene.id) ? '#FFFFFF' : $r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')

                Text(scene.subtitle)
                  .fontSize(11)
                  .fontColor(this.isSceneSelected(scene.id) ? 'rgba(255,255,255,0.85)' : $r('app.color.text_secondary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
              }
              .backgroundColor(this.isSceneSelected(scene.id) ? scene.accentColor : $r('app.color.surface_card_solid'))
              .border({
                width: this.isSceneSelected(scene.id) ? 1.2 : 0.5,
                color: this.isSceneSelected(scene.id) ? scene.accentColor : $r('app.color.border_hairline')
              })
              .animation({ duration: 180, curve: Curve.FastOutSlowIn })
              .width('48.5%')
              .padding(14)
              .margin({ bottom: 10 })
              .borderRadius(18)
              .alignItems(HorizontalAlign.Start)
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
              .onClick(() => {
                if (scene.id === AmbientSoundId.NONE) {
                  this.mixerExpanded = false;
                } else {
                  this.mixerExpanded = true;
                }
                this.controller.selectSoundScene(scene.id);
              })
            }, (scene: AmbientSoundOption) => scene.id)
          }
          .width('100%')

          // Light optional volume & multi-layer fine tuning (kept mounted during slider drag to 0)
          if (this.activeCount > 0 || this.mixerExpanded) {
            Column({ space: 10 }) {
              Row() {
                Text('轻混音微调')
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text_secondary'))
                Blank()
                Text('可叠加任意声景')
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
              }
              .width('100%')

              ForEach(PLAYABLE_AMBIENT_SOUNDS, (track: AmbientSoundOption) => {
                Row({ space: 10 }) {
                  Button(track.name)
                    .fontColor(this.trackVolume(track.id) > 0.01 ? '#FFFFFF' : $r('app.color.text_secondary'))
                    .backgroundColor(this.trackVolume(track.id) > 0.01 ? track.accentColor : $r('app.color.surface_pill'))
                    .animation({ duration: 160, curve: Curve.FastOutSlowIn })
                    .constraintSize({ minWidth: 68 })
                    .height(32)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .borderRadius(16)
                    .padding({ left: 10, right: 10 })
                    .responseRegion({ x: 0, y: -4, width: '100%', height: 40 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
                    .onClick(() => {
                      this.controller.toggleSoundTrack(track.id);
                    })

                  Slider({
                    value: Math.round(this.trackVolume(track.id) * 100),
                    min: 0,
                    max: 100,
                    step: 5,
                    style: SliderStyle.OutSet
                  })
                    .layoutWeight(1)
                    .blockColor(this.trackVolume(track.id) > 0.01 ? track.accentColor : $r('app.color.text_tertiary'))
                    .selectedColor(track.accentColor)
                    .trackColor($r('app.color.ring_track'))
                    .accessibilityText(`${track.name}音量调节`)
                    .onChange((val: number, mode: SliderChangeMode) => {
                      if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click || mode === SliderChangeMode.Moving) {
                        const nextVol = val / 100;
                        const curVol = this.controller.getTrackVolume(track.id);
                        if ((val === 0 && curVol > 0) || Math.abs(nextVol - curVol) >= 0.04) {
                          this.controller.setSoundTrackVolume(track.id, nextVol);
                        }
                      }
                    })
                }
                .width('100%')
              }, (track: AmbientSoundOption) => track.id)
            }
            .width('100%')
            .padding(14)
            .borderRadius(18)
            .backgroundColor($r('app.color.surface_card_solid'))
            .border({ width: 0.5, color: $r('app.color.border_hairline') })
          }
        }
        .width('100%')
        .padding({
          left: Math.max(18, this.leftSafeVp + 10),
          right: Math.max(18, this.rightSafeVp + 10),
          top: 4,
          bottom: Math.max(24, this.bottomSafeVp + 14)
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
}
