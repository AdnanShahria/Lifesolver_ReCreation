import { Hono } from 'hono';
import { z } from 'zod';
import { desc, eq } from 'drizzle-orm';
import {
  assetClaimsTable,
  assetInsurancePoliciesTable,
  assetMaintenanceLogsTable,
  inventoryTable,
  vaultDocumentsTable,
  warrantiesTable
} from '@lifesolver/database';
import { getTenantDb } from '../_core/tenantDb';
import { jsonError, jsonOk } from '../_core/response';
import type { AppVariables, Env } from '../types';
import {
  addDaysIso,
  addMonthsIso,
  daysUntil,
  logAssetAudit,
  safeParseJson,
  sanitizeFileName,
  syncAssetDocToSecondMind,
  todayIsoDate
} from './helpers';

const MAX_UPLOAD_BYTES = 15 * 1024 * 1024; // 15 MB per file

export const warrantiesVaultRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

// ══════════════════════════════════════════════════════
// ── WARRANTIES ─────────────────────────────────────────
// ══════════════════════════════════════════════════════
const warrantySchema = z.object({
  inventoryId: z.string().nullable().optional(),
  providerName: z.string().trim().min(1).max(140),
  warrantyType: z
    .enum(['manufacturer', 'extended', 'retailer', 'credit_card', 'statutory', 'service_contract', 'insurance_addon'])
    .default('manufacturer'),
  startDate: z.string().nullable().optional(),
  durationMonths: z.number().int().min(1).max(360).nullable().optional(),
  expiryDate: z.string().optional(),
  policyNumber: z.string().max(100).nullable().optional(),
  coverageNotes: z.string().max(2000).nullable().optional(),
  claimUrl: z.string().max(500).nullable().optional(),
  claimPhone: z.string().max(60).nullable().optional(),
  claimEmail: z.string().max(140).nullable().optional(),
  documentUrl: z.string().max(500).nullable().optional(),
  status: z.enum(['active', 'expiring_soon', 'expired', 'claimed', 'void']).optional()
});

warrantiesVaultRoute.get('/warranties', async (c) => {
  const tenantDb = getTenantDb(c);
  const rows = await tenantDb.raw
    .select()
    .from(warrantiesTable)
    .where(eq(warrantiesTable.userId, tenantDb.userId))
    .orderBy(warrantiesTable.expiryDate)
    .all();

  const today = todayIsoDate();
  return jsonOk(c, {
    warranties: rows.map((w) => {
      const daysLeft = daysUntil(w.expiryDate, today);
      const computedStatus =
        w.status === 'claimed' || w.status === 'void'
          ? w.status
          : daysLeft !== null && daysLeft < 0
            ? 'expired'
            : daysLeft !== null && daysLeft <= 30
              ? 'expiring_soon'
              : 'active';
      return { ...w, daysLeft, computedStatus };
    })
  });
});

warrantiesVaultRoute.post('/warranties', async (c) => {
  const tenantDb = getTenantDb(c);
  const parsed = warrantySchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return jsonError(c, parsed.error.issues[0]?.message || 'Invalid warranty', 'VALIDATION_ERROR', 400);

  const d = parsed.data;
  const expiryDate =
    d.expiryDate ||
    (d.startDate && d.durationMonths ? addMonthsIso(d.startDate, d.durationMonths) : '');
  if (!expiryDate) {
    return jsonError(c, 'Provide either expiryDate or startDate + durationMonths', 'VALIDATION_ERROR', 400);
  }

  const id = crypto.randomUUID();
  const now = new Date().toISOString();
  const created = await tenantDb.insertOne(warrantiesTable, {
    id,
    inventoryId: d.inventoryId || null,
    providerName: d.providerName,
    warrantyType: d.warrantyType,
    startDate: d.startDate || null,
    durationMonths: d.durationMonths ?? null,
    expiryDate,
    policyNumber: d.policyNumber ?? null,
    coverageNotes: d.coverageNotes ?? null,
    claimUrl: d.claimUrl ?? null,
    claimPhone: d.claimPhone ?? null,
    claimEmail: d.claimEmail ?? null,
    documentUrl: d.documentUrl ?? null,
    status: d.status || 'active',
    createdAt: now,
    updatedAt: now
  });

  // Sync latest expiry onto linked inventory item
  if (d.inventoryId) {
    await tenantDb.updateById(inventoryTable, d.inventoryId, {
      warrantyExpiry: expiryDate,
      updatedAt: now
    });
  }

  await logAssetAudit(tenantDb, {
    entityType: 'warranty',
    entityId: id,
    action: 'created',
    summary: `Added warranty from ${d.providerName} (expires ${expiryDate})`
  });

  return jsonOk(c, { warranty: { ...created, daysLeft: daysUntil(expiryDate) } }, 201);
});

