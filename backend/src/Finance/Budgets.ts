import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, sql } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { budgetsTable, financeTable } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import type { Env, AppVariables } from '../types';

export const budgetsRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

budgetsRoute.use('*', authMiddleware);

export const MONTHLY_BUDGET_CATEGORY = '__monthly_overall__';

const createBudgetSchema = z.object({
  name: z.string().trim().min(1, 'Budget name is required'),
  targetAmount: z.number().positive('Target budget must be greater than zero'),
  category: z.string().trim().min(1, 'Category is required'),
  period: z.enum(['weekly', 'monthly', 'yearly']).default('monthly'),
  startDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
  endDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional().nullable(),
  durationDays: z.number().int().min(1).max(3650).optional().default(30),
  warningThreshold: z.number().int().min(1).max(100).optional().default(80),
  rollover: z.union([z.boolean(), z.number().int().min(0).max(1)]).optional().default(0),
  notes: z.string().trim().optional().nullable(),
  isSpecial: z.number().int().min(0).max(1).default(0)
});

const updateBudgetSchema = createBudgetSchema.partial();

const upsertMonthlyBudgetSchema = z.object({
  targetAmount: z.number().positive('Target budget must be greater than zero'),
  warningThreshold: z.number().int().min(1).max(100).optional().default(80),
  notes: z.string().trim().optional().nullable()
});

export async function fetchBudgetsData(db: ReturnType<typeof getDb>, userId: string) {
  const currentMonthPrefix = new Date().toISOString().slice(0, 7); // 'YYYY-MM'

  const [budgets, expenseGroups] = await Promise.all([
    db
      .select()
      .from(budgetsTable)
      .where(and(eq(budgetsTable.userId, userId), eq(budgetsTable.type, 'budget'))),
    db
      .select({
        budgetId: financeTable.budgetId,
        category: financeTable.category,
        total: sql<number>`SUM(${financeTable.amount})`
      })
      .from(financeTable)
      .where(
        and(
          eq(financeTable.userId, userId),
          eq(financeTable.type, 'expense'),
          sql`${financeTable.date} LIKE ${currentMonthPrefix + '%'}`
        )
      )
      .groupBy(financeTable.budgetId, financeTable.category)
  ]);

  const totalMonthlyExpenses = expenseGroups.reduce((acc, row) => acc + Number(row.total || 0), 0);

  const monthlyBudgetRow = budgets.find(
    (b) => (b.category || '').trim().toLowerCase() === MONTHLY_BUDGET_CATEGORY
  );
  const categoryRows = budgets.filter(
    (b) => (b.category || '').trim().toLowerCase() !== MONTHLY_BUDGET_CATEGORY
  );

  const enhancedBudgets = categoryRows.map((b) => {
    let actualSpent = 0;
    const targetCat = (b.category || '').trim().toLowerCase();
    for (const row of expenseGroups) {
      const rowCat = (row.category || '').trim().toLowerCase();
      if (row.budgetId === b.id || (targetCat && rowCat === targetCat)) {
        actualSpent += Number(row.total || 0);
      }
    }

    const threshold = b.warningThreshold ?? 80;
    const percent = b.targetAmount > 0 ? Math.min(Math.round((actualSpent / b.targetAmount) * 100), 999) : 0;
    const status = percent >= 100 ? 'exceeded' : percent >= threshold ? 'warning' : 'on-track';

    return {
      ...b,
      rollover: Boolean(b.rollover),
      currentAmount: actualSpent,
      percentSpent: percent,
      status,
      remaining: Math.max(0, b.targetAmount - actualSpent)
    };
  });

  const enhancedMonthlyBudget = monthlyBudgetRow
    ? (() => {
        const threshold = monthlyBudgetRow.warningThreshold ?? 80;
        const percent =
          monthlyBudgetRow.targetAmount > 0
            ? Math.min(Math.round((totalMonthlyExpenses / monthlyBudgetRow.targetAmount) * 100), 999)
            : 0;
        const status = percent >= 100 ? 'exceeded' : percent >= threshold ? 'warning' : 'on-track';
        return {
          ...monthlyBudgetRow,
          rollover: Boolean(monthlyBudgetRow.rollover),
          currentAmount: totalMonthlyExpenses,
          percentSpent: percent,
          status,
          remaining: Math.max(0, monthlyBudgetRow.targetAmount - totalMonthlyExpenses)
        };
      })()
    : null;

  const categoryAllocated = enhancedBudgets.reduce((acc, b) => acc + b.targetAmount, 0);
  const totalTarget = enhancedMonthlyBudget ? enhancedMonthlyBudget.targetAmount : categoryAllocated;
  const totalSpent = totalMonthlyExpenses;

  return {
    monthlyBudget: enhancedMonthlyBudget,
    budgets: enhancedBudgets,
    overview: {
      totalTarget,
      totalSpent,
      totalRemaining: Math.max(0, totalTarget - totalSpent),
      overallPercent: totalTarget > 0 ? Math.round((totalSpent / totalTarget) * 100) : 0,
      monthlyBudgetAmount: enhancedMonthlyBudget ? enhancedMonthlyBudget.targetAmount : 0,
      totalMonthlyExpenses,
      categoryAllocated,
      unallocatedBudget: enhancedMonthlyBudget
        ? Math.max(0, enhancedMonthlyBudget.targetAmount - categoryAllocated)
        : 0
    }
  };
}

