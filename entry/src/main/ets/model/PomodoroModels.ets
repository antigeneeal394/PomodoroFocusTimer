export enum TimerPhase {
  FOCUS = 'focus',
  BREAK = 'break',
  COUNT_UP = 'count_up'
}

export enum AmbientSoundId {
  NONE = 'none',
  FOREST = 'forest',
  RAIN = 'rain',
  OCEAN = 'ocean',
  FIRE = 'fire',
  WHITE = 'white'
}

export enum PlantSpeciesId {
  PINE = 'pine',
  SAKURA = 'sakura',
  GINKGO = 'ginkgo',
  LOTUS = 'lotus',
  SUNFLOWER = 'sunflower',
  CACTUS = 'cactus'
}

export enum GardenRange {
  TODAY = 'today',
  WEEK = 'week',
  MONTH = 'month'
}

export interface PlantSpeciesMeta {
  id: PlantSpeciesId;
  name: string;
  tagline: string;
  primaryColor: string;
  secondaryColor: string;
  accentColor: string;
  trunkColor: string;
}

export interface AmbientSoundOption {
  id: AmbientSoundId;
  name: string;
  subtitle: string;
  rawFileName: string;
  accentColor: string;
  lightGradTop: string;
  lightGradBottom: string;
  darkGradTop: string;
  darkGradBottom: string;
}

export interface SoundMixTrack {
  soundId: AmbientSoundId;
  volume: number; // 0.05 ~ 1.0
}

export interface FocusTag {
  id: string;
  label: string;
  color: string;
  softBg: string;
}

export interface CountdownGoal {
  enabled: boolean;
  title: string;
  targetDateKey: string; // YYYY-MM-DD
}

export interface FocusRecord {
  id: string;
  tagId: string;
  tagLabel: string;
  tagColor: string;
  plantId: PlantSpeciesId;
  durationMinutes: number;
  startedAt: number;
  completedAt: number;
  dateKey: string;
  note: string;
  withered: boolean;
  mode: TimerPhase;
}

export interface TimerSettings {
  focusMinutes: number;
  breakMinutes: number;
  longBreakEnabled: boolean;
  longBreakMinutes: number;
  dailyGoalMinutes: number;
  selectedPlant: PlantSpeciesId;
  selectedTagId: string;
  strictModeEnabled: boolean;
  autoStartBreak: boolean;
  keepScreenOn: boolean;
  soundEnabled: boolean;
  vibrationEnabled: boolean;
  pauseSoundWithTimer: boolean;
  reminderEnabled: boolean;
  liveViewEnabled: boolean;
  dndEnabled: boolean;
  hideStatusBarInFocus: boolean;
  dndMuteInteractiveFeedback: boolean;
  soundMixTracks: SoundMixTrack[];
  countdownGoal: CountdownGoal;
}

export interface PersistedTimerState {
  phase: TimerPhase;
  isRunning: boolean;
  isLongBreak: boolean;
  remainingSeconds: number;
  totalSeconds: number;
  targetEndTimeMs: number;
  elapsedSeconds: number;
  countUpStartTimeMs: number;
  sessionStartedAtMs: number;
  selectedTagId: string;
  selectedPlant: PlantSpeciesId;
}

export interface WidgetPayload {
  phase: string;
  phaseLabel: string;
  timeText: string;
  progressPercent: number;
  isRunning: boolean;
  activeTagLabel: string;
  todayGrownCount: number;
  todayMinutes: number;
  accentHex: string;
  updatedAt: string;
}

export interface AppVersionInfo {
  versionCode: number;
  versionName: string;
}

export interface ResilientParseResult<T> {
  items: T[];
  corrupted: boolean;
  droppedCount: number;
  repairedCount: number;
}

export interface BackupArchive {
  version: number;
  schemaVersion?: number;
  appVersionCode?: number;
  appVersionName?: string;
  exportedAt: string;
  settings: TimerSettings;
  tags: FocusTag[];
  records: FocusRecord[];
}

export interface LegacyCategoryOrTag {
  id?: string;
  label?: string;
  color?: string;
  softBg?: string;
}

export interface LegacyFocusRecord {
  id?: string;
  tagId?: string;
  tagLabel?: string;
  tagColor?: string;
  category?: string;
  taskTitle?: string;
  plantId?: string;
  durationMinutes?: number;
  startedAt?: number;
  completedAt?: number;
  dateKey?: string;
  note?: string;
  reflectionNote?: string;
  withered?: boolean;
  mode?: string;
}

