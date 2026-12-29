import { Hono } from 'hono';
import { z } from 'zod';
import { and, desc, eq, inArray } from 'drizzle-orm';
import {
  assetLocationsTable,
  assetMaintenanceLogsTable,
  assetNotificationsTable,
  assetShareLinksTable,
  financeTable,
  inventoryTable,
  tasksTable,
  usersTable,
  warrantiesTable
} from '@lifesolver/database';
import { getDb } from '../_core/db';
import { createTenantDb, getTenantDb } from '../_core/tenantDb';
import { jsonError, jsonOk } from '../_core/response';
import { callAi } from '../_routers/AiRouter';
import { escapeHtml, sendEmail } from '../_routers/EmailRouter';
import type { AppVariables, Env } from '../types';
import {
  addDaysIso,
  computeDepreciatedValue,
  daysUntil,
  logAssetAudit,
  todayIsoDate
} from './helpers';

export interface ParsedReceiptData {
  itemName: string | null;
  brand: string | null;
  modelNumber: string | null;
  serialNumber: string | null;
  store: string | null;
  cost: number | null;
  currency: string;
  purchaseDate: string | null;
  returnWindowDays: number | null;
  warrantyExpiry: string | null;
  category: string;
}

const ALLOWED_CATEGORIES = new Set([
  'Electronics',
  'Appliances',
  'Furniture',
  'Tools',
  'Vehicles',
  'Jewelry',
  'Documents',
  'Clothing',
  'Sports',
  'Health',
  'Home',
  'Office',
  'Collectibles',
  'Consumables',
  'Other'
]);

const EXTERNAL_FETCH_TIMEOUT_MS = 6000;

function sanitizeExternalUrl(raw: unknown): string {
  if (typeof raw !== 'string') return '';
  const trimmed = raw.trim();
  if (!trimmed) return '';
  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol === 'https:' || parsed.protocol === 'http:') {
      return parsed.toString();
    }
    return '';
  } catch {
    return '';
  }
}

