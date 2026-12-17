/**
 * Integration test for strict OTP-before-account-creation across Hono authRouter.
 * Exercises real Drizzle queries against an in-memory SQLite D1 shim + KV store.
 */
import { Database } from 'bun:sqlite';
import { authRouter, verifyUserToken } from '../backend/src/Auth';
import type { Env } from '../backend/src/types';

function createD1Shim(sqlite: Database) {
  const makeStatement = (sql: string, boundParams: unknown[] = []) => {
    const query = sqlite.query(sql);
    return {
      bind(...params: unknown[]) {
        return makeStatement(sql, params);
      },
      async first<T = Record<string, unknown>>(colName?: string): Promise<T | null> {
        const row = query.get(...(boundParams as any[])) as Record<string, unknown> | null | undefined;
        if (!row) return null;
        if (colName) return (row[colName] as T) ?? null;
        return row as T;
      },
      async all<T = Record<string, unknown>>() {
        const results = query.all(...(boundParams as any[])) as T[];
        return { success: true, results, meta: {} };
      },
      async raw<T = unknown[]>() {
        return query.values(...(boundParams as any[])) as T[];
      },
      async run() {
        const info = query.run(...(boundParams as any[]));
        return { success: true, results: [], meta: { changes: info.changes } };
      },
      _execSync() {
        return query.run(...(boundParams as any[]));
      },
    };
  };

  return {
    prepare(sql: string) {
      return makeStatement(sql);
    },
    async batch(statements: Array<ReturnType<typeof makeStatement>>) {
      const tx = sqlite.transaction(() => {
        return statements.map((stmt) => {
          stmt._execSync();
          return { success: true, results: [], meta: {} };
        });
      });
      return tx();
    },
  };
}

function createKvShim() {
  const store = new Map<string, string>();
  return {
    async get(key: string) {
      return store.get(key) ?? null;
    },
    async put(key: string, value: string) {
      store.set(key, value);
    },
    async delete(key: string) {
      store.delete(key);
    },
  };
}

