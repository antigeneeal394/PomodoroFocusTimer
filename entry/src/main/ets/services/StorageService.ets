import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  createDefaultSettings,
  createStarterTasks,
  FocusRecord,
  FocusTask,
  PersistedTimerState,
  TimerPhase,
  TimerSettings,
  WidgetPayload
} from '../model/PomodoroModels';

const DOMAIN = 0x0001;
const TAG = 'StorageService';

export const PREF_STORE_NAME = 'pomodoro_focus_store';
const KEY_SETTINGS = 'timer_settings_v1';
const KEY_TASKS = 'focus_tasks_v1';
const KEY_RECORDS = 'focus_records_v1';
const KEY_TIMER_STATE = 'timer_state_v1';
const KEY_FORM_IDS = 'widget_form_ids_v1';
const KEY_WIDGET_PAYLOAD = 'widget_payload_v1';
const KEY_INITIALIZED = 'app_initialized_v1';

export class StorageService {
  private pref: preferences.Preferences | null = null;
  private memoryFallback: Map<string, string> = new Map();

  init(context: common.Context): void {
    try {
      this.pref = preferences.getPreferencesSync(context, { name: PREF_STORE_NAME });
      hilog.info(DOMAIN, TAG, 'Preferences initialized');
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `Preferences init fallback to memory: ${JSON.stringify(err)}`);
      this.pref = null;
    }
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
    const raw = this.readString(KEY_SETTINGS, '');
    const defaults = createDefaultSettings();
    if (!raw) {
      return defaults;
    }
    try {
      const parsed = JSON.parse(raw) as Partial<TimerSettings>;
      return {
        focusMinutes: typeof parsed.focusMinutes === 'number' ? parsed.focusMinutes : defaults.focusMinutes,
        shortBreakMinutes: typeof parsed.shortBreakMinutes === 'number' ? parsed.shortBreakMinutes : defaults.shortBreakMinutes,
        longBreakMinutes: typeof parsed.longBreakMinutes === 'number' ? parsed.longBreakMinutes : defaults.longBreakMinutes,
        longBreakInterval: typeof parsed.longBreakInterval === 'number' ? parsed.longBreakInterval : defaults.longBreakInterval,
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
        selectedSound: parsed.selectedSound !== undefined ? parsed.selectedSound : defaults.selectedSound,
        soundVolume: typeof parsed.soundVolume === 'number' ? parsed.soundVolume : defaults.soundVolume
      };
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `parse settings failed: ${JSON.stringify(err)}`);
      return defaults;
    }
  }

  saveSettings(settings: TimerSettings): void {
    this.writeString(KEY_SETTINGS, JSON.stringify(settings));
  }

  loadTasks(): FocusTask[] {
    const initialized = this.readString(KEY_INITIALIZED, '');
    const raw = this.readString(KEY_TASKS, '');
    if (!initialized && !raw) {
      const starters = createStarterTasks();
      this.writeString(KEY_INITIALIZED, '1');
      this.saveTasks(starters);
      return starters;
    }
    if (!raw) {
      return [];
    }
    try {
      const parsed = JSON.parse(raw) as FocusTask[];
      return Array.isArray(parsed) ? parsed : [];
    } catch (err) {
      hilog.warn(DOMAIN, TAG, `parse tasks failed: ${JSON.stringify(err)}`);
      return [];
    }
  }

  saveTasks(tasks: FocusTask[]): void {
    this.writeString(KEY_INITIALIZED, '1');
    this.writeString(KEY_TASKS, JSON.stringify(tasks));
  }

  loadRecords(): FocusRecord[] {
    const raw = this.readString(KEY_RECORDS, '');
    if (!raw) {
      return [];
    }
    try {
      const parsed = JSON.parse(raw) as FocusRecord[];
      return Array.isArray(parsed) ? parsed : [];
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
      completedCyclesInSet: 0,
      activeTaskId: ''
    };
    const raw = this.readString(KEY_TIMER_STATE, '');
    if (!raw) {
      return fallback;
    }
    try {
      const parsed = JSON.parse(raw) as Partial<PersistedTimerState>;
      return {
        phase: parsed.phase !== undefined ? parsed.phase : fallback.phase,
        isRunning: typeof parsed.isRunning === 'boolean' ? parsed.isRunning : false,
        remainingSeconds: typeof parsed.remainingSeconds === 'number' ? parsed.remainingSeconds : fallback.remainingSeconds,
        totalSeconds: typeof parsed.totalSeconds === 'number' ? parsed.totalSeconds : fallback.totalSeconds,
        targetEndTimeMs: typeof parsed.targetEndTimeMs === 'number' ? parsed.targetEndTimeMs : 0,
        completedCyclesInSet: typeof parsed.completedCyclesInSet === 'number' ? parsed.completedCyclesInSet : 0,
        activeTaskId: typeof parsed.activeTaskId === 'string' ? parsed.activeTaskId : ''
      };
    } catch (err) {
      return fallback;
    }
  }

  saveTimerState(state: PersistedTimerState): void {
    this.writeString(KEY_TIMER_STATE, JSON.stringify(state));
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
