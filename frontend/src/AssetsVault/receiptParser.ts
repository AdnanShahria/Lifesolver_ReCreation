/**
 * 100% Free, Zero-API, Client-Side Receipt / Invoice Text Parser
 * Runs instantly inside the user's browser — works completely offline with no external calls.
 * Supports Bangladeshi & international receipts (Star Tech, Ryans, Daraz, Pickaboo, Amazon, etc.).
 */

export interface ParsedReceiptData {
  itemName?: string;
  brand?: string;
  modelNumber?: string;
  serialNumber?: string;
  store?: string;
  cost?: number;
  currency?: 'BDT' | 'USD' | 'EUR' | 'INR' | 'GBP';
  purchaseDate?: string; // YYYY-MM-DD
  warrantyExpiry?: string; // YYYY-MM-DD
  returnWindowDays?: number;
  category?: string;
  matchedFields: string[];
}

const KNOWN_STORES = [
  'Star Tech',
  'Ryans Computers',
  'Ryans',
  'Daraz',
  'Pickaboo',
  'Chaldal',
  'TechLand',
  'Tech Land',
  'Skyland',
  'Gadget & Gear',
  'Gadget and Gear',
  'Apple Store',
  'Apple',
  'Amazon',
  'Best Buy',
  'Walmart',
  'Target',
  'Walton',
  'Rangs',
  'Transcom',
  'Bata',
  'Apex',
  'Aarong',
  'Shwapno',
  'Unimart',
  'Otobi',
  'Hatil',
];

const KNOWN_BRANDS = [
  'Apple',
  'Samsung',
  'Sony',
  'Logitech',
  'Razer',
  'SteelSeries',
  'HyperX',
  'Corsair',
  'Asus',
  'ASUS',
  'Acer',
  'Lenovo',
  'HP',
  'Dell',
  'MSI',
  'Gigabyte',
  'Xiaomi',
  'Redmi',
  'Realme',
  'OnePlus',
  'Oppo',
  'Vivo',
  'Google',
  'Pixel',
  'Anker',
  'Baseus',
  'Ugreen',
  'JBL',
  'Bose',
  'Sennheiser',
  'Edifier',
  'Canon',
  'Nikon',
  'LG',
  'Walton',
  'Singer',
  'Philips',
  'Panasonic',
  'Sharp',
  'Whirlpool',
  'Nike',
  'Adidas',
  'Casio',
  'TP-Link',
  'D-Link',
  'MikroTik',
  'WD',
  'Seagate',
  'Kingston',
  'Keychron',
  'A4Tech',
  'Fantech',
  'Havit',
  'Redragon',
  'Rapoo',
];

const CATEGORY_KEYWORDS: Array<{ category: string; pattern: RegExp }> = [
  {
    category: 'Appliances',
    pattern:
      /\b(fridge|refrigerator|freezer|ac|air\s*conditioner|washing\s*machine|microwave|oven|blender|rice\s*cooker|kettle|iron|fan|geyser|heater|water\s*purifier|vacuum|toaster|induction)\b/i,
  },
  {
    category: 'Photography & Audio',
    pattern:
      /\b(camera|lens|dslr|mirrorless|gopro|tripod|gimbal|microphone|mic|speaker|headphone|headset|earbud|earphone|airpods|soundbar|amp|mixer)\b/i,
  },
  {
    category: 'Furniture',
    pattern: /\b(chair|table|desk|sofa|bed|mattress|wardrobe|almirah|shelf|bookshelf|cabinet|dining)\b/i,
  },
  {
    category: 'Vehicles',
    pattern: /\b(bike|motorcycle|scooter|bicycle|car|helmet|tyre|tire|battery)\b/i,
  },
  {
    category: 'Tools',
    pattern: /\b(drill|screwdriver|wrench|hammer|saw|multimeter|soldering|toolbox|toolkit)\b/i,
  },
  {
    category: 'Jewelry & Valuables',
    pattern: /\b(gold|silver|diamond|ring|necklace|bracelet|watch|rolex|casio|seiko)\b/i,
  },
  {
    category: 'Health & Fitness',
    pattern: /\b(treadmill|dumbbell|yoga|gym|bp\s*monitor|oximeter|thermometer|massager)\b/i,
  },
  {
    category: 'Electronics',
    pattern:
      /\b(laptop|macbook|notebook|desktop|pc|monitor|keyboard|mouse|mousepad|phone|iphone|smartphone|tablet|ipad|router|ssd|hdd|ram|gpu|graphics|processor|cpu|motherboard|psu|power\s*supply|ups|charger|adapter|cable|hub|pendrive|usb|smartwatch|printer|scanner|tv|television|projector)\b/i,
  },
];

