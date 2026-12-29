import { Hono } from 'hono';
import { z } from 'zod';
import { desc, eq } from 'drizzle-orm';
import {
  assetAuditLogsTable,
  assetClaimsTable,
  assetInsurancePoliciesTable,
  assetLocationsTable,
  assetMaintenanceLogsTable,
  assetNotificationsTable,
  inventoryTable,
  vaultDocumentsTable,
  warrantiesTable
} from '@lifesolver/database';
import { getTenantDb } from '../_core/tenantDb';
import { jsonError, jsonOk } from '../_core/response';
import type { AppVariables, Env } from '../types';
import {
  addDaysIso,
  computeDepreciatedValue,
  daysUntil,
  escapeCsvCell,
  generateNextAssetTag,
  logAssetAudit,
  parseCsvLine,
  safeParseJson,
  todayIsoDate
} from './helpers';

const customFieldSchema = z.object({
  key: z.string().trim().min(1).max(60),
  type: z.enum(['text', 'number', 'date', 'url', 'boolean']).default('text'),
  value: z.string().max(1000)
});

const itemInputSchema = z.object({
  itemName: z.string().trim().min(1).max(160),
  assetTag: z.string().trim().max(40).nullable().optional(),
  locationId: z.string().nullable().optional(),
  parentItemId: z.string().nullable().optional(),
  isKit: z.boolean().optional(),
  brand: z.string().trim().max(100).nullable().optional(),
  modelNumber: z.string().trim().max(100).nullable().optional(),
  serialNumber: z.string().trim().max(120).nullable().optional(),
  barcode: z.string().trim().max(120).nullable().optional(),
  category: z.string().trim().max(60).optional(),
  description: z.string().max(2000).nullable().optional(),
  labels: z.array(z.string().trim().min(1).max(40)).max(20).optional(),
  customFields: z.array(customFieldSchema).max(30).optional(),
  quantity: z.number().int().min(0).max(1_000_000).optional(),
  minQuantity: z.number().int().min(0).max(1_000_000).optional(),
  isConsumable: z.boolean().optional(),
  cost: z.number().min(0).nullable().optional(),
  currentValue: z.number().min(0).nullable().optional(),
  currency: z.string().trim().min(3).max(5).optional(),
  depreciationMethod: z.enum(['none', 'straight_line', 'declining_balance']).optional(),
  usefulLifeYears: z.number().min(0.1).max(100).nullable().optional(),
  salvageValue: z.number().min(0).nullable().optional(),
  purchaseDate: z.string().nullable().optional(),
  returnWindowDays: z.number().int().min(0).max(365).nullable().optional(),
  returnDeadline: z.string().nullable().optional(),
  store: z.string().trim().max(120).nullable().optional(),
  notes: z.string().max(4000).nullable().optional(),
  condition: z.enum(['new', 'excellent', 'good', 'fair', 'poor', 'broken']).optional(),
  status: z.enum(['active', 'maintenance', 'checked_out', 'sold', 'discarded', 'lost']).optional(),
  heirAssignee: z.string().trim().max(120).nullable().optional(),
  isInsured: z.boolean().optional(),
  isFavorite: z.boolean().optional(),
  warrantyExpiry: z.string().nullable().optional(),
  recallStatus: z.enum(['none', 'check_needed', 'recalled', 'resolved']).optional(),
  recallNote: z.string().max(500).nullable().optional(),
  financeEntryId: z.string().nullable().optional()
});

function serializeItem(row: typeof inventoryTable.$inferSelect) {
  const estimatedValue = computeDepreciatedValue(row);
  return {
    ...row,
    isKit: Boolean(row.isKit),
    isConsumable: Boolean(row.isConsumable),
    isInsured: Boolean(row.isInsured),
    isFavorite: Boolean(row.isFavorite),
    labels: safeParseJson<string[]>(row.labelsJson, []),
    customFields: safeParseJson<Array<{ key: string; type: string; value: string }>>(row.customFieldsJson, []),
    estimatedValue,
    warrantyDaysLeft: daysUntil(row.warrantyExpiry),
    returnDaysLeft: daysUntil(row.returnDeadline),
    isLowStock: Boolean(row.isConsumable) && (row.minQuantity ?? 0) > 0 && (row.quantity ?? 0) <= (row.minQuantity ?? 0)
  };
}

