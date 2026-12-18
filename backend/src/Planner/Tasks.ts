import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, desc, asc, sql, ne, inArray, like } from 'drizzle-orm';
import { getDb } from '../_core/db';
import {
  tasksTable,
  taskListsTable,
  taskColumnsTable,
  taskSubtasksTable,
  budgetsTable,
  type Task,
  type TaskSubtask
} from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { subscriptionMiddleware } from '../_core/subscription.middleware';
import type { Env, AppVariables } from '../types';

export const tasksRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

tasksRoute.use('*', authMiddleware);

const ISO_DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

// ── Date Helpers ─────────────────────────────────────
export function resolveTodayIso(raw?: string | null): string {
  if (raw && ISO_DATE_RE.test(raw.trim())) {
    return raw.trim();
  }
  return new Date().toISOString().slice(0, 10);
}

export function addDaysToIso(isoDate: string, days: number): string {
  const clean = isoDate.slice(0, 10);
  if (!ISO_DATE_RE.test(clean)) {
    const d = new Date();
    d.setUTCDate(d.getUTCDate() + days);
    return d.toISOString().slice(0, 10);
  }
  const [year, month, day] = clean.split('-').map(Number);
  const utc = new Date(Date.UTC(year, month - 1, day + days));
  return utc.toISOString().slice(0, 10);
}

export function computeNextOccurrenceDate(baseIso: string, rule: string): string | null {
  const cleanBase = baseIso.slice(0, 10);
  if (!ISO_DATE_RE.test(cleanBase)) return null;

  const normalizedRule = rule.trim().toLowerCase();
  if (!normalizedRule || normalizedRule === 'none') return null;

  const [year, month, day] = cleanBase.split('-').map(Number);

  switch (normalizedRule) {
    case 'daily':
      return addDaysToIso(cleanBase, 1);

    case 'weekdays': {
      let offset = 1;
      while (offset <= 7) {
        const candidate = addDaysToIso(cleanBase, offset);
        const [cy, cm, cd] = candidate.split('-').map(Number);
        const dow = new Date(Date.UTC(cy, cm - 1, cd)).getUTCDay();
        if (dow !== 0 && dow !== 6) {
          return candidate;
        }
        offset++;
      }
      return addDaysToIso(cleanBase, 1);
    }

    case 'weekly':
      return addDaysToIso(cleanBase, 7);

    case 'biweekly':
      return addDaysToIso(cleanBase, 14);

    case 'monthly': {
      // month is 1-based; month index for next month is `month`
      const lastDayOfTargetMonth = new Date(Date.UTC(year, month + 1, 0)).getUTCDate();
      const clampedDay = Math.min(day, lastDayOfTargetMonth);
      return new Date(Date.UTC(year, month, clampedDay)).toISOString().slice(0, 10);
    }

    case 'yearly': {
      const lastDayOfTargetMonth = new Date(Date.UTC(year + 1, month, 0)).getUTCDate();
      const clampedDay = Math.min(day, lastDayOfTargetMonth);
      return new Date(Date.UTC(year + 1, month - 1, clampedDay)).toISOString().slice(0, 10);
    }

    default:
      return null;
  }
}

// ── Validation Schemas ──────────────────────────────
const TASK_STATUS_VALUES = ['todo', 'in_progress', 'done', 'wont_do', 'archived', 'trashed'] as const;
const PRIORITY_VALUES = ['urgent', 'high', 'medium', 'low', 'none'] as const;

