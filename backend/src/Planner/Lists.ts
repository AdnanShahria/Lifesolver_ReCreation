import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, asc, sql } from 'drizzle-orm';
import { getDb } from '../_core/db';
import {
  taskListsTable,
  taskFoldersTable,
  taskColumnsTable,
  tasksTable,
  type TaskColumn
} from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { resolveTodayIso, addDaysToIso } from './Tasks';
import { ensureStarterPlannerData } from './Seed';
import type { Env, AppVariables } from '../types';

export const listsRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

listsRoute.use('*', authMiddleware);

// ── Validation Schemas ──────────────────────────────
const createListSchema = z.object({
  name: z.string().trim().min(1, 'List name is required'),
  color: z.string().trim().optional().default('#8b5cf6'),
  icon: z.string().trim().optional().default('list'),
  folderId: z.string().optional().nullable(),
  isInbox: z.number().int().min(0).max(1).default(0),
  viewMode: z.enum(['list', 'kanban', 'matrix', 'calendar']).default('list'),
  orderIndex: z.number().int().optional()
});

const updateListSchema = z.object({
  name: z.string().trim().min(1).optional(),
  color: z.string().trim().optional(),
  icon: z.string().trim().optional(),
  folderId: z.string().optional().nullable(),
  viewMode: z.enum(['list', 'kanban', 'matrix', 'calendar']).optional(),
  orderIndex: z.number().int().optional(),
  isArchived: z.number().int().min(0).max(1).optional()
});

const createFolderSchema = z.object({
  name: z.string().trim().min(1, 'Folder name is required'),
  orderIndex: z.number().int().optional()
});

const updateFolderSchema = z.object({
  name: z.string().trim().min(1).optional(),
  orderIndex: z.number().int().optional(),
  isCollapsed: z.number().int().min(0).max(1).optional()
});

const createColumnSchema = z.object({
  name: z.string().trim().min(1, 'Column name is required'),
  orderIndex: z.number().int().optional()
});

const updateColumnSchema = z.object({
  name: z.string().trim().min(1).optional(),
  orderIndex: z.number().int().optional()
});

async function loadListsOverview(db: ReturnType<typeof getDb>, userId: string, todayStr: string) {
  const tomorrowStr = addDaysToIso(todayStr, 1);
  const next7DaysStr = addDaysToIso(todayStr, 7);

  const [folders, rawLists, columnRows, taskCounts, smartCountRow] = await Promise.all([
    db
      .select()
      .from(taskFoldersTable)
      .where(eq(taskFoldersTable.userId, userId))
      .orderBy(asc(taskFoldersTable.orderIndex), asc(taskFoldersTable.createdAt)),
    db
      .select()
      .from(taskListsTable)
      .where(eq(taskListsTable.userId, userId))
      .orderBy(asc(taskListsTable.orderIndex), asc(taskListsTable.createdAt)),
    db
      .select({ column: taskColumnsTable })
      .from(taskColumnsTable)
      .innerJoin(taskListsTable, eq(taskColumnsTable.listId, taskListsTable.id))
      .where(eq(taskListsTable.userId, userId))
      .orderBy(asc(taskColumnsTable.orderIndex)),
    db
      .select({
        listId: tasksTable.listId,
        activeCount: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`,
        totalCount: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.status} != 'trashed' THEN 1 ELSE 0 END), 0)`
      })
      .from(tasksTable)
      .where(eq(tasksTable.userId, userId))
      .groupBy(tasksTable.listId),
    db
      .select({
        today: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.dueDate} IS NOT NULL AND substr(${tasksTable.dueDate}, 1, 10) <= ${todayStr} AND ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`,
        todayOnly: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.dueDate} IS NOT NULL AND substr(${tasksTable.dueDate}, 1, 10) = ${todayStr} AND ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`,
        overdue: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.dueDate} IS NOT NULL AND substr(${tasksTable.dueDate}, 1, 10) < ${todayStr} AND ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`,
        tomorrow: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.dueDate} IS NOT NULL AND substr(${tasksTable.dueDate}, 1, 10) = ${tomorrowStr} AND ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`,
        next7Days: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.dueDate} IS NOT NULL AND substr(${tasksTable.dueDate}, 1, 10) >= ${todayStr} AND substr(${tasksTable.dueDate}, 1, 10) <= ${next7DaysStr} AND ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`,
        all: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`,
        inProgress: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.status} = 'in_progress' THEN 1 ELSE 0 END), 0)`,
        completed: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.status} = 'done' THEN 1 ELSE 0 END), 0)`,
        completedToday: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.status} = 'done' AND ${tasksTable.completedAt} IS NOT NULL AND substr(${tasksTable.completedAt}, 1, 10) = ${todayStr} THEN 1 ELSE 0 END), 0)`,
        wontDo: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.status} = 'wont_do' THEN 1 ELSE 0 END), 0)`,
        trashed: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.status} = 'trashed' THEN 1 ELSE 0 END), 0)`,
        orbitmail: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.contextType} = 'orbitmail' AND ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`,
        q1: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.priority} = 'urgent' AND ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`,
        q2: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.priority} = 'high' AND ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`,
        q3: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.priority} = 'medium' AND ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`,
        q4: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.priority} IN ('low', 'none') AND ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`
      })
      .from(tasksTable)
      .where(eq(tasksTable.userId, userId))
      .get()
  ]);

  return { folders, rawLists, columnRows, taskCounts, smartCountRow };
}

