export enum TimerPhase {
  FOCUS = 'focus',
  BREAK = 'break',
  COUNT_UP = 'count_up'
}

export enum LandscapeClockMode {
  COUNTDOWN = 'countdown',
  COUNT_UP = 'count_up'
}

export enum LandscapeClockStyle {
  FLIP = 'flip',
  DUAL = 'dual',
  AURORA = 'aurora'
}

export enum FocusMoodTag {
  NONE = 'none',
  FLOW = 'flow',
  STEADY = 'steady',
  DISTRACTED = 'distracted'
}

export enum AutoSnapshotFrequency {
  OFF = 'off',
  DAILY = 'daily',
  EVERY_3_DAYS = 'every_3_days'
}

export const CURRENT_DATA_SCHEMA_VERSION: number = 4;
export const SNAPSHOT_TRIGGER_AUTO: string = '自动快照';
export const SNAPSHOT_TRIGGER_MANUAL: string = '手动快照';
export const SNAPSHOT_TRIGGER_PRE_UPGRADE: string = '升级前快照';

export interface AppVersionInfo {
  versionCode: number;
  versionName: string;
}

export interface UpgradeEvaluation {
  needsMigration: boolean;
  isAppUpgrade: boolean;
  isSchemaUpgrade: boolean;
  isFirstInstall: boolean;
  isDowngrade: boolean;
}

export interface ResilientParseResult<T> {
  items: T[];
  corrupted: boolean;
  droppedCount: number;
  repairedCount: number;
}

export interface MigrationSummary {
  upgraded: boolean;
  fromSchemaVersion: number;
  toSchemaVersion: number;
  fromAppVersionCode: number;
  toAppVersionCode: number;
  recoveredFromMirror: boolean;
  createdSafetySnapshot: boolean;
  normalizedItems: number;
}

export interface SnapshotEntryMeta {
  id: string;
  fileName: string;
  dateKey: string;
  createdAt: number;
  timeLabel: string;
  trigger: string;
  categoryCount: number;
  taskCount: number;
  recordCount: number;
}

export enum AmbientSoundId {
  NONE = 'none',
  RAIN = 'rain',
  FOREST = 'forest',
  OCEAN = 'ocean',
  FIRE = 'fire',
  WHITE = 'white'
}

export enum TaskCategory {
  WORK = 'work',
  STUDY = 'study',
  READING = 'reading',
  CREATION = 'creation',
  FITNESS = 'fitness'
}

export interface SoundMixTrack {
  soundId: AmbientSoundId;
  volume: number;
}

export interface SoundMixPreset {
  id: string;
  name: string;
  tracks: SoundMixTrack[];
  isCustom?: boolean;
}

export interface TimerSettings {
  focusMinutes: number;
  breakMinutes: number;
  dailyGoalMinutes: number;
  autoStartBreak: boolean;
  autoStartFocus: boolean;
  soundEnabled: boolean;
  vibrationEnabled: boolean;
  keepScreenOn: boolean;
  pauseSoundWithTimer: boolean;
  reminderEnabled: boolean;
  liveViewEnabled: boolean;
  dndEnabled: boolean;
  dndHideStatusBar: boolean;
  dndMuteInteractiveFeedback: boolean;
  landscapeClockEnabled: boolean;
  landscapeClockMode: LandscapeClockMode;
  landscapeClockStyle: LandscapeClockStyle;
  flipToFocusEnabled: boolean;
  strictModeEnabled: boolean;
  strictAwayThresholdSec: number;
  reflectionPromptEnabled: boolean;
  distributedSyncEnabled: boolean;
  autoSnapshotFrequency: AutoSnapshotFrequency;
  autoSnapshotMaxKeep: number;
  selectedSound: AmbientSoundId;
  soundVolume: number;
  soundMixTracks: SoundMixTrack[];
  customSoundPresets: SoundMixPreset[];
}

export interface FocusTask {
  id: string;
  title: string;
  note: string;
  category: string;
  estimatedPomodoros: number;
  completedPomodoros: number;
  isCompleted: boolean;
  createdAt: number;
  isDailyRepeat?: boolean;
  lastResetDateKey?: string;
  isDemo?: boolean;
}

export interface FocusRecord {
  id: string;
  taskId: string;
  taskTitle: string;
  category: string;
  durationMinutes: number;
  completedAt: number;
  dateKey: string;
  moodTag?: FocusMoodTag;
  reflectionNote?: string;
  interruptions?: number;
  isDemo?: boolean;
}

