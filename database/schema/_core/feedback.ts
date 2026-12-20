import { sqliteTable, text, index } from 'drizzle-orm/sqlite-core';
import { sql } from 'drizzle-orm';
import { usersTable } from './users';

export const featureRequestsTable = sqliteTable('feature_requests', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  title: text('title').notNull(),
  description: text('description').notNull(),
  category: text('category').default('general').notNull(),
  status: text('status').default('open').notNull(), // 'open' | 'planned' | 'in_progress' | 'completed' | 'closed'
  platform: text('platform').default('web').notNull(), // 'web' | 'flutter'
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_feature_requests_user').on(table.userId),
  index('idx_feature_requests_status_created').on(table.status, table.createdAt)
]);

export type FeatureRequest = typeof featureRequestsTable.$inferSelect;
export type NewFeatureRequest = typeof featureRequestsTable.$inferInsert;
