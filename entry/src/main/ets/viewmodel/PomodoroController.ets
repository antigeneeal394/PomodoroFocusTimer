import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  AmbientSoundId,
  CategoryStat,
  cloneSettings,
  createDefaultSettings,
  DailyStat,
  FocusRecord,
  FocusTask,
  formatDateKey,
  formatSeconds,
  formatTimeHM,
  getPhaseAccentHex,
  getPhaseLabel,
  getTodayDateKey,
  PersistedTimerState,
  TaskCategory,
  TimerPhase,
  TimerSettings,
  WidgetPayload
} from '../model/PomodoroModels';
import {
  computeCategoryStats,
  computeNextPhaseAfterFocus,
  computeRemainingSeconds,
  computeStreakDays,
  computeTodaySummary,
  computeWeeklyStats,
  shouldActivateDnd
} from '../model/PomodoroAnalytics';
import { StorageService } from '../services/StorageService';
import { AmbientAudioService } from '../services/AmbientAudioService';
import { HapticService } from '../services/HapticService';
import { ReminderService } from '../services/ReminderService';
import { LiveViewService } from '../services/LiveViewService';
import { FormSyncService } from '../services/FormSyncService';
import { DoNotDisturbService, RingerStatusInfo } from '../services/DoNotDisturbService';

const DOMAIN = 0x0001;
const TAG = 'PomodoroController';

export class StoreKeys {
  static readonly PHASE = 'pomo_phase';
  static readonly RUNNING = 'pomo_running';
  static readonly REMAINING_SEC = 'pomo_remaining_sec';
  static readonly TOTAL_SEC = 'pomo_total_sec';
  static readonly CYCLES = 'pomo_cycles';
  static readonly ACTIVE_TASK_ID = 'pomo_active_task_id';
  static readonly ACTIVE_TASK_TITLE = 'pomo_active_task_title';
  static readonly SELECTED_SOUND = 'pomo_selected_sound';
  static readonly SOUND_VOLUME = 'pomo_sound_volume';
  static readonly DATA_VERSION = 'pomo_data_version';
  static readonly BANNER_MSG = 'pomo_banner_msg';
  static readonly REMINDER_STATUS = 'pomo_reminder_status';
  static readonly LIVE_VIEW_STATUS = 'pomo_live_view_status';
  static readonly WIDGET_COUNT = 'pomo_widget_count';
  static readonly IS_DARK = 'pomo_is_dark';
  static readonly TOP_SAFE_VP = 'pomo_top_safe_vp';
  static readonly BOTTOM_SAFE_VP = 'pomo_bottom_safe_vp';
  static readonly REQUESTED_TAB = 'pomo_requested_tab';
  static readonly DND_ENABLED = 'pomo_dnd_enabled';
  static readonly DND_ACTIVE = 'pomo_dnd_active';
  static readonly DND_RINGER_STATUS = 'pomo_dnd_ringer_status';
  static readonly DND_SYSTEM_QUIET = 'pomo_dnd_system_quiet';
}

export class PomodoroController {
  private static instance: PomodoroController | null = null;

  private storage: StorageService = new StorageService();
  private audio: AmbientAudioService = new AmbientAudioService();
  private haptic: HapticService = new HapticService();
  private reminder: ReminderService = new ReminderService();
  private liveView: LiveViewService = new LiveViewService();
  private formSync: FormSyncService = new FormSyncService(this.storage);
  private dnd: DoNotDisturbService = new DoNotDisturbService();

  private abilityContext: common.UIAbilityContext | null = null;
  private mainWindow: window.Window | null = null;
  private initialized: boolean = false;
  private isInImmersivePage: boolean = false;

  private settings: TimerSettings = createDefaultSettings();
  private tasks: FocusTask[] = [];
  private records: FocusRecord[] = [];

  private phase: TimerPhase = TimerPhase.FOCUS;
  private isRunning: boolean = false;
  private remainingSeconds: number = 25 * 60;
  private totalSeconds: number = 25 * 60;
  private targetEndTimeMs: number = 0;
  private completedCyclesInSet: number = 0;
  private activeTaskId: string = '';

  private tickTimerId: number = -1;
  private bannerTimerId: number = -1;
  private dataVersion: number = 0;
  private lastWidgetSyncMinuteKey: string = '';

  static getInstance(): PomodoroController {
    if (!PomodoroController.instance) {
      PomodoroController.instance = new PomodoroController();
      PomodoroController.instance.ensureAppStorageDefaults();
    }
    return PomodoroController.instance;
  }

