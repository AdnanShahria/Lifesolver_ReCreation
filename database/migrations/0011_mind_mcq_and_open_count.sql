-- Mind Enhancements: note open_count + MCQ folder/tags/difficulty/last_reviewed_at
ALTER TABLE `notes` ADD `open_count` integer NOT NULL DEFAULT 0;
ALTER TABLE `mcqs` ADD `folder_id` text REFERENCES `note_folders`(`id`) ON DELETE set null;
ALTER TABLE `mcqs` ADD `tags` text DEFAULT '[]';
ALTER TABLE `mcqs` ADD `difficulty` text DEFAULT 'medium';
ALTER TABLE `mcqs` ADD `last_reviewed_at` text;
CREATE INDEX IF NOT EXISTS `idx_mcqs_user_folder` ON `mcqs` (`user_id`, `folder_id`);
CREATE INDEX IF NOT EXISTS `idx_mcqs_user_reviewed` ON `mcqs` (`user_id`, `last_reviewed_at`);
