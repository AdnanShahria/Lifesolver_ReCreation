-- LifeSolver Comprehensive Development Database Seed
-- Populates Master User (password: Password123!), default settings, and complete Finance OS data across all tables

-- 1. Master User
INSERT OR IGNORE INTO users (
  id, name, email, password_hash, password_salt, preferences, avatar_url, is_verified, created_at
) VALUES (
  'usr_orbit_master_01',
  'Adnan Shahria',
  'adnan@orbit.dev',
  'e7e8e0e39f6cc18d0091b74e37f84bd51ec92f2f088b8796fcb9ad25bebcfb03',
  '316507852b7a98da430be9d1779fd454',
  '{"theme": "dark"}',
  NULL,
  1,
  datetime('now')
);

-- 2. User Settings
INSERT OR IGNORE INTO settings (
  id, user_id, theme, currency, language, notifications_enabled, monthly_budget, dock_shortcuts, updated_at
) VALUES (
  'set_orbit_master_01',
  'usr_orbit_master_01',
  'dark',
  'BDT',
  'en',
  1,
  35000,
  '["planner", "mind", "finance", "health", "focus"]',
  datetime('now')
);

-- 3. Elite Subscription
INSERT OR IGNORE INTO subscriptions (
  id, user_id, plan_id, status, created_at, updated_at
) VALUES (
  'sub_orbit_master_01',
  'usr_orbit_master_01',
  'elite',
  'active',
  datetime('now'),
  datetime('now')
);

-- 4. Planner Folders, Lists, Kanban Columns, Tasks & Subtasks
INSERT OR IGNORE INTO task_folders (
  id, user_id, name, order_index, is_collapsed, created_at
) VALUES
('fld_seed_work', 'usr_orbit_master_01', 'Work & Projects', 0, 0, datetime('now')),
('fld_seed_personal', 'usr_orbit_master_01', 'Personal Life', 1, 0, datetime('now'));

INSERT OR IGNORE INTO task_lists (
  id, user_id, name, color, icon, folder_id, is_inbox, view_mode, order_index, is_archived, created_at
) VALUES
('lst_seed_inbox', 'usr_orbit_master_01', 'Inbox', '#8b5cf6', 'inbox', NULL, 1, 'list', 0, 0, datetime('now')),
('lst_seed_sprint', 'usr_orbit_master_01', 'Product Sprint', '#6366f1', 'rocket', 'fld_seed_work', 0, 'kanban', 1, 0, datetime('now')),
('lst_seed_habits', 'usr_orbit_master_01', 'Daily Habits', '#10b981', 'check-circle', 'fld_seed_personal', 0, 'list', 2, 0, datetime('now')),
('lst_seed_learning', 'usr_orbit_master_01', 'Learning', '#06b6d4', 'book-open', 'fld_seed_personal', 0, 'list', 3, 0, datetime('now'));

INSERT OR IGNORE INTO task_columns (
  id, list_id, name, order_index
) VALUES
('col_seed_backlog', 'lst_seed_sprint', 'Backlog', 0),
('col_seed_doing', 'lst_seed_sprint', 'Doing', 1),
('col_seed_review', 'lst_seed_sprint', 'Review', 2);

INSERT OR IGNORE INTO tasks (
  id, user_id, list_id, column_id, title, description, status, priority, kind, due_date, start_time, end_time, estimated_duration, actual_duration, recurrence_rule, progress, labels, order_index, created_at
) VALUES
('tsk_sample_01', 'usr_orbit_master_01', 'lst_seed_sprint', 'col_seed_review', 'Architect Cloudflare D1 Relational Engine', 'Verify all tables with foreign keys and compound indexes', 'done', 'high', 'TEXT', date('now'), NULL, NULL, 90, 90, NULL, 100, '["architecture","d1"]', 0, datetime('now')),
('tsk_sample_02', 'usr_orbit_master_01', 'lst_seed_sprint', 'col_seed_review', 'Build Cyber-Violet Authentication System', 'Web Crypto PBKDF2 with 100,000 iterations & HMAC-SHA256 JWTs', 'done', 'high', 'TEXT', date('now'), NULL, NULL, 120, 120, NULL, 100, '["auth","security"]', 1, datetime('now')),
('tsk_sample_03', 'usr_orbit_master_01', 'lst_seed_sprint', 'col_seed_doing', 'Connect Planner Kanban & Time Blocking', 'Hierarchical subtasks with drag-and-drop orchestration', 'in_progress', 'medium', 'CHECKLIST', date('now', '+1 day'), '14:00', '15:00', 60, 15, NULL, 33, '["planner","kanban"]', 2, datetime('now')),
('tsk_sample_04', 'usr_orbit_master_01', 'lst_seed_sprint', 'col_seed_doing', 'Ship Planner Media & Voice Capture', 'R2 image attachments and Workers AI Whisper voice transcription', 'in_progress', 'urgent', 'TEXT', date('now'), '10:00', '11:30', 90, 30, NULL, 50, '["r2","ai"]', 3, datetime('now')),
('tsk_sample_05', 'usr_orbit_master_01', 'lst_seed_sprint', 'col_seed_backlog', 'Polish Calendar Time-Blocking Drag Targets', 'Snap 15-minute intervals and respect user timezone offsets', 'todo', 'medium', 'TEXT', date('now', '+2 days'), NULL, NULL, 45, 0, NULL, 0, '["calendar","ui"]', 4, datetime('now')),
('tsk_sample_06', 'usr_orbit_master_01', 'lst_seed_inbox', NULL, 'Q4 Product Roadmap Ideas', 'Capture mobile offline sync, OrbitMail digest, and focus mode enhancements', 'todo', 'low', 'NOTE', NULL, NULL, NULL, 30, 0, NULL, 0, '["notes","roadmap"]', 0, datetime('now')),
('tsk_sample_07', 'usr_orbit_master_01', 'lst_seed_habits', NULL, 'Evening Wind-Down & Tomorrow Prep', 'Review top 3 priorities and clear Inbox before sleep', 'todo', 'medium', 'CHECKLIST', date('now'), '21:30', '22:00', 30, 0, 'daily', 0, '["routine","evening"]', 0, datetime('now')),
('tsk_sample_08', 'usr_orbit_master_01', 'lst_seed_learning', NULL, 'Study Cloudflare Workers AI Whisper & Vectorize', 'Benchmark edge audio transcription latency and embedding search', 'todo', 'medium', 'TEXT', date('now', '+3 days'), NULL, NULL, 60, 0, NULL, 0, '["cloudflare","ai"]', 0, datetime('now'));