const createTaskSchema = z.object({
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

const updateTaskSchema = createTaskSchema.partial();

const reorderTaskSchema = z.object({
  orderIndex: z.number().int(),
  columnId: z.string().optional().nullable(),
  listId: z.string().optional().nullable()
});

const statusUpdateSchema = z.object({
  status: z.enum(TASK_STATUS_VALUES).optional(),
  completed: z.boolean().optional()
});

const batchTasksSchema = z.object({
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

// Format task for consistent API response
function formatTaskResponse(task: Task, subtasks: TaskSubtask[] = []) {
  const completedCount = subtasks.filter((s) => s.isCompleted === 1).length;
  let parsedTags: string[] = [];
  if (task.labels) {
    try {
      parsedTags = JSON.parse(task.labels);
    } catch {
      parsedTags = task.labels
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean);
    }
  }

  const enrichedSubtasks = subtasks.map((st) => ({
    ...st,
    completed: st.isCompleted === 1
  }));

  return {
    ...task,
    completed: task.status === 'done',
    wontDo: task.status === 'wont_do',
    isAllDay: task.isAllDay === 1,
    annoyingAlert: task.annoyingAlert === 1,
    orbitmailNotify: task.contextType === 'orbitmail',
    timeZone: task.timeZone || '',
    kind: task.kind || 'TEXT',
    notes: task.description || '',
    dueTime: task.startTime || '',
    tags: parsedTags,
    subtasks: enrichedSubtasks,
    subtaskCount: {
      total: subtasks.length,
      completed: completedCount
    }
  };
}

async function spawnNextRecurrence(
  db: ReturnType<typeof getDb>,
  completedTask: Task,
  todayIso: string
): Promise<ReturnType<typeof formatTaskResponse> | null> {
  if (!completedTask.recurrenceRule || completedTask.recurrenceRule === 'none') {
    return null;
  }

  const baseDate =
    completedTask.repeatFrom === 'completion_date'
      ? todayIso
      : completedTask.dueDate?.slice(0, 10) || todayIso;

  const nextDueDate = computeNextOccurrenceDate(baseDate, completedTask.recurrenceRule);
  if (!nextDueDate) {
    return null;
  }

  const nextTaskId = crypto.randomUUID();
  const spawned = await db
    .insert(tasksTable)
    .values({
      id: nextTaskId,
      userId: completedTask.userId,
      listId: completedTask.listId,
      columnId: completedTask.columnId,
      parentTaskId: completedTask.parentTaskId,
      title: completedTask.title,
      description: completedTask.description,
      status: 'todo',
      priority: completedTask.priority,
      kind: completedTask.kind,
      dueDate: nextDueDate,
      startTime: completedTask.startTime,
      endTime: completedTask.endTime,
      isAllDay: completedTask.isAllDay,
      timeZone: completedTask.timeZone,
      annoyingAlert: completedTask.annoyingAlert,
      estimatedDuration: completedTask.estimatedDuration,
      actualDuration: null,
      recurrenceRule: completedTask.recurrenceRule,
      repeatFrom: completedTask.repeatFrom || 'due_date',
      reminderTime: completedTask.reminderTime,
      isPinned: completedTask.isPinned,
      isFloating: completedTask.isFloating,
      progress: 0,
      labels: completedTask.labels,
      budgetId: completedTask.budgetId,
      expectedCost: completedTask.expectedCost,
      financeType: completedTask.financeType,
      orderIndex: completedTask.orderIndex,
      completedAt: null,
      contextType: completedTask.contextType || 'general',
      contextId: completedTask.contextId
    })
    .returning()
    .get();

  return spawned ? formatTaskResponse(spawned, []) : null;
}

async function verifyTaskReferencesOwnership(
  db: ReturnType<typeof getDb>,
  userId: string,
  refs: {
    listId?: string | null;
    columnId?: string | null;
    parentTaskId?: string | null;
    budgetId?: string | null;
  }
): Promise<string | null> {
  const [ownedList, ownedColumn, ownedParent, ownedBudget] = await Promise.all([
    refs.listId
      ? db
          .select({ id: taskListsTable.id })
          .from(taskListsTable)
          .where(and(eq(taskListsTable.id, refs.listId), eq(taskListsTable.userId, userId)))
          .get()
      : Promise.resolve(undefined),
    refs.columnId
      ? db
          .select({ id: taskColumnsTable.id, listId: taskColumnsTable.listId })
          .from(taskColumnsTable)
          .innerJoin(taskListsTable, eq(taskColumnsTable.listId, taskListsTable.id))
          .where(and(eq(taskColumnsTable.id, refs.columnId), eq(taskListsTable.userId, userId)))
          .get()
      : Promise.resolve(undefined),
    refs.parentTaskId
      ? db
          .select({ id: tasksTable.id })
          .from(tasksTable)
          .where(and(eq(tasksTable.id, refs.parentTaskId), eq(tasksTable.userId, userId)))
          .get()
      : Promise.resolve(undefined),
    refs.budgetId
      ? db
          .select({ id: budgetsTable.id })
          .from(budgetsTable)
          .where(and(eq(budgetsTable.id, refs.budgetId), eq(budgetsTable.userId, userId)))
          .get()
      : Promise.resolve(undefined)
  ]);

  if (refs.listId && !ownedList) return 'Target list not found';
  if (refs.columnId) {
    if (!ownedColumn) return 'Target section not found';
    if (refs.listId && ownedColumn.listId !== refs.listId) {
      return 'Target section does not belong to the specified list';
    }
  }
  if (refs.parentTaskId && !ownedParent) return 'Parent task not found';
  if (refs.budgetId && !ownedBudget) return 'Budget not found';

  return null;
}

// ── GET / (List User Tasks with Filters) ────────────
tasksRoute.get('/', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);

    const listIdParam = c.req.query('listId');
    const statusParam = c.req.query('status'); // 'todo' | 'in_progress' | 'done' | 'wont_do' | 'trashed' | 'all'
    const priorityParam = c.req.query('priority'); // 'urgent' | 'high' | 'medium' | 'low' | 'none'
    const dueDateParam = c.req.query('dueDate'); // 'today' | 'tomorrow' | '7days' | 'overdue' | 'none' | YYYY-MM-DD
    const columnIdParam = c.req.query('columnId');
    const searchParam = c.req.query('search');
    const isPinnedParam = c.req.query('isPinned');
    const orbitmailParam = c.req.query('orbitmail');
    const parentTaskIdParam = c.req.query('parentTaskId');
    const todayStr = resolveTodayIso(c.req.query('today'));
    const limit = Math.min(Math.max(parseInt(c.req.query('limit') || '100', 10) || 100, 1), 200);

    const filters = [eq(tasksTable.userId, userId)];

    if (listIdParam) {
      if (listIdParam === 'inbox') {
        const inboxList = await db
          .select({ id: taskListsTable.id })
          .from(taskListsTable)
          .where(and(eq(taskListsTable.userId, userId), eq(taskListsTable.isInbox, 1)))
          .get();

        if (inboxList?.id) {
          filters.push(
            sql`(${tasksTable.listId} IS NULL OR ${tasksTable.listId} = 'inbox' OR ${tasksTable.listId} = ${inboxList.id})`
          );
        } else {
          filters.push(sql`(${tasksTable.listId} IS NULL OR ${tasksTable.listId} = 'inbox')`);
        }
      } else if (listIdParam === 'null') {
        filters.push(sql`(${tasksTable.listId} IS NULL OR ${tasksTable.listId} = 'inbox')`);
      } else {
        filters.push(eq(tasksTable.listId, listIdParam));
      }
    }

    if (statusParam && statusParam !== 'all') {
      filters.push(eq(tasksTable.status, statusParam));
    }
    if (statusParam !== 'trashed') {
      filters.push(ne(tasksTable.status, 'trashed'));
    }

    if (priorityParam) {
      filters.push(eq(tasksTable.priority, priorityParam));
    }

    if (columnIdParam) {
      filters.push(eq(tasksTable.columnId, columnIdParam));
    }

    if (orbitmailParam === 'true') {
      filters.push(eq(tasksTable.contextType, 'orbitmail'));
    }

    if (parentTaskIdParam !== undefined) {
      if (parentTaskIdParam === 'null' || parentTaskIdParam === '') {
        filters.push(sql`${tasksTable.parentTaskId} IS NULL`);
      } else {
        filters.push(eq(tasksTable.parentTaskId, parentTaskIdParam));
      }
    }

    if (isPinnedParam !== undefined) {
      const pinVal = isPinnedParam === 'true' || isPinnedParam === '1' ? 1 : 0;
      filters.push(eq(tasksTable.isPinned, pinVal));
    }

    if (searchParam) {
      filters.push(like(tasksTable.title, `%${searchParam}%`));
    }

    // Due date filter logic
    if (dueDateParam) {
      if (dueDateParam === 'today') {
        filters.push(
          and(
            sql`${tasksTable.dueDate} IS NOT NULL`,
            sql`substr(${tasksTable.dueDate}, 1, 10) <= ${todayStr}`,
            ne(tasksTable.status, 'done'),
            ne(tasksTable.status, 'wont_do'),
            ne(tasksTable.status, 'archived')
          )!
        );
      } else if (dueDateParam === 'tomorrow') {
        const tomorrowStr = addDaysToIso(todayStr, 1);
        filters.push(
          and(
            sql`${tasksTable.dueDate} IS NOT NULL`,
            sql`substr(${tasksTable.dueDate}, 1, 10) = ${tomorrowStr}`,
            ne(tasksTable.status, 'done'),
            ne(tasksTable.status, 'wont_do'),
            ne(tasksTable.status, 'archived')
          )!
        );
      } else if (dueDateParam === '7days' || dueDateParam === 'next7days') {
        const next7DaysStr = addDaysToIso(todayStr, 7);
        filters.push(
          and(
            sql`${tasksTable.dueDate} IS NOT NULL`,
            sql`substr(${tasksTable.dueDate}, 1, 10) >= ${todayStr}`,
            sql`substr(${tasksTable.dueDate}, 1, 10) <= ${next7DaysStr}`,
            ne(tasksTable.status, 'done'),
            ne(tasksTable.status, 'wont_do'),
            ne(tasksTable.status, 'archived')
          )!
        );
      } else if (dueDateParam === 'overdue') {
        filters.push(
          and(
            sql`${tasksTable.dueDate} IS NOT NULL`,
            sql`substr(${tasksTable.dueDate}, 1, 10) < ${todayStr}`,
            ne(tasksTable.status, 'done'),
            ne(tasksTable.status, 'wont_do'),
            ne(tasksTable.status, 'archived')
          )!
        );
      } else if (dueDateParam === 'none' || dueDateParam === 'unscheduled') {
        filters.push(sql`${tasksTable.dueDate} IS NULL`);
      } else {
        // Specific date string
        filters.push(sql`substr(${tasksTable.dueDate}, 1, 10) = ${dueDateParam}`);
      }
    }

    const tasks = await db
      .select()
      .from(tasksTable)
      .where(and(...filters))
      .orderBy(desc(tasksTable.isPinned), asc(tasksTable.orderIndex), desc(tasksTable.createdAt))
      .limit(limit);

    // Fetch and attach subtasks in one batch query
    let enrichedTasks: ReturnType<typeof formatTaskResponse>[] = [];
    if (tasks.length > 0) {
      const taskIds = tasks.map((t) => t.id);
      const subtasks = await db
        .select()
        .from(taskSubtasksTable)
        .where(inArray(taskSubtasksTable.taskId, taskIds))
        .orderBy(asc(taskSubtasksTable.orderIndex), asc(taskSubtasksTable.createdAt));

      const subtasksMap = new Map<string, TaskSubtask[]>();
      for (const st of subtasks) {
        if (!subtasksMap.has(st.taskId)) {
          subtasksMap.set(st.taskId, []);
        }
        subtasksMap.get(st.taskId)!.push(st);
      }

      enrichedTasks = tasks.map((t) => formatTaskResponse(t, subtasksMap.get(t.id) || []));
    }

    return jsonOk(c, {
      tasks: enrichedTasks,
      total: enrichedTasks.length
    });
  } catch (error: any) {
    console.error('Fetch tasks error:', error);
    return jsonError(c, 'Failed to fetch tasks', 'FETCH_TASKS_ERROR', 500);
  }
});