warrantiesVaultRoute.patch('/warranties/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const parsed = warrantySchema.partial().safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return jsonError(c, 'Invalid warranty update', 'VALIDATION_ERROR', 400);

  const updated = await tenantDb.updateById(warrantiesTable, id, {
    ...parsed.data,
    updatedAt: new Date().toISOString()
  });
  if (!updated) return jsonError(c, 'Warranty not found', 'NOT_FOUND', 404);
  return jsonOk(c, { warranty: { ...updated, daysLeft: daysUntil(updated.expiryDate) } });
});

warrantiesVaultRoute.delete('/warranties/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const deleted = await tenantDb.deleteById(warrantiesTable, c.req.param('id'));
  if (!deleted) return jsonError(c, 'Warranty not found', 'NOT_FOUND', 404);
  return jsonOk(c, { deleted: true });
});

// ══════════════════════════════════════════════════════
// ── ENCRYPTED DOCUMENT VAULT (R2) ──────────────────────
// ══════════════════════════════════════════════════════
warrantiesVaultRoute.get('/vault', async (c) => {
  const tenantDb = getTenantDb(c);
  const rows = await tenantDb.raw
    .select()
    .from(vaultDocumentsTable)
    .where(eq(vaultDocumentsTable.userId, tenantDb.userId))
    .orderBy(desc(vaultDocumentsTable.createdAt))
    .all();

  const today = todayIsoDate();
  return jsonOk(c, {
    documents: rows.map((doc) => ({
      ...doc,
      isEncrypted: Boolean(doc.isEncrypted),
      tags: safeParseJson<string[]>(doc.tagsJson, []),
      expiryDaysLeft: daysUntil(doc.expiryDate, today),
      cancelByDaysLeft: daysUntil(doc.cancelByDate, today)
    }))
  });
});