-- Repair legacy seed rows if already present from earlier seed runs
UPDATE tasks SET status = 'in_progress' WHERE status = 'in-progress';
UPDATE tasks SET list_id = 'lst_seed_sprint', column_id = 'col_seed_review', labels = COALESCE(labels, '["architecture","d1"]') WHERE id = 'tsk_sample_01' AND list_id IS NULL;
UPDATE tasks SET list_id = 'lst_seed_sprint', column_id = 'col_seed_review', labels = COALESCE(labels, '["auth","security"]') WHERE id = 'tsk_sample_02' AND list_id IS NULL;
UPDATE tasks SET list_id = 'lst_seed_sprint', column_id = 'col_seed_doing', kind = 'CHECKLIST', labels = COALESCE(labels, '["planner","kanban"]'), progress = 33 WHERE id = 'tsk_sample_03' AND list_id IS NULL;

INSERT OR IGNORE INTO task_subtasks (
  id, task_id, title, is_completed, order_index, due_date, created_at
) VALUES
('sub_sample_01', 'tsk_sample_03', 'Wire Kanban column drag-and-drop API', 1, 0, date('now'), datetime('now')),
('sub_sample_02', 'tsk_sample_03', 'Sync task progress rollup with subtask toggles', 0, 1, date('now', '+1 day'), datetime('now')),
('sub_sample_03', 'tsk_sample_03', 'Verify mobile quick-add sheet task creation', 0, 2, date('now', '+1 day'), datetime('now')),
('sub_sample_04', 'tsk_sample_04', 'Add R2 image upload endpoint and /cdn route', 1, 0, date('now'), datetime('now')),
('sub_sample_05', 'tsk_sample_04', 'Hook Workers AI Whisper transcription fallback', 0, 1, date('now'), datetime('now')),
('sub_sample_06', 'tsk_sample_07', 'Review tomorrow top 3 priorities', 0, 0, date('now'), datetime('now')),
('sub_sample_07', 'tsk_sample_07', 'Clear Inbox to zero', 0, 1, date('now'), datetime('now'));

-- 5. Sample Habits
INSERT OR IGNORE INTO habits (
  id, user_id, habit_name, frequency, streak_count, best_streak, created_at
) VALUES
('hbt_sample_01', 'usr_orbit_master_01', 'Morning Deep Work Session (90m)', 'daily', 12, 18, datetime('now')),
('hbt_sample_02', 'usr_orbit_master_01', 'Cardio & Strength Training', 'daily', 5, 21, datetime('now')),
('hbt_sample_03', 'usr_orbit_master_01', 'Hydration Goal (3.5L)', 'daily', 14, 14, datetime('now'));