export const inventoryRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

// ── Summary / Dashboard KPIs ───────────────────────────
inventoryRoute.get('/summary', async (c) => {
  const tenantDb = getTenantDb(c);
  const today = todayIsoDate();

  const [items, warranties, docs, maintLogs, policies, claims, notifications, locations] = await Promise.all([
    tenantDb.findMany(inventoryTable),
    tenantDb.findMany(warrantiesTable),
    tenantDb.findMany(vaultDocumentsTable),
    tenantDb.findMany(assetMaintenanceLogsTable),
    tenantDb.findMany(assetInsurancePoliciesTable),
    tenantDb.findMany(assetClaimsTable),
    tenantDb.findMany(assetNotificationsTable),
    tenantDb.findMany(assetLocationsTable)
  ]);

  let totalPurchaseCost = 0;
  let totalCurrentValue = 0;
  let insuredValue = 0;
  let activeCount = 0;
  let kitCount = 0;
  let checkedOutCount = 0;
  let lowStockCount = 0;
  let recallAlertCount = 0;
  let returnWindowsSoon = 0;

  for (const item of items) {
    if (item.status === 'sold' || item.status === 'discarded') continue;
    activeCount++;
    const qty = Math.max(1, item.quantity ?? 1);
    const unitCost = Number(item.cost ?? 0);
    const est = computeDepreciatedValue(item);
    totalPurchaseCost += unitCost * qty;
    totalCurrentValue += est * qty;
    if (item.isInsured) insuredValue += est * qty;
    if (item.isKit) kitCount++;
    if (item.checkedOutTo || item.status === 'checked_out') checkedOutCount++;
    if (item.isConsumable && (item.minQuantity ?? 0) > 0 && (item.quantity ?? 0) <= (item.minQuantity ?? 0)) {
      lowStockCount++;
    }
    if (item.recallStatus === 'recalled' || item.recallStatus === 'check_needed') {
      recallAlertCount++;
    }
    const rDays = daysUntil(item.returnDeadline, today);
    if (rDays !== null && rDays >= 0 && rDays <= 14) returnWindowsSoon++;
  }

  let activeWarranties = 0;
  let expiringWarranties30 = 0;
  let expiringWarranties90 = 0;
  let expiredWarranties = 0;
  for (const w of warranties) {
    const d = daysUntil(w.expiryDate, today);
    if (d === null) continue;
    if (d < 0) expiredWarranties++;
    else {
      activeWarranties++;
      if (d <= 30) expiringWarranties30++;
      if (d <= 90) expiringWarranties90++;
    }
  }

  const maintenanceDue = maintLogs.filter((m) => {
    if (m.status === 'completed' || m.status === 'skipped' || !m.dueDate) return false;
    const d = daysUntil(m.dueDate, today);
    return d !== null && d <= 14;
  }).length;

  const totalMaintenanceSpend = maintLogs.reduce((acc, m) => acc + Number(m.cost ?? 0), 0);
  const totalCoverageLimit = policies
    .filter((p) => p.status === 'active')
    .reduce((acc, p) => acc + Number(p.coverageLimit ?? 0), 0);

  const vaultBytes = docs.reduce((acc, d) => acc + Number(d.fileSize ?? 0), 0);
  const unreadAlerts = notifications.filter((n) => n.isRead === 0 && n.isDismissed === 0).length;
  const openClaims = claims.filter((cl) => !['paid', 'denied', 'closed'].includes(cl.status)).length;

  return jsonOk(c, {
    totalItems: activeCount,
    totalLocations: locations.length,
    kitCount,
    checkedOutCount,
    lowStockCount,
    recallAlertCount,
    returnWindowsSoon,
    totalPurchaseCost: Math.round(totalPurchaseCost * 100) / 100,
    totalCurrentValue: Math.round(totalCurrentValue * 100) / 100,
    depreciationDelta: Math.round((totalPurchaseCost - totalCurrentValue) * 100) / 100,
    insuredValue: Math.round(insuredValue * 100) / 100,
    totalCoverageLimit: Math.round(totalCoverageLimit * 100) / 100,
    coverageGap: Math.round(Math.max(0, insuredValue - totalCoverageLimit) * 100) / 100,
    activeWarranties,
    expiringWarranties30,
    expiringWarranties90,
    expiredWarranties,
    maintenanceDue,
    totalMaintenanceSpend: Math.round(totalMaintenanceSpend * 100) / 100,
    vaultDocCount: docs.length,
    vaultBytes,
    openClaims,
    unreadAlerts
  });
});

