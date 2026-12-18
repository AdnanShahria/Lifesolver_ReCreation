import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, desc, sql, lt, gte, lte, or, like } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { financeTable, budgetsTable, accountsTable, billsTable } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { assertOwnedAccount, assertOwnedBudget } from '../_core/ownership';
import type { Env, AppVariables } from '../types';

export const ledgerRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

ledgerRoute.use('*', authMiddleware);

// ── Validation Schemas ──────────────────────────────────────────────
const tagsSchema = z.union([z.array(z.string().trim()), z.string()]).optional().nullable();

const createTransactionSchema = z.object({
  type: z.enum(['income', 'expense']),
  amount: z.number().positive('Amount must be greater than zero'),
  category: z.string().trim().min(1, 'Category is required'),
  description: z.string().trim().optional().default(''),
  date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Date must be YYYY-MM-DD').optional(),
  isSpecial: z.number().int().min(0).max(1).default(0),
  budgetId: z.string().optional().nullable(),
  accountId: z.string().optional().nullable(),
  payee: z.string().trim().optional().nullable(),
  receiptUrl: z.string().trim().optional().nullable(),
  tags: tagsSchema
});

const updateTransactionSchema = createTransactionSchema.partial();

function serializeTags(tags: string[] | string | null | undefined): string | null {
  if (!tags) return null;
  if (typeof tags === 'string') {
    const trimmed = tags.trim();
    if (!trimmed) return null;
    if (trimmed.startsWith('[')) return trimmed;
    const arr = trimmed.split(',').map((t) => t.trim()).filter(Boolean);
    return arr.length > 0 ? JSON.stringify(arr) : null;
  }
  const clean = tags.map((t) => t.trim()).filter(Boolean);
  return clean.length > 0 ? JSON.stringify(clean) : null;
}

function parseTags(raw: string | null | undefined): string[] {
  if (!raw) return [];
  try {
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed.map(String) : [];
  } catch {
    return raw.split(',').map((s) => s.trim()).filter(Boolean);
  }
}

export interface FetchLedgerOptions {
  isSpecial?: string;
  type?: string;
  category?: string;
  accountId?: string;
  month?: string; // YYYY-MM
  fromDate?: string; // YYYY-MM-DD
  toDate?: string; // YYYY-MM-DD
  search?: string;
  limit?: number;
  cursor?: string;
}