-- 6. Finance Categories (All Core & Custom Categories)
INSERT OR IGNORE INTO finance_categories (id, user_id, name, type, color, icon_key, is_custom, is_hidden, order_index) VALUES
('cat_seed_01', 'usr_orbit_master_01', 'Shopping', 'expense', '#f59e0b', 'ShoppingBag', 0, 0, 1),
('cat_seed_02', 'usr_orbit_master_01', 'Food & Dining', 'expense', '#f43f5e', 'Utensils', 0, 0, 2),
('cat_seed_03', 'usr_orbit_master_01', 'Snacks & Coffee', 'expense', '#f97316', 'Coffee', 0, 0, 3),
('cat_seed_04', 'usr_orbit_master_01', 'Beauty & Health', 'expense', '#ec4899', 'Heart', 0, 0, 4),
('cat_seed_05', 'usr_orbit_master_01', 'Pets', 'expense', '#14b8a6', 'HeartHandshake', 0, 0, 5),
('cat_seed_06', 'usr_orbit_master_01', 'Home & Rent', 'expense', '#6366f1', 'Home', 0, 0, 6),
('cat_seed_07', 'usr_orbit_master_01', 'Utilities & Bills', 'expense', '#06b6d4', 'Zap', 0, 0, 7),
('cat_seed_08', 'usr_orbit_master_01', 'Subscriptions & Software', 'expense', '#8b5cf6', 'Tv', 0, 0, 8),
('cat_seed_09', 'usr_orbit_master_01', 'Travel & Transport', 'expense', '#3b82f6', 'Car', 0, 0, 9),
('cat_seed_10', 'usr_orbit_master_01', 'Entertainment', 'expense', '#a855f7', 'Gamepad2', 0, 0, 10),
('cat_seed_11', 'usr_orbit_master_01', 'Investments', 'both', '#10b981', 'TrendingUp', 0, 0, 11),
('cat_seed_12', 'usr_orbit_master_01', 'Salary / Wages', 'income', '#10b981', 'Briefcase', 0, 0, 12),
('cat_seed_13', 'usr_orbit_master_01', 'Freelance / Client', 'income', '#06b6d4', 'DollarSign', 0, 0, 13),
('cat_seed_14', 'usr_orbit_master_01', 'Gift', 'both', '#ec4899', 'Gift', 0, 0, 14),
('cat_seed_15', 'usr_orbit_master_01', 'Donate & Charity', 'expense', '#14b8a6', 'HeartHandshake', 0, 0, 15),
('cat_seed_16', 'usr_orbit_master_01', 'Debt / Loans', 'both', '#6366f1', 'BookOpen', 0, 0, 16),
('cat_seed_17', 'usr_orbit_master_01', 'Miscellaneous', 'both', '#71717a', 'Tag', 0, 0, 17);

-- 7. Financial Accounts (Cash, Bank, Mobile Wallets, Online Wallet, Credit Card, FDR, DPS, Crypto)
INSERT OR IGNORE INTO financial_accounts (
  id, user_id, name, type, subtype, currency, current_balance, initial_balance,
  credit_limit, statement_balance, minimum_due, unbilled_amount, due_date,
  interest_rate, maturity_amount, maturity_date, monthly_installment, paid_installments, total_installments,
  color, icon, notes, is_active, exclude_from_net_worth
) VALUES
('acc_seed_cash', 'usr_orbit_master_01', 'Cash Wallet', 'cash', 'cash', 'BDT', 4250, 5000, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, '#059669', 'Banknote', 'Everyday cash on hand', 1, 0),
('acc_seed_bank', 'usr_orbit_master_01', 'CityBank Checking', 'bank', 'bank', 'BDT', 78200, 50000, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, '#1D4ED8', 'Building2', 'Primary salary & bill payment bank account', 1, 0),
('acc_seed_bkash', 'usr_orbit_master_01', 'bKash Personal', 'mobile_wallet', 'bkash', 'BDT', 18500, 12000, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, '#BE123C', 'Smartphone', 'Instant mobile wallet & merchant payments', 1, 0),
('acc_seed_nagad', 'usr_orbit_master_01', 'Nagad Wallet', 'mobile_wallet', 'nagad', 'BDT', 9400, 8000, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, '#EA580C', 'Smartphone', 'Utility & mobile recharge wallet', 1, 0),
('acc_seed_paypal', 'usr_orbit_master_01', 'PayPal USD', 'online_wallet', 'paypal', 'USD', 640, 480, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, '#0284C7', 'Globe', 'International SaaS & client payouts', 1, 0),
('acc_seed_card', 'usr_orbit_master_01', 'CityBank Visa', 'credit_card', NULL, 'BDT', 21500, 18500, 100000, 18500, 925, 3000, date('now', '+10 days'), NULL, NULL, NULL, NULL, NULL, NULL, '#1E293B', 'CreditCard', 'Primary rewards credit card', 1, 0),
('acc_seed_fdr', 'usr_orbit_master_01', 'DBBL FDR', 'savings', 'fdr', 'BDT', 200000, 200000, 0, NULL, NULL, NULL, NULL, 9.0, 218000, date('now', '+174 days'), NULL, NULL, NULL, '#0F766E', 'ShieldCheck', '12-month fixed deposit certificate', 1, 0),
('acc_seed_dps', 'usr_orbit_master_01', 'DBBL DPS', 'savings', 'dps', 'BDT', 60000, 55000, 0, NULL, NULL, NULL, date('now', '+4 days'), 8.5, 361000, date('now', '+1440 days'), 5000, 12, 60, '#7C3AED', 'Wallet', 'Monthly deposit pension scheme', 1, 0),
('acc_seed_crypto', 'usr_orbit_master_01', 'Binance Vault', 'crypto', 'crypto', 'USDT', 850, 750, 0, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, '#F59E0B', 'Coins', 'Liquid stablecoin reserve', 1, 0);

