import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { FocusTabContent } from './FocusTabContent';
import { TasksTabContent } from './TasksTabContent';
import { StatsTabContent } from './StatsTabContent';
import { SettingsTabContent } from './SettingsTabContent';
import { FocusReflectionSheet } from '../components/FocusReflectionSheet';

@Entry
@Component
struct Index {
  @StorageLink(StoreKeys.REQUESTED_TAB) @Watch('onRequestedTabChange') requestedTab: number = 0;
  @State activeTabIndex: number = 0;
  @State tabsBoundIndex: number = 0;
  @State showReflectionSheet: boolean = false;
  @StorageProp(StoreKeys.BANNER_MSG) bannerMessage: string = '';
  @StorageProp(StoreKeys.BOTTOM_SAFE_VP) bottomSafeVp: number = 24;
  @StorageProp(StoreKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(StoreKeys.PENDING_REFLECTION_ID) @Watch('onPendingReflectionChange') pendingReflectionId: string = '';
  @StorageProp(StoreKeys.PENDING_REFLECTION_TASK_ID) pendingReflectionTaskId: string = '';
  @StorageProp(StoreKeys.PENDING_REFLECTION_MIN) pendingReflectionMin: number = 25;
  @StorageProp(StoreKeys.PENDING_REFLECTION_TITLE) pendingReflectionTitle: string = '';
  @StorageProp(StoreKeys.PENDING_REFLECTION_INT) pendingReflectionInt: number = 0;

  private controller: PomodoroController = PomodoroController.getInstance();
  private tabsController: TabsController = new TabsController();

  pageTransition() {
    PageTransitionEnter({ type: RouteType.Pop, duration: 220, curve: Curve.FastOutSlowIn })
      .opacity(0.65)
      .scale({ x: 0.98, y: 0.98 });
    PageTransitionExit({ type: RouteType.Push, duration: 200, curve: Curve.FastOutSlowIn })
      .opacity(0.65)
      .scale({ x: 0.98, y: 0.98 });
  }

  aboutToAppear(): void {
    try {
      this.controller.initFallbackForPreview(this.getUIContext().getHostContext());
    } catch (err) {
      this.controller.initFallbackForPreview();
    }
    const safeInitial = Math.max(0, Math.min(3, this.requestedTab));
    if (safeInitial !== this.requestedTab) {
      this.requestedTab = safeInitial;
    }
    this.activeTabIndex = safeInitial;
    this.tabsBoundIndex = safeInitial;
    this.showReflectionSheet = this.pendingReflectionId.length > 0;
  }

  onBackPress(): boolean {
    if (this.activeTabIndex !== 0) {
      this.switchTab(0);
      return true;
    }
    return false;
  }

  private onRequestedTabChange(): void {
    const safeIndex = Math.max(0, Math.min(3, this.requestedTab));
    if (safeIndex !== this.requestedTab) {
      this.requestedTab = safeIndex;
      return;
    }
    if (safeIndex !== this.activeTabIndex || safeIndex !== this.tabsBoundIndex) {
      this.activeTabIndex = safeIndex;
      try {
        this.tabsController.changeIndex(safeIndex);
      } catch (err) {
        this.tabsBoundIndex = safeIndex;
      }
    }
  }

  private switchTab(targetIndex: number): void {
    const safeIndex = Math.max(0, Math.min(3, targetIndex));
    if (safeIndex === this.activeTabIndex && safeIndex === this.tabsBoundIndex) {
      return;
    }
    // Per Huawei Tabs manual: use tabsController.changeIndex() rather than mutating Tabs index directly so 240ms animation runs
    this.activeTabIndex = safeIndex;
    try {
      this.tabsController.changeIndex(safeIndex);
    } catch (err) {
      this.tabsBoundIndex = safeIndex;
    }
  }

  private onPendingReflectionChange(): void {
    this.showReflectionSheet = this.pendingReflectionId.length > 0;
  }

  @Builder
  reflectionSheetBuilder() {
    FocusReflectionSheet({
      recordId: this.pendingReflectionId,
      boundTaskId: this.pendingReflectionTaskId,
      durationMinutes: this.pendingReflectionMin,
      taskTitle: this.pendingReflectionTitle,
      interruptions: this.pendingReflectionInt,
      onClose: () => {
        this.showReflectionSheet = false;
      }
    })
  }

  @Builder
  navTabItem(index: number, label: string, icon: Resource) {
    Column({ space: 3 }) {
      Image(icon)
        .fillColor(this.activeTabIndex === index
          ? $r('app.color.accent_focus')
          : $r('app.color.text_tertiary'))
        .scale({
          x: this.activeTabIndex === index ? 1.06 : 1.0,
          y: this.activeTabIndex === index ? 1.06 : 1.0
        })
        .animation({ duration: 200, curve: Curve.FastOutSlowIn })
        .width(22)
        .height(22)

      Text(label)
        .fontSize(11)
        .fontWeight(this.activeTabIndex === index ? FontWeight.Medium : FontWeight.Regular)
        .fontColor(this.activeTabIndex === index
          ? $r('app.color.accent_focus')
          : $r('app.color.text_tertiary'))
    }
    .backgroundColor(this.activeTabIndex === index
      ? $r('app.color.accent_focus_soft')
      : Color.Transparent)
    .animation({ duration: 200, curve: Curve.FastOutSlowIn })
    .layoutWeight(1)
    .height(52)
    .justifyContent(FlexAlign.Center)
    .borderRadius(22)
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.92 })
    .accessibilityGroup(true)
    .accessibilityText(`${label}标签页${this.activeTabIndex === index ? '，当前选中' : ''}`)
    .onClick(() => {
      this.switchTab(index);
    })
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      // Hardware-accelerated Tabs preserve scroll positions, Canvas, and cached stats across switches
      Tabs({ barPosition: BarPosition.End, index: this.tabsBoundIndex, controller: this.tabsController }) {
        TabContent() {
          FocusTabContent()
        }

        TabContent() {
          TasksTabContent()
        }

        TabContent() {
          StatsTabContent()
        }

        TabContent() {
          SettingsTabContent()
        }
      }
      .barWidth(0)
      .barHeight(0)
      .scrollable(false)
      .animationDuration(240)
      .animationMode(AnimationMode.CONTENT_FIRST)
      .fadingEdge(false)
      .onAnimationStart((_index: number, targetIndex: number) => {
        if (this.activeTabIndex !== targetIndex) {
          this.activeTabIndex = targetIndex;
        }
      })
      .onChange((index: number) => {
        this.activeTabIndex = index;
        this.tabsBoundIndex = index;
        if (this.requestedTab !== index) {
          this.requestedTab = index;
        }
      })
      .width('100%')
      .height('100%')

