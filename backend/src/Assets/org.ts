import { Hono } from 'hono';
import { z } from 'zod';
import { desc, eq } from 'drizzle-orm';
import {
  assetAuditLogsTable,
  assetLabelsTable,
  assetLocationsTable,
  assetTemplatesTable
} from '@lifesolver/database';
import { getTenantDb } from '../_core/tenantDb';
import { jsonError, jsonOk } from '../_core/response';
import type { AppVariables, Env } from '../types';
import { logAssetAudit, safeParseJson } from './helpers';

export const orgRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

// ── Locations Hierarchy ────────────────────────────────
const locationSchema = z.object({
  name: z.string().trim().min(1).max(120),
  parentId: z.string().nullable().optional(),
  locationType: z.enum(['property', 'building', 'room', 'shelf', 'box', 'storage', 'vehicle']).default('room'),
  description: z.string().max(600).nullable().optional(),
  color: z.string().max(24).optional(),
  icon: z.string().max(40).optional(),
  movingBoxCode: z.string().max(40).nullable().optional(),
  paintCode: z.string().max(80).nullable().optional(),
  sqFt: z.number().min(0).nullable().optional(),
  sortOrder: z.number().int().optional()
});

orgRoute.get('/locations', async (c) => {
  const tenantDb = getTenantDb(c);
  const locations = await tenantDb.findMany(assetLocationsTable);
  return jsonOk(c, { locations });
});

orgRoute.post('/locations', async (c) => {
  const tenantDb = getTenantDb(c);
  const parsed = locationSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return jsonError(c, parsed.error.issues[0]?.message || 'Invalid location', 'VALIDATION_ERROR', 400);

  const id = crypto.randomUUID();
  const d = parsed.data;
  const now = new Date().toISOString();
  const created = await tenantDb.insertOne(assetLocationsTable, {
    id,
    name: d.name,
    parentId: d.parentId || null,
    locationType: d.locationType,
    description: d.description ?? null,
    color: d.color || '#f59e0b',
    icon: d.icon || 'map-pin',
    movingBoxCode: d.movingBoxCode ?? null,
    paintCode: d.paintCode ?? null,
    sqFt: d.sqFt ?? null,
    sortOrder: d.sortOrder ?? 0,
    createdAt: now,
    updatedAt: now
  });

  await logAssetAudit(tenantDb, {
    entityType: 'location',
    entityId: id,
    action: 'created',
    summary: `Created location "${d.name}" (${d.locationType})`
  });

  return jsonOk(c, { location: created }, 201);
});

orgRoute.patch('/locations/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const parsed = locationSchema.partial().safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return jsonError(c, 'Invalid location update', 'VALIDATION_ERROR', 400);

  const updated = await tenantDb.updateById(assetLocationsTable, id, {
    ...parsed.data,
    parentId: parsed.data.parentId === undefined ? undefined : parsed.data.parentId || null,
    updatedAt: new Date().toISOString()
  });
  if (!updated) return jsonError(c, 'Location not found', 'NOT_FOUND', 404);
  return jsonOk(c, { location: updated });
});

orgRoute.delete('/locations/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const deleted = await tenantDb.deleteById(assetLocationsTable, id);
  if (!deleted) return jsonError(c, 'Location not found', 'NOT_FOUND', 404);
  return jsonOk(c, { deleted: true });
});

// ── Labels / Tags ──────────────────────────────────────
const labelSchema = z.object({
  name: z.string().trim().min(1).max(40),
  color: z.string().max(24).default('#8b5cf6'),
  description: z.string().max(240).nullable().optional()
});

orgRoute.get('/labels', async (c) => {
  const tenantDb = getTenantDb(c);
  const labels = await tenantDb.findMany(assetLabelsTable);
  return jsonOk(c, { labels });
});

orgRoute.post('/labels', async (c) => {
  const tenantDb = getTenantDb(c);
  const parsed = labelSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return jsonError(c, 'Invalid label', 'VALIDATION_ERROR', 400);

  const id = crypto.randomUUID();
  const created = await tenantDb.insertOne(assetLabelsTable, {
    id,
    name: parsed.data.name,
    color: parsed.data.color,
    description: parsed.data.description ?? null,
    createdAt: new Date().toISOString()
  });
  return jsonOk(c, { label: created }, 201);
});

orgRoute.delete('/labels/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const deleted = await tenantDb.deleteById(assetLabelsTable, c.req.param('id'));
  if (!deleted) return jsonError(c, 'Label not found', 'NOT_FOUND', 404);
  return jsonOk(c, { deleted: true });
});

// ── Reusable Item Templates (Homebox) ──────────────────
const templateSchema = z.object({
  name: z.string().trim().min(1).max(100),
  category: z.string().trim().max(60).default('Electronics'),
  defaultWarrantyMonths: z.number().int().min(0).max(240).default(12),
  defaultReturnDays: z.number().int().min(0).max(365).default(30),
  defaultDepreciationMethod: z.enum(['none', 'straight_line', 'declining_balance']).default('straight_line'),
  defaultUsefulLifeYears: z.number().min(0.5).max(100).default(5),
  fieldsSchema: z
    .array(
      z.object({
        key: z.string().trim().min(1).max(60),
        type: z.enum(['text', 'number', 'date', 'url', 'boolean']).default('text'),
        value: z.string().max(400).default('')
      })
    )
    .max(20)
    .default([])
});

orgRoute.get('/templates', async (c) => {
  const tenantDb = getTenantDb(c);
  const rows = await tenantDb.findMany(assetTemplatesTable);
  return jsonOk(c, {
    templates: rows.map((t) => ({
      ...t,
      fieldsSchema: safeParseJson(t.fieldsSchemaJson, [])
    }))
  });
});

orgRoute.post('/templates', async (c) => {
  const tenantDb = getTenantDb(c);
  const parsed = templateSchema.safeParse(await c.req.json().catch(() => null));
  if (!parsed.success) return jsonError(c, 'Invalid template', 'VALIDATION_ERROR', 400);

  const d = parsed.data;
  const created = await tenantDb.insertOne(assetTemplatesTable, {
    id: crypto.randomUUID(),
    name: d.name,
    category: d.category,
    defaultWarrantyMonths: d.defaultWarrantyMonths,
    defaultReturnDays: d.defaultReturnDays,
    defaultDepreciationMethod: d.defaultDepreciationMethod,
    defaultUsefulLifeYears: d.defaultUsefulLifeYears,
    fieldsSchemaJson: JSON.stringify(d.fieldsSchema),
    createdAt: new Date().toISOString()
  });

  return jsonOk(c, { template: { ...created, fieldsSchema: d.fieldsSchema } }, 201);
});

orgRoute.delete('/templates/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const deleted = await tenantDb.deleteById(assetTemplatesTable, c.req.param('id'));
  if (!deleted) return jsonError(c, 'Template not found', 'NOT_FOUND', 404);
  return jsonOk(c, { deleted: true });
});

// ── Immutable Audit Trail ──────────────────────────────
orgRoute.get('/audit', async (c) => {
  const tenantDb = getTenantDb(c);
  const logs = await tenantDb.raw
    .select()
    .from(assetAuditLogsTable)
    .where(eq(assetAuditLogsTable.userId, tenantDb.userId))
    .orderBy(desc(assetAuditLogsTable.createdAt))
    .limit(100)
    .all();

  return jsonOk(c, { logs });
});
