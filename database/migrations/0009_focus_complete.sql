-- Focus OS Complete Schema Migration (Timers, Extended Sessions, Settings, Active Sync State)

CREATE TABLE IF NOT EXISTS `focus_timers` (
  `id` text PRIMARY KEY NOT NULL,
  `user_id` text NOT NULL,
  `name` text NOT NULL,
  `icon` text DEFAULT 'target' NOT NULL,
  `monogram` text,
  `color` text DEFAULT '#8b5cf6' NOT NULL,
  `mode` text DEFAULT 'pomodoro' NOT NULL,
  `default_minutes` integer DEFAULT 25 NOT NULL,
  `short_break_minutes` integer DEFAULT 5 NOT NULL,
  `long_break_minutes` integer DEFAULT 15 NOT NULL,
  `is_pinned` integer DEFAULT 0 NOT NULL,
  `sort_order` integer DEFAULT 0 NOT NULL,
  `archived` integer DEFAULT 0 NOT NULL,
  `created_at` text DEFAULT (datetime('now')),
  `updated_at` text DEFAULT (datetime('now')),
  FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);

CREATE INDEX IF NOT EXISTS `idx_focus_timers_user_sort` ON `focus_timers` (`user_id`, `sort_order`);

CREATE TABLE IF NOT EXISTS `focus_settings` (
  `user_id` text PRIMARY KEY NOT NULL,
  `pomo_minutes` integer DEFAULT 25 NOT NULL,
  `short_break_minutes` integer DEFAULT 5 NOT NULL,
  `long_break_minutes` integer DEFAULT 15 NOT NULL,
  `long_break_interval` integer DEFAULT 4 NOT NULL,
  `auto_start_break` integer DEFAULT 0 NOT NULL,
  `auto_start_next_pomo` integer DEFAULT 0 NOT NULL,
  `quick_presets_json` text DEFAULT '[15,25,40,60]' NOT NULL,
  `daily_goal_minutes` integer DEFAULT 120 NOT NULL,
  `strict_mode` integer DEFAULT 0 NOT NULL,
  `allowlist_json` text DEFAULT '[]' NOT NULL,
  `blocklist_json` text DEFAULT '["youtube.com","x.com","twitter.com","facebook.com","instagram.com","reddit.com"]' NOT NULL,
  `anti_burn_in` integer DEFAULT 0 NOT NULL,
  `sync_across_devices` integer DEFAULT 1 NOT NULL,
  `auto_fullscreen` integer DEFAULT 0 NOT NULL,
  `floating_window_style` text DEFAULT 'standard' NOT NULL,
  `auto_floating_window` integer DEFAULT 0 NOT NULL,
  `flip_start_enabled` integer DEFAULT 0 NOT NULL,
  `ui_sfx_enabled` integer DEFAULT 1 NOT NULL,
  `chime_sound` text DEFAULT 'zen_bell' NOT NULL,
  `soundscape_mix_json` text DEFAULT '{}' NOT NULL,
  `updated_at` text DEFAULT (datetime('now')),
  FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);

CREATE TABLE IF NOT EXISTS `active_focus_state` (
  `user_id` text PRIMARY KEY NOT NULL,
  `session_id` text,
  `status` text DEFAULT 'idle' NOT NULL,
  `mode` text DEFAULT 'pomodoro' NOT NULL,
  `timer_id` text,
  `task_id` text,
  `mind_note_id` text,
  `label` text DEFAULT 'Focus' NOT NULL,
  `started_at` text,
  `paused_at` text,
  `accumulated_paused_seconds` integer DEFAULT 0 NOT NULL,
  `planned_seconds` integer DEFAULT 1500 NOT NULL,
  `strict_mode` integer DEFAULT 0 NOT NULL,
  `device_id` text,
  `updated_at` text DEFAULT (datetime('now')),
  FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);

ALTER TABLE `focus_sessions` ADD COLUMN `timer_id` text;
ALTER TABLE `focus_sessions` ADD COLUMN `mind_note_id` text;
ALTER TABLE `focus_sessions` ADD COLUMN `label` text;
ALTER TABLE `focus_sessions` ADD COLUMN `duration_seconds` integer DEFAULT 0 NOT NULL;
ALTER TABLE `focus_sessions` ADD COLUMN `planned_seconds` integer DEFAULT 1500 NOT NULL;
ALTER TABLE `focus_sessions` ADD COLUMN `started_at` text;
ALTER TABLE `focus_sessions` ADD COLUMN `ended_at` text;
ALTER TABLE `focus_sessions` ADD COLUMN `status` text DEFAULT 'completed' NOT NULL;
ALTER TABLE `focus_sessions` ADD COLUMN `note` text;
ALTER TABLE `focus_sessions` ADD COLUMN `flow_rating` integer;
ALTER TABLE `focus_sessions` ADD COLUMN `interruptions` integer DEFAULT 0 NOT NULL;
ALTER TABLE `focus_sessions` ADD COLUMN `ambient_sound` text;
ALTER TABLE `focus_sessions` ADD COLUMN `strict_mode` integer DEFAULT 0 NOT NULL;
ALTER TABLE `focus_sessions` ADD COLUMN `device_type` text DEFAULT 'web' NOT NULL;

CREATE INDEX IF NOT EXISTS `idx_focus_sessions_user_started` ON `focus_sessions` (`user_id`, `started_at`);
CREATE INDEX IF NOT EXISTS `idx_focus_sessions_user_timer` ON `focus_sessions` (`user_id`, `timer_id`);
