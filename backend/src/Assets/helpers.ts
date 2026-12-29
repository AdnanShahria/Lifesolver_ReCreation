import { and, eq } from 'drizzle-orm';
import { assetAuditLogsTable, inventoryTable, noteFoldersTable, notesTable } from '@lifesolver/database';
import type { TenantDb } from '../_core/tenantDb';

export function safeParseJson<T>(raw: string | null | undefined, fallback: T): T {
  if (!raw) return fallback;
  try {
    return JSON.parse(raw) as T;
  } catch {
    return fallback;
  }
}

export function todayIsoDate(): string {
  return new Date().toISOString().slice(0, 10);
}

export function addDaysIso(dateStr: string, days: number): string {
  const base = Date.parse(`${dateStr.slice(0, 10)}T00:00:00Z`);
  if (!Number.isFinite(base)) return dateStr;
  return new Date(base + days * 86_400_000).toISOString().slice(0, 10);
}

export function addMonthsIso(dateStr: string, months: number): string {
  const d = new Date(`${dateStr.slice(0, 10)}T00:00:00Z`);
  if (!Number.isFinite(d.getTime())) return dateStr;
  d.setUTCMonth(d.getUTCMonth() + months);
  return d.toISOString().slice(0, 10);
}

export function daysUntil(dateStr: string | null | undefined, fromDate = todayIsoDate()): number | null {
  if (!dateStr) return null;
  const target = Date.parse(`${dateStr.slice(0, 10)}T00:00:00Z`);
  const start = Date.parse(`${fromDate.slice(0, 10)}T00:00:00Z`);
  if (!Number.isFinite(target) || !Number.isFinite(start)) return null;
  return Math.round((target - start) / 86_400_000);
}

export function computeDepreciatedValue(item: {
  cost?: number | null;
  currentValue?: number | null;
  purchaseDate?: string | null;
  depreciationMethod?: string | null;
  usefulLifeYears?: number | null;
  salvageValue?: number | null;
}): number {
  const cost = Number(item.cost ?? 0);
  if (item.currentValue !== null && item.currentValue !== undefined && Number.isFinite(item.currentValue)) {
    return Math.max(0, Math.round(item.currentValue * 100) / 100);
  }
  const method = item.depreciationMethod || 'none';
  if (method === 'none' || cost <= 0 || !item.purchaseDate || !item.usefulLifeYears || item.usefulLifeYears <= 0) {
    return Math.max(0, Math.round(cost * 100) / 100);
  }

  const purchaseMs = Date.parse(`${item.purchaseDate.slice(0, 10)}T00:00:00Z`);
  if (!Number.isFinite(purchaseMs)) return Math.round(cost * 100) / 100;
  const ageYears = Math.max(0, (Date.now() - purchaseMs) / (365.25 * 86_400_000));
  const salvage = Math.max(0, Math.min(cost, Number(item.salvageValue ?? 0)));
  const life = Number(item.usefulLifeYears);

  if (method === 'straight_line') {
    const annual = (cost - salvage) / life;
    const value = Math.max(salvage, cost - annual * ageYears);
    return Math.round(value * 100) / 100;
  }

  if (method === 'declining_balance') {
    const rate = Math.min(0.95, 2 / life);
    const value = Math.max(salvage, cost * Math.pow(1 - rate, ageYears));
    return Math.round(value * 100) / 100;
  }

  return Math.round(cost * 100) / 100;
}

export async function generateNextAssetTag(tenantDb: TenantDb): Promise<string> {
  const rows = await tenantDb.raw
    .select({ assetTag: inventoryTable.assetTag })
    .from(inventoryTable)
    .where(eq(inventoryTable.userId, tenantDb.userId))
    .all();

  let maxNum = 0;
  for (const r of rows) {
    if (!r.assetTag) continue;
    const m = r.assetTag.match(/(\d+)$/);
    if (m) {
      const n = parseInt(m[1], 10);
      if (Number.isFinite(n) && n > maxNum) maxNum = n;
    }
  }
  return `AST-${String(maxNum + 1).padStart(4, '0')}`;
}

export async function logAssetAudit(
  tenantDb: TenantDb,
  params: {
    entityType: string;
    entityId: string;
    action: string;
    summary: string;
    metadata?: Record<string, unknown>;
  }
): Promise<void> {
  try {
    await tenantDb.insertOne(assetAuditLogsTable, {
      id: crypto.randomUUID(),
      entityType: params.entityType,
      entityId: params.entityId,
      action: params.action,
      summary: params.summary.slice(0, 300),
      metadataJson: params.metadata ? JSON.stringify(params.metadata).slice(0, 2000) : null,
      createdAt: new Date().toISOString()
    });
  } catch (err) {
    console.warn('asset audit log skipped:', err);
  }
}