const MONTHS: Record<string, string> = {
  jan: '01',
  january: '01',
  feb: '02',
  february: '02',
  mar: '03',
  march: '03',
  apr: '04',
  april: '04',
  may: '05',
  jun: '06',
  june: '06',
  jul: '07',
  july: '07',
  aug: '08',
  august: '08',
  sep: '09',
  sept: '09',
  september: '09',
  oct: '10',
  october: '10',
  nov: '11',
  november: '11',
  dec: '12',
  december: '12',
};

function toBnDigitsAscii(str: string): string {
  const bn = '০১২৩৪৫৬৭৮৯';
  return str.replace(/[০-৯]/g, (d) => String(bn.indexOf(d)));
}

function addMonthsToDate(isoDate: string, months: number): string {
  const [y, m, d] = isoDate.split('-').map(Number);
  const dt = new Date(y, m - 1 + months, d);
  const yy = dt.getFullYear();
  const mm = String(dt.getMonth() + 1).padStart(2, '0');
  const dd = String(dt.getDate()).padStart(2, '0');
  return `${yy}-${mm}-${dd}`;
}

function addDaysToDate(isoDate: string, days: number): string {
  const [y, m, d] = isoDate.split('-').map(Number);
  const dt = new Date(y, m - 1, d + days);
  const yy = dt.getFullYear();
  const mm = String(dt.getMonth() + 1).padStart(2, '0');
  const dd = String(dt.getDate()).padStart(2, '0');
  return `${yy}-${mm}-${dd}`;
}

function cleanNumber(raw: string): number | undefined {
  const cleaned = raw.replace(/,/g, '').trim();
  const num = Number(cleaned);
  return Number.isFinite(num) && num > 0 ? num : undefined;
}

function extractCurrency(text: string): ParsedReceiptData['currency'] | undefined {
  if (/৳|\b(bdt|tk|taka)\b/i.test(text)) return 'BDT';
  if (/€|\beur\b/i.test(text)) return 'EUR';
  if (/£|\bgbp\b/i.test(text)) return 'GBP';
  if (/₹|\binr\b/i.test(text)) return 'INR';
  if (/\$|\busd\b/i.test(text)) return 'USD';
  return undefined;
}

function extractDate(text: string): string | undefined {
  // 1) YYYY-MM-DD or YYYY/MM/DD
  const iso = text.match(/\b(20\d{2})[-/.](\d{1,2})[-/.](\d{1,2})\b/);
  if (iso) {
    const [, y, m, d] = iso;
    const mm = Number(m);
    const dd = Number(d);
    if (mm >= 1 && mm <= 12 && dd >= 1 && dd <= 31) {
      return `${y}-${String(mm).padStart(2, '0')}-${String(dd).padStart(2, '0')}`;
    }
  }

  // 2) DD/MM/YYYY or DD-MM-YYYY
  const dmy = text.match(/\b(\d{1,2})[-/.](\d{1,2})[-/.](20\d{2})\b/);
  if (dmy) {
    const [, d, m, y] = dmy;
    let dd = Number(d);
    let mm = Number(m);
    if (mm > 12 && dd <= 12) {
      const tmp = dd;
      dd = mm;
      mm = tmp;
    }
    if (mm >= 1 && mm <= 12 && dd >= 1 && dd <= 31) {
      return `${y}-${String(mm).padStart(2, '0')}-${String(dd).padStart(2, '0')}`;
    }
  }

  // 3) 12 Jan 2026 / 12 January, 2026
  const dMonY = text.match(/\b(\d{1,2})\s+([A-Za-z]{3,9}),?\s+(20\d{2})\b/);
  if (dMonY) {
    const mm = MONTHS[dMonY[2].toLowerCase()];
    if (mm) {
      return `${dMonY[3]}-${mm}-${String(Number(dMonY[1])).padStart(2, '0')}`;
    }
  }

  // 4) Jan 12, 2026
  const monDY = text.match(/\b([A-Za-z]{3,9})\s+(\d{1,2}),?\s+(20\d{2})\b/);
  if (monDY) {
    const mm = MONTHS[monDY[1].toLowerCase()];
    if (mm) {
      return `${monDY[3]}-${mm}-${String(Number(monDY[2])).padStart(2, '0')}`;
    }
  }

  return undefined;
}

