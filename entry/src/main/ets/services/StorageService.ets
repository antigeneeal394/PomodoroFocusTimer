import { preferences } from '@kit.ArkData';
import { bundleManager, common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import BuildProfile from 'BuildProfile';
import {
  AmbientSoundId,
  AppVersionInfo,
  AutoSnapshotFrequency,
  BackupArchive,
  CategoryMeta,
  cloneMixTracks,
  clonePresets,
  createDefaultCategories,
  createDefaultSettings,
  FocusRecord,
  FocusTask,
  FocusThoughtItem,
  LandscapeClockMode,
  LandscapeClockStyle,
  normalizeAutoSnapshotFrequency,
  normalizeClockStyle,
  normalizePhase,
  PersistedTimerState,
  ResilientParseResult,
  SnapshotEntryMeta,
  SoundMixPreset,
  SoundMixTrack,
  TimerPhase,
  TimerSettings,
  WidgetPayload
} from '../model/PomodoroModels';
import {
  buildCleanBackupArchive,
  resilientParseCategories,
  resilientParseRecords,
  resilientParseTasks,
  resilientParseThoughts,
  SanitizedBackupData,
  sanitizeRestoredBackupArchive
} from '../model/PomodoroAnalytics';
import {
  ensureDirectorySafe,
  readFileUtf8Safe,
  writeFileAtomically
} from '../utils/SafeFileUtils';

const DOMAIN = 0x0001;
const TAG = 'StorageService';

export const PREF_STORE_NAME = 'pomodoro_focus_store';
const KEY_SETTINGS = 'timer_settings_v3';
const KEY_SETTINGS_LEGACY_V2 = 'timer_settings_v2';
const KEY_SETTINGS_LEGACY_V1 = 'timer_settings_v1';
const KEY_TASKS = 'focus_tasks_v1';
const KEY_CATEGORIES = 'task_categories_v1';
const KEY_RECORDS = 'focus_records_v1';
const KEY_THOUGHTS = 'focus_thoughts_v1';
const KEY_TIMER_STATE = 'timer_state_v2';
const KEY_TIMER_STATE_LEGACY_V1 = 'timer_state_v1';
const KEY_FORM_IDS = 'widget_form_ids_v1';
const KEY_WIDGET_PAYLOAD = 'widget_payload_v1';
const KEY_CLOUD_BACKUP_AT = 'cloud_backup_last_at_v1';
const KEY_CLOUD_RESTORE_AT = 'cloud_restore_last_at_v1';
const KEY_SNAPSHOT_INDEX = 'auto_snapshot_index_v1';
const KEY_DATA_SCHEMA_VER = 'data_schema_version_v1';
const KEY_APP_VERSION_CODE = 'last_app_version_code_v1';
const KEY_APP_VERSION_NAME = 'last_app_version_name_v1';
const KEY_LAST_MIGRATED_AT = 'last_migrated_at_v1';

const MIRROR_SUBDIR = 'backup_snapshot';
const PRIMARY_MIRROR_FILE = 'pomodoro_primary_mirror.json';
const CLOUD_SNAPSHOT_FILE = 'pomodoro_cloud_snapshot.json';
const HISTORY_SUBDIR = 'backup_snapshot/history';
const WIDGET_STATE_SUBDIR = 'widget_state';
const WIDGET_FORM_IDS_FILE = 'form_ids.json';
const WIDGET_PAYLOAD_FILE = 'widget_payload.json';

export interface SettingsLoadOutcome {
  settings: TimerSettings;
  corrupted: boolean;
  migratedFromLegacyKey: boolean;
  hasStoredValue: boolean;
}

export interface MirrorRecoveryOutcome {
  sourceLabel: string;
  data: SanitizedBackupData;
}

interface LegacyTimerSettings {
  focusMinutes?: number;
  breakMinutes?: number;
  shortBreakMinutes?: number;
  longBreakEnabled?: boolean;
  longBreakMinutes?: number;
  dailyGoalMinutes?: number;
  autoStartBreak?: boolean;
  autoStartFocus?: boolean;
  soundEnabled?: boolean;
  vibrationEnabled?: boolean;
  keepScreenOn?: boolean;
  pauseSoundWithTimer?: boolean;
  reminderEnabled?: boolean;
  liveViewEnabled?: boolean;
  dndEnabled?: boolean;
  dndHideStatusBar?: boolean;
  dndMuteInteractiveFeedback?: boolean;
  landscapeClockEnabled?: boolean;
  landscapeClockMode?: LandscapeClockMode;
  landscapeClockStyle?: LandscapeClockStyle;
  flipToFocusEnabled?: boolean;
  strictModeEnabled?: boolean;
  strictAwayThresholdSec?: number;
  reflectionPromptEnabled?: boolean;
  distributedSyncEnabled?: boolean;
  autoSnapshotFrequency?: AutoSnapshotFrequency;
  autoSnapshotMaxKeep?: number;
  selectedSound?: AmbientSoundId;
  soundVolume?: number;
  soundMixTracks?: SoundMixTrack[];
  customSoundPresets?: SoundMixPreset[];
}

export class StorageService {
  private pref: preferences.Preferences | null = null;
  private context: common.Context | null = null;
  private memoryFallback: Map<string, string> = new Map();
  private memoryMirrorJson: string = '';

  init(context: common.Context): void {
    this.context = context;
    try {
      this.pref = preferences.getPreferencesSync(context, { name: PREF_STORE_NAME });
      hilog.info(DOMAIN, TAG, 'Preferences initialized');
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `Preferences init fallback to memory: ${JSON.stringify(err)}`);
      this.pref = null;
    }
  }

  reloadFromDisk(context: common.Context): void {
    this.context = context;
    try {
      preferences.removePreferencesFromCacheSync(context, PREF_STORE_NAME);
    } catch (err) {
      hilog.debug(DOMAIN, TAG, `removePreferencesFromCacheSync skipped: ${JSON.stringify(err)}`);
    }
    this.init(context);
  }

  async flushNow(): Promise<void> {
    if (!this.pref) {
      return;
    }
    try {
      await this.pref.flush();
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `flushNow failed: ${JSON.stringify(err)}`);
    }
  }

  getCurrentAppVersion(): AppVersionInfo {
    try {
      const info = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      if (info && typeof info.versionCode === 'number' && info.versionCode > 0) {
        return {
          versionCode: info.versionCode,
          versionName: info.versionName && info.versionName.length > 0 ? info.versionName : BuildProfile.VERSION_NAME
        };
      }
    } catch (err) {
      hilog.debug(DOMAIN, TAG, `getBundleInfoForSelfSync fallback to BuildProfile: ${JSON.stringify(err)}`);
    }
    return {
      versionCode: BuildProfile.VERSION_CODE,
      versionName: BuildProfile.VERSION_NAME
    };
  }

  loadStoredSchemaVersion(): number {
    const raw = this.readString(KEY_DATA_SCHEMA_VER, '');
    if (!raw) {
      return 0;
    }
    const parsed = Number(raw);
    return !isNaN(parsed) && isFinite(parsed) && parsed > 0 ? Math.floor(parsed) : 0;
  }

  loadStoredAppVersionCode(): number {
    const raw = this.readString(KEY_APP_VERSION_CODE, '');
    if (!raw) {
      return 0;
    }
    const parsed = Number(raw);
    return !isNaN(parsed) && isFinite(parsed) && parsed > 0 ? Math.floor(parsed) : 0;
  }

  loadStoredAppVersionName(): string {
    return this.readString(KEY_APP_VERSION_NAME, '');
  }

  loadLastMigratedAt(): string {
    return this.readString(KEY_LAST_MIGRATED_AT, '');
  }

  saveVersionTracking(
    schemaVersion: number,
    appVersionCode: number,
    appVersionName: string,
    migratedAt?: string
  ): void {
    this.writeString(KEY_DATA_SCHEMA_VER, `${schemaVersion}`);
    this.writeString(KEY_APP_VERSION_CODE, `${appVersionCode}`);
    this.writeString(KEY_APP_VERSION_NAME, appVersionName);
    if (migratedAt && migratedAt.length > 0) {
      this.writeString(KEY_LAST_MIGRATED_AT, migratedAt);
    }
  }

  hasAnyCorePreference(): boolean {
    return this.readString(KEY_SETTINGS, '').length > 0
      || this.readString(KEY_SETTINGS_LEGACY_V2, '').length > 0
      || this.readString(KEY_SETTINGS_LEGACY_V1, '').length > 0
      || this.readString(KEY_CATEGORIES, '').length > 0
      || this.readString(KEY_TASKS, '').length > 0
      || this.readString(KEY_RECORDS, '').length > 0
      || this.readString(KEY_THOUGHTS, '').length > 0
      || this.readString(KEY_DATA_SCHEMA_VER, '').length > 0;
  }

  private quarantineCorruptedRaw(label: string, raw: string): void {
    if (!raw || raw.length === 0) {
      return;
    }
    const capped = raw.length > 131072 ? raw.substring(0, 131072) : raw;
    this.writeString(`corrupted_quarantine_${label}_v1`, capped);
  }

  private readString(key: string, defaultVal: string): string {
    try {
      if (this.pref) {
        const val = this.pref.getSync(key, defaultVal);
        if (typeof val === 'string') {
          return val;
        }
      }
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `readString error for ${key}: ${JSON.stringify(err)}`);
    }
    const mem = this.memoryFallback.get(key);
    return mem !== undefined ? mem : defaultVal;
  }

  private writeString(key: string, value: string): void {
    this.memoryFallback.set(key, value);
    try {
      if (this.pref) {
        this.pref.putSync(key, value);
        this.pref.flush().catch((err: Error) => {
          hilog.warn(DOMAIN, TAG, `flush failed: ${err.message}`);
        });
      }
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `writeString error for ${key}: ${JSON.stringify(err)}`);
    }
  }

  normalizeSettings(src: TimerSettings): TimerSettings {
    const defaults = createDefaultSettings();
    const selectedSound = src.selectedSound !== undefined ? src.selectedSound : defaults.selectedSound;
    const soundVolume = typeof src.soundVolume === 'number' && !isNaN(src.soundVolume)
      ? Math.max(0, Math.min(1, src.soundVolume))
      : defaults.soundVolume;

    let soundMixTracks: SoundMixTrack[] = [];
    if (Array.isArray(src.soundMixTracks)) {
      soundMixTracks = cloneMixTracks(src.soundMixTracks);
    } else if (selectedSound !== AmbientSoundId.NONE) {
      soundMixTracks = [{ soundId: selectedSound, volume: soundVolume }];
    }

    const customPresets: SoundMixPreset[] = Array.isArray(src.customSoundPresets)
      ? clonePresets(src.customSoundPresets)
      : [];

    return {
      focusMinutes: typeof src.focusMinutes === 'number' && !isNaN(src.focusMinutes)
        ? Math.max(1, Math.min(90, Math.round(src.focusMinutes)))
        : defaults.focusMinutes,
      breakMinutes: typeof src.breakMinutes === 'number' && !isNaN(src.breakMinutes)
        ? Math.max(1, Math.min(60, Math.round(src.breakMinutes)))
        : defaults.breakMinutes,
      longBreakEnabled: typeof src.longBreakEnabled === 'boolean'
        ? src.longBreakEnabled
        : defaults.longBreakEnabled,
      longBreakMinutes: typeof src.longBreakMinutes === 'number' && !isNaN(src.longBreakMinutes)
        ? Math.max(10, Math.min(60, Math.round(src.longBreakMinutes)))
        : defaults.longBreakMinutes,
      dailyGoalMinutes: typeof src.dailyGoalMinutes === 'number' && !isNaN(src.dailyGoalMinutes)
        ? Math.max(15, Math.min(480, Math.round(src.dailyGoalMinutes)))
        : defaults.dailyGoalMinutes,
      autoStartBreak: typeof src.autoStartBreak === 'boolean' ? src.autoStartBreak : defaults.autoStartBreak,
      autoStartFocus: typeof src.autoStartFocus === 'boolean' ? src.autoStartFocus : defaults.autoStartFocus,
      soundEnabled: typeof src.soundEnabled === 'boolean' ? src.soundEnabled : defaults.soundEnabled,
      vibrationEnabled: typeof src.vibrationEnabled === 'boolean' ? src.vibrationEnabled : defaults.vibrationEnabled,
      keepScreenOn: typeof src.keepScreenOn === 'boolean' ? src.keepScreenOn : defaults.keepScreenOn,
      pauseSoundWithTimer: typeof src.pauseSoundWithTimer === 'boolean' ? src.pauseSoundWithTimer : defaults.pauseSoundWithTimer,
      reminderEnabled: typeof src.reminderEnabled === 'boolean' ? src.reminderEnabled : defaults.reminderEnabled,
      liveViewEnabled: typeof src.liveViewEnabled === 'boolean' ? src.liveViewEnabled : defaults.liveViewEnabled,
      dndEnabled: typeof src.dndEnabled === 'boolean' ? src.dndEnabled : defaults.dndEnabled,
      dndHideStatusBar: typeof src.dndHideStatusBar === 'boolean' ? src.dndHideStatusBar : defaults.dndHideStatusBar,
      dndMuteInteractiveFeedback: typeof src.dndMuteInteractiveFeedback === 'boolean'
        ? src.dndMuteInteractiveFeedback
        : defaults.dndMuteInteractiveFeedback,
      landscapeClockEnabled: typeof src.landscapeClockEnabled === 'boolean'
        ? src.landscapeClockEnabled
        : defaults.landscapeClockEnabled,
      landscapeClockMode: src.landscapeClockMode === LandscapeClockMode.COUNT_UP
        ? LandscapeClockMode.COUNT_UP
        : LandscapeClockMode.COUNTDOWN,
      landscapeClockStyle: normalizeClockStyle(src.landscapeClockStyle),
      flipToFocusEnabled: typeof src.flipToFocusEnabled === 'boolean'
        ? src.flipToFocusEnabled
        : defaults.flipToFocusEnabled,
      strictModeEnabled: typeof src.strictModeEnabled === 'boolean'
        ? src.strictModeEnabled
        : defaults.strictModeEnabled,
      strictAwayThresholdSec: typeof src.strictAwayThresholdSec === 'number' && !isNaN(src.strictAwayThresholdSec)
        ? Math.max(5, Math.min(120, Math.round(src.strictAwayThresholdSec)))
        : defaults.strictAwayThresholdSec,
      reflectionPromptEnabled: typeof src.reflectionPromptEnabled === 'boolean'
        ? src.reflectionPromptEnabled
        : defaults.reflectionPromptEnabled,
      distributedSyncEnabled: typeof src.distributedSyncEnabled === 'boolean'
        ? src.distributedSyncEnabled
        : defaults.distributedSyncEnabled,
      autoSnapshotFrequency: normalizeAutoSnapshotFrequency(src.autoSnapshotFrequency),
      autoSnapshotMaxKeep: typeof src.autoSnapshotMaxKeep === 'number' && !isNaN(src.autoSnapshotMaxKeep)
        ? Math.max(1, Math.min(30, Math.round(src.autoSnapshotMaxKeep)))
        : defaults.autoSnapshotMaxKeep,
      selectedSound: selectedSound,
      soundVolume: soundVolume,
      soundMixTracks: soundMixTracks,
      customSoundPresets: customPresets
    };
  }

  private normalizeSettingsFromRaw(parsed: LegacyTimerSettings): TimerSettings {
    const defaults = createDefaultSettings();
    const migratedBreak = typeof parsed.breakMinutes === 'number' && !isNaN(parsed.breakMinutes)
      ? Math.max(1, Math.min(60, Math.round(parsed.breakMinutes)))
      : (typeof parsed.shortBreakMinutes === 'number' && !isNaN(parsed.shortBreakMinutes)
        ? Math.max(1, Math.min(60, Math.round(parsed.shortBreakMinutes)))
        : defaults.breakMinutes);
    const selectedSound = parsed.selectedSound !== undefined ? parsed.selectedSound : defaults.selectedSound;
    const soundVolume = typeof parsed.soundVolume === 'number' && !isNaN(parsed.soundVolume)
      ? Math.max(0, Math.min(1, parsed.soundVolume))
      : defaults.soundVolume;

    let soundMixTracks: SoundMixTrack[] = [];
    if (Array.isArray(parsed.soundMixTracks)) {
      soundMixTracks = cloneMixTracks(parsed.soundMixTracks);
    } else if (selectedSound !== AmbientSoundId.NONE) {
      soundMixTracks = [{ soundId: selectedSound, volume: soundVolume }];
    }

    const customPresets: SoundMixPreset[] = Array.isArray(parsed.customSoundPresets)
      ? clonePresets(parsed.customSoundPresets)
      : [];

    return {
      focusMinutes: typeof parsed.focusMinutes === 'number' && !isNaN(parsed.focusMinutes)
        ? Math.max(1, Math.min(90, Math.round(parsed.focusMinutes)))
        : defaults.focusMinutes,
      breakMinutes: migratedBreak,
      longBreakEnabled: typeof parsed.longBreakEnabled === 'boolean'
        ? parsed.longBreakEnabled
        : defaults.longBreakEnabled,
      longBreakMinutes: typeof parsed.longBreakMinutes === 'number' && !isNaN(parsed.longBreakMinutes)
        ? Math.max(10, Math.min(60, Math.round(parsed.longBreakMinutes)))
        : defaults.longBreakMinutes,
      dailyGoalMinutes: typeof parsed.dailyGoalMinutes === 'number' && !isNaN(parsed.dailyGoalMinutes)
        ? Math.max(15, Math.min(480, Math.round(parsed.dailyGoalMinutes)))
        : defaults.dailyGoalMinutes,
      autoStartBreak: typeof parsed.autoStartBreak === 'boolean' ? parsed.autoStartBreak : defaults.autoStartBreak,
      autoStartFocus: typeof parsed.autoStartFocus === 'boolean' ? parsed.autoStartFocus : defaults.autoStartFocus,
      soundEnabled: typeof parsed.soundEnabled === 'boolean' ? parsed.soundEnabled : defaults.soundEnabled,
      vibrationEnabled: typeof parsed.vibrationEnabled === 'boolean' ? parsed.vibrationEnabled : defaults.vibrationEnabled,
      keepScreenOn: typeof parsed.keepScreenOn === 'boolean' ? parsed.keepScreenOn : defaults.keepScreenOn,
      pauseSoundWithTimer: typeof parsed.pauseSoundWithTimer === 'boolean' ? parsed.pauseSoundWithTimer : defaults.pauseSoundWithTimer,
      reminderEnabled: typeof parsed.reminderEnabled === 'boolean' ? parsed.reminderEnabled : defaults.reminderEnabled,
      liveViewEnabled: typeof parsed.liveViewEnabled === 'boolean' ? parsed.liveViewEnabled : defaults.liveViewEnabled,
      dndEnabled: typeof parsed.dndEnabled === 'boolean' ? parsed.dndEnabled : defaults.dndEnabled,
      dndHideStatusBar: typeof parsed.dndHideStatusBar === 'boolean' ? parsed.dndHideStatusBar : defaults.dndHideStatusBar,
      dndMuteInteractiveFeedback: typeof parsed.dndMuteInteractiveFeedback === 'boolean'
        ? parsed.dndMuteInteractiveFeedback
        : defaults.dndMuteInteractiveFeedback,
      landscapeClockEnabled: typeof parsed.landscapeClockEnabled === 'boolean'
        ? parsed.landscapeClockEnabled
        : defaults.landscapeClockEnabled,
      landscapeClockMode: parsed.landscapeClockMode === LandscapeClockMode.COUNT_UP
        ? LandscapeClockMode.COUNT_UP
        : LandscapeClockMode.COUNTDOWN,
      landscapeClockStyle: normalizeClockStyle(parsed.landscapeClockStyle),
      flipToFocusEnabled: typeof parsed.flipToFocusEnabled === 'boolean'
        ? parsed.flipToFocusEnabled
        : defaults.flipToFocusEnabled,
      strictModeEnabled: typeof parsed.strictModeEnabled === 'boolean'
        ? parsed.strictModeEnabled
        : defaults.strictModeEnabled,
      strictAwayThresholdSec: typeof parsed.strictAwayThresholdSec === 'number' && !isNaN(parsed.strictAwayThresholdSec)
        ? Math.max(5, Math.min(120, Math.round(parsed.strictAwayThresholdSec)))
        : defaults.strictAwayThresholdSec,
      reflectionPromptEnabled: typeof parsed.reflectionPromptEnabled === 'boolean'
        ? parsed.reflectionPromptEnabled
        : defaults.reflectionPromptEnabled,
      distributedSyncEnabled: typeof parsed.distributedSyncEnabled === 'boolean'
        ? parsed.distributedSyncEnabled
        : defaults.distributedSyncEnabled,
      autoSnapshotFrequency: normalizeAutoSnapshotFrequency(parsed.autoSnapshotFrequency),
      autoSnapshotMaxKeep: typeof parsed.autoSnapshotMaxKeep === 'number' && !isNaN(parsed.autoSnapshotMaxKeep)
        ? Math.max(1, Math.min(30, Math.round(parsed.autoSnapshotMaxKeep)))
        : defaults.autoSnapshotMaxKeep,
      selectedSound: selectedSound,
      soundVolume: soundVolume,
      soundMixTracks: soundMixTracks,
      customSoundPresets: customPresets
    };
  }

  loadSettingsDetailed(): SettingsLoadOutcome {
    const v3Raw = this.readString(KEY_SETTINGS, '');
    const v2Raw = v3Raw.length > 0 ? '' : this.readString(KEY_SETTINGS_LEGACY_V2, '');
    const v1Raw = (v3Raw.length > 0 || v2Raw.length > 0) ? '' : this.readString(KEY_SETTINGS_LEGACY_V1, '');
    const raw = v3Raw || v2Raw || v1Raw;
    const migratedFromLegacyKey = v3Raw.length === 0 && raw.length > 0;
    const defaults = createDefaultSettings();
    if (!raw) {
      return {
        settings: defaults,
        corrupted: false,
        migratedFromLegacyKey: false,
        hasStoredValue: false
      };
    }
    try {
      const parsed = JSON.parse(raw) as LegacyTimerSettings;
      if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
        this.quarantineCorruptedRaw('settings', raw);
        return {
          settings: defaults,
          corrupted: true,
          migratedFromLegacyKey: false,
          hasStoredValue: true
        };
      }
      return {
        settings: this.normalizeSettingsFromRaw(parsed),
        corrupted: false,
        migratedFromLegacyKey: migratedFromLegacyKey,
        hasStoredValue: true
      };
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `parse settings failed: ${JSON.stringify(err)}`);
      this.quarantineCorruptedRaw('settings', raw);
      return {
        settings: defaults,
        corrupted: true,
        migratedFromLegacyKey: false,
        hasStoredValue: true
      };
    }
  }

  loadSettings(): TimerSettings {
    return this.loadSettingsDetailed().settings;
  }

  saveSettings(settings: TimerSettings): void {
    this.writeString(KEY_SETTINGS, JSON.stringify(settings));
  }

  loadTasksDetailed(categories: CategoryMeta[]): ResilientParseResult<FocusTask> {
    const raw = this.readString(KEY_TASKS, '');
    if (!raw) {
      return { items: [], corrupted: false, droppedCount: 0, repairedCount: 0 };
    }
    const res = resilientParseTasks(raw, categories);
    if (res.corrupted) {
      hilog.warn(DOMAIN, TAG, 'tasks storage corrupted; preserving raw string in quarantine');
      this.quarantineCorruptedRaw('tasks', raw);
      return res;
    }
    return res;
  }

  loadTasks(): FocusTask[] {
    return this.loadTasksDetailed(this.loadCategories()).items;
  }

  saveTasks(tasks: FocusTask[]): void {
    this.writeString(KEY_TASKS, JSON.stringify(tasks));
  }

  loadCategoriesDetailed(): ResilientParseResult<CategoryMeta> {
    const raw = this.readString(KEY_CATEGORIES, '');
    if (!raw) {
      return { items: [], corrupted: false, droppedCount: 0, repairedCount: 0 };
    }
    const res = resilientParseCategories(raw);
    if (res.corrupted) {
      hilog.warn(DOMAIN, TAG, 'categories storage corrupted; preserving raw string in quarantine');
      this.quarantineCorruptedRaw('categories', raw);
    }
    return res;
  }

  loadCategories(): CategoryMeta[] {
    const res = this.loadCategoriesDetailed();
    if (res.corrupted || res.items.length === 0) {
      return createDefaultCategories();
    }
    return res.items;
  }

  saveCategories(categories: CategoryMeta[]): void {
    this.writeString(KEY_CATEGORIES, JSON.stringify(categories));
  }

  loadRecordsDetailed(categories: CategoryMeta[]): ResilientParseResult<FocusRecord> {
    const raw = this.readString(KEY_RECORDS, '');
    if (!raw) {
      return { items: [], corrupted: false, droppedCount: 0, repairedCount: 0 };
    }
    const res = resilientParseRecords(raw, categories);
    if (res.corrupted) {
      hilog.warn(DOMAIN, TAG, 'records storage corrupted; preserving raw string in quarantine');
      this.quarantineCorruptedRaw('records', raw);
      return res;
    }
    return res;
  }

  loadRecords(): FocusRecord[] {
    return this.loadRecordsDetailed(this.loadCategories()).items;
  }

  saveRecords(records: FocusRecord[]): void {
    this.writeString(KEY_RECORDS, JSON.stringify(records));
  }

  loadThoughtsDetailed(): ResilientParseResult<FocusThoughtItem> {
    const raw = this.readString(KEY_THOUGHTS, '');
    if (!raw) {
      return { items: [], corrupted: false, droppedCount: 0, repairedCount: 0 };
    }
    const res = resilientParseThoughts(raw);
    if (res.corrupted) {
      hilog.warn(DOMAIN, TAG, 'thoughts storage corrupted; preserving raw string in quarantine');
      this.quarantineCorruptedRaw('thoughts', raw);
      return res;
    }
    return res;
  }

  loadThoughts(): FocusThoughtItem[] {
    return this.loadThoughtsDetailed().items;
  }

  saveThoughts(thoughts: FocusThoughtItem[]): void {
    this.writeString(KEY_THOUGHTS, JSON.stringify(thoughts));
  }

  loadTimerState(defaultFocusMinutes: number): PersistedTimerState {
    const fallback: PersistedTimerState = {
      phase: TimerPhase.FOCUS,
      isRunning: false,
      isLongBreak: false,
      remainingSeconds: defaultFocusMinutes * 60,
      totalSeconds: defaultFocusMinutes * 60,
      targetEndTimeMs: 0,
      elapsedSeconds: 0,
      countUpStartTimeMs: 0,
      activeTaskId: ''
    };
    const raw = this.readString(KEY_TIMER_STATE, '') || this.readString(KEY_TIMER_STATE_LEGACY_V1, '');
    if (!raw) {
      return fallback;
    }
    try {
      const parsed = JSON.parse(raw) as Partial<PersistedTimerState>;
      const normalized = typeof parsed.phase === 'string' ? normalizePhase(parsed.phase) : fallback.phase;
      return {
        phase: normalized,
        isRunning: typeof parsed.isRunning === 'boolean' ? parsed.isRunning : false,
        isLongBreak: parsed.isLongBreak === true,
        remainingSeconds: typeof parsed.remainingSeconds === 'number' && !isNaN(parsed.remainingSeconds)
          ? parsed.remainingSeconds : fallback.remainingSeconds,
        totalSeconds: typeof parsed.totalSeconds === 'number' && !isNaN(parsed.totalSeconds)
          ? parsed.totalSeconds : fallback.totalSeconds,
        targetEndTimeMs: typeof parsed.targetEndTimeMs === 'number' && !isNaN(parsed.targetEndTimeMs)
          ? parsed.targetEndTimeMs : 0,
        elapsedSeconds: typeof parsed.elapsedSeconds === 'number' && !isNaN(parsed.elapsedSeconds)
          ? parsed.elapsedSeconds : 0,
        countUpStartTimeMs: typeof parsed.countUpStartTimeMs === 'number' && !isNaN(parsed.countUpStartTimeMs)
          ? parsed.countUpStartTimeMs : 0,
        activeTaskId: typeof parsed.activeTaskId === 'string' ? parsed.activeTaskId : ''
      };
    } catch (err) {
      return fallback;
    }
  }

  // --- Atomic Dual-Write Primary Mirror & Self-Healing Recovery ---

  private getMirrorDir(): string {
    if (!this.context || !this.context.filesDir) {
      return '';
    }
    return `${this.context.filesDir}/${MIRROR_SUBDIR}`;
  }

  private getPrimaryMirrorPath(): string {
    const dir = this.getMirrorDir();
    return dir.length > 0 ? `${dir}/${PRIMARY_MIRROR_FILE}` : '';
  }

  hasPrimaryMirrorFile(): boolean {
    const mirrorPath = this.getPrimaryMirrorPath();
    if (mirrorPath.length > 0) {
      try {
        if (fileIo.accessSync(mirrorPath)) {
          return true;
        }
      } catch (err) {
        // Ignore
      }
    }
    return this.memoryMirrorJson.length > 0;
  }

  private parseArchiveText(
    rawText: string,
    fallbackSettings: TimerSettings,
    fallbackCategories: CategoryMeta[]
  ): SanitizedBackupData | null {
    if (!rawText || rawText.trim().length === 0) {
      return null;
    }
    try {
      const parsed = JSON.parse(rawText) as Partial<BackupArchive>;
      const sanitized = sanitizeRestoredBackupArchive(
        parsed,
        fallbackSettings,
        fallbackCategories
      );
      if (!sanitized) {
        return null;
      }
      const normalizedSettings = this.normalizeSettings(sanitized.settings);
      return {
        settings: normalizedSettings,
        categories: sanitized.categories,
        tasks: sanitized.tasks,
        records: sanitized.records,
        thoughts: sanitized.thoughts
      };
    } catch (err) {
      return null;
    }
  }

  writePrimaryMirror(
    settings: TimerSettings,
    categories: CategoryMeta[],
    tasks: FocusTask[],
    records: FocusRecord[],
    allowEmptyOverwrite: boolean = false,
    thoughts: FocusThoughtItem[] = []
  ): boolean {
    const appVer = this.getCurrentAppVersion();
    const archive = buildCleanBackupArchive(settings, categories, tasks, records, appVer, thoughts);
    const mirrorDir = this.getMirrorDir();
    const mirrorPath = this.getPrimaryMirrorPath();

    // Guardrail: never overwrite an existing non-empty real-data mirror with an incidental empty Debug state
    if (!allowEmptyOverwrite && archive.tasks.length === 0 && archive.records.length === 0
      && (!archive.thoughts || archive.thoughts.length === 0)
      && (!archive.categories || archive.categories.length === 5)) {
      const existingRaw = mirrorPath.length > 0 ? readFileUtf8Safe(mirrorPath) : this.memoryMirrorJson;
      if (existingRaw.length > 0) {
        const existingData = this.parseArchiveText(existingRaw, settings, categories);
        if (existingData && (existingData.tasks.length > 0 || existingData.records.length > 0
          || existingData.thoughts.length > 0 || existingData.categories.length !== 5)) {
          hilog.info(DOMAIN, TAG, 'Skipped empty mirror overwrite to protect existing real user mirror');
          return false;
        }
      }
    }

    const serialized = JSON.stringify(archive);
    this.memoryMirrorJson = serialized;
    if (mirrorDir.length === 0 || mirrorPath.length === 0) {
      return true;
    }
    if (!ensureDirectorySafe(mirrorDir)) {
      return false;
    }
    return writeFileAtomically(mirrorPath, serialized);
  }

  tryReadBestBackupMirror(
    fallbackSettings: TimerSettings,
    fallbackCategories: CategoryMeta[]
  ): MirrorRecoveryOutcome | null {
    const mirrorDir = this.getMirrorDir();

    // Priority 1: Atomic primary mirror on disk (or in-memory mirror)
    const primaryPath = this.getPrimaryMirrorPath();
    const primaryRaw = primaryPath.length > 0 ? readFileUtf8Safe(primaryPath) : this.memoryMirrorJson;
    if (primaryRaw.length > 0) {
      const parsed = this.parseArchiveText(primaryRaw, fallbackSettings, fallbackCategories);
      if (parsed) {
        return { sourceLabel: '本地双写主镜像', data: parsed };
      }
    }

    // Priority 2: HarmonyOS Cloud Backup / Phone Clone snapshot file
    if (mirrorDir.length > 0) {
      const cloudRaw = readFileUtf8Safe(`${mirrorDir}/${CLOUD_SNAPSHOT_FILE}`);
      if (cloudRaw.length > 0) {
        const parsed = this.parseArchiveText(cloudRaw, fallbackSettings, fallbackCategories);
        if (parsed) {
          return { sourceLabel: '系统云备份快照', data: parsed };
        }
      }
    }

    // Priority 3: Newest valid rolling history snapshot on disk (even if Preferences index was wiped!)
    if (this.context && this.context.filesDir) {
      const historyDir = `${this.context.filesDir}/${HISTORY_SUBDIR}`;
      try {
        if (fileIo.accessSync(historyDir)) {
          const entries: string[] = fileIo.listFileSync(historyDir);
          const jsonFiles = entries.filter((name: string) => name.endsWith('.json') && !name.endsWith('.tmp'));
          jsonFiles.sort((a: string, b: string) => b.localeCompare(a));
          for (let i = 0; i < jsonFiles.length; i++) {
            const raw = readFileUtf8Safe(`${historyDir}/${jsonFiles[i]}`);
            const parsed = this.parseArchiveText(raw, fallbackSettings, fallbackCategories);
            if (parsed) {
              return { sourceLabel: '本地历史快照', data: parsed };
            }
          }
        }
      } catch (err) {
        hilog.debug(DOMAIN, TAG, `scan history fallback skipped: ${JSON.stringify(err)}`);
      }
    }

    return null;
  }

  saveTimerState(state: PersistedTimerState): void {
    this.writeString(KEY_TIMER_STATE, JSON.stringify(state));
  }

  clearTimerState(): void {
    this.writeString(KEY_TIMER_STATE, '');
  }

  private getWidgetStateDir(): string {
    if (!this.context || !this.context.filesDir) {
      return '';
    }
    return `${this.context.filesDir}/${WIDGET_STATE_SUBDIR}`;
  }

  private getWidgetFormIdsPath(): string {
    const dir = this.getWidgetStateDir();
    return dir.length > 0 ? `${dir}/${WIDGET_FORM_IDS_FILE}` : '';
  }

  private getWidgetPayloadPath(): string {
    const dir = this.getWidgetStateDir();
    return dir.length > 0 ? `${dir}/${WIDGET_PAYLOAD_FILE}` : '';
  }

  clearFormIds(): void {
    this.writeString(KEY_FORM_IDS, '[]');
    const dir = this.getWidgetStateDir();
    const path = this.getWidgetFormIdsPath();
    if (dir.length > 0 && path.length > 0 && ensureDirectorySafe(dir)) {
      writeFileAtomically(path, '[]');
    }
  }

  saveCloudBackupAt(timeLabel: string): void {
    this.writeString(KEY_CLOUD_BACKUP_AT, timeLabel);
  }

  loadCloudBackupAt(): string {
    return this.readString(KEY_CLOUD_BACKUP_AT, '');
  }

  saveCloudRestoreAt(timeLabel: string): void {
    this.writeString(KEY_CLOUD_RESTORE_AT, timeLabel);
  }

  loadCloudRestoreAt(): string {
    return this.readString(KEY_CLOUD_RESTORE_AT, '');
  }

  loadSnapshotIndex(): SnapshotEntryMeta[] {
    const raw = this.readString(KEY_SNAPSHOT_INDEX, '');
    if (!raw) {
      return [];
    }
    try {
      const parsed = JSON.parse(raw) as SnapshotEntryMeta[];
      if (!Array.isArray(parsed)) {
        return [];
      }
      return parsed.filter((item: SnapshotEntryMeta) =>
        item !== null && typeof item.id === 'string' && typeof item.fileName === 'string'
      );
    } catch (err) {
      return [];
    }
  }

  saveSnapshotIndex(list: SnapshotEntryMeta[]): void {
    this.writeString(KEY_SNAPSHOT_INDEX, JSON.stringify(list));
  }

  loadFormIds(): string[] {
    // Prefer cross-process disk file so EntryFormAbility & EntryAbility never suffer stale Preferences cache
    const diskPath = this.getWidgetFormIdsPath();
    const diskRaw = diskPath.length > 0 ? readFileUtf8Safe(diskPath) : '';
    const raw = diskRaw.length > 0 ? diskRaw : this.readString(KEY_FORM_IDS, '');
    if (!raw) {
      return [];
    }
    try {
      const parsed = JSON.parse(raw) as string[];
      if (!Array.isArray(parsed)) {
        return [];
      }
      return parsed.filter((id: string) => typeof id === 'string' && id.length > 0);
    } catch (err) {
      return [];
    }
  }

  private saveFormIdsAll(ids: string[]): void {
    const serialized = JSON.stringify(ids);
    this.writeString(KEY_FORM_IDS, serialized);
    const dir = this.getWidgetStateDir();
    const path = this.getWidgetFormIdsPath();
    if (dir.length > 0 && path.length > 0 && ensureDirectorySafe(dir)) {
      writeFileAtomically(path, serialized);
    }
  }

  addFormId(formId: string): string[] {
    const ids = this.loadFormIds();
    if (!ids.includes(formId)) {
      ids.push(formId);
      this.saveFormIdsAll(ids);
    }
    return ids;
  }

  removeFormId(formId: string): string[] {
    const ids = this.loadFormIds().filter((id: string) => id !== formId);
    this.saveFormIdsAll(ids);
    return ids;
  }

  saveWidgetPayload(payload: WidgetPayload): void {
    const serialized = JSON.stringify(payload);
    this.writeString(KEY_WIDGET_PAYLOAD, serialized);
    const dir = this.getWidgetStateDir();
    const path = this.getWidgetPayloadPath();
    if (dir.length > 0 && path.length > 0 && ensureDirectorySafe(dir)) {
      writeFileAtomically(path, serialized);
    }
  }

  loadWidgetPayload(): WidgetPayload {
    const fallback: WidgetPayload = {
      phase: TimerPhase.FOCUS,
      phaseLabel: '准备专注',
      timeText: '25:00',
      progressPercent: 0,
      isRunning: false,
      activeTaskTitle: '自由专注',
      todayPomodoros: 0,
      todayMinutes: 0,
      accentHex: '#C43323',
      updatedAt: ''
    };
    const diskPath = this.getWidgetPayloadPath();
    const diskRaw = diskPath.length > 0 ? readFileUtf8Safe(diskPath) : '';
    const raw = diskRaw.length > 0 ? diskRaw : this.readString(KEY_WIDGET_PAYLOAD, '');
    if (!raw) {
      return fallback;
    }
    try {
      const parsed = JSON.parse(raw) as Partial<WidgetPayload>;
      return {
        phase: typeof parsed.phase === 'string' ? parsed.phase : fallback.phase,
        phaseLabel: typeof parsed.phaseLabel === 'string' ? parsed.phaseLabel : fallback.phaseLabel,
        timeText: typeof parsed.timeText === 'string' ? parsed.timeText : fallback.timeText,
        progressPercent: typeof parsed.progressPercent === 'number' ? parsed.progressPercent : 0,
        isRunning: typeof parsed.isRunning === 'boolean' ? parsed.isRunning : false,
        activeTaskTitle: typeof parsed.activeTaskTitle === 'string' ? parsed.activeTaskTitle : fallback.activeTaskTitle,
        todayPomodoros: typeof parsed.todayPomodoros === 'number' ? parsed.todayPomodoros : 0,
        todayMinutes: typeof parsed.todayMinutes === 'number' ? parsed.todayMinutes : 0,
        accentHex: typeof parsed.accentHex === 'string' ? parsed.accentHex : fallback.accentHex,
        updatedAt: typeof parsed.updatedAt === 'string' ? parsed.updatedAt : ''
      };
    } catch (err) {
      return fallback;
    }
  }
}