export async function fetchLedgerData(
  db: ReturnType<typeof getDb>,
  userId: string,
  opts: FetchLedgerOptions = {}
) {
  const limit = Math.min(Math.max(opts.limit ?? 50, 1), 200);
  const currentMonthPrefix = new Date().toISOString().slice(0, 7); // YYYY-MM

  const balanceFilters = [eq(financeTable.userId, userId)];
  if (opts.accountId) {
    balanceFilters.push(eq(financeTable.accountId, opts.accountId));
  }

  const filters = [eq(financeTable.userId, userId)];
  if (opts.isSpecial !== undefined && opts.isSpecial !== 'all') {
    filters.push(eq(financeTable.isSpecial, parseInt(opts.isSpecial, 10)));
  }
  if (opts.type === 'income' || opts.type === 'expense') {
    filters.push(eq(financeTable.type, opts.type));
  }
  if (opts.category) {
    filters.push(eq(financeTable.category, opts.category));
  }
  if (opts.accountId) {
    filters.push(eq(financeTable.accountId, opts.accountId));
  }
  if (opts.month && /^\d{4}-\d{2}$/.test(opts.month)) {
    filters.push(like(financeTable.date, `${opts.month}%`));
  }
  if (opts.fromDate && /^\d{4}-\d{2}-\d{2}$/.test(opts.fromDate)) {
    filters.push(gte(financeTable.date, opts.fromDate));
  }
  if (opts.toDate && /^\d{4}-\d{2}-\d{2}$/.test(opts.toDate)) {
    filters.push(lte(financeTable.date, opts.toDate));
  }
  if (opts.search && opts.search.trim()) {
    const q = `%${opts.search.trim()}%`;
    filters.push(
      or(
        like(financeTable.category, q),
        like(financeTable.payee, q),
        like(financeTable.description, q)
      )!
    );
  }
  if (opts.cursor) {
    filters.push(lt(financeTable.createdAt, opts.cursor));
  }

  // Run combined balance+monthly aggregation and paginated rows in parallel
  const [summaryRows, rawRows] = await Promise.all([
    db
      .select({
        type: financeTable.type,
        isSpecial: financeTable.isSpecial,
        total: sql<number>`SUM(${financeTable.amount})`,
        monthlyTotal: sql<number>`SUM(CASE WHEN ${financeTable.date} LIKE ${currentMonthPrefix + '%'} THEN ${financeTable.amount} ELSE 0 END)`
      })
      .from(financeTable)
      .where(and(...balanceFilters))
      .groupBy(financeTable.type, financeTable.isSpecial),
    db
      .select({
        id: financeTable.id,
        userId: financeTable.userId,
        accountId: financeTable.accountId,
        accountName: accountsTable.name,
        accountColor: accountsTable.color,
        accountIcon: accountsTable.icon,
        transferId: financeTable.transferId,
        type: financeTable.type,
        amount: financeTable.amount,
        category: financeTable.category,
        description: financeTable.description,
        payee: financeTable.payee,
        date: financeTable.date,
        isSpecial: financeTable.isSpecial,
        budgetId: financeTable.budgetId,
        taskId: financeTable.taskId,
        receiptUrl: financeTable.receiptUrl,
        tags: financeTable.tags,
        createdAt: financeTable.createdAt
      })
      .from(financeTable)
      .leftJoin(
        accountsTable,
        and(eq(financeTable.accountId, accountsTable.id), eq(accountsTable.userId, userId))
      )
      .where(and(...filters))
      .orderBy(desc(financeTable.date), desc(financeTable.createdAt))
      .limit(limit + 1)
  ]);

  let regularIncome = 0;
  let regularExpense = 0;
  let specialIncome = 0;
  let specialExpense = 0;
  let monthlyIncome = 0;
  let monthlyExpense = 0;

  for (const row of summaryRows) {
    const amount = Number(row.total || 0);
    const monthly = Number(row.monthlyTotal || 0);
    if (row.type === 'income') {
      monthlyIncome += monthly;
      if (row.isSpecial === 1) specialIncome += amount;
      else regularIncome += amount;
    } else {
      monthlyExpense += monthly;
      if (row.isSpecial === 1) specialExpense += amount;
      else regularExpense += amount;
    }
  }

  const regularBalance = regularIncome - regularExpense;
  const specialBalance = specialIncome - specialExpense;
  const totalBalance = regularBalance + specialBalance;

  const hasMore = rawRows.length > limit;
  const sliced = hasMore ? rawRows.slice(0, limit) : rawRows;
  const transactions = sliced.map((r) => ({
    ...r,
    tags: parseTags(r.tags)
  }));
  const nextCursor = hasMore ? sliced[sliced.length - 1].createdAt : null;

  return {
    transactions,
    nextCursor,
    summary: {
      totalBalance,
      regularBalance,
      regularIncome,
      regularExpense,
      specialBalance,
      specialIncome,
      specialExpense,
      monthlyIncome,
      monthlyExpense,
      netSavingsRate: monthlyIncome > 0 ? Math.round(((monthlyIncome - monthlyExpense) / monthlyIncome) * 100) : 0
    }
  };
}

// ── GET /ledger (Transactions + Real-time Computed Balances) ──────
ledgerRoute.get('/ledger', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);

    const result = await fetchLedgerData(db, userId, {
      isSpecial: c.req.query('isSpecial'),
      type: c.req.query('type'),
      category: c.req.query('category'),
      accountId: c.req.query('accountId'),
      month: c.req.query('month'),
      fromDate: c.req.query('fromDate'),
      toDate: c.req.query('toDate'),
      search: c.req.query('search'),
      limit: parseInt(c.req.query('limit') || '50', 10),
      cursor: c.req.query('cursor')
    });

    return jsonOk(c, result);
  } catch (error: any) {
    console.error('Fetch ledger error:', error);
    return jsonError(c, error?.message || 'Failed to fetch financial ledger', 'LEDGER_ERROR', 500);
  }
});

