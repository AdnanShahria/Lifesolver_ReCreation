import { useCallback } from 'react';
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import { api } from '../../_core/api';
import type {
  Task,
  TaskList,
  TaskFolder,
  TaskSection,
  Subtask,
  SmartView,
  CreateTaskInput,
  UpdateTaskInput,
  BatchTaskActionInput,
  PlannerStats
} from '../types';

// ── Date Helpers ─────────────────────────────────────────────────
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

const PLANNER_STALE_TIME = 1000 * 60 * 2; // 2 minutes (mutations keep cache synced)
export const PLANNER_LISTS_BUNDLE_KEY = ['planner', 'lists-bundle'] as const;
export const ORBITMAIL_STATUS_KEY = ['planner', 'orbitmail-status'] as const;

interface PlannerListsBundleResponse {
  lists?: any[];
  folders?: any[];
  smartCounts?: {
    inbox?: number;
    today?: number;
    todayOnly?: number;
    overdue?: number;
    tomorrow?: number;
    next7Days?: number;
    all?: number;
    inProgress?: number;
    completed?: number;
    completedToday?: number;
    wontDo?: number;
    trashed?: number;
    orbitmail?: number;
    eisenhower?: {
      q1?: number;
      q2?: number;
      q3?: number;
      q4?: number;
    };
  };
  inboxId?: string | null;
}

function selectTaskLists(res: PlannerListsBundleResponse): TaskList[] {
  const rawLists = Array.isArray(res?.lists) ? res.lists : [];
  return rawLists.map((l: any) => ({
    id: l.id,
    name: l.name,
    color: l.color || '#8b5cf6',
    icon: l.icon || 'List',
    folderId: l.folderId || undefined,
    isInbox: Boolean(l.isInbox),
    columns: Array.isArray(l.columns)
      ? l.columns.map(
          (col: any): TaskSection => ({
            id: col.id,
            listId: col.listId || l.id,
            name: col.name,
            orderIndex: Number(col.orderIndex || 0)
          })
        )
      : [],
    activeCount: Number(l.activeCount ?? 0),
    totalCount: Number(l.totalCount ?? 0),
    taskCount: Number(l.activeCount ?? l.totalCount ?? 0)
  }));
}

function selectTaskFolders(res: PlannerListsBundleResponse): TaskFolder[] {
  const rawFolders = Array.isArray(res?.folders) ? res.folders : [];
  return rawFolders.map((f: any) => ({
    id: f.id,
    name: f.name,
    isCollapsed: Boolean(f.isCollapsed)
  }));
}

function selectPlannerStats(res: PlannerListsBundleResponse): PlannerStats {
  const sc = res?.smartCounts;
  if (sc) {
    return {
      inboxCount: Number(sc.inbox || 0),
      todayCount: Number(sc.today || 0),
      tomorrowCount: Number(sc.tomorrow || 0),
      next7DaysCount: Number(sc.next7Days || 0),
      allCount: Number(sc.all || 0),
      pendingCount: Number(sc.all || 0),
      inProgressCount: Number(sc.inProgress || 0),
      overdueCount: Number(sc.overdue || 0),
      completedCount: Number(sc.completed || 0),
      completedTodayCount: Number(sc.completedToday || 0),
      wontDoCount: Number(sc.wontDo || 0),
      trashedCount: Number(sc.trashed || 0),
      orbitmailCount: Number(sc.orbitmail || 0),
      eisenhower: {
        q1: Number(sc.eisenhower?.q1 || 0),
        q2: Number(sc.eisenhower?.q2 || 0),
        q3: Number(sc.eisenhower?.q3 || 0),
        q4: Number(sc.eisenhower?.q4 || 0)
      },
      inboxId: res?.inboxId ?? null
    };
  }
  return {
    inboxCount: 0,
    todayCount: 0,
    tomorrowCount: 0,
    next7DaysCount: 0,
    allCount: 0,
    pendingCount: 0,
    inProgressCount: 0,
    overdueCount: 0,
    completedCount: 0,
    completedTodayCount: 0,
    wontDoCount: 0,
    trashedCount: 0,
    orbitmailCount: 0,
    eisenhower: { q1: 0, q2: 0, q3: 0, q4: 0 },
    inboxId: null
  };
}

function selectInboxId(res: PlannerListsBundleResponse): string | null {
  return res?.inboxId ?? null;
}