function extractPrice(lines: string[], fullText: string): number | undefined {
  // Priority 1: explicit total lines (grand total, net payable, total amount, total)
  const totalRegex =
    /(?:grand\s*total|net\s*payable|total\s*payable|total\s*amount|amount\s*paid|paid|total|price|cost|subtotal)\s*[:=\-]?\s*(?:৳|tk\.?|bdt|\$|usd|€|£|₹)?\s*([\d,]+(?:\.\d{1,2})?)/i;
  for (let i = lines.length - 1; i >= 0; i--) {
    const m = lines[i].match(totalRegex);
    if (m) {
      const val = cleanNumber(m[1]);
      if (val && val < 50_000_000) return val;
    }
  }

  // Priority 2: any currency-prefixed or suffixed amount
  const currPatterns = [
    /(?:৳|tk\.?|bdt|\$|usd|€|£|₹)\s*([\d,]+(?:\.\d{1,2})?)/gi,
    /([\d,]+(?:\.\d{1,2})?)\s*(?:৳|tk\.?|taka|bdt|usd|\$|eur|gbp|inr)/gi,
  ];
  const candidates: number[] = [];
  for (const re of currPatterns) {
    let m: RegExpExecArray | null;
    while ((m = re.exec(fullText)) !== null) {
      const val = cleanNumber(m[1]);
      if (val && val < 50_000_000) candidates.push(val);
    }
  }
  if (candidates.length > 0) {
    return Math.max(...candidates);
  }

  return undefined;
}

function extractStore(lines: string[], fullText: string): string | undefined {
  for (const store of KNOWN_STORES) {
    const escaped = store.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    if (new RegExp(`\\b${escaped}\\b`, 'i').test(fullText)) {
      return store;
    }
  }
  const labeled = fullText.match(/(?:store|shop|vendor|seller|from)\s*[:\-]\s*([^\n]{2,45})/i);
  if (labeled) return labeled[1].trim();

  // Check first line if it looks like a short shop name
  if (lines.length > 0) {
    const first = lines[0].trim();
    if (first.length >= 3 && first.length <= 36 && !/\d{4}/.test(first) && !/invoice|receipt|bill|order/i.test(first)) {
      return first;
    }
  }
  return undefined;
}