function normalizeIsoDate(raw: unknown): string | null {
  if (typeof raw !== 'string') return null;
  const trimmed = raw.trim();
  if (!trimmed) return null;
  const isoMatch = trimmed.match(/\b(\d{4})-(\d{2})-(\d{2})\b/);
  if (isoMatch) {
    const d = Date.parse(`${isoMatch[0]}T00:00:00Z`);
    if (Number.isFinite(d)) return isoMatch[0];
  }
  const slashMatch = trimmed.match(/\b(\d{1,2})[\/\-](\d{1,2})[\/\-](\d{4})\b/);
  if (slashMatch) {
    const month = parseInt(slashMatch[1], 10);
    const day = parseInt(slashMatch[2], 10);
    const year = parseInt(slashMatch[3], 10);
    if (month >= 1 && month <= 12 && day >= 1 && day <= 31 && year >= 1990 && year <= 2100) {
      return `${year}-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
    }
  }
  const parsedMs = Date.parse(trimmed);
  if (Number.isFinite(parsedMs)) {
    return new Date(parsedMs).toISOString().slice(0, 10);
  }
  return null;
}

function cleanStringOrNull(raw: unknown, maxLen = 140): string | null {
  if (typeof raw !== 'string') return null;
  const trimmed = raw.trim();
  if (!trimmed || trimmed.toLowerCase() === 'null' || trimmed.toLowerCase() === 'n/a') {
    return null;
  }
  return trimmed.slice(0, maxLen);
}

function cleanNumberOrNull(raw: unknown): number | null {
  if (typeof raw === 'number' && Number.isFinite(raw) && raw >= 0) {
    return Math.round(raw * 100) / 100;
  }
  if (typeof raw === 'string') {
    const cleaned = raw.replace(/[^0-9.\-]/g, '');
    if (!cleaned) return null;
    const n = Number(cleaned);
    if (Number.isFinite(n) && n >= 0) {
      return Math.round(n * 100) / 100;
    }
  }
  return null;
}

function normalizeParsedReceipt(obj: Record<string, unknown>, fallback: ParsedReceiptData): ParsedReceiptData {
  const rawCategory = cleanStringOrNull(obj.category, 60);
  const category = rawCategory && ALLOWED_CATEGORIES.has(rawCategory) ? rawCategory : fallback.category;
  const rawCurrency = cleanStringOrNull(obj.currency, 5)?.toUpperCase();
  const currency = rawCurrency && /^[A-Z]{3}$/.test(rawCurrency) ? rawCurrency : fallback.currency;
  const rawReturnDays = cleanNumberOrNull(obj.returnWindowDays);
  const returnWindowDays =
    rawReturnDays !== null && rawReturnDays >= 0 && rawReturnDays <= 365
      ? Math.round(rawReturnDays)
      : fallback.returnWindowDays;

  return {
    itemName: cleanStringOrNull(obj.itemName, 160) ?? fallback.itemName,
    brand: cleanStringOrNull(obj.brand, 100) ?? fallback.brand,
    modelNumber: cleanStringOrNull(obj.modelNumber, 100) ?? fallback.modelNumber,
    serialNumber: cleanStringOrNull(obj.serialNumber, 120) ?? fallback.serialNumber,
    store: cleanStringOrNull(obj.store, 120) ?? fallback.store,
    cost: cleanNumberOrNull(obj.cost) ?? fallback.cost,
    currency,
    purchaseDate: normalizeIsoDate(obj.purchaseDate) ?? fallback.purchaseDate,
    returnWindowDays,
    warrantyExpiry: normalizeIsoDate(obj.warrantyExpiry) ?? fallback.warrantyExpiry,
    category
  };
}

function fallbackParseReceiptText(text: string, hintFileName?: string): ParsedReceiptData {
  const lines = text
    .split(/\r?\n/)
    .map((l) => l.trim())
    .filter(Boolean);

  // Currency detection
  let currency = 'USD';
  if (/৳|\bBDT\b|\bTk\.?\b/i.test(text)) currency = 'BDT';
  else if (/€|\bEUR\b/i.test(text)) currency = 'EUR';
  else if (/£|\bGBP\b/i.test(text)) currency = 'GBP';
  else if (/₹|\bINR\b/i.test(text)) currency = 'INR';
  else if (/\bCAD\b/i.test(text)) currency = 'CAD';
  else if (/\bAUD\b/i.test(text)) currency = 'AUD';

  // Cost extraction (prefer explicit total lines)
  let cost: number | null = null;
  const totalRegex = /(?:grand\s*total|order\s*total|amount\s*paid|total\s*due|total)\s*[:=\-]?\s*(?:[$€£₹৳]|USD|BDT|EUR|GBP|INR|CAD|AUD)?\s*([\d,]+\.\d{2}|\d{1,3}(?:,\d{3})*(?:\.\d{1,2})?)/i;
  const totalMatch = text.match(totalRegex);
  if (totalMatch?.[1]) {
    cost = cleanNumberOrNull(totalMatch[1].replace(/,/g, ''));
  } else {
    const moneyMatches = [...text.matchAll(/(?:[$€£₹৳])\s*([\d,]+\.\d{2})/g)];
    if (moneyMatches.length > 0) {
      const nums = moneyMatches
        .map((m) => Number(m[1].replace(/,/g, '')))
        .filter((n) => Number.isFinite(n) && n > 0);
      if (nums.length > 0) cost = Math.max(...nums);
    }
  }

  // Serial & Model numbers
  const serialMatch = text.match(/(?:serial(?:\s*(?:no|number|#))?|s\/n)\s*[:=\-#]?\s*([A-Z0-9\-]{4,32})/i);
  const modelMatch = text.match(/(?:model(?:\s*(?:no|number|#))?|m\/n|sku)\s*[:=\-#]?\s*([A-Z0-9\-]{3,32})/i);
  const brandMatch = text.match(/\bbrand\s*[:=\-]?\s*([A-Za-z0-9 &.\-]{2,40})/i);

  // Store extraction
  let store: string | null = null;
  const storeMatch = text.match(/(?:store|merchant|vendor|seller|sold\s+by|retailer)\s*[:=\-]?\s*([^\r\n]{2,80})/i);
  if (storeMatch?.[1]) {
    store = cleanStringOrNull(storeMatch[1], 120);
  } else if (lines.length > 0 && lines[0].length <= 60 && !/\d{4}/.test(lines[0])) {
    store = cleanStringOrNull(lines[0], 120);
  }

  // Item name extraction
  let itemName: string | null = null;
  const itemMatch = text.match(/(?:item|product|description)\s*[:=\-]?\s*([^\r\n]{3,120})/i);
  if (itemMatch?.[1]) {
    itemName = cleanStringOrNull(itemMatch[1], 160);
  } else {
    const candidate = lines.find(
      (l) =>
        l !== store &&
        l.length >= 3 &&
        l.length <= 120 &&
        !/^(receipt|invoice|tax|subtotal|total|thank you|date|order|qty|price|phone|address)/i.test(l)
    );
    itemName =
      cleanStringOrNull(candidate, 160) ??
      (hintFileName ? cleanStringOrNull(hintFileName.replace(/\.[^.]+$/, '').replace(/[_-]+/g, ' '), 160) : null);
  }

  // Dates
  let purchaseDate: string | null = null;
  const purchaseMatch = text.match(/(?:purchase\s*date|invoice\s*date|order\s*date|date)\s*[:=\-]?\s*(\d{4}-\d{2}-\d{2}|\d{1,2}[\/\-]\d{1,2}[\/\-]\d{4}|[A-Za-z]{3,9}\s+\d{1,2},?\s+\d{4})/i);
  if (purchaseMatch?.[1]) {
    purchaseDate = normalizeIsoDate(purchaseMatch[1]);
  } else {
    const anyIso = text.match(/\b(\d{4}-\d{2}-\d{2})\b/);
    if (anyIso?.[1]) purchaseDate = normalizeIsoDate(anyIso[1]);
  }

  let warrantyExpiry: string | null = null;
  const warMatch = text.match(/(?:warranty(?:\s*(?:exp|expiry|expires|until|valid\s*until))?)\s*[:=\-]?\s*(\d{4}-\d{2}-\d{2}|\d{1,2}[\/\-]\d{1,2}[\/\-]\d{4})/i);
  if (warMatch?.[1]) {
    warrantyExpiry = normalizeIsoDate(warMatch[1]);
  }

  let returnWindowDays: number | null = null;
  const returnMatch = text.match(/(\d{1,3})\s*[- ]?day\s+return/i);
  if (returnMatch?.[1]) {
    const days = parseInt(returnMatch[1], 10);
    if (Number.isFinite(days) && days >= 0 && days <= 365) returnWindowDays = days;
  }

  // Category heuristic
  const lower = text.toLowerCase();
  let category = 'Other';
  if (/(laptop|macbook|iphone|samsung|pixel|tablet|ipad|monitor|tv|headphone|camera|router|ssd|gpu|cpu|phone|watch)/.test(lower)) {
    category = 'Electronics';
  } else if (/(fridge|refrigerator|washer|dryer|dishwasher|microwave|oven|vacuum|espresso|blender|heater|air\s*condition)/.test(lower)) {
    category = 'Appliances';
  } else if (/(sofa|couch|desk|chair|table|bed|mattress|cabinet|shelf|lamp|bookshelf)/.test(lower)) {
    category = 'Furniture';
  } else if (/(drill|saw|wrench|hammer|dewalt|makita|milwaukee|toolbox|compressor)/.test(lower)) {
    category = 'Tools';
  } else if (/(tire|brake|car|bike|bicycle|scooter|helmet|automotive|motor)/.test(lower)) {
    category = 'Vehicles';
  } else if (/(ring|necklace|bracelet|jewelry|gold|silver|diamond)/.test(lower)) {
    category = 'Jewelry';
  }

  return {
    itemName,
    brand: brandMatch?.[1] ? cleanStringOrNull(brandMatch[1], 100) : null,
    modelNumber: modelMatch?.[1] ? cleanStringOrNull(modelMatch[1], 100) : null,
    serialNumber: serialMatch?.[1] ? cleanStringOrNull(serialMatch[1], 120) : null,
    store,
    cost,
    currency,
    purchaseDate,
    returnWindowDays,
    warrantyExpiry,
    category
  };
}

function extractTextFromAiResult(result: unknown): string {
  if (!result) return '';
  if (typeof result === 'string') return result;
  if (typeof result === 'object') {
    const obj = result as Record<string, unknown>;
    if (typeof obj.response === 'string') return obj.response;
    if (obj.result && typeof obj.result === 'object') {
      const inner = obj.result as Record<string, unknown>;
      if (typeof inner.response === 'string') return inner.response;
    }
    const choices = obj.choices;
    if (Array.isArray(choices) && choices.length > 0) {
      const first = choices[0] as Record<string, unknown>;
      const message = first?.message as Record<string, unknown> | undefined;
      if (typeof message?.content === 'string') return message.content;
      if (typeof first?.text === 'string') return first.text;
    }
  }
  return '';
}

function generateShareToken(): string {
  return `${crypto.randomUUID().replace(/-/g, '')}${crypto.randomUUID().replace(/-/g, '').slice(0, 12)}`;
}

// ══════════════════════════════════════════════════════
// ── PUBLIC SHARE HELPER ────────────────────────────────
// ══════════════════════════════════════════════════════
export async function getPublicAssetShare(env: Env, token: string) {
  const cleanToken = (token || '').trim();
  if (!cleanToken || cleanToken.length < 16 || cleanToken.length > 128) {
    return { ok: false as const, reason: 'not_found' as const };
  }

  const db = getDb(env);
  const link = await db
    .select({
      id: assetShareLinksTable.id,
      userId: assetShareLinksTable.userId,
      title: assetShareLinksTable.title,
      includeValues: assetShareLinksTable.includeValues,
      includeWarranties: assetShareLinksTable.includeWarranties,
      expiresAt: assetShareLinksTable.expiresAt,
      createdAt: assetShareLinksTable.createdAt
    })
    .from(assetShareLinksTable)
    .where(eq(assetShareLinksTable.token, cleanToken))
    .get();

  if (!link) {
    return { ok: false as const, reason: 'not_found' as const };
  }

  const expiresMs = Date.parse(link.expiresAt);
  if (Number.isFinite(expiresMs) && expiresMs < Date.now()) {
    return { ok: false as const, reason: 'expired' as const };
  }

  const ownerDb = createTenantDb(db, link.userId);
  const includeValues = Boolean(link.includeValues);
  const includeWarranties = Boolean(link.includeWarranties);

  const [rawItems, locations, rawWarranties] = await Promise.all([
    ownerDb.findMany(inventoryTable),
    ownerDb.findMany(assetLocationsTable),
    includeWarranties ? ownerDb.findMany(warrantiesTable) : Promise.resolve([])
  ]);

  const locationMap = new Map(locations.map((loc) => [loc.id, loc.name]));

  let totalValue = 0;
  let insuredItems = 0;

  const items = rawItems
    .filter((item) => item.status !== 'sold' && item.status !== 'discarded')
    .map((item) => {
      const qty = Math.max(1, item.quantity ?? 1);
      const est = computeDepreciatedValue(item);
      if (includeValues) totalValue += est * qty;
      if (item.isInsured) insuredItems++;

      return {
        id: item.id,
        assetTag: item.assetTag,
        itemName: item.itemName,
        brand: item.brand,
        modelNumber: item.modelNumber,
        serialNumber: item.serialNumber,
        category: item.category,
        quantity: item.quantity ?? 1,
        condition: item.condition,
        status: item.status,
        locationName: item.locationId ? locationMap.get(item.locationId) ?? null : null,
        purchaseDate: item.purchaseDate,
        warrantyExpiry: includeWarranties ? item.warrantyExpiry : null,
        isInsured: Boolean(item.isInsured),
        recallStatus: item.recallStatus,
        ...(includeValues
          ? {
              cost: item.cost,
              currentValue: est,
              currency: item.currency || 'USD'
            }
          : {})
      };
    });

  const warranties = includeWarranties
    ? rawWarranties.map((w) => ({
        id: w.id,
        inventoryId: w.inventoryId,
        providerName: w.providerName,
        warrantyType: w.warrantyType,
        expiryDate: w.expiryDate,
        status: w.status
      }))
    : [];

  return {
    ok: true as const,
    data: {
      title: link.title,
      includeValues,
      includeWarranties,
      expiresAt: link.expiresAt,
      createdAt: link.createdAt,
      summary: {
        totalItems: items.length,
        insuredItems,
        totalValue: includeValues ? Math.round(totalValue * 100) / 100 : null,
        activeWarranties: includeWarranties
          ? warranties.filter((w) => w.status === 'active' || w.status === 'expiring_soon').length
          : null
      },
      items,
      warranties
    }
  };
}

// ══════════════════════════════════════════════════════
// ── INTEGRATIONS ROUTER ────────────────────────────────
// ══════════════════════════════════════════════════════
export const integrationsRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

// ── 1. AI Receipt / Invoice OCR Extraction ─────────────
integrationsRoute.post('/ocr', async (c) => {
  const schema = z.object({
    text: z.string().trim().min(1).max(20000),
    hintFileName: z.string().trim().max(200).optional()
  });
  const parsedBody = schema.safeParse(await c.req.json().catch(() => null));
  if (!parsedBody.success) {
    return jsonError(c, parsedBody.error.issues[0]?.message || 'Receipt text is required', 'VALIDATION_ERROR', 400);
  }

  const { text, hintFileName } = parsedBody.data;
  const fallback = fallbackParseReceiptText(text, hintFileName);

  try {
    const prompt = [
      'Extract structured asset purchase information from the receipt/invoice text below.',
      'Return ONLY a valid JSON object (no markdown fences, no commentary) with these exact keys:',
      'itemName, brand, modelNumber, serialNumber, store, cost (number or null), currency (3-letter code e.g. USD/BDT/EUR), purchaseDate (YYYY-MM-DD or null), returnWindowDays (integer or null), warrantyExpiry (YYYY-MM-DD or null), category (one of: Electronics, Appliances, Furniture, Tools, Vehicles, Jewelry, Documents, Clothing, Sports, Health, Home, Office, Collectibles, Consumables, Other).',
      'Use null when a value is not present.',
      hintFileName ? `File hint: ${hintFileName}` : '',
      '--- RECEIPT TEXT ---',
      text.slice(0, 8000)
    ]
      .filter(Boolean)
      .join('\n');

    const aiRes = await callAi(
      {
        messages: [
          {
            role: 'system',
            content: 'You are a strict receipt parser. Respond with a single JSON object only.'
          },
          { role: 'user', content: prompt }
        ],
        stream: false,
        maxTokens: 600
      },
      c.env
    );

    let aiPayload: unknown = aiRes;
    if (aiRes instanceof Response) {
      aiPayload = await aiRes.json().catch(() => null);
    }

    const rawText = extractTextFromAiResult(aiPayload);
    const jsonMatch = rawText.match(/\{[\s\S]*\}/);
    if (jsonMatch?.[0]) {
      const candidate = JSON.parse(jsonMatch[0]) as Record<string, unknown>;
      if (candidate && typeof candidate === 'object' && !Array.isArray(candidate)) {
        return jsonOk(c, {
          parsed: normalizeParsedReceipt(candidate, fallback),
          source: 'ai' as const
        });
      }
    }
  } catch (err) {
    console.warn('[Assets:OCR] AI extraction failed, using regex fallback:', err);
  }

  return jsonOk(c, {
    parsed: fallback,
    source: 'fallback' as const
  });
});

// ── 2. Product Safety Recall Live Check (US CPSC) ──────
integrationsRoute.post('/recalls/check', async (c) => {
  const tenantDb = getTenantDb(c);
  const schema = z.object({
    inventoryId: z.string().trim().min(1).optional(),
    query: z.string().trim().max(120).optional(),
    autoFlag: z.boolean().optional()
  });
  const parsedBody = schema.safeParse(await c.req.json().catch(() => null));
  if (!parsedBody.success) {
    return jsonError(c, parsedBody.error.issues[0]?.message || 'Invalid recall check payload', 'VALIDATION_ERROR', 400);
  }

  const { inventoryId, query, autoFlag } = parsedBody.data;
  let ownedItem: typeof inventoryTable.$inferSelect | undefined;
  if (inventoryId) {
    ownedItem = await tenantDb.findById(inventoryTable, inventoryId);
    if (!ownedItem) {
      return jsonError(c, 'Asset not found', 'NOT_FOUND', 404);
    }
  }

  const term = (
    query ||
    [ownedItem?.brand, ownedItem?.modelNumber, ownedItem?.itemName].filter(Boolean).join(' ')
  )
    .trim()
    .slice(0, 120);

  if (!term) {
    return jsonError(c, 'Provide a query or valid inventoryId with searchable metadata', 'VALIDATION_ERROR', 400);
  }

  // Hardcoded official US CPSC host (zero SSRF)
  const endpoint = `https://www.saferproducts.gov/RestWebServices/Recall?format=json&ProductName=${encodeURIComponent(term)}`;

  try {
    const res = await fetch(endpoint, {
      method: 'GET',
      headers: { Accept: 'application/json' },
      signal: AbortSignal.timeout(EXTERNAL_FETCH_TIMEOUT_MS)
    });

    if (!res.ok) {
      return jsonOk(c, {
        query: term,
        matches: [],
        totalFound: 0,
        flagged: false,
        source: 'cpsc',
        checked: false,
        warning: `CPSC recall API returned HTTP ${res.status}`
      });
    }

    const raw = await res.json().catch(() => []);
    const list = Array.isArray(raw) ? raw : [];

    const matches = list.slice(0, 5).map((entry: Record<string, unknown>) => {
      const products = Array.isArray(entry.Products) ? (entry.Products as Array<Record<string, unknown>>) : [];
      const manufacturers = Array.isArray(entry.Manufacturers)
        ? (entry.Manufacturers as Array<Record<string, unknown>>)
        : [];
      const hazards = Array.isArray(entry.Hazards) ? (entry.Hazards as Array<Record<string, unknown>>) : [];
      const hazardText = hazards
        .map((h) => (typeof h?.Name === 'string' ? h.Name : ''))
        .filter(Boolean)
        .join('; ');
      const description = cleanStringOrNull(
        [entry.Description, hazardText ? `Hazard: ${hazardText}` : ''].filter(Boolean).join(' — '),
        500
      );

      return {
        title: cleanStringOrNull(entry.Title ?? products[0]?.Name, 200) || 'Recall Notice',
        recallNumber: cleanStringOrNull(entry.RecallNumber, 60),
        recallDate: normalizeIsoDate(entry.RecallDate),
        description,
        url: sanitizeExternalUrl(entry.URL),
        manufacturer: cleanStringOrNull(manufacturers[0]?.Name, 120)
      };
    });

    let flagged = false;
    if (ownedItem && matches.length > 0 && autoFlag && ownedItem.recallStatus !== 'recalled') {
      const firstMatch = matches[0];
      const recallNote = `CPSC match (${firstMatch.recallNumber || 'notice'}): ${firstMatch.title}`.slice(0, 500);
      await tenantDb.updateById(inventoryTable, ownedItem.id, {
        recallStatus: 'check_needed',
        recallNote,
        updatedAt: new Date().toISOString()
      });
      await logAssetAudit(tenantDb, {
        entityType: 'inventory',
        entityId: ownedItem.id,
        action: 'updated',
        summary: `Flagged recall check needed for "${ownedItem.itemName}" (${matches.length} CPSC match(es))`
      });
      flagged = true;
    }

    return jsonOk(c, {
      query: term,
      matches,
      totalFound: list.length,
      flagged,
      source: 'cpsc',
      checked: true
    });
  } catch (err) {
    console.warn('[Assets:Recalls] CPSC check error:', err);
    return jsonOk(c, {
      query: term,
      matches: [],
      totalFound: 0,
      flagged: false,
      source: 'cpsc',
      checked: false,
      warning: 'Unable to reach CPSC SaferProducts API right now'
    });
  }
});

// ── 3. Barcode / UPC / EAN Lookup ──────────────────────
integrationsRoute.post('/barcode/lookup', async (c) => {
  const schema = z.object({
    barcode: z.string().trim().min(4).max(64)
  });
  const parsedBody = schema.safeParse(await c.req.json().catch(() => null));
  if (!parsedBody.success) {
    return jsonError(c, 'Valid barcode (4-64 chars) is required', 'VALIDATION_ERROR', 400);
  }

  const code = parsedBody.data.barcode.replace(/\s+/g, '');

  // Primary: OpenFoodFacts (hardcoded host)
  try {
    const offUrl = `https://world.openfoodfacts.org/api/v2/product/${encodeURIComponent(code)}.json`;
    const res = await fetch(offUrl, {
      method: 'GET',
      headers: { Accept: 'application/json', 'User-Agent': 'LifeSolver-Assets/2.0' },
      signal: AbortSignal.timeout(EXTERNAL_FETCH_TIMEOUT_MS)
    });
    if (res.ok) {
      const data = (await res.json().catch(() => null)) as {
        status?: number;
        product?: Record<string, unknown>;
      } | null;
      if (data?.status === 1 && data.product) {
        const p = data.product;
        const itemName = cleanStringOrNull(p.product_name || p.product_name_en || p.generic_name, 160);
        if (itemName) {
          return jsonOk(c, {
            found: true,
            barcode: code,
            source: 'openfoodfacts',
            product: {
              itemName,
              brand: cleanStringOrNull(p.brands, 100),
              category: cleanStringOrNull(
                Array.isArray(p.categories_tags) && p.categories_tags.length > 0
                  ? String(p.categories_tags[0]).replace(/^[a-z]{2}:/, '')
                  : p.categories,
                60
              ),
              description: cleanStringOrNull(p.generic_name || p.quantity, 400),
              imageUrl: sanitizeExternalUrl(p.image_front_url || p.image_url) || null
            }
          });
        }
      }
    }
  } catch (err) {
    console.warn('[Assets:Barcode] OpenFoodFacts lookup failed:', err);
  }

  // Fallback: UPCitemdb trial endpoint (hardcoded host)
  try {
    const upcUrl = `https://api.upcitemdb.com/prod/trial/lookup?upc=${encodeURIComponent(code)}`;
    const res = await fetch(upcUrl, {
      method: 'GET',
      headers: { Accept: 'application/json' },
      signal: AbortSignal.timeout(EXTERNAL_FETCH_TIMEOUT_MS)
    });
    if (res.ok) {
      const data = (await res.json().catch(() => null)) as {
        items?: Array<Record<string, unknown>>;
      } | null;
      const first = Array.isArray(data?.items) ? data.items[0] : undefined;
      if (first) {
        const images = Array.isArray(first.images) ? first.images : [];
        return jsonOk(c, {
          found: true,
          barcode: code,
          source: 'upcitemdb',
          product: {
            itemName: cleanStringOrNull(first.title, 160) || code,
            brand: cleanStringOrNull(first.brand, 100),
            category: cleanStringOrNull(first.category, 60),
            description: cleanStringOrNull(first.description, 400),
            imageUrl: sanitizeExternalUrl(images[0]) || null
          }
        });
      }
    }
  } catch (err) {
    console.warn('[Assets:Barcode] UPCitemdb lookup failed:', err);
  }

  return jsonOk(c, {
    found: false,
    barcode: code,
    product: null,
    source: null
  });
});

// ── 4. Finance Ledger Cross-Link (Recent Expenses) ─────
integrationsRoute.get('/finance-entries', async (c) => {
  const tenantDb = getTenantDb(c);
  const entries = await tenantDb.raw
    .select({
      id: financeTable.id,
      amount: financeTable.amount,
      category: financeTable.category,
      description: financeTable.description,
      payee: financeTable.payee,
      date: financeTable.date,
      isSpecial: financeTable.isSpecial,
      receiptUrl: financeTable.receiptUrl,
      createdAt: financeTable.createdAt
    })
    .from(financeTable)
    .where(and(eq(financeTable.userId, tenantDb.userId), eq(financeTable.type, 'expense')))
    .orderBy(desc(financeTable.date), desc(financeTable.createdAt))
    .limit(50)
    .all();

  return jsonOk(c, { entries });
});

// ── 5. Planner Task Sync: Maintenance -> Task ──────────
integrationsRoute.post('/maintenance/:id/create-task', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const log = await tenantDb.findById(assetMaintenanceLogsTable, id);
  if (!log) {
    return jsonError(c, 'Maintenance record not found', 'NOT_FOUND', 404);
  }

  const linkedItem = log.inventoryId
    ? await tenantDb.findById(inventoryTable, log.inventoryId)
    : undefined;

  const title = linkedItem ? `${log.title} (${linkedItem.itemName})` : log.title;
  const dueDate = log.dueDate || todayIsoDate();
  const descriptionParts = [
    `Maintenance (${log.logType})`,
    linkedItem ? `Asset: ${linkedItem.itemName}${linkedItem.assetTag ? ` [${linkedItem.assetTag}]` : ''}` : null,
    log.provider ? `Provider: ${log.provider}` : null,
    log.cost ? `Estimated Cost: ${log.cost}` : null,
    log.notes ? `Notes: ${log.notes}` : null
  ].filter(Boolean);

  const task = await tenantDb.insertOne(tasksTable, {
    id: crypto.randomUUID(),
    title: title.slice(0, 200),
    description: descriptionParts.join('\n'),
    dueDate,
    status: 'todo',
    priority: 'medium',
    kind: 'TEXT',
    contextType: 'asset_maintenance',
    contextId: log.id,
    createdAt: new Date().toISOString()
  });

  await logAssetAudit(tenantDb, {
    entityType: 'maintenance',
    entityId: log.id,
    action: 'created',
    summary: `Synced maintenance task to Planner: ${title}`
  });

  return jsonOk(c, { task }, 201);
});