warrantiesVaultRoute.post('/vault/upload', async (c) => {
  const tenantDb = getTenantDb(c);
  if (!c.env.R2_BUCKET) {
    return jsonError(c, 'Object storage (R2) is not configured', 'STORAGE_UNAVAILABLE', 503);
  }

  const form = await c.req.formData().catch(() => null);
  if (!form) return jsonError(c, 'Multipart form data required', 'VALIDATION_ERROR', 400);

  const file = form.get('file');
  if (!(file instanceof File)) {
    return jsonError(c, 'Missing file field', 'VALIDATION_ERROR', 400);
  }
  if (file.size > MAX_UPLOAD_BYTES) {
    return jsonError(c, 'File exceeds 15 MB limit', 'VALIDATION_ERROR', 400);
  }

  const title = String(form.get('title') || file.name || 'Untitled Document').trim().slice(0, 160);
  const category = String(form.get('category') || 'Asset').trim().slice(0, 48);
  const docType = String(form.get('docType') || 'receipt').trim().slice(0, 48);
  const inventoryId = String(form.get('inventoryId') || '').trim() || null;
  const ivHex = String(form.get('ivHex') || 'plain').trim().slice(0, 128);
  const isEncrypted = form.get('isEncrypted') === 'true' || form.get('isEncrypted') === '1' ? 1 : 0;
  const checksumSha256 = String(form.get('checksumSha256') || '').trim() || null;
  const originalMime = String(form.get('originalMime') || file.type || 'application/octet-stream').trim().slice(0, 120);
  const expiryDate = String(form.get('expiryDate') || '').trim() || null;
  const cancelByDate = String(form.get('cancelByDate') || '').trim() || null;
  const notes = String(form.get('notes') || '').trim().slice(0, 1500) || null;
  const tagsRaw = String(form.get('tags') || '').trim();
  const tags = tagsRaw ? tagsRaw.split(',').map((t) => t.trim()).filter(Boolean).slice(0, 12) : [];

  const docId = crypto.randomUUID();
  const safeName = sanitizeFileName(file.name || 'document');
  const r2Key = `assets/${tenantDb.userId}/${docId}/${safeName}`;

  const buffer = await file.arrayBuffer();
  await c.env.R2_BUCKET.put(r2Key, buffer, {
    httpMetadata: { contentType: isEncrypted ? 'application/octet-stream' : originalMime }
  });

  const now = new Date().toISOString();
  const created = await tenantDb.insertOne(vaultDocumentsTable, {
    id: docId,
    inventoryId,
    title,
    category,
    docType,
    r2Key,
    ivHex,
    isEncrypted,
    checksumSha256,
    fileName: file.name || safeName,
    fileSize: file.size,
    mimeType: originalMime,
    expiryDate,
    cancelByDate,
    tagsJson: JSON.stringify(tags),
    notes,
    createdAt: now,
    updatedAt: now
  });

  // Optionally attach shortcut key to inventory item
  if (inventoryId) {
    const patch: Record<string, string> = { updatedAt: now };
    if (docType === 'receipt') patch.receiptR2Key = r2Key;
    else if (docType === 'manual') patch.manualR2Key = r2Key;
    await tenantDb.updateById(inventoryTable, inventoryId, patch);
  }

  await logAssetAudit(tenantDb, {
    entityType: 'vault',
    entityId: docId,
    action: 'uploaded',
    summary: `Uploaded ${isEncrypted ? 'encrypted ' : ''}${docType} "${title}"`
  });

  // Automatically sync uploaded invoice/receipt/warranty/contract into Second Mind -> "Assets" folder
  let mindNoteId: string | null = null;
  try {
    const linkedItem = inventoryId ? await tenantDb.findById(inventoryTable, inventoryId) : null;
    const synced = await syncAssetDocToSecondMind(tenantDb, {
      docId,
      title,
      docType,
      category,
      fileName: file.name || safeName,
      isEncrypted: Boolean(isEncrypted),
      expiryDate,
      cancelByDate,
      notes,
      item: linkedItem
    });
    mindNoteId = synced.noteId;
  } catch (err) {
    console.warn('Auto-sync vault doc to Second Mind skipped:', err);
  }

  return jsonOk(c, { document: { ...created, isEncrypted: Boolean(created.isEncrypted), tags }, mindNoteId }, 201);
});

warrantiesVaultRoute.post('/vault/:id/sync-mind', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const doc = await tenantDb.findById(vaultDocumentsTable, id);
  if (!doc) return jsonError(c, 'Document not found', 'NOT_FOUND', 404);
  const linkedItem = doc.inventoryId ? await tenantDb.findById(inventoryTable, doc.inventoryId) : null;
  const synced = await syncAssetDocToSecondMind(tenantDb, {
    docId: doc.id,
    title: doc.title,
    docType: doc.docType || 'receipt',
    category: doc.category || 'Asset',
    fileName: doc.fileName || doc.title,
    isEncrypted: Boolean(doc.isEncrypted),
    expiryDate: doc.expiryDate,
    cancelByDate: doc.cancelByDate,
    notes: doc.notes,
    item: linkedItem
  });
  return jsonOk(c, synced, 201);
});

warrantiesVaultRoute.get('/vault/:id/download', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const doc = await tenantDb.findById(vaultDocumentsTable, id);
  if (!doc) return jsonError(c, 'Document not found', 'NOT_FOUND', 404);
  if (!c.env.R2_BUCKET) return jsonError(c, 'Object storage unavailable', 'STORAGE_UNAVAILABLE', 503);

  const obj = await c.env.R2_BUCKET.get(doc.r2Key);
  if (!obj) return jsonError(c, 'Stored file not found', 'NOT_FOUND', 404);

  const headers = new Headers();
  headers.set('Content-Type', doc.isEncrypted ? 'application/octet-stream' : doc.mimeType || 'application/octet-stream');
  headers.set('Content-Disposition', `attachment; filename="${sanitizeFileName(doc.fileName || doc.title)}"`);
  headers.set('X-Content-Type-Options', 'nosniff');
  headers.set('Cache-Control', 'private, no-store');
  headers.set('X-Vault-Encrypted', doc.isEncrypted ? '1' : '0');
  headers.set('X-Vault-IV', doc.ivHex || '');
  headers.set('X-Vault-Mime', doc.mimeType || 'application/octet-stream');
  return new Response(obj.body, { headers });
});

