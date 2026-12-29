-- Assets Module Complete Schema Migration (0013)
-- Covers Homebox, Shelf.nu, Under My Roof, Itemtopia, VaultlyKeep, StuffWatch, Sortly, Recoin, HomeZada, Nest Egg

CREATE TABLE IF NOT EXISTS `asset_locations` (
  `id` text PRIMARY KEY NOT NULL,
  `user_id` text NOT NULL,
  `parent_id` text,
  `name` text NOT NULL,
  `location_type` text DEFAULT 'room' NOT NULL,
  `description` text,
  `color` text DEFAULT '#f59e0b',
  `icon` text DEFAULT 'map-pin',
  `moving_box_code` text,
  `paint_code` text,
  `sq_ft` real,
  `sort_order` integer DEFAULT 0 NOT NULL,
  `created_at` text DEFAULT (datetime('now')),
  `updated_at` text DEFAULT (datetime('now')),
  FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_asset_locations_user` ON `asset_locations` (`user_id`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_asset_locations_parent` ON `asset_locations` (`parent_id`);
--> statement-breakpoint
CREATE TABLE IF NOT EXISTS `asset_labels` (
  `id` text PRIMARY KEY NOT NULL,
  `user_id` text NOT NULL,
  `name` text NOT NULL,
  `color` text DEFAULT '#8b5cf6' NOT NULL,
  `description` text,
  `created_at` text DEFAULT (datetime('now')),
  FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_asset_labels_user` ON `asset_labels` (`user_id`);
--> statement-breakpoint
CREATE TABLE IF NOT EXISTS `asset_templates` (
  `id` text PRIMARY KEY NOT NULL,
  `user_id` text NOT NULL,
  `name` text NOT NULL,
  `category` text DEFAULT 'Electronics' NOT NULL,
  `default_warranty_months` integer DEFAULT 12,
  `default_return_days` integer DEFAULT 30,
  `default_depreciation_method` text DEFAULT 'straight_line',
  `default_useful_life_years` real DEFAULT 5,
  `fields_schema_json` text DEFAULT '[]' NOT NULL,
  `created_at` text DEFAULT (datetime('now')),
  FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_asset_templates_user` ON `asset_templates` (`user_id`);
--> statement-breakpoint
-- Extend existing inventory table
ALTER TABLE `inventory` ADD COLUMN `asset_tag` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `location_id` text REFERENCES `asset_locations`(`id`) ON DELETE SET NULL;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `parent_item_id` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `is_kit` integer DEFAULT 0 NOT NULL;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `brand` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `model_number` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `serial_number` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `barcode` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `description` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `labels_json` text DEFAULT '[]';
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `custom_fields_json` text DEFAULT '[]';
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `min_quantity` integer DEFAULT 0;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `is_consumable` integer DEFAULT 0;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `current_value` real;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `currency` text DEFAULT 'USD';
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `depreciation_method` text DEFAULT 'none';
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `useful_life_years` real;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `salvage_value` real;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `return_window_days` integer;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `return_deadline` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `condition` text DEFAULT 'good';
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `checked_out_to` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `checked_out_at` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `due_back_at` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `heir_assignee` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `is_insured` integer DEFAULT 0;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `is_favorite` integer DEFAULT 0;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `photo_r2_key` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `serial_photo_r2_key` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `receipt_r2_key` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `manual_r2_key` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `recall_status` text DEFAULT 'none';
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `recall_note` text;
--> statement-breakpoint
ALTER TABLE `inventory` ADD COLUMN `updated_at` text DEFAULT (datetime('now'));
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_inventory_location` ON `inventory` (`user_id`, `location_id`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_inventory_parent` ON `inventory` (`user_id`, `parent_item_id`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_inventory_status` ON `inventory` (`user_id`, `status`);
--> statement-breakpoint
-- Extend existing warranties table
ALTER TABLE `warranties` ADD COLUMN `warranty_type` text DEFAULT 'manufacturer';
--> statement-breakpoint
ALTER TABLE `warranties` ADD COLUMN `start_date` text;
--> statement-breakpoint
ALTER TABLE `warranties` ADD COLUMN `duration_months` integer;
--> statement-breakpoint
ALTER TABLE `warranties` ADD COLUMN `coverage_notes` text;
--> statement-breakpoint
ALTER TABLE `warranties` ADD COLUMN `claim_url` text;
--> statement-breakpoint
ALTER TABLE `warranties` ADD COLUMN `claim_phone` text;
--> statement-breakpoint
ALTER TABLE `warranties` ADD COLUMN `claim_email` text;
--> statement-breakpoint
ALTER TABLE `warranties` ADD COLUMN `status` text DEFAULT 'active';
--> statement-breakpoint
ALTER TABLE `warranties` ADD COLUMN `notified_90_days` integer DEFAULT 0;
--> statement-breakpoint
ALTER TABLE `warranties` ADD COLUMN `notified_60_days` integer DEFAULT 0;
--> statement-breakpoint
ALTER TABLE `warranties` ADD COLUMN `notified_0_days` integer DEFAULT 0;
--> statement-breakpoint
ALTER TABLE `warranties` ADD COLUMN `updated_at` text DEFAULT (datetime('now'));
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_warranties_user` ON `warranties` (`user_id`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_warranties_expiry` ON `warranties` (`user_id`, `expiry_date`);
--> statement-breakpoint
-- Extend existing vault_documents table
ALTER TABLE `vault_documents` ADD COLUMN `inventory_id` text REFERENCES `inventory`(`id`) ON DELETE SET NULL;
--> statement-breakpoint
ALTER TABLE `vault_documents` ADD COLUMN `doc_type` text DEFAULT 'receipt';
--> statement-breakpoint
ALTER TABLE `vault_documents` ADD COLUMN `is_encrypted` integer DEFAULT 1 NOT NULL;
--> statement-breakpoint
ALTER TABLE `vault_documents` ADD COLUMN `checksum_sha256` text;
--> statement-breakpoint
ALTER TABLE `vault_documents` ADD COLUMN `file_name` text;
--> statement-breakpoint
ALTER TABLE `vault_documents` ADD COLUMN `cancel_by_date` text;
--> statement-breakpoint
ALTER TABLE `vault_documents` ADD COLUMN `tags_json` text DEFAULT '[]';
--> statement-breakpoint
ALTER TABLE `vault_documents` ADD COLUMN `notes` text;
--> statement-breakpoint
ALTER TABLE `vault_documents` ADD COLUMN `notified_30_days` integer DEFAULT 0;
--> statement-breakpoint
ALTER TABLE `vault_documents` ADD COLUMN `notified_7_days` integer DEFAULT 0;
--> statement-breakpoint
ALTER TABLE `vault_documents` ADD COLUMN `updated_at` text DEFAULT (datetime('now'));
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_vault_docs_user` ON `vault_documents` (`user_id`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_vault_docs_inventory` ON `vault_documents` (`user_id`, `inventory_id`);
--> statement-breakpoint
-- Maintenance & Repair History
CREATE TABLE IF NOT EXISTS `asset_maintenance_logs` (
  `id` text PRIMARY KEY NOT NULL,
  `user_id` text NOT NULL,
  `inventory_id` text,
  `location_id` text,
  `title` text NOT NULL,
  `log_type` text DEFAULT 'routine' NOT NULL,
  `status` text DEFAULT 'scheduled' NOT NULL,
  `due_date` text,
  `completed_date` text,
  `recurrence_days` integer,
  `cost` real DEFAULT 0,
  `provider` text,
  `parts_used` text,
  `notes` text,
  `warranty_preserved` integer DEFAULT 1,
  `created_at` text DEFAULT (datetime('now')),
  `updated_at` text DEFAULT (datetime('now')),
  FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade,
  FOREIGN KEY (`inventory_id`) REFERENCES `inventory`(`id`) ON UPDATE no action ON DELETE cascade,
  FOREIGN KEY (`location_id`) REFERENCES `asset_locations`(`id`) ON UPDATE no action ON DELETE set null
);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_asset_maint_user` ON `asset_maintenance_logs` (`user_id`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_asset_maint_due` ON `asset_maintenance_logs` (`user_id`, `due_date`);
--> statement-breakpoint
-- Insurance Policies & Rules
CREATE TABLE IF NOT EXISTS `asset_insurance_policies` (
  `id` text PRIMARY KEY NOT NULL,
  `user_id` text NOT NULL,
  `provider_name` text NOT NULL,
  `policy_number` text,
  `policy_type` text DEFAULT 'homeowners' NOT NULL,
  `coverage_limit` real DEFAULT 0 NOT NULL,
  `deductible` real DEFAULT 0,
  `single_item_cap` real,
  `premium_amount` real DEFAULT 0,
  `billing_cycle` text DEFAULT 'annual',
  `renewal_date` text,
  `agent_name` text,
  `agent_contact` text,
  `notes` text,
  `status` text DEFAULT 'active' NOT NULL,
  `created_at` text DEFAULT (datetime('now')),
  `updated_at` text DEFAULT (datetime('now')),
  FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_asset_policies_user` ON `asset_insurance_policies` (`user_id`);
--> statement-breakpoint
-- Claims Ledger (Insurance / Warranty / Return / Recall)
CREATE TABLE IF NOT EXISTS `asset_claims` (
  `id` text PRIMARY KEY NOT NULL,
  `user_id` text NOT NULL,
  `inventory_id` text,
  `warranty_id` text,
  `policy_id` text,
  `claim_type` text DEFAULT 'warranty' NOT NULL,
  `claim_number` text,
  `status` text DEFAULT 'draft' NOT NULL,
  `incident_date` text,
  `claimed_amount` real DEFAULT 0,
  `payout_amount` real DEFAULT 0,
  `out_of_pocket` real DEFAULT 0,
  `description` text,
  `correspondence_notes` text,
  `created_at` text DEFAULT (datetime('now')),
  `updated_at` text DEFAULT (datetime('now')),
  FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade,
  FOREIGN KEY (`inventory_id`) REFERENCES `inventory`(`id`) ON UPDATE no action ON DELETE set null,
  FOREIGN KEY (`warranty_id`) REFERENCES `warranties`(`id`) ON UPDATE no action ON DELETE set null,
  FOREIGN KEY (`policy_id`) REFERENCES `asset_insurance_policies`(`id`) ON UPDATE no action ON DELETE set null
);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_asset_claims_user` ON `asset_claims` (`user_id`);
--> statement-breakpoint
-- Immutable Activity / Audit Logs
CREATE TABLE IF NOT EXISTS `asset_audit_logs` (
  `id` text PRIMARY KEY NOT NULL,
  `user_id` text NOT NULL,
  `entity_type` text NOT NULL,
  `entity_id` text NOT NULL,
  `action` text NOT NULL,
  `summary` text NOT NULL,
  `metadata_json` text,
  `created_at` text DEFAULT (datetime('now')),
  FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_asset_audit_user` ON `asset_audit_logs` (`user_id`, `created_at`);
--> statement-breakpoint
-- Unified Asset Notifications
CREATE TABLE IF NOT EXISTS `asset_notifications` (
  `id` text PRIMARY KEY NOT NULL,
  `user_id` text NOT NULL,
  `entity_type` text NOT NULL,
  `entity_id` text NOT NULL,
  `alert_kind` text NOT NULL,
  `severity` text DEFAULT 'warning' NOT NULL,
  `title` text NOT NULL,
  `message` text NOT NULL,
  `due_date` text,
  `is_read` integer DEFAULT 0 NOT NULL,
  `is_dismissed` integer DEFAULT 0 NOT NULL,
  `created_at` text DEFAULT (datetime('now')),
  FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_asset_notif_user` ON `asset_notifications` (`user_id`, `is_read`, `is_dismissed`);
--> statement-breakpoint
-- Notification Preferences per User
CREATE TABLE IF NOT EXISTS `asset_notification_prefs` (
  `user_id` text PRIMARY KEY NOT NULL,
  `warranty_days_json` text DEFAULT '[90,60,30,7,0]' NOT NULL,
  `return_days_json` text DEFAULT '[7,3,1,0]' NOT NULL,
  `maintenance_days_before` integer DEFAULT 7 NOT NULL,
  `vault_expiry_days_before` integer DEFAULT 30 NOT NULL,
  `email_enabled` integer DEFAULT 1 NOT NULL,
  `push_enabled` integer DEFAULT 1 NOT NULL,
  `in_app_enabled` integer DEFAULT 1 NOT NULL,
  `recall_alerts_enabled` integer DEFAULT 1 NOT NULL,
  `updated_at` text DEFAULT (datetime('now')),
  FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
