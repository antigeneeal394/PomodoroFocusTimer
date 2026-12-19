import {
  CATEGORY_LIST,
  CategoryMeta,
  CategoryStat,
  DailyStat,
  FocusMoodTag,
  FocusRecord,
  FocusTask,
  formatDateKey,
  formatTimeHM,
  getCategoryMeta,
  getMoodMeta,
  getWeekdayShort,
  HeatmapCell,
  QualitySummary,
  TimerPhase,
  TimerSettings
} from './PomodoroModels';

export interface TodaySummary {
  pomodoros: number;
  minutes: number;
}

export interface TaskCategoryGroup {
  category: string;
  label: string;
  color: string;
  tasks: FocusTask[];
}

export interface DailyGoalProgress {
  completedMinutes: number;
  goalMinutes: number;
  percent: number;
  isAchieved: boolean;
  remainingMinutes: number;
}

export function shouldActivateDnd(
  settings: TimerSettings,
  phase: TimerPhase,
  isRunning: boolean
): boolean {
  return settings.dndEnabled && isRunning && (phase === TimerPhase.FOCUS || phase === TimerPhase.COUNT_UP);
}

export function stepFocusMinutesValue(current: number, increase: boolean): number {
  if (increase) {
    if (current < 5) {
      return current + 1;
    }
    return Math.min(90, current + 5);
  }
  if (current <= 5) {
    return Math.max(1, current - 1);
  }
  return current - 5;
}

export function stepBreakMinutesValue(current: number, increase: boolean): number {
  if (increase) {
    if (current < 5) {
      return current + 1;
    }
    return Math.min(60, current + 5);
  }
  if (current <= 5) {
    return Math.max(1, current - 1);
  }
  return current - 5;
}

export function stepDailyGoalMinutes(current: number, increase: boolean): number {
  if (increase) {
    return Math.min(480, current + 30);
  }
  return Math.max(30, current - 30);
}

export function computeRemainingSeconds(targetEndTimeMs: number, nowMs: number): number {
  if (targetEndTimeMs <= 0) {
    return 0;
  }
  const diffMs = targetEndTimeMs - nowMs;
  return Math.max(0, Math.ceil(diffMs / 1000));
}

export function computeElapsedSeconds(startTimeMs: number, nowMs: number): number {
  if (startTimeMs <= 0) {
    return 0;
  }
  const diffMs = nowMs - startTimeMs;
  return Math.max(0, Math.floor(diffMs / 1000));
}

export function computeDailyGoalProgress(todayMinutes: number, goalMinutes: number): DailyGoalProgress {
  const safeGoal = Math.max(15, goalMinutes);
  const safeDone = Math.max(0, todayMinutes);
  const percent = Math.min(100, Math.round((safeDone / safeGoal) * 100));
  return {
    completedMinutes: safeDone,
    goalMinutes: safeGoal,
    percent: percent,
    isAchieved: safeDone >= safeGoal,
    remainingMinutes: Math.max(0, safeGoal - safeDone)
  };
}

export function resetDailyRepeatTasksForDate(tasks: FocusTask[], todayKey: string): FocusTask[] {
  const result: FocusTask[] = [];
  for (let i = 0; i < tasks.length; i++) {
    const t = tasks[i];
    if (t.isDailyRepeat && t.lastResetDateKey !== todayKey) {
      result.push({
        id: t.id,
        title: t.title,
        note: t.note,
        category: t.category,
        estimatedPomodoros: t.estimatedPomodoros,
        completedPomodoros: 0,
        isCompleted: false,
        createdAt: t.createdAt,
        isDailyRepeat: true,
        lastResetDateKey: todayKey,
        isDemo: t.isDemo
      });
    } else {
      result.push(t);
    }
  }
  return result;
}

export function filterTasksByQuery(tasks: FocusTask[], query: string): FocusTask[] {
  const q = query.trim().toLowerCase();
  if (q.length === 0) {
    return tasks;
  }
  return tasks.filter((t: FocusTask) =>
    t.title.toLowerCase().includes(q) || t.note.toLowerCase().includes(q)
  );
}

export function filterCategoriesByQuery(categories: CategoryMeta[], query: string): CategoryMeta[] {
  const q = query.trim().toLowerCase();
  if (q.length === 0) {
    return categories;
  }
  return categories.filter((c: CategoryMeta) => c.label.toLowerCase().includes(q));
}