async function runTests() {
  const sqlite = new Database(':memory:');
  sqlite.exec(`
    CREATE TABLE users (
      id TEXT PRIMARY KEY NOT NULL,
      name TEXT NOT NULL,
      email TEXT NOT NULL UNIQUE,
      password_hash TEXT NOT NULL,
      password_salt TEXT NOT NULL,
      preferences TEXT DEFAULT '{}',
      avatar_url TEXT,
      is_verified INTEGER DEFAULT 0,
      created_at TEXT DEFAULT (datetime('now'))
    );
    CREATE TABLE settings (
      id TEXT PRIMARY KEY NOT NULL,
      user_id TEXT NOT NULL UNIQUE,
      theme TEXT DEFAULT 'dark',
      currency TEXT DEFAULT 'BDT',
      language TEXT DEFAULT 'en',
      notifications_enabled INTEGER DEFAULT 1,
      monthly_budget REAL DEFAULT 0,
      dock_shortcuts TEXT DEFAULT '["planner","mind","finance","health"]',
      updated_at TEXT DEFAULT (datetime('now'))
    );
    CREATE TABLE subscriptions (
      id TEXT PRIMARY KEY NOT NULL,
      user_id TEXT NOT NULL UNIQUE,
      plan_id TEXT DEFAULT 'free' NOT NULL,
      status TEXT DEFAULT 'active' NOT NULL,
      stripe_customer_id TEXT,
      stripe_sub_id TEXT,
      current_period_start TEXT,
      current_period_end TEXT,
      cancel_at_period_end INTEGER DEFAULT 0,
      grace_period_end TEXT,
      admin_override_plan TEXT,
      admin_override_by TEXT,
      admin_override_note TEXT,
      created_at TEXT DEFAULT (datetime('now')),
      updated_at TEXT DEFAULT (datetime('now'))
    );
    CREATE TABLE otps (
      id TEXT PRIMARY KEY NOT NULL,
      email TEXT NOT NULL,
      otp_code TEXT NOT NULL,
      purpose TEXT NOT NULL,
      expires_at TEXT NOT NULL,
      attempts INTEGER DEFAULT 0,
      created_at TEXT DEFAULT (datetime('now'))
    );
  `);

  const kv = createKvShim();
  const mockEnv = {
    DB: createD1Shim(sqlite),
    KV: kv,
    JWT_SECRET: 'test_deferred_otp_jwt_secret_2026',
    ADMIN_SESSION_SECRET: 'test_admin_secret_2026',
  } as unknown as Env;

  let passed = 0;
  let total = 0;
  function assert(condition: boolean, label: string) {
    total++;
    if (!condition) {
      console.error(`  ❌ [FAIL] ${label}`);
      throw new Error(`Assertion failed: ${label}`);
    }
    console.log(`  ✅ [PASS] ${label}`);
    passed++;
  }

  async function postJson(path: string, body: Record<string, unknown>) {
    const req = new Request(`http://localhost${path}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    });
    const res = await authRouter.fetch(req, mockEnv);
    const json = (await res.json()) as { ok: boolean; error?: string; data?: Record<string, any> };
    return { status: res.status, json };
  }

  console.log('🧪 Running Deferred OTP Registration Integration Tests...\n');

  const email = 'deferred.user@example.com';
  const password = 'StrongPassword123!';

  // 1. Register must NOT create a DB user or return a JWT token
  const regRes = await postJson('/register', {
    name: 'Deferred User',
    email,
    password,
  });
  assert(regRes.status === 201 && regRes.json.ok === true, 'POST /register succeeds with 201');
  assert(regRes.json.data?.pendingRegistration === true, 'Returns pendingRegistration: true');
  assert(regRes.json.data?.requiresVerification === true, 'Returns requiresVerification: true');
  assert(!regRes.json.data?.token, 'Does NOT issue a JWT token before OTP verification');

  const usersCountBefore = sqlite.query('SELECT COUNT(*) as c FROM users').get() as { c: number };
  assert(usersCountBefore.c === 0, 'Inserts 0 rows into users table before OTP verification');

  // 2. Login before OTP verification must fail with 401
  const earlyLogin = await postJson('/login', { email, password });
  assert(earlyLogin.status === 401 && earlyLogin.json.ok === false, 'POST /login rejects uncreated account with 401');

  // 3. Resend OTP works for pending registration
  const otpRowBeforeResend = sqlite
    .query('SELECT otp_code FROM otps WHERE email = ? AND purpose = ?')
    .get(email, 'verification') as { otp_code: string } | null;
  assert(Boolean(otpRowBeforeResend?.otp_code), 'Initial 6-digit OTP is stored in otps table');

  const resendRes = await postJson('/resend-otp', { email, purpose: 'verification' });
  // DevLog fallback returns 503 when no external email provider is configured, AFTER saving the fresh OTP
  const otpRowAfterResend = sqlite
    .query('SELECT otp_code FROM otps WHERE email = ? AND purpose = ?')
    .get(email, 'verification') as { otp_code: string } | null;
  assert(
    Boolean(otpRowAfterResend?.otp_code) && resendRes.status === 503,
    'POST /resend-otp refreshes OTP for pending signup even when devlog email is unavailable',
  );

  // 4. Wrong OTP must fail with 400 and still create 0 rows in users
  const wrongOtp = otpRowAfterResend!.otp_code === '000000' ? '111111' : '000000';
  const badVerify = await postJson('/verify-otp', {
    email,
    otpCode: wrongOtp,
    purpose: 'verification',
  });
  assert(badVerify.status === 400 && badVerify.json.ok === false, 'POST /verify-otp rejects wrong OTP with 400');

  const usersCountAfterWrongOtp = sqlite.query('SELECT COUNT(*) as c FROM users').get() as { c: number };
  assert(usersCountAfterWrongOtp.c === 0, 'Still 0 rows in users table after wrong OTP');

  // 5. Correct OTP creates verified user, settings, subscription, and issues valid JWT
  const goodVerify = await postJson('/verify-otp', {
    email,
    otpCode: otpRowAfterResend!.otp_code,
    purpose: 'verification',
  });
  assert(goodVerify.status === 200 && goodVerify.json.ok === true, 'POST /verify-otp succeeds with correct OTP');
  assert(goodVerify.json.data?.verified === true, 'Returns verified: true');
  assert(typeof goodVerify.json.data?.token === 'string' && goodVerify.json.data.token.length > 20, 'Issues valid JWT token after OTP verification');
  assert(goodVerify.json.data?.user?.isVerified === true, 'Returned user has isVerified: true');

  const jwtValid = await verifyUserToken(goodVerify.json.data!.token, mockEnv.JWT_SECRET);
  assert(jwtValid, 'Issued JWT verifies with JWT_SECRET');

  const userRow = sqlite.query('SELECT name, email, is_verified FROM users WHERE email = ?').get(email) as {
    name: string;
    email: string;
    is_verified: number;
  } | null;
  assert(userRow?.is_verified === 1 && userRow?.name === 'Deferred User', 'User row is created with is_verified = 1');

  const settingsCount = sqlite.query('SELECT COUNT(*) as c FROM settings').get() as { c: number };
  const subsCount = sqlite.query('SELECT COUNT(*) as c FROM subscriptions').get() as { c: number };
  assert(settingsCount.c === 1 && subsCount.c === 1, 'Default settings and subscription rows are created atomically');

  // 6. Login now succeeds
  const loginAfterVerify = await postJson('/login', { email, password });
  assert(loginAfterVerify.status === 200 && loginAfterVerify.json.ok === true, 'POST /login succeeds after OTP verification');

  console.log(`\n🎉 All ${passed}/${total} deferred OTP integration tests PASSED!\n`);
}

runTests().catch((err) => {
  console.error('Deferred OTP test failure:', err);
  process.exit(1);
});
