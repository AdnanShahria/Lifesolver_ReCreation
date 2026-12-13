export type PriorityLevel = 'urgent' | 'high' | 'medium' | 'low' | 'none';

export type ViewMode = 'list' | 'kanban' | 'matrix';

export type SmartView =
  | 'inbox'
  | 'today'
  | 'tomorrow'
  | '7days'
  | 'matrix'
  | 'wont_do'
  | 'completed'
  | 'trash'
  | 'all';

export type TaskStatus = 'todo' | 'in_progress' | 'done' | 'wont_do' | 'archived' | 'trashed';

export type TaskKind = 'TEXT' | 'CHECKLIST' | 'NOTE';

export type RecurrencePattern = 'none' | 'daily' | 'weekdays' | 'weekly' | 'biweekly' | 'monthly' | 'yearly' | 'custom';

export interface Subtask {
  id: string;
  taskId: string;
  title: string;
  completed: boolean;
  dueDate?: string;
  reminderTime?: string;
  snoozeReminderTime?: string;
  timeZone?: string;
  createdAt: string;
}

export interface TaskSection {
  id: string;
  listId: string;
  name: string;
  orderIndex: number;
}

export interface Task {
  id: string;
  title: string;
  description?: string;
  notes?: string;
  completed: boolean;
  wontDo?: boolean;
  priority: PriorityLevel;
  kind?: TaskKind;
  dueDate?: string; // YYYY-MM-DD
  dueTime?: string; // HH:mm
  isAllDay?: boolean;
  timeZone?: string;
  annoyingAlert?: boolean;
  orbitmailNotify?: boolean;
  listId?: string;
  tags: string[];
  isPinned?: boolean;
  isFloating?: boolean;
  progress?: number;
  status: TaskStatus;
  columnId?: string;
  parentTaskId?: string;
  subtasks: Subtask[];
  recurrence?: RecurrencePattern;
  recurrenceRule?: string;
  repeatFrom?: 'due_date' | 'completion_date';
  reminderTime?: string;
  expectedCost?: number;
  budgetCategory?: string;
  createdAt: string;
  updatedAt?: string;
  quadrant?: 'q1' | 'q2' | 'q3' | 'q4';
}

export interface TaskList {
  id: string;
  name: string;
  color: string;
  icon?: string;
  folderId?: string;
  isInbox?: boolean;
  columns?: TaskSection[];
  activeCount?: number;
  totalCount?: number;
  taskCount?: number;
}

export interface TaskFolder {
  id: string;
  name: string;
  isCollapsed?: boolean;
}

export interface TaskColumn {
  id: string;
  title: string;
  status: TaskStatus;
}

export interface PlannerStats {
  inboxCount: number;
  todayCount: number;
  tomorrowCount: number;
  next7DaysCount: number;
  allCount: number;
  pendingCount: number;
  inProgressCount: number;
  overdueCount: number;
  completedCount: number;
  completedTodayCount: number;
  wontDoCount?: number;
  trashedCount: number;
  orbitmailCount: number;
  eisenhower: {
    q1: number;
    q2: number;
    q3: number;
    q4: number;
  };
  inboxId?: string | null;
}

export interface CreateTaskInput {
  title: string;
  priority?: PriorityLevel;
  kind?: TaskKind;
  dueDate?: string;
  dueTime?: string;
  isAllDay?: boolean;
  timeZone?: string;
  annoyingAlert?: boolean;
  orbitmailNotify?: boolean;
  listId?: string;
  columnId?: string;
  parentTaskId?: string;
  tags?: string[];
  notes?: string;
  status?: TaskStatus;
  completed?: boolean;
  expectedCost?: number;
  budgetCategory?: string;
  recurrence?: RecurrencePattern;
  recurrenceRule?: string;
  repeatFrom?: 'due_date' | 'completion_date';
  reminderTime?: string;
  isPinned?: boolean;
  subtasks?: Array<
    | {
        title: string;
        completed?: boolean;
        dueDate?: string;
        reminderTime?: string;
        snoozeReminderTime?: string;
        timeZone?: string;
      }
    | string
  >;
}

export interface BatchTaskActionInput {
  taskIds: string[];
  action:
    | 'complete'
    | 'uncomplete'
    | 'delete'
    | 'trash'
    | 'restore'
    | 'permanent_delete'
    | 'reschedule'
    | 'set_priority'
    | 'move_list'
    | 'move_column';
  data?: {
    dueDate?: string | null;
    listId?: string | null;
    columnId?: string | null;
    priority?: PriorityLevel | (string & {});
  };
}

export interface UpdateTaskInput extends Partial<CreateTaskInput> {
  completed?: boolean;
  isPinned?: boolean;
}