-- 8. Inter-Account Transfers
INSERT OR IGNORE INTO account_transfers (
  id, user_id, from_account_id, to_account_id, amount, destination_amount, exchange_rate, fee_amount, date, notes
) VALUES
('trf_seed_01', 'usr_orbit_master_01', 'acc_seed_bank', 'acc_seed_bkash', 10000, 10000, 1.0, 0, date('now', '-6 days'), 'Monthly bKash wallet top-up'),
('trf_seed_02', 'usr_orbit_master_01', 'acc_seed_bkash', 'acc_seed_cash', 3000, 2944.5, 1.0, 55.5, date('now', '-2 days'), 'ATM/Agent cash out (1.85% fee)');

-- 9. Budgets & Savings Pots
INSERT OR IGNORE INTO budgets (
  id, user_id, name, type, target_amount, current_amount, period, category, start_date, end_date, deadline_date, duration_days, warning_threshold, rollover, notes, is_special
) VALUES
('bdg_seed_food', 'usr_orbit_master_01', 'Food & Dining Guardrail', 'budget', 12000, 0, 'monthly', 'Food & Dining', date('now', 'start of month'), date('now', 'start of month', '+1 month', '-1 day'), NULL, 30, 80, 0, 'Groceries, dining out & meal prep', 0),
('bdg_seed_shop', 'usr_orbit_master_01', 'Shopping Allowance', 'budget', 8000, 0, 'monthly', 'Shopping', date('now', 'start of month'), date('now', 'start of month', '+1 month', '-1 day'), NULL, 30, 80, 1, 'Apparel, electronics & accessories', 0),
('bdg_seed_snacks', 'usr_orbit_master_01', 'Coffee & Snacks', 'budget', 3000, 0, 'monthly', 'Snacks & Coffee', date('now', 'start of month'), date('now', 'start of month', '+1 month', '-1 day'), NULL, 30, 75, 0, 'Cafe runs & quick snacks', 0),
('bdg_seed_utils', 'usr_orbit_master_01', 'Utilities & Subscriptions', 'budget', 9000, 0, 'monthly', 'Utilities & Bills', date('now', 'start of month'), date('now', 'start of month', '+1 month', '-1 day'), NULL, 30, 85, 0, 'Fiber internet, electricity & cloud stack', 0),
('bdg_seed_ent', 'usr_orbit_master_01', 'Entertainment & Leisure', 'budget', 4500, 0, 'monthly', 'Entertainment', date('now', 'start of month'), date('now', 'start of month', '+1 month', '-1 day'), NULL, 30, 80, 0, 'Movies, gaming & events', 0),
('svg_seed_emergency', 'usr_orbit_master_01', '6-Month Emergency Runway', 'savings', 300000, 145000, NULL, 'Emergency Fund', date('now', '-90 days'), NULL, date('now', '+270 days'), 365, 80, 0, 'Core liquid safety net', 0),
('svg_seed_macbook', 'usr_orbit_master_01', 'Workstation & Studio Upgrade', 'savings', 180000, 72000, NULL, 'Tech & Gear', date('now', '-60 days'), NULL, date('now', '+120 days'), 180, 80, 0, 'Next-gen MacBook Pro fund', 1);

-- 10. Savings Transactions
INSERT OR IGNORE INTO savings_transactions (id, savings_id, user_id, account_id, type, amount, description, date) VALUES
('stx_seed_01', 'svg_seed_emergency', 'usr_orbit_master_01', 'acc_seed_bank', 'deposit', 100000, 'Initial emergency reserve transfer', date('now', '-60 days')),
('stx_seed_02', 'svg_seed_emergency', 'usr_orbit_master_01', 'acc_seed_bank', 'deposit', 45000, 'Monthly surplus allocation', date('now', '-12 days')),
('stx_seed_03', 'svg_seed_macbook', 'usr_orbit_master_01', 'acc_seed_bkash', 'deposit', 50000, 'Freelance milestone deposit', date('now', '-25 days')),
('stx_seed_04', 'svg_seed_macbook', 'usr_orbit_master_01', 'acc_seed_bank', 'deposit', 22000, 'Monthly gear contribution', date('now', '-5 days'));

