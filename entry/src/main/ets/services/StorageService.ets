import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';
import BuildProfile from 'BuildProfile';
import {
  AmbientSoundId,
  AutoSnapshotFrequency,
  buildSoftBgHex,
  CategoryMeta,
  cloneMixTracks,
  clonePresets,
  createDefaultCategories,
  createDefaultSettings,
  DemoSeedPayload,
  FocusRecord,
  FocusTask,
  LandscapeClockMode,
  LandscapeClockStyle,
  MaterializedDemoData,
  materializeDemoSeed,
  normalizeAutoSnapshotFrequency,
  normalizeClockStyle,
  normalizePhase,
  PersistedTimerState,
  SnapshotEntryMeta,
  SoundMixPreset,
  SoundMixTrack,
  TimerPhase,
  TimerSettings,
  WidgetPayload
} from '../model/PomodoroModels';
import { stripDemoRecords, stripDemoTasks } from '../model/PomodoroAnalytics';

const DOMAIN = 0x0001;
const TAG = 'StorageService';

export const PREF_STORE_NAME = 'pomodoro_focus_store';
const KEY_SETTINGS = 'timer_settings_v3';
const KEY_SETTINGS_LEGACY_V2 = 'timer_settings_v2';
const KEY_SETTINGS_LEGACY_V1 = 'timer_settings_v1';
const KEY_TASKS = 'focus_tasks_v1';
const KEY_CATEGORIES = 'task_categories_v1';
const KEY_RECORDS = 'focus_records_v1';
const KEY_TIMER_STATE = 'timer_state_v2';
const KEY_FORM_IDS = 'widget_form_ids_v1';
const KEY_WIDGET_PAYLOAD = 'widget_payload_v1';
const KEY_DEMO_SEEDED = 'demo_seeded_v2';
const KEY_CLOUD_BACKUP_AT = 'cloud_backup_last_at_v1';
const KEY_CLOUD_RESTORE_AT = 'cloud_restore_last_at_v1';
const KEY_SNAPSHOT_INDEX = 'auto_snapshot_index_v1';

interface LegacyTimerSettings {
  focusMinutes?: number;
  breakMinutes?: number;
  shortBreakMinutes?: number;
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