// ── 6. Planner Task Sync: Return Deadline -> Task ──────
integrationsRoute.post('/inventory/:id/create-return-task', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const item = await tenantDb.findById(inventoryTable, id);
  if (!item) {
    return jsonError(c, 'Asset not found', 'NOT_FOUND', 404);
  }
  if (!item.returnDeadline) {
    return jsonError(c, 'Asset does not have a return deadline set', 'VALIDATION_ERROR', 400);
  }

  const daysLeft = daysUntil(item.returnDeadline);
  const reminderDate =
    daysLeft !== null && daysLeft > 1 ? addDaysIso(item.returnDeadline, -1) : item.returnDeadline;
  const title = `Return deadline: ${item.itemName}${item.store ? ` (${item.store})` : ''}`;
  const descriptionParts = [
    `Return window closes on ${item.returnDeadline}.`,
    item.assetTag ? `Asset Tag: ${item.assetTag}` : null,
    item.store ? `Store: ${item.store}` : null,
    item.cost !== null && item.cost !== undefined ? `Purchase Cost: ${item.currency || 'USD'} ${item.cost}` : null
  ].filter(Boolean);

  const task = await tenantDb.insertOne(tasksTable, {
    id: crypto.randomUUID(),
    title: title.slice(0, 200),
    description: descriptionParts.join('\n'),
    dueDate: reminderDate,
    status: 'todo',
    priority: daysLeft !== null && daysLeft <= 3 ? 'high' : 'medium',
    kind: 'TEXT',
    contextType: 'asset_return',
    contextId: item.id,
    createdAt: new Date().toISOString()
  });

  await logAssetAudit(tenantDb, {
    entityType: 'inventory',
    entityId: item.id,
    action: 'created',
    summary: `Created Planner return reminder for "${item.itemName}" (due ${reminderDate})`
  });

  return jsonOk(c, { task }, 201);
});