warrantiesVaultRoute.delete('/vault/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const doc = await tenantDb.findById(vaultDocumentsTable, id);
  if (!doc) return jsonError(c, 'Document not found', 'NOT_FOUND', 404);

  if (c.env.R2_BUCKET) {
    try {
      await c.env.R2_BUCKET.delete(doc.r2Key);
    } catch {
      // continue deleting DB record
    }
  }
  await tenantDb.deleteById(vaultDocumentsTable, id);
  await logAssetAudit(tenantDb, {
    entityType: 'vault',
    entityId: id,
    action: 'deleted',
    summary: `Deleted vault document "${doc.title}"`
  });
  return jsonOk(c, { deleted: true });
});

// ══════════════════════════════════════════════════════
// ── MAINTENANCE & REPAIRS ──────────────────────────────
// ══════════════════════════════════════════════════════
const maintSchema = z.object({
  inventoryId: z.string().nullable().optional(),
  locationId: z.string().nullable().optional(),
  title: z.string().trim().min(1).max(160),
  logType: z.enum(['routine', 'repair', 'calibration', 'inspection', 'renovation', 'upgrade']).default('routine'),
  status: z.enum(['scheduled', 'completed', 'overdue', 'skipped']).default('scheduled'),
  dueDate: z.string().nullable().optional(),
  completedDate: z.string().nullable().optional(),
  recurrenceDays: z.number().int().min(1).max(3650).nullable().optional(),
  cost: z.number().min(0).default(0),
  provider: z.string().max(140).nullable().optional(),
  partsUsed: z.string().max(500).nullable().optional(),
  notes: z.string().max(2000).nullable().optional(),
  warrantyPreserved: z.boolean().default(true)
});

warrantiesVaultRoute.get('/maintenance', async (c) => {
  const tenantDb = getTenantDb(c);
  const rows = await tenantDb.raw
    .select()
    .from(assetMaintenanceLogsTable)
    .where(eq(assetMaintenanceLogsTable.userId, tenantDb.userId))
    .orderBy(desc(assetMaintenanceLogsTable.createdAt))
    .all();

  const today = todayIsoDate();
  return jsonOk(c, {
    logs: rows.map((m) => ({
      ...m,
      warrantyPreserved: Boolean(m.warrantyPreserved),
      daysUntilDue: m.status === 'completed' ? null : daysUntil(m.dueDate, today)
    }))
  });
});

warrantiesVaultRoute.post('/maintenance', async (c) => {
  const tenantDb = getTenantDb(c);
  const parsed = maintSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return jsonError(c, parsed.error.issues[0]?.message || 'Invalid maintenance log', 'VALIDATION_ERROR', 400);

  const d = parsed.data;
  const id = crypto.randomUUID();
  const now = new Date().toISOString();
  const created = await tenantDb.insertOne(assetMaintenanceLogsTable, {
    id,
    inventoryId: d.inventoryId || null,
    locationId: d.locationId || null,
    title: d.title,
    logType: d.logType,
    status: d.status,
    dueDate: d.dueDate || null,
    completedDate: d.completedDate || (d.status === 'completed' ? todayIsoDate() : null),
    recurrenceDays: d.recurrenceDays ?? null,
    cost: d.cost,
    provider: d.provider ?? null,
    partsUsed: d.partsUsed ?? null,
    notes: d.notes ?? null,
    warrantyPreserved: d.warrantyPreserved ? 1 : 0,
    createdAt: now,
    updatedAt: now
  });

  await logAssetAudit(tenantDb, {
    entityType: 'maintenance',
    entityId: id,
    action: 'created',
    summary: `Scheduled ${d.logType}: ${d.title}`
  });

  return jsonOk(c, { log: { ...created, warrantyPreserved: Boolean(created.warrantyPreserved) } }, 201);
});