-- 11. Finance Ledger Entries (Current Month + Historical Months for Analytics & Cashflow Charts)
INSERT OR IGNORE INTO finance (
  id, user_id, account_id, type, amount, category, description, payee, date, is_special, budget_id, tags
) VALUES
-- Current Month Regular Income & Expenses
('fin_seed_01', 'usr_orbit_master_01', 'acc_seed_bank', 'income', 120000, 'Salary / Wages', 'Monthly executive salary allocation', 'OrbitSaaS Labs', date('now', '-14 days'), 0, NULL, '["salary","recurring"]'),
('fin_seed_02', 'usr_orbit_master_01', 'acc_seed_paypal', 'income', 32000, 'Freelance / Client', 'Product architecture advisory sprint', 'Enterprise Client', date('now', '-8 days'), 0, NULL, '["client","consulting"]'),
('fin_seed_03', 'usr_orbit_master_01', 'acc_seed_card', 'expense', 4850, 'Shopping', 'Mechanical keyboard switches & desk mat', 'Tech Bazaar', date('now', '-1 days'), 0, 'bdg_seed_shop', '["workspace"]'),
('fin_seed_04', 'usr_orbit_master_01', 'acc_seed_bkash', 'expense', 3650, 'Food & Dining', 'Weekly fresh groceries and proteins', 'Shwapno Superstore', date('now', '-1 days'), 0, 'bdg_seed_food', '["groceries"]'),
('fin_seed_05', 'usr_orbit_master_01', 'acc_seed_cash', 'expense', 680, 'Snacks & Coffee', 'Single-origin espresso & croissants', 'North End Coffee', date('now'), 0, 'bdg_seed_snacks', '["coffee"]'),
('fin_seed_06', 'usr_orbit_master_01', 'acc_seed_bkash', 'expense', 2400, 'Utilities & Bills', 'Gigabit fiber internet renewal', 'Link3 Fiber', date('now', '-3 days'), 0, 'bdg_seed_utils', '["internet"]'),
('fin_seed_07', 'usr_orbit_master_01', 'acc_seed_nagad', 'expense', 3100, 'Utilities & Bills', 'Monthly DESCO prepaid electricity', 'DESCO Power', date('now', '-4 days'), 0, 'bdg_seed_utils', '["utility"]'),
('fin_seed_08', 'usr_orbit_master_01', 'acc_seed_card', 'expense', 1450, 'Subscriptions & Software', 'Cloudflare Workers & AI tools', 'Cloudflare', date('now', '-5 days'), 0, 'bdg_seed_utils', '["saas","cloud"]'),
('fin_seed_09', 'usr_orbit_master_01', 'acc_seed_cash', 'expense', 1250, 'Travel & Transport', 'Metro rail & Uber rides', 'Metro / Uber', date('now', '-2 days'), 0, NULL, '["commute"]'),
('fin_seed_10', 'usr_orbit_master_01', 'acc_seed_bkash', 'expense', 1800, 'Entertainment', 'IMAX tickets & weekend dinner', 'Star Cineplex', date('now', '-6 days'), 0, 'bdg_seed_ent', '["weekend"]'),
('fin_seed_11', 'usr_orbit_master_01', 'acc_seed_cash', 'expense', 1400, 'Beauty & Health', 'Pharmacy & gym supplements', 'Lazz Pharma', date('now', '-7 days'), 0, NULL, '["health"]'),
('fin_seed_12', 'usr_orbit_master_01', 'acc_seed_bkash', 'expense', 950, 'Pets', 'Cat food & litter refill', 'PetZone BD', date('now', '-9 days'), 0, NULL, '["pets"]'),
-- Special / Capital Ledger Entries
('fin_seed_cap_01', 'usr_orbit_master_01', 'acc_seed_crypto', 'income', 65000, 'Investments', 'Quarterly index dividend & yield', 'Capital Vault', date('now', '-10 days'), 1, NULL, '["capital","dividend"]'),
('fin_seed_cap_02', 'usr_orbit_master_01', 'acc_seed_bank', 'expense', 15000, 'Investments', 'Treasury bill & ETF allocation', 'Investment Desk', date('now', '-4 days'), 1, NULL, '["capital","etf"]'),
-- Previous Months (MoM & 6-Month Cashflow Chart Data)
('fin_seed_m1_inc', 'usr_orbit_master_01', 'acc_seed_bank', 'income', 135000, 'Salary / Wages', 'Last month salary & bonus', 'OrbitSaaS Labs', date('now', '-1 month', 'start of month', '+4 days'), 0, NULL, '["salary"]'),
('fin_seed_m1_exp1', 'usr_orbit_master_01', 'acc_seed_bkash', 'expense', 9400, 'Food & Dining', 'Last month groceries & dining', 'Supermarket', date('now', '-1 month', 'start of month', '+8 days'), 0, NULL, '["food"]'),
('fin_seed_m1_exp2', 'usr_orbit_master_01', 'acc_seed_card', 'expense', 6200, 'Shopping', 'Running shoes & apparel', 'Apex / Zara', date('now', '-1 month', 'start of month', '+12 days'), 0, NULL, '["shopping"]'),
('fin_seed_m1_exp3', 'usr_orbit_master_01', 'acc_seed_bank', 'expense', 18000, 'Home & Rent', 'Apartment rent', 'Landlord', date('now', '-1 month', 'start of month', '+2 days'), 0, NULL, '["rent"]'),
('fin_seed_m2_inc', 'usr_orbit_master_01', 'acc_seed_bank', 'income', 122000, 'Salary / Wages', '2 months ago salary', 'OrbitSaaS Labs', date('now', '-2 months', 'start of month', '+4 days'), 0, NULL, '["salary"]'),
('fin_seed_m2_exp', 'usr_orbit_master_01', 'acc_seed_bank', 'expense', 41500, 'Home & Rent', 'Rent, utilities & groceries', 'Monthly Living', date('now', '-2 months', 'start of month', '+10 days'), 0, NULL, '["living"]'),
('fin_seed_m3_inc', 'usr_orbit_master_01', 'acc_seed_bank', 'income', 140000, 'Salary / Wages', '3 months ago salary + freelance', 'OrbitSaaS Labs', date('now', '-3 months', 'start of month', '+5 days'), 0, NULL, '["salary"]'),
('fin_seed_m3_exp', 'usr_orbit_master_01', 'acc_seed_bank', 'expense', 48000, 'Food & Dining', 'Living & travel expenses', 'Monthly Living', date('now', '-3 months', 'start of month', '+14 days'), 0, NULL, '["living"]'),
('fin_seed_m4_inc', 'usr_orbit_master_01', 'acc_seed_bank', 'income', 118000, 'Salary / Wages', '4 months ago salary', 'OrbitSaaS Labs', date('now', '-4 months', 'start of month', '+5 days'), 0, NULL, '["salary"]'),
('fin_seed_m4_exp', 'usr_orbit_master_01', 'acc_seed_bank', 'expense', 39200, 'Utilities & Bills', 'Bills & dining', 'Monthly Living', date('now', '-4 months', 'start of month', '+11 days'), 0, NULL, '["living"]');

