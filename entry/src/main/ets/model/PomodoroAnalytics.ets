import {
  CATEGORY_LIST,
  CategoryStat,
  DailyStat,
  FocusRecord,
  formatDateKey,
  getWeekdayShort,
  TimerPhase,
  TimerSettings
} from './PomodoroModels';

export interface NextPhaseTransition {
  nextPhase: TimerPhase;
  nextCyclesInSet: number;
  isLongBreak: boolean;
}

export interface TodaySummary {
  pomodoros: number;
  minutes: number;
}

export function shouldActivateDnd(
  settings: TimerSettings,
  phase: TimerPhase,
  isRunning: boolean
): boolean {
  return settings.dndEnabled && isRunning && phase === TimerPhase.FOCUS;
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

export function computeNextPhaseAfterFocus(
  completedCyclesInSet: number,
  longBreakInterval: number
): NextPhaseTransition {
  const safeInterval = Math.max(2, longBreakInterval);
  const nextCount = completedCyclesInSet + 1;
  if (nextCount >= safeInterval) {
    return {
      nextPhase: TimerPhase.LONG_BREAK,
      nextCyclesInSet: 0,
      isLongBreak: true
    };
  }
  return {
    nextPhase: TimerPhase.SHORT_BREAK,
    nextCyclesInSet: nextCount,
    isLongBreak: false
  };
}

export function computeRemainingSeconds(targetEndTimeMs: number, nowMs: number): number {
  if (targetEndTimeMs <= 0) {
    return 0;
  }
  const diffMs = targetEndTimeMs - nowMs;
  return Math.max(0, Math.ceil(diffMs / 1000));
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

export function computeWeeklyStats(records: FocusRecord[], referenceDate: Date): DailyStat[] {
  const result: DailyStat[] = [];
  const todayBase = new Date(referenceDate.getTime());
  todayBase.setHours(12, 0, 0, 0);
  const todayKey = formatDateKey(todayBase);

  for (let daysAgo = 6; daysAgo >= 0; daysAgo--) {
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
      weekdayLabel: daysAgo === 0 ? '今天' : getWeekdayShort(d),
      shortDate: `${d.getMonth() + 1}/${d.getDate()}`,
      totalMinutes: mins,
      pomodoroCount: count,
      isToday: key === todayKey
    });
  }
  return result;
}

export function computeCategoryStats(records: FocusRecord[]): CategoryStat[] {
  let totalMins = 0;
  for (let i = 0; i < records.length; i++) {
    totalMins += records[i].durationMinutes;
  }

  const list: CategoryStat[] = [];
  for (let c = 0; c < CATEGORY_LIST.length; c++) {
    const meta = CATEGORY_LIST[c];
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
  list.sort((a: CategoryStat, b: CategoryStat) => b.totalMinutes - a.totalMinutes);
  return list;
}
