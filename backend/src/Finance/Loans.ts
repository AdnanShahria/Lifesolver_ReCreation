import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, desc, sql } from 'drizzle-orm';
import { getDb } from '../_core/db';
import {
  loansTable,
  loanRepaymentsTable,
  financeTable,
  accountsTable
} from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { assertOwnedAccount } from '../_core/ownership';
import type { Env, AppVariables } from '../types';

export const loansRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

loansRoute.use('*', authMiddleware);

const createLoanSchema = z.object({
  type: z.enum(['given', 'taken']),
  personName: z.string().trim().min(1, 'Person name is required'),
  contactInfo: z.string().trim().optional().nullable(),
  principalAmount: z.number().positive('Principal amount must be greater than zero'),
  interestRate: z.number().min(0).optional().default(0),
  accountId: z.string().trim().optional().nullable(),
  installmentSchedule: z.enum(['one_time', 'weekly', 'monthly']).optional().default('one_time'),
  priority: z.enum(['normal', 'urgent']).optional().default('normal'),
  dueDate: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Due date must be YYYY-MM-DD').optional().nullable(),
  notes: z.string().trim().optional().nullable()
});

const repayLoanSchema = z.object({
  repaymentAmount: z.number().positive('Repayment amount must be greater than zero'),
  accountId: z.string().trim().optional().nullable(),
  date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
  note: z.string().trim().optional().nullable(),
  logToLedger: z.boolean().optional().default(false)
});

export async function fetchLoansData(db: ReturnType<typeof getDb>, userId: string) {
  const [loans, repayments] = await Promise.all([
    db
      .select()
      .from(loansTable)
      .where(eq(loansTable.userId, userId))
      .orderBy(desc(loansTable.createdAt)),
    db
      .select()
      .from(loanRepaymentsTable)
      .where(eq(loanRepaymentsTable.userId, userId))
      .orderBy(desc(loanRepaymentsTable.date), desc(loanRepaymentsTable.createdAt))
  ]);

  const repaymentMap = new Map<string, typeof repayments>();
  for (const r of repayments) {
    const arr = repaymentMap.get(r.loanId);
    if (arr) arr.push(r);
    else repaymentMap.set(r.loanId, [r]);
  }

  let totalReceivable = 0; // Unpaid given loans (money owed to user)
  let totalPayable = 0;    // Unpaid taken loans (money user owes)

  const enhancedLoans = loans.map((loan) => {
    const paidAmount = Number(loan.paidAmount || 0);
    const principalAmount = Number(loan.principalAmount || 0);
    const remainingAmount = Math.max(0, principalAmount - paidAmount);
    const progressPercent = principalAmount > 0
      ? Math.min(100, Math.round((paidAmount / principalAmount) * 100))
      : 0;

    if (loan.status !== 'settled') {
      if (loan.type === 'given') {
        totalReceivable += remainingAmount;
      } else if (loan.type === 'taken') {
        totalPayable += remainingAmount;
      }
    }

    return {
      ...loan,
      paidAmount,
      principalAmount,
      remainingAmount,
      progressPercent,
      repayments: repaymentMap.get(loan.id) || []
    };
  });

  const netDebt = totalPayable - totalReceivable;

  return {
    loans: enhancedLoans,
    summary: {
      totalReceivable,
      totalPayable,
      netDebt,
      totalLoansCount: enhancedLoans.length,
      settledCount: enhancedLoans.filter((l) => l.status === 'settled').length
    }
  };
}

// ── GET /loans ────────────────────────────────────────────────────
loansRoute.get('/loans', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);
    const result = await fetchLoansData(db, userId);
    return jsonOk(c, result);
  } catch (error: any) {
    console.error('Fetch loans error:', error);
    return jsonError(c, error?.message || 'Failed to fetch loans', 'LOANS_ERROR', 500);
  }
});

