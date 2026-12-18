import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, sql, desc } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { accountsTable, financeTable } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { ensureStarterAccounts } from './Seed';
import type { Env, AppVariables } from '../types';

export const accountsRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

accountsRoute.use('*', authMiddleware);

// ── Default Exchange Rates to USD (Fallback Reference Matrix) ───────
export const DEFAULT_RATES_TO_USD: Record<string, number> = {
  USD: 1.0,
  USDT: 1.0,
  USDC: 1.0,
  BDT: 0.00833, // 1 USD ≈ 120 BDT
  EUR: 1.08,
  GBP: 1.28,
  INR: 0.012,
  CAD: 0.74,
  AUD: 0.65,
  JPY: 0.0066,
  CNY: 0.14,
  BTC: 65000.0,
  ETH: 3500.0
};

export function convertToUsd(amount: number, currency: string = 'USD'): number {
  const code = (currency || 'USD').toUpperCase();
  const rate = DEFAULT_RATES_TO_USD[code] ?? 1.0;
  return amount * rate;
}

// ── Validation Schemas ──────────────────────────────────────────────
const accountTypes = [
  'bank',
  'mobile_wallet',
  'online_wallet',
  'cash',
  'credit_card',
  'savings',
  'fdr',
  'dps',
  'crypto',
  'investment',
  'custom'
] as const;

const createAccountSchema = z.object({
  name: z.string().trim().min(1, 'Account name is required'),
  type: z.enum(accountTypes, { error: 'Invalid account type' }),
  subtype: z.string().trim().optional().nullable(),
  currency: z.string().trim().min(1, 'Currency is required').default('BDT'),
  initialBalance: z.number().optional(),
  currentBalance: z.number().optional(),
  creditLimit: z.number().min(0, 'Credit limit cannot be negative').optional().default(0),
  statementBalance: z.number().min(0).optional().nullable(),
  minimumDue: z.number().min(0).optional().nullable(),
  unbilledAmount: z.number().min(0).optional().nullable(),
  dueDate: z.string().trim().optional().nullable(),
  interestRate: z.number().min(0).optional().nullable(),
  maturityAmount: z.number().min(0).optional().nullable(),
  maturityDate: z.string().trim().optional().nullable(),
  monthlyInstallment: z.number().min(0).optional().nullable(),
  paidInstallments: z.number().int().min(0).optional().nullable(),
  totalInstallments: z.number().int().min(0).optional().nullable(),
  color: z.string().trim().optional().default('#8b5cf6'),
  icon: z.string().trim().optional().default('Wallet'),
  customIconUrl: z.string().trim().optional().nullable(),
  customCardImageUrl: z.string().trim().optional().nullable(),
  notes: z.string().trim().optional().nullable(),
  excludeFromNetWorth: z.number().int().min(0).max(1).optional().default(0)
});

const updateAccountSchema = z.object({
  name: z.string().trim().min(1).optional(),
  type: z.enum(accountTypes).optional(),
  subtype: z.string().trim().optional().nullable(),
  currency: z.string().trim().min(1).optional(),
  currentBalance: z.number().optional(),
  creditLimit: z.number().min(0).optional(),
  statementBalance: z.number().min(0).optional().nullable(),
  minimumDue: z.number().min(0).optional().nullable(),
  unbilledAmount: z.number().min(0).optional().nullable(),
  dueDate: z.string().trim().optional().nullable(),
  interestRate: z.number().min(0).optional().nullable(),
  maturityAmount: z.number().min(0).optional().nullable(),
  maturityDate: z.string().trim().optional().nullable(),
  monthlyInstallment: z.number().min(0).optional().nullable(),
  paidInstallments: z.number().int().min(0).optional().nullable(),
  totalInstallments: z.number().int().min(0).optional().nullable(),
  color: z.string().trim().optional(),
  icon: z.string().trim().optional(),
  customIconUrl: z.string().trim().optional().nullable(),
  customCardImageUrl: z.string().trim().optional().nullable(),
  notes: z.string().trim().optional().nullable(),
  isActive: z.number().int().min(0).max(1).optional(),
  excludeFromNetWorth: z.number().int().min(0).max(1).optional()
});