// ── 7. Bulk Inventory Actions ──────────────────────────
integrationsRoute.post('/inventory/bulk', async (c) => {
  const tenantDb = getTenantDb(c);
  const schema = z.object({
    ids: z.array(z.string().trim().min(1)).min(1).max(200),
    action: z.enum(['mark_insured', 'mark_uninsured', 'set_location', 'delete']),
    locationId: z.string().trim().nullable().optional()
  });
  const parsedBody = schema.safeParse(await c.req.json().catch(() => null));
  if (!parsedBody.success) {
    return jsonError(c, parsedBody.error.issues[0]?.message || 'Invalid bulk action payload', 'VALIDATION_ERROR', 400);
  }

  const { ids, action, locationId } = parsedBody.data;
  const uniqueIds = Array.from(new Set(ids));

  if (action === 'set_location' && locationId) {
    const ownsLocation = await tenantDb.assertOwned(assetLocationsTable, locationId);
    if (!ownsLocation) {
      return jsonError(c, 'Target location not found', 'NOT_FOUND', 404);
    }
  }

  let affectedCount = 0;
  const now = new Date().toISOString();

  for (let i = 0; i < uniqueIds.length; i += 80) {
    const chunk = uniqueIds.slice(i, i + 80);
    const scope = and(inArray(inventoryTable.id, chunk), eq(inventoryTable.userId, tenantDb.userId));

    if (action === 'delete') {
      const deleted = await tenantDb.raw
        .delete(inventoryTable)
        .where(scope)
        .returning({ id: inventoryTable.id });
      affectedCount += deleted.length;
    } else if (action === 'mark_insured') {
      const updated = await tenantDb.raw
        .update(inventoryTable)
        .set({ isInsured: 1, updatedAt: now })
        .where(scope)
        .returning({ id: inventoryTable.id });
      affectedCount += updated.length;
    } else if (action === 'mark_uninsured') {
      const updated = await tenantDb.raw
        .update(inventoryTable)
        .set({ isInsured: 0, updatedAt: now })
        .where(scope)
        .returning({ id: inventoryTable.id });
      affectedCount += updated.length;
    } else if (action === 'set_location') {
      const updated = await tenantDb.raw
        .update(inventoryTable)
        .set({ locationId: locationId || null, updatedAt: now })
        .where(scope)
        .returning({ id: inventoryTable.id });
      affectedCount += updated.length;
    }
  }

  await logAssetAudit(tenantDb, {
    entityType: 'inventory',
    entityId: 'bulk-action',
    action: action === 'delete' ? 'deleted' : 'updated',
    summary: `Bulk action "${action}" applied to ${affectedCount} asset(s)`,
    metadata: { action, requestedCount: uniqueIds.length, affectedCount }
  });

  return jsonOk(c, { action, affectedCount });
});

