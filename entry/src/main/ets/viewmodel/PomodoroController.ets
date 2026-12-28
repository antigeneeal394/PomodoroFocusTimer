import { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  AmbientSoundId,
  AutoSnapshotFrequency,
  buildSoftBgHex,
  BUILTIN_SOUND_PRESETS,
  CategoryMeta,
  CategoryStat,
  cloneCategories,
  cloneMixTracks,
  cloneSettings,
  cloneSubtasks,
  cloneThoughts,
  createDefaultCategories,
  createDefaultSettings,
  CURRENT_DATA_SCHEMA_VERSION,
  DailyStat,
  describeSoundMix,
  FocusBadgeItem,
  FocusMoodTag,
  FocusRecord,
  FocusTask,
  FocusThoughtItem,
  formatDateKey,
  formatSeconds,
  formatTimeHM,
  getCategoryMeta,
  getPhaseFillHex,
  getPhaseLabel,
  getTodayDateKey,
  HeatmapCell,
  LandscapeClockMode,
  LandscapeClockStyle,
  MigrationSummary,
  normalizeCategory,
  normalizePhase,
  normalizePriority,
  PersistedTimerState,
  QualitySummary,
  SNAPSHOT_TRIGGER_AUTO,
  SNAPSHOT_TRIGGER_MANUAL,
  SNAPSHOT_TRIGGER_PRE_UPGRADE,
  SnapshotEntryMeta,
  SoundMixPreset,
  SoundMixTrack,
  TaskCategory,
  TaskPlanSummary,
  TaskPriority,
  TaskSubtask,
  TimeOfDaySummary,
  TimerPhase,
  TimerSettings,
  WeekComparisonSummary,
  WidgetPayload
} from '../model/PomodoroModels';
import {
  computeCategoryStats,
  computeDailyGoalProgress,
  computeElapsedSeconds,
  computeFocusBadges,
  computeHeatmapCells,
  computeQualitySummary,
  computeRangeStats,
  computeRemainingSeconds,
  computeStreakDays,
  computeSubtaskProgress,
  computeTaskPlanSummary,
  computeTimeOfDayDistribution,
  computeTodaySummary,
  computeWeeklyStats,
  computeWeekOverWeekSummary,
  DailyGoalProgress,
  evaluateUpgradeNeed,
  resetDailyRepeatTasksForDate,
  sanitizeRestoredBackupArchive,
  sanitizeSubtasks,
  shouldActivateDnd,
  shouldCreateAutoSnapshot,
  shouldTriggerLongBreak,
  sortTasksByPriority
} from '../model/PomodoroAnalytics';
import { StorageService } from '../services/StorageService';
import { AmbientAudioService } from '../services/AmbientAudioService';
import { HapticService } from '../services/HapticService';
import { ReminderService } from '../services/ReminderService';
import { LiveViewService } from '../services/LiveViewService';
import { FormSyncService } from '../services/FormSyncService';
import { DoNotDisturbService, RingerStatusInfo } from '../services/DoNotDisturbService';
import { FlipFocusService } from '../services/FlipFocusService';
import { BackupService } from '../services/BackupService';
import { DistributedSyncPayload, DistributedSyncService } from '../services/DistributedSyncService';
import { SnapshotHistoryService } from '../services/SnapshotHistoryService';

const DOMAIN = 0x0001;
const TAG = 'PomodoroController';

interface SavedFocusOutcome {
  record: FocusRecord;
  reachedGoalToday: boolean;
}

export class StoreKeys {
  static readonly PHASE = 'pomo_phase';
  static readonly RUNNING = 'pomo_running';
  static readonly IS_LONG_BREAK = 'pomo_is_long_break';
  static readonly REMAINING_SEC = 'pomo_remaining_sec';
  static readonly TOTAL_SEC = 'pomo_total_sec';
  static readonly ELAPSED_SEC = 'pomo_elapsed_sec';
  static readonly ACTIVE_TASK_ID = 'pomo_active_task_id';
  static readonly ACTIVE_TASK_TITLE = 'pomo_active_task_title';
  static readonly SELECTED_SOUND = 'pomo_selected_sound';
  static readonly SOUND_VOLUME = 'pomo_sound_volume';
  static readonly SOUND_MIX_LABEL = 'pomo_sound_mix_label';
  static readonly SOUND_ACTIVE_COUNT = 'pomo_sound_active_count';
  static readonly DAILY_GOAL_MIN = 'pomo_daily_goal_min';
  static readonly PENDING_REFLECTION_ID = 'pomo_pending_reflection_id';
  static readonly PENDING_REFLECTION_TASK_ID = 'pomo_pending_reflection_task_id';
  static readonly PENDING_REFLECTION_MIN = 'pomo_pending_reflection_min';
  static readonly PENDING_REFLECTION_TITLE = 'pomo_pending_reflection_title';
  static readonly PENDING_REFLECTION_INT = 'pomo_pending_reflection_int';
  static readonly THOUGHT_COUNT = 'pomo_thought_count';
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
  static readonly LANDSCAPE_ENABLED = 'pomo_landscape_enabled';
  static readonly LANDSCAPE_STYLE = 'pomo_landscape_style';
  static readonly FLIP_STATUS = 'pomo_flip_status';
  static readonly DIST_SYNC_STATUS = 'pomo_dist_sync_status';
  static readonly CLOUD_BACKUP_INFO = 'pomo_cloud_backup_info';
  static readonly DATA_PROTECTION_INFO = 'pomo_data_protection_info';
  static readonly APP_VERSION_LABEL = 'pomo_app_version_label';
  static readonly SNAPSHOT_COUNT = 'pomo_snapshot_count';
  static readonly LAST_SNAPSHOT_TIME = 'pomo_last_snapshot_time';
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
  private flipFocus: FlipFocusService = new FlipFocusService();
  private backup: BackupService = new BackupService();
  private distributedSync: DistributedSyncService = new DistributedSyncService();
  private snapshotHistory: SnapshotHistoryService = new SnapshotHistoryService();

  private abilityContext: common.UIAbilityContext | null = null;
  private mainWindow: window.Window | null = null;
  private initialized: boolean = false;
  private isInImmersivePage: boolean = false;
  private immersiveLandscape: boolean = false;

  private settings: TimerSettings = createDefaultSettings();
  private categories: CategoryMeta[] = createDefaultCategories();
  private tasks: FocusTask[] = [];
  private records: FocusRecord[] = [];
  private thoughts: FocusThoughtItem[] = [];

  private phase: TimerPhase = TimerPhase.FOCUS;
  private isRunning: boolean = false;
  private isLongBreak: boolean = false;
  private remainingSeconds: number = 25 * 60;
  private totalSeconds: number = 25 * 60;
  private targetEndTimeMs: number = 0;
  private elapsedSeconds: number = 0;
  private countUpStartTimeMs: number = 0;
  private activeTaskId: string = '';

  private currentSessionInterruptions: number = 0;
  private backgroundEnteredAtMs: number = 0;
  private deferredReflectionRecord: FocusRecord | null = null;
  private lastLocalPublishAt: number = 0;
  private isApplyingRemoteSync: boolean = false;
  private lastSeenCloudRestoreAt: string = '';

