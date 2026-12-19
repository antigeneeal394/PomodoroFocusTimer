export enum TimerPhase {
  FOCUS = 'focus',
  SHORT_BREAK = 'short_break',
  LONG_BREAK = 'long_break'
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

export interface TimerSettings {
  focusMinutes: number;
  shortBreakMinutes: number;
  longBreakMinutes: number;
  longBreakInterval: number;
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
  selectedSound: AmbientSoundId;
  soundVolume: number;
}

export interface FocusTask {
  id: string;
  title: string;
  note: string;
  category: TaskCategory;
  estimatedPomodoros: number;
  completedPomodoros: number;
  isCompleted: boolean;
  createdAt: number;
}

export interface FocusRecord {
  id: string;
  taskId: string;
  taskTitle: string;
  category: TaskCategory;
  durationMinutes: number;
  completedAt: number;
  dateKey: string;
}

export interface PersistedTimerState {
  phase: TimerPhase;
  isRunning: boolean;
  remainingSeconds: number;
  totalSeconds: number;
  targetEndTimeMs: number;
  completedCyclesInSet: number;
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

export interface CategoryStat {
  category: TaskCategory;
  label: string;
  color: string;
  totalMinutes: number;
  pomodoroCount: number;
  ratio: number;
}

export interface AmbientSoundOption {
  id: AmbientSoundId;
  name: string;
  subtitle: string;
  rawFileName: string;
  accentColor: string;
}

export interface CategoryMeta {
  id: TaskCategory;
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

export const CATEGORY_LIST: CategoryMeta[] = [
  { id: TaskCategory.WORK, label: '工作', color: '#E54D3C', softBg: '#1AE54D3C' },
  { id: TaskCategory.STUDY, label: '学习', color: '#316CE6', softBg: '#1A316CE6' },
  { id: TaskCategory.READING, label: '阅读', color: '#1A9E86', softBg: '#1A1A9E86' },
  { id: TaskCategory.CREATION, label: '创作', color: '#9333EA', softBg: '#1A9333EA' },
  { id: TaskCategory.FITNESS, label: '运动', color: '#EA580C', softBg: '#1AEA580C' }
];

export function createDefaultSettings(): TimerSettings {
  return {
    focusMinutes: 25,
    shortBreakMinutes: 5,
    longBreakMinutes: 15,
    longBreakInterval: 4,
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
    selectedSound: AmbientSoundId.NONE,
    soundVolume: 0.65
  };
}

export function cloneSettings(src: TimerSettings): TimerSettings {
  return {
    focusMinutes: src.focusMinutes,
    shortBreakMinutes: src.shortBreakMinutes,
    longBreakMinutes: src.longBreakMinutes,
    longBreakInterval: src.longBreakInterval,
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
    selectedSound: src.selectedSound,
    soundVolume: src.soundVolume
  };
}

export function createStarterTasks(): FocusTask[] {
  const now = Date.now();
  return [
    {
      id: 'task_welcome_1',
      title: '完成今日核心工作规划',
      note: '拆解最重要的 3 件事项并排定优先级',
      category: TaskCategory.WORK,
      estimatedPomodoros: 3,
      completedPomodoros: 1,
      isCompleted: false,
      createdAt: now - 3600000
    },
    {
      id: 'task_welcome_2',
      title: '深度阅读 30 分钟',
      note: '放下手机，保持连续心流状态',
      category: TaskCategory.READING,
      estimatedPomodoros: 2,
      completedPomodoros: 0,
      isCompleted: false,
      createdAt: now - 1800000
    },
    {
      id: 'task_welcome_3',
      title: '学习 ArkTS 与鸿蒙动效设计',
      note: '整理笔记并编写示例页面',
      category: TaskCategory.STUDY,
      estimatedPomodoros: 4,
      completedPomodoros: 0,
      isCompleted: false,
      createdAt: now - 600000
    }
  ];
}

export function getCategoryMeta(category: TaskCategory): CategoryMeta {
  for (let i = 0; i < CATEGORY_LIST.length; i++) {
    if (CATEGORY_LIST[i].id === category) {
      return CATEGORY_LIST[i];
    }
  }
  return CATEGORY_LIST[0];
}

export function getAmbientSoundOption(id: AmbientSoundId): AmbientSoundOption {
  for (let i = 0; i < AMBIENT_SOUNDS.length; i++) {
    if (AMBIENT_SOUNDS[i].id === id) {
      return AMBIENT_SOUNDS[i];
    }
  }
  return AMBIENT_SOUNDS[0];
}

export function getPhaseLabel(phase: TimerPhase): string {
  if (phase === TimerPhase.SHORT_BREAK) {
    return '短休息';
  }
  if (phase === TimerPhase.LONG_BREAK) {
    return '长休息';
  }
  return '专注中';
}

export function getPhaseTabLabel(phase: TimerPhase): string {
  if (phase === TimerPhase.SHORT_BREAK) {
    return '短休';
  }
  if (phase === TimerPhase.LONG_BREAK) {
    return '长休';
  }
  return '专注';
}

export function getPhaseAccentHex(phase: TimerPhase): string {
  if (phase === TimerPhase.SHORT_BREAK) {
    return '#1A9E86';
  }
  if (phase === TimerPhase.LONG_BREAK) {
    return '#316CE6';
  }
  return '#E54D3C';
}

export function getPhaseEndHex(phase: TimerPhase): string {
  if (phase === TimerPhase.SHORT_BREAK) {
    return '#42CCA8';
  }
  if (phase === TimerPhase.LONG_BREAK) {
    return '#659BFF';
  }
  return '#FF7E5F';
}

export function formatSeconds(totalSeconds: number): string {
  const safe = Math.max(0, Math.floor(totalSeconds));
  const mins = Math.floor(safe / 60);
  const secs = safe % 60;
  const mStr = mins < 10 ? `0${mins}` : `${mins}`;
  const sStr = secs < 10 ? `0${secs}` : `${secs}`;
  return `${mStr}:${sStr}`;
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