// ── 8. Email Alert Digest via EmailRouter ──────────────
integrationsRoute.post('/notifications/send-digest', async (c) => {
  const tenantDb = getTenantDb(c);
  const user = await tenantDb.raw
    .select({ id: usersTable.id, name: usersTable.name, email: usersTable.email })
    .from(usersTable)
    .where(eq(usersTable.id, tenantDb.userId))
    .get();

  if (!user?.email) {
    return jsonError(c, 'User email address not available', 'USER_EMAIL_MISSING', 400);
  }

  const activeAlerts = await tenantDb.raw
    .select()
    .from(assetNotificationsTable)
    .where(and(eq(assetNotificationsTable.userId, tenantDb.userId), eq(assetNotificationsTable.isDismissed, 0)))
    .orderBy(desc(assetNotificationsTable.createdAt))
    .limit(50)
    .all();

  const unreadAlerts = activeAlerts.filter((a) => a.isRead === 0);
  const digestAlerts = unreadAlerts.length > 0 ? unreadAlerts : activeAlerts;

  if (digestAlerts.length === 0) {
    return jsonOk(c, { result: null, alertCount: 0, message: 'No active asset alerts to send' });
  }

  const severityColor = (sev: string) =>
    sev === 'critical' ? '#dc2626' : sev === 'warning' ? '#d97706' : '#2563eb';

  const rowsHtml = digestAlerts
    .map(
      (alert) => `
      <tr>
        <td style="padding:12px 16px;border-bottom:1px solid #e5e7eb;vertical-align:top;">
          <span style="display:inline-block;padding:2px 8px;border-radius:999px;font-size:11px;font-weight:600;text-transform:uppercase;color:#fff;background:${severityColor(alert.severity)};">
            ${escapeHtml(alert.severity)}
          </span>
        </td>
        <td style="padding:12px 16px;border-bottom:1px solid #e5e7eb;vertical-align:top;">
          <div style="font-size:14px;font-weight:600;color:#111827;margin-bottom:4px;">${escapeHtml(alert.title)}</div>
          <div style="font-size:13px;color:#4b5563;line-height:1.4;">${escapeHtml(alert.message)}</div>
          ${alert.dueDate ? `<div style="font-size:12px;color:#6b7280;margin-top:4px;">Due: ${escapeHtml(alert.dueDate)}</div>` : ''}
        </td>
      </tr>`
    )
    .join('');

  const safeName = escapeHtml(user.name || 'there');
  const html = `<!DOCTYPE html>
<html>
  <body style="margin:0;padding:24px;background:#f3f4f6;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;color:#111827;">
    <div style="max-width:640px;margin:0 auto;background:#ffffff;border-radius:12px;overflow:hidden;border:1px solid #e5e7eb;">
      <div style="padding:20px 24px;background:#111827;color:#ffffff;">
        <h1 style="margin:0;font-size:18px;font-weight:600;">LifeSolver Assets Alert Digest</h1>
        <p style="margin:6px 0 0;font-size:13px;color:#d1d5db;">${digestAlerts.length} active alert(s) requiring attention</p>
      </div>
      <div style="padding:20px 24px;">
        <p style="margin:0 0 16px;font-size:14px;color:#374151;">Hi ${safeName}, here is your summary of upcoming warranty expirations, return deadlines, maintenance items, and safety alerts.</p>
        <table role="presentation" style="width:100%;border-collapse:collapse;border:1px solid #e5e7eb;border-radius:8px;">
          <thead>
            <tr style="background:#f9fafb;text-align:left;">
              <th style="padding:10px 16px;font-size:11px;text-transform:uppercase;color:#6b7280;border-bottom:1px solid #e5e7eb;">Severity</th>
              <th style="padding:10px 16px;font-size:11px;text-transform:uppercase;color:#6b7280;border-bottom:1px solid #e5e7eb;">Alert</th>
            </tr>
          </thead>
          <tbody>
            ${rowsHtml}
          </tbody>
        </table>
      </div>
      <div style="padding:14px 24px;background:#f9fafb;font-size:12px;color:#6b7280;border-top:1px solid #e5e7eb;">
        Sent from LifeSolver Assets on ${escapeHtml(todayIsoDate())}.
      </div>
    </div>
  </body>
</html>`;

  const text = [
    `LifeSolver Assets Alert Digest (${digestAlerts.length} active alerts)`,
    '',
    ...digestAlerts.map(
      (a) => `[${a.severity.toUpperCase()}] ${a.title} — ${a.message}${a.dueDate ? ` (Due: ${a.dueDate})` : ''}`
    )
  ].join('\n');

  const result = await sendEmail(
    {
      to: user.email,
      subject: `LifeSolver Assets Digest: ${digestAlerts.length} active alert${digestAlerts.length === 1 ? '' : 's'}`,
      html,
      text
    },
    c.env
  );

  return jsonOk(c, { result, alertCount: digestAlerts.length });
});

