import {
  AppVersionInfo,
  BackupArchive,
  cloneSettings,
  computeSoftBgFromHex,
  createDefaultTags,
  CURRENT_DATA_SCHEMA_VERSION,
  DailyStat,
  FocusRecord,
  FocusTag,
  formatDateKey,
  GardenRange,
  getTodayDateKey,
  LegacyBackupShape,
  LegacyCategoryOrTag,
  LegacyFocusRecord,
  normalizePhase,
  normalizePlantSpecies,
  PlantSpeciesId,
  ResilientParseResult,
  TAG_COLOR_PALETTE,
  TagBreakdownItem,
  TimerPhase,
  TimerSettings,
  WeekComparisonSummary
} from './PomodoroModels';

const WEEKDAY_NAMES: string[] = ['日', '一', '二', '三', '四', '五', '六'];

export interface DailyGoalProgress {
  completedMinutes: number;
  goalMinutes: number;
  percent: number;
  isAchieved: boolean;
  remainingMinutes: number;
}

export interface GardenSummary {
  records: FocusRecord[];
  grownCount: number;
  witheredCount: number;
  totalMinutes: number;
}

export interface TimelineDayGroup {
  dateKey: string;
  label: string;
  totalMinutes: number;
  grownCount: number;
  items: FocusRecord[];
}

export interface SanitizedBackupData {
  settings: TimerSettings;
  tags: FocusTag[];
  records: FocusRecord[];
}

export interface SchemaMigrationPlan {
  fromSchemaVersion: number;
  toSchemaVersion: number;
  needsMigration: boolean;
  isDowngradeDetected: boolean;
  reason: string;
}

function toLegacyTag(t: FocusTag): LegacyCategoryOrTag {
  return {
    id: t.id,
    label: t.label,
    color: t.color,
    softBg: t.softBg
  };
}

function toLegacyRecord(r: FocusRecord): LegacyFocusRecord {
  return {
    id: r.id,
    tagId: r.tagId,
    tagLabel: r.tagLabel,
    tagColor: r.tagColor,
    plantId: r.plantId,
    durationMinutes: r.durationMinutes,
    startedAt: r.startedAt,
    completedAt: r.completedAt,
    dateKey: r.dateKey,
    note: r.note,
    withered: r.withered,
    mode: r.mode
  };
}

function resolveTagMeta(tags: FocusTag[], tagId: string): FocusTag {
  for (let i = 0; i < tags.length; i++) {
    if (tags[i].id === tagId) {
      return tags[i];
    }
  }
  return tags.length > 0 ? tags[0] : createDefaultTags()[0];
}

export function getDateKeyOffset(daysOffset: number, baseDate: Date = new Date()): string {
  const d = new Date(baseDate.getFullYear(), baseDate.getMonth(), baseDate.getDate() + daysOffset);
  return formatDateKey(d);
}

export function computeCountdownDays(targetDateKey: string, now: Date = new Date()): number | null {
  const trimmed = targetDateKey.trim();
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(trimmed);
  if (!match) {
    return null;
  }
  const year = Number(match[1]);
  const month = Number(match[2]) - 1;
  const day = Number(match[3]);
  const target = new Date(year, month, day);
  if (isNaN(target.getTime()) || target.getFullYear() !== year || target.getMonth() !== month || target.getDate() !== day) {
    return null;
  }
  const todayStart = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
  const diffMs = target.getTime() - todayStart;
  return Math.round(diffMs / 86400000);
}

export function formatCountdownBadge(title: string, targetDateKey: string, now: Date = new Date()): string {
  const cleanTitle = title.trim();
  if (cleanTitle.length === 0) {
    return '';
  }
  const days = computeCountdownDays(targetDateKey, now);
  if (days === null) {
    return '';
  }
  if (days > 0) {
    return `${cleanTitle} 还有 ${days} 天`;
  }
  if (days === 0) {
    return `${cleanTitle} 就在今天`;
  }
  return `${cleanTitle} 已过 ${Math.abs(days)} 天`;
}

