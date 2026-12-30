import { preferences } from '@kit.ArkData';
import { bundleManager, common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import BuildProfile from 'BuildProfile';
import {
  AmbientSoundId,
  AppVersionInfo,
  clampDialFocusMinutes,
  cloneMixTracks,
  CountdownGoal,
  createDefaultCountdownGoal,
  createDefaultSettings,
  createDefaultTags,
  FocusRecord,
  FocusTag,
  LegacyBackupShape,
  normalizePhase,
  normalizePlantSpecies,
  PersistedTimerState,
  PlantSpeciesId,
  ResilientParseResult,
  SoundMixTrack,
  TimerPhase,
  TimerSettings,
  WidgetPayload
} from '../model/PomodoroModels';
import {
  buildCleanBackupArchive,
  resilientParseRecords,
  resilientParseTags,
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
const KEY_SETTINGS = 'timer_settings_v4';
const KEY_SETTINGS_LEGACY_V3 = 'timer_settings_v3';
const KEY_TAGS = 'focus_tags_v1';
const KEY_CATEGORIES_LEGACY = 'task_categories_v1';
const KEY_RECORDS = 'focus_records_v1';
const KEY_TIMER_STATE = 'timer_state_v3';
const KEY_FORM_IDS = 'widget_form_ids_v1';
const KEY_WIDGET_PAYLOAD = 'widget_payload_v2';
const KEY_CLOUD_BACKUP_AT = 'cloud_backup_last_at_v1';
const KEY_CLOUD_RESTORE_AT = 'cloud_restore_last_at_v1';
const KEY_DATA_SCHEMA_VER = 'data_schema_version_v1';
const KEY_APP_VERSION_CODE = 'last_app_version_code_v1';
const KEY_APP_VERSION_NAME = 'last_app_version_name_v1';

const MIRROR_SUBDIR = 'backup_snapshot';
const PRIMARY_MIRROR_FILE = 'pomodoro_primary_mirror.json';
const CLOUD_SNAPSHOT_FILE = 'pomodoro_cloud_snapshot.json';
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

interface LegacySettingsInput {
  focusMinutes?: number;
  breakMinutes?: number;
  longBreakEnabled?: boolean;
  longBreakMinutes?: number;
  dailyGoalMinutes?: number;
  selectedPlant?: string;
  selectedTagId?: string;
  strictModeEnabled?: boolean;
  autoStartBreak?: boolean;
  keepScreenOn?: boolean;
  soundEnabled?: boolean;
  vibrationEnabled?: boolean;
  pauseSoundWithTimer?: boolean;
  reminderEnabled?: boolean;
  liveViewEnabled?: boolean;
  dndEnabled?: boolean;
  hideStatusBarInFocus?: boolean;
  dndHideStatusBar?: boolean;
  dndMuteInteractiveFeedback?: boolean;
  soundMixTracks?: SoundMixTrack[];
  countdownGoal?: Partial<CountdownGoal>;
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
      hilog.debug(DOMAIN, TAG, `getBundleInfoForSelfSync fallback: ${JSON.stringify(err)}`);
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

  saveVersionTracking(schemaVersion: number, appVersionCode: number, appVersionName: string): void {
    this.writeString(KEY_DATA_SCHEMA_VER, `${schemaVersion}`);
    this.writeString(KEY_APP_VERSION_CODE, `${appVersionCode}`);
    this.writeString(KEY_APP_VERSION_NAME, appVersionName);
  }

  hasAnyCorePreference(): boolean {
    return this.readString(KEY_SETTINGS, '').length > 0
      || this.readString(KEY_SETTINGS_LEGACY_V3, '').length > 0
      || this.readString(KEY_TAGS, '').length > 0
      || this.readString(KEY_CATEGORIES_LEGACY, '').length > 0
      || this.readString(KEY_RECORDS, '').length > 0;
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

  private normalizeGoalFields(
    enabled: boolean | undefined,
    title: string | undefined,
    targetDateKey: string | undefined
  ): CountdownGoal {
    const cleanTitle = typeof title === 'string' ? title.trim().substring(0, 16) : '';
    const cleanDate = typeof targetDateKey === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(targetDateKey.trim())
      ? targetDateKey.trim()
      : '';
    return {
      enabled: enabled === true && cleanTitle.length > 0 && cleanDate.length > 0,
      title: cleanTitle,
      targetDateKey: cleanDate
    };
  }

  normalizeSettings(src: TimerSettings): TimerSettings {
    const defaults = createDefaultSettings();
    const rawTracks: SoundMixTrack[] = Array.isArray(src.soundMixTracks)
      ? cloneMixTracks(src.soundMixTracks)
      : [];
    const goal = src.countdownGoal && typeof src.countdownGoal === 'object'
      ? this.normalizeGoalFields(src.countdownGoal.enabled, src.countdownGoal.title, src.countdownGoal.targetDateKey)
      : createDefaultCountdownGoal();

    return {
      focusMinutes: typeof src.focusMinutes === 'number' && !isNaN(src.focusMinutes)
        ? clampDialFocusMinutes(src.focusMinutes)
        : defaults.focusMinutes,
      breakMinutes: typeof src.breakMinutes === 'number' && !isNaN(src.breakMinutes)
        ? Math.max(1, Math.min(30, Math.round(src.breakMinutes)))
        : defaults.breakMinutes,
      longBreakEnabled: typeof src.longBreakEnabled === 'boolean' ? src.longBreakEnabled : defaults.longBreakEnabled,
      longBreakMinutes: typeof src.longBreakMinutes === 'number' && !isNaN(src.longBreakMinutes)
        ? Math.max(10, Math.min(45, Math.round(src.longBreakMinutes)))
        : defaults.longBreakMinutes,
      dailyGoalMinutes: typeof src.dailyGoalMinutes === 'number' && !isNaN(src.dailyGoalMinutes)
        ? Math.max(30, Math.min(480, Math.round(src.dailyGoalMinutes)))
        : defaults.dailyGoalMinutes,
      selectedPlant: normalizePlantSpecies(src.selectedPlant),
      selectedTagId: typeof src.selectedTagId === 'string' && src.selectedTagId.trim().length > 0
        ? src.selectedTagId.trim()
        : defaults.selectedTagId,
      strictModeEnabled: typeof src.strictModeEnabled === 'boolean' ? src.strictModeEnabled : defaults.strictModeEnabled,
      autoStartBreak: typeof src.autoStartBreak === 'boolean' ? src.autoStartBreak : defaults.autoStartBreak,
      keepScreenOn: typeof src.keepScreenOn === 'boolean' ? src.keepScreenOn : defaults.keepScreenOn,
      soundEnabled: typeof src.soundEnabled === 'boolean' ? src.soundEnabled : defaults.soundEnabled,
      vibrationEnabled: typeof src.vibrationEnabled === 'boolean' ? src.vibrationEnabled : defaults.vibrationEnabled,
      pauseSoundWithTimer: typeof src.pauseSoundWithTimer === 'boolean' ? src.pauseSoundWithTimer : defaults.pauseSoundWithTimer,
      reminderEnabled: typeof src.reminderEnabled === 'boolean' ? src.reminderEnabled : defaults.reminderEnabled,
      liveViewEnabled: typeof src.liveViewEnabled === 'boolean' ? src.liveViewEnabled : defaults.liveViewEnabled,
      dndEnabled: typeof src.dndEnabled === 'boolean' ? src.dndEnabled : defaults.dndEnabled,
      hideStatusBarInFocus: typeof src.hideStatusBarInFocus === 'boolean' ? src.hideStatusBarInFocus : defaults.hideStatusBarInFocus,
      dndMuteInteractiveFeedback: typeof src.dndMuteInteractiveFeedback === 'boolean'
        ? src.dndMuteInteractiveFeedback
        : defaults.dndMuteInteractiveFeedback,
      soundMixTracks: rawTracks,
      countdownGoal: goal
    };
  }

  private normalizeLegacySettings(src: LegacySettingsInput): TimerSettings {
    const defaults = createDefaultSettings();
    const dndEnabled = typeof src.dndEnabled === 'boolean'
      ? src.dndEnabled
      : (src.hideStatusBarInFocus === true);
    const hideStatus = typeof src.hideStatusBarInFocus === 'boolean'
      ? (typeof src.dndEnabled === 'boolean' ? src.hideStatusBarInFocus : (src.hideStatusBarInFocus ? true : defaults.hideStatusBarInFocus))
      : (typeof src.dndHideStatusBar === 'boolean' ? src.dndHideStatusBar : defaults.hideStatusBarInFocus);
    const muteInteractive = typeof src.dndMuteInteractiveFeedback === 'boolean'
      ? src.dndMuteInteractiveFeedback
      : defaults.dndMuteInteractiveFeedback;
    const goal = src.countdownGoal && typeof src.countdownGoal === 'object'
      ? this.normalizeGoalFields(src.countdownGoal.enabled, src.countdownGoal.title, src.countdownGoal.targetDateKey)
      : createDefaultCountdownGoal();

    const draft: TimerSettings = {
      focusMinutes: typeof src.focusMinutes === 'number' ? src.focusMinutes : defaults.focusMinutes,
      breakMinutes: typeof src.breakMinutes === 'number' ? src.breakMinutes : defaults.breakMinutes,
      longBreakEnabled: typeof src.longBreakEnabled === 'boolean' ? src.longBreakEnabled : defaults.longBreakEnabled,
      longBreakMinutes: typeof src.longBreakMinutes === 'number' ? src.longBreakMinutes : defaults.longBreakMinutes,
      dailyGoalMinutes: typeof src.dailyGoalMinutes === 'number' ? src.dailyGoalMinutes : defaults.dailyGoalMinutes,
      selectedPlant: normalizePlantSpecies(src.selectedPlant),
      selectedTagId: typeof src.selectedTagId === 'string' ? src.selectedTagId : defaults.selectedTagId,
      strictModeEnabled: typeof src.strictModeEnabled === 'boolean' ? src.strictModeEnabled : defaults.strictModeEnabled,
      autoStartBreak: typeof src.autoStartBreak === 'boolean' ? src.autoStartBreak : defaults.autoStartBreak,
      keepScreenOn: typeof src.keepScreenOn === 'boolean' ? src.keepScreenOn : defaults.keepScreenOn,
      soundEnabled: typeof src.soundEnabled === 'boolean' ? src.soundEnabled : defaults.soundEnabled,
      vibrationEnabled: typeof src.vibrationEnabled === 'boolean' ? src.vibrationEnabled : defaults.vibrationEnabled,
      pauseSoundWithTimer: typeof src.pauseSoundWithTimer === 'boolean' ? src.pauseSoundWithTimer : defaults.pauseSoundWithTimer,
      reminderEnabled: typeof src.reminderEnabled === 'boolean' ? src.reminderEnabled : defaults.reminderEnabled,
      liveViewEnabled: typeof src.liveViewEnabled === 'boolean' ? src.liveViewEnabled : defaults.liveViewEnabled,
      dndEnabled: dndEnabled,
      hideStatusBarInFocus: hideStatus,
      dndMuteInteractiveFeedback: muteInteractive,
      soundMixTracks: Array.isArray(src.soundMixTracks) ? src.soundMixTracks : [],
      countdownGoal: goal
    };
    return this.normalizeSettings(draft);
  }

  loadSettingsDetailed(): SettingsLoadOutcome {
    const v4Raw = this.readString(KEY_SETTINGS, '');
    const legacyRaw = v4Raw.length > 0 ? '' : this.readString(KEY_SETTINGS_LEGACY_V3, '');
    const raw = v4Raw || legacyRaw;
    const migrated = v4Raw.length === 0 && legacyRaw.length > 0;
    const defaults = createDefaultSettings();
    if (!raw) {
      return { settings: defaults, corrupted: false, migratedFromLegacyKey: false, hasStoredValue: false };
    }
    try {
      const parsed = JSON.parse(raw) as LegacySettingsInput;
      if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
        return { settings: defaults, corrupted: true, migratedFromLegacyKey: false, hasStoredValue: true };
      }
      return {
        settings: this.normalizeLegacySettings(parsed),
        corrupted: false,
        migratedFromLegacyKey: migrated,
        hasStoredValue: true
      };
    } catch (err) {
      return { settings: defaults, corrupted: true, migratedFromLegacyKey: false, hasStoredValue: true };
    }
  }

  loadSettings(): TimerSettings {
    return this.loadSettingsDetailed().settings;
  }

  saveSettings(settings: TimerSettings): void {
    this.writeString(KEY_SETTINGS, JSON.stringify(settings));
  }

  loadTagsDetailed(): ResilientParseResult<FocusTag> {
    const raw = this.readString(KEY_TAGS, '') || this.readString(KEY_CATEGORIES_LEGACY, '');
    if (!raw) {
      return { items: [], corrupted: false, droppedCount: 0, repairedCount: 0 };
    }
    return resilientParseTags(raw);
  }

  loadTags(): FocusTag[] {
    const res = this.loadTagsDetailed();
    if (res.corrupted || res.items.length === 0) {
      return createDefaultTags();
    }
    return res.items;
  }

  saveTags(tags: FocusTag[]): void {
    this.writeString(KEY_TAGS, JSON.stringify(tags));
  }

  loadRecordsDetailed(tags: FocusTag[]): ResilientParseResult<FocusRecord> {
    const raw = this.readString(KEY_RECORDS, '');
    if (!raw) {
      return { items: [], corrupted: false, droppedCount: 0, repairedCount: 0 };
    }
    return resilientParseRecords(raw, tags);
  }

  loadRecords(): FocusRecord[] {
    return this.loadRecordsDetailed(this.loadTags()).items;
  }

  saveRecords(records: FocusRecord[]): void {
    this.writeString(KEY_RECORDS, JSON.stringify(records));
  }

  loadTimerState(defaultFocusMinutes: number, defaultTagId: string, defaultPlant: PlantSpeciesId): PersistedTimerState {
    const fallback: PersistedTimerState = {
      phase: TimerPhase.FOCUS,
      isRunning: false,
      isLongBreak: false,
      remainingSeconds: defaultFocusMinutes * 60,
      totalSeconds: defaultFocusMinutes * 60,
      targetEndTimeMs: 0,
      elapsedSeconds: 0,
      countUpStartTimeMs: 0,
      sessionStartedAtMs: 0,
      selectedTagId: defaultTagId,
      selectedPlant: defaultPlant
    };
    const raw = this.readString(KEY_TIMER_STATE, '');
    if (!raw) {
      return fallback;
    }
    try {
      const parsed = JSON.parse(raw) as Partial<PersistedTimerState>;
      return {
        phase: typeof parsed.phase === 'string' ? normalizePhase(parsed.phase) : fallback.phase,
        isRunning: parsed.isRunning === true,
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
        sessionStartedAtMs: typeof parsed.sessionStartedAtMs === 'number' && !isNaN(parsed.sessionStartedAtMs)
          ? parsed.sessionStartedAtMs : 0,
        selectedTagId: typeof parsed.selectedTagId === 'string' && parsed.selectedTagId.length > 0
          ? parsed.selectedTagId : defaultTagId,
        selectedPlant: normalizePlantSpecies(parsed.selectedPlant)
      };
    } catch (err) {
      return fallback;
    }
  }

  saveTimerState(state: PersistedTimerState): void {
    this.writeString(KEY_TIMER_STATE, JSON.stringify(state));
  }

  clearTimerState(): void {
    this.writeString(KEY_TIMER_STATE, '');
  }

  // --- Atomic Dual-Write Mirror for Self-Healing ---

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

  private parseArchiveText(
    rawText: string,
    fallbackSettings: TimerSettings,
    fallbackTags: FocusTag[]
  ): SanitizedBackupData | null {
    if (!rawText || rawText.trim().length === 0) {
      return null;
    }
    try {
      const parsed = JSON.parse(rawText) as LegacyBackupShape;
      const sanitized = sanitizeRestoredBackupArchive(parsed, fallbackSettings, fallbackTags);
      if (!sanitized) {
        return null;
      }
      return {
        settings: this.normalizeSettings(sanitized.settings),
        tags: sanitized.tags,
        records: sanitized.records
      };
    } catch (err) {
      return null;
    }
  }

  writePrimaryMirror(
    settings: TimerSettings,
    tags: FocusTag[],
    records: FocusRecord[],
    allowEmptyOverwrite: boolean = false
  ): boolean {
    const archive = buildCleanBackupArchive(settings, tags, records, this.getCurrentAppVersion());
    const mirrorDir = this.getMirrorDir();
    const mirrorPath = this.getPrimaryMirrorPath();

    if (!allowEmptyOverwrite && archive.records.length === 0) {
      const existingRaw = mirrorPath.length > 0 ? readFileUtf8Safe(mirrorPath) : this.memoryMirrorJson;
      if (existingRaw.length > 0) {
        const existingData = this.parseArchiveText(existingRaw, settings, tags);
        if (existingData && existingData.records.length > 0) {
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
    fallbackTags: FocusTag[]
  ): MirrorRecoveryOutcome | null {
    const mirrorDir = this.getMirrorDir();
    const primaryPath = this.getPrimaryMirrorPath();
    const primaryRaw = primaryPath.length > 0 ? readFileUtf8Safe(primaryPath) : this.memoryMirrorJson;
    if (primaryRaw.length > 0) {
      const parsed = this.parseArchiveText(primaryRaw, fallbackSettings, fallbackTags);
      if (parsed) {
        return { sourceLabel: '本地双写镜像', data: parsed };
      }
    }
    if (mirrorDir.length > 0) {
      const cloudRaw = readFileUtf8Safe(`${mirrorDir}/${CLOUD_SNAPSHOT_FILE}`);
      if (cloudRaw.length > 0) {
        const parsed = this.parseArchiveText(cloudRaw, fallbackSettings, fallbackTags);
        if (parsed) {
          return { sourceLabel: '系统云备份快照', data: parsed };
        }
      }
    }
    return null;
  }

  // --- Desktop Form Widget State ---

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

  loadFormIds(): string[] {
    const filePath = this.getWidgetFormIdsPath();
    const fileRaw = filePath.length > 0 ? readFileUtf8Safe(filePath) : '';
    const raw = fileRaw.length > 0 ? fileRaw : this.readString(KEY_FORM_IDS, '');
    if (!raw) {
      return [];
    }
    try {
      const parsed = JSON.parse(raw) as string[];
      if (Array.isArray(parsed)) {
        return parsed.filter((id: string) => typeof id === 'string' && id.length > 0);
      }
    } catch (err) {
      // Ignore
    }
    return [];
  }

  addFormId(formId: string): void {
    const list = this.loadFormIds();
    if (!list.includes(formId)) {
      list.push(formId);
      const encoded = JSON.stringify(list);
      this.writeString(KEY_FORM_IDS, encoded);
      const dir = this.getWidgetStateDir();
      const path = this.getWidgetFormIdsPath();
      if (dir.length > 0 && path.length > 0 && ensureDirectorySafe(dir)) {
        writeFileAtomically(path, encoded);
      }
    }
  }

  removeFormId(formId: string): void {
    const list = this.loadFormIds().filter((id: string) => id !== formId);
    const encoded = JSON.stringify(list);
    this.writeString(KEY_FORM_IDS, encoded);
    const dir = this.getWidgetStateDir();
    const path = this.getWidgetFormIdsPath();
    if (dir.length > 0 && path.length > 0 && ensureDirectorySafe(dir)) {
      writeFileAtomically(path, encoded);
    }
  }

  clearFormIds(): void {
    this.writeString(KEY_FORM_IDS, '[]');
    const dir = this.getWidgetStateDir();
    const path = this.getWidgetFormIdsPath();
    if (dir.length > 0 && path.length > 0 && ensureDirectorySafe(dir)) {
      writeFileAtomically(path, '[]');
    }
  }

  saveWidgetPayload(payload: WidgetPayload): void {
    const encoded = JSON.stringify(payload);
    this.writeString(KEY_WIDGET_PAYLOAD, encoded);
    const dir = this.getWidgetStateDir();
    const path = this.getWidgetPayloadPath();
    if (dir.length > 0 && path.length > 0 && ensureDirectorySafe(dir)) {
      writeFileAtomically(path, encoded);
    }
  }

  loadWidgetPayload(): WidgetPayload {
    const fallback: WidgetPayload = {
      phase: TimerPhase.FOCUS,
      phaseLabel: '专注生长',
      timeText: '25:00',
      progressPercent: 0,
      isRunning: false,
      activeTagLabel: '学习',
      todayGrownCount: 0,
      todayMinutes: 0,
      accentHex: '#236B52',
      updatedAt: ''
    };
    const path = this.getWidgetPayloadPath();
    const fileRaw = path.length > 0 ? readFileUtf8Safe(path) : '';
    const raw = fileRaw.length > 0 ? fileRaw : this.readString(KEY_WIDGET_PAYLOAD, '');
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
        isRunning: parsed.isRunning === true,
        activeTagLabel: typeof parsed.activeTagLabel === 'string' ? parsed.activeTagLabel : fallback.activeTagLabel,
        todayGrownCount: typeof parsed.todayGrownCount === 'number' ? parsed.todayGrownCount : 0,
        todayMinutes: typeof parsed.todayMinutes === 'number' ? parsed.todayMinutes : 0,
        accentHex: typeof parsed.accentHex === 'string' ? parsed.accentHex : fallback.accentHex,
        updatedAt: typeof parsed.updatedAt === 'string' ? parsed.updatedAt : ''
      };
    } catch (err) {
      return fallback;
    }
  }

  saveCloudBackupAt(timeLabel: string): void {
    this.writeString(KEY_CLOUD_BACKUP_AT, timeLabel);
  }

  saveCloudRestoreAt(timeLabel: string): void {
    this.writeString(KEY_CLOUD_RESTORE_AT, timeLabel);
  }

  loadCloudBackupAt(): string {
    return this.readString(KEY_CLOUD_BACKUP_AT, '');
  }

  loadCloudRestoreAt(): string {
    return this.readString(KEY_CLOUD_RESTORE_AT, '');
  }

  hasMirrorFile(): boolean {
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

  getActiveSoundPlaceholder(): AmbientSoundId {
    return AmbientSoundId.NONE;
  }
}