-- 12. Recurring Bills & Subscriptions + Bill Payments
INSERT OR IGNORE INTO bills (
  id, user_id, account_id, name, amount, base_amount, discount_amount, category, recurrence_period, due_date, started_at, duration_months, reminder_days, auto_pay, status, notes, price_history
) VALUES
('bil_seed_01', 'usr_orbit_master_01', 'acc_seed_bkash', 'Link3 Fiber 100Mbps', 2400, 2600, 200, 'Utilities & Bills', 'monthly', date('now', '+5 days'), date('now', '-90 days'), 12, 3, 1, 'unpaid', 'Corporate bundle discount', '[{"date":"2026-09-01","amount":2600,"note":"Standard plan"},{"date":"2026-10-01","amount":2400,"note":"Loyalty discount"}]'),
('bil_seed_02', 'usr_orbit_master_01', 'acc_seed_card', 'Cloudflare Workers Pro', 2400, 2400, 0, 'Subscriptions & Software', 'monthly', date('now', '+2 days'), date('now', '-180 days'), 12, 2, 1, 'unpaid', 'Edge Workers & R2 storage', '[]'),
('bil_seed_03', 'usr_orbit_master_01', 'acc_seed_bank', 'Apartment Rent & Service', 18000, 18000, 0, 'Home & Rent', 'monthly', date('now', '-2 days'), date('now', '-365 days'), 24, 5, 0, 'unpaid', 'Monthly landlord transfer', '[]'),
('bil_seed_04', 'usr_orbit_master_01', 'acc_seed_nagad', 'DESCO Prepaid Electricity', 3100, 3100, 0, 'Utilities & Bills', 'monthly', date('now', '+14 days'), date('now', '-120 days'), 12, 3, 0, 'paid', 'Paid for current cycle', '[]');

INSERT OR IGNORE INTO bill_payments (
  id, bill_id, user_id, account_id, transaction_id, month_key, month_label, paid_date, amount_paid, discount_applied, note
) VALUES
('bpy_seed_01', 'bil_seed_04', 'usr_orbit_master_01', 'acc_seed_nagad', 'fin_seed_07', strftime('%Y-%m', 'now'), 'Current Cycle', date('now', '-4 days'), 3100, 0, 'Prepaid meter top-up'),
('bpy_seed_02', 'bil_seed_01', 'usr_orbit_master_01', 'acc_seed_bkash', 'fin_seed_06', strftime('%Y-%m', 'now', '-1 month'), 'Previous Cycle', date('now', '-1 month'), 2400, 200, 'Loyalty rate applied');

-- 13. Loans (Given / Receivable & Taken / Payable) + Repayments
INSERT OR IGNORE INTO loans (
  id, user_id, account_id, type, person_name, contact_info, principal_amount, paid_amount, interest_rate, installment_schedule, priority, due_date, status, notes
) VALUES
('loan_seed_01', 'usr_orbit_master_01', 'acc_seed_bkash', 'given', 'Rafiqul Islam', '+880 1711-004422', 15000, 5000, 0, 'monthly', 'normal', date('now', '+18 days'), 'active', 'Short-term medical support'),
('loan_seed_02', 'usr_orbit_master_01', 'acc_seed_bank', 'taken', 'Tanvir Ahmed', '+880 1819-778899', 25000, 10000, 0, 'monthly', 'urgent', date('now', '+9 days'), 'active', 'Studio camera lens bridge loan'),
('loan_seed_03', 'usr_orbit_master_01', 'acc_seed_cash', 'given', 'Nusrat Jahan', '+880 1912-332211', 4000, 4000, 0, 'one_time', 'normal', date('now', '-15 days'), 'settled', 'Returned in full');

INSERT OR IGNORE INTO loan_repayments (
  id, loan_id, user_id, account_id, transaction_id, amount, date, note
) VALUES
('lrp_seed_01', 'loan_seed_01', 'usr_orbit_master_01', 'acc_seed_bkash', NULL, 5000, date('now', '-10 days'), 'First installment received via bKash'),
('lrp_seed_02', 'loan_seed_02', 'usr_orbit_master_01', 'acc_seed_bank', NULL, 10000, date('now', '-7 days'), 'First partial repayment sent'),
('lrp_seed_03', 'loan_seed_03', 'usr_orbit_master_01', 'acc_seed_cash', NULL, 4000, date('now', '-15 days'), 'Full cash settlement');

