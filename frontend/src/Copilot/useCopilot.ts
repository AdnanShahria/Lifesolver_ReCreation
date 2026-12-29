import { useCallback, useEffect, useState } from 'react';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useNavigate } from 'react-router-dom';
import { api } from '../_core/api';
import { useAuth } from '../_core/AuthContext';
import { toast } from '@/components/base/toast/toast';
import { parseLocalCommand } from './localParser';
import type {
  CopilotAction,
  CopilotBriefing,
  CopilotMessage,
  CopilotThread,
} from './types';

const THREADS_STORAGE_KEY = 'lifesolver_copilot_threads_v1';

interface ChatApiResponse {
  reply: string;
  actions: CopilotAction[];
  generatedBy: 'ai' | 'deterministic';
}

interface ExecuteApiResponse {
  executed: boolean;
  id?: string;
  route?: string;
  clientAction?: boolean;
  actionType?: string;
}

function loadStoredThreads(): CopilotThread[] {
  if (typeof window === 'undefined') return [];
  try {
    const raw = window.localStorage.getItem(THREADS_STORAGE_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

function saveStoredThreads(threads: CopilotThread[]) {
  if (typeof window === 'undefined') return;
  try {
    window.localStorage.setItem(
      THREADS_STORAGE_KEY,
      JSON.stringify(threads.slice(0, 30)),
    );
  } catch {
    // Ignore storage quota issues
  }
}

function createEmptyThread(): CopilotThread {
  return {
    id: crypto.randomUUID(),
    title: 'New Conversation',
    updatedAt: Date.now(),
    messages: [],
  };
}

export function useCopilot() {
  const { isAuthenticated } = useAuth();
  const queryClient = useQueryClient();
  const navigate = useNavigate();

  const [threads, setThreads] = useState<CopilotThread[]>(() => {
    const stored = loadStoredThreads();
    return stored.length > 0 ? stored : [createEmptyThread()];
  });
  const [activeThreadId, setActiveThreadId] = useState<string>(() => {
    const stored = loadStoredThreads();
    return stored.length > 0 ? stored[0].id : '';
  });
  const [isSending, setIsSending] = useState(false);

  useEffect(() => {
    if (!activeThreadId && threads.length > 0) {
      setActiveThreadId(threads[0].id);
    }
  }, [activeThreadId, threads]);

  useEffect(() => {
    saveStoredThreads(threads);
  }, [threads]);

  const activeThread =
    threads.find((t) => t.id === activeThreadId) ?? threads[0] ?? null;

  const briefingQuery = useQuery<CopilotBriefing>({
    queryKey: ['copilot', 'briefing'],
    queryFn: () => api.get<CopilotBriefing>('/api/copilot/briefing'),
    enabled: isAuthenticated,
    staleTime: 60_000,
    retry: 1,
  });

  const createNewThread = useCallback(() => {
    const next = createEmptyThread();
    setThreads((prev) => [next, ...prev]);
    setActiveThreadId(next.id);
    return next.id;
  }, []);

  const deleteThread = useCallback(
    (id: string) => {
      setThreads((prev) => {
        const filtered = prev.filter((t) => t.id !== id);
        if (filtered.length === 0) {
          const fresh = createEmptyThread();
          setActiveThreadId(fresh.id);
          return [fresh];
        }
        if (id === activeThreadId) {
          setActiveThreadId(filtered[0].id);
        }
        return filtered;
      });
    },
    [activeThreadId],
  );

  const sendMessage = useCallback(
    async (text: string, pageContext = 'Copilot Studio') => {
      const trimmed = text.trim();
      if (!trimmed || isSending) return;

      let targetThreadId = activeThread?.id;
      if (!targetThreadId) {
        targetThreadId = createNewThread();
      }

      const userMsg: CopilotMessage = {
        id: crypto.randomUUID(),
        role: 'user',
        content: trimmed,
        createdAt: Date.now(),
      };

      const history = (activeThread?.messages ?? [])
        .slice(-8)
        .map((m) => ({ role: m.role, content: m.content }));

      setThreads((prev) =>
        prev.map((t) =>
          t.id === targetThreadId
            ? {
                ...t,
                title:
                  t.messages.length === 0
                    ? trimmed.slice(0, 42)
                    : t.title,
                updatedAt: Date.now(),
                messages: [...t.messages, userMsg],
              }
            : t,
        ),
      );

      // Zero-LLM-cost fast path: parse structured commands locally before calling API
      const localMatch = parseLocalCommand(trimmed);
      if (localMatch) {
        const localMsg: CopilotMessage = {
          id: crypto.randomUUID(),
          role: 'assistant',
          content: localMatch.reply,
          createdAt: Date.now(),
          generatedBy: 'local',
          actions: localMatch.actions.map((action) => ({
            action,
            status: 'pending' as const,
          })),
        };
        setThreads((prev) =>
          prev.map((t) =>
            t.id === targetThreadId
              ? {
                  ...t,
                  updatedAt: Date.now(),
                  messages: [...t.messages, localMsg],
                }
              : t,
          ),
        );
        return;
      }

      setIsSending(true);
      try {
        const res = await api.post<ChatApiResponse>('/api/copilot/chat', {
          message: trimmed,
          history,
          pageContext,
        });

        const assistantMsg: CopilotMessage = {
          id: crypto.randomUUID(),
          role: 'assistant',
          content: res.reply || 'Done.',
          createdAt: Date.now(),
          generatedBy: res.generatedBy,
          actions: (res.actions ?? []).map((action) => ({
            action,
            status: 'pending' as const,
          })),
        };

        setThreads((prev) =>
          prev.map((t) =>
            t.id === targetThreadId
              ? {
                  ...t,
                  updatedAt: Date.now(),
                  messages: [...t.messages, assistantMsg],
                }
              : t,
          ),
        );
      } catch {
        const offlineMsg: CopilotMessage = {
          id: crypto.randomUUID(),
          role: 'assistant',
          content:
            'Unable to reach Orbit Copilot right now. Check your connection and try again.',
          createdAt: Date.now(),
          generatedBy: 'offline',
          actions: [],
        };
        setThreads((prev) =>
          prev.map((t) =>
            t.id === targetThreadId
              ? {
                  ...t,
                  updatedAt: Date.now(),
                  messages: [...t.messages, offlineMsg],
                }
              : t,
          ),
        );
      } finally {
        setIsSending(false);
      }
    },
    [activeThread, createNewThread, isSending],
  );

  const updateActionStatus = useCallback(
    (
      messageId: string,
      actionId: string,
      patch: {
        status: 'pending' | 'executing' | 'executed' | 'dismissed' | 'error';
        resultRoute?: string;
        errorMessage?: string;
      },
    ) => {
      setThreads((prev) =>
        prev.map((t) => ({
          ...t,
          messages: t.messages.map((m) =>
            m.id !== messageId
              ? m
              : {
                  ...m,
                  actions: m.actions?.map((a) =>
                    a.action.id === actionId ? { ...a, ...patch } : a,
                  ),
                },
          ),
        })),
      );
    },
    [],
  );

  const executeAction = useCallback(
    async (messageId: string, action: CopilotAction) => {
      updateActionStatus(messageId, action.id, { status: 'executing' });
      try {
        if (action.type === 'start_focus') {
          updateActionStatus(messageId, action.id, {
            status: 'executed',
            resultRoute: '/focus',
          });
          toast.success(`Launching ${action.payload.minutes}m focus session`);
          navigate('/focus');
          return;
        }

        const res = await api.post<ExecuteApiResponse>('/api/copilot/execute', {
          action,
        });

        updateActionStatus(messageId, action.id, {
          status: 'executed',
          resultRoute: res.route,
        });

        if (action.type === 'create_task') {
          void queryClient.invalidateQueries({ queryKey: ['planner'] });
          void queryClient.invalidateQueries({ queryKey: ['tasks'] });
          toast.success('Task created in Planner');
        } else if (action.type === 'log_expense' || action.type === 'log_income') {
          void queryClient.invalidateQueries({ queryKey: ['finance'] });
          toast.success(
            action.type === 'log_expense'
              ? 'Expense logged in Finance'
              : 'Income logged in Finance',
          );
        } else if (action.type === 'create_note' || action.type === 'create_flashcard') {
          void queryClient.invalidateQueries({ queryKey: ['mind'] });
          toast.success(
            action.type === 'create_note'
              ? 'Note saved in Mind'
              : 'Flashcard created in Mind',
          );
        }
        void queryClient.invalidateQueries({ queryKey: ['copilot', 'briefing'] });
      } catch (err) {
        const msg = err instanceof Error ? err.message : 'Execution failed';
        updateActionStatus(messageId, action.id, {
          status: 'error',
          errorMessage: msg,
        });
        toast.error(msg);
      }
    },
    [navigate, queryClient, updateActionStatus],
  );

  const dismissAction = useCallback(
    (messageId: string, actionId: string) => {
      updateActionStatus(messageId, actionId, { status: 'dismissed' });
    },
    [updateActionStatus],
  );

  return {
    threads,
    activeThread,
    activeThreadId,
    setActiveThreadId,
    createNewThread,
    deleteThread,
    sendMessage,
    executeAction,
    dismissAction,
    isSending,
    briefingQuery,
  };
}