// ── POST / (Create Task) ────────────────────────────
tasksRoute.post('/', subscriptionMiddleware, async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createTaskSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(
        c,
        parsed.error.issues[0]?.message || 'Invalid task input',
        'VALIDATION_ERROR',
        400
      );
    }

    const db = getDb(c.env);
    const userPlan = c.get('userPlan');
    const needsLimitCheck = Boolean(userPlan && userPlan.limits.tasks !== -1);
    let listId = parsed.data.listId === 'inbox' ? null : parsed.data.listId;

    // 1. Run plan limit check + inbox lookup (or maxOrder lookup) in parallel
    const [activeCountResult, inboxList, initialMaxOrder] = await Promise.all([
      needsLimitCheck
        ? db
            .select({ count: sql<number>`count(*)` })
            .from(tasksTable)
            .where(
              and(
                eq(tasksTable.userId, userId),
                ne(tasksTable.status, 'done'),
                ne(tasksTable.status, 'trashed')
              )
            )
            .get()
        : Promise.resolve(undefined),
      !listId
        ? db
            .select()
            .from(taskListsTable)
            .where(and(eq(taskListsTable.userId, userId), eq(taskListsTable.isInbox, 1)))
            .get()
        : Promise.resolve(undefined),
      listId && parsed.data.orderIndex === undefined
        ? db
            .select({ maxOrder: sql<number>`max(${tasksTable.orderIndex})` })
            .from(tasksTable)
            .where(and(eq(tasksTable.userId, userId), eq(tasksTable.listId, listId)))
            .get()
        : Promise.resolve(undefined)
    ]);

    if (needsLimitCheck && userPlan) {
      const activeCount = Number(activeCountResult?.count || 0);
      if (activeCount >= userPlan.limits.tasks) {
        return jsonError(
          c,
          `Task limit of ${userPlan.limits.tasks} reached for your ${userPlan.plan} plan. Please upgrade to create more tasks.`,
          'UPGRADE_REQUIRED',
          402
        );
      }
    }

    // 2. Resolve default list (Inbox) if not provided, or verify ownership of referenced records
    if (!listId) {
      if (!inboxList) {
        const inboxId = crypto.randomUUID();
        await db.insert(taskListsTable).values({
          id: inboxId,
          userId,
          name: 'Inbox',
          color: '#8b5cf6',
          icon: 'inbox',
          isInbox: 1,
          viewMode: 'list',
          orderIndex: 0
        });
        listId = inboxId;
      } else {
        listId = inboxList.id;
      }
    }

    const refError = await verifyTaskReferencesOwnership(db, userId, {
      listId,
      columnId: parsed.data.columnId,
      parentTaskId: parsed.data.parentTaskId,
      budgetId: parsed.data.budgetId
    });
    if (refError) {
      return jsonError(c, refError, 'NOT_FOUND', 404);
    }

    // 3. Compute orderIndex if not explicitly provided
    let orderIndex = parsed.data.orderIndex;
    if (orderIndex === undefined) {
      if (initialMaxOrder !== undefined) {
        orderIndex = (initialMaxOrder?.maxOrder ?? -1) + 1;
      } else {
        const maxOrderResult = await db
          .select({ maxOrder: sql<number>`max(${tasksTable.orderIndex})` })
          .from(tasksTable)
          .where(and(eq(tasksTable.userId, userId), listId ? eq(tasksTable.listId, listId) : sql`1=1`))
          .get();
        orderIndex = (maxOrderResult?.maxOrder ?? -1) + 1;
      }
    }

    // 4. Resolve field aliases
    const description = parsed.data.description ?? parsed.data.notes ?? null;
    const startTime = parsed.data.startTime ?? parsed.data.dueTime ?? null;
    const recurrenceRule = parsed.data.recurrenceRule ?? parsed.data.recurrence ?? null;
    const financeType = parsed.data.financeType ?? parsed.data.budgetCategory ?? null;

    let initialStatus = parsed.data.status;
    if (parsed.data.completed !== undefined) {
      initialStatus = parsed.data.completed ? 'done' : 'todo';
    }

    const rawLabels = parsed.data.labels ?? parsed.data.tags;
    const labelsStr = Array.isArray(rawLabels) ? JSON.stringify(rawLabels) : rawLabels || null;

    const isPinnedVal =
      typeof parsed.data.isPinned === 'boolean'
        ? parsed.data.isPinned
          ? 1
          : 0
        : (parsed.data.isPinned ?? 0);

    const isFloatingVal =
      typeof parsed.data.isFloating === 'boolean'
        ? parsed.data.isFloating
          ? 1
          : 0
        : (parsed.data.isFloating ?? 0);

    const isAllDayVal =
      typeof parsed.data.isAllDay === 'boolean'
        ? parsed.data.isAllDay
          ? 1
          : 0
        : (parsed.data.isAllDay ?? 0);

    const annoyingAlertVal =
      typeof parsed.data.annoyingAlert === 'boolean'
        ? parsed.data.annoyingAlert
          ? 1
          : 0
        : (parsed.data.annoyingAlert ?? 0);

    const taskId = crypto.randomUUID();
    const isDone = initialStatus === 'done';
    const nowIso = new Date().toISOString();

    const newTask = {
      id: taskId,
      userId,
      listId: listId || null,
      columnId: parsed.data.columnId || null,
      parentTaskId: parsed.data.parentTaskId || null,
      title: parsed.data.title,
      description,
      status: initialStatus,
      priority: parsed.data.priority,
      kind: parsed.data.kind || 'TEXT',
      dueDate: parsed.data.dueDate || null,
      startTime,
      endTime: parsed.data.endTime || null,
      isAllDay: isAllDayVal,
      timeZone: parsed.data.timeZone || null,
      annoyingAlert: annoyingAlertVal,
      estimatedDuration: parsed.data.estimatedDuration ?? null,
      actualDuration: parsed.data.actualDuration ?? null,
      recurrenceRule,
      repeatFrom: parsed.data.repeatFrom || 'due_date',
      reminderTime: parsed.data.reminderTime || null,
      isPinned: isPinnedVal,
      isFloating: isFloatingVal,
      progress: parsed.data.progress ?? (isDone ? 100 : 0),
      labels: labelsStr,
      budgetId: parsed.data.budgetId || null,
      expectedCost: parsed.data.expectedCost ?? null,
      financeType,
      orderIndex,
      completedAt: isDone ? nowIso : null,
      contextType: parsed.data.orbitmailNotify === true ? 'orbitmail' : 'general'
    };

    // Prepare subtasks batch if supplied
    const rawSubtasks = parsed.data.subtasks;
    const subtaskRecords: Array<typeof taskSubtasksTable.$inferInsert> = [];
    if (Array.isArray(rawSubtasks) && rawSubtasks.length > 0) {
      for (let i = 0; i < rawSubtasks.length; i++) {
        const item = rawSubtasks[i];
        const subtaskTitle = typeof item === 'string' ? item.trim() : item.title?.trim();
        if (!subtaskTitle) continue;
        const subtaskId = crypto.randomUUID();
        const isComp =
          typeof item === 'object' && (item.isCompleted === true || item.isCompleted === 1) ? 1 : 0;
        subtaskRecords.push({
          id: subtaskId,
          taskId,
          title: subtaskTitle,
          isCompleted: isComp,
          orderIndex: i,
          dueDate: typeof item === 'object' ? item.dueDate || null : null,
          reminderTime: typeof item === 'object' ? item.reminderTime || null : null,
          snoozeReminderTime: typeof item === 'object' ? item.snoozeReminderTime || null : null,
          timeZone: typeof item === 'object' ? item.timeZone || null : null
        });
      }
    }

    const created = await db.insert(tasksTable).values(newTask).returning().get();
    let createdSubtasks: TaskSubtask[] = [];
    if (subtaskRecords.length > 0) {
      createdSubtasks = await db.insert(taskSubtasksTable).values(subtaskRecords).returning();
    }

    return jsonOk(
      c,
      {
        task: formatTaskResponse(created!, createdSubtasks)
      },
      201
    );
  } catch (error: any) {
    console.error('Create task error:', error);
    return jsonError(c, 'Failed to create task', 'CREATE_TASK_ERROR', 500);
  }
});