  private tickTimerId: number = -1;
  private bannerTimerId: number = -1;
  private mirrorSyncTimerId: number = -1;
  private hasPendingMirrorSync: boolean = false;
  private pendingMirrorAllowEmpty: boolean = false;
  private isDowngradeReadOnlyMode: boolean = false;
  private lastMigrationSummary: MigrationSummary | null = null;
  private dataVersion: number = 0;
  private lastWidgetSyncMinuteKey: string = '';
  private isBackupOpRunning: boolean = false;
  private reusableDate: Date = new Date();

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
    AppStorage.setOrCreate<boolean>(StoreKeys.IS_LONG_BREAK, this.isLongBreak);
    AppStorage.setOrCreate<number>(StoreKeys.REMAINING_SEC, this.remainingSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.TOTAL_SEC, this.totalSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.ELAPSED_SEC, this.elapsedSeconds);
    AppStorage.setOrCreate<string>(StoreKeys.ACTIVE_TASK_ID, this.activeTaskId);
    AppStorage.setOrCreate<string>(StoreKeys.ACTIVE_TASK_TITLE, '');
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_SOUND, this.settings.selectedSound);
    AppStorage.setOrCreate<number>(StoreKeys.SOUND_VOLUME, this.settings.soundVolume);
    AppStorage.setOrCreate<string>(StoreKeys.SOUND_MIX_LABEL, '静音');
    AppStorage.setOrCreate<number>(StoreKeys.SOUND_ACTIVE_COUNT, 0);
    AppStorage.setOrCreate<number>(StoreKeys.DAILY_GOAL_MIN, this.settings.dailyGoalMinutes);
    AppStorage.setOrCreate<string>(StoreKeys.PENDING_REFLECTION_ID, '');
    AppStorage.setOrCreate<string>(StoreKeys.PENDING_REFLECTION_TASK_ID, '');
    AppStorage.setOrCreate<number>(StoreKeys.PENDING_REFLECTION_MIN, 0);
    AppStorage.setOrCreate<string>(StoreKeys.PENDING_REFLECTION_TITLE, '');
    AppStorage.setOrCreate<number>(StoreKeys.PENDING_REFLECTION_INT, 0);
    AppStorage.setOrCreate<number>(StoreKeys.THOUGHT_COUNT, 0);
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
    AppStorage.setOrCreate<boolean>(StoreKeys.LANDSCAPE_ENABLED, this.settings.landscapeClockEnabled);
    AppStorage.setOrCreate<string>(StoreKeys.LANDSCAPE_STYLE, this.settings.landscapeClockStyle);
    AppStorage.setOrCreate<string>(StoreKeys.FLIP_STATUS, '未开启');
    AppStorage.setOrCreate<string>(StoreKeys.DIST_SYNC_STATUS, '未开启');
    AppStorage.setOrCreate<string>(StoreKeys.CLOUD_BACKUP_INFO, '已接入 · 随系统云备份与手机克隆自动迁移');
    AppStorage.setOrCreate<string>(
      StoreKeys.DATA_PROTECTION_INFO,
      `数据架构 v${CURRENT_DATA_SCHEMA_VERSION} · 双写镜像与升级前快照保护中`
    );
    AppStorage.setOrCreate<string>(StoreKeys.APP_VERSION_LABEL, 'v1.0.0');
    AppStorage.setOrCreate<number>(StoreKeys.SNAPSHOT_COUNT, 0);
    AppStorage.setOrCreate<string>(StoreKeys.LAST_SNAPSHOT_TIME, '');
  }

  init(context: common.UIAbilityContext): void {
    this.abilityContext = context;
    if (this.initialized) {
      return;
    }
    this.initialized = true;
    this.storage.init(context);
    this.snapshotHistory.init(context);
    this.audio.init(context);
    this.dnd.init((info: RingerStatusInfo) => {
      AppStorage.setOrCreate<string>(StoreKeys.DND_RINGER_STATUS, info.label);
      AppStorage.setOrCreate<boolean>(StoreKeys.DND_SYSTEM_QUIET, info.isSilentOrVibrate);
    });

    const startupBanner = this.loadAndProtectUserData(false);
    this.lastSeenCloudRestoreAt = this.storage.loadCloudRestoreAt();
    this.haptic.setEnabled(this.settings.vibrationEnabled);

    this.resetDailyRepeatTasksIfNeeded();

    const savedState = this.storage.loadTimerState(this.settings.focusMinutes);
    this.phase = savedState.phase;
    this.isLongBreak = savedState.isLongBreak === true && this.phase === TimerPhase.BREAK;
    this.remainingSeconds = savedState.remainingSeconds;
    this.totalSeconds = savedState.totalSeconds > 0
      ? savedState.totalSeconds
      : this.getDurationForPhase(this.phase, this.isLongBreak);
    this.targetEndTimeMs = savedState.targetEndTimeMs;
    this.elapsedSeconds = savedState.elapsedSeconds;
    this.countUpStartTimeMs = savedState.countUpStartTimeMs;
    this.activeTaskId = savedState.activeTaskId;
    this.isRunning = savedState.isRunning;

    this.ensureValidActiveTask();
    this.reconcileClock(false);
    if (this.isRunning) {
      this.startTickLoop();
      this.syncAmbientPlayback(false);
      if (this.settings.liveViewEnabled) {
        const displaySec = this.phase === TimerPhase.COUNT_UP ? this.elapsedSeconds : this.remainingSeconds;
        this.liveView.startOrUpdate(
          this.phase,
          displaySec,
          this.totalSeconds,
          true,
          this.getActiveTaskTitle()
        ).catch(() => {});
      }
    }

    this.syncFlipFocusService();
    if (this.settings.distributedSyncEnabled) {
      this.enableDistributedSyncInternal(false);
    }

    this.pushReactiveState();
    this.maybeCreateAutoSnapshot();
    this.syncWindowAndDndState();
    this.refreshSystemStatuses();
    this.syncWidgetsNow();
    if (startupBanner.length > 0) {
      this.showBanner(startupBanner);
    }
  }

  initFallbackForPreview(hostContext?: common.Context): void {
    if (this.initialized) {
      return;
    }
    this.initialized = true;
    if (hostContext) {
      this.storage.init(hostContext);
      this.snapshotHistory.init(hostContext);
    }
    this.loadAndProtectUserData(true);
    this.resetDailyRepeatTasksIfNeeded();
    this.ensureValidActiveTask();
    this.totalSeconds = this.settings.focusMinutes * 60;
    this.remainingSeconds = this.totalSeconds;
    this.elapsedSeconds = 0;
    this.pushReactiveState();
  }

  private loadAndProtectUserData(isPreviewMode: boolean): string {
    const appVer = this.storage.getCurrentAppVersion();
    const storedSchema = this.storage.loadStoredSchemaVersion();
    const storedAppCode = this.storage.loadStoredAppVersionCode();
    const hasAnyPref = this.storage.hasAnyCorePreference();

    const settingsRes = this.storage.loadSettingsDetailed();
    const catRes = this.storage.loadCategoriesDetailed();
    const baseCategories = (!catRes.corrupted && catRes.items.length > 0)
      ? catRes.items
      : createDefaultCategories();
    const taskRes = this.storage.loadTasksDetailed(baseCategories);
    const recRes = this.storage.loadRecordsDetailed(baseCategories);
    const thoughtRes = this.storage.loadThoughtsDetailed();

    this.settings = settingsRes.settings;
    this.categories = baseCategories;
    this.tasks = taskRes.items;
    this.records = recRes.items;
    this.thoughts = thoughtRes.items;

    let recoveredFromMirror = false;
    let mirrorSourceLabel = '';
    const anyCorrupted = settingsRes.corrupted || catRes.corrupted || taskRes.corrupted
      || recRes.corrupted || thoughtRes.corrupted;
    const prefsWiped = !hasAnyPref;

    if (anyCorrupted || prefsWiped) {
      const mirror = this.storage.tryReadBestBackupMirror(this.settings, this.categories);
      if (mirror) {
        mirrorSourceLabel = mirror.sourceLabel;
        if (prefsWiped) {
          this.settings = mirror.data.settings;
          this.categories = mirror.data.categories;
          this.tasks = mirror.data.tasks;
          this.records = mirror.data.records;
          this.thoughts = mirror.data.thoughts;
          this.storage.saveSettings(this.settings);
          this.storage.saveCategories(this.categories);
          this.storage.saveTasks(this.tasks);
          this.storage.saveRecords(this.records);
          this.storage.saveThoughts(this.thoughts);
          this.snapshotHistory.rebuildIndexIfMissing(this.storage);
          recoveredFromMirror = true;
        } else {
          if (settingsRes.corrupted) {
            this.settings = mirror.data.settings;
            this.storage.saveSettings(this.settings);
            recoveredFromMirror = true;
          }
          if (catRes.corrupted) {
            this.categories = mirror.data.categories;
            this.storage.saveCategories(this.categories);
            recoveredFromMirror = true;
          }
          if (taskRes.corrupted) {
            this.tasks = mirror.data.tasks;
            this.storage.saveTasks(this.tasks);
            recoveredFromMirror = true;
          }
          if (recRes.corrupted) {
            this.records = mirror.data.records;
            this.storage.saveRecords(this.records);
            recoveredFromMirror = true;
          }
          if (thoughtRes.corrupted) {
            this.thoughts = mirror.data.thoughts;
            this.storage.saveThoughts(this.thoughts);
            recoveredFromMirror = true;
          }
        }
        hilog.info(DOMAIN, TAG, `Self-healed user data from ${mirrorSourceLabel}`);
      }
    }

    const hasCustomCategories = this.categories.length !== 5;
    const hasExistingUserData = this.tasks.length > 0 || this.records.length > 0 || this.thoughts.length > 0
      || hasCustomCategories || settingsRes.hasStoredValue || (!catRes.corrupted && catRes.items.length > 0) || recoveredFromMirror;

    const upgradeEval = evaluateUpgradeNeed(
      storedSchema,
      CURRENT_DATA_SCHEMA_VERSION,
      storedAppCode,
      appVer.versionCode,
      hasExistingUserData
    );

    const normalizedItems = catRes.repairedCount + taskRes.repairedCount + recRes.repairedCount
      + (settingsRes.migratedFromLegacyKey ? 1 : 0);
    let createdSafetySnapshot = false;

    if (upgradeEval.isDowngrade) {
      this.isDowngradeReadOnlyMode = true;
      hilog.warn(
        DOMAIN,
        TAG,
        `Detected downgrade (storedSchema=${storedSchema}, storedApp=${storedAppCode}, current=${appVer.versionCode}); preserving higher-version metadata`
      );
    } else if (upgradeEval.needsMigration) {
      this.isDowngradeReadOnlyMode = false;
      // 1. Create a protected pre-upgrade safety snapshot BEFORE writing migrated schema
      if (!isPreviewMode && (this.tasks.length > 0 || this.records.length > 0 || this.thoughts.length > 0
        || hasCustomCategories || settingsRes.hasStoredValue)) {
        this.snapshotHistory.createSnapshot(
          this.storage,
          this.settings,
          this.categories,
          this.tasks,
          this.records,
          SNAPSHOT_TRIGGER_PRE_UPGRADE,
          this.settings.autoSnapshotMaxKeep,
          this.thoughts
        );
        createdSafetySnapshot = true;
      }
      // 2. Idempotently write normalized data to latest stable keys
      this.storage.saveSettings(this.settings);
      this.storage.saveCategories(this.categories);
      this.storage.saveTasks(this.tasks);
      this.storage.saveRecords(this.records);
      this.storage.saveThoughts(this.thoughts);

      const now = new Date();
      const nowLabel = `${formatDateKey(now)} ${formatTimeHM(now.getTime())}`;
      this.storage.saveVersionTracking(
        CURRENT_DATA_SCHEMA_VERSION,
        appVer.versionCode,
        appVer.versionName,
        nowLabel
      );
      this.storage.writePrimaryMirror(this.settings, this.categories, this.tasks, this.records, false, this.thoughts);
      this.storage.flushNow();
      hilog.info(
        DOMAIN,
        TAG,
        `Migration completed: schema ${storedSchema}->${CURRENT_DATA_SCHEMA_VERSION}, app ${storedAppCode}->${appVer.versionCode}, safetySnapshot=${createdSafetySnapshot}`
      );
    } else {
      this.isDowngradeReadOnlyMode = false;
      if (upgradeEval.isFirstInstall || storedAppCode === 0 || storedSchema === 0) {
        this.storage.saveVersionTracking(CURRENT_DATA_SCHEMA_VERSION, appVer.versionCode, appVer.versionName);
      }
      // Persist any single-item field repairs or legacy key normalization silently
      if (settingsRes.migratedFromLegacyKey) {
        this.storage.saveSettings(this.settings);
      }
      if (!catRes.corrupted && catRes.repairedCount > 0) {
        this.storage.saveCategories(this.categories);
      }
      if (!taskRes.corrupted && taskRes.repairedCount > 0) {
        this.storage.saveTasks(this.tasks);
      }
      if (!recRes.corrupted && recRes.repairedCount > 0) {
        this.storage.saveRecords(this.records);
      }
      if (hasExistingUserData && !this.storage.hasPrimaryMirrorFile()) {
        this.storage.writePrimaryMirror(this.settings, this.categories, this.tasks, this.records, false, this.thoughts);
      }
    }

    this.lastMigrationSummary = {
      upgraded: upgradeEval.needsMigration,
      fromSchemaVersion: storedSchema,
      toSchemaVersion: CURRENT_DATA_SCHEMA_VERSION,
      fromAppVersionCode: storedAppCode,
      toAppVersionCode: appVer.versionCode,
      recoveredFromMirror: recoveredFromMirror,
      createdSafetySnapshot: createdSafetySnapshot,
      normalizedItems: normalizedItems
    };

    if (isPreviewMode) {
      return '';
    }
    if (recoveredFromMirror) {
      return `检测到存储异常，已从${mirrorSourceLabel}无损自愈恢复数据`;
    }
    if (upgradeEval.isAppUpgrade) {
      return createdSafetySnapshot
        ? `已升级至 v${appVer.versionName}，已自动留存升级前快照并完整保留数据`
        : `已平滑升级至 v${appVer.versionName}，用户数据已完整保留`;
    }
    if (upgradeEval.isDowngrade) {
      return '检测到更高版本数据，已开启只读保护避免覆盖新版本字段';
    }
    return '';
  }

  private syncPrimaryMirrorNow(allowEmptyOverwrite: boolean = false): void {
    if (this.mirrorSyncTimerId !== -1) {
      clearTimeout(this.mirrorSyncTimerId);
      this.mirrorSyncTimerId = -1;
    }
    const effectiveAllowEmpty = allowEmptyOverwrite || this.pendingMirrorAllowEmpty;
    this.hasPendingMirrorSync = false;
    this.pendingMirrorAllowEmpty = false;
    if (this.isDowngradeReadOnlyMode) {
      return;
    }
    this.storage.writePrimaryMirror(
      this.settings,
      this.categories,
      this.tasks,
      this.records,
      effectiveAllowEmpty,
      this.thoughts
    );
  }

  private schedulePrimaryMirrorSync(allowEmptyOverwrite: boolean = false, delayMs: number = 360): void {
    if (this.isDowngradeReadOnlyMode) {
      return;
    }
    this.hasPendingMirrorSync = true;
    if (allowEmptyOverwrite) {
      this.pendingMirrorAllowEmpty = true;
    }
    if (this.mirrorSyncTimerId !== -1) {
      clearTimeout(this.mirrorSyncTimerId);
    }
    this.mirrorSyncTimerId = setTimeout(() => {
      this.mirrorSyncTimerId = -1;
      this.syncPrimaryMirrorNow(this.pendingMirrorAllowEmpty);
    }, Math.max(120, delayMs));
  }

  private buildDataProtectionStatusText(): string {
    const appVer = this.storage.getCurrentAppVersion();
    if (this.isDowngradeReadOnlyMode) {
      return `v${appVer.versionName} · 检测到更高版本数据，已启用只读防覆盖保护`;
    }
    if (this.lastMigrationSummary && this.lastMigrationSummary.recoveredFromMirror) {
      return `v${appVer.versionName} · 架构 v${CURRENT_DATA_SCHEMA_VERSION} · 已通过双写镜像完成无损自愈`;
    }
    const migratedAt = this.storage.loadLastMigratedAt();
    if (migratedAt.length > 0) {
      return `v${appVer.versionName} · 架构 v${CURRENT_DATA_SCHEMA_VERSION} · 双写自愈保护中（上次迁移 ${migratedAt}）`;
    }
    return `v${appVer.versionName} · 架构 v${CURRENT_DATA_SCHEMA_VERSION} · 双写镜像与升级前自动快照保护中`;
  }

  private resetDailyRepeatTasksIfNeeded(): void {
    const todayKey = getTodayDateKey();
    const updated = resetDailyRepeatTasksForDate(this.tasks, todayKey);
    let changed = false;
    for (let i = 0; i < updated.length; i++) {
      if (updated[i] !== this.tasks[i]) {
        changed = true;
        break;
      }
    }
    if (changed) {
      this.tasks = updated;
      this.storage.saveTasks(this.tasks);
      this.syncPrimaryMirrorNow(false);
    }
  }

  private ensureValidActiveTask(): void {
    if (this.activeTaskId) {
      const bound = this.findTaskById(this.activeTaskId);
      if (!bound || bound.isCompleted) {
        this.activeTaskId = '';
      }
    }
    if (!this.activeTaskId && this.tasks.length > 0) {
      const nextOpen = sortTasksByPriority(this.tasks).find((t: FocusTask) => !t.isCompleted);
      if (nextOpen) {
        this.activeTaskId = nextOpen.id;
      }
    }
  }

  attachWindow(win: window.Window): void {
    this.mainWindow = win;
    this.dnd.resetWindowState();
    this.syncWindowAndDndState();
  }

  detachWindow(): void {
    this.mainWindow = null;
    this.dnd.resetWindowState();
  }

  setImmersiveActive(active: boolean, preferLandscape: boolean = false): void {
    this.isInImmersivePage = active;
    this.immersiveLandscape = active ? preferLandscape : false;
    this.syncWindowAndDndState();
    if (!active && this.deferredReflectionRecord) {
      const pending = this.deferredReflectionRecord;
      this.deferredReflectionRecord = null;
      this.triggerPendingReflection(pending);
    }
  }

  prepareLandscapeClockEntry(): void {
    // Never interrupt an active running countdown or count-up session when entering landscape clock
    if (this.isRunning) {
      return;
    }
    const mode = this.settings.landscapeClockMode;
    if (mode === LandscapeClockMode.COUNT_UP && this.phase !== TimerPhase.COUNT_UP) {
      this.switchPhase(TimerPhase.COUNT_UP);
    } else if (mode === LandscapeClockMode.COUNTDOWN && this.phase === TimerPhase.COUNT_UP) {
      this.switchPhase(TimerPhase.FOCUS);
    }
  }

  setLandscapeClockStyle(style: LandscapeClockStyle): void {
    if (this.settings.landscapeClockStyle === style) {
      return;
    }
    const next = cloneSettings(this.settings);
    next.landscapeClockStyle = style;
    this.updateSettings(next);
  }

  cycleLandscapeClockStyle(): void {
    const cur = this.settings.landscapeClockStyle;
    let nextStyle = LandscapeClockStyle.FLIP;
    if (cur === LandscapeClockStyle.FLIP) {
      nextStyle = LandscapeClockStyle.DUAL;
    } else if (cur === LandscapeClockStyle.DUAL) {
      nextStyle = LandscapeClockStyle.AURORA;
    } else {
      nextStyle = LandscapeClockStyle.FLIP;
    }
    this.setLandscapeClockStyle(nextStyle);
  }

  setDndEnabled(enabled: boolean, showToast: boolean = true): void {
    if (this.settings.dndEnabled === enabled) {
      return;
    }
    const next = cloneSettings(this.settings);
    next.dndEnabled = enabled;
    this.updateSettings(next);
    if (showToast) {
      const activeNow = this.isRunning && (this.phase === TimerPhase.FOCUS || this.phase === TimerPhase.COUNT_UP);
      this.showBanner(enabled
        ? (activeNow ? '专注免打扰已启动' : '已开启免打扰，开始专注时自动启用')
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
    // Silent check on startup — never prompt notification dialog until user actively triggers reminder/timer
    await this.reminder.checkNotificationStatus();
    await this.liveView.checkEnabled();
    const ringerInfo = this.dnd.refreshRingerStatus();
    AppStorage.setOrCreate<string>(StoreKeys.REMINDER_STATUS, this.reminder.getStatusText());
    AppStorage.setOrCreate<string>(StoreKeys.LIVE_VIEW_STATUS, this.liveView.getStatusText());
    AppStorage.setOrCreate<number>(StoreKeys.WIDGET_COUNT, this.formSync.getActiveWidgetCount());
    AppStorage.setOrCreate<string>(StoreKeys.DND_RINGER_STATUS, ringerInfo.label);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_SYSTEM_QUIET, ringerInfo.isSilentOrVibrate);
    AppStorage.setOrCreate<string>(StoreKeys.FLIP_STATUS, this.flipFocus.getStatusText());
    AppStorage.setOrCreate<string>(StoreKeys.DIST_SYNC_STATUS, this.distributedSync.getStatusText());
    this.bumpDataVersion();
  }

  private buildCloudBackupStatusText(): string {
    const restoreAt = this.storage.loadCloudRestoreAt();
    const backupAt = this.storage.loadCloudBackupAt();
    if (backupAt.length > 0 && restoreAt.length > 0) {
      return `最近备份 ${backupAt} · 最近恢复 ${restoreAt}`;
    }
    if (backupAt.length > 0) {
      return `最近系统/克隆备份：${backupAt}`;
    }
    if (restoreAt.length > 0) {
      return `已从系统/克隆恢复（${restoreAt}）`;
    }
    return '已接入 · 随系统云备份与手机克隆自动迁移';
  }

  private applyRestoredDataAndRefresh(
    nextSettings: TimerSettings,
    nextCategories: CategoryMeta[],
    nextTasks: FocusTask[],
    nextRecords: FocusRecord[],
    nextThoughts: FocusThoughtItem[] = []
  ): void {
    const prevDistSync = this.settings.distributedSyncEnabled;
    if (this.isRunning) {
      this.pauseTimer();
    }
    this.settings = this.storage.normalizeSettings(nextSettings);
    this.storage.saveSettings(this.settings);
    this.categories = nextCategories;
    this.tasks = nextTasks;
    this.records = nextRecords;
    this.thoughts = cloneThoughts(nextThoughts);
    this.resetDailyRepeatTasksIfNeeded();
    this.storage.saveCategories(this.categories);
    this.storage.saveTasks(this.tasks);
    this.storage.saveRecords(this.records);
    this.storage.saveThoughts(this.thoughts);
    this.syncPrimaryMirrorNow(true);
    this.haptic.setEnabled(this.settings.vibrationEnabled);
    this.ensureValidActiveTask();
    this.currentSessionInterruptions = 0;
    this.backgroundEnteredAtMs = 0;
    this.isLongBreak = false;
    if (this.phase === TimerPhase.COUNT_UP) {
      this.elapsedSeconds = 0;
      this.totalSeconds = 0;
      this.remainingSeconds = 0;
    } else {
      this.totalSeconds = this.getDurationForPhase(this.phase, false);
      this.remainingSeconds = this.totalSeconds;
    }
    this.persistTimerState();
    this.syncFlipFocusService();
    this.syncAmbientPlayback(false);
    if (prevDistSync && !this.settings.distributedSyncEnabled) {
      this.distributedSync.disable().then(() => {
        AppStorage.setOrCreate<string>(StoreKeys.DIST_SYNC_STATUS, this.distributedSync.getStatusText());
        this.bumpDataVersion();
      }).catch(() => {});
    } else if (!prevDistSync && this.settings.distributedSyncEnabled) {
      this.enableDistributedSyncInternal(false);
    }
    this.pushReactiveState();
    this.bumpDataVersion();
    this.syncWindowAndDndState();
    this.syncWidgetsNow();
  }

  private checkSystemBackupOrRestoreChanges(): void {
    if (!this.abilityContext || this.isRunning) {
      return;
    }
    this.storage.reloadFromDisk(this.abilityContext);
    const latestRestoreAt = this.storage.loadCloudRestoreAt();
    if (latestRestoreAt.length > 0 && latestRestoreAt !== this.lastSeenCloudRestoreAt) {
      this.lastSeenCloudRestoreAt = latestRestoreAt;
      const restoredSettings = this.storage.loadSettings();
      const restoredCategories = this.storage.loadCategories();
      const restoredTasks = this.storage.loadTasks();
      const restoredRecords = this.storage.loadRecords();
      const restoredThoughts = this.storage.loadThoughts();
      this.applyRestoredDataAndRefresh(
        restoredSettings,
        restoredCategories,
        restoredTasks,
        restoredRecords,
        restoredThoughts
      );
      this.showBanner('已自动加载手机克隆/系统云备份恢复的数据');
    }
    AppStorage.setOrCreate<string>(StoreKeys.CLOUD_BACKUP_INFO, this.buildCloudBackupStatusText());
  }

  onAppForeground(): void {
    this.checkSystemBackupOrRestoreChanges();
    this.resetDailyRepeatTasksIfNeeded();
    this.maybeCreateAutoSnapshot();
    if (this.backgroundEnteredAtMs > 0) {
      const nowMs = Date.now();
      const awaySec = Math.floor((nowMs - this.backgroundEnteredAtMs) / 1000);
      this.backgroundEnteredAtMs = 0;
      const countdownFinishedInBg = this.phase !== TimerPhase.COUNT_UP
        && this.targetEndTimeMs > 0
        && nowMs >= this.targetEndTimeMs;
      if (!countdownFinishedInBg
        && this.settings.strictModeEnabled && this.isRunning
        && (this.phase === TimerPhase.FOCUS || this.phase === TimerPhase.COUNT_UP)
        && awaySec >= this.settings.strictAwayThresholdSec) {
        this.currentSessionInterruptions += 1;
        this.showBanner(`严格模式提醒：切出应用 ${awaySec} 秒，已记 1 次中断（本轮共 ${this.currentSessionInterruptions} 次）`);
      }
    }

    this.reconcileClock(true);
    this.syncFlipFocusService();
    const ringerInfo = this.dnd.refreshRingerStatus();
    AppStorage.setOrCreate<string>(StoreKeys.DND_RINGER_STATUS, ringerInfo.label);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_SYSTEM_QUIET, ringerInfo.isSilentOrVibrate);
    this.syncWindowAndDndState();
    this.syncWidgetsNow();
    this.bumpDataVersion();
  }

  onAppBackground(): void {
    // Release accelerometer sensor in background to prevent unnecessary battery drain & accidental triggers
    this.flipFocus.stop();
    if (this.isRunning && (this.phase === TimerPhase.FOCUS || this.phase === TimerPhase.COUNT_UP)) {
      this.backgroundEnteredAtMs = Date.now();
    } else {
      this.backgroundEnteredAtMs = 0;
    }
    this.persistTimerState();
    if (this.hasPendingMirrorSync) {
      this.syncPrimaryMirrorNow(false);
    }
    this.storage.flushNow();
    this.syncWidgetsNow();
  }

  handleExternalAction(action: string): void {
    if (action === 'start_focus') {
      AppStorage.setOrCreate<number>(StoreKeys.REQUESTED_TAB, 0);
      if (this.phase === TimerPhase.BREAK) {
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

  getCategories(): CategoryMeta[] {
    return cloneCategories(this.categories);
  }

  getCategoryById(categoryId: string): CategoryMeta {
    return getCategoryMeta(categoryId, this.categories);
  }

  getDefaultCategoryId(): string {
    return this.categories.length > 0 ? this.categories[0].id : TaskCategory.WORK;
  }

  getTaskCountByCategory(categoryId: string): number {
    let count = 0;
    for (let i = 0; i < this.tasks.length; i++) {
      if (this.tasks[i].category === categoryId) {
        count += 1;
      }
    }
    return count;
  }

  addCategory(rawLabel: string, color: string): CategoryMeta | null {
    const label = rawLabel.trim();
    if (!label) {
      this.showBanner('分类名称不能为空');
      return null;
    }
    const lower = label.toLowerCase();
    for (let i = 0; i < this.categories.length; i++) {
      if (this.categories[i].label.trim().toLowerCase() === lower) {
        this.showBanner(`分类「${label}」已存在`);
        return null;
      }
    }
    const safeColor = color && color.startsWith('#') ? color : '#316CE6';
    const created: CategoryMeta = {
      id: `cat_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
      label: label,
      color: safeColor,
      softBg: buildSoftBgHex(safeColor),
      isSystem: false
    };
    this.categories = this.categories.concat([created]);
    this.storage.saveCategories(this.categories);
    this.schedulePrimaryMirrorSync(false, 360);
    this.haptic.tapLight();
    this.bumpDataVersion();
    this.showBanner(`已新建分类「${label}」`);
    return created;
  }

  updateCategory(categoryId: string, rawLabel: string, color: string): boolean {
    const label = rawLabel.trim();
    if (!label) {
      this.showBanner('分类名称不能为空');
      return false;
    }
    const lower = label.toLowerCase();
    for (let i = 0; i < this.categories.length; i++) {
      if (this.categories[i].id !== categoryId && this.categories[i].label.trim().toLowerCase() === lower) {
        this.showBanner(`分类「${label}」已存在`);
        return false;
      }
    }
    const safeColor = color && color.startsWith('#') ? color : '#316CE6';
    let found = false;
    const next: CategoryMeta[] = [];
    for (let i = 0; i < this.categories.length; i++) {
      const c = this.categories[i];
      if (c.id === categoryId) {
        found = true;
        next.push({
          id: c.id,
          label: label,
          color: safeColor,
          softBg: buildSoftBgHex(safeColor),
          isSystem: c.isSystem
        });
      } else {
        next.push(c);
      }
    }
    if (!found) {
      return false;
    }
    this.categories = next;
    this.storage.saveCategories(this.categories);
    this.schedulePrimaryMirrorSync(false, 360);
    this.haptic.tapLight();
    this.bumpDataVersion();
    this.showBanner(`已更新分类「${label}」`);
    return true;
  }

  deleteCategory(categoryId: string): boolean {
    if (this.categories.length <= 1) {
      this.showBanner('至少保留 1 个任务分类');
      return false;
    }
    const target = this.categories.find((c: CategoryMeta) => c.id === categoryId);
    if (!target) {
      return false;
    }
    const remaining = this.categories.filter((c: CategoryMeta) => c.id !== categoryId);
    const fallback = remaining[0];
    let migratedCount = 0;
    const updatedTasks: FocusTask[] = [];
    for (let i = 0; i < this.tasks.length; i++) {
      const t = this.tasks[i];
      if (t.category === categoryId) {
        migratedCount += 1;
        const subs = cloneSubtasks(t.subtasks);
        updatedTasks.push({
          id: t.id,
          title: t.title,
          note: t.note,
          category: fallback.id,
          priority: normalizePriority(t.priority),
          subtasks: subs.length > 0 ? subs : undefined,
          estimatedPomodoros: t.estimatedPomodoros,
          completedPomodoros: t.completedPomodoros,
          isCompleted: t.isCompleted,
          createdAt: t.createdAt,
          isDailyRepeat: t.isDailyRepeat,
          lastResetDateKey: t.lastResetDateKey
        });
      } else {
        updatedTasks.push(t);
      }
    }
    this.categories = remaining;
    this.tasks = updatedTasks;
    this.storage.saveCategories(this.categories);
    this.storage.saveTasks(this.tasks);
    this.schedulePrimaryMirrorSync(false, 360);
    this.haptic.tapLight();
    this.bumpDataVersion();
    this.syncWidgetsNow();
    if (migratedCount > 0) {
      this.showBanner(`已删除「${target.label}」，${migratedCount} 项任务已移至「${fallback.label}」`);
    } else {
      this.showBanner(`已删除分类「${target.label}」`);
    }
    return true;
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

  getElapsedSeconds(): number {
    return this.elapsedSeconds;
  }

  getTotalSeconds(): number {
    return this.totalSeconds;
  }

  getIsRunning(): boolean {
    return this.isRunning;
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

  getIsLongBreak(): boolean {
    return this.isLongBreak;
  }

  private getDurationForPhase(phase: TimerPhase, useLongBreak: boolean = false): number {
    if (phase === TimerPhase.BREAK) {
      return (useLongBreak ? this.settings.longBreakMinutes : this.settings.breakMinutes) * 60;
    }
    if (phase === TimerPhase.COUNT_UP) {
      return 0;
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
    this.isRunning = true;

    if (this.phase === TimerPhase.COUNT_UP) {
      this.countUpStartTimeMs = Date.now() - this.elapsedSeconds * 1000;
      this.targetEndTimeMs = 0;
    } else {
      if (this.remainingSeconds <= 0) {
        this.totalSeconds = this.getDurationForPhase(this.phase, this.isLongBreak);
        this.remainingSeconds = this.totalSeconds;
      }
      this.targetEndTimeMs = Date.now() + this.remainingSeconds * 1000;
    }

    this.haptic.tapMedium();
    this.startTickLoop();
    this.persistTimerState();
    this.pushReactiveState();
    this.syncWindowAndDndState();

    // Multi-track ambient sound plays during Focus countdown and Count-Up focus
    this.syncAmbientPlayback(false);

    // Background agent reminder applies to Countdown phases (Focus / Break)
    if (this.settings.reminderEnabled && this.phase !== TimerPhase.COUNT_UP) {
      this.scheduleReminderWithOnDemandPermission(this.remainingSeconds, this.phase, this.getActiveTaskTitle());
    }

    // HarmonyOS Live View
    if (this.settings.liveViewEnabled) {
      const displaySec = this.phase === TimerPhase.COUNT_UP ? this.elapsedSeconds : this.remainingSeconds;
      this.liveView.startOrUpdate(
        this.phase,
        displaySec,
        this.totalSeconds,
        true,
        this.getActiveTaskTitle()
      ).then(() => {
        AppStorage.setOrCreate<string>(StoreKeys.LIVE_VIEW_STATUS, this.liveView.getStatusText());
        this.bumpDataVersion();
      });
    }

    this.syncWidgetsNow();
    this.publishDistributedSnapshot();
  }

  pauseTimer(): void {
    if (!this.isRunning) {
      return;
    }
    this.reconcileClock(false);
    this.isRunning = false;
    this.targetEndTimeMs = 0;
    this.countUpStartTimeMs = 0;
    this.backgroundEnteredAtMs = 0;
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
      const displaySec = this.phase === TimerPhase.COUNT_UP ? this.elapsedSeconds : this.remainingSeconds;
      this.liveView.startOrUpdate(
        this.phase,
        displaySec,
        this.totalSeconds,
        false,
        this.getActiveTaskTitle()
      );
    }

    this.persistTimerState();
    this.pushReactiveState();
    this.syncWindowAndDndState();
    this.syncWidgetsNow();
    this.publishDistributedSnapshot();
  }

  resetTimer(): void {
    this.isRunning = false;
    this.targetEndTimeMs = 0;
    this.countUpStartTimeMs = 0;
    this.currentSessionInterruptions = 0;
    this.backgroundEnteredAtMs = 0;
    this.stopTickLoop();
    if (this.phase === TimerPhase.COUNT_UP) {
      this.elapsedSeconds = 0;
    } else {
      this.totalSeconds = this.getDurationForPhase(this.phase, this.isLongBreak);
      this.remainingSeconds = this.totalSeconds;
    }
    this.haptic.tapLight();

    if (this.settings.pauseSoundWithTimer) {
      this.audio.pauseAmbient();
    }
    this.reminder.cancelActiveReminder();
    this.liveView.stop(false, this.phase);

    this.persistTimerState();
    this.pushReactiveState();
    this.syncWindowAndDndState();
    this.syncWidgetsNow();
    this.publishDistributedSnapshot();
  }

  finishFocusEarly(): boolean {
    if (this.phase !== TimerPhase.FOCUS) {
      return false;
    }
    if (this.isRunning) {
      this.reconcileClock(false);
      // Reconcile might have just completed the full session
      if (this.phase !== TimerPhase.FOCUS) {
        return true;
      }
    }
    const elapsedSec = Math.max(0, this.totalSeconds - this.remainingSeconds);
    if (elapsedSec < 60) {
      this.showBanner('专注满 1 分钟才可提前计入统计');
      return false;
    }

    const finishedMinutes = Math.max(1, Math.round(elapsedSec / 60));
    const nowMs = Date.now();
    this.isRunning = false;
    this.targetEndTimeMs = 0;
    this.backgroundEnteredAtMs = 0;
    this.stopTickLoop();

    this.reminder.cancelActiveReminder();
    this.liveView.stop(true, TimerPhase.FOCUS);
    if (this.settings.pauseSoundWithTimer) {
      this.audio.pauseAmbient();
    }
    if (this.settings.soundEnabled) {
      this.audio.playCompletionChime();
    }
    this.haptic.celebrateCompletion();

    const outcome = this.saveCompletedFocusRecord(finishedMinutes, nowMs);
    const triggerLong = shouldTriggerLongBreak(this.getTodayPomodoros(), this.settings.longBreakEnabled);
    this.phase = TimerPhase.BREAK;
    this.isLongBreak = triggerLong;
    this.totalSeconds = this.getDurationForPhase(TimerPhase.BREAK, triggerLong);
    this.remainingSeconds = this.totalSeconds;

    if (outcome.reachedGoalToday) {
      const progress = this.getDailyGoalProgress();
      this.showBanner(triggerLong
        ? `今日目标达成（${progress.completedMinutes}/${progress.goalMinutes} 分钟），享受 ${this.settings.longBreakMinutes} 分钟长休息！`
        : `今日专注目标已达成（${progress.completedMinutes}/${progress.goalMinutes} 分钟），休息片刻吧！`);
    } else if (triggerLong) {
      this.showBanner(`已提前完成第 4 轮周期（+${finishedMinutes} 分钟），进入 ${this.settings.longBreakMinutes} 分钟长休息`);
    } else {
      this.showBanner(`已提前结算专注（+${finishedMinutes} 分钟），进入休息`);
    }

    if (this.settings.reflectionPromptEnabled) {
      this.triggerPendingReflection(outcome.record);
    }

    this.persistTimerState();
    this.pushReactiveState();
    this.bumpDataVersion();
    this.maybeCreateAutoSnapshot();
    this.syncWidgetsNow();
    this.publishDistributedSnapshot();
    this.syncWindowAndDndState();

    if (this.settings.autoStartBreak) {
      this.startTimer();
    }
    return true;
  }

  finishCountUpSession(): void {
    if (this.phase !== TimerPhase.COUNT_UP) {
      return;
    }
    if (this.isRunning) {
      this.reconcileClock(false);
    }
    if (this.elapsedSeconds < 60) {
      this.showBanner('正计时满 1 分钟才计入专注统计');
      return;
    }

    const finishedMinutes = Math.max(1, Math.round(this.elapsedSeconds / 60));
    const nowMs = Date.now();
    this.isRunning = false;
    this.countUpStartTimeMs = 0;
    this.elapsedSeconds = 0;
    this.backgroundEnteredAtMs = 0;
    this.stopTickLoop();

    if (this.settings.pauseSoundWithTimer) {
      this.audio.pauseAmbient();
    }
    this.liveView.stop(true, TimerPhase.COUNT_UP);

    if (this.settings.soundEnabled) {
      this.audio.playCompletionChime();
    }
    this.haptic.celebrateCompletion();

    const outcome = this.saveCompletedFocusRecord(finishedMinutes, nowMs);
    if (outcome.reachedGoalToday) {
      const progress = this.getDailyGoalProgress();
      this.showBanner(`今日专注目标已达成（${progress.completedMinutes}/${progress.goalMinutes} 分钟）！`);
    } else {
      this.showBanner(`正计时专注完成（+${finishedMinutes} 分钟），已计入统计`);
    }

    if (this.settings.reflectionPromptEnabled) {
      this.triggerPendingReflection(outcome.record);
    }

    this.persistTimerState();
    this.pushReactiveState();
    this.bumpDataVersion();
    this.maybeCreateAutoSnapshot();
    this.syncWindowAndDndState();
    this.syncWidgetsNow();
    this.publishDistributedSnapshot();
  }

  skipToNextPhase(): void {
    if (this.phase === TimerPhase.COUNT_UP) {
      this.finishCountUpSession();
      return;
    }
    this.isRunning = false;
    this.targetEndTimeMs = 0;
    this.currentSessionInterruptions = 0;
    this.backgroundEnteredAtMs = 0;
    this.isLongBreak = false;
    this.stopTickLoop();
    this.haptic.tapLight();
    this.reminder.cancelActiveReminder();
    this.liveView.stop(false, this.phase);
    if (this.settings.pauseSoundWithTimer) {
      this.audio.pauseAmbient();
    }

    this.phase = this.phase === TimerPhase.FOCUS ? TimerPhase.BREAK : TimerPhase.FOCUS;
    this.totalSeconds = this.getDurationForPhase(this.phase, false);
    this.remainingSeconds = this.totalSeconds;
    this.persistTimerState();
    this.pushReactiveState();
    this.syncWindowAndDndState();
    this.syncWidgetsNow();
    this.publishDistributedSnapshot();
  }

  switchPhase(nextPhase: TimerPhase): void {
    if (this.phase === nextPhase && !this.isRunning && !this.isLongBreak) {
      return;
    }
    this.isRunning = false;
    this.targetEndTimeMs = 0;
    this.countUpStartTimeMs = 0;
    this.currentSessionInterruptions = 0;
    this.backgroundEnteredAtMs = 0;
    this.isLongBreak = false;
    this.stopTickLoop();
    this.phase = nextPhase;
    if (nextPhase === TimerPhase.COUNT_UP) {
      this.elapsedSeconds = 0;
      this.totalSeconds = 0;
      this.remainingSeconds = 0;
    } else {
      this.totalSeconds = this.getDurationForPhase(nextPhase, false);
      this.remainingSeconds = this.totalSeconds;
    }
    this.haptic.tapLight();

    if (this.settings.pauseSoundWithTimer) {
      this.audio.pauseAmbient();
    }
    this.reminder.cancelActiveReminder();
    this.liveView.stop(false, this.phase);

    this.persistTimerState();
    this.pushReactiveState();
    this.syncWindowAndDndState();
    this.syncWidgetsNow();
    this.publishDistributedSnapshot();
  }

  applyQuickFocusMinutes(minutes: number): void {
    const safeMin = Math.max(1, Math.min(90, Math.round(minutes)));
    const next = cloneSettings(this.settings);
    next.focusMinutes = safeMin;
    this.settings = next;
    this.storage.saveSettings(this.settings);
    this.schedulePrimaryMirrorSync();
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
    if (this.phase === TimerPhase.COUNT_UP) {
      return;
    }
    const maxAllowedSec = 180 * 60;
    if (deltaMinutes > 0 && this.remainingSeconds >= maxAllowedSec) {
      this.showBanner('单轮倒计时最长支持延长至 180 分钟');
      return;
    }
    const deltaSec = deltaMinutes * 60;
    this.remainingSeconds = Math.max(60, Math.min(maxAllowedSec, this.remainingSeconds + deltaSec));
    this.totalSeconds = Math.max(this.remainingSeconds, Math.min(maxAllowedSec, this.totalSeconds + deltaSec));
    if (this.isRunning) {
      this.targetEndTimeMs = Date.now() + this.remainingSeconds * 1000;
      if (this.settings.reminderEnabled) {
        this.scheduleReminderWithOnDemandPermission(this.remainingSeconds, this.phase, this.getActiveTaskTitle());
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
    this.publishDistributedSnapshot();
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
    if (!this.isRunning) {
      return;
    }
    if (this.phase === TimerPhase.COUNT_UP) {
      if (this.countUpStartTimeMs <= 0) {
        return;
      }
      const nextElapsed = computeElapsedSeconds(this.countUpStartTimeMs, Date.now());
      if (nextElapsed !== this.elapsedSeconds) {
        this.elapsedSeconds = nextElapsed;
        AppStorage.setOrCreate<number>(StoreKeys.ELAPSED_SEC, this.elapsedSeconds);
        const minuteBucket = `up_${Math.floor(this.elapsedSeconds / 60)}`;
        if (minuteBucket !== this.lastWidgetSyncMinuteKey) {
          this.lastWidgetSyncMinuteKey = minuteBucket;
          this.syncWidgetsNow();
        }
      }
      return;
    }

    if (this.targetEndTimeMs <= 0) {
      return;
    }
    const diffMs = this.targetEndTimeMs - Date.now();
    const nextRemaining = computeRemainingSeconds(this.targetEndTimeMs, Date.now());
    if (nextRemaining !== this.remainingSeconds) {
      this.remainingSeconds = nextRemaining;
      AppStorage.setOrCreate<number>(StoreKeys.REMAINING_SEC, this.remainingSeconds);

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

  private saveCompletedFocusRecord(finishedMinutes: number, finishedAtMs: number): SavedFocusOutcome {
    const todayKey = getTodayDateKey();
    const prevTodayMinutes = computeTodaySummary(this.records, todayKey).minutes;
    const activeTask = this.getActiveTask();
    const interruptions = this.currentSessionInterruptions;
    this.currentSessionInterruptions = 0;

    this.reusableDate.setTime(finishedAtMs);
    const record: FocusRecord = {
      id: `rec_${finishedAtMs}_${Math.floor(Math.random() * 1000)}`,
      taskId: activeTask ? activeTask.id : '',
      taskTitle: activeTask ? activeTask.title : '自由专注',
      category: activeTask ? activeTask.category : this.getDefaultCategoryId(),
      durationMinutes: finishedMinutes,
      completedAt: finishedAtMs,
      dateKey: formatDateKey(this.reusableDate),
      moodTag: FocusMoodTag.NONE,
      reflectionNote: '',
      interruptions: interruptions
    };
    this.records.unshift(record);
    this.storage.saveRecords(this.records);

    if (activeTask) {
      const updatedTasks: FocusTask[] = [];
      for (let i = 0; i < this.tasks.length; i++) {
        const t = this.tasks[i];
        if (t.id === activeTask.id) {
          const subs = cloneSubtasks(t.subtasks);
          updatedTasks.push({
            id: t.id,
            title: t.title,
            note: t.note,
            category: t.category,
            priority: normalizePriority(t.priority),
            subtasks: subs.length > 0 ? subs : undefined,
            estimatedPomodoros: t.estimatedPomodoros,
            completedPomodoros: t.completedPomodoros + 1,
            isCompleted: t.isCompleted,
            createdAt: t.createdAt,
            isDailyRepeat: t.isDailyRepeat,
            lastResetDateKey: t.lastResetDateKey
          });
        } else {
          updatedTasks.push(t);
        }
      }
      this.tasks = updatedTasks;
      this.storage.saveTasks(this.tasks);
    }
    this.syncPrimaryMirrorNow(false);

    const newTodayMinutes = computeTodaySummary(this.records, todayKey).minutes;
    const goal = Math.max(15, this.settings.dailyGoalMinutes);
    const reachedGoalToday = prevTodayMinutes < goal && newTodayMinutes >= goal;
    return { record, reachedGoalToday };
  }

  private triggerPendingReflection(record: FocusRecord): void {
    if (this.isInImmersivePage) {
      this.deferredReflectionRecord = record;
      return;
    }
    const boundTask = record.taskId ? this.findTaskById(record.taskId) : null;
    const completableTaskId = boundTask && !boundTask.isCompleted ? boundTask.id : '';
    AppStorage.setOrCreate<string>(StoreKeys.PENDING_REFLECTION_TASK_ID, completableTaskId);
    AppStorage.setOrCreate<number>(StoreKeys.PENDING_REFLECTION_MIN, record.durationMinutes);
    AppStorage.setOrCreate<string>(StoreKeys.PENDING_REFLECTION_TITLE, record.taskTitle);
    AppStorage.setOrCreate<number>(StoreKeys.PENDING_REFLECTION_INT, record.interruptions ? record.interruptions : 0);
    AppStorage.setOrCreate<string>(StoreKeys.PENDING_REFLECTION_ID, record.id);
  }

  saveSessionReflection(recordId: string, moodTag: FocusMoodTag, note: string, markTaskCompleted: boolean = false): void {
    const trimmed = note.trim();
    let boundTaskId = '';
    const updated: FocusRecord[] = [];
    for (let i = 0; i < this.records.length; i++) {
      const r = this.records[i];
      if (r.id === recordId) {
        boundTaskId = r.taskId;
        updated.push({
          id: r.id,
          taskId: r.taskId,
          taskTitle: r.taskTitle,
          category: r.category,
          durationMinutes: r.durationMinutes,
          completedAt: r.completedAt,
          dateKey: r.dateKey,
          moodTag: moodTag,
          reflectionNote: trimmed,
          interruptions: r.interruptions
        });
      } else {
        updated.push(r);
      }
    }
    this.records = updated;
    this.storage.saveRecords(this.records);
    let actuallyCompleted = false;
    if (markTaskCompleted && boundTaskId.length > 0) {
      const targetTask = this.findTaskById(boundTaskId);
      if (targetTask && !targetTask.isCompleted) {
        this.toggleTaskCompleted(boundTaskId);
        actuallyCompleted = true;
      }
    }
    this.schedulePrimaryMirrorSync(false, 360);
    this.dismissPendingReflection();
    this.haptic.tapLight();
    this.bumpDataVersion();
    this.showBanner(actuallyCompleted ? '复盘已保存，绑定任务已归档完成' : '复盘标签已记录到统计分析');
  }

  dismissPendingReflection(): void {
    AppStorage.setOrCreate<string>(StoreKeys.PENDING_REFLECTION_ID, '');
    AppStorage.setOrCreate<string>(StoreKeys.PENDING_REFLECTION_TASK_ID, '');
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
      const outcome = this.saveCompletedFocusRecord(finishedMinutes, finishedAtMs);
      const triggerLong = shouldTriggerLongBreak(this.getTodayPomodoros(), this.settings.longBreakEnabled);
      this.phase = TimerPhase.BREAK;
      this.isLongBreak = triggerLong;
      if (outcome.reachedGoalToday) {
        const progress = this.getDailyGoalProgress();
        this.showBanner(triggerLong
          ? `今日专注目标达成（${progress.completedMinutes}/${progress.goalMinutes} 分钟），享受 ${this.settings.longBreakMinutes} 分钟长休息！`
          : `今日专注目标达成（${progress.completedMinutes}/${progress.goalMinutes} 分钟），休息片刻吧！`);
      } else if (triggerLong) {
        this.showBanner(`完成第 4 轮周期（+${finishedMinutes} 分钟），享受 ${this.settings.longBreakMinutes} 分钟长休息吧！`);
      } else {
        this.showBanner(`番茄完成（+${finishedMinutes} 分钟），休息片刻吧`);
      }
      if (withFeedback && this.settings.reflectionPromptEnabled) {
        this.triggerPendingReflection(outcome.record);
      }

      this.totalSeconds = this.getDurationForPhase(TimerPhase.BREAK, triggerLong);
      this.remainingSeconds = this.totalSeconds;
      this.persistTimerState();
      this.pushReactiveState();
      this.bumpDataVersion();
      this.maybeCreateAutoSnapshot();
      this.syncWidgetsNow();
      this.publishDistributedSnapshot();

      if (this.settings.autoStartBreak && withFeedback) {
        this.startTimer();
      }
    } else {
      this.phase = TimerPhase.FOCUS;
      this.isLongBreak = false;
      this.totalSeconds = this.getDurationForPhase(TimerPhase.FOCUS, false);
      this.remainingSeconds = this.totalSeconds;
      this.showBanner('休息结束，准备好开启下一段心流了吗？');
      this.persistTimerState();
      this.pushReactiveState();
      this.bumpDataVersion();
      this.syncWidgetsNow();
      this.publishDistributedSnapshot();

      if (this.settings.autoStartFocus && withFeedback) {
        this.startTimer();
      }
    }
    this.syncWindowAndDndState();
  }

  // --- Multi-Track Ambient Sound Mixer ---

  private syncAmbientPlayback(forcePreview: boolean): void {
    const shouldPlay = forcePreview
      || (this.isRunning && (this.phase === TimerPhase.FOCUS || this.phase === TimerPhase.COUNT_UP));
    this.audio.syncMixTracks(this.settings.soundMixTracks, shouldPlay);
  }

  getSoundMixTracks(): SoundMixTrack[] {
    return cloneMixTracks(this.settings.soundMixTracks);
  }

  getTrackVolume(soundId: AmbientSoundId): number {
    for (let i = 0; i < this.settings.soundMixTracks.length; i++) {
      if (this.settings.soundMixTracks[i].soundId === soundId) {
        return this.settings.soundMixTracks[i].volume;
      }
    }
    return 0;
  }

  getAllSoundPresets(): SoundMixPreset[] {
    return BUILTIN_SOUND_PRESETS.concat(this.settings.customSoundPresets);
  }

  private applyMixTracksInternal(nextTracks: SoundMixTrack[], previewAudio: boolean): void {
    const cleaned: SoundMixTrack[] = [];
    const noneSound = AmbientSoundId.NONE;
    for (let i = 0; i < nextTracks.length; i++) {
      const t = nextTracks[i];
      if (t.soundId !== noneSound && t.volume > 0.01) {
        cleaned.push({
          soundId: t.soundId,
          volume: Math.max(0.05, Math.min(1, t.volume))
        });
      }
    }
    const next = cloneSettings(this.settings);
    next.soundMixTracks = cleaned;
    next.selectedSound = cleaned.length > 0 ? cleaned[0].soundId : AmbientSoundId.NONE;
    next.soundVolume = cleaned.length > 0 ? cleaned[0].volume : next.soundVolume;
    this.settings = next;
    this.storage.saveSettings(this.settings);
    this.schedulePrimaryMirrorSync();
    this.pushSoundState();
    this.syncAmbientPlayback(previewAudio && cleaned.length > 0);
    this.bumpDataVersion();
  }

  toggleSoundTrack(soundId: AmbientSoundId): void {
    if (soundId === AmbientSoundId.NONE) {
      this.muteAllAmbient();
      return;
    }
    const currentVol = this.getTrackVolume(soundId);
    const nextTracks = this.settings.soundMixTracks.filter((t: SoundMixTrack) => t.soundId !== soundId);
    if (currentVol <= 0.01) {
      nextTracks.push({ soundId: soundId, volume: 0.65 });
    }
    this.haptic.tapLight();
    this.applyMixTracksInternal(nextTracks, true);
  }

  setSoundTrackVolume(soundId: AmbientSoundId, volume: number): void {
    if (soundId === AmbientSoundId.NONE) {
      return;
    }
    const nextTracks = this.settings.soundMixTracks.filter((t: SoundMixTrack) => t.soundId !== soundId);
    if (volume > 0.01) {
      nextTracks.push({
        soundId: soundId,
        volume: Math.max(0.05, Math.min(1, volume))
      });
    }
    this.applyMixTracksInternal(nextTracks, true);
  }

  applySoundPreset(preset: SoundMixPreset): void {
    this.haptic.tapLight();
    this.applyMixTracksInternal(cloneMixTracks(preset.tracks), true);
    this.showBanner(`已切换白噪音配方：${preset.name}`);
  }

  muteAllAmbient(): void {
    this.haptic.tapLight();
    this.applyMixTracksInternal([], false);
    this.audio.stopAmbient();
  }

  saveCurrentMixAsPreset(rawName: string): boolean {
    const name = rawName.trim();
    if (!name || this.settings.soundMixTracks.length === 0) {
      return false;
    }
    const next = cloneSettings(this.settings);
    const preset: SoundMixPreset = {
      id: `custom_${Date.now()}`,
      name: name,
      tracks: cloneMixTracks(this.settings.soundMixTracks),
      isCustom: true
    };
    next.customSoundPresets.unshift(preset);
    this.settings = next;
    this.storage.saveSettings(this.settings);
    this.schedulePrimaryMirrorSync(false, 360);
    this.haptic.tapLight();
    this.bumpDataVersion();
    this.showBanner(`已保存自定义配方「${name}」`);
    return true;
  }

  deleteCustomPreset(presetId: string): void {
    const target = this.settings.customSoundPresets.find((p: SoundMixPreset) => p.id === presetId);
    const next = cloneSettings(this.settings);
    next.customSoundPresets = next.customSoundPresets.filter((p: SoundMixPreset) => p.id !== presetId);
    this.settings = next;
    this.storage.saveSettings(this.settings);
    this.schedulePrimaryMirrorSync(false, 360);
    this.haptic.tapLight();
    this.bumpDataVersion();
    if (target) {
      this.showBanner(`已删除自定义配方「${target.name}」`);
    }
  }

  private pushSoundState(): void {
    const activeCount = this.settings.soundMixTracks.filter(
      (t: SoundMixTrack) => t.soundId !== AmbientSoundId.NONE && t.volume > 0.01
    ).length;
    AppStorage.setOrCreate<string>(StoreKeys.SELECTED_SOUND, this.settings.selectedSound);
    AppStorage.setOrCreate<number>(StoreKeys.SOUND_VOLUME, this.settings.soundVolume);
    AppStorage.setOrCreate<string>(StoreKeys.SOUND_MIX_LABEL, describeSoundMix(this.settings.soundMixTracks));
    AppStorage.setOrCreate<number>(StoreKeys.SOUND_ACTIVE_COUNT, activeCount);
  }

  // --- Flip-to-Focus Sensor ---

  private syncFlipFocusService(): void {
    if (this.settings.flipToFocusEnabled) {
      this.flipFocus.start(
        () => {
          AppStorage.setOrCreate<string>(StoreKeys.FLIP_STATUS, this.flipFocus.getStatusText());
          if (!this.isRunning) {
            if (this.phase === TimerPhase.BREAK) {
              this.switchPhase(TimerPhase.FOCUS);
            }
            this.startTimer();
            this.showBanner('已翻转扣放手机 · 自动开启专注');
          }
        },
        () => {
          AppStorage.setOrCreate<string>(StoreKeys.FLIP_STATUS, this.flipFocus.getStatusText());
          if (this.isRunning && (this.phase === TimerPhase.FOCUS || this.phase === TimerPhase.COUNT_UP)) {
            this.pauseTimer();
            this.showBanner('已拿起手机 · 专注自动暂停');
          }
        }
      );
    } else {
      this.flipFocus.stop();
    }
    AppStorage.setOrCreate<string>(StoreKeys.FLIP_STATUS, this.flipFocus.getStatusText());
  }

  // --- Cross-Device Distributed Sync ---

  async setDistributedSyncEnabled(enabled: boolean): Promise<void> {
    if (this.settings.distributedSyncEnabled === enabled) {
      return;
    }
    const next = cloneSettings(this.settings);
    next.distributedSyncEnabled = enabled;
    this.settings = next;
    this.storage.saveSettings(this.settings);
    this.syncPrimaryMirrorNow(false);
    // Notify UI immediately so Toggle reflects intermediate state before async permission check/revert
    this.bumpDataVersion();
    if (enabled) {
      await this.enableDistributedSyncInternal(true);
    } else {
      await this.distributedSync.disable();
      AppStorage.setOrCreate<string>(StoreKeys.DIST_SYNC_STATUS, this.distributedSync.getStatusText());
      this.showBanner('已关闭跨设备分布式同步');
    }
    this.bumpDataVersion();
  }

  private async enableDistributedSyncInternal(showFeedback: boolean): Promise<void> {
    const ok = await this.distributedSync.enable(
      this.abilityContext,
      (payload: DistributedSyncPayload) => {
        this.applyRemoteDistributedSnapshot(payload);
      },
      (statusText: string) => {
        AppStorage.setOrCreate<string>(StoreKeys.DIST_SYNC_STATUS, statusText);
        this.bumpDataVersion();
      }
    );
    AppStorage.setOrCreate<string>(StoreKeys.DIST_SYNC_STATUS, this.distributedSync.getStatusText());
    if (ok) {
      this.publishDistributedSnapshot();
      if (showFeedback) {
        this.showBanner('已开启分布式同步，同华为账号设备将实时同步计时');
      }
    } else {
      if (showFeedback) {
        const reverted = cloneSettings(this.settings);
        reverted.distributedSyncEnabled = false;
        this.settings = reverted;
        this.storage.saveSettings(this.settings);
        this.schedulePrimaryMirrorSync();
        this.showBanner(this.distributedSync.getStatusText());
      }
    }
  }

  private publishDistributedSnapshot(): void {
    if (this.isApplyingRemoteSync || !this.settings.distributedSyncEnabled) {
      return;
    }
    const now = Date.now();
    this.lastLocalPublishAt = now;
    const payload = new DistributedSyncPayload();
    payload.phase = this.phase;
    payload.isRunning = this.isRunning;
    payload.remainingSeconds = this.remainingSeconds;
    payload.elapsedSeconds = this.elapsedSeconds;
    payload.activeTaskTitle = this.getActiveTaskTitle();
    payload.todayPomodoros = this.getTodayPomodoros();
    payload.todayMinutes = this.getTodayMinutes();
    payload.updatedAt = now;
    this.distributedSync.publishState(payload);
  }

  private applyRemoteDistributedSnapshot(payload: DistributedSyncPayload): void {
    if (payload.updatedAt <= this.lastLocalPublishAt + 500) {
      return;
    }
    this.isApplyingRemoteSync = true;
    try {
      const remotePhase = normalizePhase(payload.phase);
      this.phase = remotePhase;
      this.isLongBreak = false;
      if (remotePhase === TimerPhase.COUNT_UP) {
        this.elapsedSeconds = Math.max(0, payload.elapsedSeconds);
        this.totalSeconds = 0;
        this.remainingSeconds = 0;
        this.countUpStartTimeMs = payload.isRunning ? Date.now() - this.elapsedSeconds * 1000 : 0;
        this.targetEndTimeMs = 0;
      } else {
        this.totalSeconds = Math.max(this.getDurationForPhase(remotePhase), payload.remainingSeconds);
        this.remainingSeconds = Math.max(0, payload.remainingSeconds);
        this.targetEndTimeMs = payload.isRunning ? Date.now() + this.remainingSeconds * 1000 : 0;
        this.countUpStartTimeMs = 0;
      }
      this.isRunning = payload.isRunning;
      if (this.isRunning) {
        this.startTickLoop();
        this.syncAmbientPlayback(false);
        if (this.settings.reminderEnabled && this.phase !== TimerPhase.COUNT_UP && this.remainingSeconds > 1) {
          this.scheduleReminderWithOnDemandPermission(this.remainingSeconds, this.phase, this.getActiveTaskTitle());
        }
        if (this.settings.liveViewEnabled) {
          const displaySec = this.phase === TimerPhase.COUNT_UP ? this.elapsedSeconds : this.remainingSeconds;
          this.liveView.startOrUpdate(this.phase, displaySec, this.totalSeconds, true, this.getActiveTaskTitle()).catch(() => {});
        }
      } else {
        this.stopTickLoop();
        if (this.settings.pauseSoundWithTimer) {
          this.audio.pauseAmbient();
        }
        this.reminder.cancelActiveReminder();
        if (this.settings.liveViewEnabled) {
          const displaySec = this.phase === TimerPhase.COUNT_UP ? this.elapsedSeconds : this.remainingSeconds;
          this.liveView.startOrUpdate(this.phase, displaySec, this.totalSeconds, false, this.getActiveTaskTitle()).catch(() => {});
        }
      }
      this.persistTimerState();
      this.pushReactiveState();
      this.syncWindowAndDndState();
      this.syncWidgetsNow();
      this.showBanner('已同步附近鸿蒙设备的专注计时状态');
    } finally {
      this.isApplyingRemoteSync = false;
    }
  }

  // --- Local Data Backup & Export ---

  async exportJsonBackup(): Promise<void> {
    if (this.isBackupOpRunning) {
      return;
    }
    this.isBackupOpRunning = true;
    try {
      const res = await this.backup.exportJsonBackup(
        this.abilityContext,
        this.settings,
        this.categories,
        this.tasks,
        this.records,
        this.thoughts
      );
      this.showBanner(res.message);
    } finally {
      this.isBackupOpRunning = false;
    }
  }

  async importJsonBackup(): Promise<void> {
    if (this.isBackupOpRunning) {
      return;
    }
    this.isBackupOpRunning = true;
    try {
      const res = await this.backup.importJsonBackup(this.abilityContext);
      if (!res.success || !res.archive) {
        this.showBanner(res.message);
        return;
      }
      const sanitized = sanitizeRestoredBackupArchive(res.archive, this.settings, this.categories);
      if (!sanitized) {
        this.showBanner('所选文件不是有效的番茄专注备份文件');
        return;
      }
      this.applyRestoredDataAndRefresh(
        sanitized.settings,
        sanitized.categories,
        sanitized.tasks,
        sanitized.records,
        sanitized.thoughts
      );
      this.showBanner(res.message);
    } finally {
      this.isBackupOpRunning = false;
    }
  }

  async exportCsvRecords(): Promise<void> {
    if (this.isBackupOpRunning) {
      return;
    }
    this.isBackupOpRunning = true;
    try {
      const res = await this.backup.exportCsvRecords(this.abilityContext, this.records, this.categories);
      this.showBanner(res.message);
    } finally {
      this.isBackupOpRunning = false;
    }
  }

  // --- Rolling In-App Auto Snapshots & History Rollback ---

  getSnapshots(): SnapshotEntryMeta[] {
    return this.snapshotHistory.listSnapshots(this.storage);
  }

  private pushSnapshotReactiveMeta(): void {
    const list = this.snapshotHistory.listSnapshots(this.storage);
    AppStorage.setOrCreate<number>(StoreKeys.SNAPSHOT_COUNT, list.length);
    const latestLabel = list.length > 0 ? `${list[0].dateKey} ${list[0].timeLabel}` : '';
    AppStorage.setOrCreate<string>(StoreKeys.LAST_SNAPSHOT_TIME, latestLabel);
  }

  maybeCreateAutoSnapshot(): boolean {
    const freq = this.settings.autoSnapshotFrequency;
    if (freq === AutoSnapshotFrequency.OFF) {
      return false;
    }
    const existing = this.snapshotHistory.listSnapshots(this.storage);
    this.reusableDate.setTime(Date.now());
    if (!shouldCreateAutoSnapshot(freq, existing, this.reusableDate)) {
      return false;
    }
    // Avoid noisy empty auto-snapshots on fresh installs before any user data exists
    const hasUserContent = this.tasks.length > 0 || this.records.length > 0
      || this.thoughts.length > 0 || this.categories.length !== 5;
    if (!hasUserContent) {
      return false;
    }
    this.snapshotHistory.createSnapshot(
      this.storage,
      this.settings,
      this.categories,
      this.tasks,
      this.records,
      SNAPSHOT_TRIGGER_AUTO,
      this.settings.autoSnapshotMaxKeep,
      this.thoughts
    );
    this.pushSnapshotReactiveMeta();
    this.bumpDataVersion();
    return true;
  }

  createManualSnapshot(): SnapshotEntryMeta {
    const meta = this.snapshotHistory.createSnapshot(
      this.storage,
      this.settings,
      this.categories,
      this.tasks,
      this.records,
      SNAPSHOT_TRIGGER_MANUAL,
      this.settings.autoSnapshotMaxKeep,
      this.thoughts
    );
    this.haptic.tapLight();
    this.pushSnapshotReactiveMeta();
    this.bumpDataVersion();
    this.showBanner(`已保存本地快照（${meta.taskCount} 任务 · ${meta.recordCount} 条记录）`);
    return meta;
  }

  setAutoSnapshotFrequency(freq: AutoSnapshotFrequency): boolean {
    if (this.settings.autoSnapshotFrequency === freq) {
      return false;
    }
    const next = cloneSettings(this.settings);
    next.autoSnapshotFrequency = freq;
    this.updateSettings(next);
    if (freq !== AutoSnapshotFrequency.OFF) {
      return this.maybeCreateAutoSnapshot();
    }
    return false;
  }

  restoreFromSnapshot(snapshotId: string): boolean {
    const list = this.snapshotHistory.listSnapshots(this.storage);
    const target = list.find((s: SnapshotEntryMeta) => s.id === snapshotId);
    if (!target) {
      this.showBanner('未找到该历史快照');
      return false;
    }
    const rawArchive = this.snapshotHistory.readSnapshotArchive(target.fileName);
    if (!rawArchive) {
      this.showBanner('快照文件已损坏或不可读');
      return false;
    }
    const sanitized = sanitizeRestoredBackupArchive(rawArchive, this.settings, this.categories);
    if (!sanitized) {
      this.showBanner('快照内容格式校验失败');
      return false;
    }
    this.applyRestoredDataAndRefresh(
      sanitized.settings,
      sanitized.categories,
      sanitized.tasks,
      sanitized.records,
      sanitized.thoughts
    );
    this.haptic.tapMedium();
    this.showBanner(`已回滚至 ${target.dateKey} ${target.timeLabel} 快照`);
    return true;
  }

  deleteSnapshot(snapshotId: string): void {
    this.snapshotHistory.deleteSnapshot(this.storage, snapshotId);
    this.haptic.tapLight();
    this.pushSnapshotReactiveMeta();
    this.bumpDataVersion();
  }

  // --- Mid-Focus Quick Thought Capture Inbox ---

  getThoughts(): FocusThoughtItem[] {
    return cloneThoughts(this.thoughts);
  }

  addThought(rawContent: string): FocusThoughtItem | null {
    const trimmed = rawContent.trim();
    if (!trimmed) {
      return null;
    }
    const content = trimmed.length > 120 ? trimmed.substring(0, 120) : trimmed;
    const item: FocusThoughtItem = {
      id: `thought_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
      content: content,
      createdAt: Date.now(),
      taskId: this.activeTaskId || undefined
    };
    this.thoughts = [item].concat(this.thoughts).slice(0, 50);
    this.storage.saveThoughts(this.thoughts);
    this.schedulePrimaryMirrorSync();
    this.haptic.tapLight();
    AppStorage.setOrCreate<number>(StoreKeys.THOUGHT_COUNT, this.thoughts.length);
    this.bumpDataVersion();
    this.showBanner('已暂存闪念，专注结束后可一键转为任务');
    return item;
  }

  dismissThought(thoughtId: string): void {
    const before = this.thoughts.length;
    this.thoughts = this.thoughts.filter((item: FocusThoughtItem) => item.id !== thoughtId);
    if (this.thoughts.length === before) {
      return;
    }
    this.storage.saveThoughts(this.thoughts);
    this.schedulePrimaryMirrorSync(true, 360);
    this.haptic.tapLight();
    AppStorage.setOrCreate<number>(StoreKeys.THOUGHT_COUNT, this.thoughts.length);
    this.bumpDataVersion();
  }

  convertThoughtToTask(thoughtId: string): boolean {
    const target = this.thoughts.find((item: FocusThoughtItem) => item.id === thoughtId);
    if (!target) {
      return false;
    }
    const title = target.content.length > 60 ? target.content.substring(0, 60) : target.content;
    const note = target.content.length > 60 ? target.content : '来自专注闪念暂存箱';
    this.addTask(title, note, this.getDefaultCategoryId(), 1, false, TaskPriority.MEDIUM);
    this.thoughts = this.thoughts.filter((item: FocusThoughtItem) => item.id !== thoughtId);
    this.storage.saveThoughts(this.thoughts);
    this.schedulePrimaryMirrorSync(true, 360);
    AppStorage.setOrCreate<number>(StoreKeys.THOUGHT_COUNT, this.thoughts.length);
    this.bumpDataVersion();
    this.showBanner(`已将「${title}」转为待办任务`);
    return true;
  }

  clearAllThoughts(): void {
    if (this.thoughts.length === 0) {
      return;
    }
    this.thoughts = [];
    this.storage.saveThoughts([]);
    this.schedulePrimaryMirrorSync(true, 360);
    this.haptic.tapLight();
    AppStorage.setOrCreate<number>(StoreKeys.THOUGHT_COUNT, 0);
    this.bumpDataVersion();
    this.showBanner('闪念箱已清空');
  }

  // --- Task Management ---

  private syncRunningTaskMetadata(): void {
    if (!this.isRunning) {
      return;
    }
    if (this.settings.reminderEnabled && this.phase !== TimerPhase.COUNT_UP && this.remainingSeconds > 1) {
      this.scheduleReminderWithOnDemandPermission(this.remainingSeconds, this.phase, this.getActiveTaskTitle());
    }
    if (this.settings.liveViewEnabled) {
      const displaySec = this.phase === TimerPhase.COUNT_UP ? this.elapsedSeconds : this.remainingSeconds;
      this.liveView.startOrUpdate(
        this.phase,
        displaySec,
        this.totalSeconds,
        true,
        this.getActiveTaskTitle()
      ).catch(() => {});
    }
    this.publishDistributedSnapshot();
  }

  selectActiveTask(taskId: string): void {
    this.activeTaskId = taskId;
    this.haptic.tapLight();
    this.persistTimerState();
    this.pushReactiveState();
    this.syncRunningTaskMetadata();
    this.syncWidgetsNow();
  }

  startFocusForTask(taskId: string): void {
    this.activeTaskId = taskId;
    if (this.phase === TimerPhase.BREAK) {
      this.switchPhase(TimerPhase.FOCUS);
    } else {
      this.persistTimerState();
      this.pushReactiveState();
    }
    AppStorage.setOrCreate<number>(StoreKeys.REQUESTED_TAB, 0);
    if (!this.isRunning) {
      this.startTimer();
    } else {
      this.syncRunningTaskMetadata();
      this.syncWidgetsNow();
    }
  }

  addTask(
    title: string,
    note: string,
    category: string,
    estimatedPomodoros: number,
    isDailyRepeat: boolean = false,
    priority: TaskPriority = TaskPriority.MEDIUM,
    subtasks?: TaskSubtask[]
  ): void {
    const trimmed = title.trim();
    if (!trimmed) {
      return;
    }
    const cleanedSubs = sanitizeSubtasks(subtasks);
    const task: FocusTask = {
      id: `task_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
      title: trimmed,
      note: note.trim(),
      category: normalizeCategory(category, this.categories),
      priority: normalizePriority(priority),
      subtasks: cleanedSubs.length > 0 ? cleanedSubs : undefined,
      estimatedPomodoros: Math.max(1, Math.min(16, Math.round(estimatedPomodoros))),
      completedPomodoros: 0,
      isCompleted: false,
      createdAt: Date.now(),
      isDailyRepeat: isDailyRepeat,
      lastResetDateKey: getTodayDateKey()
    };
    this.tasks.unshift(task);
    // Only auto-bind newly added task when idle; never hijack an active free-focus session
    if (!this.activeTaskId && !this.isRunning) {
      this.activeTaskId = task.id;
    }
    this.storage.saveTasks(this.tasks);
    this.schedulePrimaryMirrorSync(false, 360);
    this.haptic.tapLight();
    this.pushReactiveState();
    this.bumpDataVersion();
    this.maybeCreateAutoSnapshot();
    this.syncWidgetsNow();
  }

  updateTask(
    taskId: string,
    title: string,
    note: string,
    category: string,
    estimatedPomodoros: number,
    isDailyRepeat: boolean = false,
    priority: TaskPriority = TaskPriority.MEDIUM,
    subtasks?: TaskSubtask[]
  ): void {
    const trimmed = title.trim();
    if (!trimmed) {
      return;
    }
    const hasSubtasksArg = subtasks !== undefined;
    const sanitizedSubs = hasSubtasksArg ? sanitizeSubtasks(subtasks) : [];
    const updated: FocusTask[] = [];
    for (let i = 0; i < this.tasks.length; i++) {
      const t = this.tasks[i];
      if (t.id === taskId) {
        const finalSubs = hasSubtasksArg ? sanitizedSubs : cloneSubtasks(t.subtasks);
        updated.push({
          id: t.id,
          title: trimmed,
          note: note.trim(),
          category: normalizeCategory(category, this.categories),
          priority: normalizePriority(priority),
          subtasks: finalSubs.length > 0 ? finalSubs : undefined,
          estimatedPomodoros: Math.max(1, Math.min(16, Math.round(estimatedPomodoros))),
          completedPomodoros: t.completedPomodoros,
          isCompleted: t.isCompleted,
          createdAt: t.createdAt,
          isDailyRepeat: isDailyRepeat,
          lastResetDateKey: t.lastResetDateKey || getTodayDateKey()
        });
      } else {
        updated.push(t);
      }
    }
    this.tasks = updated;
    this.storage.saveTasks(this.tasks);
    this.schedulePrimaryMirrorSync(false, 360);
    this.pushReactiveState();
    this.bumpDataVersion();
    if (this.activeTaskId === taskId) {
      this.syncRunningTaskMetadata();
    }
    this.syncWidgetsNow();
  }

  toggleTaskSubtask(taskId: string, subtaskId: string): boolean {
    let found = false;
    let justCompletedAll = false;
    const updated: FocusTask[] = [];
    for (let i = 0; i < this.tasks.length; i++) {
      const t = this.tasks[i];
      if (t.id === taskId && t.subtasks && t.subtasks.length > 0) {
        const prevProgress = computeSubtaskProgress(t.subtasks);
        const nextSubs: TaskSubtask[] = [];
        for (let j = 0; j < t.subtasks.length; j++) {
          const s = t.subtasks[j];
          if (s.id === subtaskId) {
            found = true;
            nextSubs.push({
              id: s.id,
              title: s.title,
              done: !s.done
            });
          } else {
            nextSubs.push({
              id: s.id,
              title: s.title,
              done: s.done
            });
          }
        }
        const nextProgress = computeSubtaskProgress(nextSubs);
        if (!prevProgress.allDone && nextProgress.allDone) {
          justCompletedAll = true;
        }
        updated.push({
          id: t.id,
          title: t.title,
          note: t.note,
          category: t.category,
          priority: normalizePriority(t.priority),
          subtasks: nextSubs,
          estimatedPomodoros: t.estimatedPomodoros,
          completedPomodoros: t.completedPomodoros,
          isCompleted: t.isCompleted,
          createdAt: t.createdAt,
          isDailyRepeat: t.isDailyRepeat,
          lastResetDateKey: t.lastResetDateKey
        });
      } else {
        updated.push(t);
      }
    }
    if (!found) {
      return false;
    }
    this.tasks = updated;
    this.storage.saveTasks(this.tasks);
    this.schedulePrimaryMirrorSync(false, 360);
    this.haptic.tapLight();
    this.bumpDataVersion();
    if (justCompletedAll) {
      this.showBanner('任务子步骤已全部勾选完成！');
    }
    return true;
  }

  toggleTaskCompleted(taskId: string): void {
    let becameCompleted = false;
    const updated: FocusTask[] = [];
    for (let i = 0; i < this.tasks.length; i++) {
      const t = this.tasks[i];
      if (t.id === taskId) {
        const nextCompleted = !t.isCompleted;
        becameCompleted = nextCompleted;
        const subs = cloneSubtasks(t.subtasks);
        updated.push({
          id: t.id,
          title: t.title,
          note: t.note,
          category: t.category,
          priority: normalizePriority(t.priority),
          subtasks: subs.length > 0 ? subs : undefined,
          estimatedPomodoros: t.estimatedPomodoros,
          completedPomodoros: t.completedPomodoros,
          isCompleted: nextCompleted,
          createdAt: t.createdAt,
          isDailyRepeat: t.isDailyRepeat,
          lastResetDateKey: t.lastResetDateKey
        });
      } else {
        updated.push(t);
      }
    }
    this.tasks = updated;
    let activeChanged = false;
    if (becameCompleted && this.activeTaskId === taskId) {
      const nextOpen = sortTasksByPriority(this.tasks).find((t: FocusTask) => !t.isCompleted);
      this.activeTaskId = nextOpen ? nextOpen.id : '';
      activeChanged = true;
    }
    this.storage.saveTasks(this.tasks);
    this.schedulePrimaryMirrorSync(false, 360);
    if (activeChanged) {
      this.persistTimerState();
      this.pushReactiveState();
    }
    this.haptic.tapLight();
    this.bumpDataVersion();
    if (activeChanged) {
      this.syncRunningTaskMetadata();
      this.syncWidgetsNow();
    }
  }

  deleteTask(taskId: string): void {
    const deletedActive = this.activeTaskId === taskId;
    this.tasks = this.tasks.filter((t: FocusTask) => t.id !== taskId);
    if (deletedActive) {
      const nextOpen = sortTasksByPriority(this.tasks).find((t: FocusTask) => !t.isCompleted);
      this.activeTaskId = nextOpen ? nextOpen.id : '';
    }
    this.storage.saveTasks(this.tasks);
    this.schedulePrimaryMirrorSync(true, 360);
    this.haptic.tapLight();
    this.pushReactiveState();
    this.bumpDataVersion();
    if (deletedActive) {
      this.syncRunningTaskMetadata();
    }
    this.syncWidgetsNow();
  }

  // --- Settings ---

  updateSettings(nextSettings: TimerSettings): void {
    const prevFocus = this.settings.focusMinutes;
    const prevBreak = this.settings.breakMinutes;
    const prevLongBreak = this.settings.longBreakMinutes;
    const prevFlip = this.settings.flipToFocusEnabled;
    const prevReminder = this.settings.reminderEnabled;
    const prevLiveView = this.settings.liveViewEnabled;
    const prevPauseSound = this.settings.pauseSoundWithTimer;

    this.settings = cloneSettings(nextSettings);
    this.storage.saveSettings(this.settings);
    this.schedulePrimaryMirrorSync();
    this.haptic.setEnabled(this.settings.vibrationEnabled);

    if (!this.isRunning) {
      if (this.phase === TimerPhase.FOCUS && prevFocus !== this.settings.focusMinutes) {
        this.totalSeconds = this.settings.focusMinutes * 60;
        this.remainingSeconds = this.totalSeconds;
      } else if (this.phase === TimerPhase.BREAK) {
        if (this.isLongBreak && !this.settings.longBreakEnabled) {
          this.isLongBreak = false;
          this.totalSeconds = this.settings.breakMinutes * 60;
          this.remainingSeconds = this.totalSeconds;
        } else if (this.isLongBreak && prevLongBreak !== this.settings.longBreakMinutes) {
          this.totalSeconds = this.settings.longBreakMinutes * 60;
          this.remainingSeconds = this.totalSeconds;
        } else if (!this.isLongBreak && prevBreak !== this.settings.breakMinutes) {
          this.totalSeconds = this.settings.breakMinutes * 60;
          this.remainingSeconds = this.totalSeconds;
        }
      }
      this.persistTimerState();
      if (!prevPauseSound && this.settings.pauseSoundWithTimer) {
        this.audio.pauseAmbient();
      }
    }

    if (!this.settings.reminderEnabled) {
      this.reminder.cancelActiveReminder();
    } else if (!prevReminder && this.abilityContext) {
      // User explicitly enabled background countdown reminder -> request notification permission on demand
      this.reminder.ensureNotificationPermission(this.abilityContext, true).then(() => {
        if (this.isRunning && this.phase !== TimerPhase.COUNT_UP && this.remainingSeconds > 1) {
          return this.reminder.scheduleTimerReminder(this.remainingSeconds, this.phase, this.getActiveTaskTitle());
        }
        return undefined;
      }).then(() => {
        AppStorage.setOrCreate<string>(StoreKeys.REMINDER_STATUS, this.reminder.getStatusText());
        this.bumpDataVersion();
      }).catch(() => {});
    }
    if (!this.settings.liveViewEnabled) {
      this.liveView.stop(false, this.phase);
    } else if (!prevLiveView && this.isRunning) {
      const displaySec = this.phase === TimerPhase.COUNT_UP ? this.elapsedSeconds : this.remainingSeconds;
      this.liveView.startOrUpdate(this.phase, displaySec, this.totalSeconds, true, this.getActiveTaskTitle()).then(() => {
        AppStorage.setOrCreate<string>(StoreKeys.LIVE_VIEW_STATUS, this.liveView.getStatusText());
        this.bumpDataVersion();
      }).catch(() => {});
    }
    if (prevFlip !== this.settings.flipToFocusEnabled) {
      this.syncFlipFocusService();
    }

    this.syncWindowAndDndState();
    this.pushReactiveState();
    this.bumpDataVersion();
    this.syncWidgetsNow();
  }

  resetSettingsToDefault(): void {
    const defaults = createDefaultSettings();
    this.updateSettings(defaults);
    this.syncPrimaryMirrorNow(false);
    this.audio.stopAmbient();
    this.distributedSync.disable().then(() => {
      AppStorage.setOrCreate<string>(StoreKeys.DIST_SYNC_STATUS, this.distributedSync.getStatusText());
      this.bumpDataVersion();
    }).catch(() => {});
    AppStorage.setOrCreate<string>(StoreKeys.DIST_SYNC_STATUS, this.distributedSync.getStatusText());
    this.showBanner('已恢复默认专注配置');
  }

  clearAllRecords(): void {
    this.records = [];
    this.deferredReflectionRecord = null;
    this.dismissPendingReflection();
    this.storage.saveRecords([]);
    this.syncPrimaryMirrorNow(true);
    this.pushReactiveState();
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

  getDailyGoalProgress(): DailyGoalProgress {
    return computeDailyGoalProgress(this.getTodayMinutes(), this.settings.dailyGoalMinutes);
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

  getWeekOverWeekSummary(): WeekComparisonSummary {
    return computeWeekOverWeekSummary(this.records, new Date());
  }

  getRangeStats(dayCount: number): DailyStat[] {
    return computeRangeStats(this.records, new Date(), dayCount);
  }

  getHeatmapCells(weeks: number = 12): HeatmapCell[] {
    return computeHeatmapCells(this.records, new Date(), weeks);
  }

  getCategoryStats(): CategoryStat[] {
    return computeCategoryStats(this.records, this.categories);
  }

  getQualitySummary(): QualitySummary {
    return computeQualitySummary(this.records);
  }

  getTimeOfDaySummary(): TimeOfDaySummary {
    return computeTimeOfDayDistribution(this.records);
  }

  getFocusBadges(): FocusBadgeItem[] {
    return computeFocusBadges(
      this.records,
      this.getCurrentStreakDays(),
      this.settings.dailyGoalMinutes,
      this.getTodayMinutes()
    );
  }

  getTaskPlanSummary(): TaskPlanSummary {
    return computeTaskPlanSummary(this.tasks, this.settings.focusMinutes);
  }

  getSortedTasks(): FocusTask[] {
    return sortTasksByPriority(this.tasks);
  }

  updateFocusRecord(
    recordId: string,
    durationMinutes: number,
    category: string,
    moodTag: FocusMoodTag,
    note: string
  ): boolean {
    const safeDuration = Math.max(1, Math.min(180, Math.round(durationMinutes)));
    const safeCat = normalizeCategory(category, this.categories);
    const trimmedNote = note.trim();
    let found = false;
    const updated: FocusRecord[] = [];
    for (let i = 0; i < this.records.length; i++) {
      const r = this.records[i];
      if (r.id === recordId) {
        found = true;
        updated.push({
          id: r.id,
          taskId: r.taskId,
          taskTitle: r.taskTitle,
          category: safeCat,
          durationMinutes: safeDuration,
          completedAt: r.completedAt,
          dateKey: r.dateKey,
          moodTag: moodTag,
          reflectionNote: trimmedNote,
          interruptions: r.interruptions
        });
      } else {
        updated.push(r);
      }
    }
    if (!found) {
      return false;
    }
    this.records = updated;
    this.storage.saveRecords(this.records);
    this.schedulePrimaryMirrorSync(false, 360);
    this.haptic.tapLight();
    this.bumpDataVersion();
    this.syncWidgetsNow();
    this.showBanner('专注记录已更新');
    return true;
  }

  deleteFocusRecord(recordId: string): boolean {
    const target = this.records.find((r: FocusRecord) => r.id === recordId);
    if (!target) {
      return false;
    }
    this.records = this.records.filter((r: FocusRecord) => r.id !== recordId);
    this.storage.saveRecords(this.records);

    if (target.taskId && target.taskId.length > 0) {
      let taskUpdated = false;
      const updatedTasks: FocusTask[] = [];
      for (let i = 0; i < this.tasks.length; i++) {
        const t = this.tasks[i];
        if (t.id === target.taskId && t.completedPomodoros > 0) {
          taskUpdated = true;
          const subs = cloneSubtasks(t.subtasks);
          updatedTasks.push({
            id: t.id,
            title: t.title,
            note: t.note,
            category: t.category,
            priority: normalizePriority(t.priority),
            subtasks: subs.length > 0 ? subs : undefined,
            estimatedPomodoros: t.estimatedPomodoros,
            completedPomodoros: Math.max(0, t.completedPomodoros - 1),
            isCompleted: t.isCompleted,
            createdAt: t.createdAt,
            isDailyRepeat: t.isDailyRepeat,
            lastResetDateKey: t.lastResetDateKey
          });
        } else {
          updatedTasks.push(t);
        }
      }
      if (taskUpdated) {
        this.tasks = updatedTasks;
        this.storage.saveTasks(this.tasks);
      }
    }

    const pendingId = AppStorage.get<string>(StoreKeys.PENDING_REFLECTION_ID) ?? '';
    if (pendingId === recordId) {
      this.dismissPendingReflection();
    }
    if (this.deferredReflectionRecord && this.deferredReflectionRecord.id === recordId) {
      this.deferredReflectionRecord = null;
    }

    this.schedulePrimaryMirrorSync(true, 360);
    this.haptic.tapLight();
    this.bumpDataVersion();
    this.syncWidgetsNow();
    this.showBanner('已删除该条专注记录');
    return true;
  }

  addManualFocusRecord(
    taskId: string,
    category: string,
    durationMinutes: number,
    moodTag: FocusMoodTag,
    note: string
  ): FocusRecord | null {
    const safeDuration = Math.max(5, Math.min(180, Math.round(durationMinutes)));
    const nowMs = Date.now();
    const todayKey = getTodayDateKey();
    const prevTodayMinutes = computeTodaySummary(this.records, todayKey).minutes;
    const boundTask = taskId ? this.findTaskById(taskId) : null;
    const resolvedCategory = boundTask
      ? boundTask.category
      : normalizeCategory(category, this.categories);
    const trimmedNote = note.trim();

    this.reusableDate.setTime(nowMs);
    const record: FocusRecord = {
      id: `rec_manual_${nowMs}_${Math.floor(Math.random() * 1000)}`,
      taskId: boundTask ? boundTask.id : '',
      taskTitle: boundTask ? boundTask.title : '离线补录专注',
      category: resolvedCategory,
      durationMinutes: safeDuration,
      completedAt: nowMs,
      dateKey: formatDateKey(this.reusableDate),
      moodTag: moodTag,
      reflectionNote: trimmedNote,
      interruptions: 0
    };
    this.records.unshift(record);
    this.storage.saveRecords(this.records);

    if (boundTask) {
      const updatedTasks: FocusTask[] = [];
      for (let i = 0; i < this.tasks.length; i++) {
        const t = this.tasks[i];
        if (t.id === boundTask.id) {
          const subs = cloneSubtasks(t.subtasks);
          updatedTasks.push({
            id: t.id,
            title: t.title,
            note: t.note,
            category: t.category,
            priority: normalizePriority(t.priority),
            subtasks: subs.length > 0 ? subs : undefined,
            estimatedPomodoros: t.estimatedPomodoros,
            completedPomodoros: t.completedPomodoros + 1,
            isCompleted: t.isCompleted,
            createdAt: t.createdAt,
            isDailyRepeat: t.isDailyRepeat,
            lastResetDateKey: t.lastResetDateKey
          });
        } else {
          updatedTasks.push(t);
        }
      }
      this.tasks = updatedTasks;
      this.storage.saveTasks(this.tasks);
    }

    this.schedulePrimaryMirrorSync(false, 360);
    this.haptic.tapMedium();
    this.pushReactiveState();
    this.bumpDataVersion();
    this.maybeCreateAutoSnapshot();
    this.syncWidgetsNow();

    const newTodayMinutes = computeTodaySummary(this.records, todayKey).minutes;
    const goal = Math.max(15, this.settings.dailyGoalMinutes);
    if (prevTodayMinutes < goal && newTodayMinutes >= goal) {
      this.showBanner(`已补录 ${safeDuration} 分钟并达成今日专注目标！`);
    } else {
      this.showBanner(`已补录 ${safeDuration} 分钟离线专注至统计`);
    }
    return record;
  }

  // --- Desktop Widget Sync ---

  buildWidgetPayload(): WidgetPayload {
    const isCountUp = this.phase === TimerPhase.COUNT_UP;
    const displaySeconds = isCountUp ? this.elapsedSeconds : this.remainingSeconds;
    const percent = isCountUp
      ? Math.min(100, Math.round(((this.elapsedSeconds % 60) / 60) * 100))
      : (this.totalSeconds > 0
        ? Math.min(100, Math.max(0, Math.round(((this.totalSeconds - this.remainingSeconds) / this.totalSeconds) * 100)))
        : 0);
    const phaseText = this.phase === TimerPhase.BREAK && this.isLongBreak ? '长休息中' : getPhaseLabel(this.phase);
    const label = this.isRunning
      ? phaseText
      : (this.phase === TimerPhase.FOCUS ? '准备专注' : phaseText);
    return {
      phase: this.phase,
      phaseLabel: label,
      timeText: formatSeconds(displaySeconds),
      progressPercent: percent,
      isRunning: this.isRunning,
      activeTaskTitle: this.getActiveTaskTitle() || '自由专注',
      todayPomodoros: this.getTodayPomodoros(),
      todayMinutes: this.getTodayMinutes(),
      accentHex: getPhaseFillHex(this.phase),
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

  private scheduleReminderWithOnDemandPermission(seconds: number, phase: TimerPhase, taskTitle: string): void {
    this.reminder.ensureNotificationPermission(this.abilityContext, false).then(() => {
      return this.reminder.scheduleTimerReminder(seconds, phase, taskTitle);
    }).then(() => {
      AppStorage.setOrCreate<string>(StoreKeys.REMINDER_STATUS, this.reminder.getStatusText());
      this.bumpDataVersion();
    }).catch(() => {});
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
      this.immersiveLandscape,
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
      isLongBreak: this.isLongBreak,
      remainingSeconds: this.remainingSeconds,
      totalSeconds: this.totalSeconds,
      targetEndTimeMs: this.targetEndTimeMs,
      elapsedSeconds: this.elapsedSeconds,
      countUpStartTimeMs: this.countUpStartTimeMs,
      activeTaskId: this.activeTaskId
    };
    this.storage.saveTimerState(state);
  }

  private pushReactiveState(): void {
    AppStorage.setOrCreate<string>(StoreKeys.PHASE, this.phase);
    AppStorage.setOrCreate<boolean>(StoreKeys.RUNNING, this.isRunning);
    AppStorage.setOrCreate<boolean>(StoreKeys.IS_LONG_BREAK, this.isLongBreak);
    AppStorage.setOrCreate<number>(StoreKeys.REMAINING_SEC, this.remainingSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.TOTAL_SEC, this.totalSeconds);
    AppStorage.setOrCreate<number>(StoreKeys.ELAPSED_SEC, this.elapsedSeconds);
    AppStorage.setOrCreate<string>(StoreKeys.ACTIVE_TASK_ID, this.activeTaskId);
    AppStorage.setOrCreate<string>(StoreKeys.ACTIVE_TASK_TITLE, this.getActiveTaskTitle());
    AppStorage.setOrCreate<number>(StoreKeys.THOUGHT_COUNT, this.thoughts.length);
    this.pushSoundState();
    AppStorage.setOrCreate<number>(StoreKeys.DAILY_GOAL_MIN, this.settings.dailyGoalMinutes);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_ENABLED, this.settings.dndEnabled);
    AppStorage.setOrCreate<boolean>(StoreKeys.DND_ACTIVE, shouldActivateDnd(this.settings, this.phase, this.isRunning));
    AppStorage.setOrCreate<boolean>(StoreKeys.LANDSCAPE_ENABLED, this.settings.landscapeClockEnabled);
    AppStorage.setOrCreate<string>(StoreKeys.LANDSCAPE_STYLE, this.settings.landscapeClockStyle);
    AppStorage.setOrCreate<string>(StoreKeys.FLIP_STATUS, this.flipFocus.getStatusText());
    AppStorage.setOrCreate<string>(StoreKeys.DIST_SYNC_STATUS, this.distributedSync.getStatusText());
    AppStorage.setOrCreate<string>(StoreKeys.CLOUD_BACKUP_INFO, this.buildCloudBackupStatusText());
    AppStorage.setOrCreate<string>(StoreKeys.DATA_PROTECTION_INFO, this.buildDataProtectionStatusText());
    AppStorage.setOrCreate<string>(StoreKeys.APP_VERSION_LABEL, `v${this.storage.getCurrentAppVersion().versionName}`);
    this.pushSnapshotReactiveMeta();
  }

  private bumpDataVersion(): void {
    this.dataVersion += 1;
    AppStorage.setOrCreate<number>(StoreKeys.DATA_VERSION, this.dataVersion);
  }

  async destroy(): Promise<void> {
    this.stopTickLoop();
    this.dismissBanner();
    if (this.mirrorSyncTimerId !== -1) {
      clearTimeout(this.mirrorSyncTimerId);
      this.mirrorSyncTimerId = -1;
    }
    this.persistTimerState();
    if (this.hasPendingMirrorSync) {
      this.syncPrimaryMirrorNow(false);
    }
    await this.storage.flushNow();
    this.haptic.release();
    this.flipFocus.stop();
    await this.distributedSync.disable();
    this.dnd.release();
    await this.audio.releaseAll();
  }
}
