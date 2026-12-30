import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  AmbientSoundId,
  clampDialFocusMinutes,
  cloneMixTracks,
  cloneTags,
  computeSoftBgFromHex,
  CountdownGoal,
  createDefaultSettings,
  createDefaultTags,
  CURRENT_DATA_SCHEMA_VERSION,
  DailyStat,
  FocusRecord,
  FocusTag,
  formatDateKey,
  formatSeconds,
  formatSoundMixSummary,
  formatTimeHM,
  GardenRange,
  getPhaseFillHex,
  getPhaseLabel,
  getPlantSpeciesMeta,
  getPrimaryAmbientScene,
  getTodayDateKey,
  HarvestPayload,
  isFocusDndActive,
  PersistedTimerState,
  PlantSpeciesId,
  shouldTriggerLongBreak,
  SoundMixTrack,
  TagBreakdownItem,
  TimerPhase,
  TimerSettings,
  WeekComparisonSummary,
  WidgetPayload
} from '../model/PomodoroModels';
import {
  buildTimelineGroups,
  computeCurrentStreak,
  computeDailyGoalProgress,
  computeDailyStatsRange,
  computeGardenSummary,
  computeTagBreakdown,
  computeTodayGrownCount,
  computeTodayMinutes,
  computeWeekOverWeekSummary,
  DailyGoalProgress,
  evaluateSchemaMigration,
  formatCountdownBadge,
  GardenSummary,
  mergeRestoredBackupData,
  sanitizeRestoredBackupArchive,
  TimelineDayGroup
} from '../model/PomodoroAnalytics';
import { StorageService } from '../services/StorageService';
import { AmbientAudioService } from '../services/AmbientAudioService';
import { HapticService } from '../services/HapticService';
import { ReminderService } from '../services/ReminderService';
import { FormSyncService } from '../services/FormSyncService';
import { LiveViewService } from '../services/LiveViewService';
import { DoNotDisturbService, RingerStatusInfo } from '../services/DoNotDisturbService';
import { BackupOpResult, BackupService } from '../services/BackupService';

const DOMAIN = 0x0001;
const TAG = 'PomodoroController';

export class StoreKeys {
  static readonly PHASE: string = 'pf_phase';
  static readonly RUNNING: string = 'pf_running';
  static readonly IS_LONG_BREAK: string = 'pf_is_long_break';
  static readonly REMAINING_SEC: string = 'pf_remaining_sec';
  static readonly TOTAL_SEC: string = 'pf_total_sec';
  static readonly ELAPSED_SEC: string = 'pf_elapsed_sec';
  static readonly FOCUS_MINUTES: string = 'pf_focus_minutes';
  static readonly SELECTED_PLANT: string = 'pf_selected_plant';
  static readonly SELECTED_TAG_ID: string = 'pf_selected_tag_id';
  static readonly SELECTED_TAG_LABEL: string = 'pf_selected_tag_label';
  static readonly SELECTED_TAG_COLOR: string = 'pf_selected_tag_color';
  static readonly SOUND_SCENE_ID: string = 'pf_sound_scene_id';
  static readonly SOUND_SUMMARY: string = 'pf_sound_summary';
  static readonly SOUND_ACTIVE_COUNT: string = 'pf_sound_active_count';
  static readonly COUNTDOWN_BADGE: string = 'pf_countdown_badge';
  static readonly STRICT_MODE: string = 'pf_strict_mode';
  static readonly DATA_VERSION: string = 'pf_data_version';
  static readonly IS_DARK: string = 'pf_is_dark';
  static readonly TOP_SAFE_VP: string = 'pf_top_safe_vp';
  static readonly BOTTOM_SAFE_VP: string = 'pf_bottom_safe_vp';
  static readonly LEFT_SAFE_VP: string = 'pf_left_safe_vp';
  static readonly RIGHT_SAFE_VP: string = 'pf_right_safe_vp';
  static readonly DND_ENABLED: string = 'pf_dnd_enabled';
  static readonly DND_ACTIVE: string = 'pf_dnd_active';
  static readonly RINGER_STATUS: string = 'pf_ringer_status';
  static readonly SYSTEM_QUIET: string = 'pf_system_quiet';
  static readonly REQUESTED_TAB: string = 'pf_requested_tab';
  static readonly TOAST_MESSAGE: string = 'pf_toast_message';
  static readonly TOAST_TICK: string = 'pf_toast_tick';
  static readonly HARVEST_OPEN: string = 'pf_harvest_open';
  static readonly DIAL_DRAGGING: string = 'pf_dial_dragging';
  static readonly EXIT_IMMERSIVE_TICK: string = 'pf_exit_immersive_tick';
}

export class PomodoroController {
  private static instance: PomodoroController | null = null;

  private storage: StorageService = new StorageService();
  private audio: AmbientAudioService = new AmbientAudioService();
  private haptic: HapticService = new HapticService();
  private reminder: ReminderService = new ReminderService();
  private formSync: FormSyncService = new FormSyncService(this.storage);
  private liveView: LiveViewService = new LiveViewService();
  private dnd: DoNotDisturbService = new DoNotDisturbService();
  private backup: BackupService = new BackupService();

  private context: common.UIAbilityContext | null = null;
  private mainWindow: window.Window | null = null;
  private initialized: boolean = false;

  private settings: TimerSettings = createDefaultSettings();
  private tags: FocusTag[] = createDefaultTags();
  private records: FocusRecord[] = [];

  private phase: TimerPhase = TimerPhase.FOCUS;
  private isRunning: boolean = false;
  private isLongBreak: boolean = false;
  private remainingSeconds: number = 1500;
  private totalSeconds: number = 1500;
  private targetEndTimeMs: number = 0;
  private elapsedSeconds: number = 0;
  private countUpStartTimeMs: number = 0;
  private sessionStartedAtMs: number = 0;

  private timerId: number = -1;
  private mirrorTimerId: number = -1;
  private dialPersistTimerId: number = -1;
  private dataVersion: number = 0;
  private toastCounter: number = 0;
  private exitImmersiveCounter: number = 0;
  private isInImmersivePage: boolean = false;
  private immersiveLandscape: boolean = false;
  private backgroundedAtMs: number = 0;
  private lastHarvest: HarvestPayload | null = null;
  private pendingHarvestForIndex: boolean = false;

  static getInstance(): PomodoroController {
    if (!PomodoroController.instance) {
      PomodoroController.instance = new PomodoroController();
    }
    return PomodoroController.instance;
  }