// ── POST /loans ───────────────────────────────────────────────────
loansRoute.post('/loans', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createLoanSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid loan data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    if (parsed.data.accountId) {
      const ownedAcc = await assertOwnedAccount(db, userId, parsed.data.accountId);
      if (!ownedAcc) {
        return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
      }
    }
    const id = `loan_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;

    const newLoan = {
      id,
      userId,
      accountId: parsed.data.accountId || null,
      type: parsed.data.type,
      personName: parsed.data.personName,
      contactInfo: parsed.data.contactInfo || null,
      principalAmount: parsed.data.principalAmount,
      paidAmount: 0,
      interestRate: parsed.data.interestRate ?? 0,
      installmentSchedule: parsed.data.installmentSchedule ?? 'one_time',
      priority: parsed.data.priority ?? 'normal',
      dueDate: parsed.data.dueDate || null,
      status: 'active',
      notes: parsed.data.notes || null
    };

    await db.insert(loansTable).values(newLoan);

    return jsonOk(c, { loan: { ...newLoan, repayments: [] }, message: 'Loan created successfully' }, 201);
  } catch (error: any) {
    console.error('Create loan error:', error);
    return jsonError(c, error?.message || 'Failed to create loan', 'LOANS_ERROR', 500);
  }
});

// ── POST /loans/:id/repay ─────────────────────────────────────────
loansRoute.post('/loans/:id/repay', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = repayLoanSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid repayment data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const loan = await db
      .select()
      .from(loansTable)
      .where(and(eq(loansTable.id, id), eq(loansTable.userId, userId)))
      .get();

    if (!loan) {
      return jsonError(c, 'Loan record not found', 'NOT_FOUND', 404);
    }

    const currentPaid = Number(loan.paidAmount || 0);
    const newPaidAmount = currentPaid + parsed.data.repaymentAmount;
    const newStatus = newPaidAmount >= loan.principalAmount ? 'settled' : loan.status;
    const dateStr = parsed.data.date || new Date().toISOString().slice(0, 10);
    const payAccountId = parsed.data.accountId ?? loan.accountId ?? null;
    let payAcc: typeof accountsTable.$inferSelect | undefined;
    if (payAccountId) {
      payAcc = await assertOwnedAccount(db, userId, payAccountId);
      if (!payAcc) {
        return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
      }
    }
    const isGiven = loan.type === 'given';

    let ledgerTx: typeof financeTable.$inferInsert | null = null;
    let txId: string | null = null;

    if (parsed.data.logToLedger) {
      txId = `fin_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
      const txType = isGiven ? ('income' as const) : ('expense' as const);
      const descText = isGiven
        ? `Loan Repayment Received from: ${loan.personName}`
        : `Loan Repayment Paid to: ${loan.personName}`;

      ledgerTx = {
        id: txId,
        userId,
        accountId: payAccountId,
        type: txType,
        amount: parsed.data.repaymentAmount,
        category: 'Debt / Loans',
        payee: loan.personName,
        description: parsed.data.note ? `${descText} (${parsed.data.note})` : descText,
        date: dateStr,
        isSpecial: 0,
        budgetId: null,
        taskId: null
      };
    }

    const repaymentRow = {
      id: `lrp_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`,
      loanId: loan.id,
      userId,
      accountId: payAccountId,
      transactionId: txId,
      amount: parsed.data.repaymentAmount,
      date: dateStr,
      note: parsed.data.note || null
    };

    const batchOperations: [any, ...any[]] = [
      db
        .update(loansTable)
        .set({
          paidAmount: newPaidAmount,
          status: newStatus
        })
        .where(and(eq(loansTable.id, id), eq(loansTable.userId, userId))),
      db.insert(loanRepaymentsTable).values(repaymentRow)
    ];

    if (ledgerTx) {
      batchOperations.push(db.insert(financeTable).values(ledgerTx));
    }

    if (payAccountId && payAcc) {
      const delta = isGiven ? parsed.data.repaymentAmount : -parsed.data.repaymentAmount;
      batchOperations.push(
        db
          .update(accountsTable)
          .set({ currentBalance: sql`${accountsTable.currentBalance} + ${delta}` })
          .where(and(eq(accountsTable.id, payAccountId), eq(accountsTable.userId, userId)))
      );
    }

    await db.batch(batchOperations);

    return jsonOk(c, {
      loan: { ...loan, paidAmount: newPaidAmount, status: newStatus },
      repayment: repaymentRow,
      transaction: ledgerTx,
      message: newStatus === 'settled' ? 'Loan fully settled!' : 'Loan repayment recorded successfully'
    });
  } catch (error: any) {
    console.error('Repay loan error:', error);
    return jsonError(c, error?.message || 'Failed to record loan repayment', 'LOANS_ERROR', 500);
  }
});