export function getGrownRecords(records: FocusRecord[]): FocusRecord[] {
  const list: FocusRecord[] = [];
  for (let i = 0; i < records.length; i++) {
    if (!records[i].withered) {
      list.push(records[i]);
    }
  }
  return list;
}

export function computeTodayMinutes(records: FocusRecord[], todayKey: string = getTodayDateKey()): number {
  let total = 0;
  for (let i = 0; i < records.length; i++) {
    const r = records[i];
    if (!r.withered && r.dateKey === todayKey) {
      total += r.durationMinutes;
    }
  }
  return total;
}

export function computeTodayGrownCount(records: FocusRecord[], todayKey: string = getTodayDateKey()): number {
  let count = 0;
  for (let i = 0; i < records.length; i++) {
    const r = records[i];
    if (!r.withered && r.dateKey === todayKey) {
      count += 1;
    }
  }
  return count;
}

export function computeDailyGoalProgress(
  records: FocusRecord[],
  goalMinutes: number,
  todayKey: string = getTodayDateKey()
): DailyGoalProgress {
  const safeGoal = Math.max(15, Math.min(480, Math.round(goalMinutes)));
  const completed = computeTodayMinutes(records, todayKey);
  const percent = Math.min(100, Math.round((completed / safeGoal) * 100));
  return {
    completedMinutes: completed,
    goalMinutes: safeGoal,
    percent: percent,
    isAchieved: completed >= safeGoal,
    remainingMinutes: Math.max(0, safeGoal - completed)
  };
}

export function computeCurrentStreak(records: FocusRecord[], now: Date = new Date()): number {
  const activeDates: Set<string> = new Set();
  for (let i = 0; i < records.length; i++) {
    if (!records[i].withered && records[i].durationMinutes > 0) {
      activeDates.add(records[i].dateKey);
    }
  }
  if (activeDates.size === 0) {
    return 0;
  }
  let streak = 0;
  let offset = 0;
  if (!activeDates.has(getDateKeyOffset(0, now))) {
    if (activeDates.has(getDateKeyOffset(-1, now))) {
      offset = -1;
    } else {
      return 0;
    }
  }
  while (activeDates.has(getDateKeyOffset(offset, now))) {
    streak += 1;
    offset -= 1;
  }
  return streak;
}

export function computeGardenSummary(
  records: FocusRecord[],
  range: GardenRange,
  now: Date = new Date()
): GardenSummary {
  const allowedKeys: Set<string> = new Set();
  const days = range === GardenRange.TODAY ? 1 : (range === GardenRange.WEEK ? 7 : 30);
  for (let i = 0; i < days; i++) {
    allowedKeys.add(getDateKeyOffset(-i, now));
  }
  const filtered: FocusRecord[] = [];
  let grown = 0;
  let withered = 0;
  let totalMin = 0;
  for (let i = 0; i < records.length; i++) {
    const r = records[i];
    if (allowedKeys.has(r.dateKey)) {
      filtered.push(r);
      if (r.withered) {
        withered += 1;
      } else {
        grown += 1;
        totalMin += r.durationMinutes;
      }
    }
  }
  filtered.sort((a: FocusRecord, b: FocusRecord) => b.completedAt - a.completedAt);
  return {
    records: filtered,
    grownCount: grown,
    witheredCount: withered,
    totalMinutes: totalMin
  };
}

export function buildTimelineGroups(
  records: FocusRecord[],
  maxGroups: number = 7,
  now: Date = new Date()
): TimelineDayGroup[] {
  const todayKey = formatDateKey(now);
  const yesterdayKey = getDateKeyOffset(-1, now);
  const sorted = records.slice().sort((a: FocusRecord, b: FocusRecord) => b.completedAt - a.completedAt);

  const groupMap: Map<string, TimelineDayGroup> = new Map();
  const order: string[] = [];

  for (let i = 0; i < sorted.length; i++) {
    const rec = sorted[i];
    let grp = groupMap.get(rec.dateKey);
    if (!grp) {
      if (order.length >= maxGroups) {
        continue;
      }
      let label = rec.dateKey;
      if (rec.dateKey === todayKey) {
        label = '今天';
      } else if (rec.dateKey === yesterdayKey) {
        label = '昨天';
      } else if (rec.dateKey.length >= 10) {
        const m = Number(rec.dateKey.substring(5, 7));
        const d = Number(rec.dateKey.substring(8, 10));
        label = `${m}月${d}日`;
      }
      grp = {
        dateKey: rec.dateKey,
        label: label,
        totalMinutes: 0,
        grownCount: 0,
        items: []
      };
      groupMap.set(rec.dateKey, grp);
      order.push(rec.dateKey);
    }
    grp.items.push(rec);
    if (!rec.withered) {
      grp.totalMinutes += rec.durationMinutes;
      grp.grownCount += 1;
    }
  }

  const result: TimelineDayGroup[] = [];
  for (let i = 0; i < order.length; i++) {
    const g = groupMap.get(order[i]);
    if (g) {
      result.push(g);
    }
  }
  return result;
}