// ── POST /batch (Bulk Operations) ───────────────────
tasksRoute.post('/batch', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = batchTasksSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(
        c,
        parsed.error.issues[0]?.message || 'Invalid batch operation payload',
        'VALIDATION_ERROR',
        400
      );
    }

    const { taskIds, action, data } = parsed.data;
    const db = getDb(c.env);
    const nowIso = new Date().toISOString();

    if (action === 'permanent_delete') {
      const ownedRows = await db
        .select({ id: tasksTable.id })
        .from(tasksTable)
        .where(and(eq(tasksTable.userId, userId), inArray(tasksTable.id, taskIds)));
      const ownedIds = ownedRows.map((r) => r.id);
      if (ownedIds.length > 0) {
        await db.batch([
          db.delete(taskSubtasksTable).where(inArray(taskSubtasksTable.taskId, ownedIds)),
          db.delete(tasksTable).where(and(eq(tasksTable.userId, userId), inArray(tasksTable.id, ownedIds)))
        ]);
      }
      return jsonOk(c, { success: true, count: ownedIds.length, action });
    }

    if (action === 'delete' || action === 'trash') {
      await db
        .update(tasksTable)
        .set({ status: 'trashed' })
        .where(and(eq(tasksTable.userId, userId), inArray(tasksTable.id, taskIds)));
      return jsonOk(c, { success: true, count: taskIds.length, action });
    }

    if (action === 'restore') {
      await db
        .update(tasksTable)
        .set({ status: 'todo', completedAt: null })
        .where(and(eq(tasksTable.userId, userId), inArray(tasksTable.id, taskIds)));
      return jsonOk(c, { success: true, count: taskIds.length, action });
    }

    const updates: Partial<typeof tasksTable.$inferInsert> = {};
    if (action === 'complete') {
      updates.status = 'done';
      updates.completedAt = nowIso;
      updates.progress = 100;
    } else if (action === 'uncomplete') {
      updates.status = 'todo';
      updates.completedAt = null;
      updates.progress = 0;
    } else if (action === 'reschedule' && data?.dueDate !== undefined) {
      updates.dueDate = data.dueDate || null;
    } else if (action === 'set_priority' && data?.priority) {
      updates.priority = data.priority;
    } else if (action === 'move_list' && data?.listId !== undefined) {
      if (data.listId) {
        const ownedList = await db
          .select({ id: taskListsTable.id })
          .from(taskListsTable)
          .where(and(eq(taskListsTable.id, data.listId), eq(taskListsTable.userId, userId)))
          .get();
        if (!ownedList) {
          return jsonError(c, 'Target list not found', 'NOT_FOUND', 404);
        }
      }
      updates.listId = data.listId || null;
      updates.columnId = null;
    } else if (action === 'move_column' && data?.columnId !== undefined) {
      if (data.columnId) {
        const ownedColumn = await db
          .select({ id: taskColumnsTable.id })
          .from(taskColumnsTable)
          .innerJoin(taskListsTable, eq(taskColumnsTable.listId, taskListsTable.id))
          .where(and(eq(taskColumnsTable.id, data.columnId), eq(taskListsTable.userId, userId)))
          .get();
        if (!ownedColumn) {
          return jsonError(c, 'Target column not found', 'NOT_FOUND', 404);
        }
      }
      updates.columnId = data.columnId || null;
    }

    if (Object.keys(updates).length > 0) {
      await db
        .update(tasksTable)
        .set(updates)
        .where(and(eq(tasksTable.userId, userId), inArray(tasksTable.id, taskIds)));
    }

    return jsonOk(c, { success: true, count: taskIds.length, action });
  } catch (error: any) {
    console.error('Batch task error:', error);
    return jsonError(c, 'Failed to execute batch operation', 'BATCH_ERROR', 500);
  }
});

