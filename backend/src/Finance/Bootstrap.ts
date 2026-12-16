import { Hono } from 'hono';
import { getDb } from '../_core/db';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { fetchAccountsData } from './Accounts';
import { fetchLedgerData } from './Ledger';
import { fetchBudgetsData } from './Budgets';
import { fetchSavingsData } from './Savings';
import { fetchAnalyticsData } from './Analytics';
import { fetchBillsData } from './Bills';
import { fetchLoansData } from './Loans';
import { fetchCategoriesData } from './Categories';
import { fetchTemplatesData } from './Templates';
import { fetchTransfersData } from './Transfers';
import type { Env, AppVariables } from '../types';

export const bootstrapRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

bootstrapRoute.use('*', authMiddleware);

/**
 * GET /bootstrap
 * Consolidated single-roundtrip payload for Finance OS initial render.
 * Replaces 10+ separate client HTTP requests with 1 parallelized Worker call.
 */
bootstrapRoute.get('/bootstrap', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);

    const isSpecial = c.req.query('isSpecial') ?? '0';
    const accountId = c.req.query('accountId') || undefined;

    const [
      accounts,
      ledger,
      budgets,
      savings,
      analytics,
      bills,
      loans,
      categories,
      templates,
      transfers
    ] = await Promise.all([
      fetchAccountsData(db, userId),
      fetchLedgerData(db, userId, { isSpecial, accountId }),
      fetchBudgetsData(db, userId),
      fetchSavingsData(db, userId),
      fetchAnalyticsData(db, userId),
      fetchBillsData(db, userId),
      fetchLoansData(db, userId),
      fetchCategoriesData(db, userId),
      fetchTemplatesData(db, userId),
      fetchTransfersData(db, userId, { limit: 50, accountId })
    ]);

    return jsonOk(c, {
      accounts,
      ledger,
      budgets,
      savings,
      analytics,
      bills,
      loans,
      categories,
      templates,
      transfers,
      counts: {
        overdueBillsCount: bills.summary.overdueCount,
        activeLoansCount: loans.loans.filter((l) => l.status !== 'settled').length
      }
    });
  } catch (error: any) {
    console.error('Finance bootstrap error:', error);
    return jsonError(c, error?.message || 'Failed to load finance overview', 'BOOTSTRAP_ERROR', 500);
  }
});