export interface PersistedTimerState {
  phase: TimerPhase;
  isRunning: boolean;
  remainingSeconds: number;
  totalSeconds: number;
  targetEndTimeMs: number;
  elapsedSeconds: number;
  countUpStartTimeMs: number;
  activeTaskId: string;
}

export interface DailyStat {
  dateKey: string;
  weekdayLabel: string;
  shortDate: string;
  totalMinutes: number;
  pomodoroCount: number;
  isToday: boolean;
}

export interface HeatmapCell {
  dateKey: string;
  shortDate: string;
  totalMinutes: number;
  pomodoroCount: number;
  level: number;
  isToday: boolean;
}

export interface CategoryStat {
  category: string;
  label: string;
  color: string;
  totalMinutes: number;
  pomodoroCount: number;
  ratio: number;
}

export interface QualitySummary {
  flowCount: number;
  steadyCount: number;
  distractedCount: number;
  taggedTotal: number;
  totalInterruptions: number;
  flowRatePercent: number;
}

export interface AmbientSoundOption {
  id: AmbientSoundId;
  name: string;
  subtitle: string;
  rawFileName: string;
  accentColor: string;
}

export interface CategoryMeta {
  id: string;
  label: string;
  color: string;
  softBg: string;
  isSystem?: boolean;
}

export interface MoodMeta {
  id: FocusMoodTag;
  label: string;
  color: string;
  softBg: string;
}

export interface WidgetPayload {
  phase: string;
  phaseLabel: string;
  timeText: string;
  progressPercent: number;
  isRunning: boolean;
  activeTaskTitle: string;
  todayPomodoros: number;
  todayMinutes: number;
  accentHex: string;
  updatedAt: string;
}

export interface BackupArchive {
  version: number;
  schemaVersion?: number;
  appVersionCode?: number;
  appVersionName?: string;
  exportedAt: string;
  settings: TimerSettings;
  categories?: CategoryMeta[];
  tasks: FocusTask[];
  records: FocusRecord[];
}

export interface DemoTaskSeed {
  id: string;
  title: string;
  note: string;
  category: string;
  estimatedPomodoros: number;
  completedPomodoros: number;
  isCompleted: boolean;
  hoursAgo: number;
  isDailyRepeat?: boolean;
}

export interface DemoRecordSeed {
  id: string;
  taskId: string;
  taskTitle: string;
  category: string;
  durationMinutes: number;
  daysAgo: number;
  hour: number;
  minute: number;
  moodTag?: string;
  interruptions?: number;
}

export interface DemoSeedPayload {
  tasks: DemoTaskSeed[];
  records: DemoRecordSeed[];
}

export interface MaterializedDemoData {
  tasks: FocusTask[];
  records: FocusRecord[];
}

export const AMBIENT_SOUNDS: AmbientSoundOption[] = [
  {
    id: AmbientSoundId.NONE,
    name: '静音专注',
    subtitle: '关闭环境白噪音',
    rawFileName: '',
    accentColor: '#8E95A3'
  },
  {
    id: AmbientSoundId.RAIN,
    name: '细雨绵绵',
    subtitle: '轻柔窗外雨声',
    rawFileName: 'ambient_rain.wav',
    accentColor: '#3B82F6'
  },
  {
    id: AmbientSoundId.FOREST,
    name: '深林微风',
    subtitle: '松林清风拂过',
    rawFileName: 'ambient_forest.wav',
    accentColor: '#1A9E86'
  },
  {
    id: AmbientSoundId.OCEAN,
    name: '海浪拍岸',
    subtitle: '舒缓潮汐律动',
    rawFileName: 'ambient_ocean.wav',
    accentColor: '#0EA5E9'
  },
  {
    id: AmbientSoundId.FIRE,
    name: '炉火轻鸣',
    subtitle: '温暖柴火微响',
    rawFileName: 'ambient_fire.wav',
    accentColor: '#F97316'
  },
  {
    id: AmbientSoundId.WHITE,
    name: '静谧白噪',
    subtitle: '柔和屏蔽干扰',
    rawFileName: 'ambient_white.wav',
    accentColor: '#8B5CF6'
  }
];

