-- Vertical 2: Mind AI Summary, Important Highlights & MCQ JSON Vault Migration

ALTER TABLE `notes` ADD `ai_summary` text;
ALTER TABLE `notes` ADD `marked_snippet` text;
ALTER TABLE `notes` ADD `is_important` integer DEFAULT 0;

CREATE TABLE IF NOT EXISTS `mcqs` (
	`id` text PRIMARY KEY NOT NULL,
	`user_id` text NOT NULL,
	`part_name` text DEFAULT 'Part 1' NOT NULL,
	`subject` text DEFAULT 'General' NOT NULL,
	`question` text NOT NULL,
	`options_json` text NOT NULL,
	`correct_index` integer DEFAULT 0 NOT NULL,
	`explanation` text DEFAULT '',
	`is_important` integer DEFAULT 0,
	`attempts_count` integer DEFAULT 0,
	`correct_count` integer DEFAULT 0,
	`last_result` text,
	`note_id` text,
	`created_at` text DEFAULT (datetime('now')),
	`updated_at` text DEFAULT (datetime('now')),
	FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade,
	FOREIGN KEY (`note_id`) REFERENCES `notes`(`id`) ON UPDATE no action ON DELETE set null
);

CREATE INDEX IF NOT EXISTS `idx_mcqs_user_part` ON `mcqs` (`user_id`,`part_name`,`is_important`);