-- 14. Quick Transaction Templates
INSERT OR IGNORE INTO finance_templates (
  id, user_id, account_id, title, type, amount, category, payee, description, is_special, usage_count
) VALUES
('tpl_seed_01', 'usr_orbit_master_01', 'acc_seed_bank', 'Monthly Salary', 'income', 120000, 'Salary / Wages', 'OrbitSaaS Labs', 'Monthly salary credit', 0, 6),
('tpl_seed_02', 'usr_orbit_master_01', 'acc_seed_bkash', 'Groceries & Dining', 'expense', 1500, 'Food & Dining', 'Shwapno Superstore', 'Fresh groceries run', 0, 14),
('tpl_seed_03', 'usr_orbit_master_01', 'acc_seed_cash', 'Coffee & Snacks', 'expense', 280, 'Snacks & Coffee', 'North End Coffee', 'Daily espresso & snack', 0, 21),
('tpl_seed_04', 'usr_orbit_master_01', 'acc_seed_bank', 'Home Rent & Service', 'expense', 18000, 'Home & Rent', 'Landlord', 'Monthly apartment rent', 0, 12),
('tpl_seed_05', 'usr_orbit_master_01', 'acc_seed_cash', 'Metro & Commute', 'expense', 250, 'Travel & Transport', 'Metro Rail', 'Daily city transit', 0, 18);

-- 15. Mind Study Folders (Unlimited Nested Hierarchy), Notes, Study Canvases & SM-2 Flashcards
INSERT OR IGNORE INTO note_folders (
  id, user_id, name, parent_folder_id, color, icon, order_index, is_collapsed, created_at
) VALUES
('nfld_seed_uni', 'usr_orbit_master_01', 'University', NULL, '#8b5cf6', 'graduation-cap', 0, 0, datetime('now')),
('nfld_seed_math', 'usr_orbit_master_01', 'Calculus & Linear Algebra', 'nfld_seed_uni', '#06b6d4', 'sigma', 1, 0, datetime('now')),
('nfld_seed_cs', 'usr_orbit_master_01', 'Systems & AI', 'nfld_seed_uni', '#6366f1', 'cpu', 2, 0, datetime('now')),
('nfld_seed_personal', 'usr_orbit_master_01', 'Personal Ideas', NULL, '#10b981', 'sparkles', 3, 0, datetime('now'));