export function computeDailyStatsRange(
  records: FocusRecord[],
  daysCount: number = 7,
  now: Date = new Date()
): DailyStat[] {
  const stats: DailyStat[] = [];
  const todayKey = formatDateKey(now);
  const safeDays = Math.max(1, Math.min(30, daysCount));
  for (let i = safeDays - 1; i >= 0; i--) {
    const d = new Date(now.getFullYear(), now.getMonth(), now.getDate() - i);
    const key = formatDateKey(d);
    let mins = 0;
    let count = 0;
    for (let j = 0; j < records.length; j++) {
      const r = records[j];
      if (!r.withered && r.dateKey === key) {
        mins += r.durationMinutes;
        count += 1;
      }
    }
    const shortDate = `${d.getMonth() + 1}/${d.getDate()}`;
    stats.push({
      dateKey: key,
      weekdayLabel: key === todayKey ? '今' : WEEKDAY_NAMES[d.getDay()],
      shortDate: shortDate,
      totalMinutes: mins,
      grownCount: count,
      isToday: key === todayKey
    });
  }
  return stats;
}

export function computeWeekOverWeekSummary(records: FocusRecord[], now: Date = new Date()): WeekComparisonSummary {
  const thisWeekKeys: Set<string> = new Set();
  const lastWeekKeys: Set<string> = new Set();
  for (let i = 0; i < 7; i++) {
    thisWeekKeys.add(getDateKeyOffset(-i, now));
    lastWeekKeys.add(getDateKeyOffset(-(i + 7), now));
  }
  let thisWeek = 0;
  let lastWeek = 0;
  for (let i = 0; i < records.length; i++) {
    const r = records[i];
    if (r.withered) {
      continue;
    }
    if (thisWeekKeys.has(r.dateKey)) {
      thisWeek += r.durationMinutes;
    } else if (lastWeekKeys.has(r.dateKey)) {
      lastWeek += r.durationMinutes;
    }
  }
  const delta = thisWeek - lastWeek;
  const hasLastWeek = lastWeek > 0;
  const deltaPercent = hasLastWeek ? Math.round((delta / lastWeek) * 100) : 0;
  return {
    thisWeekMinutes: thisWeek,
    lastWeekMinutes: lastWeek,
    deltaMinutes: delta,
    deltaPercent: deltaPercent,
    hasLastWeekData: hasLastWeek
  };
}

export function computeTagBreakdown(records: FocusRecord[], tags: FocusTag[]): TagBreakdownItem[] {
  const minutesByTag: Map<string, number> = new Map();
  const countByTag: Map<string, number> = new Map();
  const labelByTag: Map<string, string> = new Map();
  const colorByTag: Map<string, string> = new Map();
  let totalMinutes = 0;

  for (let i = 0; i < records.length; i++) {
    const r = records[i];
    if (r.withered) {
      continue;
    }
    const id = r.tagId || 'study';
    minutesByTag.set(id, (minutesByTag.get(id) ?? 0) + r.durationMinutes);
    countByTag.set(id, (countByTag.get(id) ?? 0) + 1);
    if (!labelByTag.has(id)) {
      const matched = resolveTagMeta(tags, id);
      const exact = tags.some((t: FocusTag) => t.id === id);
      labelByTag.set(id, exact ? matched.label : (r.tagLabel || matched.label));
      colorByTag.set(id, exact ? matched.color : (r.tagColor || matched.color));
    }
    totalMinutes += r.durationMinutes;
  }

  const items: TagBreakdownItem[] = [];
  minutesByTag.forEach((mins: number, tagId: string) => {
    items.push({
      tagId: tagId,
      label: labelByTag.get(tagId) ?? '学习',
      color: colorByTag.get(tagId) ?? TAG_COLOR_PALETTE[0],
      minutes: mins,
      count: countByTag.get(tagId) ?? 0,
      percent: totalMinutes > 0 ? Math.round((mins / totalMinutes) * 100) : 0
    });
  });

  items.sort((a: TagBreakdownItem, b: TagBreakdownItem) => b.minutes - a.minutes);
  return items;
}