  isDebugBuild(): boolean {
    return BuildProfile.DEBUG;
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

  loadSettings(): TimerSettings {
    const raw = this.readString(KEY_SETTINGS, '')
      || this.readString(KEY_SETTINGS_LEGACY_V2, '')
      || this.readString(KEY_SETTINGS_LEGACY_V1, '');
    const defaults = createDefaultSettings();
    if (!raw) {
      return defaults;
    }
    try {
      const parsed = JSON.parse(raw) as LegacyTimerSettings;
      const migratedBreak = typeof parsed.breakMinutes === 'number'
        ? parsed.breakMinutes
        : (typeof parsed.shortBreakMinutes === 'number' ? parsed.shortBreakMinutes : defaults.breakMinutes);
      const selectedSound = parsed.selectedSound !== undefined ? parsed.selectedSound : defaults.selectedSound;
      const soundVolume = typeof parsed.soundVolume === 'number' ? parsed.soundVolume : defaults.soundVolume;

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
        focusMinutes: typeof parsed.focusMinutes === 'number' ? parsed.focusMinutes : defaults.focusMinutes,
        breakMinutes: migratedBreak,
        dailyGoalMinutes: typeof parsed.dailyGoalMinutes === 'number' ? parsed.dailyGoalMinutes : defaults.dailyGoalMinutes,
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
        strictAwayThresholdSec: typeof parsed.strictAwayThresholdSec === 'number'
          ? parsed.strictAwayThresholdSec
          : defaults.strictAwayThresholdSec,
        reflectionPromptEnabled: typeof parsed.reflectionPromptEnabled === 'boolean'
          ? parsed.reflectionPromptEnabled
          : defaults.reflectionPromptEnabled,
        distributedSyncEnabled: typeof parsed.distributedSyncEnabled === 'boolean'
          ? parsed.distributedSyncEnabled
          : defaults.distributedSyncEnabled,
        autoSnapshotFrequency: normalizeAutoSnapshotFrequency(parsed.autoSnapshotFrequency),
        autoSnapshotMaxKeep: typeof parsed.autoSnapshotMaxKeep === 'number'
          ? Math.max(1, Math.min(30, Math.round(parsed.autoSnapshotMaxKeep)))
          : defaults.autoSnapshotMaxKeep,
        selectedSound: selectedSound,
        soundVolume: soundVolume,
        soundMixTracks: soundMixTracks,
        customSoundPresets: customPresets
      };
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `parse settings failed: ${JSON.stringify(err)}`);
      return defaults;
    }
  }

  saveSettings(settings: TimerSettings): void {
    this.writeString(KEY_SETTINGS, JSON.stringify(settings));
  }

  loadDemoSeedFromRawfile(): MaterializedDemoData | null {
    if (!BuildProfile.DEBUG) {
      return null;
    }
    try {
      if (this.context) {
        const bytes: Uint8Array = this.context.resourceManager.getRawFileContentSync('demo_seed.json');
        const decoder = util.TextDecoder.create('utf-8');
        const jsonText = decoder.decodeToString(bytes);
        const parsed = JSON.parse(jsonText) as DemoSeedPayload;
        return materializeDemoSeed(parsed, new Date());
      }
    } catch (err) {
      hilog.debug(DOMAIN, TAG, `demo_seed.json unavailable in rawfile: ${JSON.stringify(err)}`);
    }
    return null;
  }

  hasSeededDemoBefore(): boolean {
    return this.readString(KEY_DEMO_SEEDED, '') === '1';
  }

  markDemoSeeded(): void {
    this.writeString(KEY_DEMO_SEEDED, '1');
  }

  loadTasks(): FocusTask[] {
    const raw = this.readString(KEY_TASKS, '');
    if (!raw) {
      return [];
    }
    try {
      const parsed = JSON.parse(raw) as FocusTask[];
      if (!Array.isArray(parsed)) {
        return [];
      }
      if (!BuildProfile.DEBUG) {
        const cleaned = stripDemoTasks(parsed);
        if (cleaned.length !== parsed.length) {
          this.saveTasks(cleaned);
        }
        return cleaned;
      }
      return parsed;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `parse tasks failed: ${JSON.stringify(err)}`);
      return [];
    }
  }

  saveTasks(tasks: FocusTask[]): void {
    this.writeString(KEY_TASKS, JSON.stringify(tasks));
  }

  loadCategories(): CategoryMeta[] {
    const raw = this.readString(KEY_CATEGORIES, '');
    if (!raw) {
      return createDefaultCategories();
    }
    try {
      const parsed = JSON.parse(raw) as CategoryMeta[];
      if (!Array.isArray(parsed) || parsed.length === 0) {
        return createDefaultCategories();
      }
      const valid: CategoryMeta[] = [];
      for (let i = 0; i < parsed.length; i++) {
        const item = parsed[i];
        if (item && typeof item.id === 'string' && item.id.trim().length > 0
          && typeof item.label === 'string' && item.label.trim().length > 0) {
          const color = typeof item.color === 'string' && item.color.startsWith('#') ? item.color : '#316CE6';
          valid.push({
            id: item.id.trim(),
            label: item.label.trim(),
            color: color,
            softBg: typeof item.softBg === 'string' && item.softBg.startsWith('#') ? item.softBg : buildSoftBgHex(color),
            isSystem: item.isSystem
          });
        }
      }
      return valid.length > 0 ? valid : createDefaultCategories();
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `parse categories failed: ${JSON.stringify(err)}`);
      return createDefaultCategories();
    }
  }

  saveCategories(categories: CategoryMeta[]): void {
    this.writeString(KEY_CATEGORIES, JSON.stringify(categories));
  }

  loadRecords(): FocusRecord[] {
    const raw = this.readString(KEY_RECORDS, '');
    if (!raw) {
      return [];
    }
    try {
      const parsed = JSON.parse(raw) as FocusRecord[];
      if (!Array.isArray(parsed)) {
        return [];
      }
      if (!BuildProfile.DEBUG) {
        const cleaned = stripDemoRecords(parsed);
        if (cleaned.length !== parsed.length) {
          this.saveRecords(cleaned);
        }
        return cleaned;
      }
      return parsed;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `parse records failed: ${JSON.stringify(err)}`);
      return [];
    }
  }

  saveRecords(records: FocusRecord[]): void {
    this.writeString(KEY_RECORDS, JSON.stringify(records));
  }

  loadTimerState(defaultFocusMinutes: number): PersistedTimerState {
    const fallback: PersistedTimerState = {
      phase: TimerPhase.FOCUS,
      isRunning: false,
      remainingSeconds: defaultFocusMinutes * 60,
      totalSeconds: defaultFocusMinutes * 60,
      targetEndTimeMs: 0,
      elapsedSeconds: 0,
      countUpStartTimeMs: 0,
      activeTaskId: ''
    };
    const raw = this.readString(KEY_TIMER_STATE, '');
    if (!raw) {
      return fallback;
    }
    try {
      const parsed = JSON.parse(raw) as Partial<PersistedTimerState>;
      const normalized = typeof parsed.phase === 'string' ? normalizePhase(parsed.phase) : fallback.phase;
      return {
        phase: normalized,
        isRunning: typeof parsed.isRunning === 'boolean' ? parsed.isRunning : false,
        remainingSeconds: typeof parsed.remainingSeconds === 'number' ? parsed.remainingSeconds : fallback.remainingSeconds,
        totalSeconds: typeof parsed.totalSeconds === 'number' ? parsed.totalSeconds : fallback.totalSeconds,
        targetEndTimeMs: typeof parsed.targetEndTimeMs === 'number' ? parsed.targetEndTimeMs : 0,
        elapsedSeconds: typeof parsed.elapsedSeconds === 'number' ? parsed.elapsedSeconds : 0,
        countUpStartTimeMs: typeof parsed.countUpStartTimeMs === 'number' ? parsed.countUpStartTimeMs : 0,
        activeTaskId: typeof parsed.activeTaskId === 'string' ? parsed.activeTaskId : ''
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

  clearFormIds(): void {
    this.writeString(KEY_FORM_IDS, '[]');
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
    const raw = this.readString(KEY_FORM_IDS, '');
    if (!raw) {
      return [];
    }
    try {
      const parsed = JSON.parse(raw) as string[];
      return Array.isArray(parsed) ? parsed : [];
    } catch (err) {
      return [];
    }
  }

  addFormId(formId: string): string[] {
    const ids = this.loadFormIds();
    if (!ids.includes(formId)) {
      ids.push(formId);
      this.writeString(KEY_FORM_IDS, JSON.stringify(ids));
    }
    return ids;
  }

  removeFormId(formId: string): string[] {
    const ids = this.loadFormIds().filter((id: string) => id !== formId);
    this.writeString(KEY_FORM_IDS, JSON.stringify(ids));
    return ids;
  }

  saveWidgetPayload(payload: WidgetPayload): void {
    this.writeString(KEY_WIDGET_PAYLOAD, JSON.stringify(payload));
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
      accentHex: '#E54D3C',
      updatedAt: ''
    };
    const raw = this.readString(KEY_WIDGET_PAYLOAD, '');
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
