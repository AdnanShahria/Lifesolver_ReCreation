import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { api } from '../../_core/api';
import { useAuth } from '../../_core/AuthContext';
import type {
  ActiveFocusState,
  FocusMode,
  FocusSession,
  FocusSessionStatus,
  FocusSettings,
  FocusStatsResponse,
  FocusTimer,
  StatsRange,
  TimerDetailStatsResponse,
  TrendsRange,
} from '../types';

export const FOCUS_KEYS = {
  all: ['focus'] as const,
  timers: (userId: string) => ['focus', userId, 'timers'] as const,
  timerStats: (userId: string, id: string, period: TrendsRange, anchor: string) =>
    ['focus', userId, 'timer-stats', id, period, anchor] as const,
  sessions: (userId: string, filters?: { from?: string; to?: string; timerId?: string }) =>
    ['focus', userId, 'sessions', filters ?? {}] as const,
  stats: (
    userId: string,
    params: {
      range: StatsRange;
      trendsRange: TrendsRange;
      groupBy: string;
      anchor: string;
      from?: string;
      to?: string;
    }
  ) => ['focus', userId, 'stats', params] as const,
  settings: (userId: string) => ['focus', userId, 'settings'] as const,
  activeState: (userId: string) => ['focus', userId, 'active-state'] as const,
};

export function useFocusTimers(enabled = true) {
  const { user } = useAuth();
  const uid = user?.id ?? 'anon';
  return useQuery({
    queryKey: FOCUS_KEYS.timers(uid),
    queryFn: async () => {
      const res = await api.get<{ timers: FocusTimer[] }>('/api/focus/timers');
      return res.timers;
    },
    enabled: enabled && Boolean(user?.id),
    staleTime: 60_000,
  });
}

export function useFocusTimerDetail(
  timerId: string | null,
  period: TrendsRange,
  anchor: string,
  enabled = true
) {
  const { user } = useAuth();
  const uid = user?.id ?? 'anon';
  return useQuery({
    queryKey: FOCUS_KEYS.timerStats(uid, timerId || '', period, anchor),
    queryFn: () =>
      api.get<TimerDetailStatsResponse>(
        `/api/focus/timers/${encodeURIComponent(timerId!)}/stats?period=${period}&anchor=${anchor}`
      ),
    enabled: Boolean(timerId) && Boolean(user?.id) && enabled,
    staleTime: 30_000,
  });
}

export function useFocusSessions(
  filters?: { from?: string; to?: string; timerId?: string; limit?: number },
  enabled = true
) {
  const { user } = useAuth();
  const uid = user?.id ?? 'anon';
  const qs = new URLSearchParams();
  if (filters?.from) qs.set('from', filters.from);
  if (filters?.to) qs.set('to', filters.to);
  if (filters?.timerId) qs.set('timerId', filters.timerId);
  if (filters?.limit) qs.set('limit', String(filters.limit));

  return useQuery({
    queryKey: FOCUS_KEYS.sessions(uid, filters),
    queryFn: async () => {
      const res = await api.get<{ sessions: FocusSession[] }>(
        `/api/focus/sessions${qs.toString() ? `?${qs.toString()}` : ''}`
      );
      return res.sessions;
    },
    enabled: enabled && Boolean(user?.id),
    staleTime: 30_000,
  });
}

export function useFocusStats(
  params: {
    range: StatsRange;
    trendsRange: TrendsRange;
    groupBy: 'timer' | 'task' | 'mode';
    anchor: string;
    from?: string;
    to?: string;
  },
  enabled = true
) {
  const { user } = useAuth();
  const uid = user?.id ?? 'anon';
  const qs = new URLSearchParams({
    range: params.range,
    trendsRange: params.trendsRange,
    groupBy: params.groupBy,
    anchor: params.anchor,
  });
  if (params.from) qs.set('from', params.from);
  if (params.to) qs.set('to', params.to);

  return useQuery({
    queryKey: FOCUS_KEYS.stats(uid, params),
    queryFn: () => api.get<FocusStatsResponse>(`/api/focus/stats?${qs.toString()}`),
    enabled: enabled && Boolean(user?.id),
    staleTime: 30_000,
  });
}

export function useFocusSettings(enabled = true) {
  const { user } = useAuth();
  const uid = user?.id ?? 'anon';
  return useQuery({
    queryKey: FOCUS_KEYS.settings(uid),
    queryFn: async () => {
      const res = await api.get<{ settings: FocusSettings }>('/api/focus/settings');
      return res.settings;
    },
    enabled: enabled && Boolean(user?.id),
    staleTime: 120_000,
  });
}

