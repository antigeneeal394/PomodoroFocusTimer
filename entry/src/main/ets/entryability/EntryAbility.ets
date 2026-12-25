import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { PomodoroController, StoreKeys } from '../viewmodel/PomodoroController';

const DOMAIN = 0x0001;
const TAG = 'EntryAbility';

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | null = null;
  private pendingAction: string = '';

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
    windowStage.getMainWindow().then((win: window.Window) => {
      this.mainWindow = win;
      PomodoroController.getInstance().attachWindow(win);
      this.configureImmersiveWindow(win);
    }).catch((err: Error) => {
      hilog.warn(DOMAIN, TAG, `getMainWindow failed: ${err.message}`);
    });

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, `Failed to load content: ${JSON.stringify(err)}`);
        return;
      }
      hilog.info(DOMAIN, TAG, 'Loaded pages/Index successfully');
      if (this.mainWindow) {
        this.updateSafeAreas(this.mainWindow);
      }
      this.consumePendingAction();
    });
  }

  private configureImmersiveWindow(win: window.Window): void {
    try {
      win.setWindowLayoutFullScreen(true).catch(() => {});
      this.updateSafeAreas(win);
      this.applySystemBarColors(win, AppStorage.get<boolean>(StoreKeys.IS_DARK) === true);

      win.on('avoidAreaChange', () => {
        this.updateSafeAreas(win);
      });
    } catch (err) {
      hilog.debug(DOMAIN, TAG, `configureImmersiveWindow skipped: ${JSON.stringify(err)}`);
    }
  }

  private updateSafeAreas(win: window.Window): void {
    try {
      const uiCtx = win.getUIContext();
      const sysArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const cutoutArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_CUTOUT);
      const navArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);

      const sysTopVp = uiCtx.px2vp(sysArea.topRect.height);
      const cutoutTopVp = cutoutArea.topRect.height > 0
        ? uiCtx.px2vp(cutoutArea.topRect.top + cutoutArea.topRect.height)
        : 0;
      const existingTop = AppStorage.get<number>(StoreKeys.TOP_SAFE_VP) ?? 38;
      const isDndActive = AppStorage.get<boolean>(StoreKeys.DND_ACTIVE) === true;
      // Preserve previous status-bar height only while Focus DND hides the bar; use compact top margin in floating/split windows
      let resolvedTop = Math.max(sysTopVp, cutoutTopVp);
      if (resolvedTop === 0) {
        resolvedTop = isDndActive ? existingTop : 12;
      }

      const bottomVp = uiCtx.px2vp(navArea.bottomRect.height);
      AppStorage.setOrCreate<number>(StoreKeys.TOP_SAFE_VP, resolvedTop);
      AppStorage.setOrCreate<number>(StoreKeys.BOTTOM_SAFE_VP, bottomVp > 0 ? bottomVp : 16);
    } catch (err) {
      // Fallback defaults stay intact
    }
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
      this.applySystemBarColors(this.mainWindow, isDark);
    }
  }

  onForeground(): void {
    PomodoroController.getInstance().onAppForeground();
  }

  onBackground(): void {
    PomodoroController.getInstance().onAppBackground();
  }

  onWindowStageDestroy(): void {
    if (this.mainWindow) {
      try {
        this.mainWindow.off('avoidAreaChange');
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
