import {
  AppVersionInfo,
  AutoSnapshotFrequency,
  BackupArchive,
  buildSoftBgHex,
  CATEGORY_LIST,
  CategoryMeta,
  CategoryStat,
  cloneCategories,
  cloneSettings,
  cloneThoughts,
  CURRENT_DATA_SCHEMA_VERSION,
  DailyStat,
  FocusBadgeItem,
  FocusMoodTag,
  FocusRecord,
  FocusTask,
  FocusThoughtItem,
  formatDateKey,
  formatTimeHM,
  getCategoryMeta,
  getMoodMeta,
  getPriorityMeta,
  getWeekdayShort,
  HeatmapCell,
  normalizeCategory,
  normalizeMoodTag,
  normalizePriority,
  QualitySummary,
  ResilientParseResult,
  SNAPSHOT_TRIGGER_PRE_UPGRADE,
  SnapshotEntryMeta,
  SubtaskProgress,
  TaskPlanSummary,
  TaskSubtask,
  TimeOfDaySummary,
  TimerPhase,
  TimerSettings,
  TimeSlotStat,
  UpgradeEvaluation,
  WeekComparisonSummary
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

export function stepLongBreakMinutesValue(current: number, increase: boolean): number {
  if (increase) {
    return Math.min(60, current + 5);
  }
  return Math.max(10, current - 5);
}

export function shouldTriggerLongBreak(todayCompletedPomodoros: number, longBreakEnabled: boolean): boolean {
  return longBreakEnabled && todayCompletedPomodoros > 0 && todayCompletedPomodoros % 4 === 0;
}

export function stepDailyGoalMinutes(current: number, increase: boolean): number {
  if (increase) {
    return Math.min(480, current + 30);
  }
  return Math.max(30, current - 30);
}

export function computeSubtaskProgress(subtasks?: TaskSubtask[]): SubtaskProgress {
  if (!subtasks || subtasks.length === 0) {
    return { total: 0, completed: 0, allDone: false };
  }
  let completed = 0;
  for (let i = 0; i < subtasks.length; i++) {
    if (subtasks[i].done) {
      completed += 1;
    }
  }
  return {
    total: subtasks.length,
    completed: completed,
    allDone: subtasks.length > 0 && completed === subtasks.length
  };
}

export function sanitizeSubtasks(raw?: Partial<TaskSubtask>[]): TaskSubtask[] {
  if (!Array.isArray(raw) || raw.length === 0) {
    return [];
  }
  const result: TaskSubtask[] = [];
  const seenIds: Set<string> = new Set();
  const maxItems = 12;
  for (let i = 0; i < raw.length && result.length < maxItems; i++) {
    const item = raw[i];
    if (!item || typeof item !== 'object' || typeof item.title !== 'string') {
      continue;
    }
    const title = item.title.trim();
    if (title.length === 0) {
      continue;
    }
    const sid = typeof item.id === 'string' && item.id.trim().length > 0
      ? item.id.trim()
      : `sub_${i}_${title.length}`;
    if (seenIds.has(sid)) {
      continue;
    }
    seenIds.add(sid);
    result.push({
      id: sid,
      title: title.length > 50 ? title.substring(0, 50) : title,
      done: item.done === true
    });
  }
  return result;
}

export function sanitizeThoughts(raw?: Partial<FocusThoughtItem>[]): FocusThoughtItem[] {
  if (!Array.isArray(raw) || raw.length === 0) {
    return [];
  }
  const result: FocusThoughtItem[] = [];
  const seenIds: Set<string> = new Set();
  const maxItems = 50;
  const fallbackNow = Date.now();
  for (let i = 0; i < raw.length; i++) {
    const item = raw[i];
    if (!item || typeof item !== 'object' || typeof item.content !== 'string') {
      continue;
    }
    const content = item.content.trim();
    if (content.length === 0) {
      continue;
    }
    const tid = typeof item.id === 'string' && item.id.trim().length > 0
      ? item.id.trim()
      : `thought_${fallbackNow}_${i}`;
    if (seenIds.has(tid)) {
      continue;
    }
    seenIds.add(tid);
    const createdAt = typeof item.createdAt === 'number' && !isNaN(item.createdAt) && isFinite(item.createdAt) && item.createdAt > 0
      ? Math.round(item.createdAt)
      : fallbackNow;
    result.push({
      id: tid,
      content: content.length > 120 ? content.substring(0, 120) : content,
      createdAt: createdAt,
      taskId: typeof item.taskId === 'string' && item.taskId.trim().length > 0 ? item.taskId.trim() : undefined
    });
  }
  result.sort((a: FocusThoughtItem, b: FocusThoughtItem) => b.createdAt - a.createdAt);
  return result.length > maxItems ? result.slice(0, maxItems) : result;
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
      const resetSubs: TaskSubtask[] = [];
      if (t.subtasks && t.subtasks.length > 0) {
        for (let j = 0; j < t.subtasks.length; j++) {
          resetSubs.push({
            id: t.subtasks[j].id,
            title: t.subtasks[j].title,
            done: false
          });
        }
      }
      result.push({
        id: t.id,
        title: t.title,
        note: t.note,
        category: t.category,
        priority: normalizePriority(t.priority),
        subtasks: resetSubs.length > 0 ? resetSubs : undefined,
        estimatedPomodoros: t.estimatedPomodoros,
        completedPomodoros: 0,
        isCompleted: false,
        createdAt: t.createdAt,
        isDailyRepeat: true,
        lastResetDateKey: todayKey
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

export function sortTasksByPriority(tasks: FocusTask[]): FocusTask[] {
  return tasks.slice().sort((a: FocusTask, b: FocusTask) => {
    if (a.isCompleted !== b.isCompleted) {
      return a.isCompleted ? 1 : -1;
    }
    const wa = getPriorityMeta(a.priority).weight;
    const wb = getPriorityMeta(b.priority).weight;
    if (wa !== wb) {
      return wb - wa;
    }
    return b.createdAt - a.createdAt;
  });
}

export function computeTaskPlanSummary(tasks: FocusTask[], focusMinutesPerPomodoro: number): TaskPlanSummary {
  let openCount = 0;
  let completedCount = 0;
  let remainingPomodoros = 0;
  const safeMins = Math.max(1, focusMinutesPerPomodoro);

  for (let i = 0; i < tasks.length; i++) {
    const t = tasks[i];
    if (t.isCompleted) {
      completedCount += 1;
    } else {
      openCount += 1;
      const left = Math.max(1, t.estimatedPomodoros - t.completedPomodoros);
      remainingPomodoros += left;
    }
  }
  return {
    openCount: openCount,
    completedCount: completedCount,
    remainingPomodoros: remainingPomodoros,
    remainingMinutes: remainingPomodoros * safeMins
  };
}

export function computeTimeOfDayDistribution(records: FocusRecord[]): TimeOfDaySummary {
  const slots: TimeSlotStat[] = [
    { slotId: 'morning', label: '清晨', rangeText: '05-09时', minutes: 0, count: 0, ratio: 0 },
    { slotId: 'forenoon', label: '上午', rangeText: '09-13时', minutes: 0, count: 0, ratio: 0 },
    { slotId: 'afternoon', label: '下午', rangeText: '13-18时', minutes: 0, count: 0, ratio: 0 },
    { slotId: 'evening', label: '夜晚', rangeText: '18-05时', minutes: 0, count: 0, ratio: 0 }
  ];
  let totalMinutes = 0;
  const cursor = new Date();

  for (let i = 0; i < records.length; i++) {
    const rec = records[i];
    const mins = Math.max(0, rec.durationMinutes);
    totalMinutes += mins;
    cursor.setTime(rec.completedAt);
    const hour = cursor.getHours();
    let idx = 3;
    if (hour >= 5 && hour < 9) {
      idx = 0;
    } else if (hour >= 9 && hour < 13) {
      idx = 1;
    } else if (hour >= 13 && hour < 18) {
      idx = 2;
    }
    slots[idx].minutes += mins;
    slots[idx].count += 1;
  }

  let peakIndex = 0;
  for (let i = 0; i < slots.length; i++) {
    slots[i].ratio = totalMinutes > 0 ? slots[i].minutes / totalMinutes : 0;
    if (slots[i].minutes > slots[peakIndex].minutes) {
      peakIndex = i;
    }
  }

  return {
    slots: slots,
    peakSlotLabel: totalMinutes > 0 ? slots[peakIndex].label : '待探索',
    peakRangeText: totalMinutes > 0 ? slots[peakIndex].rangeText : '完成专注后生成',
    peakPercent: totalMinutes > 0 ? Math.round(slots[peakIndex].ratio * 100) : 0,
    totalMinutes: totalMinutes
  };
}

export function computeFocusBadges(
  records: FocusRecord[],
  streakDays: number,
  dailyGoalMinutes: number,
  todayMinutes: number
): FocusBadgeItem[] {
  const totalCount = records.length;
  let totalMinutes = 0;
  let flowCount = 0;
  let cleanLongCount = 0;
  const flowTag = FocusMoodTag.FLOW;

  for (let i = 0; i < records.length; i++) {
    const r = records[i];
    totalMinutes += r.durationMinutes;
    if (r.moodTag === flowTag) {
      flowCount += 1;
    }
    if (r.durationMinutes >= 25 && (!r.interruptions || r.interruptions === 0)) {
      cleanLongCount += 1;
    }
  }

  const clampPct = (cur: number, target: number): number => {
    if (target <= 0) {
      return 100;
    }
    return Math.min(100, Math.round((Math.max(0, cur) / target) * 100));
  };

  const goalSafe = Math.max(15, dailyGoalMinutes);
  return [
    {
      id: 'first_pomo',
      title: '初露锋芒',
      subtitle: '完成第 1 个番茄专注',
      unlocked: totalCount >= 1,
      progressPercent: clampPct(totalCount, 1),
      progressText: `${Math.min(totalCount, 1)}/1`,
      accentColor: '#C43323'
    },
    {
      id: 'daily_goal',
      title: '今日达标',
      subtitle: '单日达成专注时长目标',
      unlocked: todayMinutes >= goalSafe,
      progressPercent: clampPct(todayMinutes, goalSafe),
      progressText: `${Math.min(todayMinutes, goalSafe)}/${goalSafe}m`,
      accentColor: '#0F7460'
    },
    {
      id: 'streak_3',
      title: '自律启航',
      subtitle: '连续专注打卡满 3 天',
      unlocked: streakDays >= 3,
      progressPercent: clampPct(streakDays, 3),
      progressText: `${Math.min(streakDays, 3)}/3天`,
      accentColor: '#A14908'
    },
    {
      id: 'hours_10',
      title: '心流十小时',
      subtitle: '累计深度专注达 600 分钟',
      unlocked: totalMinutes >= 600,
      progressPercent: clampPct(totalMinutes, 600),
      progressText: `${Math.min(totalMinutes, 600)}/600m`,
      accentColor: '#2051C4'
    },
    {
      id: 'flow_10',
      title: '心流捕手',
      subtitle: '收获 10 轮「心流满满」复盘',
      unlocked: flowCount >= 10,
      progressPercent: clampPct(flowCount, 10),
      progressText: `${Math.min(flowCount, 10)}/10轮`,
      accentColor: '#4338CA'
    },
    {
      id: 'pure_20',
      title: '零扰行者',
      subtitle: '完成 20 轮 25+ 分钟零中断专注',
      unlocked: cleanLongCount >= 20,
      progressPercent: clampPct(cleanLongCount, 20),
      progressText: `${Math.min(cleanLongCount, 20)}/20轮`,
      accentColor: '#0F7460'
    }
  ];
}

export function groupTasksByCategory(
  tasks: FocusTask[],
  categories: CategoryMeta[] = CATEGORY_LIST
): TaskCategoryGroup[] {
  const ordered = sortTasksByPriority(tasks);
  const groups: TaskCategoryGroup[] = [];
  const knownIds: Set<string> = new Set();

  for (let c = 0; c < categories.length; c++) {
    const meta = categories[c];
    knownIds.add(meta.id);
    const matched: FocusTask[] = [];
    for (let i = 0; i < ordered.length; i++) {
      if (ordered[i].category === meta.id) {
        matched.push(ordered[i]);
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
  for (let i = 0; i < ordered.length; i++) {
    if (!knownIds.has(ordered[i].category)) {
      orphanTasks.push(ordered[i]);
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

  const cursorDate = new Date(referenceDate.getTime());
  const getOffsetKey = (daysAgo: number): string => {
    cursorDate.setTime(referenceDate.getTime());
    cursorDate.setHours(12, 0, 0, 0);
    cursorDate.setDate(cursorDate.getDate() - daysAgo);
    return formatDateKey(cursorDate);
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

  const cursorDate = new Date(todayBase.getTime());
  for (let daysAgo = safeDays - 1; daysAgo >= 0; daysAgo--) {
    cursorDate.setTime(todayBase.getTime());
    cursorDate.setDate(cursorDate.getDate() - daysAgo);
    const key = formatDateKey(cursorDate);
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
      weekdayLabel: daysAgo === 0 ? '今天' : (safeDays <= 7 ? getWeekdayShort(cursorDate) : `${cursorDate.getDate()}日`),
      shortDate: `${cursorDate.getMonth() + 1}/${cursorDate.getDate()}`,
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

export function computeWeekOverWeekSummary(records: FocusRecord[], referenceDate: Date): WeekComparisonSummary {
  const twoWeeks = computeRangeStats(records, referenceDate, 14);
  let lastWeekMinutes = 0;
  let thisWeekMinutes = 0;
  for (let i = 0; i < twoWeeks.length; i++) {
    if (i < 7) {
      lastWeekMinutes += twoWeeks[i].totalMinutes;
    } else {
      thisWeekMinutes += twoWeeks[i].totalMinutes;
    }
  }
  const deltaMinutes = thisWeekMinutes - lastWeekMinutes;
  const hasLastWeekData = lastWeekMinutes > 0;
  const deltaPercent = hasLastWeekData
    ? Math.round((deltaMinutes / lastWeekMinutes) * 100)
    : (thisWeekMinutes > 0 ? 100 : 0);
  return {
    thisWeekMinutes: thisWeekMinutes,
    lastWeekMinutes: lastWeekMinutes,
    deltaMinutes: deltaMinutes,
    deltaPercent: deltaPercent,
    hasLastWeekData: hasLastWeekData
  };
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

  const moodFlow = FocusMoodTag.FLOW;
  const moodSteady = FocusMoodTag.STEADY;
  const moodDistracted = FocusMoodTag.DISTRACTED;

  for (let i = 0; i < records.length; i++) {
    const rec = records[i];
    if (rec.moodTag === moodFlow) {
      flowCount += 1;
    } else if (rec.moodTag === moodSteady) {
      steadyCount += 1;
    } else if (rec.moodTag === moodDistracted) {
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

export interface SanitizedBackupData {
  settings: TimerSettings;
  categories: CategoryMeta[];
  tasks: FocusTask[];
  records: FocusRecord[];
  thoughts: FocusThoughtItem[];
}

export function buildCleanBackupArchive(
  settings: TimerSettings,
  categories: CategoryMeta[],
  tasks: FocusTask[],
  records: FocusRecord[],
  appVersion?: AppVersionInfo,
  thoughts?: FocusThoughtItem[]
): BackupArchive {
  const safeThoughts = cloneThoughts(thoughts);
  return {
    version: 2,
    schemaVersion: CURRENT_DATA_SCHEMA_VERSION,
    appVersionCode: appVersion ? appVersion.versionCode : undefined,
    appVersionName: appVersion ? appVersion.versionName : undefined,
    exportedAt: new Date().toISOString(),
    settings: cloneSettings(settings),
    categories: cloneCategories(categories),
    tasks: tasks.slice(),
    records: records.slice(),
    thoughts: safeThoughts
  };
}

export function sanitizeRestoredBackupArchive(
  parsed: Partial<BackupArchive>,
  fallbackSettings: TimerSettings,
  fallbackCategories: CategoryMeta[]
): SanitizedBackupData | null {
  if (!parsed || !Array.isArray(parsed.tasks) || !Array.isArray(parsed.records)) {
    return null;
  }

  const restoredCategories: CategoryMeta[] = [];
  const seenCatIds: Set<string> = new Set();
  if (Array.isArray(parsed.categories) && parsed.categories.length > 0) {
    for (let i = 0; i < parsed.categories.length; i++) {
      const c = parsed.categories[i];
      if (c && typeof c.id === 'string' && c.id.trim().length > 0
        && typeof c.label === 'string' && c.label.trim().length > 0) {
        const cid = c.id.trim();
        if (!seenCatIds.has(cid)) {
          seenCatIds.add(cid);
          const color = typeof c.color === 'string' && c.color.startsWith('#') ? c.color : '#316CE6';
          restoredCategories.push({
            id: cid,
            label: c.label.trim(),
            color: color,
            softBg: typeof c.softBg === 'string' && c.softBg.startsWith('#') ? c.softBg : buildSoftBgHex(color),
            isSystem: c.isSystem
          });
        }
      }
    }
  }
  const finalCategories = restoredCategories.length > 0
    ? restoredCategories
    : cloneCategories(fallbackCategories);

  const restoredTasks: FocusTask[] = [];
  const seenTaskIds: Set<string> = new Set();
  for (let i = 0; i < parsed.tasks.length; i++) {
    const t = parsed.tasks[i];
    if (!t) {
      continue;
    }
    const tid = typeof t.id === 'string' && t.id.trim().length > 0 ? t.id.trim() : `task_restore_${i}`;
    if (seenTaskIds.has(tid)) {
      continue;
    }
    seenTaskIds.add(tid);
    const cleanedSubs = sanitizeSubtasks(t.subtasks);
    restoredTasks.push({
      id: tid,
      title: typeof t.title === 'string' && t.title.trim().length > 0 ? t.title.trim() : '未命名任务',
      note: typeof t.note === 'string' ? t.note : '',
      category: normalizeCategory(typeof t.category === 'string' ? t.category : '', finalCategories),
      priority: normalizePriority(t.priority),
      subtasks: cleanedSubs.length > 0 ? cleanedSubs : undefined,
      estimatedPomodoros: typeof t.estimatedPomodoros === 'number'
        ? Math.max(1, Math.min(16, Math.round(t.estimatedPomodoros)))
        : 2,
      completedPomodoros: typeof t.completedPomodoros === 'number' ? Math.max(0, Math.round(t.completedPomodoros)) : 0,
      isCompleted: t.isCompleted === true,
      createdAt: typeof t.createdAt === 'number' ? t.createdAt : Date.now(),
      isDailyRepeat: t.isDailyRepeat === true,
      lastResetDateKey: typeof t.lastResetDateKey === 'string' ? t.lastResetDateKey : undefined
    });
  }

  const restoredRecords: FocusRecord[] = [];
  const seenRecIds: Set<string> = new Set();
  const recDateCursor = new Date();
  for (let i = 0; i < parsed.records.length; i++) {
    const r = parsed.records[i];
    if (!r) {
      continue;
    }
    const rid = typeof r.id === 'string' && r.id.trim().length > 0 ? r.id.trim() : `rec_restore_${i}`;
    if (seenRecIds.has(rid)) {
      continue;
    }
    seenRecIds.add(rid);
    const completedAt = typeof r.completedAt === 'number' ? r.completedAt : Date.now();
    recDateCursor.setTime(completedAt);
    restoredRecords.push({
      id: rid,
      taskId: typeof r.taskId === 'string' ? r.taskId : '',
      taskTitle: typeof r.taskTitle === 'string' && r.taskTitle.trim().length > 0 ? r.taskTitle.trim() : '自由专注',
      category: normalizeCategory(typeof r.category === 'string' ? r.category : '', finalCategories),
      durationMinutes: typeof r.durationMinutes === 'number' ? Math.max(1, Math.round(r.durationMinutes)) : 25,
      completedAt: completedAt,
      dateKey: typeof r.dateKey === 'string' && r.dateKey.length >= 8 ? r.dateKey : formatDateKey(recDateCursor),
      moodTag: normalizeMoodTag(r.moodTag),
      reflectionNote: typeof r.reflectionNote === 'string' ? r.reflectionNote : '',
      interruptions: typeof r.interruptions === 'number' ? Math.max(0, Math.round(r.interruptions)) : 0
    });
  }
  restoredRecords.sort((a: FocusRecord, b: FocusRecord) => b.completedAt - a.completedAt);

  const restoredThoughts = sanitizeThoughts(parsed.thoughts);
  const restoredSettings = cloneSettings(fallbackSettings);
  if (parsed.settings) {
    const rawS = parsed.settings as Partial<TimerSettings>;
    if (typeof rawS.focusMinutes === 'number' && !isNaN(rawS.focusMinutes)) {
      restoredSettings.focusMinutes = Math.max(5, Math.min(180, Math.round(rawS.focusMinutes)));
    }
    if (typeof rawS.breakMinutes === 'number' && !isNaN(rawS.breakMinutes)) {
      restoredSettings.breakMinutes = Math.max(1, Math.min(60, Math.round(rawS.breakMinutes)));
    }
    if (typeof rawS.longBreakEnabled === 'boolean') {
      restoredSettings.longBreakEnabled = rawS.longBreakEnabled;
    }
    if (typeof rawS.longBreakMinutes === 'number' && !isNaN(rawS.longBreakMinutes)) {
      restoredSettings.longBreakMinutes = Math.max(10, Math.min(60, Math.round(rawS.longBreakMinutes)));
    }
    if (typeof rawS.dailyGoalMinutes === 'number' && !isNaN(rawS.dailyGoalMinutes)) {
      restoredSettings.dailyGoalMinutes = Math.max(30, Math.min(480, Math.round(rawS.dailyGoalMinutes)));
    }
    if (typeof rawS.autoStartBreak === 'boolean') {
      restoredSettings.autoStartBreak = rawS.autoStartBreak;
    }
    if (typeof rawS.autoStartFocus === 'boolean') {
      restoredSettings.autoStartFocus = rawS.autoStartFocus;
    }
    if (typeof rawS.soundEnabled === 'boolean') {
      restoredSettings.soundEnabled = rawS.soundEnabled;
    }
    if (typeof rawS.vibrationEnabled === 'boolean') {
      restoredSettings.vibrationEnabled = rawS.vibrationEnabled;
    }
    if (typeof rawS.keepScreenOn === 'boolean') {
      restoredSettings.keepScreenOn = rawS.keepScreenOn;
    }
    if (typeof rawS.pauseSoundWithTimer === 'boolean') {
      restoredSettings.pauseSoundWithTimer = rawS.pauseSoundWithTimer;
    }
    if (typeof rawS.reminderEnabled === 'boolean') {
      restoredSettings.reminderEnabled = rawS.reminderEnabled;
    }
    if (typeof rawS.liveViewEnabled === 'boolean') {
      restoredSettings.liveViewEnabled = rawS.liveViewEnabled;
    }
    if (typeof rawS.dndEnabled === 'boolean') {
      restoredSettings.dndEnabled = rawS.dndEnabled;
    }
    if (typeof rawS.dndHideStatusBar === 'boolean') {
      restoredSettings.dndHideStatusBar = rawS.dndHideStatusBar;
    }
    if (typeof rawS.dndMuteInteractiveFeedback === 'boolean') {
      restoredSettings.dndMuteInteractiveFeedback = rawS.dndMuteInteractiveFeedback;
    }
    if (typeof rawS.landscapeClockEnabled === 'boolean') {
      restoredSettings.landscapeClockEnabled = rawS.landscapeClockEnabled;
    }
    if (rawS.landscapeClockMode) {
      restoredSettings.landscapeClockMode = rawS.landscapeClockMode;
    }
    if (rawS.landscapeClockStyle) {
      restoredSettings.landscapeClockStyle = rawS.landscapeClockStyle;
    }
    if (typeof rawS.flipToFocusEnabled === 'boolean') {
      restoredSettings.flipToFocusEnabled = rawS.flipToFocusEnabled;
    }
    if (typeof rawS.strictModeEnabled === 'boolean') {
      restoredSettings.strictModeEnabled = rawS.strictModeEnabled;
    }
    if (typeof rawS.strictAwayThresholdSec === 'number' && !isNaN(rawS.strictAwayThresholdSec)) {
      restoredSettings.strictAwayThresholdSec = Math.max(5, Math.min(60, Math.round(rawS.strictAwayThresholdSec)));
    }
    if (typeof rawS.reflectionPromptEnabled === 'boolean') {
      restoredSettings.reflectionPromptEnabled = rawS.reflectionPromptEnabled;
    }
    if (typeof rawS.distributedSyncEnabled === 'boolean') {
      restoredSettings.distributedSyncEnabled = rawS.distributedSyncEnabled;
    }
    if (rawS.autoSnapshotFrequency) {
      restoredSettings.autoSnapshotFrequency = rawS.autoSnapshotFrequency;
    }
    if (typeof rawS.autoSnapshotMaxKeep === 'number' && !isNaN(rawS.autoSnapshotMaxKeep)) {
      restoredSettings.autoSnapshotMaxKeep = Math.max(3, Math.min(30, Math.round(rawS.autoSnapshotMaxKeep)));
    }
    if (rawS.selectedSound) {
      restoredSettings.selectedSound = rawS.selectedSound;
    }
    if (typeof rawS.soundVolume === 'number' && !isNaN(rawS.soundVolume)) {
      restoredSettings.soundVolume = Math.max(0, Math.min(1, rawS.soundVolume));
    }
    if (Array.isArray(rawS.soundMixTracks)) {
      restoredSettings.soundMixTracks = rawS.soundMixTracks;
    }
    if (Array.isArray(rawS.customSoundPresets)) {
      restoredSettings.customSoundPresets = rawS.customSoundPresets;
    }
  }

  return {
    settings: restoredSettings,
    categories: finalCategories,
    tasks: restoredTasks,
    records: restoredRecords,
    thoughts: restoredThoughts
  };
}

export function mergeRestoredBackupData(
  existingCategories: CategoryMeta[],
  existingTasks: FocusTask[],
  existingRecords: FocusRecord[],
  restored: SanitizedBackupData,
  existingThoughts: FocusThoughtItem[] = []
): SanitizedBackupData {
  // Categories: keep restored list first, append any non-duplicate real local categories
  const mergedCategories: CategoryMeta[] = cloneCategories(restored.categories);
  const catIdSet: Set<string> = new Set();
  for (let i = 0; i < mergedCategories.length; i++) {
    catIdSet.add(mergedCategories[i].id);
  }
  for (let i = 0; i < existingCategories.length; i++) {
    if (!catIdSet.has(existingCategories[i].id)) {
      catIdSet.add(existingCategories[i].id);
      mergedCategories.push(existingCategories[i]);
    }
  }

  // Tasks: keep restored tasks, preserve local tasks with distinct IDs
  const mergedTasks: FocusTask[] = restored.tasks.slice();
  const taskIdSet: Set<string> = new Set();
  for (let i = 0; i < mergedTasks.length; i++) {
    taskIdSet.add(mergedTasks[i].id);
  }
  for (let i = 0; i < existingTasks.length; i++) {
    if (!taskIdSet.has(existingTasks[i].id)) {
      taskIdSet.add(existingTasks[i].id);
      mergedTasks.push(existingTasks[i]);
    }
  }

  // Records: union by ID, newest first
  const mergedRecords: FocusRecord[] = restored.records.slice();
  const recIdSet: Set<string> = new Set();
  for (let i = 0; i < mergedRecords.length; i++) {
    recIdSet.add(mergedRecords[i].id);
  }
  for (let i = 0; i < existingRecords.length; i++) {
    if (!recIdSet.has(existingRecords[i].id)) {
      recIdSet.add(existingRecords[i].id);
      mergedRecords.push(existingRecords[i]);
    }
  }
  mergedRecords.sort((a: FocusRecord, b: FocusRecord) => b.completedAt - a.completedAt);

  // Thoughts: union by ID, newest first, capped at 50
  const mergedThoughts: FocusThoughtItem[] = cloneThoughts(restored.thoughts);
  const thoughtIdSet: Set<string> = new Set();
  for (let i = 0; i < mergedThoughts.length; i++) {
    thoughtIdSet.add(mergedThoughts[i].id);
  }
  for (let i = 0; i < existingThoughts.length; i++) {
    if (!thoughtIdSet.has(existingThoughts[i].id)) {
      thoughtIdSet.add(existingThoughts[i].id);
      mergedThoughts.push(existingThoughts[i]);
    }
  }
  mergedThoughts.sort((a: FocusThoughtItem, b: FocusThoughtItem) => b.createdAt - a.createdAt);

  return {
    settings: restored.settings,
    categories: mergedCategories,
    tasks: mergedTasks,
    records: mergedRecords,
    thoughts: mergedThoughts.slice(0, 50)
  };
}

export interface SnapshotPruneResult {
  kept: SnapshotEntryMeta[];
  removed: SnapshotEntryMeta[];
}

export function shouldCreateAutoSnapshot(
  frequency: AutoSnapshotFrequency,
  existingMetas: SnapshotEntryMeta[],
  referenceDate: Date
): boolean {
  if (frequency === AutoSnapshotFrequency.OFF) {
    return false;
  }
  const todayKey = formatDateKey(referenceDate);
  if (existingMetas.length === 0) {
    return true;
  }

  // Sort copy newest-first to inspect latest snapshot reliably
  const sorted = existingMetas.slice().sort((a: SnapshotEntryMeta, b: SnapshotEntryMeta) => b.createdAt - a.createdAt);
  const latest = sorted[0];
  if (latest.dateKey === todayKey) {
    return false;
  }
  if (frequency === AutoSnapshotFrequency.DAILY) {
    return true;
  }

  // EVERY_3_DAYS: check whole-day calendar elapsed between latest dateKey and referenceDate
  const parts = latest.dateKey.split('-');
  if (parts.length !== 3) {
    return true;
  }
  const latestDay = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]), 12, 0, 0, 0);
  const currentDay = new Date(referenceDate.getFullYear(), referenceDate.getMonth(), referenceDate.getDate(), 12, 0, 0, 0);
  const diffDays = Math.round((currentDay.getTime() - latestDay.getTime()) / 86400000);
  return diffDays >= 3;
}

export function pruneSnapshotMetas(metas: SnapshotEntryMeta[], maxKeep: number): SnapshotPruneResult {
  const safeMax = Math.max(1, Math.round(maxKeep));
  const sorted = metas.slice().sort((a: SnapshotEntryMeta, b: SnapshotEntryMeta) => b.createdAt - a.createdAt);
  if (sorted.length <= safeMax) {
    return {
      kept: sorted,
      removed: []
    };
  }

  // Reserve up to 2 most recent pre-upgrade safety snapshots so routine daily snapshots cannot evict them
  const protectLimit = Math.min(2, safeMax);
  const protectedIds: Set<string> = new Set();
  for (let i = 0; i < sorted.length && protectedIds.size < protectLimit; i++) {
    if (sorted[i].trigger === SNAPSHOT_TRIGGER_PRE_UPGRADE) {
      protectedIds.add(sorted[i].id);
    }
  }

  const kept: SnapshotEntryMeta[] = [];
  const removed: SnapshotEntryMeta[] = [];
  const regularSlots = Math.max(0, safeMax - protectedIds.size);
  let regularUsed = 0;

  for (let i = 0; i < sorted.length; i++) {
    const item = sorted[i];
    if (protectedIds.has(item.id)) {
      kept.push(item);
    } else if (regularUsed < regularSlots) {
      kept.push(item);
      regularUsed += 1;
    } else {
      removed.push(item);
    }
  }

  kept.sort((a: SnapshotEntryMeta, b: SnapshotEntryMeta) => b.createdAt - a.createdAt);
  removed.sort((a: SnapshotEntryMeta, b: SnapshotEntryMeta) => b.createdAt - a.createdAt);
  return { kept, removed };
}

export function evaluateUpgradeNeed(
  storedSchema: number,
  currentSchema: number,
  storedAppCode: number,
  currentAppCode: number,
  hasExistingUserData: boolean
): UpgradeEvaluation {
  const safeStoredSchema = storedSchema > 0 ? storedSchema : 0;
  const safeStoredApp = storedAppCode > 0 ? storedAppCode : 0;

  if (safeStoredSchema === 0 && safeStoredApp === 0 && !hasExistingUserData) {
    return {
      needsMigration: false,
      isAppUpgrade: false,
      isSchemaUpgrade: false,
      isFirstInstall: true,
      isDowngrade: false
    };
  }

  const schemaDowngrade = safeStoredSchema > currentSchema;
  const appDowngrade = safeStoredApp > 0 && currentAppCode > 0 && safeStoredApp > currentAppCode;
  if (schemaDowngrade || appDowngrade) {
    return {
      needsMigration: false,
      isAppUpgrade: false,
      isSchemaUpgrade: false,
      isFirstInstall: false,
      isDowngrade: true
    };
  }

  const isLegacyPreTracking = safeStoredSchema === 0 && safeStoredApp === 0 && hasExistingUserData;
  const isAppUpgrade = safeStoredApp > 0 && currentAppCode > safeStoredApp;
  const isSchemaUpgrade = isLegacyPreTracking || (safeStoredSchema > 0 && safeStoredSchema < currentSchema);

  return {
    needsMigration: isAppUpgrade || isSchemaUpgrade,
    isAppUpgrade: isAppUpgrade,
    isSchemaUpgrade: isSchemaUpgrade,
    isFirstInstall: false,
    isDowngrade: false
  };
}

function isValidFiniteNumber(val: number | undefined): boolean {
  return typeof val === 'number' && !isNaN(val) && isFinite(val);
}

export function resilientParseCategories(rawJson: string): ResilientParseResult<CategoryMeta> {
  if (!rawJson || rawJson.trim().length === 0) {
    return { items: [], corrupted: false, droppedCount: 0, repairedCount: 0 };
  }
  try {
    const parsed = JSON.parse(rawJson) as Partial<CategoryMeta>[];
    if (!Array.isArray(parsed)) {
      return { items: [], corrupted: true, droppedCount: 0, repairedCount: 0 };
    }
    const items: CategoryMeta[] = [];
    const seenIds: Set<string> = new Set();
    let droppedCount = 0;
    let repairedCount = 0;

    for (let i = 0; i < parsed.length; i++) {
      const item = parsed[i];
      if (!item || typeof item !== 'object'
        || typeof item.id !== 'string' || item.id.trim().length === 0
        || typeof item.label !== 'string' || item.label.trim().length === 0) {
        droppedCount += 1;
        continue;
      }
      const cid = item.id.trim();
      if (seenIds.has(cid)) {
        droppedCount += 1;
        continue;
      }
      seenIds.add(cid);

      const hasValidColor = typeof item.color === 'string' && item.color.startsWith('#') && item.color.length >= 4;
      const color = hasValidColor ? item.color as string : '#316CE6';
      const hasValidSoftBg = typeof item.softBg === 'string' && item.softBg.startsWith('#') && item.softBg.length >= 4;
      const softBg = hasValidSoftBg ? item.softBg as string : buildSoftBgHex(color);
      if (!hasValidColor || !hasValidSoftBg) {
        repairedCount += 1;
      }

      items.push({
        id: cid,
        label: item.label.trim(),
        color: color,
        softBg: softBg,
        isSystem: item.isSystem === true
      });
    }

    const fullyCorrupted = parsed.length > 0 && items.length === 0;
    return { items, corrupted: fullyCorrupted, droppedCount, repairedCount };
  } catch (err) {
    return { items: [], corrupted: true, droppedCount: 0, repairedCount: 0 };
  }
}

export function resilientParseTasks(
  rawJson: string,
  categories: CategoryMeta[] = CATEGORY_LIST
): ResilientParseResult<FocusTask> {
  if (!rawJson || rawJson.trim().length === 0) {
    return { items: [], corrupted: false, droppedCount: 0, repairedCount: 0 };
  }
  try {
    const parsed = JSON.parse(rawJson) as Partial<FocusTask>[];
    if (!Array.isArray(parsed)) {
      return { items: [], corrupted: true, droppedCount: 0, repairedCount: 0 };
    }
    const items: FocusTask[] = [];
    const seenIds: Set<string> = new Set();
    let droppedCount = 0;
    let repairedCount = 0;
    const fallbackNow = Date.now();

    for (let i = 0; i < parsed.length; i++) {
      const t = parsed[i];
      if (!t || typeof t !== 'object') {
        droppedCount += 1;
        continue;
      }
      const hasTitle = typeof t.title === 'string' && t.title.trim().length > 0;
      const hasId = typeof t.id === 'string' && t.id.trim().length > 0;
      if (!hasTitle && !hasId) {
        droppedCount += 1;
        continue;
      }

      const tid = hasId ? (t.id as string).trim() : `task_migrated_${fallbackNow}_${i}`;
      if (seenIds.has(tid)) {
        droppedCount += 1;
        continue;
      }
      seenIds.add(tid);

      let itemRepaired = !hasId || !hasTitle;
      const title = hasTitle ? (t.title as string).trim() : '未命名任务';
      const note = typeof t.note === 'string' ? t.note : '';
      if (typeof t.note !== 'string') {
        itemRepaired = true;
      }
      const rawCat = typeof t.category === 'string' ? t.category : '';
      const category = normalizeCategory(rawCat, categories);
      if (rawCat !== category) {
        itemRepaired = true;
      }

      const estValid = isValidFiniteNumber(t.estimatedPomodoros);
      const estimatedPomodoros = estValid
        ? Math.max(1, Math.min(16, Math.round(t.estimatedPomodoros as number)))
        : 2;
      if (!estValid) {
        itemRepaired = true;
      }

      const doneValid = isValidFiniteNumber(t.completedPomodoros);
      const completedPomodoros = doneValid ? Math.max(0, Math.round(t.completedPomodoros as number)) : 0;
      if (!doneValid) {
        itemRepaired = true;
      }

      const createdValid = isValidFiniteNumber(t.createdAt) && (t.createdAt as number) > 0;
      const createdAt = createdValid ? Math.round(t.createdAt as number) : fallbackNow;
      if (!createdValid) {
        itemRepaired = true;
      }

      if (itemRepaired) {
        repairedCount += 1;
      }

      const cleanedSubs = sanitizeSubtasks(t.subtasks);
      items.push({
        id: tid,
        title: title,
        note: note,
        category: category,
        priority: normalizePriority(t.priority),
        subtasks: cleanedSubs.length > 0 ? cleanedSubs : undefined,
        estimatedPomodoros: estimatedPomodoros,
        completedPomodoros: completedPomodoros,
        isCompleted: t.isCompleted === true,
        createdAt: createdAt,
        isDailyRepeat: t.isDailyRepeat === true,
        lastResetDateKey: typeof t.lastResetDateKey === 'string' ? t.lastResetDateKey : undefined
      });
    }

    const fullyCorrupted = parsed.length > 0 && items.length === 0;
    return { items, corrupted: fullyCorrupted, droppedCount, repairedCount };
  } catch (err) {
    return { items: [], corrupted: true, droppedCount: 0, repairedCount: 0 };
  }
}

export function resilientParseThoughts(rawJson: string): ResilientParseResult<FocusThoughtItem> {
  if (!rawJson || rawJson.trim().length === 0) {
    return { items: [], corrupted: false, droppedCount: 0, repairedCount: 0 };
  }
  try {
    const parsed = JSON.parse(rawJson) as Partial<FocusThoughtItem>[];
    if (!Array.isArray(parsed)) {
      return { items: [], corrupted: true, droppedCount: 0, repairedCount: 0 };
    }
    const items = sanitizeThoughts(parsed);
    const droppedCount = Math.max(0, parsed.length - items.length);
    const fullyCorrupted = parsed.length > 0 && items.length === 0;
    return { items, corrupted: fullyCorrupted, droppedCount, repairedCount: 0 };
  } catch (err) {
    return { items: [], corrupted: true, droppedCount: 0, repairedCount: 0 };
  }
}

export function resilientParseRecords(
  rawJson: string,
  categories: CategoryMeta[] = CATEGORY_LIST
): ResilientParseResult<FocusRecord> {
  if (!rawJson || rawJson.trim().length === 0) {
    return { items: [], corrupted: false, droppedCount: 0, repairedCount: 0 };
  }
  try {
    const parsed = JSON.parse(rawJson) as Partial<FocusRecord>[];
    if (!Array.isArray(parsed)) {
      return { items: [], corrupted: true, droppedCount: 0, repairedCount: 0 };
    }
    const items: FocusRecord[] = [];
    const seenIds: Set<string> = new Set();
    let droppedCount = 0;
    let repairedCount = 0;
    const fallbackNow = Date.now();
    const parseDateCursor = new Date();

    for (let i = 0; i < parsed.length; i++) {
      const r = parsed[i];
      if (!r || typeof r !== 'object') {
        droppedCount += 1;
        continue;
      }
      const hasDuration = isValidFiniteNumber(r.durationMinutes) && (r.durationMinutes as number) > 0;
      const hasCompletedAt = isValidFiniteNumber(r.completedAt) && (r.completedAt as number) > 0;
      const hasId = typeof r.id === 'string' && r.id.trim().length > 0;
      if (!hasId && !hasDuration && !hasCompletedAt) {
        droppedCount += 1;
        continue;
      }

      const rid = hasId ? (r.id as string).trim() : `rec_migrated_${fallbackNow}_${i}`;
      if (seenIds.has(rid)) {
        droppedCount += 1;
        continue;
      }
      seenIds.add(rid);

      let itemRepaired = !hasId || !hasDuration || !hasCompletedAt;
      const completedAt = hasCompletedAt ? Math.round(r.completedAt as number) : fallbackNow;
      const durationMinutes = hasDuration ? Math.max(1, Math.round(r.durationMinutes as number)) : 25;
      const taskTitle = typeof r.taskTitle === 'string' && r.taskTitle.trim().length > 0
        ? r.taskTitle.trim()
        : '自由专注';
      if (typeof r.taskTitle !== 'string' || r.taskTitle.trim().length === 0) {
        itemRepaired = true;
      }
      const rawCat = typeof r.category === 'string' ? r.category : '';
      const category = normalizeCategory(rawCat, categories);
      if (rawCat !== category) {
        itemRepaired = true;
      }
      const hasDateKey = typeof r.dateKey === 'string' && r.dateKey.trim().length >= 8;
      parseDateCursor.setTime(completedAt);
      const dateKey = hasDateKey ? (r.dateKey as string).trim() : formatDateKey(parseDateCursor);
      if (!hasDateKey) {
        itemRepaired = true;
      }
      const interruptions = isValidFiniteNumber(r.interruptions)
        ? Math.max(0, Math.round(r.interruptions as number))
        : 0;

      if (itemRepaired) {
        repairedCount += 1;
      }

      items.push({
        id: rid,
        taskId: typeof r.taskId === 'string' ? r.taskId : '',
        taskTitle: taskTitle,
        category: category,
        durationMinutes: durationMinutes,
        completedAt: completedAt,
        dateKey: dateKey,
        moodTag: normalizeMoodTag(r.moodTag),
        reflectionNote: typeof r.reflectionNote === 'string' ? r.reflectionNote : '',
        interruptions: interruptions
      });
    }

    items.sort((a: FocusRecord, b: FocusRecord) => b.completedAt - a.completedAt);
    const fullyCorrupted = parsed.length > 0 && items.length === 0;
    return { items, corrupted: fullyCorrupted, droppedCount, repairedCount };
  } catch (err) {
    return { items: [], corrupted: true, droppedCount: 0, repairedCount: 0 };
  }
}
