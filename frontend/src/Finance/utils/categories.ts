import { useEffect, useMemo, useState } from 'react';
import {
  BookOpen,
  Briefcase,
  Car,
  Coffee,
  DollarSign,
  Dumbbell,
  Gamepad2,
  Gift,
  Heart,
  HeartHandshake,
  Home,
  Music,
  Plane,
  ShoppingBag,
  Stethoscope,
  Tag,
  TrendingUp,
  Tv,
  Utensils,
  Zap,
} from 'lucide-react';
import type React from 'react';

export const DEFAULT_CATEGORIES = [
  'Shopping',
  'Food & Dining',
  'Snacks & Coffee',
  'Beauty & Health',
  'Pets',
  'Home & Rent',
  'Utilities & Bills',
  'Subscriptions & Software',
  'Travel & Transport',
  'Entertainment',
  'Investments',
  'Salary / Wages',
  'Freelance / Client',
  'Gift',
  'Donate & Charity',
  'Miscellaneous',
] as const;

export const CATEGORY_ICON_MAP: Record<string, React.ComponentType<{ className?: string }>> = {
  Tag,
  ShoppingBag,
  Utensils,
  Coffee,
  Heart,
  TrendingUp,
  Gift,
  HeartHandshake,
  Home,
  Tv,
  Zap,
  Plane,
  Briefcase,
  DollarSign,
  BookOpen,
  Car,
  Stethoscope,
  Gamepad2,
  Music,
  Dumbbell,
};

export const CATEGORY_ICON_KEYS = Object.keys(CATEGORY_ICON_MAP);

export const CATEGORY_COLOR_PRESETS = [
  { name: 'Rose', hex: '#f43f5e' },
  { name: 'Orange', hex: '#f97316' },
  { name: 'Amber', hex: '#f59e0b' },
  { name: 'Emerald', hex: '#10b981' },
  { name: 'Teal', hex: '#14b8a6' },
  { name: 'Cyan', hex: '#06b6d4' },
  { name: 'Blue', hex: '#3b82f6' },
  { name: 'Indigo', hex: '#6366f1' },
  { name: 'Violet', hex: '#8b5cf6' },
  { name: 'Pink', hex: '#ec4899' },
] as const;

export interface StoredCategoryRecord {
  name: string;
  color?: string;
  iconKey?: string;
  isCustom?: boolean;
  hidden?: boolean;
}

export interface FinanceCategoryItem {
  name: string;
  color?: string;
  iconKey?: string;
  isCustom: boolean;
}

const CATEGORIES_STORAGE_KEY = 'lifesolver_finance_categories_v1';
const CATEGORIES_UPDATED_EVENT = 'lifesolver-finance-categories-updated';

function readCategoryStore(): Record<string, StoredCategoryRecord> {
  if (typeof window === 'undefined') return {};
  try {
    const raw = window.localStorage.getItem(CATEGORIES_STORAGE_KEY);
    return raw ? (JSON.parse(raw) as Record<string, StoredCategoryRecord>) : {};
  } catch {
    return {};
  }
}

function writeCategoryStore(store: Record<string, StoredCategoryRecord>) {
  if (typeof window === 'undefined') return;
  try {
    window.localStorage.setItem(CATEGORIES_STORAGE_KEY, JSON.stringify(store));
  } catch {
    // Ignore storage quota issues
  }
  window.dispatchEvent(new CustomEvent(CATEGORIES_UPDATED_EVENT));
}

function normalizeKey(name: string): string {
  return name.trim().toLowerCase();
}

export function getCategoryCustomOverride(categoryName: string): StoredCategoryRecord | null {
  if (!categoryName) return null;
  const store = readCategoryStore();
  const key = normalizeKey(categoryName);
  return store[key] ?? null;
}