// ── List Inventory ─────────────────────────────────────
inventoryRoute.get('/inventory', async (c) => {
  const tenantDb = getTenantDb(c);
  const q = (c.req.query('q') || '').trim().toLowerCase();
  const category = c.req.query('category') || '';
  const status = c.req.query('status') || '';
  const locationId = c.req.query('locationId') || '';
  const label = c.req.query('label') || '';
  const filter = c.req.query('filter') || ''; // 'kits' | 'consumables' | 'low_stock' | 'checked_out' | 'insured' | 'recalled' | 'favorites'

  const rows = await tenantDb.raw
    .select()
    .from(inventoryTable)
    .where(eq(inventoryTable.userId, tenantDb.userId))
    .orderBy(desc(inventoryTable.updatedAt), desc(inventoryTable.createdAt))
    .all();

  const items = rows.map(serializeItem).filter((item) => {
    if (category && category !== 'all' && item.category !== category) return false;
    if (status && status !== 'all' && item.status !== status) return false;
    if (locationId && locationId !== 'all' && item.locationId !== locationId) return false;
    if (label && !item.labels.includes(label)) return false;
    if (filter === 'kits' && !item.isKit) return false;
    if (filter === 'consumables' && !item.isConsumable) return false;
    if (filter === 'low_stock' && !item.isLowStock) return false;
    if (filter === 'checked_out' && !item.checkedOutTo && item.status !== 'checked_out') return false;
    if (filter === 'insured' && !item.isInsured) return false;
    if (filter === 'recalled' && item.recallStatus !== 'recalled' && item.recallStatus !== 'check_needed') return false;
    if (filter === 'favorites' && !item.isFavorite) return false;
    if (q) {
      const hay = [
        item.itemName,
        item.assetTag,
        item.brand,
        item.modelNumber,
        item.serialNumber,
        item.barcode,
        item.store,
        item.category,
        item.notes,
        item.checkedOutTo,
        item.heirAssignee,
        ...item.labels
      ]
        .filter(Boolean)
        .join(' ')
        .toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });

  return jsonOk(c, { items });
});

// ── CSV Export ─────────────────────────────────────────
inventoryRoute.get('/inventory/export/csv', async (c) => {
  const tenantDb = getTenantDb(c);
  const rows = await tenantDb.findMany(inventoryTable);
  const headers = [
    'asset_tag', 'item_name', 'brand', 'model_number', 'serial_number', 'barcode',
    'category', 'quantity', 'cost', 'current_value', 'currency', 'purchase_date',
    'return_deadline', 'warranty_expiry', 'store', 'condition', 'status',
    'checked_out_to', 'heir_assignee', 'is_insured', 'recall_status', 'labels', 'notes'
  ];
  const lines = [headers.join(',')];
  for (const r of rows) {
    lines.push([
      r.assetTag, r.itemName, r.brand, r.modelNumber, r.serialNumber, r.barcode,
      r.category, r.quantity, r.cost, computeDepreciatedValue(r), r.currency, r.purchaseDate,
      r.returnDeadline, r.warrantyExpiry, r.store, r.condition, r.status,
      r.checkedOutTo, r.heirAssignee, r.isInsured ? 'yes' : 'no', r.recallStatus,
      safeParseJson<string[]>(r.labelsJson, []).join(';'), r.notes
    ].map(escapeCsvCell).join(','));
  }

  return new Response(lines.join('\n'), {
    status: 200,
    headers: {
      'Content-Type': 'text/csv; charset=utf-8',
      'Content-Disposition': `attachment; filename="lifesolver-assets-${todayIsoDate()}.csv"`
    }
  });
});

// ── CSV Import ─────────────────────────────────────────
inventoryRoute.post('/inventory/import/csv', async (c) => {
  const tenantDb = getTenantDb(c);
  const body = (await c.req.json().catch(() => null)) as { csv?: string } | null;
  if (!body?.csv || typeof body.csv !== 'string') {
    return jsonError(c, 'CSV text is required', 'VALIDATION_ERROR', 400);
  }
  const rawLines = body.csv.split(/\r?\n/).map((l) => l.trim()).filter(Boolean);
  if (rawLines.length < 2) {
    return jsonError(c, 'CSV must include a header row and at least one item row', 'VALIDATION_ERROR', 400);
  }
  const headers = parseCsvLine(rawLines[0]).map((h) => h.toLowerCase().trim());
  const idx = (name: string) => headers.indexOf(name);
  const nameIdx = idx('item_name') !== -1 ? idx('item_name') : idx('name');
  if (nameIdx === -1) {
    return jsonError(c, 'CSV must include an item_name or name column', 'VALIDATION_ERROR', 400);
  }

  let imported = 0;
  for (const line of rawLines.slice(1, 201)) {
    const cols = parseCsvLine(line);
    const itemName = cols[nameIdx]?.trim();
    if (!itemName) continue;
    const id = crypto.randomUUID();
    const assetTag = (idx('asset_tag') !== -1 ? cols[idx('asset_tag')] : '') || await generateNextAssetTag(tenantDb);
    const costRaw = idx('cost') !== -1 ? Number(cols[idx('cost')]) : NaN;
    const qtyRaw = idx('quantity') !== -1 ? parseInt(cols[idx('quantity')], 10) : 1;
    const labelsRaw = idx('labels') !== -1 ? cols[idx('labels')] : '';

    await tenantDb.insertOne(inventoryTable, {
      id,
      assetTag,
      itemName: itemName.slice(0, 160),
      brand: idx('brand') !== -1 ? cols[idx('brand')] || null : null,
      modelNumber: idx('model_number') !== -1 ? cols[idx('model_number')] || null : null,
      serialNumber: idx('serial_number') !== -1 ? cols[idx('serial_number')] || null : null,
      barcode: idx('barcode') !== -1 ? cols[idx('barcode')] || null : null,
      category: (idx('category') !== -1 ? cols[idx('category')] : '') || 'Other',
      quantity: Number.isFinite(qtyRaw) && qtyRaw >= 0 ? qtyRaw : 1,
      cost: Number.isFinite(costRaw) && costRaw >= 0 ? costRaw : null,
      purchaseDate: idx('purchase_date') !== -1 ? cols[idx('purchase_date')] || null : null,
      warrantyExpiry: idx('warranty_expiry') !== -1 ? cols[idx('warranty_expiry')] || null : null,
      returnDeadline: idx('return_deadline') !== -1 ? cols[idx('return_deadline')] || null : null,
      store: idx('store') !== -1 ? cols[idx('store')] || null : null,
      condition: (idx('condition') !== -1 ? cols[idx('condition')] : '') || 'good',
      status: (idx('status') !== -1 ? cols[idx('status')] : '') || 'active',
      labelsJson: JSON.stringify(labelsRaw ? labelsRaw.split(';').map((s) => s.trim()).filter(Boolean) : []),
      notes: idx('notes') !== -1 ? cols[idx('notes')] || null : null,
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString()
    });
    imported++;
  }

  await logAssetAudit(tenantDb, {
    entityType: 'inventory',
    entityId: 'bulk-import',
    action: 'imported',
    summary: `Imported ${imported} asset(s) from CSV`
  });

  return jsonOk(c, { imported }, 201);
});

// ── Create Asset ───────────────────────────────────────
inventoryRoute.post('/inventory', async (c) => {
  const tenantDb = getTenantDb(c);
  const parsed = itemInputSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) {
    return jsonError(c, parsed.error.issues[0]?.message || 'Invalid asset payload', 'VALIDATION_ERROR', 400);
  }
  const d = parsed.data;
  const id = crypto.randomUUID();
  const now = new Date().toISOString();
  const assetTag = d.assetTag?.trim() || await generateNextAssetTag(tenantDb);
  const returnDeadline =
    d.returnDeadline ||
    (d.purchaseDate && d.returnWindowDays && d.returnWindowDays > 0
      ? addDaysIso(d.purchaseDate, d.returnWindowDays)
      : null);

  const created = await tenantDb.insertOne(inventoryTable, {
    id,
    assetTag,
    locationId: d.locationId || null,
    parentItemId: d.parentItemId || null,
    isKit: d.isKit ? 1 : 0,
    itemName: d.itemName,
    brand: d.brand ?? null,
    modelNumber: d.modelNumber ?? null,
    serialNumber: d.serialNumber ?? null,
    barcode: d.barcode ?? null,
    category: d.category || 'Other',
    description: d.description ?? null,
    labelsJson: JSON.stringify(d.labels ?? []),
    customFieldsJson: JSON.stringify(d.customFields ?? []),
    quantity: d.quantity ?? 1,
    minQuantity: d.minQuantity ?? 0,
    isConsumable: d.isConsumable ? 1 : 0,
    cost: d.cost ?? null,
    currentValue: d.currentValue ?? null,
    currency: d.currency || 'USD',
    depreciationMethod: d.depreciationMethod || 'none',
    usefulLifeYears: d.usefulLifeYears ?? null,
    salvageValue: d.salvageValue ?? null,
    purchaseDate: d.purchaseDate || null,
    returnWindowDays: d.returnWindowDays ?? null,
    returnDeadline,
    store: d.store ?? null,
    notes: d.notes ?? null,
    condition: d.condition || 'good',
    status: d.status || 'active',
    heirAssignee: d.heirAssignee ?? null,
    isInsured: d.isInsured ? 1 : 0,
    isFavorite: d.isFavorite ? 1 : 0,
    warrantyExpiry: d.warrantyExpiry || null,
    recallStatus: d.recallStatus || 'none',
    recallNote: d.recallNote ?? null,
    financeEntryId: d.financeEntryId || null,
    createdAt: now,
    updatedAt: now
  });

  await logAssetAudit(tenantDb, {
    entityType: 'inventory',
    entityId: id,
    action: 'created',
    summary: `Added asset ${assetTag}: ${d.itemName}`
  });

  return jsonOk(c, { item: serializeItem(created) }, 201);
});

