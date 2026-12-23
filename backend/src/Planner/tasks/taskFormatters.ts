import { eq, and } from 'drizzle-orm';
import { getDb } from '../../_core/db';
import {
  tasksTable,
  taskListsTable,
  taskColumnsTable,
  budgetsTable,
  type Task,
  type TaskSubtask
} from '@lifesolver/database';
import { computeNextOccurrenceDate } from './taskDateHelpers';

// Format task for consistent API response
export function formatTaskResponse(task: Task, subtasks: TaskSubtask[] = []) {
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

export async function spawnNextRecurrence(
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

export async function verifyTaskReferencesOwnership(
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