function buildNormalizedTaskParams(filter?: {
  smartView?: SmartView;
  listId?: string;
  search?: string;
  orbitmail?: boolean;
}) {
  const serverFilter: {
    search?: string;
    listId?: string;
    dueDate?: string;
    status?: string;
    orbitmail?: boolean;
  } = {};

  if (filter?.search && filter.search.trim()) {
    serverFilter.search = filter.search.trim();
  }
  if (filter?.listId) {
    serverFilter.listId = filter.listId;
  }
  if (filter?.orbitmail) {
    serverFilter.orbitmail = true;
  }
  if (filter?.smartView) {
    switch (filter.smartView) {
      case 'inbox':
        serverFilter.listId = 'inbox';
        break;
      case 'today':
        serverFilter.dueDate = 'today';
        break;
      case 'tomorrow':
        serverFilter.dueDate = 'tomorrow';
        break;
      case '7days':
        serverFilter.dueDate = '7days';
        break;
      case 'wont_do':
        serverFilter.status = 'wont_do';
        break;
      case 'completed':
        serverFilter.status = 'done';
        break;
      case 'trash':
        serverFilter.status = 'trashed';
        break;
      case 'all':
      case 'matrix':
      default:
        break;
    }
  }

  return serverFilter;
}

export function useTasks(filter?: {
  smartView?: SmartView;
  listId?: string;
  tag?: string;
  search?: string;
  orbitmail?: boolean;
  quadrant?: 'q1' | 'q2' | 'q3' | 'q4';
}) {
  const serverFilter = buildNormalizedTaskParams(filter);
  const tagFilter = filter?.tag;
  const quadrantFilter = filter?.quadrant;

  const selectFilteredTasks = useCallback(
    (tasks: Task[]): Task[] => {
      let result = tasks;
      if (tagFilter) {
        const cleanTag = tagFilter.replace(/^#/, '').toLowerCase();
        result = result.filter((t) => t.tags.some((tg) => tg.toLowerCase() === cleanTag));
      }
      if (quadrantFilter) {
        result = result.filter((t) => {
          if (quadrantFilter === 'q1') return t.priority === 'urgent';
          if (quadrantFilter === 'q2') return t.priority === 'high';
          if (quadrantFilter === 'q3') return t.priority === 'medium';
          if (quadrantFilter === 'q4') return t.priority === 'low' || t.priority === 'none';
          return true;
        });
      }
      return result;
    },
    [tagFilter, quadrantFilter]
  );

  return useQuery({
    queryKey: ['planner', 'tasks', serverFilter],
    queryFn: async (): Promise<Task[]> => {
      const params = new URLSearchParams();
      params.set('today', getIsoDate(0));
      if (serverFilter.search) params.set('search', serverFilter.search);
      if (serverFilter.listId) params.set('listId', serverFilter.listId);
      if (serverFilter.dueDate) params.set('dueDate', serverFilter.dueDate);
      if (serverFilter.status) params.set('status', serverFilter.status);
      if (serverFilter.orbitmail) params.set('orbitmail', 'true');

      const qs = params.toString();
      const endpoint = `/api/planner/tasks${qs ? `?${qs}` : ''}`;
      const res = await api.get<{ tasks?: any[]; total?: number }>(endpoint);
      const rawTasks = Array.isArray(res?.tasks) ? res.tasks : [];
      return rawTasks.map(normalizeTask);
    },
    select: tagFilter || quadrantFilter ? selectFilteredTasks : undefined,
    staleTime: PLANNER_STALE_TIME
  });
}

function usePlannerListsBundle<T>(select: (res: PlannerListsBundleResponse) => T) {
  return useQuery({
    queryKey: PLANNER_LISTS_BUNDLE_KEY,
    queryFn: () => {
      const today = getIsoDate(0);
      return api.get<PlannerListsBundleResponse>(`/api/planner/lists?today=${encodeURIComponent(today)}`);
    },
    select,
    staleTime: PLANNER_STALE_TIME
  });
}

export function useTaskLists() {
  return usePlannerListsBundle(selectTaskLists);
}

export function useTaskFolders() {
  return usePlannerListsBundle(selectTaskFolders);
}

export function usePlannerStats() {
  return usePlannerListsBundle(selectPlannerStats);
}

export function useInboxId() {
  return usePlannerListsBundle(selectInboxId);
}

// ── Task Mutations (Real D1 Database Persistence) ─────────────────

function patchCachedTask(
  queryClient: ReturnType<typeof useQueryClient>,
  taskId: string,
  updater: (task: Task) => Task
) {
  queryClient.setQueriesData<Task[]>({ queryKey: ['planner', 'tasks'] }, (old) => {
    if (!Array.isArray(old)) return old;
    return old.map((t) => (t.id === taskId ? updater(t) : t));
  });
}

export function useCreateTask() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (input: CreateTaskInput): Promise<Task> => {
      const payload: any = {
        title: input.title,
        priority: input.priority || 'medium',
        kind: input.kind || 'TEXT',
        dueDate: input.dueDate || null,
        dueTime: input.dueTime || null,
        isAllDay: input.isAllDay ? 1 : 0,
        timeZone: input.timeZone || null,
        annoyingAlert: input.annoyingAlert ? 1 : 0,
        orbitmailNotify: Boolean(input.orbitmailNotify),
        listId: input.listId || null,
        columnId: input.columnId || null,
        parentTaskId: input.parentTaskId || null,
        tags: input.tags || [],
        notes: input.notes || '',
        status: input.status || (input.completed ? 'done' : 'todo'),
        recurrence: input.recurrence || 'none',
        recurrenceRule: input.recurrenceRule || null,
        repeatFrom: input.repeatFrom || 'due_date',
        reminderTime: input.reminderTime || null,
        isPinned: input.isPinned ? 1 : 0,
        expectedCost: input.expectedCost || 0,
        budgetCategory: input.budgetCategory || null,
        subtasks: input.subtasks || []
      };

      const res = await api.post<{ task: any }>('/api/planner/tasks', payload);
      return normalizeTask(res.task);
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['planner', 'tasks'], refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: PLANNER_LISTS_BUNDLE_KEY, refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: ORBITMAIL_STATUS_KEY, refetchType: 'active' });
    }
  });
}

