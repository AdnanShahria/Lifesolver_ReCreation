import { eq } from 'drizzle-orm';
import { getDb } from '../_core/db';
import {
  accountsTable,
  financeCategoriesTable,
  financeTemplatesTable
} from '@lifesolver/database';

function uid(prefix: string): string {
  return `${prefix}_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
}

function isoDaysFromNow(days: number): string {
  const d = new Date();
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

export const DEFAULT_FINANCE_CATEGORIES = [
  { name: 'Shopping', type: 'expense', color: '#f59e0b', iconKey: 'ShoppingBag' },
  { name: 'Food & Dining', type: 'expense', color: '#f43f5e', iconKey: 'Utensils' },
  { name: 'Snacks & Coffee', type: 'expense', color: '#f97316', iconKey: 'Coffee' },
  { name: 'Beauty & Health', type: 'expense', color: '#ec4899', iconKey: 'Heart' },
  { name: 'Pets', type: 'expense', color: '#14b8a6', iconKey: 'HeartHandshake' },
  { name: 'Home & Rent', type: 'expense', color: '#6366f1', iconKey: 'Home' },
  { name: 'Utilities & Bills', type: 'expense', color: '#06b6d4', iconKey: 'Zap' },
  { name: 'Subscriptions & Software', type: 'expense', color: '#8b5cf6', iconKey: 'Tv' },
  { name: 'Travel & Transport', type: 'expense', color: '#3b82f6', iconKey: 'Car' },
  { name: 'Entertainment', type: 'expense', color: '#a855f7', iconKey: 'Gamepad2' },
  { name: 'Investments', type: 'both', color: '#10b981', iconKey: 'TrendingUp' },
  { name: 'Salary / Wages', type: 'income', color: '#10b981', iconKey: 'Briefcase' },
  { name: 'Freelance / Client', type: 'income', color: '#06b6d4', iconKey: 'DollarSign' },
  { name: 'Gift', type: 'both', color: '#ec4899', iconKey: 'Gift' },
  { name: 'Donate & Charity', type: 'expense', color: '#14b8a6', iconKey: 'HeartHandshake' },
  { name: 'Card Payment', type: 'expense', color: '#64748b', iconKey: 'Tag' },
  { name: 'Debt / Loans', type: 'both', color: '#6366f1', iconKey: 'BookOpen' },
  { name: 'Miscellaneous', type: 'both', color: '#71717a', iconKey: 'Tag' }
] as const;

export const DEFAULT_FINANCE_TEMPLATES = [
  { title: 'Monthly Salary', type: 'income', amount: 85000, category: 'Salary / Wages', payee: 'Primary Employer', description: 'Monthly salary credit' },
  { title: 'Groceries & Dining', type: 'expense', amount: 1200, category: 'Food & Dining', payee: 'Supermarket', description: 'Weekly groceries & fresh produce' },
  { title: 'Coffee & Snacks', type: 'expense', amount: 250, category: 'Snacks & Coffee', payee: 'Coffee Roastery', description: 'Daily coffee & snack' },
  { title: 'Home Rent & Utilities', type: 'expense', amount: 18000, category: 'Home & Rent', payee: 'Landlord', description: 'Monthly apartment rent' },
  { title: 'Transport & Ride', type: 'expense', amount: 350, category: 'Travel & Transport', payee: 'Metro / Ride', description: 'Daily commute' }
] as const;

export function buildStarterAccounts(userId: string) {
  return [
    {
      id: uid('acc'),
      userId,
      name: 'Cash Wallet',
      type: 'cash',
      subtype: 'cash',
      currency: 'BDT',
      initialBalance: 4500,
      currentBalance: 4500,
      creditLimit: 0,
      color: '#10b981',
      icon: 'Banknote',
      isActive: 1,
      excludeFromNetWorth: 0
    },
    {
      id: uid('acc'),
      userId,
      name: 'CityBank Checking',
      type: 'bank',
      subtype: 'bank',
      currency: 'BDT',
      initialBalance: 78200,
      currentBalance: 78200,
      creditLimit: 0,
      color: '#1d4ed8',
      icon: 'Building2',
      isActive: 1,
      excludeFromNetWorth: 0
    },
    {
      id: uid('acc'),
      userId,
      name: 'bKash Personal',
      type: 'mobile_wallet',
      subtype: 'bkash',
      currency: 'BDT',
      initialBalance: 18500,
      currentBalance: 18500,
      creditLimit: 0,
      color: '#e11d48',
      icon: 'Smartphone',
      isActive: 1,
      excludeFromNetWorth: 0
    },
    {
      id: uid('acc'),
      userId,
      name: 'PayPal USD',
      type: 'online_wallet',
      subtype: 'paypal',
      currency: 'USD',
      initialBalance: 480,
      currentBalance: 480,
      creditLimit: 0,
      color: '#0284c7',
      icon: 'Globe',
      isActive: 1,
      excludeFromNetWorth: 0
    },
    {
      id: uid('acc'),
      userId,
      name: 'CityBank Visa',
      type: 'credit_card',
      subtype: null,
      currency: 'BDT',
      initialBalance: 21500,
      currentBalance: 21500,
      creditLimit: 100000,
      statementBalance: 18500,
      minimumDue: 925,
      unbilledAmount: 3000,
      dueDate: isoDaysFromNow(10),
      color: '#1e293b',
      icon: 'CreditCard',
      isActive: 1,
      excludeFromNetWorth: 0
    },
    {
      id: uid('acc'),
      userId,
      name: 'DBBL FDR',
      type: 'savings',
      subtype: 'fdr',
      currency: 'BDT',
      initialBalance: 200000,
      currentBalance: 200000,
      creditLimit: 0,
      interestRate: 9.0,
      maturityAmount: 218000,
      maturityDate: isoDaysFromNow(174),
      color: '#0f766e',
      icon: 'ShieldCheck',
      isActive: 1,
      excludeFromNetWorth: 0
    },
    {
      id: uid('acc'),
      userId,
      name: 'DBBL DPS',
      type: 'savings',
      subtype: 'dps',
      currency: 'BDT',
      initialBalance: 60000,
      currentBalance: 60000,
      creditLimit: 0,
      monthlyInstallment: 5000,
      paidInstallments: 12,
      totalInstallments: 60,
      maturityAmount: 361000,
      dueDate: isoDaysFromNow(4),
      color: '#7c3aed',
      icon: 'Wallet',
      isActive: 1,
      excludeFromNetWorth: 0
    }
  ];
}

export function buildStarterCategories(userId: string) {
  return DEFAULT_FINANCE_CATEGORIES.map((cat, idx) => ({
    id: uid('cat'),
    userId,
    name: cat.name,
    type: cat.type,
    color: cat.color,
    iconKey: cat.iconKey,
    isCustom: 0,
    isHidden: 0,
    orderIndex: idx
  }));
}

export function buildStarterTemplates(userId: string, defaultAccountId?: string | null) {
  return DEFAULT_FINANCE_TEMPLATES.map((tpl) => ({
    id: uid('tpl'),
    userId,
    accountId: defaultAccountId ?? null,
    title: tpl.title,
    type: tpl.type,
    amount: tpl.amount,
    category: tpl.category,
    payee: tpl.payee,
    description: tpl.description,
    isSpecial: 0,
    usageCount: 0
  }));
}

function chunkArray<T>(items: T[], chunkSize: number): T[][] {
  const chunks: T[][] = [];
  for (let i = 0; i < items.length; i += chunkSize) {
    chunks.push(items.slice(i, i + chunkSize));
  }
  return chunks;
}

/**
 * Inserts starter accounts in D1-safe batches (<=3 rows per statement so bound
 * SQL variables always stay well below Cloudflare D1's 100-parameter limit).
 */
export async function ensureStarterAccounts(db: ReturnType<typeof getDb>, userId: string) {
  const seedRows = buildStarterAccounts(userId);
  const chunks = chunkArray(seedRows, 3);
  if (chunks.length === 0) return [];
  const results = await (db.batch as any)(
    chunks.map((chunk) => db.insert(accountsTable).values(chunk).returning())
  );
  return (results as Array<Array<typeof accountsTable.$inferSelect>>).flat();
}

export async function ensureStarterCategories(db: ReturnType<typeof getDb>, userId: string) {
  const existing = await db
    .select()
    .from(financeCategoriesTable)
    .where(eq(financeCategoriesTable.userId, userId));

  if (existing.length > 0) return existing;

  const seedRows = buildStarterCategories(userId);
  const chunks = chunkArray(seedRows, 5);
  const results = await (db.batch as any)(
    chunks.map((chunk) => db.insert(financeCategoriesTable).values(chunk).returning())
  );
  return (results as Array<Array<typeof financeCategoriesTable.$inferSelect>>).flat();
}

export async function ensureStarterTemplates(
  db: ReturnType<typeof getDb>,
  userId: string,
  defaultAccountId?: string | null
) {
  const existing = await db
    .select()
    .from(financeTemplatesTable)
    .where(eq(financeTemplatesTable.userId, userId));

  if (existing.length > 0) return existing;

  const seedRows = buildStarterTemplates(userId, defaultAccountId);
  const chunks = chunkArray(seedRows, 5);
  const results = await (db.batch as any)(
    chunks.map((chunk) => db.insert(financeTemplatesTable).values(chunk).returning())
  );
  return (results as Array<Array<typeof financeTemplatesTable.$inferSelect>>).flat();
}