function extractSerial(fullText: string): string | undefined {
  const m = fullText.match(
    /(?:serial(?:\s*(?:no|number|#))?|s\/n|sn|imei(?:\s*1)?)\s*[:#\-]?\s*([A-Z0-9\-]{5,28})/i
  );
  if (m && !/^(number|invoice|date|total)$/i.test(m[1])) {
    return m[1].trim();
  }
  return undefined;
}

function extractModel(fullText: string): string | undefined {
  const m = fullText.match(/(?:model(?:\s*(?:no|number|#))?|sku|part\s*(?:no|#))\s*[:#\-]?\s*([A-Z0-9\-_/]{3,24})/i);
  return m ? m[1].trim() : undefined;
}

function extractItemName(lines: string[], store?: string): string | undefined {
  // Priority 1: explicitly labeled item/product
  for (const line of lines) {
    const m = line.match(/(?:item|product|description|name)\s*[:\-]\s*(.+)/i);
    if (m && m[1].trim().length >= 2) {
      return m[1].replace(/\s*(?:৳|tk\.?|bdt|\$|usd)\s*[\d,]+.*$/i, '').trim().slice(0, 120);
    }
  }

  // Priority 2: pick the best non-noise line
  const noisePattern =
    /^(invoice|receipt|order\s*(?:id|no|#)|bill|tax|vat|gst|date|time|phone|tel|mobile|email|address|thank|subtotal|sub\s*total|total|grand\s*total|discount|shipping|delivery|payment|cash|card|bkash|nagad|rocket|paid|change|serial|s\/n|imei|warranty|return|store|shop|qty|price|amount|sl|no\.|www\.|http)/i;

  for (const raw of lines) {
    const line = raw.trim();
    if (line.length < 3 || line.length > 100) continue;
    if (store && line.toLowerCase() === store.toLowerCase()) continue;
    if (noisePattern.test(line)) continue;
    if (/^[\d\s,.\-+/:()]+$/.test(line)) continue;
    // Strip trailing price tokens like " - 1670 Tk"
    const cleaned = line
      .replace(/\s*[-–|]?\s*(?:৳|tk\.?|bdt|\$|usd|€|£|₹)\s*[\d,]+(?:\.\d{1,2})?\s*$/i, '')
      .replace(/\s+\d+\s*[x×]\s*[\d,]+\s*$/i, '')
      .replace(/^\d+[.)]\s+/, '')
      .trim();
    if (cleaned.length >= 2) return cleaned.slice(0, 120);
  }
  return undefined;
}

/**
 * Pure client-side receipt parser. Instant, free, zero network calls.
 */
export function parseReceiptTextLocally(rawInput: string): ParsedReceiptData {
  const normalized = toBnDigitsAscii(rawInput).replace(/\r\n/g, '\n');
  const lines = normalized
    .split('\n')
    .map((l) => l.trim())
    .filter(Boolean);

  const result: ParsedReceiptData = { matchedFields: [] };
  if (lines.length === 0) return result;

  const currency = extractCurrency(normalized);
  if (currency) {
    result.currency = currency;
    result.matchedFields.push('Currency');
  }

  const purchaseDate = extractDate(normalized);
  if (purchaseDate) {
    result.purchaseDate = purchaseDate;
    result.matchedFields.push('Date');
  }

  const cost = extractPrice(lines, normalized);
  if (cost != null) {
    result.cost = cost;
    result.matchedFields.push('Price');
  }

  const store = extractStore(lines, normalized);
  if (store) {
    result.store = store;
    result.matchedFields.push('Store');
  }

  const itemName = extractItemName(lines, store);
  if (itemName) {
    result.itemName = itemName;
    result.matchedFields.push('Item Name');
  }

  const serialNumber = extractSerial(normalized);
  if (serialNumber) {
    result.serialNumber = serialNumber;
    result.matchedFields.push('Serial #');
  }

  const modelNumber = extractModel(normalized);
  if (modelNumber) {
    result.modelNumber = modelNumber;
    result.matchedFields.push('Model #');
  }

  // Brand detection
  for (const brand of KNOWN_BRANDS) {
    if (new RegExp(`\\b${brand}\\b`, 'i').test(normalized)) {
      result.brand = brand;
      result.matchedFields.push('Brand');
      break;
    }
  }

  // Warranty duration extraction -> auto compute warrantyExpiry
  const baseDate = purchaseDate || new Date().toISOString().slice(0, 10);
  const wYear = normalized.match(/(\d+)\s*(?:-\s*)?(?:year|yr)s?\s*(?:warranty|guarantee)/i) ||
    normalized.match(/(?:warranty|guarantee)\s*[:\-]?\s*(\d+)\s*(?:-\s*)?(?:year|yr)s?/i);
  const wMonth = normalized.match(/(\d+)\s*(?:-\s*)?(?:month|mo)s?\s*(?:warranty|guarantee)/i) ||
    normalized.match(/(?:warranty|guarantee)\s*[:\-]?\s*(\d+)\s*(?:-\s*)?(?:month|mo)s?/i);
  const wDay = normalized.match(/(\d+)\s*(?:-\s*)?days?\s*(?:warranty|guarantee)/i) ||
    normalized.match(/(?:warranty|guarantee)\s*[:\-]?\s*(\d+)\s*(?:-\s*)?days?/i);

  if (wYear) {
    result.warrantyExpiry = addMonthsToDate(baseDate, Number(wYear[1]) * 12);
    result.matchedFields.push('Warranty');
  } else if (wMonth) {
    result.warrantyExpiry = addMonthsToDate(baseDate, Number(wMonth[1]));
    result.matchedFields.push('Warranty');
  } else if (wDay) {
    result.warrantyExpiry = addDaysToDate(baseDate, Number(wDay[1]));
    result.matchedFields.push('Warranty');
  }

  // Return window extraction
  const ret = normalized.match(/(\d+)\s*(?:-\s*)?days?\s*(?:return|replacement|exchange)/i) ||
    normalized.match(/(?:return|replacement)\s*(?:window|policy)?\s*[:\-]?\s*(\d+)\s*days?/i);
  if (ret) {
    const days = Number(ret[1]);
    if (days >= 1 && days <= 365) {
      result.returnWindowDays = days;
      result.matchedFields.push('Return Days');
    }
  }

  // Category detection
  for (const entry of CATEGORY_KEYWORDS) {
    if (entry.pattern.test(normalized)) {
      result.category = entry.category;
      result.matchedFields.push('Category');
      break;
    }
  }

  return result;
}
