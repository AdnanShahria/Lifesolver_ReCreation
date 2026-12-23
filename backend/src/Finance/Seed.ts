import { eq } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { financeCategoriesTable } from '@lifesolver/database';

function uid(prefix: string): string {
  return `${prefix}_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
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

function chunkArray<T>(items: T[], chunkSize: number): T[][] {
  const chunks: T[][] = [];
  for (let i = 0; i < items.length; i += chunkSize) {
    chunks.push(items.slice(i, i + chunkSize));
  }
  return chunks;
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