const adjustBalanceSchema = z.object({
  newBalance: z.number({ error: 'New balance is required' }),
  reason: z.string().trim().optional(),
  notes: z.string().trim().optional().nullable(),
  logTransaction: z.boolean().optional().default(true)
});

// ── Summary Helper ──────────────────────────────────────────────────
function computeSummary(accounts: Array<typeof accountsTable.$inferSelect>) {
  let totalBalanceUsd = 0;
  let totalDebtUsd = 0;
  let netWorthUsd = 0;
  const byType: Record<string, number> = {};

  for (const acc of accounts) {
    const bal = Number(acc.currentBalance || 0);
    const converted = convertToUsd(Math.abs(bal), acc.currency);

    if (acc.type === 'credit_card') {
      totalDebtUsd += converted;
      if (acc.excludeFromNetWorth !== 1) {
        netWorthUsd -= converted;
      }
      byType[acc.type] = (byType[acc.type] || 0) + converted;
    } else {
      const signedConverted = convertToUsd(bal, acc.currency);
      totalBalanceUsd += signedConverted;
      if (acc.excludeFromNetWorth !== 1) {
        netWorthUsd += signedConverted;
      }
      byType[acc.type] = (byType[acc.type] || 0) + signedConverted;
    }
  }

  totalBalanceUsd = Math.round(totalBalanceUsd * 100) / 100;
  totalDebtUsd = Math.round(totalDebtUsd * 100) / 100;
  netWorthUsd = Math.round(netWorthUsd * 100) / 100;
  for (const k in byType) {
    byType[k] = Math.round(byType[k] * 100) / 100;
  }

  return {
    totalBalance: totalBalanceUsd,
    totalDebt: totalDebtUsd,
    netWorth: netWorthUsd,
    accountsCount: accounts.length,
    byType
  };
}

export async function fetchAccountsData(db: ReturnType<typeof getDb>, userId: string) {
  let accounts = await db
    .select()
    .from(accountsTable)
    .where(and(eq(accountsTable.userId, userId), eq(accountsTable.isActive, 1)))
    .orderBy(desc(accountsTable.createdAt));

  // If no active accounts exist, check if user has ANY accounts at all
  if (accounts.length === 0) {
    const anyExisting = await db
      .select({ id: accountsTable.id })
      .from(accountsTable)
      .where(eq(accountsTable.userId, userId))
      .limit(1);

    if (anyExisting.length === 0) {
      accounts = await ensureStarterAccounts(db, userId);
      accounts.sort((a, b) => (b.createdAt || '').localeCompare(a.createdAt || ''));
    }
  }

  const summary = computeSummary(accounts);
  return {
    accounts,
    totalConvertedBalance: summary.totalBalance,
    summary
  };
}

// ── GET /accounts (List accounts + Auto-seed + Converted Balance) ────
accountsRoute.get('/accounts', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);
    const result = await fetchAccountsData(db, userId);
    return jsonOk(c, result);
  } catch (error: any) {
    console.error('Fetch accounts error:', error);
    return jsonError(c, error?.message || 'Failed to fetch accounts', 'ACCOUNTS_ERROR', 500);
  }
});

// ── GET /accounts/:id (Single account detail) ───────────────────────
accountsRoute.get('/accounts/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const account = await db
      .select()
      .from(accountsTable)
      .where(and(eq(accountsTable.id, id), eq(accountsTable.userId, userId)))
      .get();

    if (!account) {
      return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
    }

    return jsonOk(c, { account });
  } catch (error: any) {
    console.error('Fetch account detail error:', error);
    return jsonError(c, error?.message || 'Failed to fetch account', 'ACCOUNT_ERROR', 500);
  }
});

