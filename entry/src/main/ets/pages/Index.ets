import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';
import { FocusTabContent } from './FocusTabContent';
import { TasksTabContent } from './TasksTabContent';
import { StatsTabContent } from './StatsTabContent';
import { SettingsTabContent } from './SettingsTabContent';
import { FocusReflectionSheet } from '../components/FocusReflectionSheet';

interface NavTabItem {
  index: number;
  label: string;
  icon: Resource;
}

@Entry
@Component
struct Index {
  @StorageLink(StoreKeys.REQUESTED_TAB) currentIndex: number = 0;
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
  private readonly navItems: NavTabItem[] = [
    { index: 0, label: '专注', icon: $r('app.media.ic_focus') },
    { index: 1, label: '任务', icon: $r('app.media.ic_tasks') },
    { index: 2, label: '统计', icon: $r('app.media.ic_stats') },
    { index: 3, label: '设置', icon: $r('app.media.ic_settings') }
  ];

  aboutToAppear(): void {
    try {
      this.controller.initFallbackForPreview(this.getUIContext().getHostContext());
    } catch (err) {
      this.controller.initFallbackForPreview();
    }
    if (this.currentIndex < 0 || this.currentIndex > 3) {
      this.currentIndex = 0;
    }
    this.showReflectionSheet = this.pendingReflectionId.length > 0;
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

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      // Main Tab Content Area
      Column() {
        if (this.currentIndex === 0) {
          FocusTabContent()
        } else if (this.currentIndex === 1) {
          TasksTabContent()
        } else if (this.currentIndex === 2) {
          StatsTabContent()
        } else {
          SettingsTabContent()
        }
      }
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
        .constraintSize({ maxWidth: 440 })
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
        .accessibilityGroup(true)
        .onClick(() => {
          this.controller.dismissBanner();
        })
        .transition(TransitionEffect.OPACITY.animation({ duration: 220 }))
      }

      // HarmonyOS Native Floating Frosted-Glass Bottom Navigation Bar
      Row() {
        ForEach(this.navItems, (item: NavTabItem) => {
          Column({ space: 3 }) {
            Image(item.icon)
              .width(22)
              .height(22)
              .fillColor(this.currentIndex === item.index
                ? $r('app.color.accent_focus')
                : $r('app.color.text_tertiary'))

            Text(item.label)
              .fontSize(11)
              .fontWeight(this.currentIndex === item.index ? FontWeight.Medium : FontWeight.Regular)
              .fontColor(this.currentIndex === item.index
                ? $r('app.color.accent_focus')
                : $r('app.color.text_tertiary'))
          }
          .layoutWeight(1)
          .height(52)
          .justifyContent(FlexAlign.Center)
          .borderRadius(22)
          .backgroundColor(this.currentIndex === item.index
            ? $r('app.color.accent_focus_soft')
            : Color.Transparent)
          .accessibilityGroup(true)
          .onClick(() => {
            this.currentIndex = item.index;
          })
        }, (item: NavTabItem) => `nav_${item.index}_${this.currentIndex === item.index}`)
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
      showClose: false,
      onDisappear: () => {
        if (this.pendingReflectionId.length > 0) {
          this.controller.dismissPendingReflection();
        }
      }
    })
  }
}