// ── POST /trash/empty (Empty Trash Permanently) ─────
tasksRoute.post('/trash/empty', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);

    const trashedRows = await db
      .select({ id: tasksTable.id })
      .from(tasksTable)
      .where(and(eq(tasksTable.userId, userId), eq(tasksTable.status, 'trashed')));

    const trashedIds = trashedRows.map((r) => r.id);
    if (trashedIds.length === 0) {
      return jsonOk(c, { emptied: true, count: 0 });
    }

    await db.batch([
      db.delete(taskSubtasksTable).where(inArray(taskSubtasksTable.taskId, trashedIds)),
      db.delete(tasksTable).where(and(eq(tasksTable.userId, userId), eq(tasksTable.status, 'trashed')))
    ]);

    return jsonOk(c, { emptied: true, count: trashedIds.length });
  } catch (error: any) {
    console.error('Empty trash error:', error);
    return jsonError(c, 'Failed to empty trash', 'EMPTY_TRASH_ERROR', 500);
  }
});

// ── GET /:id (Get Single Task by ID) ────────────────
tasksRoute.get('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const [task, subtasks] = await Promise.all([
      db
        .select()
        .from(tasksTable)
        .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
        .get(),
      db
        .select()
        .from(taskSubtasksTable)
        .where(eq(taskSubtasksTable.taskId, id))
        .orderBy(asc(taskSubtasksTable.orderIndex), asc(taskSubtasksTable.createdAt))
    ]);

    if (!task) {
      return jsonError(c, 'Task not found', 'NOT_FOUND', 404);
    }

    return jsonOk(c, {
      task: formatTaskResponse(task, subtasks)
    });
  } catch (error: any) {
    console.error('Get task error:', error);
    return jsonError(c, 'Failed to retrieve task', 'TASK_ERROR', 500);
  }
});