  init(context: common.UIAbilityContext | null): void {
    this.context = context;
    if (this.initialized) {
      return;
    }
    this.initialized = true;

    if (context) {
      this.storage.init(context);
      this.audio.init(context);
    }

    const defaults = createDefaultSettings();
    const defaultTags = createDefaultTags();

    const settingsOutcome = this.storage.loadSettingsDetailed();
    const tagsOutcome = this.storage.loadTagsDetailed();
    this.settings = settingsOutcome.settings;
    this.tags = tagsOutcome.items.length > 0 ? tagsOutcome.items : defaultTags;
    const recordsOutcome = this.storage.loadRecordsDetailed(this.tags);
    this.records = recordsOutcome.items;

    // Self-heal from dual-write mirror if Preferences was cleared unexpectedly
    if (!this.storage.hasAnyCorePreference()) {
      const recovered = this.storage.tryReadBestBackupMirror(defaults, defaultTags);
      if (recovered && recovered.data.records.length > 0) {
        this.settings = recovered.data.settings;
        this.tags = recovered.data.tags;
        this.records = recovered.data.records;
        this.storage.saveSettings(this.settings);
        this.storage.saveTags(this.tags);
        this.storage.saveRecords(this.records);
      }
    }

    // Ensure selectedTagId points to a valid tag
    if (!this.tags.some((t: FocusTag) => t.id === this.settings.selectedTagId)) {
      this.settings.selectedTagId = this.tags[0].id;
    }

    // Schema migration tracking (v1-v5 -> v6)
    const storedSchema = this.storage.loadStoredSchemaVersion();
    const plan = evaluateSchemaMigration(storedSchema);
    if (plan.needsMigration || settingsOutcome.migratedFromLegacyKey) {
      const appVer = this.storage.getCurrentAppVersion();
      this.storage.saveSettings(this.settings);
      this.storage.saveTags(this.tags);
      this.storage.saveRecords(this.records);
      this.storage.saveVersionTracking(CURRENT_DATA_SCHEMA_VERSION, appVer.versionCode, appVer.versionName);
      this.storage.writePrimaryMirror(this.settings, this.tags, this.records, false);
    }

    this.haptic.setEnabled(this.settings.vibrationEnabled);
    this.dnd.init((info: RingerStatusInfo) => {
      AppStorage.setOrCreate<string>(StoreKeys.RINGER_STATUS, info.label);
      AppStorage.setOrCreate<boolean>(StoreKeys.SYSTEM_QUIET, info.isSilentOrVibrate);
    });
    this.reminder.checkNotificationStatus().catch(() => {});
    this.liveView.checkEnabled().catch(() => {});

    // Restore running/paused timer state
    const savedState = this.storage.loadTimerState(
      this.settings.focusMinutes,
      this.settings.selectedTagId,
      this.settings.selectedPlant
    );
    this.restoreTimerState(savedState);

    this.ensureAppStorageKeys();
    this.applyWindowPolicies();
    this.syncAllStoreState(true);
    this.syncWidgetAndLiveView();
    hilog.info(DOMAIN, TAG, `Initialized v${CURRENT_DATA_SCHEMA_VERSION}: ${this.tags.length} tags, ${this.records.length} records`);
  }