// ── GET /budgets ──────────────────────────────────────────────────
budgetsRoute.get('/budgets', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);
    const result = await fetchBudgetsData(db, userId);
    return jsonOk(c, result);
  } catch (error: any) {
    console.error('Fetch budgets error:', error);
    return jsonError(c, error?.message || 'Failed to fetch budgets', 'BUDGET_ERROR', 500);
  }
});

// ── POST /budgets ─────────────────────────────────────────────────
budgetsRoute.post('/budgets', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createBudgetSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid budget data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const id = `bdg_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const startDate = parsed.data.startDate || new Date().toISOString().slice(0, 10);
    const rolloverInt = typeof parsed.data.rollover === 'boolean'
      ? (parsed.data.rollover ? 1 : 0)
      : parsed.data.rollover;

    const newBudget = {
      id,
      userId,
      name: parsed.data.name,
      type: 'budget',
      targetAmount: parsed.data.targetAmount,
      currentAmount: 0,
      category: parsed.data.category,
      period: parsed.data.period,
      durationDays: parsed.data.durationDays,
      warningThreshold: parsed.data.warningThreshold,
      rollover: rolloverInt,
      notes: parsed.data.notes || null,
      isSpecial: parsed.data.isSpecial,
      startDate,
      endDate: parsed.data.endDate || null,
      deadlineDate: parsed.data.endDate || null
    };

    await db.insert(budgetsTable).values(newBudget);

    return jsonOk(c, { budget: { ...newBudget, rollover: Boolean(rolloverInt) }, message: 'Budget created successfully' }, 201);
  } catch (error: any) {
    console.error('Create budget error:', error);
    return jsonError(c, error?.message || 'Failed to create budget', 'BUDGET_ERROR', 500);
  }
});

// ── PUT /budgets/monthly ──────────────────────────────────────────
budgetsRoute.put('/budgets/monthly', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = upsertMonthlyBudgetSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid monthly budget data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const existing = await db
      .select()
      .from(budgetsTable)
      .where(
        and(
          eq(budgetsTable.userId, userId),
          eq(budgetsTable.type, 'budget'),
          eq(budgetsTable.category, MONTHLY_BUDGET_CATEGORY)
        )
      )
      .get();

    if (existing) {
      await db
        .update(budgetsTable)
        .set({
          name: 'Monthly Budget',
          targetAmount: parsed.data.targetAmount,
          warningThreshold: parsed.data.warningThreshold,
          notes: parsed.data.notes ?? existing.notes
        })
        .where(eq(budgetsTable.id, existing.id));

      const updated = await db
        .select()
        .from(budgetsTable)
        .where(eq(budgetsTable.id, existing.id))
        .get();

      return jsonOk(c, {
        monthlyBudget: updated ? { ...updated, rollover: Boolean(updated.rollover) } : null,
        message: 'Monthly budget updated successfully'
      });
    }

    const id = `bdg_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const startDate = new Date().toISOString().slice(0, 10);
    const newMonthlyBudget = {
      id,
      userId,
      name: 'Monthly Budget',
      type: 'budget',
      targetAmount: parsed.data.targetAmount,
      currentAmount: 0,
      category: MONTHLY_BUDGET_CATEGORY,
      period: 'monthly',
      durationDays: 30,
      warningThreshold: parsed.data.warningThreshold,
      rollover: 0,
      notes: parsed.data.notes || null,
      isSpecial: 0,
      startDate,
      endDate: null,
      deadlineDate: null
    };

    await db.insert(budgetsTable).values(newMonthlyBudget);

    return jsonOk(
      c,
      {
        monthlyBudget: { ...newMonthlyBudget, rollover: false },
        message: 'Monthly budget saved successfully'
      },
      201
    );
  } catch (error: any) {
    console.error('Upsert monthly budget error:', error);
    return jsonError(c, error?.message || 'Failed to save monthly budget', 'BUDGET_ERROR', 500);
  }
});

