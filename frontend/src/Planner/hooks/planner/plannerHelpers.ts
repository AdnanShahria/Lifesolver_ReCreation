import type { PlannerStats, PriorityLevel, Subtask, Task } from '../../types';

export function getIsoDate(offsetDays = 0): string {
  const d = new Date();
  d.setDate(d.getDate() + offsetDays);
  const year = d.getFullYear();
  const month = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

export function formatDueDateLabel(dateStr?: string): {
  label: string;
  isOverdue: boolean;
  isToday: boolean;
  isTomorrow: boolean;
} {
  if (!dateStr) return { label: 'No date', isOverdue: false, isToday: false, isTomorrow: false };

  const today = getIsoDate(0);
  const tomorrow = getIsoDate(1);
  const yesterday = getIsoDate(-1);

  if (dateStr === today) {
    return { label: 'Today', isOverdue: false, isToday: true, isTomorrow: false };
  }
  if (dateStr === tomorrow) {
    return { label: 'Tomorrow', isOverdue: false, isToday: false, isTomorrow: true };
  }
  if (dateStr === yesterday) {
    return { label: 'Yesterday', isOverdue: true, isToday: false, isTomorrow: false };
  }
  if (dateStr < today) {
    return { label: dateStr, isOverdue: true, isToday: false, isTomorrow: false };
  }

  try {
    const parts = dateStr.split('-');
    if (parts.length === 3) {
      const date = new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10));
      return {
        label: date.toLocaleDateString('en-US', { month: 'short', day: 'numeric' }),
        isOverdue: false,
        isToday: false,
        isTomorrow: false
      };
    }
  } catch {
    // fallback
  }

  return { label: dateStr, isOverdue: false, isToday: false, isTomorrow: false };
}

// ── Data Normalizers ─────────────────────────────────────────────
export function normalizeTask(t: any): Task {
  let parsedTags: string[] = [];
  if (Array.isArray(t.tags)) {
    parsedTags = t.tags;
  } else if (typeof t.labels === 'string') {
    try {
      parsedTags = JSON.parse(t.labels);
    } catch {
      parsedTags = t.labels
        .split(',')
        .map((s: string) => s.trim())
        .filter(Boolean);
    }
  }

  const rawSubtasks = Array.isArray(t.subtasks) ? t.subtasks : [];
  const normalizedSubtasks: Subtask[] = rawSubtasks.map((st: any) => ({
    id: st.id,
    taskId: st.taskId || t.id,
    title: st.title || '',
    completed: st.completed !== undefined ? Boolean(st.completed) : st.isCompleted === 1,
    dueDate: st.dueDate || undefined,
    reminderTime: st.reminderTime || undefined,
    snoozeReminderTime: st.snoozeReminderTime || undefined,
    timeZone: st.timeZone || undefined,
    createdAt: st.createdAt || new Date().toISOString()
  }));

  const isCompleted = t.completed !== undefined ? Boolean(t.completed) : t.status === 'done';
  const isWontDo = t.status === 'wont_do' || Boolean(t.wontDo);

  return {
    id: t.id,
    title: t.title || '',
    description: t.description || t.notes || '',
    notes: t.notes || t.description || '',
    completed: isCompleted,
    wontDo: isWontDo,
    status: t.status || (isCompleted ? 'done' : isWontDo ? 'wont_do' : 'todo'),
    priority: t.priority || 'medium',
    kind: t.kind || 'TEXT',
    dueDate: t.dueDate ? String(t.dueDate).slice(0, 10) : undefined,
    dueTime: t.dueTime || t.startTime || undefined,
    isAllDay: Boolean(t.isAllDay),
    timeZone: t.timeZone || '',
    annoyingAlert: Boolean(t.annoyingAlert),
    orbitmailNotify:
      t.orbitmailNotify !== undefined ? Boolean(t.orbitmailNotify) : t.contextType === 'orbitmail',
    listId: t.listId || undefined,
    columnId: t.columnId || undefined,
    parentTaskId: t.parentTaskId || undefined,
    tags: parsedTags,
    isPinned: Boolean(t.isPinned),
    isFloating: Boolean(t.isFloating),
    progress: typeof t.progress === 'number' ? t.progress : undefined,
    subtasks: normalizedSubtasks,
    recurrence: t.recurrence || t.recurrenceRule || 'none',
    recurrenceRule: t.recurrenceRule || undefined,
    repeatFrom: t.repeatFrom || 'due_date',
    reminderTime: t.reminderTime || undefined,
    expectedCost: typeof t.expectedCost === 'number' ? t.expectedCost : 0,
    budgetCategory: t.budgetCategory || t.financeType || undefined,
    createdAt: t.createdAt || new Date().toISOString(),
    updatedAt: t.updatedAt || undefined
  };
}

// ── Planner Stats Calculation ────────────────────────────────────
export function calculatePlannerStats(tasks: Task[]): PlannerStats {
  const today = getIsoDate(0);
  const tomorrow = getIsoDate(1);
  const in7Days = getIsoDate(7);

  let inboxCount = 0;
  let todayCount = 0;
  let tomorrowCount = 0;
  let next7DaysCount = 0;
  let overdueCount = 0;
  let completedCount = 0;
  let completedTodayCount = 0;
  let wontDoCount = 0;
  let trashedCount = 0;
  let inProgressCount = 0;
  let orbitmailCount = 0;
  let pendingCount = 0;
  const eisenhower = { q1: 0, q2: 0, q3: 0, q4: 0 };

  for (const t of tasks) {
    if (t.status === 'trashed') {
      trashedCount++;
      continue;
    }

    if (t.wontDo || t.status === 'wont_do') {
      wontDoCount++;
      continue;
    }

    if (t.completed || t.status === 'done') {
      completedCount++;
      if (t.updatedAt && t.updatedAt.slice(0, 10) === today) {
        completedTodayCount++;
      }
      continue;
    }

    if (t.status === 'archived') {
      continue;
    }

    pendingCount++;
    if (t.status === 'in_progress') {
      inProgressCount++;
    }
    if (t.orbitmailNotify) {
      orbitmailCount++;
    }

    if (t.priority === 'urgent') eisenhower.q1++;
    else if (t.priority === 'high') eisenhower.q2++;
    else if (t.priority === 'medium') eisenhower.q3++;
    else eisenhower.q4++;

    if (!t.listId && !t.dueDate) {
      inboxCount++;
    }

    if (t.dueDate) {
      if (t.dueDate < today) {
        overdueCount++;
        todayCount++;
      } else if (t.dueDate === today) {
        todayCount++;
      } else if (t.dueDate === tomorrow) {
        tomorrowCount++;
      }

      if (t.dueDate >= today && t.dueDate <= in7Days) {
        next7DaysCount++;
      }
    }
  }

  return {
    inboxCount,
    todayCount,
    tomorrowCount,
    next7DaysCount,
    allCount: pendingCount,
    pendingCount,
    inProgressCount,
    overdueCount,
    completedCount,
    completedTodayCount,
    wontDoCount,
    trashedCount,
    orbitmailCount,
    eisenhower,
    inboxId: null
  };
}

// ── Query Hooks (Backed by Cloudflare D1 & Hono) ──────────────────