// ── 9. Expiring Read-Only Share Links ──────────────────
integrationsRoute.get('/shares', async (c) => {
  const tenantDb = getTenantDb(c);
  const rows = await tenantDb.raw
    .select({
      id: assetShareLinksTable.id,
      token: assetShareLinksTable.token,
      title: assetShareLinksTable.title,
      includeValues: assetShareLinksTable.includeValues,
      includeWarranties: assetShareLinksTable.includeWarranties,
      expiresAt: assetShareLinksTable.expiresAt,
      createdAt: assetShareLinksTable.createdAt
    })
    .from(assetShareLinksTable)
    .where(eq(assetShareLinksTable.userId, tenantDb.userId))
    .orderBy(desc(assetShareLinksTable.createdAt))
    .all();

  const nowMs = Date.now();
  return jsonOk(c, {
    shares: rows.map((row) => ({
      ...row,
      includeValues: Boolean(row.includeValues),
      includeWarranties: Boolean(row.includeWarranties),
      isExpired: Number.isFinite(Date.parse(row.expiresAt)) && Date.parse(row.expiresAt) < nowMs
    }))
  });
});

integrationsRoute.post('/shares', async (c) => {
  const tenantDb = getTenantDb(c);
  const schema = z.object({
    title: z.string().trim().min(1).max(120),
    includeValues: z.boolean().default(true),
    includeWarranties: z.boolean().default(true),
    expiresInDays: z.number().int().min(1).max(365).default(30)
  });
  const parsedBody = schema.safeParse(await c.req.json().catch(() => null));
  if (!parsedBody.success) {
    return jsonError(c, parsedBody.error.issues[0]?.message || 'Invalid share link payload', 'VALIDATION_ERROR', 400);
  }

  const { title, includeValues, includeWarranties, expiresInDays } = parsedBody.data;
  const id = crypto.randomUUID();
  const token = generateShareToken();
  const now = new Date();
  const expiresAt = new Date(now.getTime() + expiresInDays * 86_400_000).toISOString();

  const created = await tenantDb.insertOne(assetShareLinksTable, {
    id,
    token,
    title,
    includeValues: includeValues ? 1 : 0,
    includeWarranties: includeWarranties ? 1 : 0,
    expiresAt,
    createdAt: now.toISOString()
  });

  await logAssetAudit(tenantDb, {
    entityType: 'inventory',
    entityId: id,
    action: 'created',
    summary: `Created expiring share link "${title}" (${expiresInDays}d)`
  });

  return jsonOk(
    c,
    {
      share: {
        id: created.id,
        token: created.token,
        title: created.title,
        includeValues: Boolean(created.includeValues),
        includeWarranties: Boolean(created.includeWarranties),
        expiresAt: created.expiresAt,
        createdAt: created.createdAt,
        isExpired: false
      },
      sharePath: `/assets/shared/${token}`
    },
    201
  );
});