// ── GET / (List User Lists + Folders + Counts) ──────
listsRoute.get('/', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);

    const todayStr = resolveTodayIso(c.req.query('today'));

    // Run folders, lists, columns, per-list counts, and smart view counts in a single parallel roundtrip
    let { folders, rawLists, columnRows, taskCounts, smartCountRow } = await loadListsOverview(
      db,
      userId,
      todayStr
    );

    // First-visit onboarding: only when user has no folders, no non-Inbox lists, and 0 tasks
    const hasCustomLists = rawLists.some((l) => l.isInbox !== 1);
    const totalAnyTasks =
      Number(smartCountRow?.all || 0) +
      Number(smartCountRow?.completed || 0) +
      Number(smartCountRow?.wontDo || 0) +
      Number(smartCountRow?.trashed || 0);
    if (!hasCustomLists && folders.length === 0 && totalAnyTasks === 0) {
      const seedResult = await ensureStarterPlannerData(db, userId);
      if (seedResult.seeded) {
        ({ folders, rawLists, columnRows, taskCounts, smartCountRow } = await loadListsOverview(
          db,
          userId,
          todayStr
        ));
      }
    }

    let lists = rawLists;

    // Ensure Default Inbox Exists
    let inboxList = lists.find((l) => l.isInbox === 1);
    if (!inboxList) {
      const inboxId = crypto.randomUUID();
      const insertedInbox = await db
        .insert(taskListsTable)
        .values({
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
        })
        .returning()
        .get();
      if (insertedInbox) {
        inboxList = insertedInbox;
        lists = [insertedInbox, ...lists];
      }
    }

    const columnsMap = new Map<string, TaskColumn[]>();
    for (const row of columnRows) {
      const col = row.column;
      if (!columnsMap.has(col.listId)) {
        columnsMap.set(col.listId, []);
      }
      columnsMap.get(col.listId)!.push(col);
    }

    const countsMap = new Map<string, { activeCount: number; totalCount: number }>();
    let inboxActiveTotal = 0;
    let inboxAllTotal = 0;

    for (const row of taskCounts) {
      const active = Number(row.activeCount || 0);
      const total = Number(row.totalCount || 0);
      if (row.listId === null || row.listId === 'inbox' || (inboxList && row.listId === inboxList.id)) {
        inboxActiveTotal += active;
        inboxAllTotal += total;
      }
      if (row.listId) {
        countsMap.set(row.listId, {
          activeCount: active,
          totalCount: total
        });
      }
    }

    const enrichedLists = lists.map((l) => {
      const isInboxFlag = l.isInbox === 1;
      const counts = isInboxFlag
        ? { activeCount: inboxActiveTotal, totalCount: inboxAllTotal }
        : countsMap.get(l.id) || { activeCount: 0, totalCount: 0 };
      return {
        ...l,
        isInbox: isInboxFlag,
        columns: columnsMap.get(l.id) || [],
        activeCount: counts.activeCount,
        totalCount: counts.totalCount
      };
    });

    const smartCounts = {
      inbox: inboxActiveTotal,
      today: Number(smartCountRow?.today || 0),
      todayOnly: Number(smartCountRow?.todayOnly || 0),
      overdue: Number(smartCountRow?.overdue || 0),
      tomorrow: Number(smartCountRow?.tomorrow || 0),
      next7Days: Number(smartCountRow?.next7Days || 0),
      all: Number(smartCountRow?.all || 0),
      inProgress: Number(smartCountRow?.inProgress || 0),
      completed: Number(smartCountRow?.completed || 0),
      completedToday: Number(smartCountRow?.completedToday || 0),
      wontDo: Number(smartCountRow?.wontDo || 0),
      trashed: Number(smartCountRow?.trashed || 0),
      orbitmail: Number(smartCountRow?.orbitmail || 0),
      eisenhower: {
        q1: Number(smartCountRow?.q1 || 0),
        q2: Number(smartCountRow?.q2 || 0),
        q3: Number(smartCountRow?.q3 || 0),
        q4: Number(smartCountRow?.q4 || 0)
      }
    };

    return jsonOk(c, {
      lists: enrichedLists,
      folders,
      smartCounts,
      inboxId: inboxList?.id || null
    });
  } catch (error: any) {
    console.error('Fetch lists error:', error);
    return jsonError(c, 'Failed to fetch task lists', 'FETCH_LISTS_ERROR', 500);
  }
});