export const PLAYABLE_AMBIENT_SOUNDS: AmbientSoundOption[] = AMBIENT_SOUNDS.filter(
  (s: AmbientSoundOption) => s.id !== AmbientSoundId.NONE
);

export const BUILTIN_SOUND_PRESETS: SoundMixPreset[] = [
  {
    id: 'preset_rain_fire',
    name: '雨夜书房',
    tracks: [
      { soundId: AmbientSoundId.RAIN, volume: 0.7 },
      { soundId: AmbientSoundId.FIRE, volume: 0.45 }
    ]
  },
  {
    id: 'preset_ocean_forest',
    name: '海边松林',
    tracks: [
      { soundId: AmbientSoundId.OCEAN, volume: 0.65 },
      { soundId: AmbientSoundId.FOREST, volume: 0.5 }
    ]
  },
  {
    id: 'preset_rain_white',
    name: '深度白噪',
    tracks: [
      { soundId: AmbientSoundId.RAIN, volume: 0.4 },
      { soundId: AmbientSoundId.WHITE, volume: 0.55 }
    ]
  },
  {
    id: 'preset_forest_fire',
    name: '山间木屋',
    tracks: [
      { soundId: AmbientSoundId.FOREST, volume: 0.55 },
      { soundId: AmbientSoundId.FIRE, volume: 0.6 }
    ]
  }
];

export const CATEGORY_COLOR_PALETTE: string[] = [
  '#E54D3C',
  '#316CE6',
  '#1A9E86',
  '#9333EA',
  '#EA580C',
  '#0EA5E9',
  '#D97706',
  '#EC4899'
];

export function buildSoftBgHex(hexColor: string): string {
  const cleaned = hexColor.trim();
  if (cleaned.startsWith('#') && cleaned.length === 7) {
    return `#1A${cleaned.substring(1)}`;
  }
  return '#1A8E95A3';
}

export const CATEGORY_LIST: CategoryMeta[] = [
  { id: TaskCategory.WORK, label: '工作', color: '#E54D3C', softBg: '#1AE54D3C', isSystem: true },
  { id: TaskCategory.STUDY, label: '学习', color: '#316CE6', softBg: '#1A316CE6', isSystem: true },
  { id: TaskCategory.READING, label: '阅读', color: '#1A9E86', softBg: '#1A1A9E86', isSystem: true },
  { id: TaskCategory.CREATION, label: '创作', color: '#9333EA', softBg: '#1A9333EA', isSystem: true },
  { id: TaskCategory.FITNESS, label: '运动', color: '#EA580C', softBg: '#1AEA580C', isSystem: true }
];

export function createDefaultCategories(): CategoryMeta[] {
  return cloneCategories(CATEGORY_LIST);
}

export function cloneCategories(list: CategoryMeta[]): CategoryMeta[] {
  const result: CategoryMeta[] = [];
  for (let i = 0; i < list.length; i++) {
    const item = list[i];
    result.push({
      id: item.id,
      label: item.label,
      color: item.color,
      softBg: item.softBg || buildSoftBgHex(item.color),
      isSystem: item.isSystem
    });
  }
  return result;
}

export const MOOD_LIST: MoodMeta[] = [
  { id: FocusMoodTag.FLOW, label: '心流满满', color: '#1A9E86', softBg: '#1A1A9E86' },
  { id: FocusMoodTag.STEADY, label: '平稳专注', color: '#316CE6', softBg: '#1A316CE6' },
  { id: FocusMoodTag.DISTRACTED, label: '略有分心', color: '#EA580C', softBg: '#1AEA580C' }
];

export function cloneMixTracks(tracks: SoundMixTrack[]): SoundMixTrack[] {
  const result: SoundMixTrack[] = [];
  for (let i = 0; i < tracks.length; i++) {
    result.push({
      soundId: tracks[i].soundId,
      volume: tracks[i].volume
    });
  }
  return result;
}

export function clonePresets(presets: SoundMixPreset[]): SoundMixPreset[] {
  const result: SoundMixPreset[] = [];
  for (let i = 0; i < presets.length; i++) {
    result.push({
      id: presets[i].id,
      name: presets[i].name,
      tracks: cloneMixTracks(presets[i].tracks),
      isCustom: presets[i].isCustom
    });
  }
  return result;
}