export function sanitizeFileName(name: string): string {
  return name.replace(/[^a-zA-Z0-9._-]/g, '_').slice(0, 120) || 'document';
}

export function escapeCsvCell(val: unknown): string {
  const str = val === null || val === undefined ? '' : String(val);
  if (str.includes('"') || str.includes(',') || str.includes('\n') || str.includes('\r')) {
    return `"${str.replace(/"/g, '""')}"`;
  }
  return str;
}

export function parseCsvLine(line: string): string[] {
  const result: string[] = [];
  let cur = '';
  let inQuotes = false;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (inQuotes) {
      if (ch === '"' && line[i + 1] === '"') {
        cur += '"';
        i++;
      } else if (ch === '"') {
        inQuotes = false;
      } else {
        cur += ch;
      }
    } else if (ch === '"') {
      inQuotes = true;
    } else if (ch === ',') {
      result.push(cur.trim());
      cur = '';
    } else {
      cur += ch;
    }
  }
  result.push(cur.trim());
  return result;
}

/**
 * Automatically ensures a folder named "Assets" exists in Second Mind (`note_folders`)
 * and saves a structured receipt/invoice note inside it so Assets Vault documents
 * are immediately searchable & connected inside Second Mind.
 */
export async function syncAssetDocToSecondMind(
  tenantDb: TenantDb,
  params: {
    docId: string;
    title: string;
    docType: string;
    category: string;
    fileName: string;
    isEncrypted: boolean;
    expiryDate?: string | null;
    cancelByDate?: string | null;
    notes?: string | null;
    item?: typeof inventoryTable.$inferSelect | null;
  }
): Promise<{ folderId: string; noteId: string }> {
  const existingFolder = await tenantDb.raw
    .select()
    .from(noteFoldersTable)
    .where(and(eq(noteFoldersTable.userId, tenantDb.userId), eq(noteFoldersTable.name, 'Assets')))
    .get();

  let folderId = existingFolder?.id;
  if (!folderId) {
    folderId = crypto.randomUUID();
    await tenantDb.insertOne(noteFoldersTable, {
      id: folderId,
      name: 'Assets',
      parentFolderId: null,
      color: '#f59e0b',
      icon: 'package',
      orderIndex: 99,
      isCollapsed: 0,
      createdAt: new Date().toISOString()
    });
  }

  const lines = [
    `Document Type: ${params.docType.toUpperCase()}`,
    `Category: ${params.category}`,
    `File: ${params.fileName}${params.isEncrypted ? ' (AES-256-GCM Encrypted in Vault)' : ''}`,
    `Vault Doc ID: ${params.docId}`
  ];
  if (params.item) {
    lines.push('');
    lines.push(`Linked Asset: ${params.item.itemName} (${params.item.assetTag || 'UNTAGGED'})`);
    if (params.item.brand || params.item.modelNumber) {
      lines.push(`Brand / Model: ${[params.item.brand, params.item.modelNumber].filter(Boolean).join(' ')}`);
    }
    if (params.item.serialNumber) lines.push(`Serial #: ${params.item.serialNumber}`);
    if (params.item.cost != null) lines.push(`Cost: ${params.item.currency || 'BDT'} ${params.item.cost}`);
    if (params.item.store) lines.push(`Store: ${params.item.store}`);
    if (params.item.purchaseDate) lines.push(`Purchase Date: ${params.item.purchaseDate}`);
    if (params.item.warrantyExpiry) lines.push(`Warranty Expiry: ${params.item.warrantyExpiry}`);
  }
  if (params.expiryDate) lines.push(`Document Expiry: ${params.expiryDate}`);
  if (params.cancelByDate) lines.push(`Cancel-By Deadline: ${params.cancelByDate}`);
  if (params.notes) {
    lines.push('');
    lines.push(`Notes: ${params.notes}`);
  }
  lines.push('');
  lines.push('Auto-synced from LifeSolver Assets Vault.');

  const noteId = crypto.randomUUID();
  const now = new Date().toISOString();
  await tenantDb.insertOne(notesTable, {
    id: noteId,
    folderId,
    title: `[Asset ${params.docType.toUpperCase()}] ${params.title}`.slice(0, 180),
    content: lines.join('\n'),
    noteType: 'note',
    tags: JSON.stringify(['assets', params.docType, 'invoice']),
    isPinned: 0,
    isFavorite: 0,
    isImportant: params.docType === 'receipt' || params.docType === 'warranty' ? 1 : 0,
    color: 'default',
    isArchived: 0,
    isTrashed: 0,
    createdAt: now,
    updatedAt: now
  });

  return { folderId, noteId };
}
