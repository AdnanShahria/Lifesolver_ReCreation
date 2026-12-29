import { sqliteTable, text, integer, real, index } from 'drizzle-orm/sqlite-core';
import { sql } from 'drizzle-orm';
import { usersTable } from '../_core/users';
import { financeTable } from '../Finance/finance';

export const assetLocationsTable = sqliteTable('asset_locations', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  parentId: text('parent_id'),
  name: text('name').notNull(),
  locationType: text('location_type').default('room').notNull(), // 'property' | 'building' | 'room' | 'shelf' | 'box' | 'storage' | 'vehicle'
  description: text('description'),
  color: text('color').default('#f59e0b'),
  icon: text('icon').default('map-pin'),
  movingBoxCode: text('moving_box_code'),
  paintCode: text('paint_code'),
  sqFt: real('sq_ft'),
  sortOrder: integer('sort_order').default(0).notNull(),
  createdAt: text('created_at').default(sql`(datetime('now'))`),
  updatedAt: text('updated_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_asset_locations_user').on(table.userId),
  index('idx_asset_locations_parent').on(table.parentId)
]);

export const assetLabelsTable = sqliteTable('asset_labels', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  name: text('name').notNull(),
  color: text('color').default('#8b5cf6').notNull(),
  description: text('description'),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_asset_labels_user').on(table.userId)
]);

export const assetTemplatesTable = sqliteTable('asset_templates', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  name: text('name').notNull(),
  category: text('category').default('Electronics').notNull(),
  defaultWarrantyMonths: integer('default_warranty_months').default(12),
  defaultReturnDays: integer('default_return_days').default(30),
  defaultDepreciationMethod: text('default_depreciation_method').default('straight_line'),
  defaultUsefulLifeYears: real('default_useful_life_years').default(5),
  fieldsSchemaJson: text('fields_schema_json').default('[]').notNull(),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_asset_templates_user').on(table.userId)
]);

export const inventoryTable = sqliteTable('inventory', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  assetTag: text('asset_tag'),
  locationId: text('location_id').references(() => assetLocationsTable.id, { onDelete: 'set null' }),
  parentItemId: text('parent_item_id'),
  isKit: integer('is_kit').default(0).notNull(),
  itemName: text('item_name').notNull(),
  brand: text('brand'),
  modelNumber: text('model_number'),
  serialNumber: text('serial_number'),
  barcode: text('barcode'),
  category: text('category').default('Other'),
  description: text('description'),
  labelsJson: text('labels_json').default('[]'),
  customFieldsJson: text('custom_fields_json').default('[]'),
  quantity: integer('quantity').default(1),
  minQuantity: integer('min_quantity').default(0),
  isConsumable: integer('is_consumable').default(0),
  cost: real('cost'),
  currentValue: real('current_value'),
  currency: text('currency').default('USD'),
  depreciationMethod: text('depreciation_method').default('none'), // 'none' | 'straight_line' | 'declining_balance'
  usefulLifeYears: real('useful_life_years'),
  salvageValue: real('salvage_value'),
  purchaseDate: text('purchase_date'),
  returnWindowDays: integer('return_window_days'),
  returnDeadline: text('return_deadline'),
  store: text('store'),
  notes: text('notes'),
  condition: text('condition').default('good'), // 'new' | 'excellent' | 'good' | 'fair' | 'poor' | 'broken'
  status: text('status').default('active'), // 'active' | 'maintenance' | 'checked_out' | 'sold' | 'discarded' | 'lost'
  checkedOutTo: text('checked_out_to'),
  checkedOutAt: text('checked_out_at'),
  dueBackAt: text('due_back_at'),
  heirAssignee: text('heir_assignee'),
  isInsured: integer('is_insured').default(0),
  isFavorite: integer('is_favorite').default(0),
  warrantyExpiry: text('warranty_expiry'),
  photoR2Key: text('photo_r2_key'),
  serialPhotoR2Key: text('serial_photo_r2_key'),
  receiptR2Key: text('receipt_r2_key'),
  manualR2Key: text('manual_r2_key'),
  recallStatus: text('recall_status').default('none'), // 'none' | 'check_needed' | 'recalled' | 'resolved'
  recallNote: text('recall_note'),
  financeEntryId: text('finance_entry_id').references(() => financeTable.id, { onDelete: 'set null' }),
  createdAt: text('created_at').default(sql`(datetime('now'))`),
  updatedAt: text('updated_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_inventory_user').on(table.userId),
  index('idx_inventory_location').on(table.userId, table.locationId),
  index('idx_inventory_parent').on(table.userId, table.parentItemId),
  index('idx_inventory_status').on(table.userId, table.status)
]);