export function createDefaultSettings(): TimerSettings {
  return {
    focusMinutes: 25,
    breakMinutes: 5,
    dailyGoalMinutes: 120,
    autoStartBreak: false,
    autoStartFocus: false,
    soundEnabled: true,
    vibrationEnabled: true,
    keepScreenOn: true,
    pauseSoundWithTimer: true,
    reminderEnabled: true,
    liveViewEnabled: true,
    dndEnabled: true,
    dndHideStatusBar: true,
    dndMuteInteractiveFeedback: true,
    landscapeClockEnabled: false,
    landscapeClockMode: LandscapeClockMode.COUNTDOWN,
    landscapeClockStyle: LandscapeClockStyle.FLIP,
    flipToFocusEnabled: false,
    strictModeEnabled: false,
    strictAwayThresholdSec: 15,
    reflectionPromptEnabled: true,
    distributedSyncEnabled: false,
    autoSnapshotFrequency: AutoSnapshotFrequency.DAILY,
    autoSnapshotMaxKeep: 7,
    selectedSound: AmbientSoundId.NONE,
    soundVolume: 0.65,
    soundMixTracks: [],
    customSoundPresets: []
  };
}

export function cloneSettings(src: TimerSettings): TimerSettings {
  return {
    focusMinutes: src.focusMinutes,
    breakMinutes: src.breakMinutes,
    dailyGoalMinutes: src.dailyGoalMinutes,
    autoStartBreak: src.autoStartBreak,
    autoStartFocus: src.autoStartFocus,
    soundEnabled: src.soundEnabled,
    vibrationEnabled: src.vibrationEnabled,
    keepScreenOn: src.keepScreenOn,
    pauseSoundWithTimer: src.pauseSoundWithTimer,
    reminderEnabled: src.reminderEnabled,
    liveViewEnabled: src.liveViewEnabled,
    dndEnabled: src.dndEnabled,
    dndHideStatusBar: src.dndHideStatusBar,
    dndMuteInteractiveFeedback: src.dndMuteInteractiveFeedback,
    landscapeClockEnabled: src.landscapeClockEnabled,
    landscapeClockMode: src.landscapeClockMode,
    landscapeClockStyle: src.landscapeClockStyle,
    flipToFocusEnabled: src.flipToFocusEnabled,
    strictModeEnabled: src.strictModeEnabled,
    strictAwayThresholdSec: src.strictAwayThresholdSec,
    reflectionPromptEnabled: src.reflectionPromptEnabled,
    distributedSyncEnabled: src.distributedSyncEnabled,
    autoSnapshotFrequency: src.autoSnapshotFrequency,
    autoSnapshotMaxKeep: src.autoSnapshotMaxKeep,
    selectedSound: src.selectedSound,
    soundVolume: src.soundVolume,
    soundMixTracks: cloneMixTracks(src.soundMixTracks),
    customSoundPresets: clonePresets(src.customSoundPresets)
  };
}

export function normalizeCategory(raw: string, categories?: CategoryMeta[]): string {
  const trimmed = raw ? raw.trim() : '';
  if (trimmed.length === 0) {
    return categories && categories.length > 0 ? categories[0].id : TaskCategory.WORK;
  }
  if (categories && categories.length > 0) {
    for (let i = 0; i < categories.length; i++) {
      if (categories[i].id === trimmed) {
        return trimmed;
      }
    }
  }
  return trimmed;
}

export function normalizeMoodTag(raw: string | undefined): FocusMoodTag {
  if (raw === FocusMoodTag.FLOW) {
    return FocusMoodTag.FLOW;
  }
  if (raw === FocusMoodTag.STEADY) {
    return FocusMoodTag.STEADY;
  }
  if (raw === FocusMoodTag.DISTRACTED) {
    return FocusMoodTag.DISTRACTED;
  }
  return FocusMoodTag.NONE;
}

export function normalizePhase(raw: string): TimerPhase {
  if (raw === TimerPhase.BREAK || raw === 'short_break' || raw === 'long_break') {
    return TimerPhase.BREAK;
  }
  if (raw === TimerPhase.COUNT_UP) {
    return TimerPhase.COUNT_UP;
  }
  return TimerPhase.FOCUS;
}

export function normalizeClockStyle(raw: string | undefined): LandscapeClockStyle {
  if (raw === LandscapeClockStyle.DUAL) {
    return LandscapeClockStyle.DUAL;
  }
  if (raw === LandscapeClockStyle.AURORA) {
    return LandscapeClockStyle.AURORA;
  }
  return LandscapeClockStyle.FLIP;
}

