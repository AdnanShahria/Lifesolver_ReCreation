import { sqliteTable, text, integer, real, index } from 'drizzle-orm/sqlite-core';
import { sql } from 'drizzle-orm';
import { usersTable } from '../_core/users';

export const accountsTable = sqliteTable('financial_accounts', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  name: text('name').notNull(), // e.g. 'Standard Chartered Checking', 'bKash Personal', 'PayPal USD', 'Cash Wallet', 'Binance'
  type: text('type').notNull(), // 'bank' | 'mobile_wallet' | 'online_wallet' | 'cash' | 'credit_card' | 'savings' | 'crypto' | 'investment' | 'custom'
  subtype: text('subtype'), // 'bkash' | 'nagad' | 'paypal' | 'wise' | 'stripe' | 'crypto' | 'revolut' | 'fdr' | 'dps' | null
  currency: text('currency').notNull().default('BDT'),
  currentBalance: real('current_balance').notNull().default(0),
  initialBalance: real('initial_balance').notNull().default(0),
  creditLimit: real('credit_limit').default(0),
  statementBalance: real('statement_balance'),
  minimumDue: real('minimum_due'),
  unbilledAmount: real('unbilled_amount'),
  dueDate: text('due_date'),
  interestRate: real('interest_rate'),
  maturityAmount: real('maturity_amount'),
  maturityDate: text('maturity_date'),
  monthlyInstallment: real('monthly_installment'),
  paidInstallments: integer('paid_installments'),
  totalInstallments: integer('total_installments'),
  color: text('color').default('#8b5cf6'),
  icon: text('icon').default('Wallet'),
  customIconUrl: text('custom_icon_url'),
  customCardImageUrl: text('custom_card_image_url'),
  notes: text('notes'),
  isActive: integer('is_active').notNull().default(1),
  excludeFromNetWorth: integer('exclude_from_net_worth').notNull().default(0),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_accounts_user').on(table.userId),
  index('idx_accounts_user_type').on(table.userId, table.type)
]);

export const transfersTable = sqliteTable('account_transfers', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  fromAccountId: text('from_account_id').notNull().references(() => accountsTable.id, { onDelete: 'cascade' }),
  toAccountId: text('to_account_id').notNull().references(() => accountsTable.id, { onDelete: 'cascade' }),
  amount: real('amount').notNull(),
  destinationAmount: real('destination_amount').notNull(),
  exchangeRate: real('exchange_rate').default(1.0),
  feeAmount: real('fee_amount').default(0),
  date: text('date').notNull(),
  notes: text('notes'),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_transfers_user').on(table.userId),
  index('idx_transfers_user_date').on(table.userId, table.date),
  index('idx_transfers_from').on(table.fromAccountId),
  index('idx_transfers_to').on(table.toAccountId)
]);

export const budgetsTable = sqliteTable('budgets', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  name: text('name').notNull(),
  type: text('type').notNull(), // 'budget' | 'savings'
  targetAmount: real('target_amount').notNull(),
  currentAmount: real('current_amount').default(0),
  period: text('period'), // 'monthly' | 'weekly' | 'yearly' | null
  category: text('category'),
  startDate: text('start_date'),
  endDate: text('end_date'),
  deadlineDate: text('deadline_date'),
  durationDays: integer('duration_days').default(30),
  warningThreshold: integer('warning_threshold').default(80),
  rollover: integer('rollover').default(0),
  notes: text('notes'),
  isSpecial: integer('is_special').default(0),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_budgets_user').on(table.userId),
  index('idx_budgets_user_type').on(table.userId, table.type)
]);

export const financeTable = sqliteTable('finance', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  accountId: text('account_id').references(() => accountsTable.id, { onDelete: 'set null' }),
  transferId: text('transfer_id').references(() => transfersTable.id, { onDelete: 'cascade' }),
  type: text('type').notNull(), // 'income' | 'expense'
  amount: real('amount').notNull(),
  category: text('category').notNull(),
  description: text('description'),
  payee: text('payee'),
  date: text('date').default(sql`(date('now'))`),
  isSpecial: integer('is_special').default(0), // 1 = capital/high-ticket ledger
  budgetId: text('budget_id').references(() => budgetsTable.id, { onDelete: 'set null' }),
  taskId: text('task_id'),
  receiptUrl: text('receipt_url'),
  tags: text('tags'), // JSON array string
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_finance_user_date').on(table.userId, table.date),
  index('idx_finance_user_special').on(table.userId, table.isSpecial),
  index('idx_finance_user_account').on(table.userId, table.accountId),
  index('idx_finance_user_type_date').on(table.userId, table.type, table.date),
  index('idx_finance_user_category').on(table.userId, table.category)
]);

export const savingsTransactionsTable = sqliteTable('savings_transactions', {
  id: text('id').primaryKey(),
  savingsId: text('savings_id').notNull().references(() => budgetsTable.id, { onDelete: 'cascade' }),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  accountId: text('account_id').references(() => accountsTable.id, { onDelete: 'set null' }),
  type: text('type').notNull(), // 'deposit' | 'withdraw'
  amount: real('amount').notNull(),
  description: text('description'),
  date: text('date').notNull(),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_savings_tx').on(table.savingsId),
  index('idx_savings_tx_user').on(table.userId, table.date)
]);