// ── Single Asset Detail + Provenance Bundle ────────────
inventoryRoute.get('/inventory/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const item = await tenantDb.findById(inventoryTable, id);
  if (!item) return jsonError(c, 'Asset not found', 'NOT_FOUND', 404);
  return jsonOk(c, { item: serializeItem(item) });
});

inventoryRoute.get('/inventory/:id/provenance', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const item = await tenantDb.findById(inventoryTable, id);
  if (!item) return jsonError(c, 'Asset not found', 'NOT_FOUND', 404);

  const [warranties, maintenance, documents, children, audit] = await Promise.all([
    tenantDb.findMany(warrantiesTable, eq(warrantiesTable.inventoryId, id)),
    tenantDb.findMany(assetMaintenanceLogsTable, eq(assetMaintenanceLogsTable.inventoryId, id)),
    tenantDb.findMany(vaultDocumentsTable, eq(vaultDocumentsTable.inventoryId, id)),
    tenantDb.findMany(inventoryTable, eq(inventoryTable.parentItemId, id)),
    tenantDb.findMany(assetAuditLogsTable, eq(assetAuditLogsTable.entityId, id))
  ]);

  const location = item.locationId ? await tenantDb.findById(assetLocationsTable, item.locationId) : null;

  return jsonOk(c, {
    generatedAt: new Date().toISOString(),
    item: serializeItem(item),
    location,
    kitMembers: children.map(serializeItem),
    warranties,
    maintenance,
    documents,
    audit
  });
});