// ── PUT /loans/:id ────────────────────────────────────────────────
const updateLoanSchema = createLoanSchema.partial().extend({
  status: z.enum(['active', 'settled', 'overdue']).optional()
});

loansRoute.put('/loans/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateLoanSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid loan updates', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const loan = await db
      .select()
      .from(loansTable)
      .where(and(eq(loansTable.id, id), eq(loansTable.userId, userId)))
      .get();

    if (!loan) {
      return jsonError(c, 'Loan record not found', 'NOT_FOUND', 404);
    }

    if (parsed.data.accountId) {
      const ownedAcc = await assertOwnedAccount(db, userId, parsed.data.accountId);
      if (!ownedAcc) {
        return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
      }
    }

    const updates: Partial<typeof loansTable.$inferInsert> = {};
    if (parsed.data.type !== undefined) updates.type = parsed.data.type;
    if (parsed.data.personName !== undefined) updates.personName = parsed.data.personName;
    if (parsed.data.contactInfo !== undefined) updates.contactInfo = parsed.data.contactInfo;
    if (parsed.data.principalAmount !== undefined) updates.principalAmount = parsed.data.principalAmount;
    if (parsed.data.interestRate !== undefined) updates.interestRate = parsed.data.interestRate;
    if (parsed.data.accountId !== undefined) updates.accountId = parsed.data.accountId;
    if (parsed.data.installmentSchedule !== undefined) updates.installmentSchedule = parsed.data.installmentSchedule;
    if (parsed.data.priority !== undefined) updates.priority = parsed.data.priority;
    if (parsed.data.dueDate !== undefined) updates.dueDate = parsed.data.dueDate;
    if (parsed.data.notes !== undefined) updates.notes = parsed.data.notes;
    if (parsed.data.status !== undefined) updates.status = parsed.data.status;

    let updatedLoan = loan;
    if (Object.keys(updates).length > 0) {
      const row = await db
        .update(loansTable)
        .set(updates)
        .where(and(eq(loansTable.id, id), eq(loansTable.userId, userId)))
        .returning()
        .get();
      if (row) updatedLoan = row;
    }

    return jsonOk(c, { loan: updatedLoan, message: 'Loan updated successfully' });
  } catch (error: any) {
    console.error('Update loan error:', error);
    return jsonError(c, error?.message || 'Failed to update loan', 'LOANS_ERROR', 500);
  }
});

// ── DELETE /loans/:id ─────────────────────────────────────────────
loansRoute.delete('/loans/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const loan = await db
      .select()
      .from(loansTable)
      .where(and(eq(loansTable.id, id), eq(loansTable.userId, userId)))
      .get();

    if (!loan) {
      return jsonError(c, 'Loan record not found', 'NOT_FOUND', 404);
    }

    await db.delete(loansTable).where(and(eq(loansTable.id, id), eq(loansTable.userId, userId)));

    return jsonOk(c, { message: 'Loan deleted successfully' });
  } catch (error: any) {
    console.error('Delete loan error:', error);
    return jsonError(c, error?.message || 'Failed to delete loan', 'LOANS_ERROR', 500);
  }
});
