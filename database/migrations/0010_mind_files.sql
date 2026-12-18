-- Mind Files Vault Migration: persist uploaded study files & folder/note associations in D1

CREATE TABLE IF NOT EXISTS `mind_files` (
	`id` text PRIMARY KEY NOT NULL,
	`user_id` text NOT NULL,
	`folder_id` text,
	`note_id` text,
	`name` text NOT NULL,
	`mime_type` text NOT NULL,
	`size_bytes` integer DEFAULT 0 NOT NULL,
	`r2_key` text NOT NULL,
	`url` text DEFAULT '' NOT NULL,
	`storage` text DEFAULT 'r2' NOT NULL,
	`created_at` text DEFAULT (datetime('now')),
	FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade,
	FOREIGN KEY (`folder_id`) REFERENCES `note_folders`(`id`) ON UPDATE no action ON DELETE set null,
	FOREIGN KEY (`note_id`) REFERENCES `notes`(`id`) ON UPDATE no action ON DELETE set null
);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_mind_files_user_folder` ON `mind_files` (`user_id`,`folder_id`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_mind_files_user_note` ON `mind_files` (`user_id`,`note_id`);