// ── Update Asset ───────────────────────────────────────
inventoryRoute.patch('/inventory/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const existing = await tenantDb.findById(inventoryTable, id);
  if (!existing) return jsonError(c, 'Asset not found', 'NOT_FOUND', 404);

  const parsed = itemInputSchema.partial().safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) {
    return jsonError(c, parsed.error.issues[0]?.message || 'Invalid asset update', 'VALIDATION_ERROR', 400);
  }
  const d = parsed.data;
  const pDate = d.purchaseDate !== undefined ? d.purchaseDate : existing.purchaseDate;
  const rWin = d.returnWindowDays !== undefined ? d.returnWindowDays : existing.returnWindowDays;
  const returnDeadline =
    d.returnDeadline !== undefined
      ? d.returnDeadline
      : pDate && rWin && rWin > 0 && (d.purchaseDate !== undefined || d.returnWindowDays !== undefined)
        ? addDaysIso(pDate, rWin)
        : existing.returnDeadline;

  const updated = await tenantDb.updateById(inventoryTable, id, {
    ...(d.itemName !== undefined ? { itemName: d.itemName } : {}),
    ...(d.assetTag !== undefined ? { assetTag: d.assetTag } : {}),
    ...(d.locationId !== undefined ? { locationId: d.locationId || null } : {}),
    ...(d.parentItemId !== undefined ? { parentItemId: d.parentItemId || null } : {}),
    ...(d.isKit !== undefined ? { isKit: d.isKit ? 1 : 0 } : {}),
    ...(d.brand !== undefined ? { brand: d.brand } : {}),
    ...(d.modelNumber !== undefined ? { modelNumber: d.modelNumber } : {}),
    ...(d.serialNumber !== undefined ? { serialNumber: d.serialNumber } : {}),
    ...(d.barcode !== undefined ? { barcode: d.barcode } : {}),
    ...(d.category !== undefined ? { category: d.category } : {}),
    ...(d.description !== undefined ? { description: d.description } : {}),
    ...(d.labels !== undefined ? { labelsJson: JSON.stringify(d.labels) } : {}),
    ...(d.customFields !== undefined ? { customFieldsJson: JSON.stringify(d.customFields) } : {}),
    ...(d.quantity !== undefined ? { quantity: d.quantity } : {}),
    ...(d.minQuantity !== undefined ? { minQuantity: d.minQuantity } : {}),
    ...(d.isConsumable !== undefined ? { isConsumable: d.isConsumable ? 1 : 0 } : {}),
    ...(d.cost !== undefined ? { cost: d.cost } : {}),
    ...(d.currentValue !== undefined ? { currentValue: d.currentValue } : {}),
    ...(d.currency !== undefined ? { currency: d.currency } : {}),
    ...(d.depreciationMethod !== undefined ? { depreciationMethod: d.depreciationMethod } : {}),
    ...(d.usefulLifeYears !== undefined ? { usefulLifeYears: d.usefulLifeYears } : {}),
    ...(d.salvageValue !== undefined ? { salvageValue: d.salvageValue } : {}),
    ...(d.purchaseDate !== undefined ? { purchaseDate: d.purchaseDate } : {}),
    ...(d.returnWindowDays !== undefined ? { returnWindowDays: d.returnWindowDays } : {}),
    returnDeadline,
    ...(d.store !== undefined ? { store: d.store } : {}),
    ...(d.notes !== undefined ? { notes: d.notes } : {}),
    ...(d.condition !== undefined ? { condition: d.condition } : {}),
    ...(d.status !== undefined ? { status: d.status } : {}),
    ...(d.heirAssignee !== undefined ? { heirAssignee: d.heirAssignee } : {}),
    ...(d.isInsured !== undefined ? { isInsured: d.isInsured ? 1 : 0 } : {}),
    ...(d.isFavorite !== undefined ? { isFavorite: d.isFavorite ? 1 : 0 } : {}),
    ...(d.warrantyExpiry !== undefined ? { warrantyExpiry: d.warrantyExpiry } : {}),
    ...(d.recallStatus !== undefined ? { recallStatus: d.recallStatus } : {}),
    ...(d.recallNote !== undefined ? { recallNote: d.recallNote } : {}),
    ...(d.financeEntryId !== undefined ? { financeEntryId: d.financeEntryId || null } : {}),
    updatedAt: new Date().toISOString()
  });

  if (updated) {
    await logAssetAudit(tenantDb, {
      entityType: 'inventory',
      entityId: id,
      action: 'updated',
      summary: `Updated asset ${updated.assetTag || ''}: ${updated.itemName}`
    });
  }

  return jsonOk(c, { item: updated ? serializeItem(updated) : null });
});