// ── POST / (Create List) ────────────────────────────
listsRoute.post('/', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createListSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid list data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);

    if (parsed.data.folderId) {
      const ownedFolder = await db
        .select({ id: taskFoldersTable.id })
        .from(taskFoldersTable)
        .where(and(eq(taskFoldersTable.id, parsed.data.folderId), eq(taskFoldersTable.userId, userId)))
        .get();
      if (!ownedFolder) {
        return jsonError(c, 'Target folder not found', 'NOT_FOUND', 404);
      }
    }

    let orderIndex = parsed.data.orderIndex;
    if (orderIndex === undefined) {
      const maxOrderRow = await db
        .select({ maxOrder: sql<number>`max(${taskListsTable.orderIndex})` })
        .from(taskListsTable)
        .where(eq(taskListsTable.userId, userId))
        .get();
      orderIndex = (maxOrderRow?.maxOrder ?? -1) + 1;
    }

    const listId = crypto.randomUUID();
    const newList = {
      id: listId,
      userId,
      name: parsed.data.name,
      color: parsed.data.color || '#8b5cf6',
      icon: parsed.data.icon || 'list',
      folderId: parsed.data.folderId || null,
      isInbox: parsed.data.isInbox ?? 0,
      viewMode: parsed.data.viewMode || 'list',
      orderIndex,
      isArchived: 0
    };

    await db.insert(taskListsTable).values(newList);

    if (parsed.data.viewMode === 'kanban') {
      await db.insert(taskColumnsTable).values([
        { id: crypto.randomUUID(), listId, name: 'To Do', orderIndex: 0 },
        { id: crypto.randomUUID(), listId, name: 'In Progress', orderIndex: 1 },
        { id: crypto.randomUUID(), listId, name: 'Done', orderIndex: 2 }
      ]);
    }

    const created = await db.select().from(taskListsTable).where(eq(taskListsTable.id, listId)).get();
    const columns = await db
      .select()
      .from(taskColumnsTable)
      .where(eq(taskColumnsTable.listId, listId))
      .orderBy(asc(taskColumnsTable.orderIndex));

    return jsonOk(
      c,
      {
        list: {
          ...created,
          isInbox: created?.isInbox === 1,
          columns,
          activeCount: 0,
          totalCount: 0
        }
      },
      201
    );
  } catch (error: any) {
    console.error('Create list error:', error);
    return jsonError(c, 'Failed to create list', 'CREATE_LIST_ERROR', 500);
  }
});