integrationsRoute.delete('/shares/:id', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const deleted = await tenantDb.deleteById(assetShareLinksTable, id);
  if (!deleted) {
    return jsonError(c, 'Share link not found', 'NOT_FOUND', 404);
  }

  await logAssetAudit(tenantDb, {
    entityType: 'inventory',
    entityId: id,
    action: 'deleted',
    summary: 'Revoked asset share link'
  });

  return jsonOk(c, { deleted: true });
});

// ── Two-Way Asset -> Finance Expense Entry ─────────────
integrationsRoute.post('/inventory/:id/create-finance-expense', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const item = await tenantDb.findById(inventoryTable, id);
  if (!item) return jsonError(c, 'Asset not found', 'NOT_FOUND', 404);
  if (item.financeEntryId) {
    return jsonError(c, 'This asset is already linked to a Finance entry.', 'CONFLICT', 409);
  }
  const amount = Number(item.cost ?? 0) * Math.max(1, Number(item.quantity ?? 1));
  if (!Number.isFinite(amount) || amount <= 0) {
    return jsonError(c, 'Set a purchase cost greater than 0 before logging to Finance.', 'VALIDATION_ERROR', 400);
  }

  const financeId = crypto.randomUUID();
  const dateStr = (item.purchaseDate || todayIsoDate()).slice(0, 10);
  const now = new Date().toISOString();

  await tenantDb.insertOne(financeTable, {
    id: financeId,
    type: 'expense',
    amount,
    category: 'Assets',
    payee: item.store || item.brand || item.itemName,
    description: `Asset purchase: ${item.itemName}${item.assetTag ? ` (${item.assetTag})` : ''}`,
    date: dateStr,
    createdAt: now
  });

  await tenantDb.updateById(inventoryTable, id, {
    financeEntryId: financeId,
    updatedAt: now
  });

  await logAssetAudit(tenantDb, {
    entityType: 'inventory',
    entityId: id,
    action: 'updated',
    summary: `Logged Finance expense (${amount}) for "${item.itemName}"`
  });

  return jsonOk(c, { financeEntryId: financeId, amount, date: dateStr }, 201);
});

