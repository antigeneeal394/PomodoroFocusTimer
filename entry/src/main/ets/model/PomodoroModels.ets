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

export const CURRENT_DATA_SCHEMA_VERSION: number = 5;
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

export enum TaskPriority {
  HIGH = 'high',
  MEDIUM = 'medium',
  LOW = 'low'
}

export interface TaskSubtask {
  id: string;
  title: string;
  done: boolean;
}

export interface SubtaskProgress {
  total: number;
  completed: number;
  allDone: boolean;
}

export interface FocusThoughtItem {
  id: string;
  content: string;
  createdAt: number;
  taskId?: string;
}

export interface WeekComparisonSummary {
  thisWeekMinutes: number;
  lastWeekMinutes: number;
  deltaMinutes: number;
  deltaPercent: number;
  hasLastWeekData: boolean;
}

export interface PriorityMeta {
  id: TaskPriority;
  label: string;
  weight: number;
  color: string;
  softBg: string;
}

export interface FocusScenePreset {
  id: string;
  label: string;
  minutes: number;
  subtitle: string;
}

export interface TimeSlotStat {
  slotId: string;
  label: string;
  rangeText: string;
  minutes: number;
  count: number;
  ratio: number;
}

export interface TimeOfDaySummary {
  slots: TimeSlotStat[];
  peakSlotLabel: string;
  peakRangeText: string;
  peakPercent: number;
  totalMinutes: number;
}

export interface FocusBadgeItem {
  id: string;
  title: string;
  subtitle: string;
  unlocked: boolean;
  progressPercent: number;
  progressText: string;
  accentColor: string;
}

export interface TaskPlanSummary {
  openCount: number;
  completedCount: number;
  remainingPomodoros: number;
  remainingMinutes: number;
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
  longBreakEnabled: boolean;
  longBreakMinutes: number;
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
  priority?: TaskPriority;
  subtasks?: TaskSubtask[];
  estimatedPomodoros: number;
  completedPomodoros: number;
  isCompleted: boolean;
  createdAt: number;
  isDailyRepeat?: boolean;
  lastResetDateKey?: string;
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
}