export function useSetTaskWontDo() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async ({ taskId, wontDo }: { taskId: string; wontDo: boolean }): Promise<Task> => {
      const res = await api.patch<{ task: any }>(`/api/planner/tasks/${taskId}/status`, {
        status: wontDo ? 'wont_do' : 'todo'
      });
      return normalizeTask(res.task);
    },
    onSuccess: (updatedTask) => {
      patchCachedTask(queryClient, updatedTask.id, () => updatedTask);
      queryClient.invalidateQueries({ queryKey: ['planner', 'tasks'], refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: PLANNER_LISTS_BUNDLE_KEY, refetchType: 'active' });
    }
  });
}

export function useBatchTasks() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (
      payload: Omit<BatchTaskActionInput, 'data'> & {
        data?: {
          dueDate?: string | null;
          listId?: string | null;
          columnId?: string | null;
          priority?: string;
        };
      }
    ) => {
      return await api.post<{ success: boolean; count: number }>('/api/planner/tasks/batch', payload);
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['planner', 'tasks'], refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: PLANNER_LISTS_BUNDLE_KEY, refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: ORBITMAIL_STATUS_KEY, refetchType: 'active' });
    }
  });
}

export function useUpdateTask() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async ({ taskId, data }: { taskId: string; data: UpdateTaskInput }): Promise<Task> => {
      const payload: any = { ...data };
      if (data.status === 'done' || data.completed === true) {
        payload.status = 'done';
        payload.completed = true;
      } else if (data.status === 'todo' || data.status === 'in_progress' || data.completed === false) {
        payload.status = data.status || 'todo';
        payload.completed = false;
      }
      if (data.orbitmailNotify !== undefined) {
        payload.orbitmailNotify = Boolean(data.orbitmailNotify);
      }

      const today = getIsoDate(0);
      const res = await api.put<{ task: any }>(
        `/api/planner/tasks/${taskId}?today=${encodeURIComponent(today)}`,
        payload
      );
      return normalizeTask(res.task);
    },
    onSuccess: (updatedTask, { data }) => {
      patchCachedTask(queryClient, updatedTask.id, () => updatedTask);
      const membershipChanged =
        data.status !== undefined ||
        data.completed !== undefined ||
        data.dueDate !== undefined ||
        data.listId !== undefined ||
        data.columnId !== undefined ||
        data.orbitmailNotify !== undefined;
      if (membershipChanged) {
        queryClient.invalidateQueries({ queryKey: ['planner', 'tasks'], refetchType: 'active' });
        queryClient.invalidateQueries({ queryKey: PLANNER_LISTS_BUNDLE_KEY, refetchType: 'active' });
        queryClient.invalidateQueries({ queryKey: ORBITMAIL_STATUS_KEY, refetchType: 'active' });
      }
    }
  });
}

