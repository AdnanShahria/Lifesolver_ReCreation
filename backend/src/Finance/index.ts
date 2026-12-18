import { Hono } from 'hono';
import { authMiddleware } from '../_core/auth.middleware';
import { createDomainCacheMiddleware } from '../_core/cache';
import { bootstrapRoute } from './Bootstrap';
import { accountsRoute } from './Accounts';
import { transfersRoute } from './Transfers';
import { ledgerRoute } from './Ledger';
import { budgetsRoute } from './Budgets';
import { savingsRoute } from './Savings';
import { billsRoute } from './Bills';
import { loansRoute } from './Loans';
import { analyticsRoute } from './Analytics';
import { categoriesRoute } from './Categories';
import { templatesRoute } from './Templates';
import type { Env, AppVariables } from '../types';

export const financeRouter = new Hono<{ Bindings: Env; Variables: AppVariables }>();

financeRouter.use('*', authMiddleware);
financeRouter.use('*', createDomainCacheMiddleware('finance', { ttlSeconds: 120 }));

financeRouter.route('/', bootstrapRoute);
financeRouter.route('/', accountsRoute);
financeRouter.route('/', transfersRoute);
financeRouter.route('/', ledgerRoute);
financeRouter.route('/', budgetsRoute);
financeRouter.route('/', savingsRoute);
financeRouter.route('/', billsRoute);
financeRouter.route('/', loansRoute);
financeRouter.route('/', analyticsRoute);
financeRouter.route('/', categoriesRoute);
financeRouter.route('/', templatesRoute);

export * from './Bootstrap';
export * from './Accounts';
export * from './Transfers';
export * from './Ledger';
export * from './Budgets';
export * from './Savings';
export * from './Bills';
export * from './Loans';
export * from './Analytics';
export * from './Categories';
export * from './Templates';