export function getClockStyleLabel(style: LandscapeClockStyle): string {
  if (style === LandscapeClockStyle.DUAL) {
    return '双显极简';
  }
  if (style === LandscapeClockStyle.AURORA) {
    return '极光流光';
  }
  return '翻页大钟';
}

export function normalizeAutoSnapshotFrequency(raw: string | undefined): AutoSnapshotFrequency {
  if (raw === AutoSnapshotFrequency.OFF) {
    return AutoSnapshotFrequency.OFF;
  }
  if (raw === AutoSnapshotFrequency.EVERY_3_DAYS) {
    return AutoSnapshotFrequency.EVERY_3_DAYS;
  }
  return AutoSnapshotFrequency.DAILY;
}

export function getAutoSnapshotFrequencyLabel(freq: AutoSnapshotFrequency): string {
  if (freq === AutoSnapshotFrequency.OFF) {
    return '关闭';
  }
  if (freq === AutoSnapshotFrequency.EVERY_3_DAYS) {
    return '每 3 天';
  }
  return '每天';
}

export function getCategoryMeta(category: string, categories?: CategoryMeta[]): CategoryMeta {
  const source = categories && categories.length > 0 ? categories : CATEGORY_LIST;
  for (let i = 0; i < source.length; i++) {
    if (source[i].id === category) {
      return source[i];
    }
  }
  for (let i = 0; i < CATEGORY_LIST.length; i++) {
    if (CATEGORY_LIST[i].id === category) {
      return CATEGORY_LIST[i];
    }
  }
  return {
    id: category || TaskCategory.WORK,
    label: '其他',
    color: '#8E95A3',
    softBg: '#1A8E95A3'
  };
}

export function getMoodMeta(mood: FocusMoodTag): MoodMeta | null {
  for (let i = 0; i < MOOD_LIST.length; i++) {
    if (MOOD_LIST[i].id === mood) {
      return MOOD_LIST[i];
    }
  }
  return null;
}

export function getAmbientSoundOption(id: AmbientSoundId): AmbientSoundOption {
  for (let i = 0; i < AMBIENT_SOUNDS.length; i++) {
    if (AMBIENT_SOUNDS[i].id === id) {
      return AMBIENT_SOUNDS[i];
    }
  }
  return AMBIENT_SOUNDS[0];
}

export function describeSoundMix(tracks: SoundMixTrack[]): string {
  const active = tracks.filter((t: SoundMixTrack) => t.soundId !== AmbientSoundId.NONE && t.volume > 0.01);
  if (active.length === 0) {
    return '静音';
  }
  if (active.length === 1) {
    return getAmbientSoundOption(active[0].soundId).name;
  }
  return `${getAmbientSoundOption(active[0].soundId).name} +${active.length - 1}`;
}

export function getPhaseLabel(phase: TimerPhase): string {
  if (phase === TimerPhase.BREAK) {
    return '休息中';
  }
  if (phase === TimerPhase.COUNT_UP) {
    return '正计时';
  }
  return '专注中';
}

export function getPhaseTabLabel(phase: TimerPhase): string {
  if (phase === TimerPhase.BREAK) {
    return '休息';
  }
  if (phase === TimerPhase.COUNT_UP) {
    return '正计时';
  }
  return '专注';
}

export function getPhaseAccentHex(phase: TimerPhase): string {
  if (phase === TimerPhase.BREAK) {
    return '#1A9E86';
  }
  if (phase === TimerPhase.COUNT_UP) {
    return '#316CE6';
  }
  return '#E54D3C';
}

export function getPhaseEndHex(phase: TimerPhase): string {
  if (phase === TimerPhase.BREAK) {
    return '#42CCA8';
  }
  if (phase === TimerPhase.COUNT_UP) {
    return '#659BFF';
  }
  return '#FF7E5F';
}

export function formatSeconds(totalSeconds: number): string {
  const safe = Math.max(0, Math.floor(totalSeconds));
  const hours = Math.floor(safe / 3600);
  const mins = Math.floor((safe % 3600) / 60);
  const secs = safe % 60;
  const mStr = mins < 10 ? `0${mins}` : `${mins}`;
  const sStr = secs < 10 ? `0${secs}` : `${secs}`;
  if (hours > 0) {
    return `${hours}:${mStr}:${sStr}`;
  }
  return `${mStr}:${sStr}`;
}