// ── PUT /:id (Update List) ──────────────────────────
listsRoute.put('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateListSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid update data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);

    if (parsed.data.folderId) {
      const ownedFolder = await db
        .select({ id: taskFoldersTable.id })
        .from(taskFoldersTable)
        .where(and(eq(taskFoldersTable.id, parsed.data.folderId), eq(taskFoldersTable.userId, userId)))
        .get();
      if (!ownedFolder) {
        return jsonError(c, 'Target folder not found', 'NOT_FOUND', 404);
      }
    }

    const existing = await db
      .select()
      .from(taskListsTable)
      .where(and(eq(taskListsTable.id, id), eq(taskListsTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'List not found', 'NOT_FOUND', 404);
    }

    const updates: Partial<typeof taskListsTable.$inferInsert> = {};
    if (parsed.data.name !== undefined) updates.name = parsed.data.name;
    if (parsed.data.color !== undefined) updates.color = parsed.data.color;
    if (parsed.data.icon !== undefined) updates.icon = parsed.data.icon;
    if (parsed.data.folderId !== undefined) updates.folderId = parsed.data.folderId;
    if (parsed.data.viewMode !== undefined) updates.viewMode = parsed.data.viewMode;
    if (parsed.data.orderIndex !== undefined) updates.orderIndex = parsed.data.orderIndex;
    if (parsed.data.isArchived !== undefined) updates.isArchived = parsed.data.isArchived;

    await db
      .update(taskListsTable)
      .set(updates)
      .where(and(eq(taskListsTable.id, id), eq(taskListsTable.userId, userId)));

    const updated = await db.select().from(taskListsTable).where(eq(taskListsTable.id, id)).get();
    const columns = await db
      .select()
      .from(taskColumnsTable)
      .where(eq(taskColumnsTable.listId, id))
      .orderBy(asc(taskColumnsTable.orderIndex));

    return jsonOk(c, {
      list: {
        ...updated,
        isInbox: updated?.isInbox === 1,
        columns
      }
    });
  } catch (error: any) {
    console.error('Update list error:', error);
    return jsonError(c, 'Failed to update list', 'UPDATE_LIST_ERROR', 500);
  }
});

// ── DELETE /:id (Delete List) ───────────────────────
listsRoute.delete('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(taskListsTable)
      .where(and(eq(taskListsTable.id, id), eq(taskListsTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'List not found', 'NOT_FOUND', 404);
    }

    if (existing.isInbox === 1) {
      return jsonError(c, 'The default Inbox list cannot be deleted', 'FORBIDDEN', 400);
    }

    const inbox = await db
      .select()
      .from(taskListsTable)
      .where(and(eq(taskListsTable.userId, userId), eq(taskListsTable.isInbox, 1)))
      .get();

    await db
      .update(tasksTable)
      .set({ listId: inbox ? inbox.id : null, columnId: null })
      .where(and(eq(tasksTable.userId, userId), eq(tasksTable.listId, id)));

    await db.delete(taskColumnsTable).where(eq(taskColumnsTable.listId, id));
    await db
      .delete(taskListsTable)
      .where(and(eq(taskListsTable.id, id), eq(taskListsTable.userId, userId)));

    return jsonOk(c, { deleted: true, id });
  } catch (error: any) {
    console.error('Delete list error:', error);
    return jsonError(c, 'Failed to delete list', 'DELETE_LIST_ERROR', 500);
  }
});

// ── FOLDER CRUD ─────────────────────────────────────

listsRoute.post('/folders', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createFolderSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid folder data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    let orderIndex = parsed.data.orderIndex;
    if (orderIndex === undefined) {
      const maxOrderRow = await db
        .select({ maxOrder: sql<number>`max(${taskFoldersTable.orderIndex})` })
        .from(taskFoldersTable)
        .where(eq(taskFoldersTable.userId, userId))
        .get();
      orderIndex = (maxOrderRow?.maxOrder ?? -1) + 1;
    }

    const folderId = crypto.randomUUID();
    const newFolder = {
      id: folderId,
      userId,
      name: parsed.data.name,
      orderIndex,
      isCollapsed: 0
    };

    await db.insert(taskFoldersTable).values(newFolder);
    const created = await db.select().from(taskFoldersTable).where(eq(taskFoldersTable.id, folderId)).get();

    return jsonOk(c, { folder: created }, 201);
  } catch (error: any) {
    console.error('Create folder error:', error);
    return jsonError(c, 'Failed to create folder', 'CREATE_FOLDER_ERROR', 500);
  }
});

listsRoute.put('/folders/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateFolderSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid folder updates', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const existing = await db
      .select()
      .from(taskFoldersTable)
      .where(and(eq(taskFoldersTable.id, id), eq(taskFoldersTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Folder not found', 'NOT_FOUND', 404);
    }

    const updates: Partial<typeof taskFoldersTable.$inferInsert> = {};
    if (parsed.data.name !== undefined) updates.name = parsed.data.name;
    if (parsed.data.orderIndex !== undefined) updates.orderIndex = parsed.data.orderIndex;
    if (parsed.data.isCollapsed !== undefined) updates.isCollapsed = parsed.data.isCollapsed;

    await db.update(taskFoldersTable).set(updates).where(eq(taskFoldersTable.id, id));
    const updated = await db.select().from(taskFoldersTable).where(eq(taskFoldersTable.id, id)).get();

    return jsonOk(c, { folder: updated });
  } catch (error: any) {
    console.error('Update folder error:', error);
    return jsonError(c, 'Failed to update folder', 'UPDATE_FOLDER_ERROR', 500);
  }
});

