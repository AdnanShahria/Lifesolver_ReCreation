export interface AccountVisualMeta {
  customIconDataUrl?: string | null;
  customCardImageDataUrl?: string | null;
}

export interface BudgetExtendedMeta {
  durationDays?: number;
  startDate?: string;
  endDate?: string;
  warningThreshold?: number;
  rollover?: boolean;
  notes?: string;
}

export interface BillMonthlyPayment {
  id: string;
  monthKey: string; // e.g. '2026-12'
  monthLabel: string; // e.g. 'Dec 2026'
  paidDate: string; // YYYY-MM-DD
  amountPaid: number;
  discountApplied?: number;
  note?: string;
}

export interface BillPriceRevision {
  date: string;
  amount: number;
  note?: string;
}

export interface BillExtendedMeta {
  accountId?: string;
  accountName?: string;
  accountColor?: string;
  reminderDays?: number;
  notes?: string;
  // Advanced Deal / Subscription Tracking
  startedAt?: string; // YYYY-MM-DD
  durationMonths?: number; // total planned months (e.g. 12)
  baseAmount?: number; // original list price before discount
  discountAmount?: number; // discount saved per cycle
  priceHistory?: BillPriceRevision[];
  monthlyPayments?: BillMonthlyPayment[];
}

export interface LoanExtendedMeta {
  installmentSchedule?: 'one_time' | 'weekly' | 'monthly';
  accountId?: string;
  accountName?: string;
  priority?: 'normal' | 'urgent';
}

const ACCOUNT_META_KEY = 'lifesolver_finance_account_visual_meta_v1';
const BUDGET_META_KEY = 'lifesolver_finance_budget_meta_v1';
const BILL_META_KEY = 'lifesolver_finance_bill_meta_v1';
const LOAN_META_KEY = 'lifesolver_finance_loan_meta_v1';

function readStore<T>(key: string): Record<string, T> {
  if (typeof window === 'undefined') return {};
  try {
    const raw = window.localStorage.getItem(key);
    return raw ? (JSON.parse(raw) as Record<string, T>) : {};
  } catch {
    return {};
  }
}

function writeStore<T>(key: string, data: Record<string, T>) {
  if (typeof window === 'undefined') return;
  try {
    window.localStorage.setItem(key, JSON.stringify(data));
  } catch {
    // Ignore storage quota issues silently
  }
}

export function getAccountVisualMeta(accountId: string): AccountVisualMeta {
  return readStore<AccountVisualMeta>(ACCOUNT_META_KEY)[accountId] ?? {};
}

export function saveAccountVisualMeta(accountId: string, meta: AccountVisualMeta) {
  const store = readStore<AccountVisualMeta>(ACCOUNT_META_KEY);
  store[accountId] = { ...store[accountId], ...meta };
  writeStore(ACCOUNT_META_KEY, store);
  if (typeof window !== 'undefined') {
    window.dispatchEvent(new CustomEvent('lifesolver-finance-meta-updated'));
  }
}

export function getBudgetExtendedMeta(idOrName: string): BudgetExtendedMeta {
  const store = readStore<BudgetExtendedMeta>(BUDGET_META_KEY);
  return store[idOrName] ?? store[idOrName.toLowerCase().trim()] ?? {};
}

export function saveBudgetExtendedMeta(idOrName: string, meta: BudgetExtendedMeta) {
  const store = readStore<BudgetExtendedMeta>(BUDGET_META_KEY);
  store[idOrName.toLowerCase().trim()] = meta;
  writeStore(BUDGET_META_KEY, store);
}

export function getBillExtendedMeta(idOrName: string): BillExtendedMeta {
  const store = readStore<BillExtendedMeta>(BILL_META_KEY);
  return store[idOrName] ?? store[idOrName.toLowerCase().trim()] ?? {};
}

export function saveBillExtendedMeta(idOrName: string, meta: BillExtendedMeta) {
  const store = readStore<BillExtendedMeta>(BILL_META_KEY);
  const key = idOrName.toLowerCase().trim();
  store[key] = { ...store[key], ...meta };
  writeStore(BILL_META_KEY, store);
  if (typeof window !== 'undefined') {
    window.dispatchEvent(new CustomEvent('lifesolver-finance-meta-updated'));
  }
}

export function getLoanExtendedMeta(idOrPerson: string): LoanExtendedMeta {
  const store = readStore<LoanExtendedMeta>(LOAN_META_KEY);
  return store[idOrPerson] ?? store[idOrPerson.toLowerCase().trim()] ?? {};
}

export function saveLoanExtendedMeta(idOrPerson: string, meta: LoanExtendedMeta) {
  const store = readStore<LoanExtendedMeta>(LOAN_META_KEY);
  store[idOrPerson.toLowerCase().trim()] = meta;
  writeStore(LOAN_META_KEY, store);
}

/**
 * Compresses an uploaded image file to a lightweight Data URL for local card/icon persistence.
 */
export function compressImageToDataUrl(
  file: File,
  maxWidth = 640,
  maxHeight = 360,
  quality = 0.82
): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onerror = () => reject(new Error('Could not read file'));
    reader.onload = () => {
      const result = String(reader.result || '');
      if (!result) {
        reject(new Error('Empty image data'));
        return;
      }

      // Preserve SVG or small icons directly
      if (file.type === 'image/svg+xml' || file.size < 45 * 1024) {
        resolve(result);
        return;
      }

      const img = new Image();
      img.onerror = () => resolve(result);
      img.onload = () => {
        const scale = Math.min(1, maxWidth / img.width, maxHeight / img.height);
        const width = Math.max(1, Math.round(img.width * scale));
        const height = Math.max(1, Math.round(img.height * scale));
        const canvas = document.createElement('canvas');
        canvas.width = width;
        canvas.height = height;
        const ctx = canvas.getContext('2d');
        if (!ctx) {
          resolve(result);
          return;
        }
        ctx.drawImage(img, 0, 0, width, height);
        const mime = file.type === 'image/png' ? 'image/png' : 'image/jpeg';
        resolve(canvas.toDataURL(mime, quality));
      };
      img.src = result;
    };
    reader.readAsDataURL(file);
  });
}