// ── PUT /:id (Update Task) ──────────────────────────
tasksRoute.put('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateTaskSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(
        c,
        parsed.error.issues[0]?.message || 'Invalid update payload',
        'VALIDATION_ERROR',
        400
      );
    }

    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(tasksTable)
      .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Task not found', 'NOT_FOUND', 404);
    }

    const updates: Partial<typeof tasksTable.$inferInsert> = {};

    let targetListId: string | null | undefined = parsed.data.listId;
    if (targetListId === 'inbox') {
      const inbox = await db
        .select({ id: taskListsTable.id })
        .from(taskListsTable)
        .where(and(eq(taskListsTable.userId, userId), eq(taskListsTable.isInbox, 1)))
        .get();
      targetListId = inbox ? inbox.id : null;
    }

    const refError = await verifyTaskReferencesOwnership(db, userId, {
      listId: targetListId,
      columnId: parsed.data.columnId,
      parentTaskId: parsed.data.parentTaskId === id ? undefined : parsed.data.parentTaskId,
      budgetId: parsed.data.budgetId
    });
    if (refError) {
      return jsonError(c, refError, 'NOT_FOUND', 404);
    }
    if (parsed.data.parentTaskId === id) {
      return jsonError(c, 'A task cannot be its own parent', 'VALIDATION_ERROR', 400);
    }

    if (parsed.data.title !== undefined) updates.title = parsed.data.title;
    if (parsed.data.description !== undefined || parsed.data.notes !== undefined) {
      updates.description = parsed.data.description ?? parsed.data.notes;
    }
    if (parsed.data.listId !== undefined) updates.listId = targetListId ?? null;
    if (parsed.data.columnId !== undefined) updates.columnId = parsed.data.columnId;
    if (parsed.data.parentTaskId !== undefined) updates.parentTaskId = parsed.data.parentTaskId;
    if (parsed.data.priority !== undefined) updates.priority = parsed.data.priority;
    if (parsed.data.dueDate !== undefined) updates.dueDate = parsed.data.dueDate;
    if (parsed.data.startTime !== undefined || parsed.data.dueTime !== undefined) {
      updates.startTime = parsed.data.startTime ?? parsed.data.dueTime;
    }
    if (parsed.data.endTime !== undefined) updates.endTime = parsed.data.endTime;
    if (parsed.data.estimatedDuration !== undefined) updates.estimatedDuration = parsed.data.estimatedDuration;
    if (parsed.data.actualDuration !== undefined) updates.actualDuration = parsed.data.actualDuration;
    if (parsed.data.recurrenceRule !== undefined || parsed.data.recurrence !== undefined) {
      updates.recurrenceRule = parsed.data.recurrenceRule ?? parsed.data.recurrence;
    }
    if (parsed.data.repeatFrom !== undefined) updates.repeatFrom = parsed.data.repeatFrom;
    if (parsed.data.reminderTime !== undefined) updates.reminderTime = parsed.data.reminderTime;
    if (parsed.data.kind !== undefined) updates.kind = parsed.data.kind;
    if (parsed.data.timeZone !== undefined) updates.timeZone = parsed.data.timeZone;
    if (parsed.data.isAllDay !== undefined) {
      updates.isAllDay =
        typeof parsed.data.isAllDay === 'boolean'
          ? parsed.data.isAllDay
            ? 1
            : 0
          : parsed.data.isAllDay;
    }
    if (parsed.data.annoyingAlert !== undefined) {
      updates.annoyingAlert =
        typeof parsed.data.annoyingAlert === 'boolean'
          ? parsed.data.annoyingAlert
            ? 1
            : 0
          : parsed.data.annoyingAlert;
    }
    if (parsed.data.orbitmailNotify !== undefined) {
      updates.contextType = parsed.data.orbitmailNotify ? 'orbitmail' : 'general';
    }
    if (parsed.data.isPinned !== undefined) {
      updates.isPinned =
        typeof parsed.data.isPinned === 'boolean'
          ? parsed.data.isPinned
            ? 1
            : 0
          : parsed.data.isPinned;
    }
    if (parsed.data.isFloating !== undefined) {
      updates.isFloating =
        typeof parsed.data.isFloating === 'boolean'
          ? parsed.data.isFloating
            ? 1
            : 0
          : parsed.data.isFloating;
    }
    if (parsed.data.progress !== undefined) updates.progress = parsed.data.progress;
    if (parsed.data.budgetId !== undefined) updates.budgetId = parsed.data.budgetId;
    if (parsed.data.expectedCost !== undefined) updates.expectedCost = parsed.data.expectedCost;
    if (parsed.data.financeType !== undefined || parsed.data.budgetCategory !== undefined) {
      updates.financeType = parsed.data.financeType ?? parsed.data.budgetCategory;
    }
    if (parsed.data.orderIndex !== undefined) updates.orderIndex = parsed.data.orderIndex;

    const rawLabels = parsed.data.labels ?? parsed.data.tags;
    if (rawLabels !== undefined) {
      updates.labels = Array.isArray(rawLabels) ? JSON.stringify(rawLabels) : rawLabels;
    }

    // Status & completedAt handling
    let targetStatus = parsed.data.status;
    if (parsed.data.completed !== undefined) {
      targetStatus = parsed.data.completed ? 'done' : 'todo';
    }

    if (targetStatus !== undefined) {
      updates.status = targetStatus;
      if (targetStatus === 'done' && existing.status !== 'done') {
        updates.completedAt = new Date().toISOString();
        if (parsed.data.progress === undefined) {
          updates.progress = 100;
        }
      } else if (targetStatus !== 'done' && existing.status === 'done') {
        updates.completedAt = null;
        if (parsed.data.progress === undefined) {
          updates.progress = 0;
        }
      }
    }

    const [updatedTask, subtasks] = await Promise.all([
      db
        .update(tasksTable)
        .set(updates)
        .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
        .returning()
        .get(),
      db
        .select()
        .from(taskSubtasksTable)
        .where(eq(taskSubtasksTable.taskId, id))
        .orderBy(asc(taskSubtasksTable.orderIndex), asc(taskSubtasksTable.createdAt))
    ]);

    let spawnedTask: ReturnType<typeof formatTaskResponse> | null = null;
    if (existing.status !== 'done' && updatedTask?.status === 'done') {
      const todayIso = resolveTodayIso(c.req.query('today'));
      spawnedTask = await spawnNextRecurrence(db, updatedTask, todayIso);
    }

    return jsonOk(c, {
      task: formatTaskResponse(updatedTask!, subtasks),
      ...(spawnedTask ? { spawnedTask } : {})
    });
  } catch (error: any) {
    console.error('Update task error:', error);
    return jsonError(c, 'Failed to update task', 'UPDATE_TASK_ERROR', 500);
  }
});