INSERT OR IGNORE INTO notes (
  id, user_id, folder_id, title, content, note_type, checklist_json, canvas_json, paper_pattern, paper_color, study_subject, tags, is_pinned, is_favorite, color, is_archived, is_trashed, serial_number, last_opened_at, updated_at, created_at
) VALUES
(
  'note_seed_cornell_01',
  'usr_orbit_master_01',
  'nfld_seed_math',
  'Eigenvalues & Spectral Theorem (Cornell)',
  'Summary: Symmetric matrices always have real eigenvalues and orthogonal eigenvectors, allowing clean diagonalization A = QΛQᵀ.',
  'study_canvas',
  NULL,
  '{"version":1,"activePageIndex":0,"pages":[{"id":"pg_seed_1","width":1000,"height":1414,"paperPattern":"cornell","paperColor":"#FFFFFF","strokes":[{"id":"st_seed_hl1","tool":"highlighter","color":4294626325,"size":28,"pe":false,"sm":0.55,"st":0.55,"th":0.0,"points":[{"x":380,"y":205},{"x":690,"y":205},{"x":740,"y":206}]},{"id":"st_seed_pen1","tool":"fountain_pen","color":4286332141,"size":4.5,"pe":true,"sm":0.55,"st":0.55,"th":0.45,"points":[{"x":400,"y":360,"p":0.45},{"x":430,"y":345,"p":0.7},{"x":460,"y":360,"p":0.6},{"x":490,"y":380,"p":0.5},{"x":530,"y":345,"p":0.75}]},{"id":"st_seed_rect1","tool":"shape_pen","color":4278355143,"size":3.5,"pe":false,"sm":0.0,"st":0.0,"th":0.0,"shapeType":"rect","shapeRect":[395,430,340,110],"points":[{"x":395,"y":430},{"x":735,"y":430},{"x":735,"y":540},{"x":395,"y":540}]}],"images":[],"textBoxes":[{"id":"tb_seed_1","x":48,"y":42,"width":520,"text":"Topic: Eigenvalues & Diagonalization","fontSize":18,"color":4279177770,"isBold":true},{"id":"tb_seed_2","x":48,"y":170,"width":250,"text":"Cues:\n• Characteristic eq.\n• det(A - λI) = 0\n• Why orthogonal?\n• SVD link","fontSize":14,"color":4283385573,"isBold":false},{"id":"tb_seed_3","x":380,"y":185,"width":540,"text":"Av = λv  =>  (A - λI)v = 0 for nonzero eigenvector v.","fontSize":16,"color":4279177770,"isBold":true},{"id":"tb_seed_4","x":420,"y":465,"width":290,"text":"Spectral Theorem: A = Q Λ Qᵀ","fontSize":16,"color":4278355143,"isBold":true}]}]}',
  'cornell',
  '#FFFFFF',
  'MATH 204',
  '["study","cornell","linear-algebra"]',
  1,
  1,
  'violet',
  0,
  0,
  1,
  datetime('now'),
  datetime('now'),
  datetime('now')
),
(
  'note_seed_grid_02',
  'usr_orbit_master_01',
  'nfld_seed_cs',
  'Distributed Consensus & Raft Diagram',
  'Leader election, log replication, and quorum majority (N/2 + 1) across edge nodes.',
  'study_canvas',
  NULL,
  '{"version":1,"activePageIndex":0,"pages":[{"id":"pg_seed_2","width":1000,"height":1414,"paperPattern":"grid","paperColor":"#FFFFFF","strokes":[{"id":"st_seed_c1","tool":"shape_pen","color":4278355143,"size":3.5,"pe":false,"sm":0.0,"st":0.0,"th":0.0,"shapeType":"circle","shapeCenter":[260,300],"shapeRadius":70,"points":[{"x":190,"y":300},{"x":260,"y":230},{"x":330,"y":300},{"x":260,"y":370}]},{"id":"st_seed_c2","tool":"shape_pen","color":4286332141,"size":3.5,"pe":false,"sm":0.0,"st":0.0,"th":0.0,"shapeType":"circle","shapeCenter":[640,300],"shapeRadius":70,"points":[{"x":570,"y":300},{"x":640,"y":230},{"x":710,"y":300},{"x":640,"y":370}]},{"id":"st_seed_l1","tool":"shape_pen","color":4278552169,"size":3.5,"pe":false,"sm":0.0,"st":0.0,"th":0.0,"shapeType":"line","points":[{"x":335,"y":300},{"x":565,"y":300}]}],"images":[],"textBoxes":[{"id":"tb_seed_cs1","x":60,"y":72,"width":620,"text":"Raft State Machine: Follower -> Candidate -> Leader","fontSize":18,"color":4279177770,"isBold":true}]}]}',
  'grid',
  '#FFFFFF',
  'CS 402',
  '["systems","raft","diagram"]',
  0,
  1,
  'indigo',
  0,
  0,
  2,
  datetime('now', '-1 hour'),
  datetime('now', '-1 hour'),
  datetime('now')
),
(
  'note_seed_keep_03',
  'usr_orbit_master_01',
  'nfld_seed_personal',
  'Midterm Exam Checklist',
  'Focus on active recall & past paper drills before Friday.',
  'checklist',
  '[{"id":"chk_1","text":"Complete 20 SM-2 Linear Algebra flashcards","checked":true},{"id":"chk_2","text":"Annotate lecture 7 slides in Study Canvas","checked":false},{"id":"chk_3","text":"Summarize Raft quorum invariants in Cornell sheet","checked":false}]',
  NULL,
  'none',
  '#FFFFFF',
  'Exam Prep',
  '["checklist","midterm"]',
  1,
  0,
  'cyan',
  0,
  0,
  3,
  datetime('now'),
  datetime('now'),
  datetime('now')
),
(
  'note_seed_keep_04',
  'usr_orbit_master_01',
  'nfld_seed_personal',
  'Quick Research Sparks',
  'Compare Edge SQLite D1 read latency vs local Drift cache.\nBuild offline sync queue for handwritten stroke deltas.',
  'note',
  NULL,
  NULL,
  'none',
  '#FFFFFF',
  'Architecture',
  '["ideas","lifesolver"]',
  0,
  0,
  'emerald',
  0,
  0,
  4,
  datetime('now', '-2 hours'),
  datetime('now', '-2 hours'),
  datetime('now')
);

INSERT OR IGNORE INTO flashcards (
  id, user_id, front, back, deck_name, repetitions, interval, ease_factor, next_review_date, note_id, created_at
) VALUES
('fc_seed_01', 'usr_orbit_master_01', 'What does the Spectral Theorem guarantee for a real symmetric matrix A?', 'A has only real eigenvalues and can be orthogonally diagonalized as A = QΛQᵀ.', 'MATH 204', 0, 1, 2.5, date('now'), 'note_seed_cornell_01', datetime('now')),
('fc_seed_02', 'usr_orbit_master_01', 'How is an eigenvalue λ defined for matrix A and nonzero vector v?', 'Av = λv, equivalently det(A - λI) = 0.', 'MATH 204', 1, 1, 2.5, date('now'), 'note_seed_cornell_01', datetime('now')),
('fc_seed_03', 'usr_orbit_master_01', 'What quorum size does Raft require for leader election in an N-node cluster?', 'Strict majority: floor(N / 2) + 1 nodes.', 'CS 402', 0, 1, 2.5, date('now'), 'note_seed_grid_02', datetime('now'));