  private ensureAppStorageDefaults(): void {
    AppStorage.setOrCreate<string>(StoreKeys.PHASE, this.phase);
    AppStorage.setOrCreate<boolean>(StoreKeys.RUNNING, this.isRunning);
    AppStorage.setOrCreate<number>(StoreKeys.REMAINING_SEC, this.remainingSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.TOTAL_SEC, this.totalSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.CYCLES, this.completedCyclesInSet);
    AppStorage.setOrCreate<string>(StoreKeys.ACTIVE_TASK_ID, this.activeTaskId);
    AppStorage.setOrCreate<string>(StoreKeys.ACTIVE_TASK_TITLE, '');
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_SOUND, this.settings.selectedSound);
    AppStorage.setOrCreate<number>(StoreKeys.SOUND_VOLUME, this.settings.soundVolume);
    AppStorage.setOrCreate<number>(StoreKeys.DATA_VERSION, 0);
    AppStorage.setOrCreate<string>(StoreKeys.BANNER_MSG, '');
    AppStorage.setOrCreate<string>(StoreKeys.REMINDER_STATUS, '待检测');
    AppStorage.setOrCreate<string>(StoreKeys.LIVE_VIEW_STATUS, '未检测');
    AppStorage.setOrCreate<number>(StoreKeys.WIDGET_COUNT, 0);
    AppStorage.setOrCreate<boolean>(StoreKeys.IS_DARK, false);
    AppStorage.setOrCreate<number>(StoreKeys.TOP_SAFE_VP, 38);
    AppStorage.setOrCreate<number>(StoreKeys.BOTTOM_SAFE_VP, 24);
    AppStorage.setOrCreate<number>(StoreKeys.REQUESTED_TAB, 0);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_ENABLED, this.settings.dndEnabled);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_ACTIVE, false);
    AppStorage.setOrCreate<string>(StoreKeys.DND_RINGER_STATUS, '未检测');
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_SYSTEM_QUIET, false);
  }

  init(context: common.UIAbilityContext): void {
    this.abilityContext = context;
    if (this.initialized) {
      return;
    }
    this.initialized = true;
    this.storage.init(context);
    this.audio.init(context);
    this.dnd.init((info: RingerStatusInfo) => {
      AppStorage.setOrCreate<string>(StoreKeys.DND_RINGER_STATUS, info.label);
      AppStorage.setOrCreate<boolean>(StoreKeys.DND_SYSTEM_QUIET, info.isSilentOrVibrate);
    });

    this.settings = this.storage.loadSettings();
    this.tasks = this.storage.loadTasks();
    this.records = this.storage.loadRecords();
    this.haptic.setEnabled(this.settings.vibrationEnabled);

    const savedState = this.storage.loadTimerState(this.settings.focusMinutes);
    this.phase = savedState.phase;
    this.remainingSeconds = savedState.remainingSeconds;
    this.totalSeconds = savedState.totalSeconds > 0 ? savedState.totalSeconds : this.getDurationForPhase(this.phase);
    this.completedCyclesInSet = savedState.completedCyclesInSet;
    this.activeTaskId = savedState.activeTaskId;
    this.targetEndTimeMs = savedState.targetEndTimeMs;
    this.isRunning = savedState.isRunning;

    // Validate active task still exists
    if (this.activeTaskId && !this.findTaskById(this.activeTaskId)) {
      this.activeTaskId = '';
    }
    if (!this.activeTaskId && this.tasks.length > 0) {
      const firstOpen = this.tasks.find((t: FocusTask) => !t.isCompleted);
      if (firstOpen) {
        this.activeTaskId = firstOpen.id;
      }
    }

    this.reconcileClock(false);
    if (this.isRunning) {
      this.startTickLoop();
    }

    this.pushReactiveState();
    this.syncWindowAndDndState();
    this.refreshSystemStatuses();
    this.syncWidgetsNow();
  }

  initFallbackForPreview(): void {
    if (this.initialized) {
      return;
    }
    this.initialized = true;
    this.settings = createDefaultSettings();
    this.tasks = this.storage.loadTasks();
    this.records = this.storage.loadRecords();
    if (this.tasks.length > 0) {
      this.activeTaskId = this.tasks[0].id;
    }
    this.totalSeconds = this.settings.focusMinutes * 60;
    this.remainingSeconds = this.totalSeconds;
    this.pushReactiveState();
  }

  attachWindow(win: window.Window): void {
    this.mainWindow = win;
    this.syncWindowAndDndState();
  }

  setImmersiveActive(active: boolean): void {
    this.isInImmersivePage = active;
    this.syncWindowAndDndState();
  }

  setDndEnabled(enabled: boolean, showToast: boolean = true): void {
    if (this.settings.dndEnabled === enabled) {
      return;
    }
    const next = cloneSettings(this.settings);
    next.dndEnabled = enabled;
    this.updateSettings(next);
    if (showToast) {
      this.showBanner(enabled
        ? (this.isRunning && this.phase === TimerPhase.FOCUS ? '专注免打扰已启动' : '已开启免打扰，开始专注时自动启用')
        : '已关闭专注免打扰');
    }
  }

  toggleDndEnabled(): void {
    this.setDndEnabled(!this.settings.dndEnabled);
  }

  async openSystemDndSettings(): Promise<boolean> {
    return await this.dnd.openSystemDndSettings(this.abilityContext);
  }

  async refreshSystemStatuses(): Promise<void> {
    if (this.abilityContext) {
      await this.reminder.ensureNotificationPermission(this.abilityContext);
    }
    await this.liveView.checkEnabled();
    const ringerInfo = this.dnd.refreshRingerStatus();
    AppStorage.setOrCreate<string>(StoreKeys.REMINDER_STATUS, this.reminder.getStatusText());
    AppStorage.setOrCreate<string>(StoreKeys.LIVE_VIEW_STATUS, this.liveView.getStatusText());
    AppStorage.setOrCreate<number>(StoreKeys.WIDGET_COUNT, this.formSync.getActiveWidgetCount());
    AppStorage.setOrCreate<string>(StoreKeys.DND_RINGER_STATUS, ringerInfo.label);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_SYSTEM_QUIET, ringerInfo.isSilentOrVibrate);
    this.bumpDataVersion();
  }

  onAppForeground(): void {
    this.reconcileClock(true);
    const ringerInfo = this.dnd.refreshRingerStatus();
    AppStorage.setOrCreate<string>(StoreKeys.DND_RINGER_STATUS, ringerInfo.label);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_SYSTEM_QUIET, ringerInfo.isSilentOrVibrate);
    this.syncWindowAndDndState();
    this.syncWidgetsNow();
  }

  onAppBackground(): void {
    this.persistTimerState();
    this.syncWidgetsNow();
  }

  handleExternalAction(action: string): void {
    if (action === 'start_focus') {
      AppStorage.setOrCreate<number>(StoreKeys.REQUESTED_TAB, 0);
      if (this.phase !== TimerPhase.FOCUS) {
        this.switchPhase(TimerPhase.FOCUS);
      }
      if (!this.isRunning) {
        this.startTimer();
      }
    } else if (action === 'open_focus') {
      AppStorage.setOrCreate<number>(StoreKeys.REQUESTED_TAB, 0);
    } else if (action === 'toggle_timer') {
      AppStorage.setOrCreate<number>(StoreKeys.REQUESTED_TAB, 0);
      this.toggleStartPause();
    } else if (action === 'open_tasks') {
      AppStorage.setOrCreate<number>(StoreKeys.REQUESTED_TAB, 1);
    }
  }

  getSettings(): TimerSettings {
    return cloneSettings(this.settings);
  }

  getTasks(): FocusTask[] {
    return this.tasks.slice();
  }

  getRecords(): FocusRecord[] {
    return this.records.slice();
  }

  getPhase(): TimerPhase {
    return this.phase;
  }

  getRemainingSeconds(): number {
    return this.remainingSeconds;
  }

  getTotalSeconds(): number {
    return this.totalSeconds;
  }

  getIsRunning(): boolean {
    return this.isRunning;
  }

  getCompletedCyclesInSet(): number {
    return this.completedCyclesInSet;
  }

  getActiveTask(): FocusTask | null {
    return this.findTaskById(this.activeTaskId);
  }

  getActiveTaskTitle(): string {
    const task = this.getActiveTask();
    return task ? task.title : '';
  }

  private findTaskById(id: string): FocusTask | null {
    if (!id) {
      return null;
    }
    for (let i = 0; i < this.tasks.length; i++) {
      if (this.tasks[i].id === id) {
        return this.tasks[i];
      }
    }
    return null;
  }

  private getDurationForPhase(phase: TimerPhase): number {
    if (phase === TimerPhase.SHORT_BREAK) {
      return this.settings.shortBreakMinutes * 60;
    }
    if (phase === TimerPhase.LONG_BREAK) {
      return this.settings.longBreakMinutes * 60;
    }
    return this.settings.focusMinutes * 60;
  }

  toggleStartPause(): void {
    if (this.isRunning) {
      this.pauseTimer();
    } else {
      this.startTimer();
    }
  }

  startTimer(): void {
    if (this.isRunning) {
      return;
    }
    if (this.remainingSeconds <= 0) {
      this.totalSeconds = this.getDurationForPhase(this.phase);
      this.remainingSeconds = this.totalSeconds;
    }
    this.isRunning = true;
    this.targetEndTimeMs = Date.now() + this.remainingSeconds * 1000;
    this.haptic.tapMedium();

    this.startTickLoop();
    this.persistTimerState();
    this.pushReactiveState();
    this.applyKeepScreenOn();

    // Ambient sound
    if (this.phase === TimerPhase.FOCUS && this.settings.selectedSound !== AmbientSoundId.NONE) {
      this.audio.playAmbient(this.settings.selectedSound, this.settings.soundVolume);
    }

    // Background agent reminder
    if (this.settings.reminderEnabled) {
      this.reminder.scheduleTimerReminder(this.remainingSeconds, this.phase, this.getActiveTaskTitle()).then(() => {
        AppStorage.setOrCreate<string>(StoreKeys.REMINDER_STATUS, this.reminder.getStatusText());
        this.bumpDataVersion();
      });
    }

    // HarmonyOS Live View
    if (this.settings.liveViewEnabled) {
      this.liveView.startOrUpdate(
        this.phase,
        this.remainingSeconds,
        this.totalSeconds,
        true,
        this.getActiveTaskTitle()
      ).then(() => {
        AppStorage.setOrCreate<string>(StoreKeys.LIVE_VIEW_STATUS, this.liveView.getStatusText());
        this.bumpDataVersion();
      });
    }

    this.syncWidgetsNow();
  }

  pauseTimer(): void {
    if (!this.isRunning) {
      return;
    }
    this.reconcileClock(false);
    this.isRunning = false;
    this.targetEndTimeMs = 0;
    this.stopTickLoop();
    this.haptic.tapLight();

    if (this.settings.pauseSoundWithTimer) {
      this.audio.pauseAmbient();
    }
    this.reminder.cancelActiveReminder().then(() => {
      AppStorage.setOrCreate<string>(StoreKeys.REMINDER_STATUS, this.reminder.getStatusText());
      this.bumpDataVersion();
    });

    if (this.settings.liveViewEnabled) {
      this.liveView.startOrUpdate(
        this.phase,
        this.remainingSeconds,
        this.totalSeconds,
        false,
        this.getActiveTaskTitle()
      );
    }

    this.persistTimerState();
    this.pushReactiveState();
    this.applyKeepScreenOn();
    this.syncWidgetsNow();
  }

  resetTimer(): void {
    this.isRunning = false;
    this.targetEndTimeMs = 0;
    this.stopTickLoop();
    this.totalSeconds = this.getDurationForPhase(this.phase);
    this.remainingSeconds = this.totalSeconds;
    this.haptic.tapLight();

    if (this.settings.pauseSoundWithTimer) {
      this.audio.pauseAmbient();
    }
    this.reminder.cancelActiveReminder();
    this.liveView.stop(false, this.phase);

    this.persistTimerState();
    this.pushReactiveState();
    this.applyKeepScreenOn();
    this.syncWidgetsNow();
  }

  skipToNextPhase(): void {
    this.isRunning = false;
    this.targetEndTimeMs = 0;
    this.stopTickLoop();
    this.haptic.tapLight();
    this.reminder.cancelActiveReminder();
    this.liveView.stop(false, this.phase);
    if (this.settings.pauseSoundWithTimer) {
      this.audio.pauseAmbient();
    }

    if (this.phase === TimerPhase.FOCUS) {
      const nextIsLong = (this.completedCyclesInSet + 1) >= this.settings.longBreakInterval;
      this.phase = nextIsLong ? TimerPhase.LONG_BREAK : TimerPhase.SHORT_BREAK;
    } else {
      this.phase = TimerPhase.FOCUS;
    }
    this.totalSeconds = this.getDurationForPhase(this.phase);
    this.remainingSeconds = this.totalSeconds;
    this.persistTimerState();
    this.pushReactiveState();
    this.applyKeepScreenOn();
    this.syncWidgetsNow();
  }

  switchPhase(nextPhase: TimerPhase): void {
    if (this.phase === nextPhase && !this.isRunning) {
      return;
    }
    this.isRunning = false;
    this.targetEndTimeMs = 0;
    this.stopTickLoop();
    this.phase = nextPhase;
    this.totalSeconds = this.getDurationForPhase(nextPhase);
    this.remainingSeconds = this.totalSeconds;
    this.haptic.tapLight();

    if (this.settings.pauseSoundWithTimer) {
      this.audio.pauseAmbient();
    }
    this.reminder.cancelActiveReminder();
    this.liveView.stop(false, this.phase);

    this.persistTimerState();
    this.pushReactiveState();
    this.applyKeepScreenOn();
    this.syncWidgetsNow();
  }

  applyQuickFocusMinutes(minutes: number): void {
    const safeMin = Math.max(1, Math.min(90, Math.round(minutes)));
    const next = cloneSettings(this.settings);
    next.focusMinutes = safeMin;
    this.settings = next;
    this.storage.saveSettings(this.settings);
    if (!this.isRunning && this.phase === TimerPhase.FOCUS) {
      this.totalSeconds = safeMin * 60;
      this.remainingSeconds = this.totalSeconds;
      this.persistTimerState();
    }
    this.haptic.tapLight();
    this.pushReactiveState();
    this.bumpDataVersion();
    this.syncWidgetsNow();
  }

  extendCurrentTimer(deltaMinutes: number): void {
    const deltaSec = deltaMinutes * 60;
    this.totalSeconds = Math.max(60, this.totalSeconds + deltaSec);
    this.remainingSeconds = Math.max(60, this.remainingSeconds + deltaSec);
    if (this.isRunning) {
      this.targetEndTimeMs = Date.now() + this.remainingSeconds * 1000;
      if (this.settings.reminderEnabled) {
        this.reminder.scheduleTimerReminder(this.remainingSeconds, this.phase, this.getActiveTaskTitle());
      }
      if (this.settings.liveViewEnabled) {
        this.liveView.startOrUpdate(
          this.phase,
          this.remainingSeconds,
          this.totalSeconds,
          true,
          this.getActiveTaskTitle()
        );
      }
    }
    this.haptic.tapLight();
    this.persistTimerState();
    this.pushReactiveState();
    this.syncWidgetsNow();
  }

  private startTickLoop(): void {
    this.stopTickLoop();
    this.tickTimerId = setInterval(() => {
      this.reconcileClock(true);
    }, 250);
  }

  private stopTickLoop(): void {
    if (this.tickTimerId !== -1) {
      clearInterval(this.tickTimerId);
      this.tickTimerId = -1;
    }
  }

  private reconcileClock(triggerCompletionFeedback: boolean): void {
    if (!this.isRunning || this.targetEndTimeMs <= 0) {
      return;
    }
    const diffMs = this.targetEndTimeMs - Date.now();
    const nextRemaining = computeRemainingSeconds(this.targetEndTimeMs, Date.now());
    if (nextRemaining !== this.remainingSeconds) {
      this.remainingSeconds = nextRemaining;
      AppStorage.setOrCreate<number>(StoreKeys.REMAINING_SEC, this.remainingSeconds);

      // Keep desktop widgets reasonably fresh every minute while running
      const minuteBucket = `${this.phase}_${Math.floor(this.remainingSeconds / 60)}`;
      if (minuteBucket !== this.lastWidgetSyncMinuteKey) {
        this.lastWidgetSyncMinuteKey = minuteBucket;
        this.syncWidgetsNow();
      }
    }

    if (diffMs <= 0) {
      this.handlePhaseComplete(triggerCompletionFeedback);
    }
  }

  private handlePhaseComplete(withFeedback: boolean): void {
    const finishedPhase = this.phase;
    const finishedMinutes = Math.max(1, Math.round(this.totalSeconds / 60));
    const finishedAtMs = this.targetEndTimeMs > 0 ? Math.min(Date.now(), this.targetEndTimeMs) : Date.now();

    this.isRunning = false;
    this.targetEndTimeMs = 0;
    this.remainingSeconds = 0;
    this.stopTickLoop();

    this.reminder.cancelActiveReminder();
    this.liveView.stop(true, finishedPhase);
    if (this.settings.pauseSoundWithTimer) {
      this.audio.pauseAmbient();
    }

    if (withFeedback) {
      if (this.settings.soundEnabled) {
        this.audio.playCompletionChime();
      }
      this.haptic.celebrateCompletion();
    }

    if (finishedPhase === TimerPhase.FOCUS) {
      // Save focus record using exact completion timestamp
      const activeTask = this.getActiveTask();
      const record: FocusRecord = {
        id: `rec_${finishedAtMs}_${Math.floor(Math.random() * 1000)}`,
        taskId: activeTask ? activeTask.id : '',
        taskTitle: activeTask ? activeTask.title : '自由专注',
        category: activeTask ? activeTask.category : TaskCategory.WORK,
        durationMinutes: finishedMinutes,
        completedAt: finishedAtMs,
        dateKey: formatDateKey(new Date(finishedAtMs))
      };
      this.records.unshift(record);
      this.storage.saveRecords(this.records);

      // Increment bound task completed pomodoros
      if (activeTask) {
        const updatedTasks: FocusTask[] = [];
        for (let i = 0; i < this.tasks.length; i++) {
          const t = this.tasks[i];
          if (t.id === activeTask.id) {
            updatedTasks.push({
              id: t.id,
              title: t.title,
              note: t.note,
              category: t.category,
              estimatedPomodoros: t.estimatedPomodoros,
              completedPomodoros: t.completedPomodoros + 1,
              isCompleted: t.isCompleted,
              createdAt: t.createdAt
            });
          } else {
            updatedTasks.push(t);
          }
        }
        this.tasks = updatedTasks;
        this.storage.saveTasks(this.tasks);
      }

      // Advance set cycle
      const transition = computeNextPhaseAfterFocus(this.completedCyclesInSet, this.settings.longBreakInterval);
      this.completedCyclesInSet = transition.nextCyclesInSet;
      this.phase = transition.nextPhase;
      if (transition.isLongBreak) {
        this.showBanner(`已完成一轮专注（+${finishedMinutes} 分钟），享受长休息吧`);
      } else {
        this.showBanner(`番茄完成（+${finishedMinutes} 分钟），稍作短休息`);
      }

      this.totalSeconds = this.getDurationForPhase(this.phase);
      this.remainingSeconds = this.totalSeconds;
      this.persistTimerState();
      this.pushReactiveState();
      this.bumpDataVersion();
      this.syncWidgetsNow();

      if (this.settings.autoStartBreak && withFeedback) {
        this.startTimer();
      }
    } else {
      // Break finished -> back to focus
      this.phase = TimerPhase.FOCUS;
      this.totalSeconds = this.getDurationForPhase(TimerPhase.FOCUS);
      this.remainingSeconds = this.totalSeconds;
      this.showBanner('休息结束，准备好开启下一段心流了吗？');
      this.persistTimerState();
      this.pushReactiveState();
      this.bumpDataVersion();
      this.syncWidgetsNow();

      if (this.settings.autoStartFocus && withFeedback) {
        this.startTimer();
      }
    }
    this.applyKeepScreenOn();
  }

  // --- Ambient Sound Control ---

  selectAmbientSound(soundId: AmbientSoundId): void {
    const next = cloneSettings(this.settings);
    next.selectedSound = soundId;
    this.settings = next;
    this.storage.saveSettings(this.settings);
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_SOUND, soundId);
    this.haptic.tapLight();

    if (soundId === AmbientSoundId.NONE) {
      this.audio.stopAmbient();
    } else {
      this.audio.playAmbient(soundId, this.settings.soundVolume);
    }
    this.bumpDataVersion();
  }

  setAmbientVolume(volume: number): void {
    const clamped = Math.max(0.05, Math.min(1, volume));
    const next = cloneSettings(this.settings);
    next.soundVolume = clamped;
    this.settings = next;
    this.storage.saveSettings(this.settings);
    AppStorage.setOrCreate<number>(StoreKeys.SOUND_VOLUME, clamped);
    this.audio.setVolume(clamped);
  }

  // --- Task Management ---

  selectActiveTask(taskId: string): void {
    this.activeTaskId = taskId;
    this.haptic.tapLight();
    this.persistTimerState();
    this.pushReactiveState();
    this.syncWidgetsNow();
  }

  startFocusForTask(taskId: string): void {
    this.activeTaskId = taskId;
    if (this.phase !== TimerPhase.FOCUS) {
      this.switchPhase(TimerPhase.FOCUS);
    } else {
      this.persistTimerState();
      this.pushReactiveState();
    }
    AppStorage.setOrCreate<number>(StoreKeys.REQUESTED_TAB, 0);
    if (!this.isRunning) {
      this.startTimer();
    } else {
      this.syncWidgetsNow();
    }
  }

  addTask(title: string, note: string, category: TaskCategory, estimatedPomodoros: number): void {
    const trimmed = title.trim();
    if (!trimmed) {
      return;
    }
    const task: FocusTask = {
      id: `task_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
      title: trimmed,
      note: note.trim(),
      category: category,
      estimatedPomodoros: Math.max(1, Math.min(16, Math.round(estimatedPomodoros))),
      completedPomodoros: 0,
      isCompleted: false,
      createdAt: Date.now()
    };
    this.tasks.unshift(task);
    if (!this.activeTaskId) {
      this.activeTaskId = task.id;
    }
    this.storage.saveTasks(this.tasks);
    this.haptic.tapLight();
    this.pushReactiveState();
    this.bumpDataVersion();
    this.syncWidgetsNow();
  }

  updateTask(taskId: string, title: string, note: string, category: TaskCategory, estimatedPomodoros: number): void {
    const trimmed = title.trim();
    if (!trimmed) {
      return;
    }
    const updated: FocusTask[] = [];
    for (let i = 0; i < this.tasks.length; i++) {
      const t = this.tasks[i];
      if (t.id === taskId) {
        updated.push({
          id: t.id,
          title: trimmed,
          note: note.trim(),
          category: category,
          estimatedPomodoros: Math.max(1, Math.min(16, Math.round(estimatedPomodoros))),
          completedPomodoros: t.completedPomodoros,
          isCompleted: t.isCompleted,
          createdAt: t.createdAt
        });
      } else {
        updated.push(t);
      }
    }
    this.tasks = updated;
    this.storage.saveTasks(this.tasks);
    this.pushReactiveState();
    this.bumpDataVersion();
    this.syncWidgetsNow();
  }

  toggleTaskCompleted(taskId: string): void {
    const updated: FocusTask[] = [];
    for (let i = 0; i < this.tasks.length; i++) {
      const t = this.tasks[i];
      if (t.id === taskId) {
        updated.push({
          id: t.id,
          title: t.title,
          note: t.note,
          category: t.category,
          estimatedPomodoros: t.estimatedPomodoros,
          completedPomodoros: t.completedPomodoros,
          isCompleted: !t.isCompleted,
          createdAt: t.createdAt
        });
      } else {
        updated.push(t);
      }
    }
    this.tasks = updated;
    this.storage.saveTasks(this.tasks);
    this.haptic.tapLight();
    this.bumpDataVersion();
  }

  deleteTask(taskId: string): void {
    this.tasks = this.tasks.filter((t: FocusTask) => t.id !== taskId);
    if (this.activeTaskId === taskId) {
      const nextOpen = this.tasks.find((t: FocusTask) => !t.isCompleted);
      this.activeTaskId = nextOpen ? nextOpen.id : '';
    }
    this.storage.saveTasks(this.tasks);
    this.haptic.tapLight();
    this.pushReactiveState();
    this.bumpDataVersion();
    this.syncWidgetsNow();
  }

  // --- Settings ---

  updateSettings(nextSettings: TimerSettings): void {
    const prevFocus = this.settings.focusMinutes;
    const prevShort = this.settings.shortBreakMinutes;
    const prevLong = this.settings.longBreakMinutes;

    this.settings = cloneSettings(nextSettings);
    this.storage.saveSettings(this.settings);
    this.haptic.setEnabled(this.settings.vibrationEnabled);

    if (!this.isRunning) {
      if (this.phase === TimerPhase.FOCUS && prevFocus !== this.settings.focusMinutes) {
        this.totalSeconds = this.settings.focusMinutes * 60;
        this.remainingSeconds = this.totalSeconds;
      } else if (this.phase === TimerPhase.SHORT_BREAK && prevShort !== this.settings.shortBreakMinutes) {
        this.totalSeconds = this.settings.shortBreakMinutes * 60;
        this.remainingSeconds = this.totalSeconds;
      } else if (this.phase === TimerPhase.LONG_BREAK && prevLong !== this.settings.longBreakMinutes) {
        this.totalSeconds = this.settings.longBreakMinutes * 60;
        this.remainingSeconds = this.totalSeconds;
      }
      this.persistTimerState();
    }

    if (!this.settings.reminderEnabled) {
      this.reminder.cancelActiveReminder();
    }
    if (!this.settings.liveViewEnabled) {
      this.liveView.stop(false, this.phase);
    }

    this.applyKeepScreenOn();
    this.pushReactiveState();
    this.bumpDataVersion();
    this.syncWidgetsNow();
  }

  resetSettingsToDefault(): void {
    const defaults = createDefaultSettings();
    this.updateSettings(defaults);
    this.audio.stopAmbient();
    this.showBanner('已恢复默认专注配置');
  }

  clearAllRecords(): void {
    this.records = [];
    this.storage.saveRecords([]);
    this.bumpDataVersion();
    this.syncWidgetsNow();
    this.showBanner('专注历史记录已清空');
  }

  // --- Analytics / Statistics ---

  getTodayPomodoros(): number {
    return computeTodaySummary(this.records, getTodayDateKey()).pomodoros;
  }

  getTodayMinutes(): number {
    return computeTodaySummary(this.records, getTodayDateKey()).minutes;
  }

  getTotalPomodoros(): number {
    return this.records.length;
  }

  getTotalMinutes(): number {
    let total = 0;
    for (let i = 0; i < this.records.length; i++) {
      total += this.records[i].durationMinutes;
    }
    return total;
  }

  getCurrentStreakDays(): number {
    return computeStreakDays(this.records, new Date());
  }

  getWeeklyStats(): DailyStat[] {
    return computeWeeklyStats(this.records, new Date());
  }

  getCategoryStats(): CategoryStat[] {
    return computeCategoryStats(this.records);
  }

  // --- Desktop Widget Sync ---

  buildWidgetPayload(): WidgetPayload {
    const elapsed = Math.max(0, this.totalSeconds - this.remainingSeconds);
    const percent = this.totalSeconds > 0
      ? Math.min(100, Math.max(0, Math.round((elapsed / this.totalSeconds) * 100)))
      : 0;
    const label = this.isRunning
      ? getPhaseLabel(this.phase)
      : (this.phase === TimerPhase.FOCUS ? '准备专注' : getPhaseLabel(this.phase));
    return {
      phase: this.phase,
      phaseLabel: label,
      timeText: formatSeconds(this.remainingSeconds),
      progressPercent: percent,
      isRunning: this.isRunning,
      activeTaskTitle: this.getActiveTaskTitle() || '自由专注',
      todayPomodoros: this.getTodayPomodoros(),
      todayMinutes: this.getTodayMinutes(),
      accentHex: getPhaseAccentHex(this.phase),
      updatedAt: formatTimeHM(Date.now())
    };
  }

  async syncWidgetsNow(): Promise<number> {
    const payload = this.buildWidgetPayload();
    const updated = await this.formSync.pushToAllWidgets(payload);
    AppStorage.setOrCreate<number>(StoreKeys.WIDGET_COUNT, this.formSync.getActiveWidgetCount());
    return updated;
  }

  // --- Helpers ---

  showBanner(message: string): void {
    AppStorage.setOrCreate<string>(StoreKeys.BANNER_MSG, message);
    if (this.bannerTimerId !== -1) {
      clearTimeout(this.bannerTimerId);
    }
    this.bannerTimerId = setTimeout(() => {
      AppStorage.setOrCreate<string>(StoreKeys.BANNER_MSG, '');
      this.bannerTimerId = -1;
    }, 3600);
  }

  dismissBanner(): void {
    if (this.bannerTimerId !== -1) {
      clearTimeout(this.bannerTimerId);
      this.bannerTimerId = -1;
    }
    AppStorage.setOrCreate<string>(StoreKeys.BANNER_MSG, '');
  }

  private applyKeepScreenOn(): void {
    this.syncWindowAndDndState();
  }

  private syncWindowAndDndState(): void {
    const dndActive = shouldActivateDnd(this.settings, this.phase, this.isRunning);
    this.haptic.setInteractiveMuted(dndActive && this.settings.dndMuteInteractiveFeedback);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_ENABLED, this.settings.dndEnabled);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_ACTIVE, dndActive);

    this.dnd.applyWindowDndState(
      dndActive,
      this.settings.dndHideStatusBar,
      this.isInImmersivePage,
      this.mainWindow
    );

    if (!this.mainWindow) {
      return;
    }
    const shouldKeep = this.isInImmersivePage || (this.isRunning && this.settings.keepScreenOn);
    try {
      this.mainWindow.setWindowKeepScreenOn(shouldKeep).catch((err: Error) => {
        hilog.debug(DOMAIN, TAG, `setWindowKeepScreenOn skipped: ${err.message}`);
      });
    } catch (err) {
      // Ignore in previewer
    }
  }

  private persistTimerState(): void {
    const state: PersistedTimerState = {
      phase: this.phase,
      isRunning: this.isRunning,
      remainingSeconds: this.remainingSeconds,
      totalSeconds: this.totalSeconds,
      targetEndTimeMs: this.targetEndTimeMs,
      completedCyclesInSet: this.completedCyclesInSet,
      activeTaskId: this.activeTaskId
    };
    this.storage.saveTimerState(state);
  }

  private pushReactiveState(): void {
    AppStorage.setOrCreate<string>(StoreKeys.PHASE, this.phase);
    AppStorage.setOrCreate<boolean>(StoreKeys.RUNNING, this.isRunning);
    AppStorage.setOrCreate<number>(StoreKeys.REMAINING_SEC, this.remainingSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.TOTAL_SEC, this.totalSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.CYCLES, this.completedCyclesInSet);
    AppStorage.setOrCreate<string>(StoreKeys.ACTIVE_TASK_ID, this.activeTaskId);
    AppStorage.setOrCreate<string>(StoreKeys.ACTIVE_TASK_TITLE, this.getActiveTaskTitle());
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_SOUND, this.settings.selectedSound);
    AppStorage.setOrCreate<number>(StoreKeys.SOUND_VOLUME, this.settings.soundVolume);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_ENABLED, this.settings.dndEnabled);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_ACTIVE, shouldActivateDnd(this.settings, this.phase, this.isRunning));
  }

  private bumpDataVersion(): void {
    this.dataVersion += 1;
    AppStorage.setOrCreate<number>(StoreKeys.DATA_VERSION, this.dataVersion);
  }

  async destroy(): Promise<void> {
    this.stopTickLoop();
    this.persistTimerState();
    this.dnd.release();
    await this.audio.releaseAll();
  }
}
