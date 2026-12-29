import { Hono } from 'hono';
import { z } from 'zod';
import { and, desc, eq } from 'drizzle-orm';
import {
  assetMaintenanceLogsTable,
  assetNotificationPrefsTable,
  assetNotificationsTable,
  inventoryTable,
  vaultDocumentsTable,
  warrantiesTable
} from '@lifesolver/database';
import { getDb } from '../_core/db';
import { createTenantDb, getTenantDb } from '../_core/tenantDb';
import { jsonError, jsonOk } from '../_core/response';
import type { AppVariables, Env } from '../types';
import { daysUntil, safeParseJson, todayIsoDate } from './helpers';

export interface AssetPrefsPayload {
  warrantyDays: number[];
  returnDays: number[];
  maintenanceDaysBefore: number;
  vaultExpiryDaysBefore: number;
  emailEnabled: boolean;
  pushEnabled: boolean;
  inAppEnabled: boolean;
  recallAlertsEnabled: boolean;
}

function serializePrefs(row?: typeof assetNotificationPrefsTable.$inferSelect | null): AssetPrefsPayload {
  return {
    warrantyDays: safeParseJson<number[]>(row?.warrantyDaysJson, [90, 60, 30, 7, 0]),
    returnDays: safeParseJson<number[]>(row?.returnDaysJson, [7, 3, 1, 0]),
    maintenanceDaysBefore: row?.maintenanceDaysBefore ?? 7,
    vaultExpiryDaysBefore: row?.vaultExpiryDaysBefore ?? 30,
    emailEnabled: Boolean(row?.emailEnabled ?? 1),
    pushEnabled: Boolean(row?.pushEnabled ?? 1),
    inAppEnabled: Boolean(row?.inAppEnabled ?? 1),
    recallAlertsEnabled: Boolean(row?.recallAlertsEnabled ?? 1)
  };
}

/**
 * Evaluates all asset lifecycle alerts for a single tenant user and writes
 * deduplicated notifications into `asset_notifications`.
 */