export function splitClockParts(totalSeconds: number): string[] {
  const safe = Math.max(0, Math.floor(totalSeconds));
  const hours = Math.floor(safe / 3600);
  const mins = Math.floor((safe % 3600) / 60);
  const secs = safe % 60;
  const mStr = mins < 10 ? `0${mins}` : `${mins}`;
  const sStr = secs < 10 ? `0${secs}` : `${secs}`;
  if (hours > 0) {
    const hStr = hours < 10 ? `0${hours}` : `${hours}`;
    return [hStr, mStr, sStr];
  }
  return [mStr, sStr];
}

export function formatMinutesReadable(totalMinutes: number): string {
  const safe = Math.max(0, Math.round(totalMinutes));
  if (safe < 60) {
    return `${safe} 分钟`;
  }
  const h = Math.floor(safe / 60);
  const m = safe % 60;
  if (m === 0) {
    return `${h} 小时`;
  }
  return `${h} 小时 ${m} 分`;
}

export function formatDateKey(date: Date): string {
  const y = date.getFullYear();
  const m = date.getMonth() + 1;
  const d = date.getDate();
  const mStr = m < 10 ? `0${m}` : `${m}`;
  const dStr = d < 10 ? `0${d}` : `${d}`;
  return `${y}-${mStr}-${dStr}`;
}

export function getTodayDateKey(): string {
  return formatDateKey(new Date());
}

export function getDateOffset(daysAgo: number): Date {
  const d = new Date();
  d.setHours(12, 0, 0, 0);
  d.setDate(d.getDate() - daysAgo);
  return d;
}

export function getWeekdayShort(date: Date): string {
  const labels: string[] = ['日', '一', '二', '三', '四', '五', '六'];
  return `周${labels[date.getDay()]}`;
}

export function formatTimeHM(timestampMs: number): string {
  const d = new Date(timestampMs);
  const h = d.getHours();
  const m = d.getMinutes();
  const hStr = h < 10 ? `0${h}` : `${h}`;
  const mStr = m < 10 ? `0${m}` : `${m}`;
  return `${hStr}:${mStr}`;
}

export function formatTimeHMS(timestampMs: number): string {
  const d = new Date(timestampMs);
  const h = d.getHours();
  const m = d.getMinutes();
  const s = d.getSeconds();
  const hStr = h < 10 ? `0${h}` : `${h}`;
  const mStr = m < 10 ? `0${m}` : `${m}`;
  const sStr = s < 10 ? `0${s}` : `${s}`;
  return `${hStr}:${mStr}:${sStr}`;
}

export function materializeDemoSeed(seed: DemoSeedPayload, nowDate: Date): MaterializedDemoData {
  const nowMs = nowDate.getTime();
  const todayKey = formatDateKey(nowDate);
  const tasks: FocusTask[] = [];
  for (let i = 0; i < seed.tasks.length; i++) {
    const item = seed.tasks[i];
    tasks.push({
      id: item.id,
      title: item.title,
      note: item.note,
      category: normalizeCategory(item.category),
      estimatedPomodoros: item.estimatedPomodoros,
      completedPomodoros: item.completedPomodoros,
      isCompleted: item.isCompleted,
      createdAt: Math.round(nowMs - item.hoursAgo * 3600000),
      isDailyRepeat: item.isDailyRepeat === true,
      lastResetDateKey: todayKey,
      isDemo: true
    });
  }

  const records: FocusRecord[] = [];
  for (let i = 0; i < seed.records.length; i++) {
    const rec = seed.records[i];
    const d = new Date(nowDate.getTime());
    d.setDate(d.getDate() - rec.daysAgo);
    d.setHours(rec.hour, rec.minute, 0, 0);
    records.push({
      id: rec.id,
      taskId: rec.taskId,
      taskTitle: rec.taskTitle,
      category: normalizeCategory(rec.category),
      durationMinutes: rec.durationMinutes,
      completedAt: d.getTime(),
      dateKey: formatDateKey(d),
      moodTag: normalizeMoodTag(rec.moodTag),
      interruptions: typeof rec.interruptions === 'number' ? rec.interruptions : 0,
      isDemo: true
    });
  }

  records.sort((a: FocusRecord, b: FocusRecord) => b.completedAt - a.completedAt);
  return { tasks, records };
}
