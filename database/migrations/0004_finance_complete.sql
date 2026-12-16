-- Vertical 3: Complete Finance OS Tables, Extended Columns & Compound Indexes Migration

ALTER TABLE `financial_accounts` ADD `statement_balance` real;
--> statement-breakpoint
ALTER TABLE `financial_accounts` ADD `minimum_due` real;
--> statement-breakpoint
ALTER TABLE `financial_accounts` ADD `unbilled_amount` real;
--> statement-breakpoint
ALTER TABLE `financial_accounts` ADD `due_date` text;
--> statement-breakpoint
ALTER TABLE `financial_accounts` ADD `interest_rate` real;
--> statement-breakpoint
ALTER TABLE `financial_accounts` ADD `maturity_amount` real;
--> statement-breakpoint
ALTER TABLE `financial_accounts` ADD `maturity_date` text;
--> statement-breakpoint
ALTER TABLE `financial_accounts` ADD `monthly_installment` real;
--> statement-breakpoint
ALTER TABLE `financial_accounts` ADD `paid_installments` integer;
--> statement-breakpoint
ALTER TABLE `financial_accounts` ADD `total_installments` integer;
--> statement-breakpoint
ALTER TABLE `financial_accounts` ADD `custom_icon_url` text;
--> statement-breakpoint
ALTER TABLE `financial_accounts` ADD `custom_card_image_url` text;
--> statement-breakpoint
ALTER TABLE `financial_accounts` ADD `notes` text;
--> statement-breakpoint

ALTER TABLE `budgets` ADD `end_date` text;
--> statement-breakpoint
ALTER TABLE `budgets` ADD `duration_days` integer DEFAULT 30;
--> statement-breakpoint
ALTER TABLE `budgets` ADD `warning_threshold` integer DEFAULT 80;
--> statement-breakpoint
ALTER TABLE `budgets` ADD `rollover` integer DEFAULT 0;
--> statement-breakpoint
ALTER TABLE `budgets` ADD `notes` text;
--> statement-breakpoint

ALTER TABLE `finance` ADD `tags` text;
--> statement-breakpoint

ALTER TABLE `savings_transactions` ADD `account_id` text REFERENCES `financial_accounts`(`id`) ON DELETE set null;
--> statement-breakpoint

ALTER TABLE `bills` ADD `account_id` text REFERENCES `financial_accounts`(`id`) ON DELETE set null;
--> statement-breakpoint
ALTER TABLE `bills` ADD `base_amount` real;
--> statement-breakpoint
ALTER TABLE `bills` ADD `discount_amount` real DEFAULT 0;
--> statement-breakpoint
ALTER TABLE `bills` ADD `started_at` text;
--> statement-breakpoint
ALTER TABLE `bills` ADD `duration_months` integer DEFAULT 12;
--> statement-breakpoint
ALTER TABLE `bills` ADD `reminder_days` integer DEFAULT 3;
--> statement-breakpoint
ALTER TABLE `bills` ADD `notes` text;
--> statement-breakpoint
ALTER TABLE `bills` ADD `price_history` text;
--> statement-breakpoint

ALTER TABLE `loans` ADD `account_id` text REFERENCES `financial_accounts`(`id`) ON DELETE set null;
--> statement-breakpoint
ALTER TABLE `loans` ADD `installment_schedule` text DEFAULT 'one_time';
--> statement-breakpoint
ALTER TABLE `loans` ADD `priority` text DEFAULT 'normal';
--> statement-breakpoint

CREATE TABLE IF NOT EXISTS `bill_payments` (
  `id` text PRIMARY KEY NOT NULL,
  `bill_id` text NOT NULL REFERENCES `bills`(`id`) ON DELETE cascade,
  `user_id` text NOT NULL REFERENCES `users`(`id`) ON DELETE cascade,
  `account_id` text REFERENCES `financial_accounts`(`id`) ON DELETE set null,
  `transaction_id` text REFERENCES `finance`(`id`) ON DELETE set null,
  `month_key` text NOT NULL,
  `month_label` text NOT NULL,
  `paid_date` text NOT NULL,
  `amount_paid` real NOT NULL,
  `discount_applied` real DEFAULT 0,
  `note` text,
  `created_at` text DEFAULT (datetime('now'))
);
--> statement-breakpoint
CREATE TABLE IF NOT EXISTS `loan_repayments` (
  `id` text PRIMARY KEY NOT NULL,
  `loan_id` text NOT NULL REFERENCES `loans`(`id`) ON DELETE cascade,
  `user_id` text NOT NULL REFERENCES `users`(`id`) ON DELETE cascade,
  `account_id` text REFERENCES `financial_accounts`(`id`) ON DELETE set null,
  `transaction_id` text REFERENCES `finance`(`id`) ON DELETE set null,
  `amount` real NOT NULL,
  `date` text NOT NULL,
  `note` text,
  `created_at` text DEFAULT (datetime('now'))
);
--> statement-breakpoint
CREATE TABLE IF NOT EXISTS `finance_categories` (
  `id` text PRIMARY KEY NOT NULL,
  `user_id` text NOT NULL REFERENCES `users`(`id`) ON DELETE cascade,
  `name` text NOT NULL,
  `type` text NOT NULL DEFAULT 'expense',
  `color` text DEFAULT '#8b5cf6',
  `icon_key` text DEFAULT 'Tag',
  `is_custom` integer NOT NULL DEFAULT 0,
  `is_hidden` integer NOT NULL DEFAULT 0,
  `order_index` integer NOT NULL DEFAULT 0,
  `created_at` text DEFAULT (datetime('now'))
);
--> statement-breakpoint
CREATE TABLE IF NOT EXISTS `finance_templates` (
  `id` text PRIMARY KEY NOT NULL,
  `user_id` text NOT NULL REFERENCES `users`(`id`) ON DELETE cascade,
  `account_id` text REFERENCES `financial_accounts`(`id`) ON DELETE set null,
  `title` text NOT NULL,
  `type` text NOT NULL DEFAULT 'expense',
  `amount` real NOT NULL,
  `category` text NOT NULL,
  `payee` text,
  `description` text,
  `is_special` integer NOT NULL DEFAULT 0,
  `usage_count` integer NOT NULL DEFAULT 0,
  `created_at` text DEFAULT (datetime('now'))
);
--> statement-breakpoint

CREATE INDEX IF NOT EXISTS `idx_transfers_user_date` ON `account_transfers` (`user_id`, `date`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_budgets_user_type` ON `budgets` (`user_id`, `type`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_finance_user_type_date` ON `finance` (`user_id`, `type`, `date`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_finance_user_category` ON `finance` (`user_id`, `category`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_savings_tx_user` ON `savings_transactions` (`user_id`, `date`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_bills_user` ON `bills` (`user_id`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_bills_user_due` ON `bills` (`user_id`, `due_date`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_bill_payments_bill` ON `bill_payments` (`bill_id`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_bill_payments_user` ON `bill_payments` (`user_id`, `paid_date`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_loans_user` ON `loans` (`user_id`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_loan_repayments_loan` ON `loan_repayments` (`loan_id`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_loan_repayments_user` ON `loan_repayments` (`user_id`, `date`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_fin_cats_user` ON `finance_categories` (`user_id`);
--> statement-breakpoint
CREATE INDEX IF NOT EXISTS `idx_fin_templates_user` ON `finance_templates` (`user_id`);