export async function evaluateAssetsNotificationsForUser(
  env: Env,
  userId: string
): Promise<{ created: number; totalChecked: number }> {
  const db = getDb(env);
  const tenantDb = createTenantDb(db, userId);
  const today = todayIsoDate();

  const prefsRow = await db
    .select()
    .from(assetNotificationPrefsTable)
    .where(eq(assetNotificationPrefsTable.userId, userId))
    .get();
  const prefs = serializePrefs(prefsRow);

  const [items, warranties, maintenanceLogs, vaultDocs, existingNotifs] = await Promise.all([
    tenantDb.findMany(inventoryTable),
    tenantDb.findMany(warrantiesTable),
    tenantDb.findMany(assetMaintenanceLogsTable),
    tenantDb.findMany(vaultDocumentsTable),
    tenantDb.findMany(assetNotificationsTable)
  ]);

  const itemNameMap = new Map(items.map((i) => [i.id, i.itemName]));
  const existingKeys = new Set(
    existingNotifs.map((n) => `${n.entityType}:${n.entityId}:${n.alertKind}:${n.dueDate || ''}`)
  );

  let created = 0;
  const enqueueAlert = async (alert: {
    entityType: string;
    entityId: string;
    alertKind: string;
    severity: 'info' | 'warning' | 'critical';
    title: string;
    message: string;
    dueDate: string | null;
  }) => {
    const key = `${alert.entityType}:${alert.entityId}:${alert.alertKind}:${alert.dueDate || ''}`;
    if (existingKeys.has(key)) return;
    existingKeys.add(key);

    await tenantDb.insertOne(assetNotificationsTable, {
      id: crypto.randomUUID(),
      entityType: alert.entityType,
      entityId: alert.entityId,
      alertKind: alert.alertKind,
      severity: alert.severity,
      title: alert.title,
      message: alert.message,
      dueDate: alert.dueDate,
      isRead: 0,
      isDismissed: 0,
      createdAt: new Date().toISOString()
    });
    created++;

    // Optionally publish critical/warning jobs to existing Cloudflare Queue
    if (env.NOTIFICATION_QUEUE && (prefs.emailEnabled || prefs.pushEnabled) && alert.severity !== 'info') {
      try {
        await env.NOTIFICATION_QUEUE.send({
          type: 'asset_alert',
          userId,
          alertKind: alert.alertKind,
          severity: alert.severity,
          title: alert.title,
          message: alert.message,
          dueDate: alert.dueDate
        });
      } catch {
        // Non-fatal if queue isn't configured locally
      }
    }
  };

  // 1. Warranties (90 / 60 / 30 / 7 / 0 days)
  const warrantyTiers = [...prefs.warrantyDays].sort((a, b) => a - b);
  for (const w of warranties) {
    if (w.status === 'claimed' || w.status === 'void') continue;
    const days = daysUntil(w.expiryDate, today);
    if (days === null) continue;
    const itemName = w.inventoryId ? itemNameMap.get(w.inventoryId) || w.providerName : w.providerName;

    if (days < 0) {
      await enqueueAlert({
        entityType: 'warranty',
        entityId: w.id,
        alertKind: 'warranty_0',
        severity: 'critical',
        title: `Warranty expired: ${itemName}`,
        message: `${w.providerName} warranty expired on ${w.expiryDate}.`,
        dueDate: w.expiryDate
      });
    } else {
      const matchedTier = warrantyTiers.find((t) => days <= t);
      if (matchedTier !== undefined) {
        const severity = matchedTier <= 7 ? 'critical' : matchedTier <= 30 ? 'warning' : 'info';
        await enqueueAlert({
          entityType: 'warranty',
          entityId: w.id,
          alertKind: `warranty_${matchedTier}`,
          severity,
          title: `Warranty expires in ${days}d: ${itemName}`,
          message: `${w.providerName} coverage ends on ${w.expiryDate}. Review or file claims before it lapses.`,
          dueDate: w.expiryDate
        });
      }
    }
  }

  // 2. Inventory: Return Windows, Low-Stock Consumables, Checkout Overdue, Recalls
  const returnTiers = [...prefs.returnDays].sort((a, b) => a - b);
  for (const item of items) {
    if (item.status === 'sold' || item.status === 'discarded') continue;

    // Return window
    if (item.returnDeadline) {
      const rDays = daysUntil(item.returnDeadline, today);
      if (rDays !== null && rDays >= 0) {
        const tier = returnTiers.find((t) => rDays <= t);
        if (tier !== undefined) {
          await enqueueAlert({
            entityType: 'inventory',
            entityId: item.id,
            alertKind: 'return_deadline',
            severity: rDays <= 3 ? 'critical' : 'warning',
            title: `Return window closing (${rDays}d): ${item.itemName}`,
            message: `Store return/exchange deadline is ${item.returnDeadline}${item.store ? ` at ${item.store}` : ''}.`,
            dueDate: item.returnDeadline
          });
        }
      }
    }

    // Low-stock consumable
    if (item.isConsumable === 1 && (item.minQuantity ?? 0) > 0 && (item.quantity ?? 0) <= (item.minQuantity ?? 0)) {
      await enqueueAlert({
        entityType: 'inventory',
        entityId: item.id,
        alertKind: 'low_stock',
        severity: (item.quantity ?? 0) === 0 ? 'critical' : 'warning',
        title: `Low stock: ${item.itemName}`,
        message: `Quantity is ${item.quantity ?? 0} (minimum threshold: ${item.minQuantity}).`,
        dueDate: today
      });
    }

    // Overdue checkout
    if (item.checkedOutTo && item.dueBackAt) {
      const dBack = daysUntil(item.dueBackAt, today);
      if (dBack !== null && dBack < 0) {
        await enqueueAlert({
          entityType: 'inventory',
          entityId: item.id,
          alertKind: 'checkout_overdue',
          severity: 'warning',
          title: `Overdue return: ${item.itemName}`,
          message: `Checked out to ${item.checkedOutTo}; was due back on ${item.dueBackAt}.`,
          dueDate: item.dueBackAt
        });
      }
    }

    // Safety recall
    if (prefs.recallAlertsEnabled && item.recallStatus === 'recalled') {
      await enqueueAlert({
        entityType: 'inventory',
        entityId: item.id,
        alertKind: 'recall_alert',
        severity: 'critical',
        title: `Safety recall alert: ${item.itemName}`,
        message: item.recallNote || 'This item is flagged as recalled. Verify manufacturer instructions.',
        dueDate: today
      });
    }
  }

  // 3. Maintenance due / overdue
  for (const m of maintenanceLogs) {
    if (m.status === 'completed' || m.status === 'skipped' || !m.dueDate) continue;
    const mDays = daysUntil(m.dueDate, today);
    if (mDays !== null && mDays <= prefs.maintenanceDaysBefore) {
      const targetName = m.inventoryId ? itemNameMap.get(m.inventoryId) || '' : '';
      await enqueueAlert({
        entityType: 'maintenance',
        entityId: m.id,
        alertKind: 'maintenance_due',
        severity: mDays < 0 ? 'critical' : 'warning',
        title: mDays < 0 ? `Overdue maintenance: ${m.title}` : `Maintenance due in ${mDays}d: ${m.title}`,
        message: `${targetName ? `${targetName} — ` : ''}Scheduled for ${m.dueDate}.`,
        dueDate: m.dueDate
      });
    }
  }

  // 4. Vault document expiry & contract cancel-by deadlines
  for (const doc of vaultDocs) {
    if (doc.expiryDate) {
      const vDays = daysUntil(doc.expiryDate, today);
      if (vDays !== null && vDays <= prefs.vaultExpiryDaysBefore) {
        await enqueueAlert({
          entityType: 'vault',
          entityId: doc.id,
          alertKind: 'vault_expiry',
          severity: vDays <= 7 ? 'critical' : 'warning',
          title: vDays < 0 ? `Document expired: ${doc.title}` : `Document expiring in ${vDays}d: ${doc.title}`,
          message: `Renewal/expiry date is ${doc.expiryDate}.`,
          dueDate: doc.expiryDate
        });
      }
    }
    if (doc.cancelByDate) {
      const cDays = daysUntil(doc.cancelByDate, today);
      if (cDays !== null && cDays >= 0 && cDays <= prefs.vaultExpiryDaysBefore) {
        await enqueueAlert({
          entityType: 'vault',
          entityId: doc.id,
          alertKind: 'contract_cancel',
          severity: cDays <= 7 ? 'critical' : 'warning',
          title: `Contract cancel-by in ${cDays}d: ${doc.title}`,
          message: `Last date to cancel before renewal is ${doc.cancelByDate}.`,
          dueDate: doc.cancelByDate
        });
      }
    }
  }

  return {
    created,
    totalChecked: items.length + warranties.length + maintenanceLogs.length + vaultDocs.length
  };
}

