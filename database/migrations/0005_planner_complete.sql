-- Vertical 1: Complete Planner Tasks & Subtasks Columns Migration

ALTER TABLE `tasks` ADD `kind` text DEFAULT 'TEXT' NOT NULL;
--> statement-breakpoint
ALTER TABLE `tasks` ADD `is_all_day` integer DEFAULT 0;
--> statement-breakpoint
ALTER TABLE `tasks` ADD `time_zone` text;
--> statement-breakpoint
ALTER TABLE `tasks` ADD `annoying_alert` integer DEFAULT 0;
--> statement-breakpoint

ALTER TABLE `task_subtasks` ADD `reminder_time` text;
--> statement-breakpoint
ALTER TABLE `task_subtasks` ADD `snooze_reminder_time` text;
--> statement-breakpoint
ALTER TABLE `task_subtasks` ADD `time_zone` text;