// ── POST /accounts (Create new Account) ─────────────────────────────
accountsRoute.post('/accounts', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createAccountSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid account data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const id = `acc_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const startingBalance = parsed.data.currentBalance ?? parsed.data.initialBalance ?? 0;

    const newAccount = {
      id,
      userId,
      name: parsed.data.name,
      type: parsed.data.type,
      subtype: parsed.data.subtype || null,
      currency: parsed.data.currency.toUpperCase(),
      initialBalance: parsed.data.initialBalance ?? startingBalance,
      currentBalance: startingBalance,
      creditLimit: parsed.data.creditLimit ?? 0,
      statementBalance: parsed.data.statementBalance ?? null,
      minimumDue: parsed.data.minimumDue ?? null,
      unbilledAmount: parsed.data.unbilledAmount ?? null,
      dueDate: parsed.data.dueDate ?? null,
      interestRate: parsed.data.interestRate ?? null,
      maturityAmount: parsed.data.maturityAmount ?? null,
      maturityDate: parsed.data.maturityDate ?? null,
      monthlyInstallment: parsed.data.monthlyInstallment ?? null,
      paidInstallments: parsed.data.paidInstallments ?? null,
      totalInstallments: parsed.data.totalInstallments ?? null,
      color: parsed.data.color || '#8b5cf6',
      icon: parsed.data.icon || 'Wallet',
      customIconUrl: parsed.data.customIconUrl ?? null,
      customCardImageUrl: parsed.data.customCardImageUrl ?? null,
      notes: parsed.data.notes ?? null,
      isActive: 1,
      excludeFromNetWorth: parsed.data.excludeFromNetWorth ?? 0
    };

    const [created] = await db.insert(accountsTable).values(newAccount).returning();

    return jsonOk(c, { account: created ?? newAccount, message: 'Account created successfully' }, 201);
  } catch (error: any) {
    console.error('Create account error:', error);
    return jsonError(c, error?.message || 'Failed to create account', 'CREATE_ACCOUNT_ERROR', 500);
  }
});

// ── PUT /accounts/:id (Update Account) ──────────────────────────────
accountsRoute.put('/accounts/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateAccountSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid account updates', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const existing = await db
      .select()
      .from(accountsTable)
      .where(and(eq(accountsTable.id, id), eq(accountsTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
    }

    const updates: Partial<typeof accountsTable.$inferInsert> = {};
    if (parsed.data.name !== undefined) updates.name = parsed.data.name;
    if (parsed.data.type !== undefined) updates.type = parsed.data.type;
    if (parsed.data.subtype !== undefined) updates.subtype = parsed.data.subtype;
    if (parsed.data.currency !== undefined) updates.currency = parsed.data.currency.toUpperCase();
    if (parsed.data.currentBalance !== undefined) updates.currentBalance = parsed.data.currentBalance;
    if (parsed.data.creditLimit !== undefined) updates.creditLimit = parsed.data.creditLimit;
    if (parsed.data.statementBalance !== undefined) updates.statementBalance = parsed.data.statementBalance;
    if (parsed.data.minimumDue !== undefined) updates.minimumDue = parsed.data.minimumDue;
    if (parsed.data.unbilledAmount !== undefined) updates.unbilledAmount = parsed.data.unbilledAmount;
    if (parsed.data.dueDate !== undefined) updates.dueDate = parsed.data.dueDate;
    if (parsed.data.interestRate !== undefined) updates.interestRate = parsed.data.interestRate;
    if (parsed.data.maturityAmount !== undefined) updates.maturityAmount = parsed.data.maturityAmount;
    if (parsed.data.maturityDate !== undefined) updates.maturityDate = parsed.data.maturityDate;
    if (parsed.data.monthlyInstallment !== undefined) updates.monthlyInstallment = parsed.data.monthlyInstallment;
    if (parsed.data.paidInstallments !== undefined) updates.paidInstallments = parsed.data.paidInstallments;
    if (parsed.data.totalInstallments !== undefined) updates.totalInstallments = parsed.data.totalInstallments;
    if (parsed.data.color !== undefined) updates.color = parsed.data.color;
    if (parsed.data.icon !== undefined) updates.icon = parsed.data.icon;
    if (parsed.data.customIconUrl !== undefined) updates.customIconUrl = parsed.data.customIconUrl;
    if (parsed.data.customCardImageUrl !== undefined) updates.customCardImageUrl = parsed.data.customCardImageUrl;
    if (parsed.data.notes !== undefined) updates.notes = parsed.data.notes;
    if (parsed.data.isActive !== undefined) updates.isActive = parsed.data.isActive;
    if (parsed.data.excludeFromNetWorth !== undefined) updates.excludeFromNetWorth = parsed.data.excludeFromNetWorth;

    let updated = existing;
    if (Object.keys(updates).length > 0) {
      const row = await db
        .update(accountsTable)
        .set(updates)
        .where(and(eq(accountsTable.id, id), eq(accountsTable.userId, userId)))
        .returning()
        .get();
      if (row) updated = row;
    }

    return jsonOk(c, { account: updated, message: 'Account updated successfully' });
  } catch (error: any) {
    console.error('Update account error:', error);
    return jsonError(c, error?.message || 'Failed to update account', 'UPDATE_ACCOUNT_ERROR', 500);
  }
});

// ── DELETE /accounts/:id (Delete Account) ───────────────────────────
accountsRoute.delete('/accounts/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(accountsTable)
      .where(and(eq(accountsTable.id, id), eq(accountsTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
    }

    await db.delete(accountsTable).where(and(eq(accountsTable.id, id), eq(accountsTable.userId, userId)));

    return jsonOk(c, { message: 'Account deleted successfully' });
  } catch (error: any) {
    console.error('Delete account error:', error);
    return jsonError(c, error?.message || 'Failed to delete account', 'DELETE_ACCOUNT_ERROR', 500);
  }
});

// ── POST /accounts/:id/adjust (Direct Balance Adjustment + Reconciliation) ──
accountsRoute.post('/accounts/:id/adjust', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = adjustBalanceSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid adjustment data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const existing = await db
      .select()
      .from(accountsTable)
      .where(and(eq(accountsTable.id, id), eq(accountsTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
    }

    const oldBalance = Number(existing.currentBalance || 0);
    const newBalance = Number(parsed.data.newBalance);
    const diff = Math.round((newBalance - oldBalance) * 100) / 100;
    const reasonText = parsed.data.reason || parsed.data.notes || undefined;

    let reconciliationTx: typeof financeTable.$inferInsert | null = null;
    const batchOps: [any, ...any[]] = [
      db
        .update(accountsTable)
        .set({ currentBalance: newBalance })
        .where(and(eq(accountsTable.id, id), eq(accountsTable.userId, userId)))
    ];

    if (parsed.data.logTransaction && diff !== 0) {
      const txId = `fin_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
      const todayStr = new Date().toISOString().slice(0, 10);
      const isPositive = diff > 0;

      reconciliationTx = {
        id: txId,
        userId,
        accountId: id,
        type: (isPositive ? 'income' : 'expense') as 'income' | 'expense',
        amount: Math.abs(diff),
        category: 'Reconciliation',
        description: reasonText || `Balance adjustment for ${existing.name} (${diff > 0 ? '+' : ''}${diff} ${existing.currency})`,
        payee: 'Balance Correction',
        date: todayStr,
        isSpecial: 0,
        budgetId: null
      };

      batchOps.push(db.insert(financeTable).values(reconciliationTx));
    }

    await db.batch(batchOps);

    const updated = await db
      .select()
      .from(accountsTable)
      .where(and(eq(accountsTable.id, id), eq(accountsTable.userId, userId)))
      .get();

    return jsonOk(c, {
      account: updated,
      difference: diff,
      reconciliationTransaction: reconciliationTx,
      message: 'Account balance adjusted successfully'
    });
  } catch (error: any) {
    console.error('Adjust account balance error:', error);
    return jsonError(c, error?.message || 'Failed to adjust balance', 'ADJUST_ACCOUNT_ERROR', 500);
  }
});