export const warrantiesTable = sqliteTable('warranties', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  inventoryId: text('inventory_id').references(() => inventoryTable.id, { onDelete: 'cascade' }),
  providerName: text('provider_name').notNull(),
  warrantyType: text('warranty_type').default('manufacturer'), // 'manufacturer' | 'extended' | 'retailer' | 'credit_card' | 'statutory' | 'service_contract' | 'insurance_addon'
  startDate: text('start_date'),
  durationMonths: integer('duration_months'),
  expiryDate: text('expiry_date').notNull(),
  policyNumber: text('policy_number'),
  coverageNotes: text('coverage_notes'),
  claimUrl: text('claim_url'),
  claimPhone: text('claim_phone'),
  claimEmail: text('claim_email'),
  documentUrl: text('document_url'),
  status: text('status').default('active'), // 'active' | 'expiring_soon' | 'expired' | 'claimed' | 'void'
  notified90Days: integer('notified_90_days').default(0),
  notified60Days: integer('notified_60_days').default(0),
  notified30Days: integer('notified_30_days').default(0),
  notified7Days: integer('notified_7_days').default(0),
  notified0Days: integer('notified_0_days').default(0),
  createdAt: text('created_at').default(sql`(datetime('now'))`),
  updatedAt: text('updated_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_warranties_user').on(table.userId),
  index('idx_warranties_expiry').on(table.userId, table.expiryDate)
]);

export const vaultDocumentsTable = sqliteTable('vault_documents', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  inventoryId: text('inventory_id').references(() => inventoryTable.id, { onDelete: 'set null' }),
  title: text('title').notNull(),
  category: text('category').default('Identity'), // 'Identity' | 'Legal' | 'Financial' | 'Health' | 'Asset' | 'Home'
  docType: text('doc_type').default('receipt'), // 'receipt' | 'warranty' | 'manual' | 'certificate' | 'contract' | 'deed' | 'insurance_policy' | 'appraisal' | 'identity' | 'other'
  r2Key: text('r2_key').notNull(),
  ivHex: text('iv_hex').notNull(),
  isEncrypted: integer('is_encrypted').default(1).notNull(),
  checksumSha256: text('checksum_sha256'),
  fileName: text('file_name'),
  fileSize: integer('file_size').notNull(),
  mimeType: text('mime_type').default('application/octet-stream'),
  expiryDate: text('expiry_date'), // stored unencrypted for renewal reminders
  cancelByDate: text('cancel_by_date'), // for contracts / subscriptions cancel deadlines
  tagsJson: text('tags_json').default('[]'),
  notes: text('notes'),
  notified30Days: integer('notified_30_days').default(0),
  notified7Days: integer('notified_7_days').default(0),
  createdAt: text('created_at').default(sql`(datetime('now'))`),
  updatedAt: text('updated_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_vault_docs_user').on(table.userId),
  index('idx_vault_docs_inventory').on(table.userId, table.inventoryId)
]);

export const assetMaintenanceLogsTable = sqliteTable('asset_maintenance_logs', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  inventoryId: text('inventory_id').references(() => inventoryTable.id, { onDelete: 'cascade' }),
  locationId: text('location_id').references(() => assetLocationsTable.id, { onDelete: 'set null' }),
  title: text('title').notNull(),
  logType: text('log_type').default('routine').notNull(), // 'routine' | 'repair' | 'calibration' | 'inspection' | 'renovation' | 'upgrade'
  status: text('status').default('scheduled').notNull(), // 'scheduled' | 'completed' | 'overdue' | 'skipped'
  dueDate: text('due_date'),
  completedDate: text('completed_date'),
  recurrenceDays: integer('recurrence_days'),
  cost: real('cost').default(0),
  provider: text('provider'),
  partsUsed: text('parts_used'),
  notes: text('notes'),
  warrantyPreserved: integer('warranty_preserved').default(1),
  createdAt: text('created_at').default(sql`(datetime('now'))`),
  updatedAt: text('updated_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_asset_maint_user').on(table.userId),
  index('idx_asset_maint_due').on(table.userId, table.dueDate)
]);

export const assetInsurancePoliciesTable = sqliteTable('asset_insurance_policies', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  providerName: text('provider_name').notNull(),
  policyNumber: text('policy_number'),
  policyType: text('policy_type').default('homeowners').notNull(), // 'homeowners' | 'renters' | 'auto' | 'valuables' | 'business' | 'health' | 'other'
  coverageLimit: real('coverage_limit').default(0).notNull(),
  deductible: real('deductible').default(0),
  singleItemCap: real('single_item_cap'),
  premiumAmount: real('premium_amount').default(0),
  billingCycle: text('billing_cycle').default('annual'), // 'monthly' | 'quarterly' | 'annual'
  renewalDate: text('renewal_date'),
  agentName: text('agent_name'),
  agentContact: text('agent_contact'),
  notes: text('notes'),
  status: text('status').default('active').notNull(), // 'active' | 'expired' | 'cancelled'
  createdAt: text('created_at').default(sql`(datetime('now'))`),
  updatedAt: text('updated_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_asset_policies_user').on(table.userId)
]);