/**
 * Cron entrypoint across all users who have any asset/warranty/maintenance/vault records.
 */
export async function evaluateAllAssetsNotifications(env: Env): Promise<{ usersProcessed: number; alertsCreated: number }> {
  if (!env.DB) return { usersProcessed: 0, alertsCreated: 0 };
  const db = getDb(env);

  const [invUsers, warUsers, maintUsers, vaultUsers] = await Promise.all([
    db.selectDistinct({ userId: inventoryTable.userId }).from(inventoryTable).all(),
    db.selectDistinct({ userId: warrantiesTable.userId }).from(warrantiesTable).all(),
    db.selectDistinct({ userId: assetMaintenanceLogsTable.userId }).from(assetMaintenanceLogsTable).all(),
    db.selectDistinct({ userId: vaultDocumentsTable.userId }).from(vaultDocumentsTable).all()
  ]);

  const userIds = new Set<string>();
  for (const r of [...invUsers, ...warUsers, ...maintUsers, ...vaultUsers]) {
    if (r.userId) userIds.add(r.userId);
  }

  let alertsCreated = 0;
  for (const uid of userIds) {
    try {
      const res = await evaluateAssetsNotificationsForUser(env, uid);
      alertsCreated += res.created;
    } catch (err) {
      console.warn(`Asset cron eval skipped for ${uid}:`, err);
    }
  }

  return { usersProcessed: userIds.size, alertsCreated };
}

export const notificationsRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

notificationsRoute.get('/', async (c) => {
  const tenantDb = getTenantDb(c);
  const rows = await tenantDb.raw
    .select()
    .from(assetNotificationsTable)
    .where(and(eq(assetNotificationsTable.userId, tenantDb.userId), eq(assetNotificationsTable.isDismissed, 0)))
    .orderBy(desc(assetNotificationsTable.createdAt))
    .limit(100)
    .all();

  const unreadCount = rows.filter((r) => r.isRead === 0).length;
  return jsonOk(c, { notifications: rows, unreadCount });
});

