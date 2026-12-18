import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, desc, sql } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { budgetsTable, savingsTransactionsTable, financeTable, accountsTable } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { assertOwnedAccount } from '../_core/ownership';
import type { Env, AppVariables } from '../types';

export const savingsRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

savingsRoute.use('*', authMiddleware);

const createSavingsSchema = z.object({
  name: z.string().trim().min(1, 'Savings pot name is required'),
  targetAmount: z.number().positive('Target amount must be greater than zero'),
  category: z.string().trim().optional().default('Savings'),
  deadlineDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Deadline date must be YYYY-MM-DD').optional().nullable(),
  isSpecial: z.number().int().min(0).max(1).optional().default(0)
});

const depositWithdrawSchema = z.object({
  amount: z.number().positive('Amount must be greater than zero'),
  description: z.string().trim().optional(),
  accountId: z.string().trim().optional().nullable(),
  logToLedger: z.boolean().optional().default(false)
});

export async function fetchSavingsData(db: ReturnType<typeof getDb>, userId: string) {
  const [pots, allTransactions] = await Promise.all([
    db
      .select()
      .from(budgetsTable)
      .where(and(eq(budgetsTable.userId, userId), eq(budgetsTable.type, 'savings')))
      .orderBy(desc(budgetsTable.createdAt)),
    db
      .select()
      .from(savingsTransactionsTable)
      .where(eq(savingsTransactionsTable.userId, userId))
      .orderBy(desc(savingsTransactionsTable.date), desc(savingsTransactionsTable.createdAt))
  ]);

  const txMap = new Map<string, typeof allTransactions>();
  for (const tx of allTransactions) {
    const list = txMap.get(tx.savingsId);
    if (list) {
      list.push(tx);
    } else {
      txMap.set(tx.savingsId, [tx]);
    }
  }

  const enhancedPots = pots.map((pot) => {
    const currentAmount = Number(pot.currentAmount || 0);
    const targetAmount = Number(pot.targetAmount || 0);
    const progressPercentage = targetAmount > 0 ? Math.min(Math.round((currentAmount / targetAmount) * 100), 100) : 0;
    const remainingTarget = Math.max(0, targetAmount - currentAmount);

    return {
      ...pot,
      currentAmount,
      targetAmount,
      progressPercentage,
      remainingTarget,
      transactions: txMap.get(pot.id) || []
    };
  });

  const totalSaved = enhancedPots.reduce((acc, p) => acc + p.currentAmount, 0);
  const totalTarget = enhancedPots.reduce((acc, p) => acc + p.targetAmount, 0);
  const totalRemaining = Math.max(0, totalTarget - totalSaved);
  const overallProgress = totalTarget > 0 ? Math.round((totalSaved / totalTarget) * 100) : 0;

  return {
    savings: enhancedPots,
    summary: {
      totalSaved,
      totalTarget,
      totalRemaining,
      overallProgress,
      activePotsCount: enhancedPots.length
    }
  };
}

// ── GET /savings ──────────────────────────────────────────────────
savingsRoute.get('/savings', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);
    const result = await fetchSavingsData(db, userId);
    return jsonOk(c, result);
  } catch (error: any) {
    console.error('Fetch savings error:', error);
    return jsonError(c, error?.message || 'Failed to fetch savings pots', 'SAVINGS_ERROR', 500);
  }
});

