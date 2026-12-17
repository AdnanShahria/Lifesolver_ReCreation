import type { Env } from '../types';

export interface PendingRegistration {
  name: string;
  email: string;
  passwordHash: string;
  passwordSalt: string;
  createdAt: string;
}

const PENDING_TTL_SECONDS = 900; // 15 minutes
const memoryPendingStore = new Map<
  string,
  { data: PendingRegistration; expiresAt: number }
>();

function pendingKey(email: string): string {
  return `auth:pending_reg:${email.trim().toLowerCase()}`;
}

export async function savePendingRegistration(
  env: Env,
  data: PendingRegistration,
): Promise<void> {
  const key = pendingKey(data.email);
  if (env.KV) {
    await env.KV.put(key, JSON.stringify(data), {
      expirationTtl: PENDING_TTL_SECONDS,
    });
    return;
  }

  memoryPendingStore.set(key, {
    data,
    expiresAt: Date.now() + PENDING_TTL_SECONDS * 1000,
  });
}

export async function getPendingRegistration(
  env: Env,
  email: string,
): Promise<PendingRegistration | null> {
  const key = pendingKey(email);
  if (env.KV) {
    const raw = await env.KV.get(key);
    if (!raw) return null;
    try {
      const parsed = JSON.parse(raw) as Partial<PendingRegistration>;
      if (
        typeof parsed.name === 'string' &&
        typeof parsed.email === 'string' &&
        typeof parsed.passwordHash === 'string' &&
        typeof parsed.passwordSalt === 'string'
      ) {
        return {
          name: parsed.name,
          email: parsed.email,
          passwordHash: parsed.passwordHash,
          passwordSalt: parsed.passwordSalt,
          createdAt:
            typeof parsed.createdAt === 'string'
              ? parsed.createdAt
              : new Date().toISOString(),
        };
      }
      return null;
    } catch {
      return null;
    }
  }

  const entry = memoryPendingStore.get(key);
  if (!entry) return null;
  if (entry.expiresAt < Date.now()) {
    memoryPendingStore.delete(key);
    return null;
  }
  return entry.data;
}

export async function deletePendingRegistration(
  env: Env,
  email: string,
): Promise<void> {
  const key = pendingKey(email);
  if (env.KV) {
    await env.KV.delete(key);
    return;
  }
  memoryPendingStore.delete(key);
}

export function buildDefaultUserRecords(userId: string) {
  const settingId = `set_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
  const subId = `sub_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;

  return {
    defaultSettings: {
      id: settingId,
      userId,
      theme: 'dark',
      currency: 'BDT',
      language: 'en',
      notificationsEnabled: 1,
      monthlyBudget: 0,
      dockShortcuts: JSON.stringify(['planner', 'mind', 'finance', 'health']),
    },
    defaultSubscription: {
      id: subId,
      userId,
      planId: 'free',
      status: 'active',
    },
  };
}