export interface LegacyBackupShape {
  version?: number;
  schemaVersion?: number;
  exportedAt?: string;
  settings?: TimerSettings;
  tags?: LegacyCategoryOrTag[];
  categories?: LegacyCategoryOrTag[];
  records?: LegacyFocusRecord[];
}

export interface DailyStat {
  dateKey: string;
  weekdayLabel: string;
  shortDate: string;
  totalMinutes: number;
  grownCount: number;
  isToday: boolean;
}

export interface TagBreakdownItem {
  tagId: string;
  label: string;
  color: string;
  minutes: number;
  count: number;
  percent: number;
}

export interface WeekComparisonSummary {
  thisWeekMinutes: number;
  lastWeekMinutes: number;
  deltaMinutes: number;
  deltaPercent: number;
  hasLastWeekData: boolean;
}

export interface HarvestPayload {
  recordId: string;
  plantId: PlantSpeciesId;
  durationMinutes: number;
  tagLabel: string;
  tagColor: string;
  withered: boolean;
  todayGrownCount: number;
  todayMinutes: number;
  nextBreakMinutes: number;
  isNextLongBreak: boolean;
}

export const CURRENT_DATA_SCHEMA_VERSION: number = 6;

export const PLANT_SPECIES_LIST: PlantSpeciesMeta[] = [
  {
    id: PlantSpeciesId.PINE,
    name: '雪松',
    tagline: '沉稳常青，适合深度思考',
    primaryColor: '#2A7A5B',
    secondaryColor: '#4BA47F',
    accentColor: '#98D9BC',
    trunkColor: '#7A543E'
  },
  {
    id: PlantSpeciesId.SAKURA,
    name: '晚樱',
    tagline: '柔美烂漫，适合阅读写作',
    primaryColor: '#C85E79',
    secondaryColor: '#E78EA4',
    accentColor: '#FBCBD7',
    trunkColor: '#7A5048'
  },
  {
    id: PlantSpeciesId.GINKGO,
    name: '银杏',
    tagline: '明净透亮，适合攻克难题',
    primaryColor: '#BE8118',
    secondaryColor: '#E2AC39',
    accentColor: '#F8DF95',
    trunkColor: '#7B5A3C'
  },
  {
    id: PlantSpeciesId.LOTUS,
    name: '静莲',
    tagline: '清朗宁静，适合冥想复盘',
    primaryColor: '#257586',
    secondaryColor: '#4BA4B5',
    accentColor: '#F3A8BB',
    trunkColor: '#2C725A'
  },
  {
    id: PlantSpeciesId.SUNFLOWER,
    name: '向日葵',
    tagline: '明亮饱满，适合冲刺打卡',
    primaryColor: '#C66B1A',
    secondaryColor: '#EBB02D',
    accentColor: '#5B3A24',
    trunkColor: '#3B7D55'
  },
  {
    id: PlantSpeciesId.CACTUS,
    name: '翠仙',
    tagline: '坚韧耐旱，适合日常习惯',
    primaryColor: '#36825F',
    secondaryColor: '#5EAD87',
    accentColor: '#E2748D',
    trunkColor: '#2A6349'
  }
];

export const AMBIENT_SOUNDS: AmbientSoundOption[] = [
  {
    id: AmbientSoundId.NONE,
    name: '静谧无声',
    subtitle: '纯粹留白，聆听此刻',
    rawFileName: '',
    accentColor: '#236B52',
    lightGradTop: '#E4EFE8',
    lightGradBottom: '#F4F6F1',
    darkGradTop: '#15251E',
    darkGradBottom: '#0E1311'
  },
  {
    id: AmbientSoundId.FOREST,
    name: '晨雾森林',
    subtitle: '林间松风与清脆鸟鸣',
    rawFileName: 'ambient_forest.wav',
    accentColor: '#236B52',
    lightGradTop: '#D9ECE2',
    lightGradBottom: '#F2F6F0',
    darkGradTop: '#132820',
    darkGradBottom: '#0D1311'
  },
  {
    id: AmbientSoundId.RAIN,
    name: '午后骤雨',
    subtitle: '细雨轻敲窗棂，隔绝嘈杂',
    rawFileName: 'ambient_rain.wav',
    accentColor: '#3B539B',
    lightGradTop: '#DDE6F2',
    lightGradBottom: '#F2F4F7',
    darkGradTop: '#161F30',
    darkGradBottom: '#0E1218'
  },
  {
    id: AmbientSoundId.OCEAN,
    name: '深海潮汐',
    subtitle: '柔和海浪往复拍岸',
    rawFileName: 'ambient_ocean.wav',
    accentColor: '#1D6478',
    lightGradTop: '#D8ECF0',
    lightGradBottom: '#F1F6F7',
    darkGradTop: '#12252D',
    darkGradBottom: '#0D1316'
  },
  {
    id: AmbientSoundId.FIRE,
    name: '冬夜壁炉',
    subtitle: '温暖木柴噼啪轻响',
    rawFileName: 'ambient_fire.wav',
    accentColor: '#9C4E12',
    lightGradTop: '#F3E5D6',
    lightGradBottom: '#F7F4EF',
    darkGradTop: '#281B13',
    darkGradBottom: '#13100E'
  },
  {
    id: AmbientSoundId.WHITE,
    name: '静谧雪原',
    subtitle: '柔和白噪音屏蔽环境干扰',
    rawFileName: 'ambient_white.wav',
    accentColor: '#4C567A',
    lightGradTop: '#E4E7F0',
    lightGradBottom: '#F4F5F8',
    darkGradTop: '#1B1F2E',
    darkGradBottom: '#0F1117'
  }
];

