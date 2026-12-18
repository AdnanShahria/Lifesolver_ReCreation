-- Vertical 2: Mind Study Notes, Nested Folders & Saber-Grade Canvas Migration

CREATE TABLE IF NOT EXISTS `note_folders` (
	`id` text PRIMARY KEY NOT NULL,
	`user_id` text NOT NULL,
	`name` text NOT NULL,
	`parent_folder_id` text,
	`color` text DEFAULT '#8b5cf6',
	`icon` text DEFAULT 'folder',
	`order_index` integer DEFAULT 0,
	`is_collapsed` integer DEFAULT 0,
	`created_at` text DEFAULT (datetime('now')),
	FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_note_folders_user` ON `note_folders` (`user_id`,`parent_folder_id`);
--> statement-breakpoint

ALTER TABLE `notes` ADD `folder_id` text REFERENCES `note_folders`(`id`) ON DELETE set null;
--> statement-breakpoint
ALTER TABLE `notes` ADD `note_type` text DEFAULT 'note' NOT NULL;
--> statement-breakpoint
ALTER TABLE `notes` ADD `checklist_json` text;
--> statement-breakpoint
ALTER TABLE `notes` ADD `canvas_json` text;
--> statement-breakpoint
ALTER TABLE `notes` ADD `paper_pattern` text DEFAULT 'none';
--> statement-breakpoint
ALTER TABLE `notes` ADD `paper_color` text DEFAULT '#FFFFFF';
--> statement-breakpoint
ALTER TABLE `notes` ADD `study_subject` text;
--> statement-breakpoint
ALTER TABLE `notes` ADD `is_favorite` integer DEFAULT 0;
--> statement-breakpoint
ALTER TABLE `notes` ADD `last_opened_at` text;
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_notes_user_folder` ON `notes` (`user_id`,`folder_id`);