listsRoute.delete('/folders/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(taskFoldersTable)
      .where(and(eq(taskFoldersTable.id, id), eq(taskFoldersTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Folder not found', 'NOT_FOUND', 404);
    }

    await db
      .update(taskListsTable)
      .set({ folderId: null })
      .where(and(eq(taskListsTable.userId, userId), eq(taskListsTable.folderId, id)));

    await db.delete(taskFoldersTable).where(eq(taskFoldersTable.id, id));

    return jsonOk(c, { deleted: true, id });
  } catch (error: any) {
    console.error('Delete folder error:', error);
    return jsonError(c, 'Failed to delete folder', 'DELETE_FOLDER_ERROR', 500);
  }
});

// ── COLUMN CRUD ─────────────────────────────────────

listsRoute.post('/:listId/columns', async (c) => {
  try {
    const userId = c.get('userId')!;
    const listId = c.req.param('listId');
    const body = await c.req.json();
    const parsed = createColumnSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid column data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const list = await db
      .select()
      .from(taskListsTable)
      .where(and(eq(taskListsTable.id, listId), eq(taskListsTable.userId, userId)))
      .get();

    if (!list) {
      return jsonError(c, 'List not found', 'NOT_FOUND', 404);
    }

    let orderIndex = parsed.data.orderIndex;
    if (orderIndex === undefined) {
      const maxColRow = await db
        .select({ maxOrder: sql<number>`max(${taskColumnsTable.orderIndex})` })
        .from(taskColumnsTable)
        .where(eq(taskColumnsTable.listId, listId))
        .get();
      orderIndex = (maxColRow?.maxOrder ?? -1) + 1;
    }

    const columnId = crypto.randomUUID();
    const newCol = {
      id: columnId,
      listId,
      name: parsed.data.name,
      orderIndex
    };

    await db.insert(taskColumnsTable).values(newCol);
    const created = await db.select().from(taskColumnsTable).where(eq(taskColumnsTable.id, columnId)).get();

    return jsonOk(c, { column: created }, 201);
  } catch (error: any) {
    console.error('Create column error:', error);
    return jsonError(c, 'Failed to create column', 'CREATE_COLUMN_ERROR', 500);
  }
});

listsRoute.put('/columns/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateColumnSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid column updates', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);

    const column = await db
      .select({
        column: taskColumnsTable,
        list: taskListsTable
      })
      .from(taskColumnsTable)
      .innerJoin(taskListsTable, eq(taskColumnsTable.listId, taskListsTable.id))
      .where(and(eq(taskColumnsTable.id, id), eq(taskListsTable.userId, userId)))
      .get();

    if (!column) {
      return jsonError(c, 'Column not found', 'NOT_FOUND', 404);
    }

    const updates: Partial<typeof taskColumnsTable.$inferInsert> = {};
    if (parsed.data.name !== undefined) updates.name = parsed.data.name;
    if (parsed.data.orderIndex !== undefined) updates.orderIndex = parsed.data.orderIndex;

    await db.update(taskColumnsTable).set(updates).where(eq(taskColumnsTable.id, id));
    const updated = await db.select().from(taskColumnsTable).where(eq(taskColumnsTable.id, id)).get();

    return jsonOk(c, { column: updated });
  } catch (error: any) {
    console.error('Update column error:', error);
    return jsonError(c, 'Failed to update column', 'UPDATE_COLUMN_ERROR', 500);
  }
});

listsRoute.delete('/columns/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const column = await db
      .select({
        column: taskColumnsTable,
        list: taskListsTable
      })
      .from(taskColumnsTable)
      .innerJoin(taskListsTable, eq(taskColumnsTable.listId, taskListsTable.id))
      .where(and(eq(taskColumnsTable.id, id), eq(taskListsTable.userId, userId)))
      .get();

    if (!column) {
      return jsonError(c, 'Column not found', 'NOT_FOUND', 404);
    }

    await db
      .update(tasksTable)
      .set({ columnId: null })
      .where(and(eq(tasksTable.userId, userId), eq(tasksTable.columnId, id)));
    await db.delete(taskColumnsTable).where(eq(taskColumnsTable.id, id));

    return jsonOk(c, { deleted: true, id });
  } catch (error: any) {
    console.error('Delete column error:', error);
    return jsonError(c, 'Failed to delete column', 'DELETE_COLUMN_ERROR', 500);
  }
});