// ── DELETE /:id (Soft Delete to Trash or Permanent) ───
tasksRoute.delete('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const permanent = c.req.query('permanent') === 'true';
    const db = getDb(c.env);

    const existing = await db
      .select({ id: tasksTable.id })
      .from(tasksTable)
      .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Task not found', 'NOT_FOUND', 404);
    }

    if (permanent) {
      await db.batch([
        db.delete(taskSubtasksTable).where(eq(taskSubtasksTable.taskId, id)),
        db.delete(tasksTable).where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
      ]);
      return jsonOk(c, { deleted: true, permanent: true, id });
    }

    await db
      .update(tasksTable)
      .set({ status: 'trashed' })
      .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)));

    return jsonOk(c, { deleted: true, trashed: true, id });
  } catch (error: any) {
    console.error('Delete task error:', error);
    return jsonError(c, 'Failed to delete task', 'DELETE_TASK_ERROR', 500);
  }
});

// ── POST /:id/restore (Restore Task from Trash) ─────
tasksRoute.post('/:id/restore', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(tasksTable)
      .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Task not found', 'NOT_FOUND', 404);
    }

    const [updated, subtasks] = await Promise.all([
      db
        .update(tasksTable)
        .set({
          status: 'todo',
          completedAt: null,
          progress: existing.progress === 100 ? 0 : existing.progress
        })
        .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
        .returning()
        .get(),
      db
        .select()
        .from(taskSubtasksTable)
        .where(eq(taskSubtasksTable.taskId, id))
        .orderBy(asc(taskSubtasksTable.orderIndex), asc(taskSubtasksTable.createdAt))
    ]);

    return jsonOk(c, {
      task: formatTaskResponse(updated!, subtasks)
    });
  } catch (error: any) {
    console.error('Restore task error:', error);
    return jsonError(c, 'Failed to restore task', 'RESTORE_TASK_ERROR', 500);
  }
});

