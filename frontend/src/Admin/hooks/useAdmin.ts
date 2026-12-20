import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import { api } from '../../_core/api';
import { getIsoDate } from '../../Planner/hooks/usePlanner';

// ── Types ────────────────────────────────────────────────────────

export interface AdminMe {
  isAdmin: boolean;
  adminId: string;
  adminEmail: string | null;
}

export interface AdminMetrics {
  system: {
    status: string;
    version: string;
    environment: string;
    edgeRuntime: string;
    timestamp: string;
    uptimeFormatted: string;
    ssl: string;
  };
  health: {
    databaseConnected: boolean;
    dbLatencyMs: number;
    kvStatus: string;
    r2Status: string;
    aiStatus: string;
  };
  kpis: {
    totalUsers: number;
    totalTasks: number;
    pendingTasks: number;
    overdueTasks: number;
    completedTasks: number;
    orbitmailAlertTasks: number;
    totalTransactions: number;
    totalIndexedRows: number;
    activeSessionsEstimate: number;
    cacheHitRate: string;
  };
  tables: {
    users: number;
    tasks: number;
    transactions: number;
    budgets: number;
    savings: number;
    bills: number;
    loans: number;
  };
}

export interface AdminPlannerOverview {
  summary: {
    totalTasks: number;
    pendingTasks: number;
    todoTasks: number;
    inProgressTasks: number;
    overdueTasks: number;
    dueTodayTasks: number;
    dueTomorrowTasks: number;
    dueNext7DaysTasks: number;
    inboxBacklog: number;
    completedTasks: number;
    completedTodayTasks: number;
    wontDoTasks: number;
    trashedTasks: number;
    completionRatePct: number;
    totalLists: number;
    totalFolders: number;
    totalSections: number;
    totalSubtasks: number;
    completedSubtasks: number;
  };
  eisenhower: {
    q1Urgent: number;
    q2High: number;
    q3Medium: number;
    q4LowNone: number;
  };
  orbitmail: {
    provider: 'orbitmail' | 'gmail' | 'resend' | 'devlog';
    configured: boolean;
    alertTasksCount: number;
    overdueUsersCount: number;
    totalDispatches: number;
    lastDispatchAt: string | null;
  };
  userBreakdown: Array<{
    userId: string;
    name: string;
    email: string;
    plan: string;
    totalTasks: number;
    pendingTasks: number;
    overdueTasks: number;
    completedTasks: number;
    inboxCount: number;
    orbitmailAlerts: number;
    completionRatePct: number;
  }>;
  overdueRadar: Array<{
    id: string;
    title: string;
    priority: string;
    status: string;
    dueDate: string;
    ownerName: string;
    ownerEmail: string;
    orbitmailNotify: boolean;
  }>;
}

export interface AdminUser {
  id: string;
  name: string;
  email: string;
  isVerified: boolean;
  avatarUrl: string | null;
  createdAt: string | null;
  plan: string;
}

export interface AdminFinancials {
  ledgerIntegrity: {
    totalTransactionsCount: number;
    totalInflow: number;
    totalOutflow: number;
    netSolvencyBalance: number;
    specialCapitalVolume: number;
    solvencyStatus: 'SOLVENT' | 'DEFICIT';
    zeroEntropyAudit: string;
  };
}

export interface AdminOrbitMailBroadcastResult {
  dryRun: boolean;
  recipientCount?: number;
  sentCount?: number;
  totalOverdueTasks: number;
  recipients?: Array<{
    userId: string;
    name: string;
    email: string;
    overdueCount: number;
    sampleTitles: string[];
  }>;
  results?: Array<{
    userId: string;
    email: string;
    overdueCount: number;
    dispatch: {
      provider: string;
      status: string;
      messageId: string;
      sentAt: string;
    };
  }>;
}