warrantiesVaultRoute.post('/maintenance/:id/complete', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const existing = await tenantDb.findById(assetMaintenanceLogsTable, id);
  if (!existing) return jsonError(c, 'Maintenance record not found', 'NOT_FOUND', 404);

  const today = todayIsoDate();
  const now = new Date().toISOString();
  const updated = await tenantDb.updateById(assetMaintenanceLogsTable, id, {
    status: 'completed',
    completedDate: today,
    updatedAt: now
  });

  let nextScheduled = null;
  if (existing.recurrenceDays && existing.recurrenceDays > 0) {
    const nextDue = addDaysIso(today, existing.recurrenceDays);
    nextScheduled = await tenantDb.insertOne(assetMaintenanceLogsTable, {
      id: crypto.randomUUID(),
      inventoryId: existing.inventoryId,
      locationId: existing.locationId,
      title: existing.title,
      logType: existing.logType,
      status: 'scheduled',
      dueDate: nextDue,
      completedDate: null,
      recurrenceDays: existing.recurrenceDays,
      cost: 0,
      provider: existing.provider,
      partsUsed: null,
      notes: existing.notes,
      warrantyPreserved: existing.warrantyPreserved,
      createdAt: now,
      updatedAt: now
    });
  }

  await logAssetAudit(tenantDb, {
    entityType: 'maintenance',
    entityId: id,
    action: 'completed',
    summary: `Completed maintenance: ${existing.title}${nextScheduled ? ` (next due ${nextScheduled.dueDate})` : ''}`
  });

  return jsonOk(c, { log: updated, nextScheduled });
});

warrantiesVaultRoute.patch('/maintenance/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const parsed = maintSchema.partial().safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return jsonError(c, 'Invalid maintenance update', 'VALIDATION_ERROR', 400);

  const { warrantyPreserved, ...rest } = parsed.data;
  const updated = await tenantDb.updateById(assetMaintenanceLogsTable, id, {
    ...rest,
    ...(warrantyPreserved !== undefined ? { warrantyPreserved: warrantyPreserved ? 1 : 0 } : {}),
    updatedAt: new Date().toISOString()
  });
  if (!updated) return jsonError(c, 'Maintenance record not found', 'NOT_FOUND', 404);
  return jsonOk(c, { log: updated });
});

warrantiesVaultRoute.delete('/maintenance/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const deleted = await tenantDb.deleteById(assetMaintenanceLogsTable, c.req.param('id'));
  if (!deleted) return jsonError(c, 'Maintenance record not found', 'NOT_FOUND', 404);
  return jsonOk(c, { deleted: true });
});

// ══════════════════════════════════════════════════════
// ── INSURANCE POLICIES ─────────────────────────────────
// ══════════════════════════════════════════════════════
const policySchema = z.object({
  providerName: z.string().trim().min(1).max(140),
  policyNumber: z.string().max(100).nullable().optional(),
  policyType: z.enum(['homeowners', 'renters', 'auto', 'valuables', 'business', 'health', 'other']).default('homeowners'),
  coverageLimit: z.number().min(0).default(0),
  deductible: z.number().min(0).default(0),
  singleItemCap: z.number().min(0).nullable().optional(),
  premiumAmount: z.number().min(0).default(0),
  billingCycle: z.enum(['monthly', 'quarterly', 'annual']).default('annual'),
  renewalDate: z.string().nullable().optional(),
  agentName: z.string().max(120).nullable().optional(),
  agentContact: z.string().max(140).nullable().optional(),
  notes: z.string().max(1500).nullable().optional(),
  status: z.enum(['active', 'expired', 'cancelled']).default('active')
});

warrantiesVaultRoute.get('/insurance', async (c) => {
  const tenantDb = getTenantDb(c);
  const policies = await tenantDb.findMany(assetInsurancePoliciesTable);
  return jsonOk(c, { policies });
});

