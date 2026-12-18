import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, desc, sql } from 'drizzle-orm';
import { getDb } from '../_core/db';
import {
  financeTemplatesTable,
  financeTable,
  accountsTable
} from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { assertOwnedAccount } from '../_core/ownership';
import { ensureStarterTemplates } from './Seed';
import type { Env, AppVariables } from '../types';

export const templatesRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

templatesRoute.use('*', authMiddleware);

const createTemplateSchema = z.object({
  title: z.string().trim().min(1, 'Template title is required'),
  type: z.enum(['income', 'expense']).default('expense'),
  amount: z.number().positive('Amount must be greater than zero'),
  category: z.string().trim().min(1, 'Category is required'),
  payee: z.string().trim().optional().nullable(),
  description: z.string().trim().optional().nullable(),
  accountId: z.string().trim().optional().nullable(),
  isSpecial: z.number().int().min(0).max(1).optional().default(0)
});

const updateTemplateSchema = createTemplateSchema.partial();

export async function fetchTemplatesData(
  db: ReturnType<typeof getDb>,
  userId: string,
  defaultAccountId?: string | null
) {
  let templates = await db
    .select()
    .from(financeTemplatesTable)
    .where(eq(financeTemplatesTable.userId, userId))
    .orderBy(desc(financeTemplatesTable.usageCount));

  if (templates.length === 0) {
    templates = await ensureStarterTemplates(db, userId, defaultAccountId);
    templates.sort((a, b) => (b.usageCount || 0) - (a.usageCount || 0));
  }
  return { templates };
}

templatesRoute.get('/templates', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);
    const result = await fetchTemplatesData(db, userId);
    return jsonOk(c, result);
  } catch (error: any) {
    console.error('Fetch templates error:', error);
    return jsonError(c, error?.message || 'Failed to fetch templates', 'TEMPLATES_ERROR', 500);
  }
});

