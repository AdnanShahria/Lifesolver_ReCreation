import { Hono } from 'hono';
import { and, eq } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { taskListsTable } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import type { Env, AppVariables } from '../types';

/**
 * Ensures only the default system Inbox list exists for the authenticated user.
 * Never inserts demo/fake folders, lists, columns, tasks, or subtasks.
 */
export async function ensureStarterPlannerData(
  db: ReturnType<typeof getDb>,
  userId: string
) {
  const existingInbox = await db
    .select({ id: taskListsTable.id })
    .from(taskListsTable)
    .where(and(eq(taskListsTable.userId, userId), eq(taskListsTable.isInbox, 1)))
    .get();

  if (existingInbox) {
    return {
      seeded: false as const,
      reason: 'already_initialized' as const,
      foldersCreated: 0,
      listsCreated: 0,
      columnsCreated: 0,
      tasksCreated: 0,
      subtasksCreated: 0
    };
  }

  await db.insert(taskListsTable).values({
    id: crypto.randomUUID(),
    userId,
    name: 'Inbox',
    color: '#8b5cf6',
    icon: 'inbox',
    folderId: null,
    isInbox: 1,
    viewMode: 'list',
    orderIndex: 0,
    isArchived: 0
  });

  return {
    seeded: true as const,
    foldersCreated: 0,
    listsCreated: 1,
    columnsCreated: 0,
    tasksCreated: 0,
    subtasksCreated: 0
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
    return jsonError(c, 'Failed to initialize planner workspace', 'PLANNER_SEED_ERROR', 500);
  }
});