export function useDeleteTask() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (input: string | { taskId: string; permanent?: boolean }): Promise<string> => {
      const taskId = typeof input === 'string' ? input : input.taskId;
      const permanent = typeof input === 'object' && Boolean(input.permanent);
      const qs = permanent ? '?permanent=true' : '';
      await api.delete(`/api/planner/tasks/${taskId}${qs}`);
      return taskId;
    },
    onMutate: async (input) => {
      const taskId = typeof input === 'string' ? input : input.taskId;
      await queryClient.cancelQueries({ queryKey: ['planner', 'tasks'] });
      const previous = queryClient.getQueriesData<Task[]>({ queryKey: ['planner', 'tasks'] });
      queryClient.setQueriesData<Task[]>({ queryKey: ['planner', 'tasks'] }, (old) =>
        Array.isArray(old) ? old.filter((t) => t.id !== taskId) : old
      );
      return { previous };
    },
    onError: (_err, _input, context) => {
      context?.previous.forEach(([key, data]) => {
        queryClient.setQueryData(key, data);
      });
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['planner', 'tasks'], refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: PLANNER_LISTS_BUNDLE_KEY, refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: ORBITMAIL_STATUS_KEY, refetchType: 'active' });
    }
  });
}

export function useRestoreTask() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (taskId: string): Promise<Task> => {
      const res = await api.post<{ task: any }>(`/api/planner/tasks/${taskId}/restore`, {});
      return normalizeTask(res.task);
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['planner', 'tasks'], refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: PLANNER_LISTS_BUNDLE_KEY, refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: ORBITMAIL_STATUS_KEY, refetchType: 'active' });
    }
  });
}

export function useEmptyTrash() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (): Promise<{ emptied: boolean; count: number }> => {
      return await api.post<{ emptied: boolean; count: number }>('/api/planner/tasks/trash/empty', {});
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['planner', 'tasks'], refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: PLANNER_LISTS_BUNDLE_KEY, refetchType: 'active' });
    }
  });
}

export function useReorderTask() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async ({
      taskId,
      orderIndex,
      columnId,
      listId
    }: {
      taskId: string;
      orderIndex: number;
      columnId?: string | null;
      listId?: string | null;
    }): Promise<Task> => {
      const res = await api.post<{ task: any }>(`/api/planner/tasks/${taskId}/reorder`, {
        orderIndex,
        columnId,
        listId
      });
      return normalizeTask(res.task);
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['planner', 'tasks'], refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: PLANNER_LISTS_BUNDLE_KEY, refetchType: 'active' });
    }
  });
}

export function useToggleTaskComplete() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (taskId: string): Promise<Task> => {
      const today = getIsoDate(0);
      const res = await api.patch<{ task: any }>(
        `/api/planner/tasks/${taskId}/status?today=${encodeURIComponent(today)}`,
        {}
      );
      return normalizeTask(res.task);
    },
    onMutate: async (taskId) => {
      await queryClient.cancelQueries({ queryKey: ['planner', 'tasks'] });
      const previous = queryClient.getQueriesData<Task[]>({ queryKey: ['planner', 'tasks'] });
      patchCachedTask(queryClient, taskId, (t) => {
        const nextCompleted = !(t.completed || t.status === 'done');
        return {
          ...t,
          completed: nextCompleted,
          wontDo: false,
          status: nextCompleted ? 'done' : 'todo'
        };
      });
      return { previous };
    },
    onError: (_err, _taskId, context) => {
      context?.previous.forEach(([key, data]) => {
        queryClient.setQueryData(key, data);
      });
    },
    onSuccess: (updatedTask) => {
      patchCachedTask(queryClient, updatedTask.id, () => updatedTask);
      queryClient.invalidateQueries({ queryKey: ['planner', 'tasks'], refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: PLANNER_LISTS_BUNDLE_KEY, refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: ORBITMAIL_STATUS_KEY, refetchType: 'active' });
    }
  });
}

// ── Subtask Mutations ─────────────────────────────────────────────