export function groupTasksByCategory(
  tasks: FocusTask[],
  categories: CategoryMeta[] = CATEGORY_LIST
): TaskCategoryGroup[] {
  const groups: TaskCategoryGroup[] = [];
  const knownIds: Set<string> = new Set();

  for (let c = 0; c < categories.length; c++) {
    const meta = categories[c];
    knownIds.add(meta.id);
    const matched: FocusTask[] = [];
    for (let i = 0; i < tasks.length; i++) {
      if (tasks[i].category === meta.id) {
        matched.push(tasks[i]);
      }
    }
    if (matched.length > 0) {
      groups.push({
        category: meta.id,
        label: meta.label,
        color: meta.color,
        tasks: matched
      });
    }
  }

  // Fallback bucket for any task referencing a removed category so no task ever disappears
  const orphanTasks: FocusTask[] = [];
  for (let i = 0; i < tasks.length; i++) {
    if (!knownIds.has(tasks[i].category)) {
      orphanTasks.push(tasks[i]);
    }
  }
  if (orphanTasks.length > 0) {
    groups.push({
      category: '_other',
      label: '其他',
      color: '#8E95A3',
      tasks: orphanTasks
    });
  }
  return groups;
}

export function stripDemoTasks(tasks: FocusTask[]): FocusTask[] {
  return tasks.filter((t: FocusTask) => t.isDemo !== true);
}

export function stripDemoRecords(records: FocusRecord[]): FocusRecord[] {
  return records.filter((r: FocusRecord) => r.isDemo !== true);
}

export function computeTodaySummary(records: FocusRecord[], todayKey: string): TodaySummary {
  let pomodoros = 0;
  let minutes = 0;
  for (let i = 0; i < records.length; i++) {
    if (records[i].dateKey === todayKey) {
      pomodoros += 1;
      minutes += records[i].durationMinutes;
    }
  }
  return { pomodoros, minutes };
}

export function computeStreakDays(records: FocusRecord[], referenceDate: Date): number {
  const daySet: Set<string> = new Set();
  for (let i = 0; i < records.length; i++) {
    daySet.add(records[i].dateKey);
  }
  if (daySet.size === 0) {
    return 0;
  }

  const getOffsetKey = (daysAgo: number): string => {
    const d = new Date(referenceDate.getTime());
    d.setHours(12, 0, 0, 0);
    d.setDate(d.getDate() - daysAgo);
    return formatDateKey(d);
  };

  let streak = 0;
  let offset = 0;
  if (!daySet.has(getOffsetKey(0))) {
    offset = 1;
  }
  while (daySet.has(getOffsetKey(offset))) {
    streak += 1;
    offset += 1;
  }
  return streak;
}

export function computeRangeStats(records: FocusRecord[], referenceDate: Date, dayCount: number): DailyStat[] {
  const result: DailyStat[] = [];
  const safeDays = Math.max(1, dayCount);
  const todayBase = new Date(referenceDate.getTime());
  todayBase.setHours(12, 0, 0, 0);
  const todayKey = formatDateKey(todayBase);

  for (let daysAgo = safeDays - 1; daysAgo >= 0; daysAgo--) {
    const d = new Date(todayBase.getTime());
    d.setDate(d.getDate() - daysAgo);
    const key = formatDateKey(d);
    let mins = 0;
    let count = 0;
    for (let i = 0; i < records.length; i++) {
      if (records[i].dateKey === key) {
        mins += records[i].durationMinutes;
        count += 1;
      }
    }
    result.push({
      dateKey: key,
      weekdayLabel: daysAgo === 0 ? '今天' : (safeDays <= 7 ? getWeekdayShort(d) : `${d.getDate()}日`),
      shortDate: `${d.getMonth() + 1}/${d.getDate()}`,
      totalMinutes: mins,
      pomodoroCount: count,
      isToday: key === todayKey
    });
  }
  return result;
}

export function computeWeeklyStats(records: FocusRecord[], referenceDate: Date): DailyStat[] {
  return computeRangeStats(records, referenceDate, 7);
}