export const PLAYABLE_AMBIENT_SOUNDS: AmbientSoundOption[] = [
  AMBIENT_SOUNDS[1],
  AMBIENT_SOUNDS[2],
  AMBIENT_SOUNDS[3],
  AMBIENT_SOUNDS[4],
  AMBIENT_SOUNDS[5]
];

export const TAG_COLOR_PALETTE: string[] = [
  '#236B52',
  '#1D6478',
  '#3B539B',
  '#9C4E12',
  '#A64564',
  '#5A6B2F',
  '#6E4C9A',
  '#B8322E'
];

export const FOCUS_QUICK_MINUTES: number[] = [15, 25, 45, 60];

export const SERENE_WHISPERS: string[] = [
  '一念专注，万物生长',
  '种下一段安静的时光',
  '慢下来，把这一刻做好',
  '心流生于不被打扰的片刻',
  '所有长期积累，都始于这 25 分钟'
];

export function computeSoftBgFromHex(hex: string): string {
  const clean = hex.trim().toUpperCase();
  if (clean.length === 7 && clean.startsWith('#')) {
    return `#1F${clean.substring(1)}`;
  }
  return '#1F236B52';
}

export function createDefaultTags(): FocusTag[] {
  return [
    { id: 'study', label: '学习', color: '#236B52', softBg: computeSoftBgFromHex('#236B52') },
    { id: 'work', label: '工作', color: '#3B539B', softBg: computeSoftBgFromHex('#3B539B') },
    { id: 'reading', label: '阅读', color: '#1D6478', softBg: computeSoftBgFromHex('#1D6478') },
    { id: 'writing', label: '写作', color: '#9C4E12', softBg: computeSoftBgFromHex('#9C4E12') },
    { id: 'mindful', label: '冥想', color: '#6E4C9A', softBg: computeSoftBgFromHex('#6E4C9A') }
  ];
}

export function createDefaultCountdownGoal(): CountdownGoal {
  return {
    enabled: false,
    title: '',
    targetDateKey: ''
  };
}

export function createDefaultSettings(): TimerSettings {
  return {
    focusMinutes: 25,
    breakMinutes: 5,
    longBreakEnabled: true,
    longBreakMinutes: 15,
    dailyGoalMinutes: 120,
    selectedPlant: PlantSpeciesId.PINE,
    selectedTagId: 'study',
    strictModeEnabled: false,
    autoStartBreak: false,
    keepScreenOn: true,
    soundEnabled: true,
    vibrationEnabled: true,
    pauseSoundWithTimer: true,
    reminderEnabled: true,
    liveViewEnabled: true,
    dndEnabled: false,
    hideStatusBarInFocus: true,
    dndMuteInteractiveFeedback: true,
    soundMixTracks: [],
    countdownGoal: createDefaultCountdownGoal()
  };
}

export function isFocusDndActive(settings: TimerSettings, phase: TimerPhase, isRunning: boolean): boolean {
  if (!settings.dndEnabled || !isRunning) {
    return false;
  }
  return phase === TimerPhase.FOCUS || phase === TimerPhase.COUNT_UP;
}

export function cloneMixTracks(tracks: SoundMixTrack[]): SoundMixTrack[] {
  const result: SoundMixTrack[] = [];
  for (let i = 0; i < tracks.length; i++) {
    const t = tracks[i];
    if (t.soundId !== AmbientSoundId.NONE && t.volume > 0.01) {
      result.push({
        soundId: t.soundId,
        volume: Math.max(0.05, Math.min(1, t.volume))
      });
    }
  }
  return result;
}

