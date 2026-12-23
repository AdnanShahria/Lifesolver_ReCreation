import { useMutation, useQueryClient } from '@tanstack/react-query';
import { api } from '../../../_core/api';
import type { BatchTaskActionInput, CreateTaskInput, Task, UpdateTaskInput } from '../../types';
import { getIsoDate, normalizeTask } from './plannerHelpers';
import { ORBITMAIL_STATUS_KEY, PLANNER_LISTS_BUNDLE_KEY, patchCachedTask } from './plannerQueries';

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