// ── Check-Out / Check-In Custody Tracking (Shelf.nu) ──
inventoryRoute.post('/inventory/:id/checkout', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const body = z
    .object({
      checkedOutTo: z.string().trim().min(1).max(120),
      dueBackAt: z.string().nullable().optional()
    })
    .safeParse(await c.req.json().catch(() => null));

  if (!body.success) return jsonError(c, 'Borrower name is required', 'VALIDATION_ERROR', 400);

  const updated = await tenantDb.updateById(inventoryTable, id, {
    status: 'checked_out',
    checkedOutTo: body.data.checkedOutTo,
    checkedOutAt: new Date().toISOString(),
    dueBackAt: body.data.dueBackAt || null,
    updatedAt: new Date().toISOString()
  });
  if (!updated) return jsonError(c, 'Asset not found', 'NOT_FOUND', 404);

  await logAssetAudit(tenantDb, {
    entityType: 'inventory',
    entityId: id,
    action: 'checked_out',
    summary: `Checked out "${updated.itemName}" to ${body.data.checkedOutTo}${body.data.dueBackAt ? ` (due ${body.data.dueBackAt})` : ''}`
  });

  return jsonOk(c, { item: serializeItem(updated) });
});

inventoryRoute.post('/inventory/:id/checkin', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const existing = await tenantDb.findById(inventoryTable, id);
  if (!existing) return jsonError(c, 'Asset not found', 'NOT_FOUND', 404);

  const prevHolder = existing.checkedOutTo || 'borrower';
  const updated = await tenantDb.updateById(inventoryTable, id, {
    status: 'active',
    checkedOutTo: null,
    checkedOutAt: null,
    dueBackAt: null,
    updatedAt: new Date().toISOString()
  });

  if (updated) {
    await logAssetAudit(tenantDb, {
      entityType: 'inventory',
      entityId: id,
      action: 'checked_in',
      summary: `Checked in "${updated.itemName}" from ${prevHolder}`
    });
  }

  return jsonOk(c, { item: updated ? serializeItem(updated) : null });
});

// ── Delete Asset ───────────────────────────────────────
inventoryRoute.delete('/inventory/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const existing = await tenantDb.findById(inventoryTable, id);
  if (!existing) return jsonError(c, 'Asset not found', 'NOT_FOUND', 404);

  await tenantDb.deleteById(inventoryTable, id);
  await logAssetAudit(tenantDb, {
    entityType: 'inventory',
    entityId: id,
    action: 'deleted',
    summary: `Deleted asset ${existing.assetTag || ''}: ${existing.itemName}`
  });

  return jsonOk(c, { deleted: true });
});
