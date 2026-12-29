export interface CustomField {
  key: string;
  type: 'text' | 'number' | 'date' | 'url' | 'boolean';
  value: string;
}

export interface AssetItem {
  id: string;
  assetTag: string | null;
  locationId: string | null;
  parentItemId: string | null;
  isKit: boolean;
  itemName: string;
  brand: string | null;
  modelNumber: string | null;
  serialNumber: string | null;
  barcode: string | null;
  category: string | null;
  description: string | null;
  labels: string[];
  customFields: CustomField[];
  quantity: number | null;
  minQuantity: number | null;
  isConsumable: boolean;
  cost: number | null;
  currentValue: number | null;
  estimatedValue: number;
  currency: string | null;
  depreciationMethod: 'none' | 'straight_line' | 'declining_balance' | null;
  usefulLifeYears: number | null;
  salvageValue: number | null;
  purchaseDate: string | null;
  returnWindowDays: number | null;
  returnDeadline: string | null;
  returnDaysLeft: number | null;
  store: string | null;
  notes: string | null;
  condition: 'new' | 'excellent' | 'good' | 'fair' | 'poor' | 'broken' | null;
  status: 'active' | 'maintenance' | 'checked_out' | 'sold' | 'discarded' | 'lost' | null;
  checkedOutTo: string | null;
  checkedOutAt: string | null;
  dueBackAt: string | null;
  heirAssignee: string | null;
  isInsured: boolean;
  isFavorite: boolean;
  isLowStock: boolean;
  warrantyExpiry: string | null;
  warrantyDaysLeft: number | null;
  photoR2Key: string | null;
  serialPhotoR2Key: string | null;
  receiptR2Key: string | null;
  manualR2Key: string | null;
  recallStatus: 'none' | 'check_needed' | 'recalled' | 'resolved' | null;
  recallNote: string | null;
  financeEntryId: string | null;
  createdAt: string | null;
  updatedAt: string | null;
}

export interface AssetLocation {
  id: string;
  parentId: string | null;
  name: string;
  locationType: 'property' | 'building' | 'room' | 'shelf' | 'box' | 'storage' | 'vehicle';
  description: string | null;
  color: string | null;
  icon: string | null;
  movingBoxCode: string | null;
  paintCode: string | null;
  sqFt: number | null;
  sortOrder: number;
}

export interface AssetLabel {
  id: string;
  name: string;
  color: string;
  description: string | null;
}

export interface AssetTemplate {
  id: string;
  name: string;
  category: string;
  defaultWarrantyMonths: number | null;
  defaultReturnDays: number | null;
  defaultDepreciationMethod: 'none' | 'straight_line' | 'declining_balance' | null;
  defaultUsefulLifeYears: number | null;
  fieldsSchema: CustomField[];
}

export interface WarrantyRecord {
  id: string;
  inventoryId: string | null;
  providerName: string;
  warrantyType: string | null;
  startDate: string | null;
  durationMonths: number | null;
  expiryDate: string;
  policyNumber: string | null;
  coverageNotes: string | null;
  claimUrl: string | null;
  claimPhone: string | null;
  claimEmail: string | null;
  documentUrl: string | null;
  status: string | null;
  computedStatus?: string;
  daysLeft: number | null;
}

export interface VaultDoc {
  id: string;
  inventoryId: string | null;
  title: string;
  category: string | null;
  docType: string | null;
  r2Key: string;
  ivHex: string;
  isEncrypted: boolean;
  checksumSha256: string | null;
  fileName: string | null;
  fileSize: number;
  mimeType: string | null;
  expiryDate: string | null;
  cancelByDate: string | null;
  tags: string[];
  notes: string | null;
  expiryDaysLeft: number | null;
  cancelByDaysLeft: number | null;
  createdAt: string | null;
}

export interface MaintenanceLog {
  id: string;
  inventoryId: string | null;
  locationId: string | null;
  title: string;
  logType: 'routine' | 'repair' | 'calibration' | 'inspection' | 'renovation' | 'upgrade';
  status: 'scheduled' | 'completed' | 'overdue' | 'skipped';
  dueDate: string | null;
  completedDate: string | null;
  recurrenceDays: number | null;
  cost: number | null;
  provider: string | null;
  partsUsed: string | null;
  notes: string | null;
  warrantyPreserved: boolean;
  daysUntilDue: number | null;
}

export interface InsurancePolicy {
  id: string;
  providerName: string;
  policyNumber: string | null;
  policyType: string;
  coverageLimit: number;
  deductible: number | null;
  singleItemCap: number | null;
  premiumAmount: number | null;
  billingCycle: string | null;
  renewalDate: string | null;
  agentName: string | null;
  agentContact: string | null;
  notes: string | null;
  status: string;
}