warrantiesVaultRoute.post('/insurance', async (c) => {
  const tenantDb = getTenantDb(c);
  const parsed = policySchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return jsonError(c, 'Invalid policy payload', 'VALIDATION_ERROR', 400);

  const now = new Date().toISOString();
  const created = await tenantDb.insertOne(assetInsurancePoliciesTable, {
    id: crypto.randomUUID(),
    ...parsed.data,
    createdAt: now,
    updatedAt: now
  });
  return jsonOk(c, { policy: created }, 201);
});

warrantiesVaultRoute.patch('/insurance/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const parsed = policySchema.partial().safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return jsonError(c, 'Invalid policy update', 'VALIDATION_ERROR', 400);

  const updated = await tenantDb.updateById(assetInsurancePoliciesTable, c.req.param('id'), {
    ...parsed.data,
    updatedAt: new Date().toISOString()
  });
  if (!updated) return jsonError(c, 'Policy not found', 'NOT_FOUND', 404);
  return jsonOk(c, { policy: updated });
});

warrantiesVaultRoute.delete('/insurance/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const deleted = await tenantDb.deleteById(assetInsurancePoliciesTable, c.req.param('id'));
  if (!deleted) return jsonError(c, 'Policy not found', 'NOT_FOUND', 404);
  return jsonOk(c, { deleted: true });
});

// ══════════════════════════════════════════════════════
// ── CLAIMS LEDGER ──────────────────────────────────────
// ══════════════════════════════════════════════════════
const claimSchema = z.object({
  inventoryId: z.string().nullable().optional(),
  warrantyId: z.string().nullable().optional(),
  policyId: z.string().nullable().optional(),
  claimType: z.enum(['warranty', 'insurance', 'return', 'recall']).default('warranty'),
  claimNumber: z.string().max(100).nullable().optional(),
  status: z.enum(['draft', 'submitted', 'under_review', 'approved', 'denied', 'paid', 'closed']).default('draft'),
  incidentDate: z.string().nullable().optional(),
  claimedAmount: z.number().min(0).default(0),
  payoutAmount: z.number().min(0).default(0),
  outOfPocket: z.number().min(0).default(0),
  description: z.string().max(2000).nullable().optional(),
  correspondenceNotes: z.string().max(3000).nullable().optional()
});

warrantiesVaultRoute.get('/claims', async (c) => {
  const tenantDb = getTenantDb(c);
  const claims = await tenantDb.raw
    .select()
    .from(assetClaimsTable)
    .where(eq(assetClaimsTable.userId, tenantDb.userId))
    .orderBy(desc(assetClaimsTable.createdAt))
    .all();
  return jsonOk(c, { claims });
});

warrantiesVaultRoute.post('/claims', async (c) => {
  const tenantDb = getTenantDb(c);
  const parsed = claimSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return jsonError(c, 'Invalid claim payload', 'VALIDATION_ERROR', 400);

  const now = new Date().toISOString();
  const id = crypto.randomUUID();
  const created = await tenantDb.insertOne(assetClaimsTable, {
    id,
    ...parsed.data,
    inventoryId: parsed.data.inventoryId || null,
    warrantyId: parsed.data.warrantyId || null,
    policyId: parsed.data.policyId || null,
    createdAt: now,
    updatedAt: now
  });

  await logAssetAudit(tenantDb, {
    entityType: 'claim',
    entityId: id,
    action: 'created',
    summary: `Opened ${parsed.data.claimType} claim (${parsed.data.status})`
  });

  return jsonOk(c, { claim: created }, 201);
});

warrantiesVaultRoute.patch('/claims/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const parsed = claimSchema.partial().safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return jsonError(c, 'Invalid claim update', 'VALIDATION_ERROR', 400);

  const updated = await tenantDb.updateById(assetClaimsTable, c.req.param('id'), {
    ...parsed.data,
    updatedAt: new Date().toISOString()
  });
  if (!updated) return jsonError(c, 'Claim not found', 'NOT_FOUND', 404);
  return jsonOk(c, { claim: updated });
});

warrantiesVaultRoute.delete('/claims/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const deleted = await tenantDb.deleteById(assetClaimsTable, c.req.param('id'));
  if (!deleted) return jsonError(c, 'Claim not found', 'NOT_FOUND', 404);
  return jsonOk(c, { deleted: true });
});