// ── PATCH /:id/status (Toggle / Update Status) ───────
tasksRoute.patch('/:id/status', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(tasksTable)
      .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Task not found', 'NOT_FOUND', 404);
    }

    let nextStatus: (typeof TASK_STATUS_VALUES)[number];

    // Check if body provides status or completed
    let body: any = null;
    try {
      body = await c.req.json();
    } catch {
      // Empty or non-JSON body: toggle status
    }

    if (body && (body.status || body.completed !== undefined)) {
      const parsed = statusUpdateSchema.safeParse(body);
      if (!parsed.success) {
        return jsonError(c, 'Invalid status update', 'VALIDATION_ERROR', 400);
      }
      if (parsed.data.status) {
        nextStatus = parsed.data.status;
      } else if (parsed.data.completed !== undefined) {
        nextStatus = parsed.data.completed ? 'done' : 'todo';
      } else {
        nextStatus = existing.status === 'done' || existing.status === 'wont_do' ? 'todo' : 'done';
      }
    } else {
      // Toggle logic: done or wont_do -> todo, otherwise -> done
      nextStatus = existing.status === 'done' || existing.status === 'wont_do' ? 'todo' : 'done';
    }

    const isDone = nextStatus === 'done';
    const isWontDo = nextStatus === 'wont_do';
    const nowIso = new Date().toISOString();

    const updates: Partial<typeof tasksTable.$inferInsert> = {
      status: nextStatus,
      completedAt: isDone ? nowIso : null,
      progress: isDone ? 100 : isWontDo ? existing.progress : existing.progress === 100 ? 0 : existing.progress
    };

    const [updated, subtasks] = await Promise.all([
      db
        .update(tasksTable)
        .set(updates)
        .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
        .returning()
        .get(),
      db
        .select()
        .from(taskSubtasksTable)
        .where(eq(taskSubtasksTable.taskId, id))
        .orderBy(asc(taskSubtasksTable.orderIndex), asc(taskSubtasksTable.createdAt))
    ]);

    let spawnedTask: ReturnType<typeof formatTaskResponse> | null = null;
    if (existing.status !== 'done' && nextStatus === 'done' && updated) {
      const todayIso = resolveTodayIso(c.req.query('today'));
      spawnedTask = await spawnNextRecurrence(db, updated, todayIso);
    }

    return jsonOk(c, {
      task: formatTaskResponse(updated!, subtasks),
      ...(spawnedTask ? { spawnedTask } : {})
    });
  } catch (error: any) {
    console.error('Patch task status error:', error);
    return jsonError(c, 'Failed to update task status', 'STATUS_UPDATE_ERROR', 500);
  }
});

// ── POST /:id/reorder (Update Order Index / Column) ──
tasksRoute.post('/:id/reorder', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = reorderTaskSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(
        c,
        parsed.error.issues[0]?.message || 'Invalid reorder parameters',
        'VALIDATION_ERROR',
        400
      );
    }

    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(tasksTable)
      .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Task not found', 'NOT_FOUND', 404);
    }

    const refError = await verifyTaskReferencesOwnership(db, userId, {
      listId: parsed.data.listId,
      columnId: parsed.data.columnId
    });
    if (refError) {
      return jsonError(c, refError, 'NOT_FOUND', 404);
    }

    const updates: Partial<typeof tasksTable.$inferInsert> = {
      orderIndex: parsed.data.orderIndex
    };

    if (parsed.data.columnId !== undefined) {
      updates.columnId = parsed.data.columnId;
    }
    if (parsed.data.listId !== undefined) {
      updates.listId = parsed.data.listId;
    }

    const updated = await db
      .update(tasksTable)
      .set(updates)
      .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
      .returning()
      .get();

    return jsonOk(c, { task: formatTaskResponse(updated!, []) });
  } catch (error: any) {
    console.error('Reorder task error:', error);
    return jsonError(c, 'Failed to reorder task', 'REORDER_ERROR', 500);
  }
});