templatesRoute.post('/templates', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createTemplateSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid template data', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    if (parsed.data.accountId) {
      const ownedAcc = await assertOwnedAccount(db, userId, parsed.data.accountId);
      if (!ownedAcc) {
        return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
      }
    }
    const id = `tpl_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const record = {
      id,
      userId,
      accountId: parsed.data.accountId || null,
      title: parsed.data.title,
      type: parsed.data.type,
      amount: parsed.data.amount,
      category: parsed.data.category,
      payee: parsed.data.payee || null,
      description: parsed.data.description || null,
      isSpecial: parsed.data.isSpecial ?? 0,
      usageCount: 0
    };

    const [created] = await db.insert(financeTemplatesTable).values(record).returning();
    return jsonOk(c, { template: created ?? record, message: 'Template created' }, 201);
  } catch (error: any) {
    console.error('Create template error:', error);
    return jsonError(c, error?.message || 'Failed to create template', 'TEMPLATES_ERROR', 500);
  }
});

templatesRoute.put('/templates/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateTemplateSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid template updates', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const existing = await db
      .select()
      .from(financeTemplatesTable)
      .where(and(eq(financeTemplatesTable.id, id), eq(financeTemplatesTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Template not found', 'NOT_FOUND', 404);
    }

    if (parsed.data.accountId) {
      const ownedAcc = await assertOwnedAccount(db, userId, parsed.data.accountId);
      if (!ownedAcc) {
        return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
      }
    }

    const updates: Partial<typeof financeTemplatesTable.$inferInsert> = {};
    if (parsed.data.title !== undefined) updates.title = parsed.data.title;
    if (parsed.data.type !== undefined) updates.type = parsed.data.type;
    if (parsed.data.amount !== undefined) updates.amount = parsed.data.amount;
    if (parsed.data.category !== undefined) updates.category = parsed.data.category;
    if (parsed.data.payee !== undefined) updates.payee = parsed.data.payee;
    if (parsed.data.description !== undefined) updates.description = parsed.data.description;
    if (parsed.data.accountId !== undefined) updates.accountId = parsed.data.accountId;
    if (parsed.data.isSpecial !== undefined) updates.isSpecial = parsed.data.isSpecial;

    let updated = existing;
    if (Object.keys(updates).length > 0) {
      const row = await db
        .update(financeTemplatesTable)
        .set(updates)
        .where(and(eq(financeTemplatesTable.id, id), eq(financeTemplatesTable.userId, userId)))
        .returning()
        .get();
      if (row) updated = row;
    }

    return jsonOk(c, { template: updated, message: 'Template updated' });
  } catch (error: any) {
    console.error('Update template error:', error);
    return jsonError(c, error?.message || 'Failed to update template', 'TEMPLATES_ERROR', 500);
  }
});

templatesRoute.post('/templates/:id/use', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const tpl = await db
      .select()
      .from(financeTemplatesTable)
      .where(and(eq(financeTemplatesTable.id, id), eq(financeTemplatesTable.userId, userId)))
      .get();

    if (!tpl) {
      return jsonError(c, 'Template not found', 'NOT_FOUND', 404);
    }

    const body = await c.req.json().catch(() => ({} as Record<string, unknown>));
    const accountId = typeof body?.accountId === 'string' && body.accountId.trim()
      ? body.accountId.trim()
      : tpl.accountId;
    let targetAcc: typeof accountsTable.$inferSelect | undefined;
    if (accountId) {
      targetAcc = await assertOwnedAccount(db, userId, accountId);
      if (!targetAcc) {
        return jsonError(c, 'Account not found', 'NOT_FOUND', 404);
      }
    }
    const todayStr = new Date().toISOString().slice(0, 10);
    const txId = `fin_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;

    const newTx = {
      id: txId,
      userId,
      accountId: accountId || null,
      type: (tpl.type === 'income' ? 'income' : 'expense') as 'income' | 'expense',
      amount: tpl.amount,
      category: tpl.category,
      payee: tpl.payee || tpl.title,
      description: tpl.description || `Quick Template: ${tpl.title}`,
      date: todayStr,
      isSpecial: tpl.isSpecial ?? 0,
      budgetId: null
    };

    const batchOps: [any, ...any[]] = [
      db
        .update(financeTemplatesTable)
        .set({ usageCount: sql`${financeTemplatesTable.usageCount} + 1` })
        .where(and(eq(financeTemplatesTable.id, id), eq(financeTemplatesTable.userId, userId))),
      db.insert(financeTable).values(newTx)
    ];

    if (accountId && targetAcc) {
      const delta =
        targetAcc.type === 'credit_card'
          ? newTx.type === 'expense'
            ? newTx.amount
            : -newTx.amount
          : newTx.type === 'income'
            ? newTx.amount
            : -newTx.amount;
      batchOps.push(
        db
          .update(accountsTable)
          .set({ currentBalance: sql`${accountsTable.currentBalance} + ${delta}` })
          .where(and(eq(accountsTable.id, accountId), eq(accountsTable.userId, userId)))
      );
    }

    await db.batch(batchOps);
    return jsonOk(c, { transaction: newTx, message: 'Transaction recorded from template' }, 201);
  } catch (error: any) {
    console.error('Use template error:', error);
    return jsonError(c, error?.message || 'Failed to apply template', 'TEMPLATES_ERROR', 500);
  }
});

templatesRoute.delete('/templates/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(financeTemplatesTable)
      .where(and(eq(financeTemplatesTable.id, id), eq(financeTemplatesTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Template not found', 'NOT_FOUND', 404);
    }

    await db.delete(financeTemplatesTable).where(and(eq(financeTemplatesTable.id, id), eq(financeTemplatesTable.userId, userId)));
    return jsonOk(c, { message: 'Template deleted' });
  } catch (error: any) {
    console.error('Delete template error:', error);
    return jsonError(c, error?.message || 'Failed to delete template', 'TEMPLATES_ERROR', 500);
  }
});
