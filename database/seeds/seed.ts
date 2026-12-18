/**
 * LifeSolver Comprehensive Development Database Seeder
 * Populates master user, default settings, and complete Finance OS data across all tables.
 */
import { drizzle } from 'drizzle-orm/d1';
import * as schema from '../schema/index';

function isoOffset(daysOffset: number): string {
  const d = new Date();
  d.setUTCDate(d.getUTCDate() + daysOffset);
  return d.toISOString().slice(0, 10);
}

export async function seed(db: ReturnType<typeof drizzle>) {
  console.log('🌱 Seeding LifeSolver development database...');

  const userId = 'usr_orbit_master_01';

  // 1. Master User
  await db.insert(schema.usersTable).values({
    id: userId,
    name: 'Adnan Shahria',
    email: 'adnan@orbit.dev',
    passwordHash: 'e7e8e0e39f6cc18d0091b74e37f84bd51ec92f2f088b8796fcb9ad25bebcfb03',
    passwordSalt: '316507852b7a98da430be9d1779fd454',
    isVerified: 1
  }).onConflictDoNothing();

  // 2. Default Settings
  await db.insert(schema.settingsTable).values({
    id: 'set_orbit_master_01',
    userId,
    theme: 'dark',
    currency: 'BDT',
    language: 'en',
    monthlyBudget: 35000,
    dockShortcuts: JSON.stringify(['planner', 'mind', 'finance', 'health', 'focus'])
  }).onConflictDoNothing();

  // 3. Elite Subscription
  await db.insert(schema.subscriptionsTable).values({
    id: 'sub_orbit_master_01',
    userId,
    planId: 'elite',
    status: 'active'
  }).onConflictDoNothing();

  // 3b. Planner Folders, Lists, Kanban Columns, Tasks & Subtasks
  await db.insert(schema.taskFoldersTable).values([
    { id: 'fld_seed_work', userId, name: 'Work & Projects', orderIndex: 0, isCollapsed: 0 },
    { id: 'fld_seed_personal', userId, name: 'Personal Life', orderIndex: 1, isCollapsed: 0 }
  ]).onConflictDoNothing();

  await db.insert(schema.taskListsTable).values([
    { id: 'lst_seed_inbox', userId, name: 'Inbox', color: '#8b5cf6', icon: 'inbox', folderId: null, isInbox: 1, viewMode: 'list', orderIndex: 0, isArchived: 0 },
    { id: 'lst_seed_sprint', userId, name: 'Product Sprint', color: '#6366f1', icon: 'rocket', folderId: 'fld_seed_work', isInbox: 0, viewMode: 'kanban', orderIndex: 1, isArchived: 0 },
    { id: 'lst_seed_habits', userId, name: 'Daily Habits', color: '#10b981', icon: 'check-circle', folderId: 'fld_seed_personal', isInbox: 0, viewMode: 'list', orderIndex: 2, isArchived: 0 },
    { id: 'lst_seed_learning', userId, name: 'Learning', color: '#06b6d4', icon: 'book-open', folderId: 'fld_seed_personal', isInbox: 0, viewMode: 'list', orderIndex: 3, isArchived: 0 }
  ]).onConflictDoNothing();

  await db.insert(schema.taskColumnsTable).values([
    { id: 'col_seed_backlog', listId: 'lst_seed_sprint', name: 'Backlog', orderIndex: 0 },
    { id: 'col_seed_doing', listId: 'lst_seed_sprint', name: 'Doing', orderIndex: 1 },
    { id: 'col_seed_review', listId: 'lst_seed_sprint', name: 'Review', orderIndex: 2 }
  ]).onConflictDoNothing();

  const seedTasks = [
    { id: 'tsk_sample_01', userId, listId: 'lst_seed_sprint', columnId: 'col_seed_review', title: 'Architect Cloudflare D1 Relational Engine', description: 'Verify all tables with foreign keys and compound indexes', status: 'done', priority: 'high', kind: 'TEXT', dueDate: isoOffset(0), estimatedDuration: 90, actualDuration: 90, progress: 100, labels: '["architecture","d1"]', orderIndex: 0 },
    { id: 'tsk_sample_02', userId, listId: 'lst_seed_sprint', columnId: 'col_seed_review', title: 'Build Cyber-Violet Authentication System', description: 'Web Crypto PBKDF2 with 100,000 iterations & HMAC-SHA256 JWTs', status: 'done', priority: 'high', kind: 'TEXT', dueDate: isoOffset(0), estimatedDuration: 120, actualDuration: 120, progress: 100, labels: '["auth","security"]', orderIndex: 1 },
    { id: 'tsk_sample_03', userId, listId: 'lst_seed_sprint', columnId: 'col_seed_doing', title: 'Connect Planner Kanban & Time Blocking', description: 'Hierarchical subtasks with drag-and-drop orchestration', status: 'in_progress', priority: 'medium', kind: 'CHECKLIST', dueDate: isoOffset(1), startTime: '14:00', endTime: '15:00', estimatedDuration: 60, actualDuration: 15, progress: 33, labels: '["planner","kanban"]', orderIndex: 2 },
    { id: 'tsk_sample_04', userId, listId: 'lst_seed_sprint', columnId: 'col_seed_doing', title: 'Ship Planner Media & Voice Capture', description: 'R2 image attachments and Workers AI Whisper voice transcription', status: 'in_progress', priority: 'urgent', kind: 'TEXT', dueDate: isoOffset(0), startTime: '10:00', endTime: '11:30', estimatedDuration: 90, actualDuration: 30, progress: 50, labels: '["r2","ai"]', orderIndex: 3 },
    { id: 'tsk_sample_05', userId, listId: 'lst_seed_sprint', columnId: 'col_seed_backlog', title: 'Polish Calendar Time-Blocking Drag Targets', description: 'Snap 15-minute intervals and respect user timezone offsets', status: 'todo', priority: 'medium', kind: 'TEXT', dueDate: isoOffset(2), estimatedDuration: 45, actualDuration: 0, progress: 0, labels: '["calendar","ui"]', orderIndex: 4 },
    { id: 'tsk_sample_06', userId, listId: 'lst_seed_inbox', columnId: null, title: 'Q4 Product Roadmap Ideas', description: 'Capture mobile offline sync, OrbitMail digest, and focus mode enhancements', status: 'todo', priority: 'low', kind: 'NOTE', dueDate: null, estimatedDuration: 30, actualDuration: 0, progress: 0, labels: '["notes","roadmap"]', orderIndex: 0 },
    { id: 'tsk_sample_07', userId, listId: 'lst_seed_habits', columnId: null, title: 'Evening Wind-Down & Tomorrow Prep', description: 'Review top 3 priorities and clear Inbox before sleep', status: 'todo', priority: 'medium', kind: 'CHECKLIST', dueDate: isoOffset(0), startTime: '21:30', endTime: '22:00', estimatedDuration: 30, actualDuration: 0, recurrenceRule: 'daily', progress: 0, labels: '["routine","evening"]', orderIndex: 0 },
    { id: 'tsk_sample_08', userId, listId: 'lst_seed_learning', columnId: null, title: 'Study Cloudflare Workers AI Whisper & Vectorize', description: 'Benchmark edge audio transcription latency and embedding search', status: 'todo', priority: 'medium', kind: 'TEXT', dueDate: isoOffset(3), estimatedDuration: 60, actualDuration: 0, progress: 0, labels: '["cloudflare","ai"]', orderIndex: 0 }
  ];
  for (let i = 0; i < seedTasks.length; i += 2) {
    await db.insert(schema.tasksTable).values(seedTasks.slice(i, i + 2)).onConflictDoNothing();
  }

  await db.insert(schema.taskSubtasksTable).values([
    { id: 'sub_sample_01', taskId: 'tsk_sample_03', title: 'Wire Kanban column drag-and-drop API', isCompleted: 1, orderIndex: 0, dueDate: isoOffset(0) },
    { id: 'sub_sample_02', taskId: 'tsk_sample_03', title: 'Sync task progress rollup with subtask toggles', isCompleted: 0, orderIndex: 1, dueDate: isoOffset(1) },
    { id: 'sub_sample_03', taskId: 'tsk_sample_03', title: 'Verify mobile quick-add sheet task creation', isCompleted: 0, orderIndex: 2, dueDate: isoOffset(1) },
    { id: 'sub_sample_04', taskId: 'tsk_sample_04', title: 'Add R2 image upload endpoint and /cdn route', isCompleted: 1, orderIndex: 0, dueDate: isoOffset(0) },
    { id: 'sub_sample_05', taskId: 'tsk_sample_04', title: 'Hook Workers AI Whisper transcription fallback', isCompleted: 0, orderIndex: 1, dueDate: isoOffset(0) },
    { id: 'sub_sample_06', taskId: 'tsk_sample_07', title: 'Review tomorrow top 3 priorities', isCompleted: 0, orderIndex: 0, dueDate: isoOffset(0) },
    { id: 'sub_sample_07', taskId: 'tsk_sample_07', title: 'Clear Inbox to zero', isCompleted: 0, orderIndex: 1, dueDate: isoOffset(0) }
  ]).onConflictDoNothing();

  // 4. Finance Categories
  const categories = [
    { id: 'cat_seed_01', userId, name: 'Shopping', type: 'expense', color: '#f59e0b', iconKey: 'ShoppingBag', isCustom: 0, isHidden: 0, orderIndex: 1 },
    { id: 'cat_seed_02', userId, name: 'Food & Dining', type: 'expense', color: '#f43f5e', iconKey: 'Utensils', isCustom: 0, isHidden: 0, orderIndex: 2 },
    { id: 'cat_seed_03', userId, name: 'Snacks & Coffee', type: 'expense', color: '#f97316', iconKey: 'Coffee', isCustom: 0, isHidden: 0, orderIndex: 3 },
    { id: 'cat_seed_04', userId, name: 'Beauty & Health', type: 'expense', color: '#ec4899', iconKey: 'Heart', isCustom: 0, isHidden: 0, orderIndex: 4 },
    { id: 'cat_seed_05', userId, name: 'Pets', type: 'expense', color: '#14b8a6', iconKey: 'HeartHandshake', isCustom: 0, isHidden: 0, orderIndex: 5 },
    { id: 'cat_seed_06', userId, name: 'Home & Rent', type: 'expense', color: '#6366f1', iconKey: 'Home', isCustom: 0, isHidden: 0, orderIndex: 6 },
    { id: 'cat_seed_07', userId, name: 'Utilities & Bills', type: 'expense', color: '#06b6d4', iconKey: 'Zap', isCustom: 0, isHidden: 0, orderIndex: 7 },
    { id: 'cat_seed_08', userId, name: 'Subscriptions & Software', type: 'expense', color: '#8b5cf6', iconKey: 'Tv', isCustom: 0, isHidden: 0, orderIndex: 8 },
    { id: 'cat_seed_09', userId, name: 'Travel & Transport', type: 'expense', color: '#3b82f6', iconKey: 'Car', isCustom: 0, isHidden: 0, orderIndex: 9 },
    { id: 'cat_seed_10', userId, name: 'Entertainment', type: 'expense', color: '#a855f7', iconKey: 'Gamepad2', isCustom: 0, isHidden: 0, orderIndex: 10 },
    { id: 'cat_seed_11', userId, name: 'Investments', type: 'both', color: '#10b981', iconKey: 'TrendingUp', isCustom: 0, isHidden: 0, orderIndex: 11 },
    { id: 'cat_seed_12', userId, name: 'Salary / Wages', type: 'income', color: '#10b981', iconKey: 'Briefcase', isCustom: 0, isHidden: 0, orderIndex: 12 },
    { id: 'cat_seed_13', userId, name: 'Freelance / Client', type: 'income', color: '#06b6d4', iconKey: 'DollarSign', isCustom: 0, isHidden: 0, orderIndex: 13 },
    { id: 'cat_seed_14', userId, name: 'Debt / Loans', type: 'both', color: '#6366f1', iconKey: 'BookOpen', isCustom: 0, isHidden: 0, orderIndex: 14 },
    { id: 'cat_seed_15', userId, name: 'Miscellaneous', type: 'both', color: '#71717a', iconKey: 'Tag', isCustom: 0, isHidden: 0, orderIndex: 15 }
  ];
  await db.insert(schema.financeCategoriesTable).values(categories).onConflictDoNothing();

  // 5. Financial Accounts
  await db.insert(schema.accountsTable).values([
    { id: 'acc_seed_cash', userId, name: 'Cash Wallet', type: 'cash', subtype: 'cash', currency: 'BDT', currentBalance: 4250, initialBalance: 5000, creditLimit: 0, color: '#059669', icon: 'Banknote', isActive: 1, excludeFromNetWorth: 0 },
    { id: 'acc_seed_bank', userId, name: 'CityBank Checking', type: 'bank', subtype: 'bank', currency: 'BDT', currentBalance: 78200, initialBalance: 50000, creditLimit: 0, color: '#1D4ED8', icon: 'Building2', isActive: 1, excludeFromNetWorth: 0 },
    { id: 'acc_seed_bkash', userId, name: 'bKash Personal', type: 'mobile_wallet', subtype: 'bkash', currency: 'BDT', currentBalance: 18500, initialBalance: 12000, creditLimit: 0, color: '#BE123C', icon: 'Smartphone', isActive: 1, excludeFromNetWorth: 0 },
    { id: 'acc_seed_nagad', userId, name: 'Nagad Wallet', type: 'mobile_wallet', subtype: 'nagad', currency: 'BDT', currentBalance: 9400, initialBalance: 8000, creditLimit: 0, color: '#EA580C', icon: 'Smartphone', isActive: 1, excludeFromNetWorth: 0 },
    { id: 'acc_seed_paypal', userId, name: 'PayPal USD', type: 'online_wallet', subtype: 'paypal', currency: 'USD', currentBalance: 640, initialBalance: 480, creditLimit: 0, color: '#0284C7', icon: 'Globe', isActive: 1, excludeFromNetWorth: 0 },
    { id: 'acc_seed_card', userId, name: 'CityBank Visa', type: 'credit_card', subtype: null, currency: 'BDT', currentBalance: 21500, initialBalance: 18500, creditLimit: 100000, statementBalance: 18500, minimumDue: 925, unbilledAmount: 3000, dueDate: isoOffset(10), color: '#1E293B', icon: 'CreditCard', isActive: 1, excludeFromNetWorth: 0 },
    { id: 'acc_seed_fdr', userId, name: 'DBBL FDR', type: 'savings', subtype: 'fdr', currency: 'BDT', currentBalance: 200000, initialBalance: 200000, creditLimit: 0, interestRate: 9.0, maturityAmount: 218000, maturityDate: isoOffset(174), color: '#0F766E', icon: 'ShieldCheck', isActive: 1, excludeFromNetWorth: 0 },
    { id: 'acc_seed_dps', userId, name: 'DBBL DPS', type: 'savings', subtype: 'dps', currency: 'BDT', currentBalance: 60000, initialBalance: 55000, creditLimit: 0, interestRate: 8.5, maturityAmount: 361000, maturityDate: isoOffset(1440), monthlyInstallment: 5000, paidInstallments: 12, totalInstallments: 60, dueDate: isoOffset(4), color: '#7C3AED', icon: 'Wallet', isActive: 1, excludeFromNetWorth: 0 },
    { id: 'acc_seed_crypto', userId, name: 'Binance Vault', type: 'crypto', subtype: 'crypto', currency: 'USDT', currentBalance: 850, initialBalance: 750, creditLimit: 0, color: '#F59E0B', icon: 'Coins', isActive: 1, excludeFromNetWorth: 0 }
  ]).onConflictDoNothing();

  // 6. Account Transfers
  await db.insert(schema.transfersTable).values([
    { id: 'trf_seed_01', userId, fromAccountId: 'acc_seed_bank', toAccountId: 'acc_seed_bkash', amount: 10000, destinationAmount: 10000, exchangeRate: 1.0, feeAmount: 0, date: isoOffset(-6), notes: 'Monthly bKash wallet top-up' },
    { id: 'trf_seed_02', userId, fromAccountId: 'acc_seed_bkash', toAccountId: 'acc_seed_cash', amount: 3000, destinationAmount: 2944.5, exchangeRate: 1.0, feeAmount: 55.5, date: isoOffset(-2), notes: 'ATM/Agent cash out (1.85% fee)' }
  ]).onConflictDoNothing();

  // 7. Budgets & Savings Pots
  await db.insert(schema.budgetsTable).values([
    { id: 'bdg_seed_food', userId, name: 'Food & Dining Guardrail', type: 'budget', targetAmount: 12000, currentAmount: 0, period: 'monthly', category: 'Food & Dining', startDate: isoOffset(-15), endDate: isoOffset(15), durationDays: 30, warningThreshold: 80, rollover: 0, notes: 'Groceries & dining out', isSpecial: 0 },
    { id: 'bdg_seed_shop', userId, name: 'Shopping Allowance', type: 'budget', targetAmount: 8000, currentAmount: 0, period: 'monthly', category: 'Shopping', startDate: isoOffset(-15), endDate: isoOffset(15), durationDays: 30, warningThreshold: 80, rollover: 1, notes: 'Electronics & apparel', isSpecial: 0 },
    { id: 'bdg_seed_snacks', userId, name: 'Coffee & Snacks', type: 'budget', targetAmount: 3000, currentAmount: 0, period: 'monthly', category: 'Snacks & Coffee', startDate: isoOffset(-15), endDate: isoOffset(15), durationDays: 30, warningThreshold: 75, rollover: 0, notes: 'Daily cafe visits', isSpecial: 0 },
    { id: 'bdg_seed_utils', userId, name: 'Utilities & Subscriptions', type: 'budget', targetAmount: 9000, currentAmount: 0, period: 'monthly', category: 'Utilities & Bills', startDate: isoOffset(-15), endDate: isoOffset(15), durationDays: 30, warningThreshold: 85, rollover: 0, notes: 'Fiber, electricity & cloud tools', isSpecial: 0 },
    { id: 'svg_seed_emergency', userId, name: '6-Month Emergency Runway', type: 'savings', targetAmount: 300000, currentAmount: 145000, category: 'Emergency Fund', startDate: isoOffset(-90), deadlineDate: isoOffset(270), isSpecial: 0 },
    { id: 'svg_seed_macbook', userId, name: 'Workstation & Studio Upgrade', type: 'savings', targetAmount: 180000, currentAmount: 72000, category: 'Tech & Gear', startDate: isoOffset(-60), deadlineDate: isoOffset(120), isSpecial: 1 }
  ]).onConflictDoNothing();

  // 8. Savings Transactions
  await db.insert(schema.savingsTransactionsTable).values([
    { id: 'stx_seed_01', savingsId: 'svg_seed_emergency', userId, accountId: 'acc_seed_bank', type: 'deposit', amount: 100000, description: 'Initial emergency reserve transfer', date: isoOffset(-60) },
    { id: 'stx_seed_02', savingsId: 'svg_seed_emergency', userId, accountId: 'acc_seed_bank', type: 'deposit', amount: 45000, description: 'Monthly surplus allocation', date: isoOffset(-12) },
    { id: 'stx_seed_03', savingsId: 'svg_seed_macbook', userId, accountId: 'acc_seed_bkash', type: 'deposit', amount: 50000, description: 'Freelance milestone deposit', date: isoOffset(-25) },
    { id: 'stx_seed_04', savingsId: 'svg_seed_macbook', userId, accountId: 'acc_seed_bank', type: 'deposit', amount: 22000, description: 'Monthly gear contribution', date: isoOffset(-5) }
  ]).onConflictDoNothing();

  // 9. Finance Ledger Transactions
  await db.insert(schema.financeTable).values([
    { id: 'fin_seed_01', userId, accountId: 'acc_seed_bank', type: 'income', amount: 120000, category: 'Salary / Wages', payee: 'OrbitSaaS Labs', description: 'Monthly executive salary allocation', date: isoOffset(-14), isSpecial: 0, tags: '["salary","recurring"]' },
    { id: 'fin_seed_02', userId, accountId: 'acc_seed_paypal', type: 'income', amount: 32000, category: 'Freelance / Client', payee: 'Enterprise Client', description: 'Product architecture advisory sprint', date: isoOffset(-8), isSpecial: 0, tags: '["client"]' },
    { id: 'fin_seed_03', userId, accountId: 'acc_seed_card', type: 'expense', amount: 4850, category: 'Shopping', payee: 'Tech Bazaar', description: 'Mechanical keyboard switches & desk mat', date: isoOffset(-1), isSpecial: 0, budgetId: 'bdg_seed_shop', tags: '["workspace"]' },
    { id: 'fin_seed_04', userId, accountId: 'acc_seed_bkash', type: 'expense', amount: 3650, category: 'Food & Dining', payee: 'Shwapno Superstore', description: 'Weekly fresh groceries and proteins', date: isoOffset(-1), isSpecial: 0, budgetId: 'bdg_seed_food', tags: '["groceries"]' },
    { id: 'fin_seed_05', userId, accountId: 'acc_seed_cash', type: 'expense', amount: 680, category: 'Snacks & Coffee', payee: 'North End Coffee', description: 'Single-origin espresso & croissants', date: isoOffset(0), isSpecial: 0, budgetId: 'bdg_seed_snacks', tags: '["coffee"]' },
    { id: 'fin_seed_06', userId, accountId: 'acc_seed_bkash', type: 'expense', amount: 2400, category: 'Utilities & Bills', payee: 'Link3 Fiber', description: 'Gigabit fiber internet renewal', date: isoOffset(-3), isSpecial: 0, budgetId: 'bdg_seed_utils', tags: '["internet"]' },
    { id: 'fin_seed_07', userId, accountId: 'acc_seed_nagad', type: 'expense', amount: 3100, category: 'Utilities & Bills', payee: 'DESCO Power', description: 'Monthly DESCO prepaid electricity', date: isoOffset(-4), isSpecial: 0, budgetId: 'bdg_seed_utils', tags: '["utility"]' },
    { id: 'fin_seed_08', userId, accountId: 'acc_seed_card', type: 'expense', amount: 1450, category: 'Subscriptions & Software', payee: 'Cloudflare', description: 'Cloudflare Workers & AI tools', date: isoOffset(-5), isSpecial: 0, budgetId: 'bdg_seed_utils', tags: '["saas"]' },
    { id: 'fin_seed_cap_01', userId, accountId: 'acc_seed_crypto', type: 'income', amount: 65000, category: 'Investments', payee: 'Capital Vault', description: 'Quarterly index dividend & yield', date: isoOffset(-10), isSpecial: 1, tags: '["capital"]' },
    { id: 'fin_seed_cap_02', userId, accountId: 'acc_seed_bank', type: 'expense', amount: 15000, category: 'Investments', payee: 'Investment Desk', description: 'Treasury bill & ETF allocation', date: isoOffset(-4), isSpecial: 1, tags: '["capital"]' }
  ]).onConflictDoNothing();

  // 10. Bills & Bill Payments
  await db.insert(schema.billsTable).values([
    { id: 'bil_seed_01', userId, accountId: 'acc_seed_bkash', name: 'Link3 Fiber 100Mbps', amount: 2400, baseAmount: 2600, discountAmount: 200, category: 'Utilities & Bills', recurrencePeriod: 'monthly', dueDate: isoOffset(5), startedAt: isoOffset(-90), durationMonths: 12, reminderDays: 3, autoPay: 1, status: 'unpaid', notes: 'Corporate bundle discount' },
    { id: 'bil_seed_02', userId, accountId: 'acc_seed_card', name: 'Cloudflare Workers Pro', amount: 2400, baseAmount: 2400, discountAmount: 0, category: 'Subscriptions & Software', recurrencePeriod: 'monthly', dueDate: isoOffset(2), startedAt: isoOffset(-180), durationMonths: 12, reminderDays: 2, autoPay: 1, status: 'unpaid', notes: 'Edge Workers & R2 storage' },
    { id: 'bil_seed_03', userId, accountId: 'acc_seed_bank', name: 'Apartment Rent & Service', amount: 18000, baseAmount: 18000, discountAmount: 0, category: 'Home & Rent', recurrencePeriod: 'monthly', dueDate: isoOffset(-2), startedAt: isoOffset(-365), durationMonths: 24, reminderDays: 5, autoPay: 0, status: 'unpaid', notes: 'Monthly landlord transfer' },
    { id: 'bil_seed_04', userId, accountId: 'acc_seed_nagad', name: 'DESCO Prepaid Electricity', amount: 3100, baseAmount: 3100, discountAmount: 0, category: 'Utilities & Bills', recurrencePeriod: 'monthly', dueDate: isoOffset(14), startedAt: isoOffset(-120), durationMonths: 12, reminderDays: 3, autoPay: 0, status: 'paid', notes: 'Paid for current cycle' }
  ]).onConflictDoNothing();

  await db.insert(schema.billPaymentsTable).values([
    { id: 'bpy_seed_01', billId: 'bil_seed_04', userId, accountId: 'acc_seed_nagad', transactionId: 'fin_seed_07', monthKey: isoOffset(0).slice(0, 7), monthLabel: 'Current Cycle', paidDate: isoOffset(-4), amountPaid: 3100, discountApplied: 0, note: 'Prepaid meter top-up' }
  ]).onConflictDoNothing();

  // 11. Loans & Loan Repayments
  await db.insert(schema.loansTable).values([
    { id: 'loan_seed_01', userId, accountId: 'acc_seed_bkash', type: 'given', personName: 'Rafiqul Islam', contactInfo: '+880 1711-004422', principalAmount: 15000, paidAmount: 5000, interestRate: 0, installmentSchedule: 'monthly', priority: 'normal', dueDate: isoOffset(18), status: 'active', notes: 'Short-term medical support' },
    { id: 'loan_seed_02', userId, accountId: 'acc_seed_bank', type: 'taken', personName: 'Tanvir Ahmed', contactInfo: '+880 1819-778899', principalAmount: 25000, paidAmount: 10000, interestRate: 0, installmentSchedule: 'monthly', priority: 'urgent', dueDate: isoOffset(9), status: 'active', notes: 'Studio camera lens bridge loan' },
    { id: 'loan_seed_03', userId, accountId: 'acc_seed_cash', type: 'given', personName: 'Nusrat Jahan', contactInfo: '+880 1912-332211', principalAmount: 4000, paidAmount: 4000, interestRate: 0, installmentSchedule: 'one_time', priority: 'normal', dueDate: isoOffset(-15), status: 'settled', notes: 'Returned in full' }
  ]).onConflictDoNothing();

  await db.insert(schema.loanRepaymentsTable).values([
    { id: 'lrp_seed_01', loanId: 'loan_seed_01', userId, accountId: 'acc_seed_bkash', amount: 5000, date: isoOffset(-10), note: 'First installment received via bKash' },
    { id: 'lrp_seed_02', loanId: 'loan_seed_02', userId, accountId: 'acc_seed_bank', amount: 10000, date: isoOffset(-7), note: 'First partial repayment sent' },
    { id: 'lrp_seed_03', loanId: 'loan_seed_03', userId, accountId: 'acc_seed_cash', amount: 4000, date: isoOffset(-15), note: 'Full cash settlement' }
  ]).onConflictDoNothing();

  // 12. Quick Templates
  await db.insert(schema.financeTemplatesTable).values([
    { id: 'tpl_seed_01', userId, accountId: 'acc_seed_bank', title: 'Monthly Salary', type: 'income', amount: 120000, category: 'Salary / Wages', payee: 'OrbitSaaS Labs', description: 'Monthly salary credit', isSpecial: 0, usageCount: 6 },
    { id: 'tpl_seed_02', userId, accountId: 'acc_seed_bkash', title: 'Groceries & Dining', type: 'expense', amount: 1500, category: 'Food & Dining', payee: 'Shwapno Superstore', description: 'Fresh groceries run', isSpecial: 0, usageCount: 14 },
    { id: 'tpl_seed_03', userId, accountId: 'acc_seed_cash', title: 'Coffee & Snacks', type: 'expense', amount: 280, category: 'Snacks & Coffee', payee: 'North End Coffee', description: 'Daily espresso & snack', isSpecial: 0, usageCount: 21 },
    { id: 'tpl_seed_04', userId, accountId: 'acc_seed_bank', title: 'Home Rent & Service', type: 'expense', amount: 18000, category: 'Home & Rent', payee: 'Landlord', description: 'Monthly apartment rent', isSpecial: 0, usageCount: 12 },
    { id: 'tpl_seed_05', userId, accountId: 'acc_seed_cash', title: 'Metro & Commute', type: 'expense', amount: 250, category: 'Travel & Transport', payee: 'Metro Rail', description: 'Daily city transit', isSpecial: 0, usageCount: 18 }
  ]).onConflictDoNothing();

  // 13. Mind Study Folders, Keep Notes, Study Canvases & SM-2 Flashcards
  await db.insert(schema.noteFoldersTable).values([
    { id: 'nfld_seed_uni', userId, name: 'University', parentFolderId: null, color: '#8b5cf6', icon: 'graduation-cap', orderIndex: 0, isCollapsed: 0 },
    { id: 'nfld_seed_math', userId, name: 'Calculus & Linear Algebra', parentFolderId: 'nfld_seed_uni', color: '#06b6d4', icon: 'sigma', orderIndex: 1, isCollapsed: 0 },
    { id: 'nfld_seed_cs', userId, name: 'Systems & AI', parentFolderId: 'nfld_seed_uni', color: '#6366f1', icon: 'cpu', orderIndex: 2, isCollapsed: 0 },
    { id: 'nfld_seed_personal', userId, name: 'Personal Ideas', parentFolderId: null, color: '#10b981', icon: 'sparkles', orderIndex: 3, isCollapsed: 0 }
  ]).onConflictDoNothing();

  await db.insert(schema.notesTable).values([
    {
      id: 'note_seed_cornell_01',
      userId,
      folderId: 'nfld_seed_math',
      title: 'Eigenvalues & Spectral Theorem (Cornell)',
      content: 'Summary: Symmetric matrices always have real eigenvalues and orthogonal eigenvectors, allowing clean diagonalization A = QΛQᵀ.',
      noteType: 'study_canvas',
      paperPattern: 'cornell',
      paperColor: '#FFFFFF',
      studySubject: 'MATH 204',
      tags: '["study","cornell","linear-algebra"]',
      isPinned: 1,
      isFavorite: 1,
      color: 'violet',
      serialNumber: 1,
      lastOpenedAt: new Date().toISOString()
    },
    {
      id: 'note_seed_keep_03',
      userId,
      folderId: 'nfld_seed_personal',
      title: 'Midterm Exam Checklist',
      content: 'Focus on active recall & past paper drills before Friday.',
      noteType: 'checklist',
      checklistJson: JSON.stringify([
        { id: 'chk_1', text: 'Complete 20 SM-2 Linear Algebra flashcards', checked: true },
        { id: 'chk_2', text: 'Annotate lecture 7 slides in Study Canvas', checked: false },
        { id: 'chk_3', text: 'Summarize Raft quorum invariants in Cornell sheet', checked: false }
      ]),
      paperPattern: 'none',
      paperColor: '#FFFFFF',
      studySubject: 'Exam Prep',
      tags: '["checklist","midterm"]',
      isPinned: 1,
      isFavorite: 0,
      color: 'cyan',
      serialNumber: 3,
      lastOpenedAt: new Date().toISOString()
    }
  ]).onConflictDoNothing();

  // Flashcards remain user-created so the Cards tab stays clean until created.

  // Focus OS starter timers, settings & sample sessions for dev account
  await db.insert(schema.focusTimersTable).values([
    {
      id: 'ft_seed_deepwork',
      userId,
      name: 'Deep Work',
      icon: 'flame',
      monogram: null,
      color: '#8b5cf6',
      mode: 'pomodoro',
      defaultMinutes: 40,
      shortBreakMinutes: 8,
      longBreakMinutes: 20,
      isPinned: 1,
      sortOrder: 0,
      archived: 0
    },
    {
      id: 'ft_seed_study',
      userId,
      name: 'Study',
      icon: 'book-open',
      monogram: null,
      color: '#10b981',
      mode: 'pomodoro',
      defaultMinutes: 25,
      shortBreakMinutes: 5,
      longBreakMinutes: 15,
      isPinned: 1,
      sortOrder: 1,
      archived: 0
    },
    {
      id: 'ft_seed_exam',
      userId,
      name: 'Exam Prep',
      icon: 'graduation-cap',
      monogram: null,
      color: '#6366f1',
      mode: 'stopwatch',
      defaultMinutes: 60,
      shortBreakMinutes: 10,
      longBreakMinutes: 20,
      isPinned: 0,
      sortOrder: 2,
      archived: 0
    }
  ]).onConflictDoNothing();

  await db.insert(schema.focusSettingsTable).values({
    userId,
    pomoMinutes: 25,
    shortBreakMinutes: 5,
    longBreakMinutes: 15,
    longBreakInterval: 4,
    dailyGoalMinutes: 120,
    syncAcrossDevices: 1,
    uiSfxEnabled: 1
  }).onConflictDoNothing();

  await db.insert(schema.focusSessionsTable).values([
    {
      id: 'fs_seed_01',
      userId,
      type: 'pomodoro',
      durationMinutes: 40,
      durationSeconds: 2400,
      plannedSeconds: 2400,
      timerId: 'ft_seed_deepwork',
      taskId: 'tsk_sample_01',
      label: 'Deep Work',
      startedAt: `${isoOffset(0)}T08:30:00.000Z`,
      endedAt: `${isoOffset(0)}T09:10:00.000Z`,
      status: 'completed',
      completed: 1,
      flowRating: 3,
      ambientSound: 'ambient_pad,rain',
      deviceType: 'web'
    },
    {
      id: 'fs_seed_02',
      userId,
      type: 'pomodoro',
      durationMinutes: 25,
      durationSeconds: 1500,
      plannedSeconds: 1500,
      timerId: 'ft_seed_study',
      mindNoteId: 'note_seed_cornell_01',
      label: 'Eigenvalues & Spectral Theorem (Cornell)',
      startedAt: `${isoOffset(-1)}T19:00:00.000Z`,
      endedAt: `${isoOffset(-1)}T19:25:00.000Z`,
      status: 'completed',
      completed: 1,
      flowRating: 3,
      ambientSound: 'zen_drone,stream',
      deviceType: 'mobile'
    }
  ]).onConflictDoNothing();

  console.log('✅ LifeSolver Database seed complete.');
}
