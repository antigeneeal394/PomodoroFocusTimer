import { getPlantSpeciesMeta, HarvestPayload, PlantSpeciesId, TimerPhase } from '../model/PomodoroModels';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { PlantThumbnailCanvas } from './PlantRenderer';

@Component
export struct HarvestSheet {
  @StorageProp(StoreKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.LEFT_SAFE_VP) leftSafeVp: number = 0;
  @StorageProp(StoreKeys.RIGHT_SAFE_VP) rightSafeVp: number = 0;
  @StorageProp(StoreKeys.RUNNING) isRunning: boolean = false;
  @StorageProp(StoreKeys.PHASE) phase: string = TimerPhase.FOCUS;
  @State noteInput: string = '';

  private controller: PomodoroController = PomodoroController.getInstance();
  private handledViaButton: boolean = false;

  aboutToAppear(): void {
    this.noteInput = '';
    this.handledViaButton = false;
  }

  aboutToDisappear(): void {
    if (!this.handledViaButton && this.noteInput.trim().length > 0) {
      this.controller.saveHarvestNoteIfPresent(this.noteInput);
    }
  }

  private isBreakAutoRunning(): boolean {
    return this.isRunning && this.phase === TimerPhase.BREAK;
  }

  private payload(): HarvestPayload {
    const latest = this.controller.getLastHarvest();
    if (latest) {
      return latest;
    }
    return {
      recordId: '',
      plantId: PlantSpeciesId.PINE,
      durationMinutes: 25,
      tagLabel: '学习',
      tagColor: '#236B52',
      withered: false,
      todayGrownCount: 1,
      todayMinutes: 25,
      nextBreakMinutes: 5,
      isNextLongBreak: false
    };
  }

  build() {
    Column() {
      Scroll() {
        Column({ space: 14 }) {
          Stack({ alignContent: Alignment.Center }) {
            Column()
              .width(118)
              .height(118)
              .borderRadius(59)
              .backgroundColor($r('app.color.accent_focus_soft'))

            PlantThumbnailCanvas({
              plantId: this.payload().plantId,
              stage: 3,
              withered: false,
              isDark: this.isDark,
              canvasSize: 102
            })
          }
          .margin({ top: 8 })

          Column({ space: 6 }) {
            Text(`收获一株「${getPlantSpeciesMeta(this.payload().plantId).name}」`)
              .fontSize(22)
              .minFontSize(17)
              .maxFontSize(22)
              .maxLines(1)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))

            Text(`${this.payload().tagLabel} · 专注 ${this.payload().durationMinutes} 分钟 · 今日第 ${this.payload().todayGrownCount} 株`)
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(2)
              .textAlign(TextAlign.Center)
          }
          .alignItems(HorizontalAlign.Center)

          TextInput({ placeholder: '写一句此刻的收获或心情（可选）...', text: this.noteInput })
            .width('100%')
            .height(46)
            .maxLength(120)
            .fontSize(14)
            .fontColor($r('app.color.text_primary'))
            .placeholderColor($r('app.color.text_tertiary'))
            .backgroundColor($r('app.color.surface_card_solid'))
            .border({ width: 0.5, color: $r('app.color.border_hairline') })
            .borderRadius(16)
            .padding({ left: 14, right: 14 })
            .margin({ top: 4 })
            .onChange((val: string) => {
              this.noteInput = val;
            })
        }
        .width('100%')
        .padding({
          left: Math.max(20, this.leftSafeVp + 10),
          right: Math.max(20, this.rightSafeVp + 10),
          top: 8,
          bottom: 16
        })
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .layoutWeight(1)
      .align(Alignment.TopStart)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .nestedScroll({
        scrollForward: NestedScrollMode.PARENT_FIRST,
        scrollBackward: NestedScrollMode.SELF_FIRST
      })

      Column({ space: 10 }) {
        Button(this.isBreakAutoRunning()
          ? `继续享受 ${this.payload().nextBreakMinutes} 分钟${this.payload().isNextLongBreak ? '长' : ''}休息`
          : (this.payload().isNextLongBreak
            ? `开始 ${this.payload().nextBreakMinutes} 分钟长休息`
            : `开始 ${this.payload().nextBreakMinutes} 分钟休息`))
          .width('100%')
          .height(48)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .backgroundColor($r('app.color.accent_break_fill'))
          .borderRadius(24)
          .padding({ left: 12, right: 12 })
          .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.96 })
          .onClick(() => {
            this.handledViaButton = true;
            this.controller.dismissHarvest(this.noteInput, true);
          })

        Button(this.isBreakAutoRunning() ? '跳过休息，回到专注' : '收入花园，稍后再休')
          .width('100%')
          .height(44)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.accent_focus'))
          .backgroundColor($r('app.color.accent_focus_soft'))
          .borderRadius(22)
          .padding({ left: 12, right: 12 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
          .onClick(() => {
            this.handledViaButton = true;
            this.controller.dismissHarvest(this.noteInput, false);
          })
      }
      .width('100%')
      .padding({
        left: Math.max(20, this.leftSafeVp + 10),
        right: Math.max(20, this.rightSafeVp + 10),
        top: 8,
        bottom: Math.max(18, this.bottomSafeVp + 8)
      })
    }
    .width('100%')
    .height('100%')
  }
}