// ── Warranty Expiry -> Planner Reminder Task ───────────
integrationsRoute.post('/warranties/:id/create-task', async (c) => {
  const tenantDb = getTenantDb(c);
  const id = c.req.param('id');
  const w = await tenantDb.findById(warrantiesTable, id);
  if (!w) return jsonError(c, 'Warranty not found', 'NOT_FOUND', 404);

  const linkedItem = w.inventoryId ? await tenantDb.findById(inventoryTable, w.inventoryId) : null;
  const label = linkedItem?.itemName || w.providerName;
  const daysLeft = daysUntil(w.expiryDate);
  const remindDate =
    daysLeft !== null && daysLeft > 30
      ? addDaysIso(w.expiryDate, -30)
      : addDaysIso(todayIsoDate(), 1);

  const taskId = crypto.randomUUID();
  const now = new Date().toISOString();
  const createdTask = await tenantDb.insertOne(tasksTable, {
    id: taskId,
    title: `Review warranty before expiry: ${label}`,
    description: `Provider: ${w.providerName}\nExpires: ${w.expiryDate}${w.policyNumber ? `\nPolicy #: ${w.policyNumber}` : ''}${w.claimUrl ? `\nClaim URL: ${w.claimUrl}` : ''}`,
    status: 'todo',
    priority: daysLeft !== null && daysLeft <= 14 ? 'high' : 'medium',
    dueDate: remindDate,
    contextType: 'asset_warranty',
    createdAt: now
  });

  await logAssetAudit(tenantDb, {
    entityType: 'warranty',
    entityId: id,
    action: 'created',
    summary: `Created Planner warranty reminder task for "${label}" (due ${remindDate})`
  });

  return jsonOk(c, { task: createdTask }, 201);
});