// ── POST /savings ─────────────────────────────────────────────────
savingsRoute.post('/savings', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createSavingsSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid savings pot data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const id = `svg_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const todayStr = new Date().toISOString().slice(0, 10);

    const newPot = {
      id,
      userId,
      name: parsed.data.name,
      type: 'savings',
      targetAmount: parsed.data.targetAmount,
      currentAmount: 0,
      category: parsed.data.category || 'Savings',
      period: null,
      startDate: todayStr,
      deadlineDate: parsed.data.deadlineDate || null,
      isSpecial: parsed.data.isSpecial ?? 0
    };

    await db.insert(budgetsTable).values(newPot);

    return jsonOk(c, { pot: newPot, message: 'Savings pot created successfully' }, 201);
  } catch (error: any) {
    console.error('Create savings error:', error);
    return jsonError(c, error?.message || 'Failed to create savings pot', 'SAVINGS_ERROR', 500);
  }
});

// ── POST /savings/:id/deposit ─────────────────────────────────────
savingsRoute.post('/savings/:id/deposit', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = depositWithdrawSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid deposit data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const pot = await db
      .select()
      .from(budgetsTable)
      .where(and(eq(budgetsTable.id, id), eq(budgetsTable.userId, userId), eq(budgetsTable.type, 'savings')))
      .get();

    if (!pot) {
      return jsonError(c, 'Savings pot not found', 'NOT_FOUND', 404);
    }

    // Atomically update pot, insert savings tx, and optionally insert ledger tx / adjust account
    const txId = `stx_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const today = new Date().toISOString().slice(0, 10);
    const accId = parsed.data.accountId || null;
    if (accId) {
      const ownedAcc = await assertOwnedAccount(db, userId, accId);
      if (!ownedAcc) {
        return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
      }
    }
    const txRecord = {
      id: txId,
      savingsId: id,
      userId,
      accountId: accId,
      type: 'deposit',
      amount: parsed.data.amount,
      description: parsed.data.description || 'Deposit to savings',
      date: today
    };

    const batchOperations: [any, ...any[]] = [
      db
        .update(budgetsTable)
        .set({
          currentAmount: sql`${budgetsTable.currentAmount} + ${parsed.data.amount}`
        })
        .where(and(eq(budgetsTable.id, id), eq(budgetsTable.userId, userId))),
      db.insert(savingsTransactionsTable).values(txRecord)
    ];

    let ledgerTx = null;
    if (parsed.data.logToLedger) {
      const ledgerId = `fin_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
      ledgerTx = {
        id: ledgerId,
        userId,
        accountId: accId,
        type: 'expense' as const,
        amount: parsed.data.amount,
        category: pot.category || 'Savings',
        payee: pot.name,
        description: `Savings Deposit: ${pot.name}${parsed.data.description ? ` - ${parsed.data.description}` : ''}`,
        date: today,
        isSpecial: pot.isSpecial ?? 0,
        budgetId: pot.id
      };
      batchOperations.push(db.insert(financeTable).values(ledgerTx));
    }

    if (accId) {
      batchOperations.push(
        db
          .update(accountsTable)
          .set({ currentBalance: sql`${accountsTable.currentBalance} - ${parsed.data.amount}` })
          .where(and(eq(accountsTable.id, accId), eq(accountsTable.userId, userId)))
      );
    }

    await db.batch(batchOperations);

    const updatedPot = {
      ...pot,
      currentAmount: Number(pot.currentAmount || 0) + parsed.data.amount
    };

    return jsonOk(c, {
      pot: updatedPot,
      transaction: txRecord,
      ledgerTransaction: ledgerTx,
      message: 'Deposit recorded successfully'
    });
  } catch (error: any) {
    console.error('Deposit error:', error);
    return jsonError(c, error?.message || 'Failed to record deposit', 'DEPOSIT_ERROR', 500);
  }
});

// ── POST /savings/:id/withdraw ────────────────────────────────────
savingsRoute.post('/savings/:id/withdraw', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = depositWithdrawSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid withdrawal data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const pot = await db
      .select()
      .from(budgetsTable)
      .where(and(eq(budgetsTable.id, id), eq(budgetsTable.userId, userId), eq(budgetsTable.type, 'savings')))
      .get();

    if (!pot) {
      return jsonError(c, 'Savings pot not found', 'NOT_FOUND', 404);
    }

    if ((pot.currentAmount || 0) < parsed.data.amount) {
      return jsonError(c, 'Withdrawal amount exceeds available savings pot balance', 'INSUFFICIENT_FUNDS', 400);
    }

    // Atomically decrement pot, insert savings tx, and optionally insert ledger tx / credit account
    const txId = `stx_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const today = new Date().toISOString().slice(0, 10);
    const accId = parsed.data.accountId || null;
    if (accId) {
      const ownedAcc = await assertOwnedAccount(db, userId, accId);
      if (!ownedAcc) {
        return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
      }
    }
    const txRecord = {
      id: txId,
      savingsId: id,
      userId,
      accountId: accId,
      type: 'withdraw',
      amount: parsed.data.amount,
      description: parsed.data.description || 'Withdrawal from savings',
      date: today
    };

    const batchOperations: [any, ...any[]] = [
      db
        .update(budgetsTable)
        .set({
          currentAmount: sql`MAX(0, ${budgetsTable.currentAmount} - ${parsed.data.amount})`
        })
        .where(and(eq(budgetsTable.id, id), eq(budgetsTable.userId, userId))),
      db.insert(savingsTransactionsTable).values(txRecord)
    ];

    let ledgerTx = null;
    if (parsed.data.logToLedger) {
      const ledgerId = `fin_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
      ledgerTx = {
        id: ledgerId,
        userId,
        accountId: accId,
        type: 'income' as const,
        amount: parsed.data.amount,
        category: pot.category || 'Savings',
        payee: pot.name,
        description: `Savings Withdrawal: ${pot.name}${parsed.data.description ? ` - ${parsed.data.description}` : ''}`,
        date: today,
        isSpecial: pot.isSpecial ?? 0,
        budgetId: pot.id
      };
      batchOperations.push(db.insert(financeTable).values(ledgerTx));
    }

    if (accId) {
      batchOperations.push(
        db
          .update(accountsTable)
          .set({ currentBalance: sql`${accountsTable.currentBalance} + ${parsed.data.amount}` })
          .where(and(eq(accountsTable.id, accId), eq(accountsTable.userId, userId)))
      );
    }

    await db.batch(batchOperations);

    const updatedPot = {
      ...pot,
      currentAmount: Math.max(0, Number(pot.currentAmount || 0) - parsed.data.amount)
    };

    return jsonOk(c, {
      pot: updatedPot,
      transaction: txRecord,
      ledgerTransaction: ledgerTx,
      message: 'Withdrawal recorded successfully'
    });
  } catch (error: any) {
    console.error('Withdrawal error:', error);
    return jsonError(c, error?.message || 'Failed to record withdrawal', 'WITHDRAWAL_ERROR', 500);
  }
});

// ── PUT /savings/:id ──────────────────────────────────────────────
const updateSavingsSchema = createSavingsSchema.partial();

savingsRoute.put('/savings/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateSavingsSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid savings pot updates', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const pot = await db
      .select()
      .from(budgetsTable)
      .where(and(eq(budgetsTable.id, id), eq(budgetsTable.userId, userId), eq(budgetsTable.type, 'savings')))
      .get();

    if (!pot) {
      return jsonError(c, 'Savings pot not found', 'NOT_FOUND', 404);
    }

    const updates: Partial<typeof budgetsTable.$inferInsert> = {};
    if (parsed.data.name !== undefined) updates.name = parsed.data.name;
    if (parsed.data.targetAmount !== undefined) updates.targetAmount = parsed.data.targetAmount;
    if (parsed.data.category !== undefined) updates.category = parsed.data.category;
    if (parsed.data.deadlineDate !== undefined) updates.deadlineDate = parsed.data.deadlineDate;
    if (parsed.data.isSpecial !== undefined) updates.isSpecial = parsed.data.isSpecial;

    let updatedPot = pot;
    if (Object.keys(updates).length > 0) {
      const row = await db
        .update(budgetsTable)
        .set(updates)
        .where(and(eq(budgetsTable.id, id), eq(budgetsTable.userId, userId)))
        .returning()
        .get();
      if (row) updatedPot = row;
    }

    return jsonOk(c, { pot: updatedPot, message: 'Savings pot updated successfully' });
  } catch (error: any) {
    console.error('Update savings error:', error);
    return jsonError(c, error?.message || 'Failed to update savings pot', 'UPDATE_ERROR', 500);
  }
});

// ── DELETE /savings/:id ───────────────────────────────────────────
savingsRoute.delete('/savings/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const pot = await db
      .select()
      .from(budgetsTable)
      .where(and(eq(budgetsTable.id, id), eq(budgetsTable.userId, userId), eq(budgetsTable.type, 'savings')))
      .get();

    if (!pot) {
      return jsonError(c, 'Savings pot not found', 'NOT_FOUND', 404);
    }

    await db.batch([
      db
        .delete(savingsTransactionsTable)
        .where(and(eq(savingsTransactionsTable.savingsId, id), eq(savingsTransactionsTable.userId, userId))),
      db.delete(budgetsTable).where(and(eq(budgetsTable.id, id), eq(budgetsTable.userId, userId)))
    ]);

    return jsonOk(c, { message: 'Savings pot deleted successfully' });
  } catch (error: any) {
    console.error('Delete savings error:', error);
    return jsonError(c, error?.message || 'Failed to delete savings pot', 'DELETE_ERROR', 500);
  }
});