notificationsRoute.post('/evaluate', async (c) => {
  const tenantDb = getTenantDb(c);
  const result = await evaluateAssetsNotificationsForUser(c.env, tenantDb.userId);
  return jsonOk(c, result);
});

notificationsRoute.patch('/:id/read', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const updated = await tenantDb.updateById(assetNotificationsTable, id, { isRead: 1 });
  if (!updated) return jsonError(c, 'Notification not found', 'NOT_FOUND', 404);
  return jsonOk(c, { notification: updated });
});

notificationsRoute.delete('/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const updated = await tenantDb.updateById(assetNotificationsTable, id, { isDismissed: 1, isRead: 1 });
  if (!updated) return jsonError(c, 'Notification not found', 'NOT_FOUND', 404);
  return jsonOk(c, { dismissed: true });
});

notificationsRoute.post('/read-all', async (c) => {
  const tenantDb = getTenantDb(c);
  await tenantDb.updateWhere(assetNotificationsTable, { isRead: 1 }, eq(assetNotificationsTable.isRead, 0));
  return jsonOk(c, { updated: true });
});

notificationsRoute.get('/prefs', async (c) => {
  const tenantDb = getTenantDb(c);
  const row = await tenantDb.raw
    .select()
    .from(assetNotificationPrefsTable)
    .where(eq(assetNotificationPrefsTable.userId, tenantDb.userId))
    .get();
  return jsonOk(c, { prefs: serializePrefs(row) });
});

const prefsSchema = z.object({
  warrantyDays: z.array(z.number().int().min(0).max(365)).min(1).max(8).optional(),
  returnDays: z.array(z.number().int().min(0).max(90)).min(1).max(6).optional(),
  maintenanceDaysBefore: z.number().int().min(0).max(90).optional(),
  vaultExpiryDaysBefore: z.number().int().min(0).max(180).optional(),
  emailEnabled: z.boolean().optional(),
  pushEnabled: z.boolean().optional(),
  inAppEnabled: z.boolean().optional(),
  recallAlertsEnabled: z.boolean().optional()
});

notificationsRoute.put('/prefs', async (c) => {
  const tenantDb = getTenantDb(c);
  const body = prefsSchema.safeParse(await c.req.json().catch(() => ({})));
  if (!body.success) return jsonError(c, 'Invalid preferences payload', 'VALIDATION_ERROR', 400);

  const existing = await tenantDb.raw
    .select()
    .from(assetNotificationPrefsTable)
    .where(eq(assetNotificationPrefsTable.userId, tenantDb.userId))
    .get();

  const data = body.data;
  const values = {
    warrantyDaysJson: data.warrantyDays
      ? JSON.stringify([...new Set(data.warrantyDays)].sort((a, b) => b - a))
      : existing?.warrantyDaysJson ?? '[90,60,30,7,0]',
    returnDaysJson: data.returnDays
      ? JSON.stringify([...new Set(data.returnDays)].sort((a, b) => b - a))
      : existing?.returnDaysJson ?? '[7,3,1,0]',
    maintenanceDaysBefore: data.maintenanceDaysBefore ?? existing?.maintenanceDaysBefore ?? 7,
    vaultExpiryDaysBefore: data.vaultExpiryDaysBefore ?? existing?.vaultExpiryDaysBefore ?? 30,
    emailEnabled: data.emailEnabled !== undefined ? (data.emailEnabled ? 1 : 0) : existing?.emailEnabled ?? 1,
    pushEnabled: data.pushEnabled !== undefined ? (data.pushEnabled ? 1 : 0) : existing?.pushEnabled ?? 1,
    inAppEnabled: data.inAppEnabled !== undefined ? (data.inAppEnabled ? 1 : 0) : existing?.inAppEnabled ?? 1,
    recallAlertsEnabled:
      data.recallAlertsEnabled !== undefined
        ? (data.recallAlertsEnabled ? 1 : 0)
        : existing?.recallAlertsEnabled ?? 1,
    updatedAt: new Date().toISOString()
  };

  if (existing) {
    await tenantDb.raw
      .update(assetNotificationPrefsTable)
      .set(values)
      .where(eq(assetNotificationPrefsTable.userId, tenantDb.userId));
  } else {
    await tenantDb.raw
      .insert(assetNotificationPrefsTable)
      .values({ userId: tenantDb.userId, ...values });
  }

  return jsonOk(c, {
    prefs: serializePrefs({ userId: tenantDb.userId, ...values })
  });
});