export function useFocusMutations() {
  const qc = useQueryClient();
  const { user } = useAuth();
  const uid = user?.id ?? 'anon';

  const invalidateAll = () => {
    void qc.invalidateQueries({ queryKey: FOCUS_KEYS.all });
  };

  const createTimer = useMutation({
    mutationFn: (payload: {
      name: string;
      icon: string;
      monogram?: string | null;
      color: string;
      mode: FocusMode;
      defaultMinutes: number;
      shortBreakMinutes?: number;
      longBreakMinutes?: number;
      isPinned?: boolean;
    }) => api.post<{ timer: FocusTimer }>('/api/focus/timers', payload),
    onSuccess: invalidateAll,
  });

  const updateTimer = useMutation({
    mutationFn: ({ id, ...payload }: Partial<FocusTimer> & { id: string }) =>
      api.put<{ timer: FocusTimer }>(`/api/focus/timers/${encodeURIComponent(id)}`, payload),
    onSuccess: invalidateAll,
  });

  const deleteTimer = useMutation({
    mutationFn: (id: string) =>
      api.delete<{ deleted: boolean }>(`/api/focus/timers/${encodeURIComponent(id)}`),
    onSuccess: invalidateAll,
  });

  const createSession = useMutation({
    mutationFn: (payload: {
      type: FocusMode | 'deep_work';
      timerId?: string | null;
      taskId?: string | null;
      mindNoteId?: string | null;
      label?: string | null;
      durationMinutes?: number;
      durationSeconds?: number;
      plannedSeconds?: number;
      startedAt?: string;
      endedAt?: string;
      status?: FocusSessionStatus;
      note?: string | null;
      flowRating?: 1 | 2 | 3 | null;
      interruptions?: number;
      ambientSound?: string | null;
      strictMode?: boolean;
      deviceType?: string;
      markTaskDone?: boolean;
    }) => api.post<{ session: FocusSession }>('/api/focus/sessions', payload),
    onSuccess: invalidateAll,
  });

  const updateSession = useMutation({
    mutationFn: ({
      id,
      ...payload
    }: {
      id: string;
      label?: string | null;
      note?: string | null;
      flowRating?: 1 | 2 | 3 | null;
      durationMinutes?: number;
      durationSeconds?: number;
      status?: FocusSessionStatus;
    }) => api.patch<{ session: FocusSession }>(`/api/focus/sessions/${encodeURIComponent(id)}`, payload),
    onSuccess: invalidateAll,
  });

  const deleteSession = useMutation({
    mutationFn: (id: string) =>
      api.delete<{ deleted: boolean }>(`/api/focus/sessions/${encodeURIComponent(id)}`),
    onSuccess: invalidateAll,
  });

  const parkToTask = useMutation({
    mutationFn: (payload: { sessionId?: string; title: string; dueDate?: string; priority?: string }) =>
      api.post<{ task: { id: string; title: string } }>(
        `/api/focus/sessions/${encodeURIComponent(payload.sessionId || 'quick')}/park-to-task`,
        {
          title: payload.title,
          dueDate: payload.dueDate,
          priority: payload.priority || 'medium',
        }
      ),
    onSuccess: () => {
      void qc.invalidateQueries({ queryKey: ['planner'] });
    },
  });

  const updateSettings = useMutation({
    mutationFn: (payload: Partial<FocusSettings>) =>
      api.put<{ settings: FocusSettings }>('/api/focus/settings', payload),
    onSuccess: (data) => {
      qc.setQueryData(FOCUS_KEYS.settings(uid), data.settings);
      void qc.invalidateQueries({ queryKey: FOCUS_KEYS.all });
    },
  });

  const syncActiveState = useMutation({
    mutationFn: (payload: Partial<ActiveFocusState>) =>
      api.put<{ activeState: ActiveFocusState }>('/api/focus/active-state', payload),
  });

  const lockDetox = useMutation({
    mutationFn: (minutes: number) =>
      api.post<{ locked: boolean; minutes: number; lockedUntil: string; emergencyCode: string }>(
        '/api/focus/detox/lock',
        { minutes }
      ),
  });

  const unlockDetox = useMutation({
    mutationFn: (code: string) =>
      api.post<{ unlocked: boolean }>('/api/focus/detox/unlock', { code }),
    onSuccess: invalidateAll,
  });

  return {
    createTimer,
    updateTimer,
    deleteTimer,
    createSession,
    updateSession,
    deleteSession,
    parkToTask,
    updateSettings,
    syncActiveState,
    lockDetox,
    unlockDetox,
  };
}
