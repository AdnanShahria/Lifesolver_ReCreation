import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, desc, sql } from 'drizzle-orm';
import { getDb } from '../_core/db';
import {
  billsTable,
  billPaymentsTable,
  financeTable,
  accountsTable
} from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { assertOwnedAccount } from '../_core/ownership';
import type { Env, AppVariables } from '../types';

export const billsRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

billsRoute.use('*', authMiddleware);

const priceRevisionSchema = z.object({
  date: z.string(),
  amount: z.number(),
  note: z.string().optional()
});

const createBillSchema = z.object({
  name: z.string().trim().min(1, 'Bill name is required'),
  amount: z.number().positive('Bill amount must be greater than zero'),
  baseAmount: z.number().min(0).optional().nullable(),
  discountAmount: z.number().min(0).optional().default(0),
  accountId: z.string().trim().optional().nullable(),
  category: z.string().trim().optional().default('Subscriptions & Software'),
  recurrencePeriod: z.enum(['monthly', 'yearly', 'weekly']).optional().default('monthly'),
  dueDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Due date must be YYYY-MM-DD'),
  startedAt: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional().nullable(),
  durationMonths: z.number().int().min(1).max(360).optional().default(12),
  reminderDays: z.number().int().min(0).max(90).optional().default(3),
  autoPay: z.union([z.boolean(), z.number().int().min(0).max(1)]).optional().default(0),
  notes: z.string().trim().optional().nullable(),
  priceHistory: z.union([z.array(priceRevisionSchema), z.string()]).optional().nullable()
});

const updateBillSchema = createBillSchema.partial().extend({
  status: z.enum(['paid', 'unpaid', 'overdue']).optional()
});

function parsePriceHistory(raw: string | null | undefined) {
  if (!raw) return [];
  try {
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

function serializePriceHistory(val: unknown): string | null {
  if (!val) return null;
  if (typeof val === 'string') return val;
  if (Array.isArray(val)) return JSON.stringify(val);
  return null;
}

export async function fetchBillsData(db: ReturnType<typeof getDb>, userId: string) {
  const [bills, payments] = await Promise.all([
    db
      .select()
      .from(billsTable)
      .where(eq(billsTable.userId, userId))
      .orderBy(desc(billsTable.dueDate)),
    db
      .select()
      .from(billPaymentsTable)
      .where(eq(billPaymentsTable.userId, userId))
      .orderBy(desc(billPaymentsTable.paidDate), desc(billPaymentsTable.createdAt))
  ]);

  const paymentsMap = new Map<string, typeof payments>();
  for (const p of payments) {
    const arr = paymentsMap.get(p.billId);
    if (arr) arr.push(p);
    else paymentsMap.set(p.billId, [p]);
  }

  const today = new Date();
  today.setHours(0, 0, 0, 0);

  const enhancedBills = bills.map((bill) => {
    const due = new Date(bill.dueDate);
    due.setHours(0, 0, 0, 0);
    const diffTime = due.getTime() - today.getTime();
    const daysRemaining = Math.ceil(diffTime / (1000 * 60 * 60 * 24));
    const isOverdue = bill.status !== 'paid' && daysRemaining < 0;
    const computedStatus = isOverdue ? 'overdue' : (bill.status || 'unpaid');

    return {
      ...bill,
      priceHistory: parsePriceHistory(bill.priceHistory),
      monthlyPayments: paymentsMap.get(bill.id) || [],
      daysRemaining,
      isOverdue,
      computedStatus
    };
  });

  const totalBills = enhancedBills.length;
  const totalAmount = enhancedBills.reduce((acc, b) => acc + Number(b.amount || 0), 0);
  const paidAmount = enhancedBills
    .filter((b) => b.status === 'paid')
    .reduce((acc, b) => acc + Number(b.amount || 0), 0);
  const unpaidAmount = enhancedBills
    .filter((b) => b.status !== 'paid')
    .reduce((acc, b) => acc + Number(b.amount || 0), 0);
  const overdueCount = enhancedBills.filter((b) => b.isOverdue).length;

  return {
    bills: enhancedBills,
    summary: {
      totalBills,
      totalAmount,
      paidAmount,
      unpaidAmount,
      overdueCount
    }
  };
}

// ── GET /bills ────────────────────────────────────────────────────
billsRoute.get('/bills', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);
    const result = await fetchBillsData(db, userId);
    return jsonOk(c, result);
  } catch (error: any) {
    console.error('Fetch bills error:', error);
    return jsonError(c, error?.message || 'Failed to fetch bills', 'BILLS_ERROR', 500);
  }
});