export function evaluateSchemaMigration(storedSchemaVersion: number): SchemaMigrationPlan {
  const safeStored = Number.isFinite(storedSchemaVersion) && storedSchemaVersion > 0
    ? Math.floor(storedSchemaVersion)
    : 0;
  if (safeStored > CURRENT_DATA_SCHEMA_VERSION) {
    return {
      fromSchemaVersion: safeStored,
      toSchemaVersion: CURRENT_DATA_SCHEMA_VERSION,
      needsMigration: false,
      isDowngradeDetected: true,
      reason: `检测到高版本数据格式 (v${safeStored} > v${CURRENT_DATA_SCHEMA_VERSION})，保留原数据避免降级覆盖`
    };
  }
  if (safeStored < CURRENT_DATA_SCHEMA_VERSION) {
    return {
      fromSchemaVersion: safeStored,
      toSchemaVersion: CURRENT_DATA_SCHEMA_VERSION,
      needsMigration: true,
      isDowngradeDetected: false,
      reason: safeStored === 0
        ? `初始化数据架构至 v${CURRENT_DATA_SCHEMA_VERSION}`
        : `自动升级数据架构 v${safeStored} -> v${CURRENT_DATA_SCHEMA_VERSION}`
    };
  }
  return {
    fromSchemaVersion: safeStored,
    toSchemaVersion: CURRENT_DATA_SCHEMA_VERSION,
    needsMigration: false,
    isDowngradeDetected: false,
    reason: `当前数据架构已是最新 v${CURRENT_DATA_SCHEMA_VERSION}`
  };
}

export function sanitizeTagsList(raw: LegacyCategoryOrTag[]): FocusTag[] {
  const result: FocusTag[] = [];
  const seenIds: Set<string> = new Set();
  for (let i = 0; i < raw.length; i++) {
    const item = raw[i];
    if (!item || typeof item.id !== 'string' || typeof item.label !== 'string') {
      continue;
    }
    const id = item.id.trim();
    const label = item.label.trim().substring(0, 10);
    if (!id || !label || seenIds.has(id)) {
      continue;
    }
    const color = typeof item.color === 'string' && /^#[0-9A-Fa-f]{6}$/.test(item.color.trim())
      ? item.color.trim().toUpperCase()
      : TAG_COLOR_PALETTE[result.length % TAG_COLOR_PALETTE.length];
    seenIds.add(id);
    result.push({
      id: id,
      label: label,
      color: color,
      softBg: computeSoftBgFromHex(color)
    });
  }
  return result.length > 0 ? result : createDefaultTags();
}

export function resilientParseTags(rawJson: string): ResilientParseResult<FocusTag> {
  if (!rawJson || rawJson.trim().length === 0) {
    return { items: [], corrupted: false, droppedCount: 0, repairedCount: 0 };
  }
  try {
    const parsed = JSON.parse(rawJson) as Object;
    if (!Array.isArray(parsed)) {
      return { items: [], corrupted: true, droppedCount: 0, repairedCount: 0 };
    }
    const rawArr = parsed as LegacyCategoryOrTag[];
    const cleaned = sanitizeTagsList(rawArr);
    return {
      items: cleaned,
      corrupted: false,
      droppedCount: Math.max(0, rawArr.length - cleaned.length),
      repairedCount: 0
    };
  } catch (err) {
    return { items: [], corrupted: true, droppedCount: 0, repairedCount: 0 };
  }
}

