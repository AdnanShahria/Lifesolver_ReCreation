import { Hono } from 'hono';
import { z } from 'zod';
import { and, eq, desc } from 'drizzle-orm';
import { getDb } from '../_core/db';
import {
  usersTable,
  passkeysTable,
  settingsTable,
  subscriptionsTable,
} from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { signUserToken, timingSafeEqual } from './crypto';
import type { Env, AppVariables } from '../types';

export const passkeyRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

const CHALLENGE_TTL_SECONDS = 300; // 5 minutes single-use expiry
const CHALLENGE_TTL_MS = CHALLENGE_TTL_SECONDS * 1000;

interface StoredChallenge {
  challenge: string;
  purpose: 'register' | 'login';
  userId?: string;
  rpId: string;
  expiresAt: number;
}

// Single-isolate fallback for local dev when KV binding is absent
const memoryChallenges = new Map<string, StoredChallenge>();

function pruneMemoryChallenges(): void {
  if (memoryChallenges.size < 500) return;
  const now = Date.now();
  for (const [key, entry] of memoryChallenges.entries()) {
    if (entry.expiresAt <= now) {
      memoryChallenges.delete(key);
    }
  }
}

function base64UrlEncode(bytes: Uint8Array): string {
  let binary = '';
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function base64UrlDecode(input: string): Uint8Array {
  const padded = input.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((input.length + 3) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

function generateChallenge(): string {
  const bytes = new Uint8Array(32);
  crypto.getRandomValues(bytes);
  return base64UrlEncode(bytes);
}

function resolveAllowedOrigins(env: Env, requestOrigin: string | undefined): string[] {
  const candidates = [
    env.FRONTEND_URL,
    'http://localhost:5173',
    'http://127.0.0.1:5173',
    'http://localhost:8788',
    'http://127.0.0.1:8788',
  ].filter((v): v is string => Boolean(v && v.trim()));

  const normalized = new Set<string>();
  for (const raw of candidates) {
    try {
      normalized.add(new URL(raw).origin);
    } catch {
      // Ignore malformed env origin
    }
  }

  if (requestOrigin) {
    try {
      const reqUrl = new URL(requestOrigin);
      const configuredRpId = env.PASSKEY_RP_ID?.trim().toLowerCase();
      if (
        normalized.has(reqUrl.origin) ||
        (reqUrl.protocol === 'https:' &&
          configuredRpId &&
          (reqUrl.hostname.toLowerCase() === configuredRpId ||
            reqUrl.hostname.toLowerCase().endsWith(`.${configuredRpId}`)))
      ) {
        normalized.add(reqUrl.origin);
      }
    } catch {
      // Ignore malformed request origin
    }
  }

  return Array.from(normalized);
}

function resolveRpId(env: Env, requestOrigin: string | undefined, requestUrl: string): string {
  if (env.PASSKEY_RP_ID?.trim()) {
    return env.PASSKEY_RP_ID.trim().toLowerCase();
  }
  const source = requestOrigin || env.FRONTEND_URL || requestUrl;
  try {
    return new URL(source).hostname.toLowerCase();
  } catch {
    return 'localhost';
  }
}

async function storeChallenge(env: Env, entry: StoredChallenge): Promise<string> {
  const challengeId = `pkc_${crypto.randomUUID().replace(/-/g, '')}`;
  const kvKey = `passkey:challenge:${challengeId}`;

  if (env.KV) {
    try {
      await env.KV.put(kvKey, JSON.stringify(entry), {
        expirationTtl: CHALLENGE_TTL_SECONDS,
      });
      return challengeId;
    } catch (err) {
      console.warn('KV passkey challenge store failed, using memory fallback:', err);
    }
  }

  pruneMemoryChallenges();
  memoryChallenges.set(challengeId, entry);
  return challengeId;
}

async function consumeChallenge(env: Env, challengeId: string): Promise<StoredChallenge | null> {
  const kvKey = `passkey:challenge:${challengeId}`;
  let entry: StoredChallenge | null = null;

  if (env.KV) {
    try {
      const raw = await env.KV.get(kvKey);
      if (raw) {
        await env.KV.delete(kvKey);
        entry = JSON.parse(raw) as StoredChallenge;
      }
    } catch (err) {
      console.warn('KV passkey challenge consume failed:', err);
    }
  }

  if (!entry) {
    const mem = memoryChallenges.get(challengeId) || null;
    if (mem) {
      memoryChallenges.delete(challengeId);
      entry = mem;
    }
  }

  if (!entry || entry.expiresAt <= Date.now()) {
    return null;
  }
  return entry;
}

interface ParsedClientData {
  type?: string;
  challenge?: string;
  origin?: string;
}

function parseClientDataJson(clientDataB64: string): { raw: Uint8Array; parsed: ParsedClientData } | null {
  try {
    const raw = base64UrlDecode(clientDataB64);
    const json = new TextDecoder().decode(raw);
    const parsed = JSON.parse(json) as ParsedClientData;
    return { raw, parsed };
  } catch {
    return null;
  }
}

async function verifyRpIdHashAndFlags(
  authenticatorData: Uint8Array,
  expectedRpId: string,
): Promise<{ ok: boolean; counter: number; userPresent: boolean; userVerified: boolean; reason?: string }> {
  if (authenticatorData.length < 37) {
    return { ok: false, counter: 0, userPresent: false, userVerified: false, reason: 'Authenticator data too short' };
  }

  const receivedHash = authenticatorData.slice(0, 32);
  const expectedHashBuf = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(expectedRpId));
  const expectedHash = new Uint8Array(expectedHashBuf);

  let diff = 0;
  for (let i = 0; i < 32; i++) {
    diff |= receivedHash[i] ^ expectedHash[i];
  }
  if (diff !== 0) {
    return { ok: false, counter: 0, userPresent: false, userVerified: false, reason: 'RP ID hash mismatch' };
  }

  const flags = authenticatorData[32];
  const userPresent = (flags & 0x01) !== 0;
  const userVerified = (flags & 0x04) !== 0;
  if (!userPresent) {
    return { ok: false, counter: 0, userPresent, userVerified, reason: 'User presence flag not set' };
  }

  const view = new DataView(
    authenticatorData.buffer,
    authenticatorData.byteOffset + 33,
    4,
  );
  const counter = view.getUint32(0, false);

  return { ok: true, counter, userPresent, userVerified };
}

/**
 * Convert an ASN.1 DER ECDSA signature (SEQUENCE { INTEGER r, INTEGER s })
 * to raw IEEE P1363 64-byte (r || s) format expected by Web Crypto ECDSA P-256 verify.
 */
function derToP1363(der: Uint8Array, componentLength = 32): Uint8Array | null {
  if (der.length < 8 || der[0] !== 0x30) return null;
  let offset = 2;
  if ((der[1] & 0x80) !== 0) {
    const lenBytes = der[1] & 0x7f;
    offset = 2 + lenBytes;
  }

  if (der[offset] !== 0x02) return null;
  const rLen = der[offset + 1];
  const rStart = offset + 2;
  const rBytes = der.slice(rStart, rStart + rLen);
  offset = rStart + rLen;

  if (der[offset] !== 0x02) return null;
  const sLen = der[offset + 1];
  const sStart = offset + 2;
  const sBytes = der.slice(sStart, sStart + sLen);

  const normalize = (src: Uint8Array): Uint8Array | null => {
    let start = 0;
    while (start < src.length - 1 && src[start] === 0x00) start++;
    const trimmed = src.slice(start);
    if (trimmed.length > componentLength) return null;
    const out = new Uint8Array(componentLength);
    out.set(trimmed, componentLength - trimmed.length);
    return out;
  };

  const r = normalize(rBytes);
  const s = normalize(sBytes);
  if (!r || !s) return null;

  const sig = new Uint8Array(componentLength * 2);
  sig.set(r, 0);
  sig.set(s, componentLength);
  return sig;
}

async function importEs256PublicKey(spkiB64Url: string): Promise<CryptoKey | null> {
  try {
    const spkiBytes = base64UrlDecode(spkiB64Url);
    return await crypto.subtle.importKey(
      'spki',
      spkiBytes as unknown as BufferSource,
      { name: 'ECDSA', namedCurve: 'P-256' },
      false,
      ['verify'],
    );
  } catch {
    return null;
  }
}

async function verifyEs256AssertionSignature(
  spkiB64Url: string,
  authenticatorData: Uint8Array,
  clientDataRaw: Uint8Array,
  derSignature: Uint8Array,
): Promise<boolean> {
  const publicKey = await importEs256PublicKey(spkiB64Url);
  if (!publicKey) return false;

  const rawSig = derToP1363(derSignature, 32);
  if (!rawSig) return false;

  const clientDataHash = new Uint8Array(
    await crypto.subtle.digest('SHA-256', clientDataRaw as unknown as BufferSource),
  );
  const signedData = new Uint8Array(authenticatorData.length + clientDataHash.length);
  signedData.set(authenticatorData, 0);
  signedData.set(clientDataHash, authenticatorData.length);

  return crypto.subtle.verify(
    { name: 'ECDSA', hash: 'SHA-256' },
    publicKey,
    rawSig as unknown as BufferSource,
    signedData as unknown as BufferSource,
  );
}

// ── 1. POST /api/auth/passkey/register/options ──────────────────────────
passkeyRoute.post('/passkey/register/options', authMiddleware, async (c) => {
  try {
    const userId = c.get('userId');
    if (!userId) {
      return jsonError(c, 'Unauthorized', 'UNAUTHORIZED', 401);
    }

    const db = getDb(c.env);
    const user = await db
      .select({ id: usersTable.id, email: usersTable.email, name: usersTable.name })
      .from(usersTable)
      .where(eq(usersTable.id, userId))
      .get();

    if (!user) {
      return jsonError(c, 'User not found', 'NOT_FOUND', 404);
    }

    const existing = await db
      .select({ credentialId: passkeysTable.credentialId, transports: passkeysTable.transports })
      .from(passkeysTable)
      .where(eq(passkeysTable.userId, userId))
      .all();

    const rpId = resolveRpId(c.env, c.req.header('origin'), c.req.url);
    const rpName = c.env.PASSKEY_RP_NAME?.trim() || 'LifeSolver';
    const challenge = generateChallenge();
    const challengeId = await storeChallenge(c.env, {
      challenge,
      purpose: 'register',
      userId,
      rpId,
      expiresAt: Date.now() + CHALLENGE_TTL_MS,
    });

    const excludeCredentials = existing.map((row) => {
      let transports: string[] | undefined;
      if (row.transports) {
        try {
          const parsed = JSON.parse(row.transports);
          if (Array.isArray(parsed)) transports = parsed.filter((t) => typeof t === 'string');
        } catch {
          transports = undefined;
        }
      }
      return {
        type: 'public-key' as const,
        id: row.credentialId,
        ...(transports?.length ? { transports } : {}),
      };
    });

    return jsonOk(c, {
      challengeId,
      options: {
        challenge,
        rp: { id: rpId, name: rpName },
        user: {
          id: base64UrlEncode(new TextEncoder().encode(user.id)),
          name: user.email,
          displayName: user.name || user.email,
        },
        pubKeyCredParams: [{ type: 'public-key', alg: -7 }], // ES256 (ECDSA P-256)
        timeout: 60_000,
        attestation: 'none',
        authenticatorSelection: {
          authenticatorAttachment: 'platform',
          residentKey: 'preferred',
          userVerification: 'preferred',
        },
        excludeCredentials,
      },
    });
  } catch (error: any) {
    console.error('Passkey register options error:', error);
    return jsonError(c, error?.message || 'Failed to create passkey options', 'PASSKEY_ERROR', 500);
  }
});

// ── 2. POST /api/auth/passkey/register/verify ───────────────────────────
const registerVerifySchema = z.object({
  challengeId: z.string().min(8),
  credentialId: z.string().min(8),
  clientDataJSON: z.string().min(10),
  authenticatorData: z.string().min(32),
  publicKey: z.string().min(20),
  publicKeyAlgorithm: z.number().int().optional(),
  transports: z.array(z.string()).max(8).optional(),
  deviceName: z.string().trim().max(80).optional(),
  aaguid: z.string().trim().max(64).optional(),
});

passkeyRoute.post('/passkey/register/verify', authMiddleware, async (c) => {
  try {
    const userId = c.get('userId');
    if (!userId) {
      return jsonError(c, 'Unauthorized', 'UNAUTHORIZED', 401);
    }

    const body = await c.req.json();
    const parsed = registerVerifySchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid passkey registration payload', 'VALIDATION_ERROR', 400);
    }

    const { challengeId, credentialId, clientDataJSON, authenticatorData, publicKey, publicKeyAlgorithm, transports, deviceName, aaguid } = parsed.data;

    // Consume single-use challenge
    const stored = await consumeChallenge(c.env, challengeId);
    if (!stored || stored.purpose !== 'register' || stored.userId !== userId) {
      return jsonError(c, 'Passkey challenge expired or invalid. Please try again.', 'INVALID_CHALLENGE', 400);
    }

    // Verify clientDataJSON
    const clientData = parseClientDataJson(clientDataJSON);
    if (!clientData || clientData.parsed.type !== 'webauthn.create' || !clientData.parsed.challenge || !clientData.parsed.origin) {
      return jsonError(c, 'Malformed WebAuthn clientDataJSON', 'INVALID_CLIENT_DATA', 400);
    }
    if (!timingSafeEqual(clientData.parsed.challenge, stored.challenge)) {
      return jsonError(c, 'Passkey challenge mismatch', 'INVALID_CHALLENGE', 400);
    }
    const allowedOrigins = resolveAllowedOrigins(c.env, c.req.header('origin'));
    if (!allowedOrigins.includes(clientData.parsed.origin)) {
      return jsonError(c, `Disallowed WebAuthn origin: ${clientData.parsed.origin}`, 'INVALID_ORIGIN', 403);
    }

    // Verify authenticatorData (rpIdHash + UP flag)
    const authDataBytes = base64UrlDecode(authenticatorData);
    const authCheck = await verifyRpIdHashAndFlags(authDataBytes, stored.rpId);
    if (!authCheck.ok) {
      return jsonError(c, authCheck.reason || 'Invalid authenticator data', 'INVALID_AUTH_DATA', 400);
    }

    // Ensure ES256 (P-256) SPKI key can actually be imported by Web Crypto for real signature checks on login.
    // TODO: Install `@simplewebauthn/server` if RS256/EdDSA or full attestation statement verification is required.
    if (publicKeyAlgorithm !== undefined && publicKeyAlgorithm !== -7) {
      return jsonError(
        c,
        'Only ES256 (P-256) passkeys are currently supported without @simplewebauthn/server.',
        'PASSKEY_ALG_UNSUPPORTED',
        400,
      );
    }
    const importedKey = await importEs256PublicKey(publicKey);
    if (!importedKey) {
      return jsonError(
        c,
        'Unable to verify passkey SPKI public key format. Use a modern browser supporting ES256 getPublicKey().',
        'PASSKEY_KEY_UNSUPPORTED',
        400,
      );
    }

    const db = getDb(c.env);
    const existing = await db
      .select({ id: passkeysTable.id, userId: passkeysTable.userId })
      .from(passkeysTable)
      .where(eq(passkeysTable.credentialId, credentialId))
      .get();

    if (existing) {
      if (existing.userId !== userId) {
        return jsonError(c, 'Passkey is already registered to another account.', 'CREDENTIAL_EXISTS', 409);
      }
      return jsonError(c, 'This device passkey is already registered.', 'CREDENTIAL_EXISTS', 409);
    }

    const id = `pk_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const now = new Date().toISOString();

    await db.insert(passkeysTable).values({
      id,
      userId,
      credentialId,
      publicKey,
      counter: authCheck.counter,
      transports: transports ? JSON.stringify(transports) : null,
      deviceName: deviceName || 'This device',
      aaguid: aaguid || null,
      createdAt: now,
      lastUsedAt: null,
    });

    return jsonOk(c, {
      passkey: {
        id,
        deviceName: deviceName || 'This device',
        transports: transports || [],
        createdAt: now,
        lastUsedAt: null,
      },
    }, 201);
  } catch (error: any) {
    console.error('Passkey register verify error:', error);
    return jsonError(c, error?.message || 'Failed to register passkey', 'PASSKEY_ERROR', 500);
  }
});

// ── 3. POST /api/auth/passkey/login/options ─────────────────────────────
const loginOptionsSchema = z.object({
  email: z.string().trim().email().toLowerCase().optional(),
});

passkeyRoute.post('/passkey/login/options', async (c) => {
  try {
    const rawBody = await c.req.json().catch(() => ({}));
    const parsed = loginOptionsSchema.safeParse(rawBody);
    const email = parsed.success ? parsed.data.email : undefined;

    const rpId = resolveRpId(c.env, c.req.header('origin'), c.req.url);
    const challenge = generateChallenge();
    const challengeId = await storeChallenge(c.env, {
      challenge,
      purpose: 'login',
      rpId,
      expiresAt: Date.now() + CHALLENGE_TTL_MS,
    });

    let allowCredentials: Array<{ type: 'public-key'; id: string; transports?: string[] }> = [];

    if (email) {
      const db = getDb(c.env);
      const user = await db
        .select({ id: usersTable.id })
        .from(usersTable)
        .where(eq(usersTable.email, email))
        .get();

      if (user) {
        const rows = await db
          .select({ credentialId: passkeysTable.credentialId, transports: passkeysTable.transports })
          .from(passkeysTable)
          .where(eq(passkeysTable.userId, user.id))
          .all();

        allowCredentials = rows.map((row) => {
          let transports: string[] | undefined;
          if (row.transports) {
            try {
              const arr = JSON.parse(row.transports);
              if (Array.isArray(arr)) transports = arr.filter((t) => typeof t === 'string');
            } catch {
              transports = undefined;
            }
          }
          return {
            type: 'public-key' as const,
            id: row.credentialId,
            ...(transports?.length ? { transports } : {}),
          };
        });
      }
    }

    return jsonOk(c, {
      challengeId,
      options: {
        challenge,
        rpId,
        timeout: 60_000,
        userVerification: 'preferred',
        ...(allowCredentials.length ? { allowCredentials } : {}),
      },
    });
  } catch (error: any) {
    console.error('Passkey login options error:', error);
    return jsonError(c, error?.message || 'Failed to create passkey login challenge', 'PASSKEY_ERROR', 500);
  }
});

// ── 4. POST /api/auth/passkey/login/verify ──────────────────────────────
const loginVerifySchema = z.object({
  challengeId: z.string().min(8),
  credentialId: z.string().min(8),
  clientDataJSON: z.string().min(10),
  authenticatorData: z.string().min(32),
  signature: z.string().min(16),
});

passkeyRoute.post('/passkey/login/verify', async (c) => {
  try {
    const body = await c.req.json();
    const parsed = loginVerifySchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid passkey assertion', 'VALIDATION_ERROR', 400);
    }

    const { challengeId, credentialId, clientDataJSON, authenticatorData, signature } = parsed.data;

    // 1. Consume single-use challenge
    const stored = await consumeChallenge(c.env, challengeId);
    if (!stored || stored.purpose !== 'login') {
      return jsonError(c, 'Passkey challenge expired or invalid. Please try again.', 'INVALID_CHALLENGE', 400);
    }

    // 2. Verify clientDataJSON
    const clientData = parseClientDataJson(clientDataJSON);
    if (!clientData || clientData.parsed.type !== 'webauthn.get' || !clientData.parsed.challenge || !clientData.parsed.origin) {
      return jsonError(c, 'Malformed WebAuthn clientDataJSON', 'INVALID_CLIENT_DATA', 400);
    }
    if (!timingSafeEqual(clientData.parsed.challenge, stored.challenge)) {
      return jsonError(c, 'Passkey challenge mismatch', 'INVALID_CHALLENGE', 400);
    }
    const allowedOrigins = resolveAllowedOrigins(c.env, c.req.header('origin'));
    if (!allowedOrigins.includes(clientData.parsed.origin)) {
      return jsonError(c, `Disallowed WebAuthn origin: ${clientData.parsed.origin}`, 'INVALID_ORIGIN', 403);
    }

    // 3. Look up stored passkey credential
    const db = getDb(c.env);
    const passkey = await db
      .select()
      .from(passkeysTable)
      .where(eq(passkeysTable.credentialId, credentialId))
      .get();

    if (!passkey) {
      return jsonError(c, 'Passkey not recognized on this server', 'INVALID_CREDENTIALS', 401);
    }

    // 4. Verify authenticatorData (rpIdHash + UP flag)
    const authDataBytes = base64UrlDecode(authenticatorData);
    const authCheck = await verifyRpIdHashAndFlags(authDataBytes, stored.rpId);
    if (!authCheck.ok) {
      return jsonError(c, authCheck.reason || 'Invalid authenticator data', 'INVALID_AUTH_DATA', 401);
    }

    // 5. Real cryptographic ECDSA P-256 signature verification
    const signatureBytes = base64UrlDecode(signature);
    const signatureValid = await verifyEs256AssertionSignature(
      passkey.publicKey,
      authDataBytes,
      clientData.raw,
      signatureBytes,
    );
    if (!signatureValid) {
      return jsonError(c, 'Passkey cryptographic verification failed', 'INVALID_SIGNATURE', 401);
    }

    // 6. Signature counter replay check (when authenticator reports non-zero counters)
    if ((passkey.counter > 0 || authCheck.counter > 0) && authCheck.counter <= passkey.counter) {
      return jsonError(c, 'Passkey counter regression detected (possible cloned credential).', 'REPLAY_DETECTED', 401);
    }

    const user = await db
      .select()
      .from(usersTable)
      .where(eq(usersTable.id, passkey.userId))
      .get();

    if (!user) {
      return jsonError(c, 'Associated user account not found', 'NOT_FOUND', 404);
    }

    const now = new Date().toISOString();
    await db
      .update(passkeysTable)
      .set({ counter: authCheck.counter, lastUsedAt: now })
      .where(and(eq(passkeysTable.id, passkey.id), eq(passkeysTable.userId, user.id)));

    const [token, settings, subscription] = await Promise.all([
      signUserToken({ id: user.id, email: user.email, name: user.name }, c.env.JWT_SECRET),
      db.select().from(settingsTable).where(eq(settingsTable.userId, user.id)).get(),
      db.select().from(subscriptionsTable).where(eq(subscriptionsTable.userId, user.id)).get(),
    ]);

    return jsonOk(c, {
      token,
      user: {
        id: user.id,
        name: user.name,
        email: user.email,
        isVerified: Boolean(user.isVerified),
        avatarUrl: user.avatarUrl,
      },
      settings: settings || null,
      subscription: subscription || {
        planId: 'free',
        status: 'active',
      },
    });
  } catch (error: any) {
    console.error('Passkey login verify error:', error);
    return jsonError(c, error?.message || 'Passkey authentication failed', 'PASSKEY_ERROR', 500);
  }
});

// ── 5. GET /api/auth/passkey ────────────────────────────────────────────
passkeyRoute.get('/passkey', authMiddleware, async (c) => {
  try {
    const userId = c.get('userId');
    if (!userId) {
      return jsonError(c, 'Unauthorized', 'UNAUTHORIZED', 401);
    }

    const db = getDb(c.env);
    const rows = await db
      .select({
        id: passkeysTable.id,
        deviceName: passkeysTable.deviceName,
        transports: passkeysTable.transports,
        createdAt: passkeysTable.createdAt,
        lastUsedAt: passkeysTable.lastUsedAt,
      })
      .from(passkeysTable)
      .where(eq(passkeysTable.userId, userId))
      .orderBy(desc(passkeysTable.createdAt))
      .all();

    return jsonOk(c, {
      passkeys: rows.map((r) => {
        let transports: string[] = [];
        if (r.transports) {
          try {
            const parsed = JSON.parse(r.transports);
            if (Array.isArray(parsed)) transports = parsed.filter((t) => typeof t === 'string');
          } catch {
            transports = [];
          }
        }
        return {
          id: r.id,
          deviceName: r.deviceName || 'Registered device',
          transports,
          createdAt: r.createdAt,
          lastUsedAt: r.lastUsedAt,
        };
      }),
    });
  } catch (error: any) {
    console.error('List passkeys error:', error);
    return jsonError(c, error?.message || 'Failed to load passkeys', 'PASSKEY_ERROR', 500);
  }
});

// ── 6. DELETE /api/auth/passkey/:id ─────────────────────────────────────
passkeyRoute.delete('/passkey/:id', authMiddleware, async (c) => {
  try {
    const userId = c.get('userId');
    if (!userId) {
      return jsonError(c, 'Unauthorized', 'UNAUTHORIZED', 401);
    }

    const id = c.req.param('id')?.trim();
    if (!id) {
      return jsonError(c, 'Passkey ID is required', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const target = await db
      .select({ id: passkeysTable.id })
      .from(passkeysTable)
      .where(and(eq(passkeysTable.id, id), eq(passkeysTable.userId, userId)))
      .get();

    if (!target) {
      return jsonError(c, 'Passkey not found', 'NOT_FOUND', 404);
    }

    await db
      .delete(passkeysTable)
      .where(and(eq(passkeysTable.id, id), eq(passkeysTable.userId, userId)));

    return jsonOk(c, { deleted: true, id });
  } catch (error: any) {
    console.error('Delete passkey error:', error);
    return jsonError(c, error?.message || 'Failed to delete passkey', 'PASSKEY_ERROR', 500);
  }
});
