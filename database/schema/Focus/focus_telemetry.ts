import { sqliteTable, text, integer, index } from 'drizzle-orm/sqlite-core';
import { sql } from 'drizzle-orm';
import { usersTable } from '../_core/users';

export const focusTimersTable = sqliteTable(
  'focus_timers',
  {
    id: text('id').primaryKey(),
    userId: text('user_id')
      .notNull()
      .references(() => usersTable.id, { onDelete: 'cascade' }),
    name: text('name').notNull(),
    icon: text('icon').default('target').notNull(),
    monogram: text('monogram'),
    color: text('color').default('#8b5cf6').notNull(),
    mode: text('mode').default('pomodoro').notNull(), // 'pomodoro' | 'stopwatch' | 'flowtime'
    defaultMinutes: integer('default_minutes').default(25).notNull(),
    shortBreakMinutes: integer('short_break_minutes').default(5).notNull(),
    longBreakMinutes: integer('long_break_minutes').default(15).notNull(),
    isPinned: integer('is_pinned').default(0).notNull(),
    sortOrder: integer('sort_order').default(0).notNull(),
    archived: integer('archived').default(0).notNull(),
    createdAt: text('created_at').default(sql`(datetime('now'))`),
    updatedAt: text('updated_at').default(sql`(datetime('now'))`),
  },
  (table) => [index('idx_focus_timers_user_sort').on(table.userId, table.sortOrder)]
);

export const focusSessionsTable = sqliteTable(
  'focus_sessions',
  {
    id: text('id').primaryKey(),
    userId: text('user_id')
      .notNull()
      .references(() => usersTable.id, { onDelete: 'cascade' }),
    type: text('type').default('pomodoro').notNull(), // 'pomodoro' | 'stopwatch' | 'flowtime' | 'deep_work'
    durationMinutes: integer('duration_minutes').notNull(),
    taskId: text('task_id'),
    completed: integer('completed').default(1),
    createdAt: text('created_at').default(sql`(datetime('now'))`),
    // Extended Focus OS columns (0009_focus_complete)
    timerId: text('timer_id'),
    mindNoteId: text('mind_note_id'),
    label: text('label'),
    durationSeconds: integer('duration_seconds').default(0).notNull(),
    plannedSeconds: integer('planned_seconds').default(1500).notNull(),
    startedAt: text('started_at'),
    endedAt: text('ended_at'),
    status: text('status').default('completed').notNull(), // 'completed' | 'abandoned' | 'manual'
    note: text('note'),
    flowRating: integer('flow_rating'), // 1 | 2 | 3
    interruptions: integer('interruptions').default(0).notNull(),
    ambientSound: text('ambient_sound'),
    strictMode: integer('strict_mode').default(0).notNull(),
    deviceType: text('device_type').default('web').notNull(),
  },
  (table) => [
    index('idx_focus_sessions_user_started').on(table.userId, table.startedAt),
    index('idx_focus_sessions_user_timer').on(table.userId, table.timerId),
  ]
);

export const focusSettingsTable = sqliteTable('focus_settings', {
  userId: text('user_id')
    .primaryKey()
    .references(() => usersTable.id, { onDelete: 'cascade' }),
  pomoMinutes: integer('pomo_minutes').default(25).notNull(),
  shortBreakMinutes: integer('short_break_minutes').default(5).notNull(),
  longBreakMinutes: integer('long_break_minutes').default(15).notNull(),
  longBreakInterval: integer('long_break_interval').default(4).notNull(),
  autoStartBreak: integer('auto_start_break').default(0).notNull(),
  autoStartNextPomo: integer('auto_start_next_pomo').default(0).notNull(),
  quickPresetsJson: text('quick_presets_json').default('[15,25,40,60]').notNull(),
  dailyGoalMinutes: integer('daily_goal_minutes').default(120).notNull(),
  strictMode: integer('strict_mode').default(0).notNull(),
  allowlistJson: text('allowlist_json').default('[]').notNull(),
  blocklistJson: text('blocklist_json')
    .default('["youtube.com","x.com","twitter.com","facebook.com","instagram.com","reddit.com"]')
    .notNull(),
  antiBurnIn: integer('anti_burn_in').default(0).notNull(),
  syncAcrossDevices: integer('sync_across_devices').default(1).notNull(),
  autoFullscreen: integer('auto_fullscreen').default(0).notNull(),
  floatingWindowStyle: text('floating_window_style').default('standard').notNull(),
  autoFloatingWindow: integer('auto_floating_window').default(0).notNull(),
  flipStartEnabled: integer('flip_start_enabled').default(0).notNull(),
  uiSfxEnabled: integer('ui_sfx_enabled').default(1).notNull(),
  chimeSound: text('chime_sound').default('zen_bell').notNull(),
  soundscapeMixJson: text('soundscape_mix_json').default('{}').notNull(),
  updatedAt: text('updated_at').default(sql`(datetime('now'))`),
});

export const activeFocusStateTable = sqliteTable('active_focus_state', {
  userId: text('user_id')
    .primaryKey()
    .references(() => usersTable.id, { onDelete: 'cascade' }),
  sessionId: text('session_id'),
  status: text('status').default('idle').notNull(), // 'idle' | 'running' | 'paused' | 'break'
  mode: text('mode').default('pomodoro').notNull(),
  timerId: text('timer_id'),
  taskId: text('task_id'),
  mindNoteId: text('mind_note_id'),
  label: text('label').default('Focus').notNull(),
  startedAt: text('started_at'),
  pausedAt: text('paused_at'),
  accumulatedPausedSeconds: integer('accumulated_paused_seconds').default(0).notNull(),
  plannedSeconds: integer('planned_seconds').default(1500).notNull(),
  strictMode: integer('strict_mode').default(0).notNull(),
  deviceId: text('device_id'),
  updatedAt: text('updated_at').default(sql`(datetime('now'))`),
});

export const extensionUsageTable = sqliteTable(
  'extension_usage',
  {
    id: text('id').primaryKey(),
    userId: text('user_id')
      .notNull()
      .references(() => usersTable.id, { onDelete: 'cascade' }),
    domain: text('domain').notNull(),
    durationSeconds: integer('duration_seconds').notNull(),
    date: text('date').notNull(),
    createdAt: text('created_at').default(sql`(datetime('now'))`),
  },
  (table) => [index('idx_ext_usage_user_date').on(table.userId, table.date)]
);

export const frictionEventsTable = sqliteTable('friction_events', {
  id: text('id').primaryKey(),
  userId: text('user_id')
    .notNull()
    .references(() => usersTable.id, { onDelete: 'cascade' }),
  domain: text('domain').notNull(),
  eventType: text('event_type').notNull(), // 'blocked_attempt' | 'detox_pass' | 'cooling_period'
  metadata: text('metadata'), // JSON
  createdAt: text('created_at').default(sql`(datetime('now'))`),
});

export type FocusTimer = typeof focusTimersTable.$inferSelect;
export type NewFocusTimer = typeof focusTimersTable.$inferInsert;
export type FocusSession = typeof focusSessionsTable.$inferSelect;
export type NewFocusSession = typeof focusSessionsTable.$inferInsert;
export type FocusSettings = typeof focusSettingsTable.$inferSelect;
export type ActiveFocusState = typeof activeFocusStateTable.$inferSelect;
export type ExtensionUsage = typeof extensionUsageTable.$inferSelect;
export type FrictionEvent = typeof frictionEventsTable.$inferSelect;
