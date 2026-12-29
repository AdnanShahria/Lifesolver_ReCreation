CREATE TABLE IF NOT EXISTS `passkeys` (
  `id` text PRIMARY KEY NOT NULL,
  `user_id` text NOT NULL,
  `credential_id` text NOT NULL UNIQUE,
  `public_key` text NOT NULL,
  `counter` integer DEFAULT 0 NOT NULL,
  `transports` text,
  `device_name` text,
  `aaguid` text,
  `created_at` text DEFAULT (datetime('now')),
  `last_used_at` text,
  FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_passkeys_user_id` ON `passkeys` (`user_id`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_passkeys_credential_id` ON `passkeys` (`credential_id`);
