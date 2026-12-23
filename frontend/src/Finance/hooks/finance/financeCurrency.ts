import { useCallback, useEffect, useState } from 'react';

// ── Currency Formatter ────────────────────────────────────────────
export function formatCurrency(amount: number, currency?: string): string {
  const resolvedCurrency = currency || getStoredFinanceCurrency();
  const numeric = typeof amount === 'number' && !isNaN(amount) ? amount : 0;
  
  if (resolvedCurrency === 'BDT') {
    return `৳${numeric.toLocaleString('en-US', { minimumFractionDigits: 0, maximumFractionDigits: 2 })}`;
  }
  if (resolvedCurrency === 'EUR') {
    return `€${numeric.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
  }
  if (resolvedCurrency === 'INR') {
    return `₹${numeric.toLocaleString('en-US', { minimumFractionDigits: 0, maximumFractionDigits: 2 })}`;
  }
  if (resolvedCurrency === 'GBP') {
    return `£${numeric.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
  }
  if (resolvedCurrency === 'CAD') {
    return `CA$${numeric.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
  }
  if (resolvedCurrency === 'AUD') {
    return `A$${numeric.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
  }
  if (resolvedCurrency === 'JPY') {
    return `¥${numeric.toLocaleString('en-US', { minimumFractionDigits: 0, maximumFractionDigits: 0 })}`;
  }
  if (resolvedCurrency === 'BTC') {
    return `₿${numeric.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 8 })}`;
  }
  if (resolvedCurrency === 'ETH') {
    return `Ξ${numeric.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 6 })}`;
  }

  return `$${numeric.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
}

// ── Persisted Finance Currency Preference ─────────────────────────
export type FinanceCurrency = 'BDT' | 'USD' | 'EUR' | 'INR' | 'GBP';

export const FINANCE_CURRENCY_STORAGE_KEY = 'lifesolver_finance_currency';

const FINANCE_CURRENCY_EVENT = 'lifesolver:currency-change';
const VALID_FINANCE_CURRENCIES: readonly FinanceCurrency[] = ['BDT', 'USD', 'EUR', 'INR', 'GBP'];

function isValidFinanceCurrency(value: unknown): value is FinanceCurrency {
  return typeof value === 'string' && (VALID_FINANCE_CURRENCIES as readonly string[]).includes(value);
}

export function getStoredFinanceCurrency(): FinanceCurrency {
  if (typeof window === 'undefined') return 'BDT';
  try {
    const saved = window.localStorage.getItem(FINANCE_CURRENCY_STORAGE_KEY);
    if (isValidFinanceCurrency(saved)) {
      return saved;
    }
  } catch {
    // Ignore storage access errors in restricted environments
  }
  return 'BDT';
}

export function setStoredFinanceCurrency(curr: FinanceCurrency): void {
  if (typeof window === 'undefined') return;
  try {
    window.localStorage.setItem(FINANCE_CURRENCY_STORAGE_KEY, curr);
  } catch {
    // Ignore storage access errors in restricted environments
  }
  window.dispatchEvent(new CustomEvent<FinanceCurrency>(FINANCE_CURRENCY_EVENT, { detail: curr }));
}

export function useFinanceCurrency(): [FinanceCurrency, (curr: FinanceCurrency) => void] {
  const [currency, setCurrencyState] = useState<FinanceCurrency>(() => getStoredFinanceCurrency());

  useEffect(() => {
    if (typeof window === 'undefined') return;

    const handleCurrencyChange = (event: Event) => {
      const customEvent = event as CustomEvent<FinanceCurrency>;
      if (isValidFinanceCurrency(customEvent.detail)) {
        setCurrencyState(customEvent.detail);
      } else {
        setCurrencyState(getStoredFinanceCurrency());
      }
    };

    const handleStorage = (event: StorageEvent) => {
      if (event.key === FINANCE_CURRENCY_STORAGE_KEY) {
        setCurrencyState(getStoredFinanceCurrency());
      }
    };

    window.addEventListener(FINANCE_CURRENCY_EVENT, handleCurrencyChange);
    window.addEventListener('storage', handleStorage);
    return () => {
      window.removeEventListener(FINANCE_CURRENCY_EVENT, handleCurrencyChange);
      window.removeEventListener('storage', handleStorage);
    };
  }, []);

  const updateCurrency = useCallback((curr: FinanceCurrency) => {
    setCurrencyState(curr);
    setStoredFinanceCurrency(curr);
  }, []);

  return [currency, updateCurrency];
}

// ── Financial Accounts Queries & Mutations ────────────────────────
