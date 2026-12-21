import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, asc, sql } from 'drizzle-orm';
import { getDb } from '../_core/db';
import {
  financeCategoriesTable,
  financeTable,
  budgetsTable,
  billsTable,
  financeTemplatesTable
} from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { ensureStarterCategories } from './Seed';
import type { Env, AppVariables } from '../types';

export const categoriesRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

categoriesRoute.use('*', authMiddleware);

const createCategorySchema = z.object({
  name: z.string().trim().min(1, 'Category name is required'),
  type: z.enum(['expense', 'income', 'both']).optional().default('expense'),
  color: z.string().trim().optional().default('#8b5cf6'),
  iconKey: z.string().trim().optional().default('Tag'),
  orderIndex: z.number().int().optional().default(0)
});

const updateCategorySchema = createCategorySchema.partial().extend({
  isHidden: z.number().int().min(0).max(1).optional()
});

export async function fetchCategoriesData(db: ReturnType<typeof getDb>, userId: string) {
  const [initialCategories, txStats] = await Promise.all([
    db
      .select()
      .from(financeCategoriesTable)
      .where(and(eq(financeCategoriesTable.userId, userId), eq(financeCategoriesTable.isHidden, 0)))
      .orderBy(asc(financeCategoriesTable.orderIndex), asc(financeCategoriesTable.name)),
    db
      .select({
        category: financeTable.category,
        type: financeTable.type,
        total: sql<number>`SUM(${financeTable.amount})`,
        count: sql<number>`COUNT(*)`
      })
      .from(financeTable)
      .where(eq(financeTable.userId, userId))
      .groupBy(financeTable.category, financeTable.type)
  ]);

  let categories = initialCategories;

  if (categories.length === 0) {
    const anyExisting = await db
      .select({ id: financeCategoriesTable.id })
      .from(financeCategoriesTable)
      .where(eq(financeCategoriesTable.userId, userId))
      .limit(1);
    if (anyExisting.length === 0) {
      const seeded = await ensureStarterCategories(db, userId);
      categories = seeded
        .filter((c) => c.isHidden === 0)
        .sort((a, b) => (a.orderIndex - b.orderIndex) || a.name.localeCompare(b.name));
    }
  }

  const statsMap = new Map<string, { income: number; expense: number; count: number }>();
  for (const row of txStats) {
    const key = (row.category || '').trim().toLowerCase();
    const cur = statsMap.get(key) ?? { income: 0, expense: 0, count: 0 };
    if (row.type === 'income') cur.income += Number(row.total || 0);
    else cur.expense += Number(row.total || 0);
    cur.count += Number(row.count || 0);
    statsMap.set(key, cur);
  }

  const enriched = categories.map((cat) => {
    const s = statsMap.get(cat.name.trim().toLowerCase()) ?? { income: 0, expense: 0, count: 0 };
    return {
      ...cat,
      totalIncome: s.income,
      totalExpense: s.expense,
      transactionCount: s.count
    };
  });

  return { categories: enriched };
}

categoriesRoute.get('/categories', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);
    const result = await fetchCategoriesData(db, userId);
    return jsonOk(c, result);
  } catch (error: any) {
    console.error('Fetch categories error:', error);
    return jsonError(c, error?.message || 'Failed to fetch categories', 'CATEGORIES_ERROR', 500);
  }
});

categoriesRoute.post('/categories', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createCategorySchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid category data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const id = `cat_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const record = {
      id,
      userId,
      name: parsed.data.name,
      type: parsed.data.type,
      color: parsed.data.color,
      iconKey: parsed.data.iconKey,
      isCustom: 1,
      isHidden: 0,
      orderIndex: parsed.data.orderIndex
    };

    const [created] = await db.insert(financeCategoriesTable).values(record).returning();
    return jsonOk(c, { category: created ?? record, message: 'Category created' }, 201);
  } catch (error: any) {
    console.error('Create category error:', error);
    return jsonError(c, error?.message || 'Failed to create category', 'CATEGORIES_ERROR', 500);
  }
});

categoriesRoute.put('/categories/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateCategorySchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid category updates', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const existing = await db
      .select()
      .from(financeCategoriesTable)
      .where(and(eq(financeCategoriesTable.id, id), eq(financeCategoriesTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Category not found', 'NOT_FOUND', 404);
    }

    const updates: Partial<typeof financeCategoriesTable.$inferInsert> = {};
    if (parsed.data.name !== undefined) updates.name = parsed.data.name;
    if (parsed.data.type !== undefined) updates.type = parsed.data.type;
    if (parsed.data.color !== undefined) updates.color = parsed.data.color;
    if (parsed.data.iconKey !== undefined) updates.iconKey = parsed.data.iconKey;
    if (parsed.data.isHidden !== undefined) updates.isHidden = parsed.data.isHidden;
    if (parsed.data.orderIndex !== undefined) updates.orderIndex = parsed.data.orderIndex;

    const batchOps: any[] = [];
    if (Object.keys(updates).length > 0) {
      batchOps.push(
        db
          .update(financeCategoriesTable)
          .set(updates)
          .where(and(eq(financeCategoriesTable.id, id), eq(financeCategoriesTable.userId, userId)))
      );
    }

    if (parsed.data.name && parsed.data.name !== existing.name) {
      batchOps.push(
        db
          .update(financeTable)
          .set({ category: parsed.data.name })
          .where(and(eq(financeTable.userId, userId), eq(financeTable.category, existing.name))),
        db
          .update(budgetsTable)
          .set({ category: parsed.data.name })
          .where(and(eq(budgetsTable.userId, userId), eq(budgetsTable.category, existing.name))),
        db
          .update(billsTable)
          .set({ category: parsed.data.name })
          .where(and(eq(billsTable.userId, userId), eq(billsTable.category, existing.name))),
        db
          .update(financeTemplatesTable)
          .set({ category: parsed.data.name })
          .where(and(eq(financeTemplatesTable.userId, userId), eq(financeTemplatesTable.category, existing.name)))
      );
    }

    if (batchOps.length > 0) {
      await (db.batch as any)(batchOps);
    }

    const updated = await db
      .select()
      .from(financeCategoriesTable)
      .where(and(eq(financeCategoriesTable.id, id), eq(financeCategoriesTable.userId, userId)))
      .get();

    return jsonOk(c, { category: updated, message: 'Category updated' });
  } catch (error: any) {
    console.error('Update category error:', error);
    return jsonError(c, error?.message || 'Failed to update category', 'CATEGORIES_ERROR', 500);
  }
});

categoriesRoute.delete('/categories/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(financeCategoriesTable)
      .where(and(eq(financeCategoriesTable.id, id), eq(financeCategoriesTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Category not found', 'NOT_FOUND', 404);
    }

    if (existing.isCustom === 0) {
      await db
        .update(financeCategoriesTable)
        .set({ isHidden: 1 })
        .where(and(eq(financeCategoriesTable.id, id), eq(financeCategoriesTable.userId, userId)));
    } else {
      await db
        .delete(financeCategoriesTable)
        .where(and(eq(financeCategoriesTable.id, id), eq(financeCategoriesTable.userId, userId)));
    }

    return jsonOk(c, { message: 'Category removed' });
  } catch (error: any) {
    console.error('Delete category error:', error);
    return jsonError(c, error?.message || 'Failed to delete category', 'CATEGORIES_ERROR', 500);
  }
});
