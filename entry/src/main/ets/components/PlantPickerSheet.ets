import {
  PLANT_SPECIES_LIST,
  PlantSpeciesId,
  PlantSpeciesMeta
} from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { PlantThumbnailCanvas } from './PlantRenderer';

@Component
export struct PlantPickerSheet {
  @StorageProp(StoreKeys.SELECTED_PLANT) selectedPlant: string = PlantSpeciesId.PINE;
  @StorageProp(StoreKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.LEFT_SAFE_VP) leftSafeVp: number = 0;
  @StorageProp(StoreKeys.RIGHT_SAFE_VP) rightSafeVp: number = 0;
  onClose?: () => void;

  private controller: PomodoroController = PomodoroController.getInstance();

  build() {
    Column() {
      Row({ space: 10 }) {
        Column({ space: 3 }) {
          Text('选择专注植物')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .maxLines(1)
          Text('种下一颗种子，陪你走完这段不被打扰的时光')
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
        Column() {
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
            ForEach(PLANT_SPECIES_LIST, (plant: PlantSpeciesMeta) => {
              Column({ space: 6 }) {
                PlantThumbnailCanvas({
                  plantId: plant.id,
                  stage: 3,
                  withered: false,
                  isDark: this.isDark,
                  canvasSize: 72
                })

                Text(plant.name)
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.selectedPlant === plant.id ? $r('app.color.accent_focus') : $r('app.color.text_primary'))
                  .maxLines(1)

                Text(plant.tagline)
                  .fontSize(11)
                  .fontColor($r('app.color.text_secondary'))
                  .textAlign(TextAlign.Center)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
              }
              .backgroundColor(this.selectedPlant === plant.id ? $r('app.color.accent_focus_soft') : $r('app.color.surface_card_solid'))
              .border({
                width: this.selectedPlant === plant.id ? 1.5 : 0.5,
                color: this.selectedPlant === plant.id ? $r('app.color.accent_focus') : $r('app.color.border_hairline')
              })
              .animation({ duration: 180, curve: Curve.FastOutSlowIn })
              .width('48.2%')
              .padding({ left: 10, right: 10, top: 12, bottom: 14 })
              .margin({ bottom: 12 })
              .borderRadius(20)
              .alignItems(HorizontalAlign.Center)
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.95 })
              .onClick(() => {
                this.controller.selectPlant(plant.id);
                if (this.onClose) {
                  this.onClose();
                }
              })
            }, (plant: PlantSpeciesMeta) => plant.id)
          }
          .width('100%')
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