export interface AdminUsageAnalytics {
  filter: {
    days: number;
    cutoffDate: string;
    userId: string | null;
  };
  summary: {
    totalEvents: number;
    activeUsers: number;
    uniqueFeatures: number;
  };
  dailyUsagePerUser: Array<{
    eventDate: string;
    userId: string;
    userName: string;
    userEmail: string;
    totalEvents: number;
    uniqueFeatures: number;
    featureKeys: string[];
  }>;
  featureBreakdown: Array<{
    featureKey: string;
    category: string;
    count: number;
    uniqueUsers: number;
    lastUsedAt: string | null;
  }>;
  historicalLogs: Array<{
    id: string;
    userId: string;
    userName: string;
    userEmail: string;
    featureKey: string;
    category: string;
    platform: string;
    eventDate: string;
    metadata: unknown;
    createdAt: string | null;
  }>;
}

export interface AdminFeatureRequestItem {
  id: string;
  userId: string;
  userName: string;
  userEmail: string;
  title: string;
  description: string;
  category: string;
  status: string;
  platform: string;
  createdAt: string | null;
}

// ── Hooks ────────────────────────────────────────────────────────

export function useAdminMe() {
  return useQuery({
    queryKey: ['admin', 'me'],
    queryFn: () => api.get<AdminMe>('/api/admin/me'),
    retry: false,
    staleTime: 1000 * 60
  });
}

export function useAdminMetrics(enabled = true) {
  return useQuery({
    queryKey: ['admin', 'metrics'],
    queryFn: () =>
      api.get<AdminMetrics>(`/api/admin/metrics?today=${encodeURIComponent(getIsoDate(0))}`),
    enabled,
    staleTime: 1000 * 30
  });
}

export function useAdminPlannerOverview(enabled = true) {
  return useQuery({
    queryKey: ['admin', 'planner-overview'],
    queryFn: () =>
      api.get<AdminPlannerOverview>(
        `/api/admin/planner/overview?today=${encodeURIComponent(getIsoDate(0))}`
      ),
    enabled,
    staleTime: 1000 * 30
  });
}

export function useAdminUsers(searchQuery = '', enabled = true) {
  return useQuery({
    queryKey: ['admin', 'users', searchQuery],
    queryFn: () => {
      const qs = searchQuery.trim() ? `?q=${encodeURIComponent(searchQuery.trim())}` : '';
      return api.get<{ users: AdminUser[]; totalCount: number }>(`/api/admin/users${qs}`);
    },
    enabled,
    staleTime: 1000 * 30
  });
}

export function useAdminFinancials(enabled = true) {
  return useQuery({
    queryKey: ['admin', 'financials'],
    queryFn: () => api.get<AdminFinancials>('/api/admin/financials'),
    enabled,
    staleTime: 1000 * 60
  });
}

export function useAdminPing() {
  return useMutation({
    mutationFn: () =>
      api.post<{
        pong: boolean;
        roundTripMs: number;
        timestamp: string;
        cloudflareEdge: boolean;
      }>('/api/admin/ping', {})
  });
}

export function useBroadcastOverdueOrbitMail() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: ({ dryRun = false }: { dryRun?: boolean } = {}) =>
      api.post<AdminOrbitMailBroadcastResult>('/api/admin/planner/orbitmail/broadcast-overdue', {
        dryRun,
        today: getIsoDate(0)
      }),
    onSuccess: (res) => {
      if (!res.dryRun) {
        queryClient.invalidateQueries({ queryKey: ['admin', 'planner-overview'] });
        queryClient.invalidateQueries({ queryKey: ['admin', 'metrics'] });
      }
    }
  });
}

export function useAdminUsageAnalytics(days = 30, userId = '', enabled = true) {
  return useQuery({
    queryKey: ['admin', 'usage-analytics', days, userId],
    queryFn: () => {
      const params = new URLSearchParams({ days: String(days) });
      if (userId.trim()) params.set('userId', userId.trim());
      return api.get<AdminUsageAnalytics>(`/api/admin/usage-analytics?${params.toString()}`);
    },
    enabled,
    staleTime: 1000 * 30
  });
}

export function useAdminFeatureRequests(enabled = true) {
  return useQuery({
    queryKey: ['admin', 'feature-requests'],
    queryFn: () =>
      api.get<{ featureRequests: AdminFeatureRequestItem[]; totalCount: number }>(
        '/api/admin/feature-requests'
      ),
    enabled,
    staleTime: 1000 * 30
  });
}