export function computeHeatmapCells(records: FocusRecord[], referenceDate: Date, weeks: number = 12): HeatmapCell[] {
  const totalDays = Math.max(1, weeks) * 7;
  const dayStats = computeRangeStats(records, referenceDate, totalDays);
  const cells: HeatmapCell[] = [];
  for (let i = 0; i < dayStats.length; i++) {
    const st = dayStats[i];
    let level = 0;
    if (st.totalMinutes >= 120) {
      level = 4;
    } else if (st.totalMinutes >= 60) {
      level = 3;
    } else if (st.totalMinutes >= 26) {
      level = 2;
    } else if (st.totalMinutes > 0) {
      level = 1;
    }
    cells.push({
      dateKey: st.dateKey,
      shortDate: st.shortDate,
      totalMinutes: st.totalMinutes,
      pomodoroCount: st.pomodoroCount,
      level: level,
      isToday: st.isToday
    });
  }
  return cells;
}

export function computeCategoryStats(
  records: FocusRecord[],
  categories: CategoryMeta[] = CATEGORY_LIST
): CategoryStat[] {
  let totalMins = 0;
  const knownIds: Set<string> = new Set();
  for (let i = 0; i < records.length; i++) {
    totalMins += records[i].durationMinutes;
  }

  const list: CategoryStat[] = [];
  for (let c = 0; c < categories.length; c++) {
    const meta = categories[c];
    knownIds.add(meta.id);
    let mins = 0;
    let count = 0;
    for (let i = 0; i < records.length; i++) {
      if (records[i].category === meta.id) {
        mins += records[i].durationMinutes;
        count += 1;
      }
    }
    if (mins > 0) {
      list.push({
        category: meta.id,
        label: meta.label,
        color: meta.color,
        totalMinutes: mins,
        pomodoroCount: count,
        ratio: totalMins > 0 ? mins / totalMins : 0
      });
    }
  }

  // Group records whose category was deleted under "其他"
  let otherMins = 0;
  let otherCount = 0;
  for (let i = 0; i < records.length; i++) {
    if (!knownIds.has(records[i].category)) {
      otherMins += records[i].durationMinutes;
      otherCount += 1;
    }
  }
  if (otherMins > 0) {
    list.push({
      category: '_other',
      label: '其他',
      color: '#8E95A3',
      totalMinutes: otherMins,
      pomodoroCount: otherCount,
      ratio: totalMins > 0 ? otherMins / totalMins : 0
    });
  }

  list.sort((a: CategoryStat, b: CategoryStat) => b.totalMinutes - a.totalMinutes);
  return list;
}

export function computeQualitySummary(records: FocusRecord[]): QualitySummary {
  let flowCount = 0;
  let steadyCount = 0;
  let distractedCount = 0;
  let totalInterruptions = 0;

  for (let i = 0; i < records.length; i++) {
    const rec = records[i];
    if (rec.moodTag === FocusMoodTag.FLOW) {
      flowCount += 1;
    } else if (rec.moodTag === FocusMoodTag.STEADY) {
      steadyCount += 1;
    } else if (rec.moodTag === FocusMoodTag.DISTRACTED) {
      distractedCount += 1;
    }
    if (typeof rec.interruptions === 'number' && rec.interruptions > 0) {
      totalInterruptions += rec.interruptions;
    }
  }

  const taggedTotal = flowCount + steadyCount + distractedCount;
  const flowRatePercent = taggedTotal > 0 ? Math.round(((flowCount + steadyCount) / taggedTotal) * 100) : 0;

  return {
    flowCount,
    steadyCount,
    distractedCount,
    taggedTotal,
    totalInterruptions,
    flowRatePercent
  };
}

export function buildRecordsCsv(
  records: FocusRecord[],
  categories: CategoryMeta[] = CATEGORY_LIST
): string {
  const escapeCsv = (val: string): string => {
    const safe = val.replace(/"/g, '""');
    return `"${safe}"`;
  };
  const lines: string[] = ['\uFEFF日期,完成时间,任务名称,分类,专注时长(分钟),专注状态,中断次数,备注'];
  for (let i = 0; i < records.length; i++) {
    const r = records[i];
    const catLabel = getCategoryMeta(r.category, categories).label;
    const moodMeta = r.moodTag ? getMoodMeta(r.moodTag) : null;
    const moodLabel = moodMeta ? moodMeta.label : '';
    const interruptions = typeof r.interruptions === 'number' ? r.interruptions : 0;
    const note = r.reflectionNote ? r.reflectionNote : '';
    lines.push([
      r.dateKey,
      formatTimeHM(r.completedAt),
      escapeCsv(r.taskTitle),
      catLabel,
      `${r.durationMinutes}`,
      moodLabel,
      `${interruptions}`,
      escapeCsv(note)
    ].join(','));
  }
  return lines.join('\r\n');
}