// ── Handler: Create Income/Expense Entry ────────────────────────────
const handleCreateTransaction = async (c: any) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createTransactionSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid transaction data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    let linkedAccount: typeof accountsTable.$inferSelect | undefined;

    if (parsed.data.accountId) {
      linkedAccount = await assertOwnedAccount(db, userId, parsed.data.accountId);
      if (!linkedAccount) {
        return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
      }
    }

    if (parsed.data.budgetId) {
      const ownedBudget = await assertOwnedBudget(db, userId, parsed.data.budgetId);
      if (!ownedBudget) {
        return jsonError(c, 'Budget not found', 'NOT_FOUND', 404);
      }
    }

    const id = `fin_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const todayStr = new Date().toISOString().slice(0, 10);
    const serializedTags = serializeTags(parsed.data.tags);

    const newEntry = {
      id,
      userId,
      accountId: parsed.data.accountId || null,
      type: parsed.data.type,
      amount: parsed.data.amount,
      category: parsed.data.category,
      description: parsed.data.description || null,
      payee: parsed.data.payee || null,
      receiptUrl: parsed.data.receiptUrl || null,
      tags: serializedTags,
      date: parsed.data.date || todayStr,
      isSpecial: parsed.data.isSpecial ?? 0,
      budgetId: parsed.data.budgetId || null
    };

    const batchOperations: [any, ...any[]] = [
      db.insert(financeTable).values(newEntry)
    ];

    if (parsed.data.accountId && linkedAccount) {
      const balanceDelta =
        linkedAccount.type === 'credit_card'
          ? parsed.data.type === 'expense'
            ? parsed.data.amount
            : -parsed.data.amount
          : parsed.data.type === 'income'
            ? parsed.data.amount
            : -parsed.data.amount;

      batchOperations.push(
        db
          .update(accountsTable)
          .set({
            currentBalance: sql`${accountsTable.currentBalance} + ${balanceDelta}`
          })
          .where(and(eq(accountsTable.id, parsed.data.accountId), eq(accountsTable.userId, userId)))
      );
    }

    if (parsed.data.budgetId && parsed.data.type === 'expense') {
      batchOperations.push(
        db
          .update(budgetsTable)
          .set({
            currentAmount: sql`${budgetsTable.currentAmount} + ${parsed.data.amount}`
          })
          .where(and(eq(budgetsTable.id, parsed.data.budgetId), eq(budgetsTable.userId, userId)))
      );
    }

    await db.batch(batchOperations);

    const transactionWithAccount = {
      ...newEntry,
      tags: parseTags(serializedTags),
      accountName: linkedAccount?.name || null,
      accountColor: linkedAccount?.color || null,
      accountIcon: linkedAccount?.icon || null
    };

    return jsonOk(c, { transaction: transactionWithAccount, message: 'Transaction recorded successfully' }, 201);
  } catch (error: any) {
    console.error('Create transaction error:', error);
    return jsonError(c, error?.message || 'Failed to record transaction', 'TRANSACTION_ERROR', 500);
  }
};

ledgerRoute.post('/transactions', handleCreateTransaction);
ledgerRoute.post('/ledger', handleCreateTransaction);

// ── Handler: Update Entry ───────────────────────────────────────────
const handleUpdateTransaction = async (c: any) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateTransactionSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid updates', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const existing = await db
      .select()
      .from(financeTable)
      .where(and(eq(financeTable.id, id), eq(financeTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Transaction not found', 'NOT_FOUND', 404);
    }

    if (parsed.data.budgetId) {
      const ownedBudget = await assertOwnedBudget(db, userId, parsed.data.budgetId);
      if (!ownedBudget) {
        return jsonError(c, 'Budget not found', 'NOT_FOUND', 404);
      }
    }

    const batchOperations: any[] = [];

    if (existing.accountId) {
      const oldAcc = await db
        .select({ type: accountsTable.type })
        .from(accountsTable)
        .where(and(eq(accountsTable.id, existing.accountId), eq(accountsTable.userId, userId)))
        .get();

      if (oldAcc) {
        const oldRevertDelta =
          oldAcc.type === 'credit_card'
            ? existing.type === 'expense'
              ? -existing.amount
              : existing.amount
            : existing.type === 'income'
              ? -existing.amount
              : existing.amount;

        batchOperations.push(
          db
            .update(accountsTable)
            .set({
              currentBalance: sql`${accountsTable.currentBalance} + ${oldRevertDelta}`
            })
            .where(and(eq(accountsTable.id, existing.accountId), eq(accountsTable.userId, userId)))
        );
      }
    }

    const finalAccountId = parsed.data.accountId !== undefined ? parsed.data.accountId : existing.accountId;
    const finalType = parsed.data.type !== undefined ? parsed.data.type : existing.type;
    const finalAmount = parsed.data.amount !== undefined ? parsed.data.amount : existing.amount;

    if (finalAccountId) {
      const newAcc = await db
        .select()
        .from(accountsTable)
        .where(and(eq(accountsTable.id, finalAccountId), eq(accountsTable.userId, userId)))
        .get();

      if (!newAcc) {
        return jsonError(c, 'Target account not found', 'NOT_FOUND', 404);
      }

      const newDelta =
        newAcc.type === 'credit_card'
          ? finalType === 'expense'
            ? finalAmount
            : -finalAmount
          : finalType === 'income'
            ? finalAmount
            : -finalAmount;

      batchOperations.push(
        db
          .update(accountsTable)
          .set({
            currentBalance: sql`${accountsTable.currentBalance} + ${newDelta}`
          })
          .where(and(eq(accountsTable.id, finalAccountId), eq(accountsTable.userId, userId)))
      );
    }

    const updates: Partial<typeof financeTable.$inferInsert> = {};
    if (parsed.data.type) updates.type = parsed.data.type;
    if (parsed.data.amount !== undefined) updates.amount = parsed.data.amount;
    if (parsed.data.category) updates.category = parsed.data.category;
    if (parsed.data.description !== undefined) updates.description = parsed.data.description;
    if (parsed.data.payee !== undefined) updates.payee = parsed.data.payee;
    if (parsed.data.receiptUrl !== undefined) updates.receiptUrl = parsed.data.receiptUrl;
    if (parsed.data.tags !== undefined) updates.tags = serializeTags(parsed.data.tags);
    if (parsed.data.accountId !== undefined) updates.accountId = parsed.data.accountId;
    if (parsed.data.date) updates.date = parsed.data.date;
    if (parsed.data.isSpecial !== undefined) updates.isSpecial = parsed.data.isSpecial;
    if (parsed.data.budgetId !== undefined) updates.budgetId = parsed.data.budgetId;

    if (Object.keys(updates).length > 0) {
      batchOperations.push(
        db.update(financeTable).set(updates).where(and(eq(financeTable.id, id), eq(financeTable.userId, userId)))
      );
    }

    if (batchOperations.length > 0) {
      await (db.batch as any)(batchOperations);
    }

    const updated = await db
      .select({
        id: financeTable.id,
        userId: financeTable.userId,
        accountId: financeTable.accountId,
        accountName: accountsTable.name,
        accountColor: accountsTable.color,
        accountIcon: accountsTable.icon,
        transferId: financeTable.transferId,
        type: financeTable.type,
        amount: financeTable.amount,
        category: financeTable.category,
        description: financeTable.description,
        payee: financeTable.payee,
        date: financeTable.date,
        isSpecial: financeTable.isSpecial,
        budgetId: financeTable.budgetId,
        taskId: financeTable.taskId,
        receiptUrl: financeTable.receiptUrl,
        tags: financeTable.tags,
        createdAt: financeTable.createdAt
      })
      .from(financeTable)
      .leftJoin(
        accountsTable,
        and(eq(financeTable.accountId, accountsTable.id), eq(accountsTable.userId, userId))
      )
      .where(and(eq(financeTable.id, id), eq(financeTable.userId, userId)))
      .get();

    return jsonOk(c, {
      transaction: updated ? { ...updated, tags: parseTags(updated.tags) } : null,
      message: 'Transaction updated'
    });
  } catch (error: any) {
    console.error('Update transaction error:', error);
    return jsonError(c, error?.message || 'Failed to update transaction', 'UPDATE_ERROR', 500);
  }
};

ledgerRoute.put('/transactions/:id', handleUpdateTransaction);
ledgerRoute.put('/ledger/:id', handleUpdateTransaction);

// ── Handler: Delete Entry ───────────────────────────────────────────
const handleDeleteTransaction = async (c: any) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(financeTable)
      .where(and(eq(financeTable.id, id), eq(financeTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Transaction not found', 'NOT_FOUND', 404);
    }

    const batchOperations: [any, ...any[]] = [
      db.delete(financeTable).where(and(eq(financeTable.id, id), eq(financeTable.userId, userId)))
    ];

    if (existing.accountId) {
      const acc = await db
        .select({ type: accountsTable.type })
        .from(accountsTable)
        .where(and(eq(accountsTable.id, existing.accountId), eq(accountsTable.userId, userId)))
        .get();

      if (acc) {
        const revertDelta =
          acc.type === 'credit_card'
            ? existing.type === 'expense'
              ? -existing.amount
              : existing.amount
            : existing.type === 'income'
              ? -existing.amount
              : existing.amount;

        batchOperations.push(
          db
            .update(accountsTable)
            .set({
              currentBalance: sql`${accountsTable.currentBalance} + ${revertDelta}`
            })
            .where(and(eq(accountsTable.id, existing.accountId), eq(accountsTable.userId, userId)))
        );
      }
    }

    await db.batch(batchOperations);

    return jsonOk(c, { message: 'Transaction deleted successfully' });
  } catch (error: any) {
    console.error('Delete transaction error:', error);
    return jsonError(c, error?.message || 'Failed to delete transaction', 'DELETE_ERROR', 500);
  }
};

ledgerRoute.delete('/transactions/:id', handleDeleteTransaction);
ledgerRoute.delete('/ledger/:id', handleDeleteTransaction);

// ── Handler: Rename Category Across Ledger, Budgets & Bills ─────────
const renameCategorySchema = z.object({
  oldName: z.string().trim().min(1, 'Original category name is required'),
  newName: z.string().trim().min(1, 'New category name is required')
});

ledgerRoute.post('/categories/rename', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = renameCategorySchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid category rename payload', 'VALIDATION_ERROR', 400);
    }

    const { oldName, newName } = parsed.data;
    if (oldName === newName) {
      return jsonOk(c, { message: 'Category name unchanged' });
    }

    const db = getDb(c.env);
    await db.batch([
      db
        .update(financeTable)
        .set({ category: newName })
        .where(and(eq(financeTable.userId, userId), eq(financeTable.category, oldName))),
      db
        .update(budgetsTable)
        .set({ category: newName })
        .where(and(eq(budgetsTable.userId, userId), eq(budgetsTable.category, oldName))),
      db
        .update(billsTable)
        .set({ category: newName })
        .where(and(eq(billsTable.userId, userId), eq(billsTable.category, oldName)))
    ]);

    return jsonOk(c, { message: 'Category renamed successfully', oldName, newName });
  } catch (error: any) {
    console.error('Rename category error:', error);
    return jsonError(c, error?.message || 'Failed to rename category', 'CATEGORY_RENAME_ERROR', 500);
  }
});