  private ensureAppStorageKeys(): void {
    AppStorage.setOrCreate<string>(StoreKeys.PHASE, this.phase);
    AppStorage.setOrCreate<boolean>(StoreKeys.RUNNING, this.isRunning);
    AppStorage.setOrCreate<boolean>(StoreKeys.IS_LONG_BREAK, this.isLongBreak);
    AppStorage.setOrCreate<number>(StoreKeys.REMAINING_SEC, this.remainingSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.TOTAL_SEC, this.totalSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.ELAPSED_SEC, this.elapsedSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.FOCUS_MINUTES, this.settings.focusMinutes);
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_PLANT, this.settings.selectedPlant);
    const activeTag = this.getActiveTag();
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_TAG_ID, activeTag.id);
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_TAG_LABEL, activeTag.label);
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_TAG_COLOR, activeTag.color);
    const scene = getPrimaryAmbientScene(this.settings.soundMixTracks);
    AppStorage.setOrCreate<string>(StoreKeys.SOUND_SCENE_ID, scene.id);
    AppStorage.setOrCreate<string>(StoreKeys.SOUND_SUMMARY, formatSoundMixSummary(this.settings.soundMixTracks));
    AppStorage.setOrCreate<number>(StoreKeys.SOUND_ACTIVE_COUNT, this.settings.soundMixTracks.length);
    AppStorage.setOrCreate<string>(StoreKeys.COUNTDOWN_BADGE, this.computeCountdownBadgeText());
    AppStorage.setOrCreate<boolean>(StoreKeys.STRICT_MODE, this.settings.strictModeEnabled);
    AppStorage.setOrCreate<number>(StoreKeys.DATA_VERSION, this.dataVersion);
    AppStorage.setOrCreate<boolean>(StoreKeys.IS_DARK, false);
    AppStorage.setOrCreate<number>(StoreKeys.TOP_SAFE_VP, 38);
    AppStorage.setOrCreate<number>(StoreKeys.BOTTOM_SAFE_VP, 24);
    AppStorage.setOrCreate<number>(StoreKeys.LEFT_SAFE_VP, 0);
    AppStorage.setOrCreate<number>(StoreKeys.RIGHT_SAFE_VP, 0);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_ENABLED, this.settings.dndEnabled);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_ACTIVE, isFocusDndActive(this.settings, this.phase, this.isRunning));
    const ringer = this.dnd.refreshRingerStatus();
    AppStorage.setOrCreate<string>(StoreKeys.RINGER_STATUS, ringer.label);
    AppStorage.setOrCreate<boolean>(StoreKeys.SYSTEM_QUIET, ringer.isSilentOrVibrate);
    AppStorage.setOrCreate<number>(StoreKeys.REQUESTED_TAB, -1);
    AppStorage.setOrCreate<string>(StoreKeys.TOAST_MESSAGE, '');
    AppStorage.setOrCreate<number>(StoreKeys.TOAST_TICK, 0);
    AppStorage.setOrCreate<boolean>(StoreKeys.HARVEST_OPEN, false);
    AppStorage.setOrCreate<boolean>(StoreKeys.DIAL_DRAGGING, false);
    AppStorage.setOrCreate<number>(StoreKeys.EXIT_IMMERSIVE_TICK, 0);
  }

  private restoreTimerState(saved: PersistedTimerState): void {
    this.stopTicker();
    this.isRunning = false;
    this.targetEndTimeMs = 0;
    this.countUpStartTimeMs = 0;
    this.phase = saved.phase;
    this.isLongBreak = saved.isLongBreak;
    this.totalSeconds = saved.totalSeconds > 0 ? saved.totalSeconds : this.settings.focusMinutes * 60;
    this.remainingSeconds = Math.max(0, Math.min(this.totalSeconds, saved.remainingSeconds));
    this.elapsedSeconds = Math.max(0, saved.elapsedSeconds);
    this.sessionStartedAtMs = saved.sessionStartedAtMs;

    if (saved.isRunning) {
      const now = Date.now();
      if (this.phase === TimerPhase.COUNT_UP && saved.countUpStartTimeMs > 0) {
        this.countUpStartTimeMs = saved.countUpStartTimeMs;
        this.elapsedSeconds = Math.max(0, Math.floor((now - this.countUpStartTimeMs) / 1000));
        this.isRunning = true;
        this.startTicker();
      } else if (saved.targetEndTimeMs > 0) {
        const left = Math.ceil((saved.targetEndTimeMs - now) / 1000);
        if (left <= 0) {
          this.isRunning = false;
          this.remainingSeconds = 0;
          this.handlePhaseComplete(true);
        } else {
          this.targetEndTimeMs = saved.targetEndTimeMs;
          this.remainingSeconds = Math.min(this.totalSeconds, left);
          this.isRunning = true;
          this.startTicker();
        }
      }
    }
  }

  attachWindow(win: window.Window): void {
    this.mainWindow = win;
    this.dnd.resetWindowState();
    this.applyWindowPolicies();
  }

  detachWindow(): void {
    this.mainWindow = null;
    this.dnd.resetWindowState();
  }

  setImmersiveActive(active: boolean, preferLandscape: boolean = false): void {
    this.isInImmersivePage = active;
    this.immersiveLandscape = preferLandscape;
    this.applyWindowPolicies();
  }

  isImmersiveActive(): boolean {
    return this.isInImmersivePage;
  }

  handleExternalAction(action: string): void {
    if (action === 'open_focus') {
      AppStorage.setOrCreate<number>(StoreKeys.REQUESTED_TAB, 0);
    } else if (action === 'start_focus') {
      AppStorage.setOrCreate<number>(StoreKeys.REQUESTED_TAB, 0);
      if (!this.isRunning) {
        if (this.phase !== TimerPhase.FOCUS) {
          this.switchPhase(TimerPhase.FOCUS);
        }
        this.toggleStartPause();
      }
    }
  }

  onAppForeground(): void {
    const bgAt = this.backgroundedAtMs;
    this.backgroundedAtMs = 0;
    if (this.isRunning) {
      this.reconcileRunningClock();
      if (this.phase === TimerPhase.COUNT_UP) {
        AppStorage.setOrCreate<number>(StoreKeys.ELAPSED_SEC, this.elapsedSeconds);
      } else {
        AppStorage.setOrCreate<number>(StoreKeys.REMAINING_SEC, this.remainingSeconds);
        if (this.remainingSeconds <= 0) {
          this.refreshRingerStatus();
          this.handlePhaseComplete(false);
          return;
        }
      }
      if (this.settings.strictModeEnabled && this.phase === TimerPhase.FOCUS && bgAt > 0) {
        const awaySec = Math.floor((Date.now() - bgAt) / 1000);
        if (awaySec >= 25) {
          this.showToast(`刚才离开专注 ${awaySec} 秒，深呼吸回到当下吧`);
        }
      }
    }
    this.refreshRingerStatus();
    this.applyWindowPolicies();
  }

  onAppBackground(): void {
    this.backgroundedAtMs = Date.now();
    this.persistTimerState();
    this.syncWidgetAndLiveView();
  }

  // --- Read Accessors ---

  getSettings(): TimerSettings {
    return this.settings;
  }

  getTags(): FocusTag[] {
    return cloneTags(this.tags);
  }

  getActiveTag(): FocusTag {
    for (let i = 0; i < this.tags.length; i++) {
      if (this.tags[i].id === this.settings.selectedTagId) {
        return this.tags[i];
      }
    }
    return this.tags.length > 0 ? this.tags[0] : createDefaultTags()[0];
  }

  getRecords(): FocusRecord[] {
    return this.records.slice();
  }

  getLastHarvest(): HarvestPayload | null {
    return this.lastHarvest;
  }

  getTodayMinutes(): number {
    return computeTodayMinutes(this.records, getTodayDateKey());
  }

  getTodayGrownCount(): number {
    return computeTodayGrownCount(this.records, getTodayDateKey());
  }

  getCurrentStreak(): number {
    return computeCurrentStreak(this.records);
  }

  getDailyGoalProgress(): DailyGoalProgress {
    return computeDailyGoalProgress(this.records, this.settings.dailyGoalMinutes, getTodayDateKey());
  }

  getGardenSummary(range: GardenRange): GardenSummary {
    return computeGardenSummary(this.records, range);
  }

  getTimelineGroups(maxGroups: number = 7): TimelineDayGroup[] {
    return buildTimelineGroups(this.records, maxGroups);
  }

  getWeeklyStats(): DailyStat[] {
    return computeDailyStatsRange(this.records, 7);
  }

  getWeekComparison(): WeekComparisonSummary {
    return computeWeekOverWeekSummary(this.records);
  }

  getTagBreakdown(): TagBreakdownItem[] {
    return computeTagBreakdown(this.records, this.tags);
  }

  getTrackVolume(soundId: AmbientSoundId): number {
    for (let i = 0; i < this.settings.soundMixTracks.length; i++) {
      if (this.settings.soundMixTracks[i].soundId === soundId) {
        return this.settings.soundMixTracks[i].volume;
      }
    }
    return 0;
  }

  getLiveViewStatus(): string {
    return this.liveView.getStatusText();
  }

  getReminderStatus(): string {
    return this.reminder.getStatusText();
  }

  getWidgetCount(): number {
    return this.formSync.getActiveWidgetCount();
  }

  getCloudBackupAt(): string {
    return this.storage.loadCloudBackupAt();
  }

  getAppVersionLabel(): string {
    const ver = this.storage.getCurrentAppVersion();
    return `v${ver.versionName}`;
  }

  // --- Interactive Dial & Mode Controls ---

  setDialFocusMinutes(minutes: number): void {
    const clamped = clampDialFocusMinutes(minutes);
    if (clamped === this.settings.focusMinutes && this.phase === TimerPhase.FOCUS && !this.isRunning && this.remainingSeconds === clamped * 60) {
      return;
    }
    if (this.isRunning || this.phase !== TimerPhase.FOCUS) {
      return;
    }
    const changed = clamped !== this.settings.focusMinutes;
    this.settings.focusMinutes = clamped;
    this.totalSeconds = clamped * 60;
    this.remainingSeconds = this.totalSeconds;
    if (changed) {
      this.haptic.tapLight();
    }
    AppStorage.setOrCreate<number>(StoreKeys.FOCUS_MINUTES, clamped);
    AppStorage.setOrCreate<number>(StoreKeys.TOTAL_SEC, this.totalSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.REMAINING_SEC, this.remainingSeconds);

    // Debounce disk write while dragging circular dial so frame rate stays locked at 120fps
    if (this.dialPersistTimerId !== -1) {
      clearTimeout(this.dialPersistTimerId);
    }
    this.dialPersistTimerId = setTimeout(() => {
      this.dialPersistTimerId = -1;
      this.storage.saveSettings(this.settings);
      this.persistTimerState();
      this.scheduleMirrorWrite();
      this.syncWidgetAndLiveView();
    }, 220);
  }

  switchPhase(nextPhase: TimerPhase): void {
    if (this.isRunning) {
      this.showToast('请先暂停或结束当前计时');
      return;
    }
    if (this.phase === nextPhase) {
      return;
    }
    this.haptic.tapLight();
    this.phase = nextPhase;
    this.isLongBreak = false;
    this.sessionStartedAtMs = 0;
    if (nextPhase === TimerPhase.FOCUS) {
      this.totalSeconds = this.settings.focusMinutes * 60;
      this.remainingSeconds = this.totalSeconds;
    } else if (nextPhase === TimerPhase.BREAK) {
      this.totalSeconds = this.settings.breakMinutes * 60;
      this.remainingSeconds = this.totalSeconds;
    } else {
      this.elapsedSeconds = 0;
      this.totalSeconds = 3600;
      this.remainingSeconds = 0;
    }
    this.persistTimerState();
    this.syncAllStoreState(false);
    this.syncWidgetAndLiveView();
  }

  toggleStartPause(): void {
    if (this.isRunning) {
      this.pauseTimer();
    } else {
      this.startTimer();
    }
  }

  private startTimer(): void {
    this.haptic.tapMedium();
    const now = Date.now();
    if (this.sessionStartedAtMs === 0) {
      this.sessionStartedAtMs = now;
    }

    if (this.phase === TimerPhase.COUNT_UP) {
      this.countUpStartTimeMs = now - this.elapsedSeconds * 1000;
    } else {
      if (this.remainingSeconds <= 0) {
        this.remainingSeconds = this.totalSeconds;
      }
      this.targetEndTimeMs = now + this.remainingSeconds * 1000;
    }

    this.isRunning = true;
    this.startTicker();
    this.persistTimerState();
    this.syncAllStoreState(false);
    this.applyWindowPolicies();
    this.syncAmbientPlayback();

    if (this.settings.reminderEnabled && this.phase !== TimerPhase.COUNT_UP) {
      this.reminder.ensureNotificationPermission(this.context, false).then((granted: boolean) => {
        if (granted && this.isRunning && this.phase !== TimerPhase.COUNT_UP) {
          this.reminder.scheduleTimerReminder(this.remainingSeconds, this.phase, this.getActiveTag().label).catch(() => {});
        }
      }).catch(() => {});
    }
    this.syncWidgetAndLiveView();
  }

  private pauseTimer(): void {
    this.haptic.tapLight();
    this.reconcileRunningClock();
    this.isRunning = false;
    this.stopTicker();
    this.targetEndTimeMs = 0;
    this.countUpStartTimeMs = 0;
    this.reminder.cancelActiveReminder().catch(() => {});
    this.persistTimerState();
    this.syncAllStoreState(false);
    this.applyWindowPolicies();
    this.syncAmbientPlayback();
    this.syncWidgetAndLiveView();
  }

  addExtraFiveMinutes(): void {
    if (this.phase !== TimerPhase.FOCUS) {
      return;
    }
    this.haptic.tapLight();
    this.remainingSeconds += 300;
    this.totalSeconds += 300;
    if (this.isRunning && this.targetEndTimeMs > 0) {
      this.targetEndTimeMs += 300000;
      if (this.settings.reminderEnabled) {
        this.reminder.scheduleTimerReminder(this.remainingSeconds, this.phase, this.getActiveTag().label).catch(() => {});
      }
    }
    this.persistTimerState();
    this.syncAllStoreState(false);
    this.syncWidgetAndLiveView();
    this.showToast('已延长 5 分钟专注时光');
  }

  canFinishEarly(): boolean {
    if (this.phase === TimerPhase.FOCUS) {
      const focusedSec = Math.max(0, this.totalSeconds - this.remainingSeconds);
      return focusedSec >= 60;
    }
    if (this.phase === TimerPhase.COUNT_UP) {
      return this.elapsedSeconds >= 60;
    }
    return false;
  }

  finishEarlyAndSave(): boolean {
    if (!this.canFinishEarly()) {
      this.showToast('专注满 1 分钟后才可提前收成');
      return false;
    }
    this.reconcileRunningClock();
    const focusedSec = this.phase === TimerPhase.COUNT_UP
      ? this.elapsedSeconds
      : Math.max(0, this.totalSeconds - this.remainingSeconds);
    const actualMinutes = Math.max(1, Math.round(focusedSec / 60));

    this.isRunning = false;
    this.stopTicker();
    this.targetEndTimeMs = 0;
    this.countUpStartTimeMs = 0;
    this.reminder.cancelActiveReminder().catch(() => {});

    this.recordFocusAndPrepareHarvest(actualMinutes, false);
    this.resetToIdleFocus();
    this.applyWindowPolicies();
    this.syncAmbientPlayback();
    this.syncAllStoreState(true);
    this.syncWidgetAndLiveView();
    return true;
  }

  abandonCurrentSession(): void {
    this.reconcileRunningClock();
    const focusedSec = this.phase === TimerPhase.FOCUS
      ? Math.max(0, this.totalSeconds - this.remainingSeconds)
      : (this.phase === TimerPhase.COUNT_UP ? this.elapsedSeconds : 0);
    const shouldWither = this.phase === TimerPhase.FOCUS && this.settings.strictModeEnabled && focusedSec >= 60;

    this.isRunning = false;
    this.stopTicker();
    this.targetEndTimeMs = 0;
    this.countUpStartTimeMs = 0;
    this.reminder.cancelActiveReminder().catch(() => {});
    this.liveView.stop(false, this.phase).catch(() => {});

    if (shouldWither) {
      const minutes = Math.max(1, Math.round(focusedSec / 60));
      this.appendRecord(minutes, true);
      this.showToast('深度专注中途放弃，这株植物已枯萎');
    } else if (this.phase === TimerPhase.BREAK) {
      this.showToast('已跳过休息，回到专注');
    } else {
      this.showToast('已重置当前计时');
    }

    this.resetToIdleFocus();
    this.applyWindowPolicies();
    this.syncAmbientPlayback();
    this.syncAllStoreState(true);
    this.syncWidgetAndLiveView();
  }

  private resetToIdleFocus(): void {
    this.phase = TimerPhase.FOCUS;
    this.isLongBreak = false;
    this.totalSeconds = this.settings.focusMinutes * 60;
    this.remainingSeconds = this.totalSeconds;
    this.elapsedSeconds = 0;
    this.sessionStartedAtMs = 0;
    this.persistTimerState();
  }

  private startTicker(): void {
    this.stopTicker();
    this.timerId = setInterval(() => {
      this.tick();
    }, 1000);
  }

  private stopTicker(): void {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  private reconcileRunningClock(): void {
    if (!this.isRunning) {
      return;
    }
    const now = Date.now();
    if (this.phase === TimerPhase.COUNT_UP && this.countUpStartTimeMs > 0) {
      this.elapsedSeconds = Math.max(0, Math.floor((now - this.countUpStartTimeMs) / 1000));
    } else if (this.targetEndTimeMs > 0) {
      this.remainingSeconds = Math.max(0, Math.ceil((this.targetEndTimeMs - now) / 1000));
    }
  }

  private tick(): void {
    if (!this.isRunning) {
      this.stopTicker();
      return;
    }
    const now = Date.now();
    if (this.phase === TimerPhase.COUNT_UP) {
      this.elapsedSeconds = Math.max(0, Math.floor((now - this.countUpStartTimeMs) / 1000));
      AppStorage.setOrCreate<number>(StoreKeys.ELAPSED_SEC, this.elapsedSeconds);
      if (this.elapsedSeconds > 0 && this.elapsedSeconds % 60 === 0) {
        this.syncWidgetAndLiveView();
      }
      return;
    }

    const left = Math.max(0, Math.ceil((this.targetEndTimeMs - now) / 1000));
    this.remainingSeconds = left;
    AppStorage.setOrCreate<number>(StoreKeys.REMAINING_SEC, this.remainingSeconds);

    if (left <= 0) {
      this.handlePhaseComplete(false);
    } else if (left % 60 === 0) {
      this.syncWidgetAndLiveView();
    }
  }

  private handlePhaseComplete(fromColdRestore: boolean): void {
    const finishedPhase = this.phase;
    this.isRunning = false;
    this.stopTicker();
    this.targetEndTimeMs = 0;
    this.countUpStartTimeMs = 0;
    this.reminder.cancelActiveReminder().catch(() => {});

    if (!fromColdRestore) {
      this.haptic.celebrateCompletion();
      if (this.settings.soundEnabled) {
        this.audio.playCompletionChime().catch(() => {});
      }
    }

    this.liveView.stop(true, finishedPhase).catch(() => {});

    if (finishedPhase === TimerPhase.FOCUS) {
      const durationMin = Math.max(1, Math.round(this.totalSeconds / 60));
      this.recordFocusAndPrepareHarvest(durationMin, fromColdRestore);

      const nextBreakLong = shouldTriggerLongBreak(this.getTodayGrownCount(), this.settings.longBreakEnabled, 4);
      this.phase = TimerPhase.BREAK;
      this.isLongBreak = nextBreakLong;
      this.totalSeconds = (nextBreakLong ? this.settings.longBreakMinutes : this.settings.breakMinutes) * 60;
      this.remainingSeconds = this.totalSeconds;
      this.sessionStartedAtMs = 0;

      if (this.settings.autoStartBreak && !fromColdRestore) {
        this.startTimer();
        return;
      }
    } else {
      // Finished break -> back to fresh focus
      this.resetToIdleFocus();
      if (!fromColdRestore) {
        this.showToast('休息完毕，准备开启下一段专注');
      }
    }

    this.persistTimerState();
    this.applyWindowPolicies();
    this.syncAmbientPlayback();
    this.syncAllStoreState(true);
    this.syncWidgetAndLiveView();
  }

  private appendRecord(durationMinutes: number, withered: boolean): FocusRecord {
    const now = Date.now();
    const started = this.sessionStartedAtMs > 0 && this.sessionStartedAtMs <= now
      ? this.sessionStartedAtMs
      : Math.max(0, now - durationMinutes * 60000);
    const activeTag = this.getActiveTag();
    const record: FocusRecord = {
      id: `rec_${now}_${this.records.length}`,
      tagId: activeTag.id,
      tagLabel: activeTag.label,
      tagColor: activeTag.color,
      plantId: this.settings.selectedPlant,
      durationMinutes: Math.max(1, Math.min(240, Math.round(durationMinutes))),
      startedAt: started,
      completedAt: now,
      dateKey: formatDateKey(new Date(now)),
      note: '',
      withered: withered,
      mode: this.phase === TimerPhase.COUNT_UP ? TimerPhase.COUNT_UP : TimerPhase.FOCUS
    };
    this.records = [record].concat(this.records).slice(0, 1500);
    this.storage.saveRecords(this.records);
    this.scheduleMirrorWrite();
    this.bumpDataVersion();
    return record;
  }

  private recordFocusAndPrepareHarvest(durationMinutes: number, silent: boolean): void {
    const rec = this.appendRecord(durationMinutes, false);
    const todayGrown = this.getTodayGrownCount();
    const isNextLong = shouldTriggerLongBreak(todayGrown, this.settings.longBreakEnabled, 4);
    this.lastHarvest = {
      recordId: rec.id,
      plantId: rec.plantId,
      durationMinutes: rec.durationMinutes,
      tagLabel: rec.tagLabel,
      tagColor: rec.tagColor,
      withered: false,
      todayGrownCount: todayGrown,
      todayMinutes: this.getTodayMinutes(),
      nextBreakMinutes: isNextLong ? this.settings.longBreakMinutes : this.settings.breakMinutes,
      isNextLongBreak: isNextLong
    };
    if (!silent) {
      if (this.isInImmersivePage) {
        // Defer HarvestSheet until Index becomes the active top page (Huawei bindSheet host visibility rule)
        this.pendingHarvestForIndex = true;
        this.exitImmersiveCounter += 1;
        AppStorage.setOrCreate<number>(StoreKeys.EXIT_IMMERSIVE_TICK, this.exitImmersiveCounter);
      } else {
        this.pendingHarvestForIndex = false;
        AppStorage.setOrCreate<boolean>(StoreKeys.HARVEST_OPEN, true);
      }
    }
  }

  consumePendingHarvestOnIndexShow(): void {
    if (this.pendingHarvestForIndex && !this.isInImmersivePage) {
      this.pendingHarvestForIndex = false;
      AppStorage.setOrCreate<boolean>(StoreKeys.HARVEST_OPEN, true);
    }
  }

  onHarvestSheetDisappeared(): void {
    this.pendingHarvestForIndex = false;
    if (AppStorage.get<boolean>(StoreKeys.HARVEST_OPEN) === true) {
      AppStorage.setOrCreate<boolean>(StoreKeys.HARVEST_OPEN, false);
    }
  }

  saveHarvestNoteIfPresent(noteText: string): void {
    const harvest = this.lastHarvest;
    const trimmed = noteText.trim().substring(0, 120);
    if (harvest && trimmed.length > 0) {
      this.updateRecordNote(harvest.recordId, trimmed);
    }
  }

  dismissHarvest(noteText: string, startBreakNow: boolean): void {
    const harvest = this.lastHarvest;
    const trimmed = noteText.trim().substring(0, 120);
    if (harvest && trimmed.length > 0) {
      this.updateRecordNote(harvest.recordId, trimmed);
    }
    this.pendingHarvestForIndex = false;
    AppStorage.setOrCreate<boolean>(StoreKeys.HARVEST_OPEN, false);
    if (startBreakNow && !this.isRunning) {
      if (this.phase !== TimerPhase.BREAK) {
        const isLong = harvest ? harvest.isNextLongBreak : false;
        this.phase = TimerPhase.BREAK;
        this.isLongBreak = isLong;
        this.totalSeconds = (isLong ? this.settings.longBreakMinutes : this.settings.breakMinutes) * 60;
        this.remainingSeconds = this.totalSeconds;
      }
      this.startTimer();
    } else if (!startBreakNow && this.phase === TimerPhase.BREAK) {
      // User chose to skip break (even if autoStartBreak already started it) -> cleanly return to Focus ready state
      if (this.isRunning) {
        this.isRunning = false;
        this.stopTicker();
        this.targetEndTimeMs = 0;
        this.countUpStartTimeMs = 0;
        this.reminder.cancelActiveReminder().catch(() => {});
        this.liveView.stop(false, TimerPhase.BREAK).catch(() => {});
      }
      this.resetToIdleFocus();
      this.applyWindowPolicies();
      this.syncAmbientPlayback();
      this.syncAllStoreState(false);
      this.syncWidgetAndLiveView();
    }
  }

  // --- Plant, Tag, Soundscape, Countdown ---

  selectPlant(plantId: PlantSpeciesId): void {
    if (this.settings.selectedPlant === plantId) {
      return;
    }
    this.haptic.tapLight();
    this.settings.selectedPlant = plantId;
    this.storage.saveSettings(this.settings);
    this.scheduleMirrorWrite();
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_PLANT, plantId);
    this.bumpDataVersion();
    this.showToast(`已切换幼苗：${getPlantSpeciesMeta(plantId).name}`);
  }

  selectTag(tagId: string): void {
    const matched = this.tags.find((t: FocusTag) => t.id === tagId);
    if (!matched) {
      return;
    }
    this.haptic.tapLight();
    this.settings.selectedTagId = matched.id;
    this.storage.saveSettings(this.settings);
    this.scheduleMirrorWrite();
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_TAG_ID, matched.id);
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_TAG_LABEL, matched.label);
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_TAG_COLOR, matched.color);
    this.syncWidgetAndLiveView();
    this.bumpDataVersion();
  }

  addTag(label: string, colorHex: string): FocusTag | null {
    const clean = label.trim().substring(0, 10);
    if (!clean) {
      return null;
    }
    if (this.tags.some((t: FocusTag) => t.label === clean)) {
      return null;
    }
    const created: FocusTag = {
      id: `tag_${Date.now()}_${this.tags.length}`,
      label: clean,
      color: colorHex,
      softBg: computeSoftBgFromHex(colorHex)
    };
    this.tags = this.tags.concat([created]);
    this.settings.selectedTagId = created.id;
    this.storage.saveTags(this.tags);
    this.storage.saveSettings(this.settings);
    this.scheduleMirrorWrite();
    this.syncAllStoreState(true);
    return created;
  }

  deleteTag(tagId: string): boolean {
    if (this.tags.length <= 1) {
      return false;
    }
    const next = this.tags.filter((t: FocusTag) => t.id !== tagId);
    if (next.length === this.tags.length) {
      return false;
    }
    this.tags = next;
    if (this.settings.selectedTagId === tagId) {
      this.settings.selectedTagId = this.tags[0].id;
      this.storage.saveSettings(this.settings);
    }
    this.storage.saveTags(this.tags);
    this.scheduleMirrorWrite();
    this.syncAllStoreState(true);
    return true;
  }

  selectSoundScene(soundId: AmbientSoundId): void {
    this.haptic.tapLight();
    if (soundId === AmbientSoundId.NONE) {
      this.settings.soundMixTracks = [];
    } else {
      this.settings.soundMixTracks = [{ soundId: soundId, volume: 0.72 }];
    }
    this.storage.saveSettings(this.settings);
    this.scheduleMirrorWrite();
    this.syncSoundStoreKeys();
    this.syncAmbientPlayback(true);
    this.bumpDataVersion();
  }

  toggleSoundTrack(soundId: AmbientSoundId): void {
    if (soundId === AmbientSoundId.NONE) {
      this.muteAllAmbient();
      return;
    }
    this.haptic.tapLight();
    const cur = cloneMixTracks(this.settings.soundMixTracks);
    const idx = cur.findIndex((t: SoundMixTrack) => t.soundId === soundId);
    if (idx >= 0) {
      cur.splice(idx, 1);
    } else {
      cur.push({ soundId: soundId, volume: 0.65 });
    }
    this.settings.soundMixTracks = cur;
    this.storage.saveSettings(this.settings);
    this.scheduleMirrorWrite();
    this.syncSoundStoreKeys();
    this.syncAmbientPlayback(true);
    this.bumpDataVersion();
  }

  setSoundTrackVolume(soundId: AmbientSoundId, volume: number): void {
    const clamped = Math.max(0, Math.min(1, volume));
    const cur = cloneMixTracks(this.settings.soundMixTracks);
    const idx = cur.findIndex((t: SoundMixTrack) => t.soundId === soundId);
    if (clamped <= 0.02) {
      if (idx >= 0) {
        cur.splice(idx, 1);
      }
    } else if (idx >= 0) {
      cur[idx].volume = clamped;
    } else {
      cur.push({ soundId: soundId, volume: clamped });
    }
    this.settings.soundMixTracks = cur;
    this.storage.saveSettings(this.settings);
    this.syncSoundStoreKeys();
    this.syncAmbientPlayback(true);
    this.bumpDataVersion();
  }

  muteAllAmbient(): void {
    this.haptic.tapLight();
    this.settings.soundMixTracks = [];
    this.storage.saveSettings(this.settings);
    this.scheduleMirrorWrite();
    this.syncSoundStoreKeys();
    this.audio.stopAmbient().catch(() => {});
    this.bumpDataVersion();
  }

  updateCountdownGoal(enabled: boolean, title: string, targetDateKey: string): void {
    const cleanTitle = title.trim().substring(0, 16);
    const cleanDate = targetDateKey.trim();
    const nextGoal: CountdownGoal = {
      enabled: enabled && cleanTitle.length > 0 && /^\d{4}-\d{2}-\d{2}$/.test(cleanDate),
      title: cleanTitle,
      targetDateKey: cleanDate
    };
    this.settings.countdownGoal = nextGoal;
    this.storage.saveSettings(this.settings);
    this.scheduleMirrorWrite();
    AppStorage.setOrCreate<string>(StoreKeys.COUNTDOWN_BADGE, this.computeCountdownBadgeText());
    this.bumpDataVersion();
    this.showToast(nextGoal.enabled ? `已设定目标倒数日：${cleanTitle}` : '已关闭目标倒数日');
  }

  // --- Record Editing & Settings ---

  private updateRecordNote(recordId: string, note: string): void {
    const next: FocusRecord[] = [];
    for (let i = 0; i < this.records.length; i++) {
      const r = this.records[i];
      if (r.id === recordId) {
        next.push({
          id: r.id,
          tagId: r.tagId,
          tagLabel: r.tagLabel,
          tagColor: r.tagColor,
          plantId: r.plantId,
          durationMinutes: r.durationMinutes,
          startedAt: r.startedAt,
          completedAt: r.completedAt,
          dateKey: r.dateKey,
          note: note,
          withered: r.withered,
          mode: r.mode
        });
      } else {
        next.push(r);
      }
    }
    this.records = next;
    this.storage.saveRecords(this.records);
    this.scheduleMirrorWrite();
    this.bumpDataVersion();
  }

  updateFocusRecord(recordId: string, durationMinutes: number, tagId: string, note: string): boolean {
    const matchedTag = this.tags.find((t: FocusTag) => t.id === tagId);
    const fallbackTag = this.getActiveTag();
    const safeMins = Math.max(1, Math.min(240, Math.round(durationMinutes)));
    const safeNote = note.trim().substring(0, 120);
    let found = false;
    const next: FocusRecord[] = [];
    for (let i = 0; i < this.records.length; i++) {
      const r = this.records[i];
      if (r.id === recordId) {
        found = true;
        const keepDeletedTag = !matchedTag && tagId === r.tagId && r.tagLabel.length > 0;
        const nextTagId = matchedTag ? matchedTag.id : (keepDeletedTag ? r.tagId : fallbackTag.id);
        const nextTagLabel = matchedTag ? matchedTag.label : (keepDeletedTag ? r.tagLabel : fallbackTag.label);
        const nextTagColor = matchedTag ? matchedTag.color : (keepDeletedTag ? r.tagColor : fallbackTag.color);
        next.push({
          id: r.id,
          tagId: nextTagId,
          tagLabel: nextTagLabel,
          tagColor: nextTagColor,
          plantId: r.plantId,
          durationMinutes: safeMins,
          startedAt: Math.max(0, r.completedAt - safeMins * 60000),
          completedAt: r.completedAt,
          dateKey: r.dateKey,
          note: safeNote,
          withered: r.withered,
          mode: r.mode
        });
      } else {
        next.push(r);
      }
    }
    if (!found) {
      return false;
    }
    this.records = next;
    this.storage.saveRecords(this.records);
    this.scheduleMirrorWrite();
    this.bumpDataVersion();
    this.syncWidgetAndLiveView();
    this.showToast('已更新时光记录');
    return true;
  }

  deleteFocusRecord(recordId: string): boolean {
    const next = this.records.filter((r: FocusRecord) => r.id !== recordId);
    if (next.length === this.records.length) {
      return false;
    }
    this.records = next;
    this.storage.saveRecords(this.records);
    this.scheduleMirrorWrite();
    this.bumpDataVersion();
    this.syncWidgetAndLiveView();
    this.showToast('已删除该条记录');
    return true;
  }

  updateSettings(next: TimerSettings): void {
    const normalized = this.storage.normalizeSettings(next);
    const breakChanged = normalized.breakMinutes !== this.settings.breakMinutes;
    const longBreakChanged = normalized.longBreakMinutes !== this.settings.longBreakMinutes;
    const reminderTurnedOn = !this.settings.reminderEnabled && normalized.reminderEnabled;
    this.settings = normalized;
    this.haptic.setEnabled(this.settings.vibrationEnabled);
    this.storage.saveSettings(this.settings);
    this.scheduleMirrorWrite();

    if (!this.isRunning && this.phase === TimerPhase.BREAK && this.remainingSeconds === this.totalSeconds) {
      if (!this.isLongBreak && breakChanged) {
        this.totalSeconds = this.settings.breakMinutes * 60;
        this.remainingSeconds = this.totalSeconds;
      } else if (this.isLongBreak && longBreakChanged) {
        this.totalSeconds = this.settings.longBreakMinutes * 60;
        this.remainingSeconds = this.totalSeconds;
      }
    }

    if (!this.settings.reminderEnabled) {
      this.reminder.cancelActiveReminder().catch(() => {});
    } else if (reminderTurnedOn && this.isRunning && this.phase !== TimerPhase.COUNT_UP && this.remainingSeconds > 1) {
      this.reminder.ensureNotificationPermission(this.context, false).then((granted: boolean) => {
        if (granted && this.isRunning && this.phase !== TimerPhase.COUNT_UP) {
          this.reminder.scheduleTimerReminder(this.remainingSeconds, this.phase, this.getActiveTag().label).catch(() => {});
        }
      }).catch(() => {});
    }
    if (!this.settings.liveViewEnabled) {
      this.liveView.stop(false, this.phase).catch(() => {});
    }

    this.applyWindowPolicies();
    this.syncAmbientPlayback();
    this.syncAllStoreState(true);
    this.syncWidgetAndLiveView();
  }

  setDndEnabled(enabled: boolean, showToast: boolean = true): void {
    if (this.settings.dndEnabled === enabled) {
      return;
    }
    this.settings.dndEnabled = enabled;
    this.storage.saveSettings(this.settings);
    this.scheduleMirrorWrite();
    this.applyWindowPolicies();
    this.syncAllStoreState(true);
    if (showToast) {
      const activeNow = isFocusDndActive(this.settings, this.phase, this.isRunning);
      this.showToast(enabled
        ? (activeNow ? '专注免打扰已启动' : '已开启免打扰，开始专注时自动生效')
        : '已关闭专注免打扰');
    }
  }

  toggleDndEnabled(): void {
    this.setDndEnabled(!this.settings.dndEnabled, true);
  }

  refreshRingerStatus(): void {
    const info = this.dnd.refreshRingerStatus();
    AppStorage.setOrCreate<string>(StoreKeys.RINGER_STATUS, info.label);
    AppStorage.setOrCreate<boolean>(StoreKeys.SYSTEM_QUIET, info.isSilentOrVibrate);
  }

  async openSystemDndSettings(): Promise<boolean> {
    return await this.dnd.openSystemDndSettings(this.context);
  }

  async exportJsonBackup(): Promise<BackupOpResult> {
    const res = await this.backup.exportJsonBackup(this.context, this.settings, this.tags, this.records);
    this.showToast(res.message);
    return res;
  }

  async importJsonBackup(): Promise<BackupOpResult> {
    const res = await this.backup.importJsonBackup(this.context);
    if (res.success && res.archive) {
      const sanitized = sanitizeRestoredBackupArchive(res.archive, this.settings, this.tags);
      if (sanitized) {
        const merged = mergeRestoredBackupData(this.tags, this.records, sanitized);
        this.settings = this.storage.normalizeSettings(merged.settings);
        this.tags = merged.tags;
        this.records = merged.records;
        this.storage.saveSettings(this.settings);
        this.storage.saveTags(this.tags);
        this.storage.saveRecords(this.records);
        this.storage.writePrimaryMirror(this.settings, this.tags, this.records, true);
        this.applyWindowPolicies();
        this.syncAllStoreState(true);
        this.syncWidgetAndLiveView();
      }
    }
    this.showToast(res.message);
    return res;
  }

  clearAllRecords(): void {
    this.records = [];
    this.storage.saveRecords([]);
    this.storage.writePrimaryMirror(this.settings, this.tags, [], true);
    this.syncAllStoreState(true);
    this.syncWidgetAndLiveView();
    this.showToast('已清空全部专注记录');
  }

  // --- Internal Sync Helpers ---

  private computeCountdownBadgeText(): string {
    const goal = this.settings.countdownGoal;
    if (!goal.enabled) {
      return '';
    }
    return formatCountdownBadge(goal.title, goal.targetDateKey);
  }

  private syncSoundStoreKeys(): void {
    const scene = getPrimaryAmbientScene(this.settings.soundMixTracks);
    AppStorage.setOrCreate<string>(StoreKeys.SOUND_SCENE_ID, scene.id);
    AppStorage.setOrCreate<string>(StoreKeys.SOUND_SUMMARY, formatSoundMixSummary(this.settings.soundMixTracks));
    AppStorage.setOrCreate<number>(StoreKeys.SOUND_ACTIVE_COUNT, this.settings.soundMixTracks.length);
  }

  private syncAllStoreState(bumpVersion: boolean): void {
    AppStorage.setOrCreate<string>(StoreKeys.PHASE, this.phase);
    AppStorage.setOrCreate<boolean>(StoreKeys.RUNNING, this.isRunning);
    AppStorage.setOrCreate<boolean>(StoreKeys.IS_LONG_BREAK, this.isLongBreak);
    AppStorage.setOrCreate<number>(StoreKeys.REMAINING_SEC, this.remainingSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.TOTAL_SEC, this.totalSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.ELAPSED_SEC, this.elapsedSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.FOCUS_MINUTES, this.settings.focusMinutes);
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_PLANT, this.settings.selectedPlant);
    const activeTag = this.getActiveTag();
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_TAG_ID, activeTag.id);
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_TAG_LABEL, activeTag.label);
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_TAG_COLOR, activeTag.color);
    this.syncSoundStoreKeys();
    AppStorage.setOrCreate<string>(StoreKeys.COUNTDOWN_BADGE, this.computeCountdownBadgeText());
    AppStorage.setOrCreate<boolean>(StoreKeys.STRICT_MODE, this.settings.strictModeEnabled);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_ENABLED, this.settings.dndEnabled);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_ACTIVE, isFocusDndActive(this.settings, this.phase, this.isRunning));
    if (bumpVersion) {
      this.bumpDataVersion();
    }
  }

  private bumpDataVersion(): void {
    this.dataVersion += 1;
    AppStorage.setOrCreate<number>(StoreKeys.DATA_VERSION, this.dataVersion);
  }

  private syncAmbientPlayback(forcePreview: boolean = false): void {
    const hasTracks = this.settings.soundMixTracks.length > 0;
    if (!hasTracks) {
      this.audio.stopAmbient().catch(() => {});
      return;
    }
    const shouldPlay = forcePreview || this.isRunning || !this.settings.pauseSoundWithTimer;
    this.audio.syncMixTracks(this.settings.soundMixTracks, shouldPlay).catch(() => {});
  }

  private applyWindowPolicies(): void {
    const dndActive = isFocusDndActive(this.settings, this.phase, this.isRunning);
    const isDark = AppStorage.get<boolean>(StoreKeys.IS_DARK) === true;
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_ENABLED, this.settings.dndEnabled);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_ACTIVE, dndActive);
    this.haptic.setInteractiveMuted(dndActive && this.settings.dndMuteInteractiveFeedback);
    if (this.mainWindow) {
      try {
        const keepOn = this.isInImmersivePage || (this.isRunning && this.settings.keepScreenOn);
        this.mainWindow.setWindowKeepScreenOn(keepOn).catch(() => {});
      } catch (err) {
        // Ignore in previewer
      }
      this.dnd.applyWindowDndState(
        dndActive,
        this.settings.hideStatusBarInFocus,
        this.isInImmersivePage,
        this.immersiveLandscape,
        isDark,
        this.mainWindow
      );
    }
  }

  private persistTimerState(): void {
    const state: PersistedTimerState = {
      phase: this.phase,
      isRunning: this.isRunning,
      isLongBreak: this.isLongBreak,
      remainingSeconds: this.remainingSeconds,
      totalSeconds: this.totalSeconds,
      targetEndTimeMs: this.targetEndTimeMs,
      elapsedSeconds: this.elapsedSeconds,
      countUpStartTimeMs: this.countUpStartTimeMs,
      sessionStartedAtMs: this.sessionStartedAtMs,
      selectedTagId: this.settings.selectedTagId,
      selectedPlant: this.settings.selectedPlant
    };
    this.storage.saveTimerState(state);
  }

  private scheduleMirrorWrite(): void {
    if (this.mirrorTimerId !== -1) {
      clearTimeout(this.mirrorTimerId);
    }
    this.mirrorTimerId = setTimeout(() => {
      this.mirrorTimerId = -1;
      this.storage.writePrimaryMirror(this.settings, this.tags, this.records, false);
    }, 800);
  }

  private syncWidgetAndLiveView(): void {
    const displaySec = this.phase === TimerPhase.COUNT_UP ? this.elapsedSeconds : this.remainingSeconds;
    const progress = this.phase === TimerPhase.COUNT_UP
      ? Math.min(100, Math.round(((this.elapsedSeconds % 3600) / 3600) * 100))
      : (this.totalSeconds > 0 ? Math.min(100, Math.max(0, Math.round(((this.totalSeconds - this.remainingSeconds) / this.totalSeconds) * 100))) : 0);

    const payload: WidgetPayload = {
      phase: this.phase,
      phaseLabel: this.phase === TimerPhase.BREAK && this.isLongBreak ? '长休息' : getPhaseLabel(this.phase),
      timeText: formatSeconds(displaySec),
      progressPercent: progress,
      isRunning: this.isRunning,
      activeTagLabel: this.getActiveTag().label,
      todayGrownCount: this.getTodayGrownCount(),
      todayMinutes: this.getTodayMinutes(),
      accentHex: getPhaseFillHex(this.phase),
      updatedAt: formatTimeHM(Date.now())
    };
    this.formSync.pushToAllWidgets(payload).catch(() => {});

    if (this.settings.liveViewEnabled && (this.isRunning || this.liveView.hasActiveLiveView())) {
      this.liveView.startOrUpdate(
        this.phase,
        displaySec,
        this.totalSeconds,
        this.isRunning,
        this.getActiveTag().label
      ).catch(() => {});
    }
  }

  showToast(message: string): void {
    this.toastCounter += 1;
    AppStorage.setOrCreate<string>(StoreKeys.TOAST_MESSAGE, message);
    AppStorage.setOrCreate<number>(StoreKeys.TOAST_TICK, this.toastCounter);
  }

  destroy(): void {
    this.stopTicker();
    if (this.mirrorTimerId !== -1) {
      clearTimeout(this.mirrorTimerId);
      this.mirrorTimerId = -1;
      this.storage.writePrimaryMirror(this.settings, this.tags, this.records, false);
    }
    if (this.dialPersistTimerId !== -1) {
      clearTimeout(this.dialPersistTimerId);
      this.dialPersistTimerId = -1;
      this.storage.saveSettings(this.settings);
    }
    if (!this.isRunning && this.liveView.hasActiveLiveView()) {
      this.liveView.stop(false, this.phase).catch(() => {});
    }
    this.persistTimerState();
    this.isRunning = false;
    this.targetEndTimeMs = 0;
    this.countUpStartTimeMs = 0;
    this.dnd.release();
    this.haptic.release();
    this.audio.releaseAll().catch(() => {});
    this.initialized = false;
  }
}