export function useAddSubtask() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async ({
      taskId,
      title,
      dueDate
    }: {
      taskId: string;
      title: string;
      dueDate?: string;
    }): Promise<Subtask> => {
      const res = await api.post<{ subtask: any }>(`/api/planner/tasks/${taskId}/subtasks`, {
        title,
        dueDate: dueDate || null
      });

      const st = res.subtask;
      return {
        id: st.id,
        taskId: st.taskId || taskId,
        title: st.title,
        completed: st.isCompleted === 1 || Boolean(st.completed),
        dueDate: st.dueDate || undefined,
        createdAt: st.createdAt || new Date().toISOString()
      };
    },
    onSuccess: (newSubtask, { taskId }) => {
      patchCachedTask(queryClient, taskId, (t) => ({
        ...t,
        subtasks: [...(t.subtasks || []), newSubtask]
      }));
    }
  });
}

export function useToggleSubtask() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async ({
      subtaskId,
      completed
    }: {
      taskId: string;
      subtaskId: string;
      completed?: boolean;
    }): Promise<void> => {
      const isCompletedVal = completed !== undefined ? (completed ? 1 : 0) : 1;
      await api.put(`/api/planner/tasks/subtasks/${subtaskId}`, {
        isCompleted: isCompletedVal
      });
    },
    onMutate: async ({ taskId, subtaskId, completed }) => {
      await queryClient.cancelQueries({ queryKey: ['planner', 'tasks'] });
      const previous = queryClient.getQueriesData<Task[]>({ queryKey: ['planner', 'tasks'] });
      patchCachedTask(queryClient, taskId, (t) => ({
        ...t,
        subtasks: (t.subtasks || []).map((st) =>
          st.id === subtaskId ? { ...st, completed: completed ?? !st.completed } : st
        )
      }));
      return { previous };
    },
    onError: (_err, _vars, context) => {
      context?.previous.forEach(([key, data]) => {
        queryClient.setQueryData(key, data);
      });
    }
  });
}

export function useDeleteSubtask() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async ({
      subtaskId
    }: {
      taskId: string;
      subtaskId: string;
    }): Promise<void> => {
      await api.delete(`/api/planner/tasks/subtasks/${subtaskId}`);
    },
    onMutate: async ({ taskId, subtaskId }) => {
      await queryClient.cancelQueries({ queryKey: ['planner', 'tasks'] });
      const previous = queryClient.getQueriesData<Task[]>({ queryKey: ['planner', 'tasks'] });
      patchCachedTask(queryClient, taskId, (t) => ({
        ...t,
        subtasks: (t.subtasks || []).filter((st) => st.id !== subtaskId)
      }));
      return { previous };
    },
    onError: (_err, _vars, context) => {
      context?.previous.forEach(([key, data]) => {
        queryClient.setQueryData(key, data);
      });
    }
  });
}

// ── List, Folder & Column Mutations ───────────────────────────────

export function useCreateList() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async ({
      name,
      color,
      folderId
    }: {
      name: string;
      color: string;
      folderId?: string;
    }): Promise<TaskList> => {
      const res = await api.post<{ list: any }>('/api/planner/lists', {
        name,
        color: color || '#8b5cf6',
        folderId: folderId || null
      });

      const l = res.list;
      return {
        id: l.id,
        name: l.name,
        color: l.color,
        icon: l.icon || 'List',
        folderId: l.folderId || undefined,
        isInbox: Boolean(l.isInbox),
        columns: Array.isArray(l.columns) ? l.columns : [],
        activeCount: 0,
        totalCount: 0,
        taskCount: 0
      };
    },
    onSuccess: (createdList) => {
      queryClient.setQueryData<PlannerListsBundleResponse>(PLANNER_LISTS_BUNDLE_KEY, (old) => {
        if (!old) return old;
        return {
          ...old,
          lists: [...(old.lists || []), { ...createdList, activeCount: 0, totalCount: 0 }]
        };
      });
    }
  });
}

export function useDeleteList() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (listId: string): Promise<string> => {
      await api.delete(`/api/planner/lists/${listId}`);
      return listId;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['planner', 'tasks'], refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: PLANNER_LISTS_BUNDLE_KEY, refetchType: 'active' });
    }
  });
}

export function useToggleFolderCollapse() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (folderId: string): Promise<void> => {
      const bundle = queryClient.getQueryData<PlannerListsBundleResponse>(PLANNER_LISTS_BUNDLE_KEY);
      const target = bundle?.folders?.find((f: any) => f.id === folderId);
      const nextCollapsed = target ? !Boolean(target.isCollapsed) : true;

      queryClient.setQueryData<PlannerListsBundleResponse>(PLANNER_LISTS_BUNDLE_KEY, (old) => {
        if (!old || !Array.isArray(old.folders)) return old;
        return {
          ...old,
          folders: old.folders.map((f: any) =>
            f.id === folderId ? { ...f, isCollapsed: nextCollapsed ? 1 : 0 } : f
          )
        };
      });

      await api.put(`/api/planner/lists/folders/${folderId}`, {
        isCollapsed: nextCollapsed ? 1 : 0
      });
    }
  });
}