      // Floating Completion / Status Toast Banner positioned cleanly above bottom nav bar
      if (this.bannerMessage.length > 0) {
        Row({ space: 8 }) {
          Column()
            .width(8)
            .height(8)
            .borderRadius(4)
            .backgroundColor($r('app.color.accent_focus'))
          Text(this.bannerMessage)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .maxLines(2)
            .layoutWeight(1)
        }
        .width('90%')
        .constraintSize({ maxWidth: 440, minHeight: 42 })
        .padding({ left: 16, right: 16, top: 10, bottom: 10 })
        .margin({ bottom: 78 + Math.max(14, this.bottomSafeVp + 4) })
        .borderRadius(18)
        .backgroundColor($r('app.color.surface_glass_bar'))
        .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
        .border({ width: 0.5, color: $r('app.color.border_hairline') })
        .shadow({
          radius: 18,
          color: this.isDark ? '#55000000' : '#1F000000',
          offsetX: 0,
          offsetY: 6
        })
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
        .accessibilityGroup(true)
        .onClick(() => {
          this.controller.dismissBanner();
        })
        .transition(TransitionEffect.OPACITY
          .combine(TransitionEffect.translate({ y: 12 }))
          .animation({ duration: 220, curve: Curve.FastOutSlowIn }))
      }

      // HarmonyOS Native Floating Frosted-Glass Bottom Navigation Bar (persistent nodes -> silky transitions)
      Row({ space: 2 }) {
        this.navTabItem(0, '专注', $r('app.media.ic_focus'))
        this.navTabItem(1, '任务', $r('app.media.ic_tasks'))
        this.navTabItem(2, '统计', $r('app.media.ic_stats'))
        this.navTabItem(3, '设置', $r('app.media.ic_settings'))
      }
      .width('92%')
      .constraintSize({ maxWidth: 444 })
      .padding(6)
      .margin({ bottom: Math.max(14, this.bottomSafeVp + 4) })
      .borderRadius(30)
      .backgroundColor($r('app.color.surface_glass_bar'))
      .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
      .border({ width: 0.5, color: $r('app.color.border_hairline') })
      .shadow({
        radius: 26,
        color: this.isDark ? '#66000000' : '#1A0F172A',
        offsetX: 0,
        offsetY: 8
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
    .bindSheet($$this.showReflectionSheet, this.reflectionSheetBuilder(), {
      detents: [SheetSize.MEDIUM, SheetSize.LARGE],
      backgroundColor: $r('app.color.page_bg'),
      blurStyle: BlurStyle.Thick,
      scrollSizeMode: ScrollSizeMode.CONTINUOUS,
      showClose: false,
      onDisappear: () => {
        if (this.pendingReflectionId.length > 0) {
          this.controller.dismissPendingReflection();
        }
      }
    })
  }
}