export function getStoredCategories(extraNames: string[] = []): FinanceCategoryItem[] {
  const store = readCategoryStore();
  const seen = new Set<string>();
  const result: FinanceCategoryItem[] = [];

  // 1. Custom categories first (created by user)
  for (const record of Object.values(store)) {
    if (!record || record.hidden || !record.name?.trim()) continue;
    const key = normalizeKey(record.name);
    if (seen.has(key)) continue;
    if (record.isCustom) {
      seen.add(key);
      result.push({
        name: record.name.trim(),
        color: record.color,
        iconKey: record.iconKey,
        isCustom: true,
      });
    }
  }

  // 2. Built-in default categories (unless hidden or renamed away)
  for (const defName of DEFAULT_CATEGORIES) {
    const key = normalizeKey(defName);
    if (seen.has(key)) continue;
    const override = store[key];
    if (override?.hidden) continue;
    seen.add(key);
    result.push({
      name: override?.name?.trim() || defName,
      color: override?.color,
      iconKey: override?.iconKey,
      isCustom: false,
    });
  }

  // 3. Any extra category names discovered from historical transactions/bills/budgets
  for (const extra of extraNames) {
    const trimmed = (extra || '').trim();
    if (!trimmed) continue;
    const key = normalizeKey(trimmed);
    if (seen.has(key)) continue;
    const override = store[key];
    if (override?.hidden) continue;
    seen.add(key);
    result.push({
      name: trimmed,
      color: override?.color,
      iconKey: override?.iconKey,
      isCustom: true,
    });
  }

  return result;
}

export function createCategoryMeta(input: {
  name: string;
  color?: string;
  iconKey?: string;
}): void {
  const trimmed = input.name.trim();
  if (!trimmed) return;
  const store = readCategoryStore();
  const key = normalizeKey(trimmed);
  const isDefault = DEFAULT_CATEGORIES.some((d) => normalizeKey(d) === key);

  store[key] = {
    name: trimmed,
    color: input.color,
    iconKey: input.iconKey,
    isCustom: !isDefault,
    hidden: false,
  };
  writeCategoryStore(store);
}

export function updateCategoryMeta(
  oldName: string,
  updates: { name: string; color?: string; iconKey?: string }
): void {
  const trimmedNew = updates.name.trim();
  if (!trimmedNew) return;
  const store = readCategoryStore();
  const oldKey = normalizeKey(oldName);
  const newKey = normalizeKey(trimmedNew);
  const existingOld = store[oldKey];
  const wasDefault = DEFAULT_CATEGORIES.some((d) => normalizeKey(d) === oldKey);

  if (oldKey !== newKey) {
    if (wasDefault) {
      store[oldKey] = {
        name: oldName,
        isCustom: false,
        hidden: true,
      };
    } else {
      delete store[oldKey];
    }
  }

  store[newKey] = {
    name: trimmedNew,
    color: updates.color ?? existingOld?.color,
    iconKey: updates.iconKey ?? existingOld?.iconKey,
    isCustom: oldKey === newKey ? (existingOld?.isCustom ?? !wasDefault) : true,
    hidden: false,
  };

  writeCategoryStore(store);
}

export function deleteCategoryMeta(name: string): void {
  const store = readCategoryStore();
  const key = normalizeKey(name);
  const isDefault = DEFAULT_CATEGORIES.some((d) => normalizeKey(d) === key);

  if (isDefault) {
    store[key] = { name, isCustom: false, hidden: true };
  } else {
    delete store[key];
  }
  writeCategoryStore(store);
}

export function useFinanceCategories(extraNames: string[] = []): FinanceCategoryItem[] {
  const [version, setVersion] = useState(0);

  useEffect(() => {
    const onUpdated = () => setVersion((v) => v + 1);
    window.addEventListener(CATEGORIES_UPDATED_EVENT, onUpdated);
    window.addEventListener('storage', onUpdated);
    return () => {
      window.removeEventListener(CATEGORIES_UPDATED_EVENT, onUpdated);
      window.removeEventListener('storage', onUpdated);
    };
  }, []);

  const extraKey = extraNames.join('|');
  return useMemo(
    () => getStoredCategories(extraNames),
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [version, extraKey]
  );
}
