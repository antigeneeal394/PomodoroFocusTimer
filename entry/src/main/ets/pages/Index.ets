import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { FocusTabContent } from './FocusTabContent';
import { GardenTabContent } from './GardenTabContent';
import { SettingsTabContent } from './SettingsTabContent';
import { HarvestSheet } from '../components/HarvestSheet';

@Entry
@Component
struct Index {
  @State activeTabIndex: number = 0;
  @State tabsBoundIndex: number = 0;
  @StorageLink(StoreKeys.REQUESTED_TAB) @Watch('onExternalTabRequest') requestedTab: number = -1;
  @StorageLink(StoreKeys.HARVEST_OPEN) showHarvestSheet: boolean = false;
  @StorageProp(StoreKeys.DIAL_DRAGGING) isDialDragging: boolean = false;
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.TOP_SAFE_VP) topSafeVp: number = 38;
  @StorageProp(StoreKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(StoreKeys.TOAST_MESSAGE) toastMessage: string = '';
  @StorageProp(StoreKeys.TOAST_TICK) @Watch('onToastUpdate') toastTick: number = 0;

  @State toastVisible: boolean = false;
  @State isCompactLandscape: boolean = false;
  private toastTimerId: number = -1;
  private tabsController: TabsController = new TabsController();
  private controller: PomodoroController = PomodoroController.getInstance();

  aboutToAppear(): void {
    this.controller.init(null);
    if (this.requestedTab >= 0 && this.requestedTab <= 2) {
      this.activeTabIndex = this.requestedTab;
      this.tabsBoundIndex = this.requestedTab;
      this.requestedTab = -1;
    }
  }

  onPageShow(): void {
    this.controller.consumePendingHarvestOnIndexShow();
  }

  aboutToDisappear(): void {
    if (this.toastTimerId !== -1) {
      clearTimeout(this.toastTimerId);
      this.toastTimerId = -1;
    }
  }

  onBackPress(): boolean {
    if (this.activeTabIndex !== 0) {
      this.switchTabTo(0);
      return true;
    }
    return false;
  }

  private switchTabTo(targetIndex: number): void {
    const safeIndex = Math.max(0, Math.min(2, targetIndex));
    if (safeIndex === this.activeTabIndex && safeIndex === this.tabsBoundIndex) {
      return;
    }
    this.activeTabIndex = safeIndex;
    this.tabsController.changeIndex(safeIndex);
  }

  private onExternalTabRequest(): void {
    if (this.requestedTab >= 0 && this.requestedTab <= 2) {
      const target = this.requestedTab;
      this.requestedTab = -1;
      this.switchTabTo(target);
    }
  }

  private onToastUpdate(): void {
    if (!this.toastMessage) {
      return;
    }
    this.getUIContext().animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => {
      this.toastVisible = true;
    });
    if (this.toastTimerId !== -1) {
      clearTimeout(this.toastTimerId);
    }
    this.toastTimerId = setTimeout(() => {
      this.toastTimerId = -1;
      this.getUIContext().animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => {
        this.toastVisible = false;
      });
    }, 2600);
  }

  @Builder
  harvestSheetBuilder() {
    HarvestSheet()
  }

  @Builder
  navTabItem(index: number, label: string, icon: Resource) {
    Column({ space: this.isCompactLandscape ? 1 : 3 }) {
      Image(icon)
        .width(this.isCompactLandscape ? 18 : 21)
        .height(this.isCompactLandscape ? 18 : 21)
        .fillColor(this.activeTabIndex === index ? $r('app.color.accent_focus') : $r('app.color.text_tertiary'))

      Text(label)
        .fontSize(this.isCompactLandscape ? 10 : 11)
        .fontWeight(this.activeTabIndex === index ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(this.activeTabIndex === index ? $r('app.color.accent_focus') : $r('app.color.text_tertiary'))
        .maxLines(1)
    }
    .backgroundColor(this.activeTabIndex === index ? $r('app.color.accent_focus_soft') : Color.Transparent)
    .animation({ duration: 200, curve: Curve.FastOutSlowIn })
    .layoutWeight(1)
    .height(this.isCompactLandscape ? 38 : 48)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .borderRadius(this.isCompactLandscape ? 19 : 24)
    .responseRegion({ x: 0, y: this.isCompactLandscape ? -2 : 0, width: '100%', height: this.isCompactLandscape ? 42 : 48 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.93 })
    .accessibilityGroup(true)
    .accessibilityText(`${label}标签页${this.activeTabIndex === index ? '，当前已选中' : ''}`)
    .onClick(() => {
      this.switchTabTo(index);
    })
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Tabs({ barPosition: BarPosition.End, index: this.tabsBoundIndex, controller: this.tabsController }) {
        TabContent() {
          FocusTabContent()
        }

        TabContent() {
          GardenTabContent()
        }

        TabContent() {
          SettingsTabContent()
        }
      }
      .barHeight(0)
      .scrollable(!this.isDialDragging)
      .animationDuration(260)
      .animationMode(AnimationMode.CONTENT_FIRST)
      .edgeEffect(EdgeEffect.Spring)
      .onAnimationStart((_fromIndex: number, targetIndex: number) => {
        this.activeTabIndex = targetIndex;
      })
      .onChange((index: number) => {
        this.activeTabIndex = index;
        this.tabsBoundIndex = index;
      })
      .width('100%')
      .height('100%')

      // Floating 3-Tab Botanical Pill Navigation Bar (onTouch consumes gap hits so taps never leak to underlying Scroll)
      Row({ space: 6 }) {
        this.navTabItem(0, '专注', $r('app.media.ic_focus'))
        this.navTabItem(1, '花园', $r('app.media.ic_garden'))
        this.navTabItem(2, '设置', $r('app.media.ic_settings'))
      }
      .width(this.isCompactLandscape ? '56%' : '88%')
      .constraintSize({
        minWidth: 200,
        maxWidth: this.isCompactLandscape ? 300 : 380
      })
      .height(this.isCompactLandscape ? 46 : 58)
      .padding({ left: 6, right: 6 })
      .borderRadius(this.isCompactLandscape ? 23 : 29)
      .backgroundColor($r('app.color.surface_glass_bar'))
      .border({ width: 0.6, color: $r('app.color.border_hairline') })
      .shadow({
        radius: 22,
        color: this.isDark ? '#59000000' : '#1A16241C',
        offsetX: 0,
        offsetY: 8
      })
      .margin({ bottom: this.isCompactLandscape ? Math.max(8, this.bottomSafeVp) : Math.max(12, this.bottomSafeVp) })
      .zIndex(10)
      .onTouch((event: TouchEvent) => {
        event.stopPropagation();
      })

      // Floating Toast Pill
      if (this.toastVisible && this.toastMessage.length > 0) {
        Row({ space: 8 }) {
          Column()
            .width(6)
            .height(6)
            .borderRadius(3)
            .backgroundColor('#6DD4A6')
            .flexShrink(0)
          Text(this.toastMessage)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .flexShrink(1)
        }
        .constraintSize({ maxWidth: '86%', minHeight: 42 })
        .padding({ left: 16, right: 18, top: 10, bottom: 10 })
        .borderRadius(22)
        .backgroundColor(this.isDark ? '#E6222D28' : '#E616221B')
        .shadow({
          radius: 16,
          color: '#38000000',
          offsetX: 0,
          offsetY: 6
        })
        .position({ x: '50%', y: this.isCompactLandscape ? Math.max(10, this.topSafeVp) : this.topSafeVp + 12 })
        .markAnchor({ x: '50%', y: 0 })
        .transition(TransitionEffect.OPACITY
          .combine(TransitionEffect.translate({ y: -12 }))
          .animation({ duration: 220, curve: Curve.FastOutSlowIn }))
        .zIndex(30)
        .accessibilityText(this.toastMessage)
        .onClick(() => {
          this.toastVisible = false;
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
    .onAreaChange((_oldVal: Area, newVal: Area) => {
      const w = Number(newVal.width);
      const h = Number(newVal.height);
      if (!isNaN(w) && !isNaN(h) && w > 0 && h > 0) {
        const compact = h < 500;
        if (compact !== this.isCompactLandscape) {
          this.isCompactLandscape = compact;
        }
      }
    })
    .bindSheet($$this.showHarvestSheet, this.harvestSheetBuilder(), {
      detents: [SheetSize.MEDIUM, SheetSize.LARGE],
      dragBar: true,
      scrollSizeMode: ScrollSizeMode.CONTINUOUS,
      backgroundColor: $r('app.color.page_bg'),
      blurStyle: BlurStyle.NONE,
      preferType: SheetType.CENTER,
      onDisappear: () => {
        this.controller.onHarvestSheetDisappeared();
      }
    })
  }
}