export function sanitizeRecordsList(raw: LegacyFocusRecord[], tags: FocusTag[]): FocusRecord[] {
  const result: FocusRecord[] = [];
  const seenIds: Set<string> = new Set();
  const fallbackTag = tags.length > 0 ? tags[0] : createDefaultTags()[0];

  for (let i = 0; i < raw.length; i++) {
    const r = raw[i];
    if (!r || typeof r !== 'object') {
      continue;
    }
    const id = typeof r.id === 'string' && r.id.trim().length > 0
      ? r.id.trim()
      : `rec_mig_${i}_${Date.now()}`;
    if (seenIds.has(id)) {
      continue;
    }
    const completedAt = typeof r.completedAt === 'number' && !isNaN(r.completedAt) && r.completedAt > 0
      ? Math.floor(r.completedAt)
      : Date.now();
    const durationMinutes = typeof r.durationMinutes === 'number' && !isNaN(r.durationMinutes) && r.durationMinutes > 0
      ? Math.max(1, Math.min(240, Math.round(r.durationMinutes)))
      : 25;
    const startedAt = typeof r.startedAt === 'number' && !isNaN(r.startedAt) && r.startedAt > 0 && r.startedAt <= completedAt
      ? Math.floor(r.startedAt)
      : Math.max(0, completedAt - durationMinutes * 60000);
    const dateKey = typeof r.dateKey === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(r.dateKey)
      ? r.dateKey
      : formatDateKey(new Date(completedAt));

    // Migrate legacy v1-v5 category/taskTitle seamlessly into FocusTag + note
    const rawTagId = typeof r.tagId === 'string' && r.tagId.trim().length > 0
      ? r.tagId.trim()
      : (typeof r.category === 'string' && r.category.trim().length > 0 ? r.category.trim() : fallbackTag.id);
    const resolvedTag = resolveTagMeta(tags, rawTagId);
    const matchedExact = tags.some((t: FocusTag) => t.id === rawTagId);
    const rawSnapshotLabel = typeof r.tagLabel === 'string' ? r.tagLabel.trim() : '';
    const tagId = matchedExact ? resolvedTag.id : (rawSnapshotLabel.length > 0 ? rawTagId : fallbackTag.id);
    const tagLabel = rawSnapshotLabel.length > 0
      ? rawSnapshotLabel.substring(0, 12)
      : resolvedTag.label;
    const tagColor = typeof r.tagColor === 'string' && /^#[0-9A-Fa-f]{6}$/.test(r.tagColor.trim())
      ? r.tagColor.trim().toUpperCase()
      : resolvedTag.color;

    let note = '';
    if (typeof r.note === 'string' && r.note.trim().length > 0) {
      note = r.note.trim().substring(0, 120);
    } else if (typeof r.reflectionNote === 'string' && r.reflectionNote.trim().length > 0) {
      note = r.reflectionNote.trim().substring(0, 120);
    } else if (typeof r.taskTitle === 'string' && r.taskTitle.trim().length > 0 && r.taskTitle.trim() !== '自由专注') {
      note = r.taskTitle.trim().substring(0, 120);
    }

    const plantId: PlantSpeciesId = r.plantId
      ? normalizePlantSpecies(r.plantId)
      : PlantSpeciesId.PINE;

    seenIds.add(id);
    result.push({
      id: id,
      tagId: tagId,
      tagLabel: tagLabel,
      tagColor: tagColor,
      plantId: plantId,
      durationMinutes: durationMinutes,
      startedAt: startedAt,
      completedAt: completedAt,
      dateKey: dateKey,
      note: note,
      withered: r.withered === true,
      mode: typeof r.mode === 'string' ? normalizePhase(r.mode) : TimerPhase.FOCUS
    });
  }

  result.sort((a: FocusRecord, b: FocusRecord) => b.completedAt - a.completedAt);
  return result.slice(0, 1500);
}

