import { useCallback } from 'react';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { api } from '../../../_core/api';
import type { PlannerStats, SmartView, Task, TaskFolder, TaskList, TaskSection } from '../../types';
import { calculatePlannerStats, getIsoDate, normalizeTask } from './plannerHelpers';

export const PLANNER_STALE_TIME = 1000 * 60 * 2; // 2 minutes (mutations keep cache synced)
export const PLANNER_LISTS_BUNDLE_KEY = ['planner', 'lists-bundle'] as const;
export const ORBITMAIL_STATUS_KEY = ['planner', 'orbitmail-status'] as const;

export interface PlannerListsBundleResponse {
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

export function patchCachedTask(
  queryClient: ReturnType<typeof useQueryClient>,
  taskId: string,
  updater: (task: Task) => Task
) {
  queryClient.setQueriesData<Task[]>({ queryKey: ['planner', 'tasks'] }, (old) => {
    if (!Array.isArray(old)) return old;
    return old.map((t) => (t.id === taskId ? updater(t) : t));
  });
}

