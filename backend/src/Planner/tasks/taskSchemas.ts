import { z } from 'zod';

// ── Validation Schemas ──────────────────────────────
export const TASK_STATUS_VALUES = ['todo', 'in_progress', 'done', 'wont_do', 'archived', 'trashed'] as const;
export const PRIORITY_VALUES = ['urgent', 'high', 'medium', 'low', 'none'] as const;

export const createTaskSchema = z.object({
  title: z.string().trim().min(1, 'Task title is required'),
  description: z.string().trim().optional().nullable(),
  notes: z.string().trim().optional().nullable(), // Alias for description
  listId: z.string().optional().nullable(),
  columnId: z.string().optional().nullable(),
  parentTaskId: z.string().optional().nullable(),
  status: z.enum(TASK_STATUS_VALUES).default('todo'),
  completed: z.boolean().optional(), // Alias for status
  priority: z.enum(PRIORITY_VALUES).default('medium'),
  kind: z.enum(['TEXT', 'CHECKLIST', 'NOTE']).default('TEXT'),
  dueDate: z.string().optional().nullable(),
  startTime: z.string().optional().nullable(),
  dueTime: z.string().optional().nullable(), // Alias for startTime
  endTime: z.string().optional().nullable(),
  isAllDay: z.union([z.number().int().min(0).max(1), z.boolean()]).default(0),
  timeZone: z.string().optional().nullable(),
  annoyingAlert: z.union([z.number().int().min(0).max(1), z.boolean()]).default(0),
  orbitmailNotify: z.boolean().optional(),
  estimatedDuration: z.number().int().min(0).optional().nullable(),
  actualDuration: z.number().int().min(0).optional().nullable(),
  recurrenceRule: z.string().optional().nullable(),
  recurrence: z.string().optional().nullable(), // Alias for recurrenceRule
  repeatFrom: z.enum(['due_date', 'completion_date']).default('due_date'),
  reminderTime: z.string().optional().nullable(),
  isPinned: z.union([z.number().int().min(0).max(1), z.boolean()]).default(0),
  isFloating: z.union([z.number().int().min(0).max(1), z.boolean()]).default(0),
  progress: z.number().int().min(0).max(100).default(0),
  labels: z.union([z.string(), z.array(z.string())]).optional().nullable(),
  tags: z.array(z.string()).optional().nullable(), // Alias for labels
  budgetId: z.string().optional().nullable(),
  expectedCost: z.number().optional().nullable(),
  financeType: z.string().optional().nullable(),
  budgetCategory: z.string().optional().nullable(), // Alias for financeType
  orderIndex: z.number().int().optional(),
  subtasks: z
    .array(
      z.union([
        z.string(),
        z.object({
          title: z.string().trim().min(1),
          isCompleted: z.union([z.boolean(), z.number()]).optional(),
          dueDate: z.string().optional().nullable(),
          reminderTime: z.string().optional().nullable(),
          snoozeReminderTime: z.string().optional().nullable(),
          timeZone: z.string().optional().nullable()
        })
      ])
    )
    .optional()
    .nullable()
});

export const updateTaskSchema = createTaskSchema.partial();

export const reorderTaskSchema = z.object({
  orderIndex: z.number().int(),
  columnId: z.string().optional().nullable(),
  listId: z.string().optional().nullable()
});

export const statusUpdateSchema = z.object({
  status: z.enum(TASK_STATUS_VALUES).optional(),
  completed: z.boolean().optional()
});

export const batchTasksSchema = z.object({
  taskIds: z.array(z.string().min(1)).min(1, 'taskIds array is required'),
  action: z.enum([
    'complete',
    'uncomplete',
    'delete',
    'trash',
    'restore',
    'permanent_delete',
    'reschedule',
    'set_priority',
    'move_list',
    'move_column'
  ]),
  data: z
    .object({
      dueDate: z.string().nullable().optional(),
      listId: z.string().nullable().optional(),
      columnId: z.string().nullable().optional(),
      priority: z.enum(PRIORITY_VALUES).optional()
    })
    .optional()
});
