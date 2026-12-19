import { AMBIENT_SOUNDS, AmbientSoundId, AmbientSoundOption } from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

@Component
export struct SoundMixerSheet {
  @StorageProp(StoreKeys.SELECTED_SOUND) selectedSound: string = AmbientSoundId.NONE;
  @StorageProp(StoreKeys.SOUND_VOLUME) soundVolume: number = 0.65;
  onClose?: () => void;

  private controller: PomodoroController = PomodoroController.getInstance();

  build() {
    Scroll() {
      Column({ space: 16 }) {
      Row() {
        Column({ space: 2 }) {
          Text('白噪音氛围')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text('内置高保真无缝循环环境音，助你快速进入心流')
            .fontSize(12)
            .fontColor($r('app.color.text_secondary'))
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Button('完成')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.accent_focus'))
          .backgroundColor($r('app.color.accent_focus_soft'))
          .height(34)
          .padding({ left: 16, right: 16 })
          .borderRadius(17)
          .onClick(() => {
            if (this.onClose) {
              this.onClose();
            }
          })
      }
      .width('100%')

      Column({ space: 10 }) {
        ForEach([0, 2, 4], (rowStart: number) => {
          Row({ space: 10 }) {
            ForEach(AMBIENT_SOUNDS.slice(rowStart, rowStart + 2), (item: AmbientSoundOption) => {
              Row({ space: 12 }) {
                Stack({ alignContent: Alignment.Center }) {
                  Column()
                    .width(38)
                    .height(38)
                    .borderRadius(19)
                    .backgroundColor(this.selectedSound === item.id ? item.accentColor : $r('app.color.surface_pill'))

                  Image(item.id === AmbientSoundId.NONE ? $r('app.media.ic_sound_off') : $r('app.media.ic_sound'))
                    .width(18)
                    .height(18)
                    .fillColor(this.selectedSound === item.id ? '#FFFFFF' : item.accentColor)
                }

                Column({ space: 2 }) {
                  Text(item.name)
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.text_primary'))
                    .maxLines(1)
                  Text(item.subtitle)
                    .fontSize(11)
                    .fontColor($r('app.color.text_secondary'))
                    .maxLines(1)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .layoutWeight(1)
              .padding({ left: 12, right: 12, top: 14, bottom: 14 })
              .borderRadius(18)
              .backgroundColor($r('app.color.surface_card_solid'))
              .border({
                width: this.selectedSound === item.id ? 1.5 : 0.5,
                color: this.selectedSound === item.id ? item.accentColor : $r('app.color.border_hairline')
              })
              .onClick(() => {
                this.controller.selectAmbientSound(item.id);
              })
            }, (item: AmbientSoundOption) => `${item.id}_${this.selectedSound === item.id}`)
          }
          .width('100%')
        }, (rowStart: number) => `sound_row_${rowStart}_${this.selectedSound}`)
      }
      .width('100%')

      // Volume slider card
      Column({ space: 8 }) {
        Row() {
          Text('环境音音量')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          Blank()
          Text(`${Math.round(this.soundVolume * 100)}%`)
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .fontFeature('"tnum" 1')
        }
        .width('100%')

        Slider({
          value: Math.round(this.soundVolume * 100),
          min: 5,
          max: 100,
          step: 5,
          style: SliderStyle.OutSet
        })
          .blockColor($r('app.color.accent_focus'))
          .selectedColor($r('app.color.accent_focus'))
          .trackColor($r('app.color.ring_track'))
          .enabled(this.selectedSound !== AmbientSoundId.NONE)
          .onChange((val: number) => {
            this.controller.setAmbientVolume(val / 100);
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 14, bottom: 10 })
      .borderRadius(18)
      .backgroundColor($r('app.color.surface_card_solid'))
      .border({ width: 0.5, color: $r('app.color.border_hairline') })
      .opacity(this.selectedSound === AmbientSoundId.NONE ? 0.55 : 1)
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 12, bottom: 28 })
    }
    .width('100%')
    .scrollBar(BarState.Off)
  }
}