export function resilientParseRecords(rawJson: string, tags: FocusTag[]): ResilientParseResult<FocusRecord> {
  if (!rawJson || rawJson.trim().length === 0) {
    return { items: [], corrupted: false, droppedCount: 0, repairedCount: 0 };
  }
  try {
    const parsed = JSON.parse(rawJson) as Object;
    if (!Array.isArray(parsed)) {
      return { items: [], corrupted: true, droppedCount: 0, repairedCount: 0 };
    }
    const rawArr = parsed as LegacyFocusRecord[];
    const cleaned = sanitizeRecordsList(rawArr, tags);
    return {
      items: cleaned,
      corrupted: false,
      droppedCount: Math.max(0, rawArr.length - cleaned.length),
      repairedCount: 0
    };
  } catch (err) {
    return { items: [], corrupted: true, droppedCount: 0, repairedCount: 0 };
  }
}

export function buildCleanBackupArchive(
  settings: TimerSettings,
  tags: FocusTag[],
  records: FocusRecord[],
  appVersion?: AppVersionInfo
): BackupArchive {
  const cleanTags = sanitizeTagsList(tags.map(toLegacyTag));
  const cleanRecords = sanitizeRecordsList(records.map(toLegacyRecord), cleanTags);
  return {
    version: 3,
    schemaVersion: CURRENT_DATA_SCHEMA_VERSION,
    appVersionCode: appVersion ? appVersion.versionCode : undefined,
    appVersionName: appVersion ? appVersion.versionName : undefined,
    exportedAt: new Date().toISOString(),
    settings: cloneSettings(settings),
    tags: cleanTags,
    records: cleanRecords
  };
}

export function sanitizeRestoredBackupArchive(
  parsed: LegacyBackupShape,
  fallbackSettings: TimerSettings,
  fallbackTags: FocusTag[]
): SanitizedBackupData | null {
  if (!parsed || typeof parsed !== 'object') {
    return null;
  }
  const rawTags: LegacyCategoryOrTag[] = Array.isArray(parsed.tags)
    ? parsed.tags
    : (Array.isArray(parsed.categories) ? parsed.categories : fallbackTags.map(toLegacyTag));
  const cleanTags = sanitizeTagsList(rawTags);
  const cleanRecords = Array.isArray(parsed.records)
    ? sanitizeRecordsList(parsed.records, cleanTags)
    : [];
  const mergedSettings = parsed.settings ? parsed.settings : fallbackSettings;
  return {
    settings: mergedSettings,
    tags: cleanTags,
    records: cleanRecords
  };
}

export function mergeRestoredBackupData(
  localTags: FocusTag[],
  localRecords: FocusRecord[],
  restored: SanitizedBackupData
): SanitizedBackupData {
  // Merge tags (restored first, then preserve unique local tags)
  const mergedTagList: FocusTag[] = [];
  const seenTagIds: Set<string> = new Set();
  for (let i = 0; i < restored.tags.length; i++) {
    const t = restored.tags[i];
    if (!seenTagIds.has(t.id)) {
      seenTagIds.add(t.id);
      mergedTagList.push(t);
    }
  }
  for (let i = 0; i < localTags.length; i++) {
    const t = localTags[i];
    if (!seenTagIds.has(t.id)) {
      seenTagIds.add(t.id);
      mergedTagList.push(t);
    }
  }
  const finalTags = sanitizeTagsList(mergedTagList.map(toLegacyTag));

  // Merge records by id
  const mergedRecs: FocusRecord[] = [];
  const seenRecIds: Set<string> = new Set();
  for (let i = 0; i < restored.records.length; i++) {
    const r = restored.records[i];
    if (!seenRecIds.has(r.id)) {
      seenRecIds.add(r.id);
      mergedRecs.push(r);
    }
  }
  for (let i = 0; i < localRecords.length; i++) {
    const r = localRecords[i];
    if (!seenRecIds.has(r.id)) {
      seenRecIds.add(r.id);
      mergedRecs.push(r);
    }
  }
  const finalRecords = sanitizeRecordsList(mergedRecs.map(toLegacyRecord), finalTags);
  return {
    settings: restored.settings,
    tags: finalTags,
    records: finalRecords
  };
}
