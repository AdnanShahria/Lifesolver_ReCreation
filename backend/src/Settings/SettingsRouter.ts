import { Hono } from 'hono';
import { z } from 'zod';
import { eq } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { settingsTable } from '@lifesolver/database';
import { authMiddleware } from '../_core/auth.middleware';
import { jsonOk, jsonError } from '../_core/response';
import type { Env, AppVariables } from '../types';

export const settingsRouter = new Hono<{ Bindings: Env; Variables: AppVariables }>();

interface LocaleDefaults {
  currency: string;
  language: string;
  currencySymbol: string;
}

const COUNTRY_LOCALE_MAP: Record<string, LocaleDefaults> = {
  BD: { currency: 'BDT', language: 'bn', currencySymbol: '৳' },
  US: { currency: 'USD', language: 'en', currencySymbol: '$' },
  GB: { currency: 'GBP', language: 'en', currencySymbol: '£' },
  IN: { currency: 'INR', language: 'en', currencySymbol: '₹' },
  EU: { currency: 'EUR', language: 'en', currencySymbol: '€' },
  DE: { currency: 'EUR', language: 'en', currencySymbol: '€' },
  FR: { currency: 'EUR', language: 'en', currencySymbol: '€' },
  ES: { currency: 'EUR', language: 'en', currencySymbol: '€' },
  IT: { currency: 'EUR', language: 'en', currencySymbol: '€' },
  NL: { currency: 'EUR', language: 'en', currencySymbol: '€' },
  IE: { currency: 'EUR', language: 'en', currencySymbol: '€' },
  PT: { currency: 'EUR', language: 'en', currencySymbol: '€' },
  AT: { currency: 'EUR', language: 'en', currencySymbol: '€' },
  BE: { currency: 'EUR', language: 'en', currencySymbol: '€' },
  FI: { currency: 'EUR', language: 'en', currencySymbol: '€' },
  GR: { currency: 'EUR', language: 'en', currencySymbol: '€' },
  SA: { currency: 'SAR', language: 'ar', currencySymbol: '﷼' },
  AE: { currency: 'AED', language: 'ar', currencySymbol: 'د.إ' },
  CA: { currency: 'CAD', language: 'en', currencySymbol: 'CA$' },
  AU: { currency: 'AUD', language: 'en', currencySymbol: 'A$' },
  JP: { currency: 'JPY', language: 'ja', currencySymbol: '¥' },
  SG: { currency: 'SGD', language: 'en', currencySymbol: 'S$' },
  MY: { currency: 'MYR', language: 'en', currencySymbol: 'RM' },
  PK: { currency: 'PKR', language: 'en', currencySymbol: '₨' },
  NZ: { currency: 'NZD', language: 'en', currencySymbol: 'NZ$' },
};

const DEFAULT_LOCALE: LocaleDefaults = {
  currency: 'USD',
  language: 'en',
  currencySymbol: '$',
};

const updateSettingsSchema = z.object({
  currency: z.string().trim().min(2).max(10).optional(),
  language: z.string().trim().min(2).max(10).optional(),
  theme: z.enum(['light', 'dark', 'system']).optional(),
  notificationsEnabled: z.union([z.boolean(), z.number().int().min(0).max(1)]).optional(),
});

// ── Public: Auto-detect locale defaults from CF-IPCountry ─────────
settingsRouter.get('/locale-defaults', (c) => {
  const cfCountry = c.req.header('CF-IPCountry') || c.req.header('cf-ipcountry');
  const queryCountry = c.req.query('country');
  const rawCountry = (queryCountry || cfCountry || '').trim().toUpperCase();
  const country = rawCountry && rawCountry !== 'XX' && rawCountry !== 'T1' ? rawCountry : 'US';
  const mapped = COUNTRY_LOCALE_MAP[country] || DEFAULT_LOCALE;

  return jsonOk(c, {
    country,
    currency: mapped.currency,
    language: mapped.language,
    currencySymbol: mapped.currencySymbol,
  });
});

// ── Authenticated: Get current user settings ──────────────────────
settingsRouter.get('/', authMiddleware, async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(settingsTable)
      .where(eq(settingsTable.userId, userId))
      .get();

    if (!existing) {
      return jsonOk(c, {
        currency: 'BDT',
        language: 'en',
        theme: 'dark',
        notificationsEnabled: true,
        monthlyBudget: 0,
        updatedAt: null,
      });
    }

    return jsonOk(c, {
      id: existing.id,
      userId: existing.userId,
      currency: existing.currency || 'BDT',
      language: existing.language || 'en',
      theme: existing.theme || 'dark',
      notificationsEnabled: existing.notificationsEnabled !== 0,
      monthlyBudget: existing.monthlyBudget ?? 0,
      updatedAt: existing.updatedAt,
    });
  } catch (err) {
    console.error('GET /api/settings error:', err);
    return jsonError(c, 'Failed to fetch settings', 'SETTINGS_FETCH_ERROR', 500);
  }
});

// ── Authenticated: Update user settings (currency, language, etc.) ─
settingsRouter.put('/', authMiddleware, async (c) => {
  try {
    const userId = c.get('userId')!;
    const rawBody = await c.req.json().catch(() => null);
    const parsed = updateSettingsSchema.safeParse(rawBody);
    if (!parsed.success) {
      return jsonError(c, 'Invalid settings payload', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const now = new Date().toISOString();
    const { currency, language, theme, notificationsEnabled } = parsed.data;

    const existing = await db
      .select({ id: settingsTable.id })
      .from(settingsTable)
      .where(eq(settingsTable.userId, userId))
      .get();

    const notifInt =
      notificationsEnabled === undefined
        ? undefined
        : notificationsEnabled === true || notificationsEnabled === 1
          ? 1
          : 0;

    if (!existing) {
      const id = crypto.randomUUID();
      await db.insert(settingsTable).values({
        id,
        userId,
        currency: currency ? currency.toUpperCase() : 'BDT',
        language: language ? language.toLowerCase() : 'en',
        theme: theme || 'dark',
        notificationsEnabled: notifInt ?? 1,
        updatedAt: now,
      });
    } else {
      const updates: Partial<typeof settingsTable.$inferInsert> = { updatedAt: now };
      if (currency !== undefined) updates.currency = currency.toUpperCase();
      if (language !== undefined) updates.language = language.toLowerCase();
      if (theme !== undefined) updates.theme = theme;
      if (notifInt !== undefined) updates.notificationsEnabled = notifInt;

      await db
        .update(settingsTable)
        .set(updates)
        .where(eq(settingsTable.userId, userId));
    }

    const updated = await db
      .select()
      .from(settingsTable)
      .where(eq(settingsTable.userId, userId))
      .get();

    return jsonOk(c, {
      id: updated?.id,
      userId,
      currency: updated?.currency || 'BDT',
      language: updated?.language || 'en',
      theme: updated?.theme || 'dark',
      notificationsEnabled: updated?.notificationsEnabled !== 0,
      monthlyBudget: updated?.monthlyBudget ?? 0,
      updatedAt: updated?.updatedAt || now,
    });
  } catch (err) {
    console.error('PUT /api/settings error:', err);
    return jsonError(c, 'Failed to update settings', 'SETTINGS_UPDATE_ERROR', 500);
  }
});
