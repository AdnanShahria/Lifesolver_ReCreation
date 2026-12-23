import { useMutation, useQueryClient } from '@tanstack/react-query';
import { api } from '../../../_core/api';
import type { Subtask, Task, TaskColumn, TaskFolder, TaskList, TaskSection } from '../../types';
import {
  PLANNER_LISTS_BUNDLE_KEY,
  patchCachedTask,
  type PlannerListsBundleResponse,
} from './plannerQueries';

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

