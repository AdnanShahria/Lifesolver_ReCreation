import { Hono } from 'hono';
import { eq, sql } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { billsTable, loansTable } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { fetchAccountsData } from './Accounts';
import { fetchLedgerData } from './Ledger';
import { fetchBudgetsData } from './Budgets';
import { fetchSavingsData } from './Savings';
import { fetchAnalyticsData } from './Analytics';
import type { Env, AppVariables } from '../types';

export const bootstrapRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

bootstrapRoute.use('*', authMiddleware);

/**
 * GET /bootstrap
 * Consolidated single-roundtrip payload for Finance OS initial render.
 * Replaces 7 separate client HTTP requests with 1 parallelized Worker call.
 */
bootstrapRoute.get('/bootstrap', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);

    const isSpecial = c.req.query('isSpecial') ?? '0';
    const accountId = c.req.query('accountId') || undefined;
    const todayIso = new Date().toISOString().slice(0, 10);

    const [accounts, ledger, budgets, savings, analytics, overdueBillRow, loanCountRow] = await Promise.all([
      fetchAccountsData(db, userId),
      fetchLedgerData(db, userId, { isSpecial, accountId }),
      fetchBudgetsData(db, userId),
      fetchSavingsData(db, userId),
      fetchAnalyticsData(db, userId),
      db
        .select({
          overdueCount: sql<number>`COALESCE(SUM(CASE WHEN ${billsTable.status} != 'paid' AND ${billsTable.dueDate} < ${todayIso} THEN 1 ELSE 0 END), 0)`
        })
        .from(billsTable)
        .where(eq(billsTable.userId, userId))
        .get(),
      db
        .select({ count: sql<number>`count(*)` })
        .from(loansTable)
        .where(eq(loansTable.userId, userId))
        .get()
    ]);

    return jsonOk(c, {
      accounts,
      ledger,
      budgets,
      savings,
      analytics,
      counts: {
        overdueBillsCount: Number(overdueBillRow?.overdueCount || 0),
        activeLoansCount: Number(loanCountRow?.count || 0)
      }
    });
  } catch (error: any) {
    console.error('Finance bootstrap error:', error);
    return jsonError(c, error?.message || 'Failed to load finance overview', 'BOOTSTRAP_ERROR', 500);
  }
});
