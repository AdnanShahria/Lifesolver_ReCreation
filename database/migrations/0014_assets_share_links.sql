-- Assets Share Links Migration (0014)
-- Adds expiring read-only inventory & insurance share links

CREATE TABLE IF NOT EXISTS `asset_share_links` (
  `id` text PRIMARY KEY NOT NULL,
  `user_id` text NOT NULL,
  `token` text NOT NULL UNIQUE,
  `title` text NOT NULL,
  `include_values` integer DEFAULT 1 NOT NULL,
  `include_warranties` integer DEFAULT 1 NOT NULL,
  `expires_at` text NOT NULL,
  `created_at` text DEFAULT (datetime('now')),
  FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_asset_share_links_user` ON `asset_share_links` (`user_id`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_asset_share_links_token` ON `asset_share_links` (`token`);