export interface ClaimRecord {
  id: string;
  inventoryId: string | null;
  warrantyId: string | null;
  policyId: string | null;
  claimType: 'warranty' | 'insurance' | 'return' | 'recall';
  claimNumber: string | null;
  status: 'draft' | 'submitted' | 'under_review' | 'approved' | 'denied' | 'paid' | 'closed';
  incidentDate: string | null;
  claimedAmount: number | null;
  payoutAmount: number | null;
  outOfPocket: number | null;
  description: string | null;
  correspondenceNotes: string | null;
  createdAt: string | null;
}

export interface AssetAuditLog {
  id: string;
  entityType: string;
  entityId: string;
  action: string;
  summary: string;
  createdAt: string | null;
}

export interface AssetNotification {
  id: string;
  entityType: string;
  entityId: string;
  alertKind: string;
  severity: 'info' | 'warning' | 'critical';
  title: string;
  message: string;
  dueDate: string | null;
  isRead: number;
  isDismissed: number;
  createdAt: string | null;
}

export interface AssetNotificationPrefs {
  warrantyDays: number[];
  returnDays: number[];
  maintenanceDaysBefore: number;
  vaultExpiryDaysBefore: number;
  emailEnabled: boolean;
  pushEnabled: boolean;
  inAppEnabled: boolean;
  recallAlertsEnabled: boolean;
}

export interface AssetsSummary {
  totalItems: number;
  totalLocations: number;
  kitCount: number;
  checkedOutCount: number;
  lowStockCount: number;
  recallAlertCount: number;
  returnWindowsSoon: number;
  totalPurchaseCost: number;
  totalCurrentValue: number;
  depreciationDelta: number;
  insuredValue: number;
  totalCoverageLimit: number;
  coverageGap: number;
  activeWarranties: number;
  expiringWarranties30: number;
  expiringWarranties90: number;
  expiredWarranties: number;
  maintenanceDue: number;
  totalMaintenanceSpend: number;
  vaultDocCount: number;
  vaultBytes: number;
  openClaims: number;
  unreadAlerts: number;
}

export interface RecallMatch {
  title: string;
  recallDate?: string | null;
  date?: string | null;
  hazard?: string | null;
  remedy?: string | null;
  description?: string | null;
  recallNumber?: string | null;
  manufacturer?: string | null;
  url?: string | null;
  agency?: string | null;
}

export interface RecallCheckResponse {
  query?: string;
  totalFound?: number;
  flagged?: boolean;
  checked?: boolean;
  warning?: string;
  source?: string;
  matches: RecallMatch[];
}

export interface BarcodeLookupResult {
  found: boolean;
  barcode?: string;
  source?: string | null;
  itemName?: string | null;
  brand?: string | null;
  modelNumber?: string | null;
  category?: string | null;
  description?: string | null;
  imageUrl?: string | null;
  product?: {
    itemName?: string | null;
    brand?: string | null;
    modelNumber?: string | null;
    category?: string | null;
    description?: string | null;
    imageUrl?: string | null;
  } | null;
}

export interface OcrParsedFields {
  itemName?: string | null;
  brand?: string | null;
  modelNumber?: string | null;
  serialNumber?: string | null;
  store?: string | null;
  cost?: number | null;
  currency?: string | null;
  purchaseDate?: string | null;
  returnWindowDays?: number | null;
  warrantyExpiry?: string | null;
  category?: string | null;
  notes?: string | null;
}

export interface OcrResult extends OcrParsedFields {
  source?: 'ai' | 'fallback' | 'regex' | string;
  parsed?: OcrParsedFields;
  extracted?: OcrParsedFields;
}

export interface FinanceEntryOption {
  id: string;
  description?: string | null;
  payee?: string | null;
  category?: string | null;
  amount: number;
  currency?: string | null;
  date?: string | null;
  isSpecial?: number | boolean;
  receiptUrl?: string | null;
  createdAt?: string | null;
}

export interface AssetShareLink {
  id: string;
  token: string;
  title: string;
  includeValues: boolean;
  includeWarranties: boolean;
  expiresAt: string;
  createdAt?: string | null;
  isExpired?: boolean;
}

export interface PublicSharedAssetItem {
  id: string;
  assetTag: string | null;
  itemName: string;
  brand: string | null;
  modelNumber: string | null;
  serialNumber: string | null;
  category: string | null;
  quantity: number;
  condition: AssetItem['condition'];
  status: AssetItem['status'];
  locationName: string | null;
  purchaseDate: string | null;
  warrantyExpiry: string | null;
  isInsured: boolean;
  recallStatus: AssetItem['recallStatus'];
  cost?: number | null;
  currentValue?: number;
  currency?: string | null;
}

export interface PublicSharedAssetsPayload {
  title: string;
  includeValues: boolean;
  includeWarranties: boolean;
  expiresAt: string;
  createdAt?: string | null;
  summary: {
    totalItems: number;
    insuredItems: number;
    totalValue: number | null;
    activeWarranties: number | null;
  };
  items: PublicSharedAssetItem[];
  warranties: Array<{
    id: string;
    inventoryId: string | null;
    providerName: string;
    warrantyType: string | null;
    expiryDate: string;
    status: string | null;
  }>;
}