export function cloneTags(tags: FocusTag[]): FocusTag[] {
  const result: FocusTag[] = [];
  for (let i = 0; i < tags.length; i++) {
    const t = tags[i];
    result.push({
      id: t.id,
      label: t.label,
      color: t.color,
      softBg: t.softBg
    });
  }
  return result;
}

export function cloneSettings(src: TimerSettings): TimerSettings {
  return {
    focusMinutes: src.focusMinutes,
    breakMinutes: src.breakMinutes,
    longBreakEnabled: src.longBreakEnabled,
    longBreakMinutes: src.longBreakMinutes,
    dailyGoalMinutes: src.dailyGoalMinutes,
    selectedPlant: src.selectedPlant,
    selectedTagId: src.selectedTagId,
    strictModeEnabled: src.strictModeEnabled,
    autoStartBreak: src.autoStartBreak,
    keepScreenOn: src.keepScreenOn,
    soundEnabled: src.soundEnabled,
    vibrationEnabled: src.vibrationEnabled,
    pauseSoundWithTimer: src.pauseSoundWithTimer,
    reminderEnabled: src.reminderEnabled,
    liveViewEnabled: src.liveViewEnabled,
    dndEnabled: src.dndEnabled,
    hideStatusBarInFocus: src.hideStatusBarInFocus,
    dndMuteInteractiveFeedback: src.dndMuteInteractiveFeedback,
    soundMixTracks: cloneMixTracks(src.soundMixTracks),
    countdownGoal: {
      enabled: src.countdownGoal.enabled,
      title: src.countdownGoal.title,
      targetDateKey: src.countdownGoal.targetDateKey
    }
  };
}

export function normalizePlantSpecies(raw: string | undefined): PlantSpeciesId {
  if (raw === PlantSpeciesId.SAKURA) {
    return PlantSpeciesId.SAKURA;
  }
  if (raw === PlantSpeciesId.GINKGO) {
    return PlantSpeciesId.GINKGO;
  }
  if (raw === PlantSpeciesId.LOTUS) {
    return PlantSpeciesId.LOTUS;
  }
  if (raw === PlantSpeciesId.SUNFLOWER) {
    return PlantSpeciesId.SUNFLOWER;
  }
  if (raw === PlantSpeciesId.CACTUS) {
    return PlantSpeciesId.CACTUS;
  }
  return PlantSpeciesId.PINE;
}

export function getPlantSpeciesMeta(id: PlantSpeciesId | string): PlantSpeciesMeta {
  for (let i = 0; i < PLANT_SPECIES_LIST.length; i++) {
    if (PLANT_SPECIES_LIST[i].id === id) {
      return PLANT_SPECIES_LIST[i];
    }
  }
  return PLANT_SPECIES_LIST[0];
}

export function getAmbientSoundOption(id: AmbientSoundId | string): AmbientSoundOption {
  for (let i = 0; i < AMBIENT_SOUNDS.length; i++) {
    if (AMBIENT_SOUNDS[i].id === id) {
      return AMBIENT_SOUNDS[i];
    }
  }
  return AMBIENT_SOUNDS[0];
}

export function getPrimaryAmbientScene(tracks: SoundMixTrack[]): AmbientSoundOption {
  if (tracks.length === 0) {
    return AMBIENT_SOUNDS[0];
  }
  let best = tracks[0];
  for (let i = 1; i < tracks.length; i++) {
    if (tracks[i].volume > best.volume) {
      best = tracks[i];
    }
  }
  return getAmbientSoundOption(best.soundId);
}