// ── PUT /budgets/:id ──────────────────────────────────────────────
budgetsRoute.put('/budgets/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateBudgetSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid updates', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const existing = await db
      .select()
      .from(budgetsTable)
      .where(and(eq(budgetsTable.id, id), eq(budgetsTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Budget not found', 'NOT_FOUND', 404);
    }

    const updates: Partial<typeof budgetsTable.$inferInsert> = {};
    if (parsed.data.name) updates.name = parsed.data.name;
    if (parsed.data.targetAmount !== undefined) updates.targetAmount = parsed.data.targetAmount;
    if (parsed.data.category) updates.category = parsed.data.category;
    if (parsed.data.period) updates.period = parsed.data.period;
    if (parsed.data.startDate !== undefined) updates.startDate = parsed.data.startDate;
    if (parsed.data.endDate !== undefined) {
      updates.endDate = parsed.data.endDate;
      updates.deadlineDate = parsed.data.endDate;
    }
    if (parsed.data.durationDays !== undefined) updates.durationDays = parsed.data.durationDays;
    if (parsed.data.warningThreshold !== undefined) updates.warningThreshold = parsed.data.warningThreshold;
    if (parsed.data.rollover !== undefined) {
      updates.rollover = typeof parsed.data.rollover === 'boolean'
        ? (parsed.data.rollover ? 1 : 0)
        : parsed.data.rollover;
    }
    if (parsed.data.notes !== undefined) updates.notes = parsed.data.notes;
    if (parsed.data.isSpecial !== undefined) updates.isSpecial = parsed.data.isSpecial;

    if (Object.keys(updates).length > 0) {
      await db.update(budgetsTable).set(updates).where(eq(budgetsTable.id, id));
    }

    const updated = await db
      .select()
      .from(budgetsTable)
      .where(eq(budgetsTable.id, id))
      .get();

    return jsonOk(c, {
      budget: updated ? { ...updated, rollover: Boolean(updated.rollover) } : null,
      message: 'Budget updated successfully'
    });
  } catch (error: any) {
    console.error('Update budget error:', error);
    return jsonError(c, error?.message || 'Failed to update budget', 'BUDGET_ERROR', 500);
  }
});

// ── DELETE /budgets/:id ───────────────────────────────────────────
budgetsRoute.delete('/budgets/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(budgetsTable)
      .where(and(eq(budgetsTable.id, id), eq(budgetsTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Budget not found', 'NOT_FOUND', 404);
    }

    await db.delete(budgetsTable).where(eq(budgetsTable.id, id));

    return jsonOk(c, { message: 'Budget deleted successfully' });
  } catch (error: any) {
    console.error('Delete budget error:', error);
    return jsonError(c, error?.message || 'Failed to delete budget', 'BUDGET_ERROR', 500);
  }
});
