import type { Hono } from 'hono';
import { eq, and, desc, asc, sql, ne, inArray, like } from 'drizzle-orm';
import { getDb } from '../../_core/db';
import {
  tasksTable,
  taskListsTable,
  taskSubtasksTable,
  type TaskSubtask
} from '@lifesolver/database';
import { jsonOk, jsonError } from '../../_core/response';
import { subscriptionMiddleware } from '../../_core/subscription.middleware';
import type { Env, AppVariables } from '../../types';
import { resolveTodayIso, addDaysToIso } from './taskDateHelpers';
import { createTaskSchema } from './taskSchemas';
import { formatTaskResponse, verifyTaskReferencesOwnership } from './taskFormatters';

export function registerTaskListAndCreateRoutes(
  tasksRoute: Hono<{ Bindings: Env; Variables: AppVariables }>
) {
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
}
