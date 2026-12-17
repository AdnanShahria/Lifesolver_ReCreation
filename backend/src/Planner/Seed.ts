import { Hono } from 'hono';
import { eq } from 'drizzle-orm';
import { getDb } from '../_core/db';
import {
  taskFoldersTable,
  taskListsTable,
  taskColumnsTable,
  tasksTable,
  taskSubtasksTable
} from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import type { Env, AppVariables } from '../types';

function uid(prefix: string): string {
  return `${prefix}_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
}

function isoDaysFromNow(days: number): string {
  const d = new Date();
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

/**
 * Idempotently seeds starter Planner folders, lists, Kanban columns, tasks,
 * and subtasks for a user who has 0 tasks, 0 folders, and 0 non-Inbox lists.
 * Reuses an existing Inbox list if one was already auto-created.
 */
export async function ensureStarterPlannerData(
  db: ReturnType<typeof getDb>,
  userId: string
) {
  const [existingTask, existingFolder, existingLists] = await Promise.all([
    db.select({ id: tasksTable.id }).from(tasksTable).where(eq(tasksTable.userId, userId)).get(),
    db.select({ id: taskFoldersTable.id }).from(taskFoldersTable).where(eq(taskFoldersTable.userId, userId)).get(),
    db.select().from(taskListsTable).where(eq(taskListsTable.userId, userId))
  ]);

  const nonInboxLists = existingLists.filter((l) => l.isInbox !== 1);
  if (existingTask || existingFolder || nonInboxLists.length > 0) {
    return { seeded: false as const, reason: 'already_has_data' as const };
  }

  const existingInbox = existingLists.find((l) => l.isInbox === 1);
  const inboxId = existingInbox ? existingInbox.id : uid('lst');

  const workFolderId = uid('fld');
  const personalFolderId = uid('fld');

  const sprintListId = uid('lst');
  const habitsListId = uid('lst');
  const learningListId = uid('lst');

  const backlogColId = uid('col');
  const doingColId = uid('col');
  const reviewColId = uid('col');

  const task1Id = uid('tsk');
  const task2Id = uid('tsk');
  const task3Id = uid('tsk');
  const task4Id = uid('tsk');

  const todayIso = isoDaysFromNow(0);
  const tomorrowIso = isoDaysFromNow(1);

  const listsToInsert: Array<typeof taskListsTable.$inferInsert> = [
    ...(existingInbox
      ? []
      : [
          {
            id: inboxId,
            userId,
            name: 'Inbox',
            color: '#8b5cf6',
            icon: 'inbox',
            folderId: null,
            isInbox: 1,
            viewMode: 'list',
            orderIndex: 0,
            isArchived: 0
          }
        ]),
    {
      id: sprintListId,
      userId,
      name: 'Product Sprint',
      color: '#6366f1',
      icon: 'rocket',
      folderId: workFolderId,
      isInbox: 0,
      viewMode: 'kanban',
      orderIndex: 1,
      isArchived: 0
    },
    {
      id: habitsListId,
      userId,
      name: 'Daily Habits',
      color: '#10b981',
      icon: 'check-circle',
      folderId: personalFolderId,
      isInbox: 0,
      viewMode: 'list',
      orderIndex: 2,
      isArchived: 0
    },
    {
      id: learningListId,
      userId,
      name: 'Learning',
      color: '#06b6d4',
      icon: 'book-open',
      folderId: personalFolderId,
      isInbox: 0,
      viewMode: 'list',
      orderIndex: 3,
      isArchived: 0
    }
  ];

  // Keep each statement <= 2 task rows so bound parameters stay well under D1's 100-param limit.
  await db.batch([
    db.insert(taskFoldersTable).values([
      { id: workFolderId, userId, name: 'Work & Projects', orderIndex: 0, isCollapsed: 0 },
      { id: personalFolderId, userId, name: 'Personal Life', orderIndex: 1, isCollapsed: 0 }
    ]),
    db.insert(taskListsTable).values(listsToInsert),
    db.insert(taskColumnsTable).values([
      { id: backlogColId, listId: sprintListId, name: 'Backlog', orderIndex: 0 },
      { id: doingColId, listId: sprintListId, name: 'Doing', orderIndex: 1 },
      { id: reviewColId, listId: sprintListId, name: 'Review', orderIndex: 2 }
    ]),
    db.insert(tasksTable).values([
      {
        id: task1Id,
        userId,
        listId: sprintListId,
        columnId: doingColId,
        title: 'Review Weekly Priorities & Roadmap',
        description: 'Pick top outcomes for today and organize your active sprint board',
        status: 'in_progress',
        priority: 'high',
        kind: 'CHECKLIST',
        dueDate: todayIso,
        estimatedDuration: 45,
        progress: 50,
        labels: JSON.stringify(['planning', 'focus']),
        orderIndex: 0
      },
      {
        id: task2Id,
        userId,
        listId: sprintListId,
        columnId: backlogColId,
        title: 'Schedule Deep Work Time Block',
        description: 'Reserve 90 minutes of uninterrupted focus time on your calendar',
        status: 'todo',
        priority: 'medium',
        kind: 'TEXT',
        dueDate: tomorrowIso,
        startTime: '09:30',
        endTime: '11:00',
        estimatedDuration: 90,
        progress: 0,
        labels: JSON.stringify(['deep-work', 'calendar']),
        orderIndex: 1
      }
    ]),
    db.insert(tasksTable).values([
      {
        id: task3Id,
        userId,
        listId: inboxId,
        columnId: null,
        title: 'Capture Quick Ideas & Voice Notes',
        description: 'Use Inbox to jot down thoughts, attach images, or record quick voice tasks',
        status: 'todo',
        priority: 'low',
        kind: 'NOTE',
        dueDate: null,
        estimatedDuration: 15,
        progress: 0,
        labels: JSON.stringify(['inbox', 'notes']),
        orderIndex: 0
      },
      {
        id: task4Id,
        userId,
        listId: habitsListId,
        columnId: null,
        title: 'Morning Hydration & Mobility Routine',
        description: 'Start the morning energized with water and light stretching',
        status: 'todo',
        priority: 'medium',
        kind: 'CHECKLIST',
        dueDate: todayIso,
        recurrenceRule: 'daily',
        estimatedDuration: 15,
        progress: 0,
        labels: JSON.stringify(['health', 'habit']),
        orderIndex: 0
      }
    ]),
    db.insert(taskSubtasksTable).values([
      { id: uid('sub'), taskId: task1Id, title: 'Audit open tasks in Inbox', isCompleted: 1, orderIndex: 0, dueDate: todayIso },
      { id: uid('sub'), taskId: task1Id, title: 'Pick top 3 priorities for today', isCompleted: 0, orderIndex: 1, dueDate: todayIso },
      { id: uid('sub'), taskId: task4Id, title: 'Drink 500ml water', isCompleted: 0, orderIndex: 0, dueDate: todayIso },
      { id: uid('sub'), taskId: task4Id, title: '10-minute mobility stretch', isCompleted: 0, orderIndex: 1, dueDate: todayIso }
    ])
  ]);

  return {
    seeded: true as const,
    foldersCreated: 2,
    listsCreated: listsToInsert.length,
    columnsCreated: 3,
    tasksCreated: 4,
    subtasksCreated: 4
  };
}

export const plannerSeedRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

plannerSeedRoute.use('*', authMiddleware);

plannerSeedRoute.post('/', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);
    const result = await ensureStarterPlannerData(db, userId);
    return jsonOk(c, result);
  } catch (error: any) {
    console.error('Planner seed error:', error);
    return jsonError(c, 'Failed to seed starter planner data', 'PLANNER_SEED_ERROR', 500);
  }
});
