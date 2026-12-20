import { sqliteTable, text, index } from 'drizzle-orm/sqlite-core';
import { sql } from 'drizzle-orm';
import { usersTable } from './users';

export const featureUsageLogsTable = sqliteTable('feature_usage_logs', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  featureKey: text('feature_key').notNull(), // e.g. 'study_canvas.highlighter', 'focus.timer', 'mind.note_create'
  category: text('category').default('other').notNull(), // 'mind' | 'focus' | 'finance' | 'planner' | 'settings' | 'other'
  platform: text('platform').default('web').notNull(), // 'web' | 'flutter'
  eventDate: text('event_date').notNull(), // 'YYYY-MM-DD'
  metadataJson: text('metadata_json'),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_feature_usage_user_date').on(table.userId, table.eventDate),
  index('idx_feature_usage_date_key').on(table.eventDate, table.featureKey),
  index('idx_feature_usage_key').on(table.featureKey)
]);

export type FeatureUsageLog = typeof featureUsageLogsTable.$inferSelect;
export type NewFeatureUsageLog = typeof featureUsageLogsTable.$inferInsert;
