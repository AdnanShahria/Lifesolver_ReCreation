export type CopilotActionType =
  | 'create_task'
  | 'log_expense'
  | 'log_income'
  | 'create_note'
  | 'create_flashcard'
  | 'start_focus';

export type CopilotActionStatus = 'pending' | 'executing' | 'executed' | 'dismissed' | 'error';

export interface CopilotTaskPayload {
  title: string;
  dueDate?: string | null;
  priority?: 'low' | 'medium' | 'high' | 'urgent';
  notes?: string | null;
}

export interface CopilotFinancePayload {
  amount: number;
  category: string;
  description?: string | null;
  date?: string | null;
  accountId?: string | null;
}

export interface CopilotNotePayload {
  title: string;
  content: string;
  noteType?: 'note' | 'checklist';
  studySubject?: string | null;
}

export interface CopilotFlashcardPayload {
  front: string;
  back: string;
  deckName?: string;
}

export interface CopilotFocusPayload {
  minutes: number;
  label?: string | null;
  mode?: 'pomodoro' | 'stopwatch';
}

export type CopilotAction =
  | { id: string; type: 'create_task'; label: string; payload: CopilotTaskPayload }
  | { id: string; type: 'log_expense'; label: string; payload: CopilotFinancePayload }
  | { id: string; type: 'log_income'; label: string; payload: CopilotFinancePayload }
  | { id: string; type: 'create_note'; label: string; payload: CopilotNotePayload }
  | { id: string; type: 'create_flashcard'; label: string; payload: CopilotFlashcardPayload }
  | { id: string; type: 'start_focus'; label: string; payload: CopilotFocusPayload };

export interface CopilotActionState {
  action: CopilotAction;
  status: CopilotActionStatus;
  resultRoute?: string;
  errorMessage?: string;
}

export interface CopilotMessage {
  id: string;
  role: 'user' | 'assistant';
  content: string;
  createdAt: number;
  generatedBy?: 'ai' | 'deterministic' | 'local' | 'offline';
  actions?: CopilotActionState[];
}

export interface CopilotThread {
  id: string;
  title: string;
  updatedAt: number;
  messages: CopilotMessage[];
}

export interface CopilotMetrics {
  openTasks: number;
  overdueTasks: number;
  todayTasks: number;
  completedTasks: number;
  netBalance: number;
  todayIncome: number;
  todayExpense: number;
  totalNotes: number;
  dueFlashcards: number;
  todayFocusMinutes: number;
}

export interface CopilotBriefing {
  metrics: CopilotMetrics;
  topTasks: Array<{
    id: string;
    title: string;
    dueDate: string | null;
    priority: string;
    status: string;
  }>;
  upcomingBills: Array<{
    id: string;
    name: string;
    amount: number;
    dueDate: string;
    status: string | null;
  }>;
  recentNotes: Array<{
    id: string;
    title: string;
    noteType: string;
    studySubject: string | null;
  }>;
  summary: string;
  generatedBy: 'ai' | 'deterministic';
  generatedAt: string;
}