export const assetClaimsTable = sqliteTable('asset_claims', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  inventoryId: text('inventory_id').references(() => inventoryTable.id, { onDelete: 'set null' }),
  warrantyId: text('warranty_id').references(() => warrantiesTable.id, { onDelete: 'set null' }),
  policyId: text('policy_id').references(() => assetInsurancePoliciesTable.id, { onDelete: 'set null' }),
  claimType: text('claim_type').default('warranty').notNull(), // 'warranty' | 'insurance' | 'return' | 'recall'
  claimNumber: text('claim_number'),
  status: text('status').default('draft').notNull(), // 'draft' | 'submitted' | 'under_review' | 'approved' | 'denied' | 'paid' | 'closed'
  incidentDate: text('incident_date'),
  claimedAmount: real('claimed_amount').default(0),
  payoutAmount: real('payout_amount').default(0),
  outOfPocket: real('out_of_pocket').default(0),
  description: text('description'),
  correspondenceNotes: text('correspondence_notes'),
  createdAt: text('created_at').default(sql`(datetime('now'))`),
  updatedAt: text('updated_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_asset_claims_user').on(table.userId)
]);

export const assetAuditLogsTable = sqliteTable('asset_audit_logs', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  entityType: text('entity_type').notNull(), // 'inventory' | 'location' | 'warranty' | 'vault' | 'maintenance' | 'insurance' | 'claim' | 'label' | 'template'
  entityId: text('entity_id').notNull(),
  action: text('action').notNull(), // 'created' | 'updated' | 'deleted' | 'checked_out' | 'checked_in' | 'completed' | 'imported' | 'uploaded'
  summary: text('summary').notNull(),
  metadataJson: text('metadata_json'),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_asset_audit_user').on(table.userId, table.createdAt)
]);

export const assetNotificationsTable = sqliteTable('asset_notifications', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  entityType: text('entity_type').notNull(),
  entityId: text('entity_id').notNull(),
  alertKind: text('alert_kind').notNull(), // 'warranty_90' | 'warranty_60' | 'warranty_30' | 'warranty_7' | 'warranty_0' | 'return_deadline' | 'maintenance_due' | 'low_stock' | 'vault_expiry' | 'contract_cancel' | 'recall_alert' | 'checkout_overdue'
  severity: text('severity').default('warning').notNull(), // 'info' | 'warning' | 'critical'
  title: text('title').notNull(),
  message: text('message').notNull(),
  dueDate: text('due_date'),
  isRead: integer('is_read').default(0).notNull(),
  isDismissed: integer('is_dismissed').default(0).notNull(),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_asset_notif_user').on(table.userId, table.isRead, table.isDismissed)
]);

export const assetNotificationPrefsTable = sqliteTable('asset_notification_prefs', {
  userId: text('user_id').primaryKey().references(() => usersTable.id, { onDelete: 'cascade' }),
  warrantyDaysJson: text('warranty_days_json').default('[90,60,30,7,0]').notNull(),
  returnDaysJson: text('return_days_json').default('[7,3,1,0]').notNull(),
  maintenanceDaysBefore: integer('maintenance_days_before').default(7).notNull(),
  vaultExpiryDaysBefore: integer('vault_expiry_days_before').default(30).notNull(),
  emailEnabled: integer('email_enabled').default(1).notNull(),
  pushEnabled: integer('push_enabled').default(1).notNull(),
  inAppEnabled: integer('in_app_enabled').default(1).notNull(),
  recallAlertsEnabled: integer('recall_alerts_enabled').default(1).notNull(),
  updatedAt: text('updated_at').default(sql`(datetime('now'))`)
});

export const assetShareLinksTable = sqliteTable('asset_share_links', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  token: text('token').notNull().unique(),
  title: text('title').notNull(),
  includeValues: integer('include_values').default(1).notNull(),
  includeWarranties: integer('include_warranties').default(1).notNull(),
  expiresAt: text('expires_at').notNull(),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_asset_share_links_user').on(table.userId),
  index('idx_asset_share_links_token').on(table.token)
]);

export type AssetLocation = typeof assetLocationsTable.$inferSelect;
export type AssetLabel = typeof assetLabelsTable.$inferSelect;
export type AssetTemplate = typeof assetTemplatesTable.$inferSelect;
export type InventoryItem = typeof inventoryTable.$inferSelect;
export type Warranty = typeof warrantiesTable.$inferSelect;
export type VaultDocument = typeof vaultDocumentsTable.$inferSelect;
export type AssetMaintenanceLog = typeof assetMaintenanceLogsTable.$inferSelect;
export type AssetInsurancePolicy = typeof assetInsurancePoliciesTable.$inferSelect;
export type AssetClaim = typeof assetClaimsTable.$inferSelect;
export type AssetAuditLog = typeof assetAuditLogsTable.$inferSelect;
export type AssetNotification = typeof assetNotificationsTable.$inferSelect;
export type AssetNotificationPrefs = typeof assetNotificationPrefsTable.$inferSelect;
export type AssetShareLink = typeof assetShareLinksTable.$inferSelect;