export const billsTable = sqliteTable('bills', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  accountId: text('account_id').references(() => accountsTable.id, { onDelete: 'set null' }),
  name: text('name').notNull(),
  amount: real('amount').notNull(),
  baseAmount: real('base_amount'),
  discountAmount: real('discount_amount').default(0),
  category: text('category').default('Subscriptions & Software'),
  recurrencePeriod: text('recurrence_period').default('monthly'), // 'monthly' | 'yearly' | 'weekly'
  dueDate: text('due_date').notNull(),
  startedAt: text('started_at'),
  durationMonths: integer('duration_months').default(12),
  reminderDays: integer('reminder_days').default(3),
  autoPay: integer('auto_pay').default(0),
  status: text('status').default('unpaid'), // 'paid' | 'unpaid' | 'overdue'
  notes: text('notes'),
  priceHistory: text('price_history'), // JSON array
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_bills_user').on(table.userId),
  index('idx_bills_user_due').on(table.userId, table.dueDate)
]);

export const billPaymentsTable = sqliteTable('bill_payments', {
  id: text('id').primaryKey(),
  billId: text('bill_id').notNull().references(() => billsTable.id, { onDelete: 'cascade' }),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  accountId: text('account_id').references(() => accountsTable.id, { onDelete: 'set null' }),
  transactionId: text('transaction_id').references(() => financeTable.id, { onDelete: 'set null' }),
  monthKey: text('month_key').notNull(),
  monthLabel: text('month_label').notNull(),
  paidDate: text('paid_date').notNull(),
  amountPaid: real('amount_paid').notNull(),
  discountApplied: real('discount_applied').default(0),
  note: text('note'),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_bill_payments_bill').on(table.billId),
  index('idx_bill_payments_user').on(table.userId, table.paidDate)
]);

export const loansTable = sqliteTable('loans', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  accountId: text('account_id').references(() => accountsTable.id, { onDelete: 'set null' }),
  type: text('type').notNull(), // 'given' (lent) | 'taken' (borrowed)
  personName: text('person_name').notNull(),
  contactInfo: text('contact_info'),
  principalAmount: real('principal_amount').notNull(),
  paidAmount: real('paid_amount').default(0),
  interestRate: real('interest_rate').default(0),
  installmentSchedule: text('installment_schedule').default('one_time'), // 'one_time' | 'weekly' | 'monthly'
  priority: text('priority').default('normal'), // 'normal' | 'urgent'
  dueDate: text('due_date'),
  status: text('status').default('active'), // 'active' | 'settled' | 'overdue'
  notes: text('notes'),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_loans_user').on(table.userId)
]);

export const loanRepaymentsTable = sqliteTable('loan_repayments', {
  id: text('id').primaryKey(),
  loanId: text('loan_id').notNull().references(() => loansTable.id, { onDelete: 'cascade' }),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  accountId: text('account_id').references(() => accountsTable.id, { onDelete: 'set null' }),
  transactionId: text('transaction_id').references(() => financeTable.id, { onDelete: 'set null' }),
  amount: real('amount').notNull(),
  date: text('date').notNull(),
  note: text('note'),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_loan_repayments_loan').on(table.loanId),
  index('idx_loan_repayments_user').on(table.userId, table.date)
]);

export const financeCategoriesTable = sqliteTable('finance_categories', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  name: text('name').notNull(),
  type: text('type').notNull().default('expense'), // 'expense' | 'income' | 'both'
  color: text('color').default('#8b5cf6'),
  iconKey: text('icon_key').default('Tag'),
  isCustom: integer('is_custom').notNull().default(0),
  isHidden: integer('is_hidden').notNull().default(0),
  orderIndex: integer('order_index').notNull().default(0),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_fin_cats_user').on(table.userId)
]);

export const financeTemplatesTable = sqliteTable('finance_templates', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  accountId: text('account_id').references(() => accountsTable.id, { onDelete: 'set null' }),
  title: text('title').notNull(),
  type: text('type').notNull().default('expense'), // 'income' | 'expense'
  amount: real('amount').notNull(),
  category: text('category').notNull(),
  payee: text('payee'),
  description: text('description'),
  isSpecial: integer('is_special').notNull().default(0),
  usageCount: integer('usage_count').notNull().default(0),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_fin_templates_user').on(table.userId)
]);

export type FinancialAccount = typeof accountsTable.$inferSelect;
export type AccountTransfer = typeof transfersTable.$inferSelect;
export type FinanceEntry = typeof financeTable.$inferSelect;
export type Budget = typeof budgetsTable.$inferSelect;
export type SavingsTransaction = typeof savingsTransactionsTable.$inferSelect;
export type Bill = typeof billsTable.$inferSelect;
export type BillPayment = typeof billPaymentsTable.$inferSelect;
export type Loan = typeof loansTable.$inferSelect;
export type LoanRepayment = typeof loanRepaymentsTable.$inferSelect;
export type FinanceCategory = typeof financeCategoriesTable.$inferSelect;
export type FinanceTemplate = typeof financeTemplatesTable.$inferSelect;
