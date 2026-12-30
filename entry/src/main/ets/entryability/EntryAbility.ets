import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { UIContext, window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

const DOMAIN = 0x0001;
const TAG = 'EntryAbility';

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | null = null;
  private pendingAction: string = '';
  private lastPortraitTopSafeVp: number = 38;

  onCreate(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onCreate');
    const controller = PomodoroController.getInstance();
    controller.init(this.context);

    const isDark = this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    AppStorage.setOrCreate<boolean>(StoreKeys.IS_DARK, isDark);

    this.extractWidgetAction(want);
  }

  onNewWant(want: Want, _launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onNewWant');
    this.extractWidgetAction(want);
    this.consumePendingAction();
  }

  private extractWidgetAction(want: Want): void {
    if (!want || !want.parameters) {
      return;
    }
    const rawParams = want.parameters['params'];
    if (typeof rawParams === 'string' && rawParams.length > 0) {
      try {
        const parsed = JSON.parse(rawParams) as Record<string, string>;
        if (parsed['action']) {
          this.pendingAction = parsed['action'];
        }
      } catch (err) {
        hilog.debug(DOMAIN, TAG, `parse want params ignored: ${JSON.stringify(err)}`);
      }
    }
    const directAction = want.parameters['action'];
    if (typeof directAction === 'string' && directAction.length > 0) {
      this.pendingAction = directAction;
    }
  }

  private consumePendingAction(): void {
    if (this.pendingAction.length > 0) {
      const action = this.pendingAction;
      this.pendingAction = '';
      PomodoroController.getInstance().handleExternalAction(action);
    }
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onWindowStageCreate');
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, `Failed to load content: ${JSON.stringify(err)}`);
        return;
      }
      hilog.info(DOMAIN, TAG, 'Loaded pages/Index successfully');
      windowStage.getMainWindow().then((win: window.Window) => {
        this.mainWindow = win;
        PomodoroController.getInstance().attachWindow(win);
        this.configureImmersiveWindow(win);
      }).catch((winErr: Error) => {
        hilog.warn(DOMAIN, TAG, `getMainWindow failed: ${winErr.message}`);
      });
      this.consumePendingAction();
    });
  }

  private configureImmersiveWindow(win: window.Window): void {
    try {
      win.setWindowLayoutFullScreen(true).then(() => {
        this.syncSafeAreas(win);
      }).catch(() => {});

      this.syncSafeAreas(win);
      this.applySystemBarColors(win, AppStorage.get<boolean>(StoreKeys.IS_DARK) === true);

      win.on('avoidAreaChange', (_data: window.AvoidAreaOptions) => {
        this.syncSafeAreas(win);
      });

      win.on('windowSizeChange', (_size: window.Size) => {
        this.syncSafeAreas(win);
      });
    } catch (err) {
      hilog.debug(DOMAIN, TAG, `configureImmersiveWindow skipped: ${JSON.stringify(err)}`);
    }
  }

  private syncSafeAreas(win: window.Window): void {
    try {
      const uiCtx = win.getUIContext();
      const sysArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const cutoutArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_CUTOUT);
      const navArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const winProps = win.getWindowProperties();
      const winWidthPx = winProps && winProps.windowRect ? winProps.windowRect.width : 0;
      const winHeightPx = winProps && winProps.windowRect ? winProps.windowRect.height : 0;
      const isLandscapeWin = winWidthPx > winHeightPx && winWidthPx > 0;

      AppStorage.setOrCreate<number>(
        StoreKeys.TOP_SAFE_VP,
        this.resolveTopSafeVp(
          uiCtx,
          sysArea.topRect.height,
          cutoutArea.topRect.top,
          cutoutArea.topRect.height,
          isLandscapeWin
        )
      );
      const bottomVp = uiCtx.px2vp(navArea.bottomRect.height);
      AppStorage.setOrCreate<number>(StoreKeys.BOTTOM_SAFE_VP, bottomVp > 0 ? bottomVp : (isLandscapeWin ? 10 : 16));

      // Horizontal camera cutout & system bar avoidance for left-landscape and right-landscape modes
      const cutoutLeftPx = cutoutArea.leftRect.width > 0
        ? cutoutArea.leftRect.left + cutoutArea.leftRect.width
        : 0;
      const sysLeftPx = sysArea.leftRect.width > 0
        ? sysArea.leftRect.left + sysArea.leftRect.width
        : 0;
      const leftSafeVp = Math.max(0, Math.round(uiCtx.px2vp(Math.max(cutoutLeftPx, sysLeftPx))));

      const cutoutRightPx = cutoutArea.rightRect.width > 0
        ? (winWidthPx > 0 && cutoutArea.rightRect.left > 0
          ? Math.max(cutoutArea.rightRect.width, winWidthPx - cutoutArea.rightRect.left)
          : cutoutArea.rightRect.width)
        : 0;
      const sysRightPx = sysArea.rightRect.width > 0
        ? (winWidthPx > 0 && sysArea.rightRect.left > 0
          ? Math.max(sysArea.rightRect.width, winWidthPx - sysArea.rightRect.left)
          : sysArea.rightRect.width)
        : 0;
      const rightSafeVp = Math.max(0, Math.round(uiCtx.px2vp(Math.max(cutoutRightPx, sysRightPx))));

      AppStorage.setOrCreate<number>(StoreKeys.LEFT_SAFE_VP, leftSafeVp);
      AppStorage.setOrCreate<number>(StoreKeys.RIGHT_SAFE_VP, rightSafeVp);
    } catch (err) {
      // Fallback defaults stay intact
    }
  }

  private resolveTopSafeVp(
    uiCtx: UIContext,
    sysTopPx: number,
    cutoutTopPx: number,
    cutoutHeightPx: number,
    isLandscapeWin: boolean
  ): number {
    const sysTopVp = uiCtx.px2vp(sysTopPx);
    const cutoutTopVp = cutoutHeightPx > 0 ? uiCtx.px2vp(cutoutTopPx + cutoutHeightPx) : 0;
    const isDndActive = AppStorage.get<boolean>(StoreKeys.DND_ACTIVE) === true;
    let resolvedTop = Math.max(sysTopVp, cutoutTopVp);
    if (!isLandscapeWin && resolvedTop > 0) {
      this.lastPortraitTopSafeVp = resolvedTop;
    }
    // Preserve portrait status-bar height only in portrait while Focus DND hides the bar;
    // never carry a tall portrait top inset into landscape windows
    if (resolvedTop === 0) {
      if (isLandscapeWin) {
        resolvedTop = 12;
      } else {
        resolvedTop = isDndActive ? this.lastPortraitTopSafeVp : 12;
      }
    }
    return resolvedTop;
  }

  private applySystemBarColors(win: window.Window, isDark: boolean): void {
    try {
      const sysBarProps: window.SystemBarProperties = {
        statusBarColor: '#00000000',
        navigationBarColor: '#00000000',
        statusBarContentColor: isDark ? '#E6FFFFFF' : '#E611141A',
        navigationBarContentColor: isDark ? '#E6FFFFFF' : '#E611141A'
      };
      win.setWindowSystemBarProperties(sysBarProps).catch(() => {});
    } catch (err) {
      // Ignore
    }
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    const isDark = newConfig.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    AppStorage.setOrCreate<boolean>(StoreKeys.IS_DARK, isDark);
    if (this.mainWindow) {
      const useLightIcons = isDark || PomodoroController.getInstance().isImmersiveActive();
      this.applySystemBarColors(this.mainWindow, useLightIcons);
      this.syncSafeAreas(this.mainWindow);
    }
  }

  onForeground(): void {
    if (this.mainWindow) {
      this.syncSafeAreas(this.mainWindow);
    }
    PomodoroController.getInstance().onAppForeground();
  }

  onBackground(): void {
    PomodoroController.getInstance().onAppBackground();
  }

  onWindowStageDestroy(): void {
    if (this.mainWindow) {
      try {
        this.mainWindow.off('avoidAreaChange');
        this.mainWindow.off('windowSizeChange');
      } catch (err) {
        // Ignore
      }
      this.mainWindow = null;
    }
    PomodoroController.getInstance().detachWindow();
  }

  onDestroy(): void {
    this.onWindowStageDestroy();
    PomodoroController.getInstance().destroy();
  }
}
