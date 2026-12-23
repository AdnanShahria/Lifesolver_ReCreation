import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { api } from '../../../_core/api';
import { getIsoDate } from './plannerHelpers';
import { ORBITMAIL_STATUS_KEY, PLANNER_STALE_TIME } from './plannerQueries';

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