export interface PersistedTimerState {
  phase: TimerPhase;
  isRunning: boolean;
  isLongBreak?: boolean;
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
  thoughts?: FocusThoughtItem[];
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

export const PRIORITY_LIST: PriorityMeta[] = [
  { id: TaskPriority.HIGH, label: '高优先', weight: 3, color: '#C43323', softBg: '#FDECEB' },
  { id: TaskPriority.MEDIUM, label: '标准', weight: 2, color: '#2051C4', softBg: '#EAF0FD' },
  { id: TaskPriority.LOW, label: '低优先', weight: 1, color: '#64748B', softBg: '#EBEFF5' }
];

export const FOCUS_SCENE_PRESETS: FocusScenePreset[] = [
  { id: 'sprint', label: '闪电冲刺', minutes: 15, subtitle: '快速启动抗拖延' },
  { id: 'classic', label: '经典番茄', minutes: 25, subtitle: '黄金 25 分钟节奏' },
  { id: 'deep', label: '深度心流', minutes: 45, subtitle: '攻克复杂核心任务' },
  { id: 'immersion', label: '沉浸长读', minutes: 60, subtitle: '深度学习与写作' }
];

export const MINDFUL_QUOTES: string[] = [
  '专注当下这一件事，其余喧嚣皆可稍候',
  '把注意力收回到呼吸与眼前，心流自会发生',
  '完成比完美更重要，先开启第一个 25 分钟',
  '慢就是稳，稳就是快，保持自己的节奏',
  '每一次克制分心，都是在雕刻更强大的自己',
  '屏蔽外界噪音，给深度思考留出一片安静海域'
];

export function normalizePriority(raw: string | undefined): TaskPriority {
  if (raw === TaskPriority.HIGH) {
    return TaskPriority.HIGH;
  }
  if (raw === TaskPriority.LOW) {
    return TaskPriority.LOW;
  }
  return TaskPriority.MEDIUM;
}

export function getPriorityMeta(priority: TaskPriority | undefined): PriorityMeta {
  const normalized = normalizePriority(priority);
  for (let i = 0; i < PRIORITY_LIST.length; i++) {
    if (PRIORITY_LIST[i].id === normalized) {
      return PRIORITY_LIST[i];
    }
  }
  return PRIORITY_LIST[1];
}

export function getTimeGreeting(hour: number): string {
  if (hour >= 5 && hour < 11) {
    return '早安，开启清醒专注的一天';
  }
  if (hour >= 11 && hour < 14) {
    return '午间好，小憩片刻再蓄力出发';
  }
  if (hour >= 14 && hour < 18) {
    return '下午好，稳住节奏攻克核心要务';
  }
  if (hour >= 18 && hour < 23) {
    return '晚上好，沉浸整理今日收获';
  }
  return '夜深了，专注之余也别忘了早些休息';
}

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

export function cloneSubtasks(subtasks?: TaskSubtask[]): TaskSubtask[] {
  if (!subtasks || subtasks.length === 0) {
    return [];
  }
  const result: TaskSubtask[] = [];
  for (let i = 0; i < subtasks.length; i++) {
    result.push({
      id: subtasks[i].id,
      title: subtasks[i].title,
      done: subtasks[i].done === true
    });
  }
  return result;
}

export function cloneThoughts(thoughts?: FocusThoughtItem[]): FocusThoughtItem[] {
  if (!thoughts || thoughts.length === 0) {
    return [];
  }
  const result: FocusThoughtItem[] = [];
  for (let i = 0; i < thoughts.length; i++) {
    result.push({
      id: thoughts[i].id,
      content: thoughts[i].content,
      createdAt: thoughts[i].createdAt,
      taskId: thoughts[i].taskId
    });
  }
  return result;
}

export function createDefaultSettings(): TimerSettings {
  return {
    focusMinutes: 25,
    breakMinutes: 5,
    longBreakEnabled: true,
    longBreakMinutes: 15,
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
    longBreakEnabled: src.longBreakEnabled,
    longBreakMinutes: src.longBreakMinutes,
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

export function getPhaseFillHex(phase: TimerPhase): string {
  if (phase === TimerPhase.BREAK) {
    return '#0F7460';
  }
  if (phase === TimerPhase.COUNT_UP) {
    return '#2051C4';
  }
  return '#C43323';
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

export function getWeekdayShort(date: Date): string {
  const labels: string[] = ['日', '一', '二', '三', '四', '五', '六'];
  return `周${labels[date.getDay()]}`;
}

const sharedFormatDate: Date = new Date();

export function formatTimeHM(timestampMs: number): string {
  sharedFormatDate.setTime(timestampMs);
  const h = sharedFormatDate.getHours();
  const m = sharedFormatDate.getMinutes();
  const hStr = h < 10 ? `0${h}` : `${h}`;
  const mStr = m < 10 ? `0${m}` : `${m}`;
  return `${hStr}:${mStr}`;
}

export function formatEstimatedEndTime(remainingSeconds: number, nowMs: number = Date.now()): string {
  const safeSec = Math.max(0, Math.round(remainingSeconds));
  return formatTimeHM(nowMs + safeSec * 1000);
}

export function formatTimeHMS(timestampMs: number): string {
  sharedFormatDate.setTime(timestampMs);
  const h = sharedFormatDate.getHours();
  const m = sharedFormatDate.getMinutes();
  const s = sharedFormatDate.getSeconds();
  const hStr = h < 10 ? `0${h}` : `${h}`;
  const mStr = m < 10 ? `0${m}` : `${m}`;
  const sStr = s < 10 ? `0${s}` : `${s}`;
  return `${hStr}:${mStr}:${sStr}`;
}