export function useCreateFolder() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (name: string): Promise<TaskFolder> => {
      const res = await api.post<{ folder: any }>('/api/planner/lists/folders', {
        name,
        isCollapsed: 0
      });

      const f = res.folder;
      return {
        id: f.id,
        name: f.name,
        isCollapsed: Boolean(f.isCollapsed)
      };
    },
    onSuccess: (createdFolder) => {
      queryClient.setQueryData<PlannerListsBundleResponse>(PLANNER_LISTS_BUNDLE_KEY, (old) => {
        if (!old) return old;
        return {
          ...old,
          folders: [...(old.folders || []), { ...createdFolder, isCollapsed: createdFolder.isCollapsed ? 1 : 0 }]
        };
      });
    }
  });
}

export function useCreateColumn() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async ({
      listId,
      name,
      orderIndex
    }: {
      listId: string;
      name: string;
      orderIndex?: number;
    }): Promise<TaskSection> => {
      const res = await api.post<{ column: TaskSection }>(`/api/planner/lists/${listId}/columns`, {
        name,
        orderIndex
      });
      return res.column;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: PLANNER_LISTS_BUNDLE_KEY, refetchType: 'active' });
    }
  });
}

export function useUpdateColumn() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async ({
      columnId,
      name,
      orderIndex
    }: {
      columnId: string;
      name?: string;
      orderIndex?: number;
    }): Promise<TaskSection> => {
      const res = await api.put<{ column: TaskSection }>(`/api/planner/lists/columns/${columnId}`, {
        name,
        orderIndex
      });
      return res.column;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: PLANNER_LISTS_BUNDLE_KEY, refetchType: 'active' });
    }
  });
}

export function useDeleteColumn() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (columnId: string): Promise<{ deleted: boolean; id: string }> => {
      return await api.delete<{ deleted: boolean; id: string }>(
        `/api/planner/lists/columns/${columnId}`
      );
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['planner', 'tasks'], refetchType: 'active' });
      queryClient.invalidateQueries({ queryKey: PLANNER_LISTS_BUNDLE_KEY, refetchType: 'active' });
    }
  });
}

// ── OrbitMail Hooks ───────────────────────────────────────────────

export interface OrbitMailDispatchLog {
  id: string;
  type: 'digest' | 'reminder' | 'broadcast';
  subject: string;
  provider: 'orbitmail' | 'gmail' | 'resend' | 'devlog';
  status: 'sent' | 'logged';
  sentAt: string;
  taskCount: number;
}

export interface OrbitMailStatusResponse {
  provider: 'orbitmail' | 'gmail' | 'resend' | 'devlog';
  orbitmailConfigured: boolean;
  email: string;
  alertTasksCount: number;
  overdueCount: number;
  todayCount: number;
  pendingCount: number;
  recentDispatches: OrbitMailDispatchLog[];
}

export function useOrbitMailStatus() {
  return useQuery({
    queryKey: ORBITMAIL_STATUS_KEY,
    queryFn: () => {
      const today = getIsoDate(0);
      return api.get<OrbitMailStatusResponse>(
        `/api/planner/orbitmail/status?today=${encodeURIComponent(today)}`
      );
    },
    staleTime: PLANNER_STALE_TIME
  });
}

export function useSendOrbitMailDigest() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async () => {
      return await api.post<{
        dispatch: {
          provider: string;
          status: string;
          messageId: string;
          sentAt: string;
        };
        counts: {
          overdue: number;
          today: number;
          orbitmailAlerts: number;
          pending: number;
        };
      }>('/api/planner/orbitmail/send-digest', {
        today: getIsoDate(0)
      });
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ORBITMAIL_STATUS_KEY, refetchType: 'active' });
    }
  });
}

export function useSendTaskOrbitMailReminder() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (taskId: string) => {
      return await api.post<{
        dispatch: {
          provider: string;
          status: string;
          messageId: string;
          sentAt: string;
        };
        taskId: string;
      }>(`/api/planner/orbitmail/remind/${taskId}`, {});
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ORBITMAIL_STATUS_KEY, refetchType: 'active' });
    }
  });
}