// ── POST /bills ───────────────────────────────────────────────────
billsRoute.post('/bills', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createBillSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid bill data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    if (parsed.data.accountId) {
      const ownedAcc = await assertOwnedAccount(db, userId, parsed.data.accountId);
      if (!ownedAcc) {
        return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
      }
    }
    const id = `bil_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const autoPayVal = typeof parsed.data.autoPay === 'boolean'
      ? (parsed.data.autoPay ? 1 : 0)
      : parsed.data.autoPay;

    const newBill = {
      id,
      userId,
      accountId: parsed.data.accountId || null,
      name: parsed.data.name,
      amount: parsed.data.amount,
      baseAmount: parsed.data.baseAmount ?? parsed.data.amount,
      discountAmount: parsed.data.discountAmount ?? 0,
      category: parsed.data.category || 'Subscriptions & Software',
      recurrencePeriod: parsed.data.recurrencePeriod || 'monthly',
      dueDate: parsed.data.dueDate,
      startedAt: parsed.data.startedAt || new Date().toISOString().slice(0, 10),
      durationMonths: parsed.data.durationMonths ?? 12,
      reminderDays: parsed.data.reminderDays ?? 3,
      autoPay: autoPayVal,
      status: 'unpaid',
      notes: parsed.data.notes || null,
      priceHistory: serializePriceHistory(parsed.data.priceHistory)
    };

    await db.insert(billsTable).values(newBill);

    return jsonOk(
      c,
      {
        bill: {
          ...newBill,
          priceHistory: parsePriceHistory(newBill.priceHistory),
          monthlyPayments: []
        },
        message: 'Bill created successfully'
      },
      201
    );
  } catch (error: any) {
    console.error('Create bill error:', error);
    return jsonError(c, error?.message || 'Failed to create bill', 'BILLS_ERROR', 500);
  }
});

// ── POST /bills/:id/pay ───────────────────────────────────────────
billsRoute.post('/bills/:id/pay', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const bill = await db
      .select()
      .from(billsTable)
      .where(and(eq(billsTable.id, id), eq(billsTable.userId, userId)))
      .get();

    if (!bill) {
      return jsonError(c, 'Bill not found', 'NOT_FOUND', 404);
    }

    const rawBody = await c.req.json().catch(() => ({} as Record<string, unknown>));
    const customAmount =
      typeof rawBody?.amount === 'number' && Number.isFinite(rawBody.amount) && rawBody.amount > 0
        ? rawBody.amount
        : bill.amount;
    const customDate =
      typeof rawBody?.date === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(rawBody.date)
        ? rawBody.date
        : new Date().toISOString().slice(0, 10);
    const customNote = typeof rawBody?.note === 'string' && rawBody.note.trim() ? rawBody.note.trim() : '';
    const discountApplied =
      typeof rawBody?.discountApplied === 'number' && Number.isFinite(rawBody.discountApplied) && rawBody.discountApplied >= 0
        ? rawBody.discountApplied
        : Number(bill.discountAmount || 0);
    const monthKey =
      typeof rawBody?.monthKey === 'string' && /^\d{4}-\d{2}$/.test(rawBody.monthKey)
        ? rawBody.monthKey
        : customDate.slice(0, 7);
    const monthLabel =
      typeof rawBody?.monthLabel === 'string' && rawBody.monthLabel.trim()
        ? rawBody.monthLabel.trim()
        : new Date(`${monthKey}-01T00:00:00Z`).toLocaleDateString('en-US', {
            month: 'short',
            year: 'numeric',
            timeZone: 'UTC'
          });
    const payAccountId =
      typeof rawBody?.accountId === 'string' && rawBody.accountId.trim()
        ? rawBody.accountId.trim()
        : bill.accountId || null;

    let payAcc: typeof accountsTable.$inferSelect | undefined;
    if (payAccountId) {
      payAcc = await assertOwnedAccount(db, userId, payAccountId);
      if (!payAcc) {
        return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
      }
    }

    const txId = `fin_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const paymentId = `bpy_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;

    const newTx = {
      id: txId,
      userId,
      accountId: payAccountId,
      type: 'expense' as const,
      amount: customAmount,
      category: bill.category || 'Utilities & Bills',
      payee: bill.name,
      description: customNote ? `Bill Payment: ${bill.name} (${customNote})` : `Bill Payment: ${bill.name}`,
      date: customDate,
      isSpecial: 0,
      budgetId: null,
      taskId: null
    };

    const paymentRow = {
      id: paymentId,
      billId: bill.id,
      userId,
      accountId: payAccountId,
      transactionId: txId,
      monthKey,
      monthLabel,
      paidDate: customDate,
      amountPaid: customAmount,
      discountApplied,
      note: customNote || null
    };

    const batchOps: [any, ...any[]] = [
      db
        .update(billsTable)
        .set({ status: 'paid' })
        .where(and(eq(billsTable.id, id), eq(billsTable.userId, userId))),
      db.insert(financeTable).values(newTx),
      db.insert(billPaymentsTable).values(paymentRow)
    ];

    if (payAccountId && payAcc) {
      const delta = payAcc.type === 'credit_card' ? customAmount : -customAmount;
      batchOps.push(
        db
          .update(accountsTable)
          .set({ currentBalance: sql`${accountsTable.currentBalance} + ${delta}` })
          .where(and(eq(accountsTable.id, payAccountId), eq(accountsTable.userId, userId)))
      );
    }

    await db.batch(batchOps);

    return jsonOk(c, {
      bill: { ...bill, status: 'paid' },
      payment: paymentRow,
      transaction: newTx,
      message: 'Bill marked as paid and logged to ledger'
    });
  } catch (error: any) {
    console.error('Pay bill error:', error);
    return jsonError(c, error?.message || 'Failed to record bill payment', 'BILLS_ERROR', 500);
  }
});

// ── PUT /bills/:id ────────────────────────────────────────────────
billsRoute.put('/bills/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateBillSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid bill updates', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const bill = await db
      .select()
      .from(billsTable)
      .where(and(eq(billsTable.id, id), eq(billsTable.userId, userId)))
      .get();

    if (!bill) {
      return jsonError(c, 'Bill not found', 'NOT_FOUND', 404);
    }

    if (parsed.data.accountId) {
      const ownedAcc = await assertOwnedAccount(db, userId, parsed.data.accountId);
      if (!ownedAcc) {
        return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
      }
    }

    const updates: Partial<typeof billsTable.$inferInsert> = {};
    if (parsed.data.name !== undefined) updates.name = parsed.data.name;
    if (parsed.data.amount !== undefined) updates.amount = parsed.data.amount;
    if (parsed.data.baseAmount !== undefined) updates.baseAmount = parsed.data.baseAmount;
    if (parsed.data.discountAmount !== undefined) updates.discountAmount = parsed.data.discountAmount;
    if (parsed.data.accountId !== undefined) updates.accountId = parsed.data.accountId;
    if (parsed.data.category !== undefined) updates.category = parsed.data.category;
    if (parsed.data.recurrencePeriod !== undefined) updates.recurrencePeriod = parsed.data.recurrencePeriod;
    if (parsed.data.dueDate !== undefined) updates.dueDate = parsed.data.dueDate;
    if (parsed.data.startedAt !== undefined) updates.startedAt = parsed.data.startedAt;
    if (parsed.data.durationMonths !== undefined) updates.durationMonths = parsed.data.durationMonths;
    if (parsed.data.reminderDays !== undefined) updates.reminderDays = parsed.data.reminderDays;
    if (parsed.data.notes !== undefined) updates.notes = parsed.data.notes;
    if (parsed.data.priceHistory !== undefined) updates.priceHistory = serializePriceHistory(parsed.data.priceHistory);
    if (parsed.data.autoPay !== undefined) {
      updates.autoPay = typeof parsed.data.autoPay === 'boolean'
        ? (parsed.data.autoPay ? 1 : 0)
        : parsed.data.autoPay;
    }
    if (parsed.data.status !== undefined) updates.status = parsed.data.status;

    let updatedBill = bill;
    if (Object.keys(updates).length > 0) {
      const row = await db
        .update(billsTable)
        .set(updates)
        .where(and(eq(billsTable.id, id), eq(billsTable.userId, userId)))
        .returning()
        .get();
      if (row) updatedBill = row;
    }

    return jsonOk(c, {
      bill: updatedBill
        ? { ...updatedBill, priceHistory: parsePriceHistory(updatedBill.priceHistory) }
        : null,
      message: 'Bill updated successfully'
    });
  } catch (error: any) {
    console.error('Update bill error:', error);
    return jsonError(c, error?.message || 'Failed to update bill', 'BILLS_ERROR', 500);
  }
});

// ── DELETE /bills/:id ─────────────────────────────────────────────
billsRoute.delete('/bills/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const bill = await db
      .select()
      .from(billsTable)
      .where(and(eq(billsTable.id, id), eq(billsTable.userId, userId)))
      .get();

    if (!bill) {
      return jsonError(c, 'Bill not found', 'NOT_FOUND', 404);
    }

    await db.delete(billsTable).where(and(eq(billsTable.id, id), eq(billsTable.userId, userId)));

    return jsonOk(c, { message: 'Bill deleted successfully' });
  } catch (error: any) {
    console.error('Delete bill error:', error);
    return jsonError(c, error?.message || 'Failed to delete bill', 'BILLS_ERROR', 500);
  }
});