export function formatSoundMixSummary(tracks: SoundMixTrack[]): string {
  const active = cloneMixTracks(tracks);
  if (active.length === 0) {
    return '静谧无声';
  }
  if (active.length === 1) {
    return getAmbientSoundOption(active[0].soundId).name;
  }
  const first = getAmbientSoundOption(active[0].soundId).name;
  const second = getAmbientSoundOption(active[1].soundId).name;
  if (active.length === 2) {
    return `${first} + ${second}`;
  }
  return `${first} 等 ${active.length} 种`;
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

export function getPhaseLabel(phase: TimerPhase): string {
  if (phase === TimerPhase.BREAK) {
    return '舒缓休息';
  }
  if (phase === TimerPhase.COUNT_UP) {
    return '自由计时';
  }
  return '专注生长';
}

export function getPhaseFillHex(phase: TimerPhase): string {
  if (phase === TimerPhase.BREAK) {
    return '#1D6478';
  }
  if (phase === TimerPhase.COUNT_UP) {
    return '#3B539B';
  }
  return '#236B52';
}

export function formatSeconds(totalSec: number): string {
  const safe = Math.max(0, Math.floor(totalSec));
  const hours = Math.floor(safe / 3600);
  const mins = Math.floor((safe % 3600) / 60);
  const secs = safe % 60;
  const mm = mins < 10 ? `0${mins}` : `${mins}`;
  const ss = secs < 10 ? `0${secs}` : `${secs}`;
  if (hours > 0) {
    return `${hours}:${mm}:${ss}`;
  }
  return `${mm}:${ss}`;
}

export function splitClockParts(totalSec: number): string[] {
  const safe = Math.max(0, Math.floor(totalSec));
  const hours = Math.floor(safe / 3600);
  const mins = Math.floor((safe % 3600) / 60);
  const secs = safe % 60;
  const mm = mins < 10 ? `0${mins}` : `${mins}`;
  const ss = secs < 10 ? `0${secs}` : `${secs}`;
  if (hours > 0) {
    const hh = hours < 10 ? `0${hours}` : `${hours}`;
    return [hh, mm, ss];
  }
  return [mm, ss];
}

export function formatDateKey(date: Date): string {
  const y = date.getFullYear();
  const m = date.getMonth() + 1;
  const d = date.getDate();
  const mm = m < 10 ? `0${m}` : `${m}`;
  const dd = d < 10 ? `0${d}` : `${d}`;
  return `${y}-${mm}-${dd}`;
}

export function getTodayDateKey(): string {
  return formatDateKey(new Date());
}

export function formatTimeHM(timestampMs: number): string {
  const d = new Date(timestampMs);
  const hh = d.getHours() < 10 ? `0${d.getHours()}` : `${d.getHours()}`;
  const mm = d.getMinutes() < 10 ? `0${d.getMinutes()}` : `${d.getMinutes()}`;
  return `${hh}:${mm}`;
}

export function formatMinutesReadable(minutes: number): string {
  const safe = Math.max(0, Math.round(minutes));
  if (safe < 60) {
    return `${safe} 分钟`;
  }
  const h = Math.floor(safe / 60);
  const m = safe % 60;
  return m === 0 ? `${h} 小时` : `${h} 小时 ${m} 分`;
}

export function formatEstimatedEndTime(remainingSeconds: number, nowMs: number = Date.now()): string {
  const safeSec = Math.max(0, Math.floor(remainingSeconds));
  return formatTimeHM(nowMs + safeSec * 1000);
}

export function shouldTriggerLongBreak(
  completedFocusCount: number,
  longBreakEnabled: boolean,
  interval: number = 4
): boolean {
  if (!longBreakEnabled || completedFocusCount <= 0 || interval <= 1) {
    return false;
  }
  return completedFocusCount % interval === 0;
}

export function clampDialFocusMinutes(minutes: number): number {
  const stepped = Math.round(minutes / 5) * 5;
  return Math.max(5, Math.min(120, stepped));
}

export function computeDialMinutesFromPoint(
  localX: number,
  localY: number,
  dialSize: number,
  prevMinutes: number,
  isContinuousDrag: boolean
): number {
  const cx = dialSize / 2;
  const cy = dialSize / 2;
  const dx = localX - cx;
  const dy = localY - cy;
  let angle = Math.atan2(dy, dx) + Math.PI / 2;
  if (angle < 0) {
    angle += Math.PI * 2;
  }
  const ratio = angle / (Math.PI * 2);
  const rawMinutes = ratio * 120;
  const candidate = clampDialFocusMinutes(rawMinutes <= 2.5 ? 120 : rawMinutes);

  // Prevent jarring 5m <-> 120m wrap-around jumps across 12 o'clock while dragging continuously
  if (isContinuousDrag) {
    if (prevMinutes <= 15 && candidate >= 100) {
      return 5;
    }
    if (prevMinutes >= 105 && candidate <= 20) {
      return 120;
    }
  }
  return candidate;
}

export function computeGrowthStage(progress: number, isRunning: boolean, isCompleted: boolean): number {
  if (isCompleted || progress >= 0.78) {
    return 3;
  }
  if (progress >= 0.40) {
    return 2;
  }
  if (isRunning || progress > 0.01) {
    return 1;
  }
  return 0;
}
