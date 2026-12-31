import { Hono } from 'hono';
import { getCookie, setCookie, deleteCookie } from 'hono/cookie';
import { z } from 'zod';
import { eq } from 'drizzle-orm';
import jwt from '@tsndr/cloudflare-worker-jwt';
import { getDb } from '../_core/db';
import { usersTable, settingsTable, subscriptionsTable } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { generateSalt, hashPassword, signUserToken } from './crypto';
import type { Env, AppVariables } from '../types';

export const googleAuthRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

const OAUTH_STATE_COOKIE = 'ls_google_oauth_state';
const MOBILE_OAUTH_CALLBACK_URI = 'lifesolver://auth/callback';
const consumedExchangeJtis = new Set<string>();

function base64UrlEncode(bytes: Uint8Array): string {
  let binary = '';
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function base64UrlDecode(str: string): Uint8Array {
  const padded = str.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((str.length + 3) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

function generateCodeVerifier(): string {
  const bytes = new Uint8Array(32);
  crypto.getRandomValues(bytes);
  return base64UrlEncode(bytes);
}

async function generateCodeChallenge(verifier: string): Promise<string> {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(verifier));
  return base64UrlEncode(new Uint8Array(digest));
}

function encodeOAuthStateCookie(payload: { nonce: string; verifier: string }): string {
  return base64UrlEncode(new TextEncoder().encode(JSON.stringify(payload)));
}

function decodeOAuthStateCookie(raw: string | undefined): { nonce: string; verifier: string } | null {
  if (!raw) return null;
  try {
    const json = raw.startsWith('{') ? raw : new TextDecoder().decode(base64UrlDecode(raw));
    const parsed = JSON.parse(json) as { nonce?: unknown; verifier?: unknown };
    if (typeof parsed.nonce === 'string' && parsed.nonce && typeof parsed.verifier === 'string' && parsed.verifier) {
      return { nonce: parsed.nonce, verifier: parsed.verifier };
    }
    return null;
  } catch {
    return null;
  }
}

async function consumeExchangeJti(env: Env, jti: string): Promise<boolean> {
  if (consumedExchangeJtis.has(jti)) {
    return false;
  }

  const kvKey = `oauth:jti:${jti}`;
  if (env.KV) {
    try {
      const existing = await env.KV.get(kvKey);
      if (existing) {
        consumedExchangeJtis.add(jti);
        return false;
      }
      await env.KV.put(kvKey, '1', { expirationTtl: 120 });
    } catch (err) {
      console.warn('KV replay check failed, falling back to in-memory JTI set:', err);
    }
  }

  if (consumedExchangeJtis.size > 2000) {
    consumedExchangeJtis.clear();
  }
  consumedExchangeJtis.add(jti);
  return true;
}

function buildDefaultSettings(userId: string) {
  return {
    id: `set_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`,
    userId,
    theme: 'light',
    currency: 'USD',
    language: 'en',
    notificationsEnabled: 1,
    monthlyBudget: 0,
    dockShortcuts: JSON.stringify(['planner', 'mind', 'finance', 'health']),
  };
}

function buildDefaultSubscription(userId: string) {
  return {
    id: `sub_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`,
    userId,
    planId: 'free',
    status: 'active',
  };
}

function normalizeOrigin(value: string | undefined): string | undefined {
  if (!value) return undefined;
  try {
    return new URL(value.trim()).origin;
  } catch {
    return value.trim().replace(/\/+$/, '') || undefined;
  }
}

function resolveAllowedFrontendOrigin(requestedOrigin: string | undefined, env: Env): string {
  const configuredFrontend = normalizeOrigin(env.FRONTEND_URL);
  const fallback = configuredFrontend || 'http://localhost:5173';
  if (!requestedOrigin) return fallback;

  const allowed = [
    configuredFrontend,
    'http://localhost:5173',
    'http://127.0.0.1:5173',
    'http://localhost:8788',
    'http://127.0.0.1:8788',
    'http://10.0.2.2:8788',
  ].filter(Boolean);

  try {
    const parsed = new URL(requestedOrigin);
    if (allowed.includes(parsed.origin)) {
      return parsed.origin;
    }
  } catch {
    // Ignore malformed origin and use fallback
  }
  return fallback;
}

async function upsertGoogleUserAndBuildSession(
  env: Env,
  profile: { email: string; name?: string; picture?: string | null },
) {
  const db = getDb(env);
  const email = profile.email.trim().toLowerCase();
  const displayName = (profile.name || email.split('@')[0] || 'LifeSolver User').trim();
  const avatar = profile.picture || null;

  let user = await db.select().from(usersTable).where(eq(usersTable.email, email)).get();

  if (!user) {
    // Satisfy NOT NULL password columns with high-entropy unguessable random hash
    const { hashHex, saltHex } = await hashPassword(generateSalt(32));
    const userId = `usr_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;

    await db.batch([
      db.insert(usersTable).values({
        id: userId,
        name: displayName,
        email,
        passwordHash: hashHex,
        passwordSalt: saltHex,
        preferences: '{}',
        avatarUrl: avatar,
        isVerified: 1,
      }),
      db.insert(settingsTable).values(buildDefaultSettings(userId)),
      db.insert(subscriptionsTable).values(buildDefaultSubscription(userId)),
    ]);

    user = await db.select().from(usersTable).where(eq(usersTable.id, userId)).get();
  } else if (!user.isVerified || (avatar && user.avatarUrl !== avatar)) {
    await db
      .update(usersTable)
      .set({
        isVerified: 1,
        avatarUrl: avatar || user.avatarUrl,
      })
      .where(eq(usersTable.id, user.id));
    user = await db.select().from(usersTable).where(eq(usersTable.id, user.id)).get();
  }

  if (!user) {
    throw new Error('Failed to resolve user account after Google authentication');
  }

  let [settings, subscription] = await Promise.all([
    db.select().from(settingsTable).where(eq(settingsTable.userId, user.id)).get(),
    db.select().from(subscriptionsTable).where(eq(subscriptionsTable.userId, user.id)).get(),
  ]);

  if (!settings || !subscription) {
    if (!settings && !subscription) {
      await db.batch([
        db.insert(settingsTable).values(buildDefaultSettings(user.id)),
        db.insert(subscriptionsTable).values(buildDefaultSubscription(user.id)),
      ]);
    } else if (!settings) {
      await db.insert(settingsTable).values(buildDefaultSettings(user.id));
    } else if (!subscription) {
      await db.insert(subscriptionsTable).values(buildDefaultSubscription(user.id));
    }
    [settings, subscription] = await Promise.all([
      db.select().from(settingsTable).where(eq(settingsTable.userId, user.id)).get(),
      db.select().from(subscriptionsTable).where(eq(subscriptionsTable.userId, user.id)).get(),
    ]);
  }

  const token = await signUserToken({ id: user.id, email: user.email, name: user.name }, env.JWT_SECRET);

  return {
    token,
    user: {
      id: user.id,
      name: user.name,
      email: user.email,
      isVerified: Boolean(user.isVerified),
      avatarUrl: user.avatarUrl,
    },
    settings: settings || null,
    subscription: subscription || { planId: 'free', status: 'active' },
  };
}

/**
 * GET /api/auth/google/status
 * Checks whether Google OAuth credentials are configured on the Worker.
 */
googleAuthRoute.get('/google/status', (c) => {
  const origin = resolveAllowedFrontendOrigin(c.req.query('origin') || c.req.header('origin'), c.env);
  return jsonOk(c, {
    configured: Boolean(c.env.GOOGLE_CLIENT_ID && c.env.GOOGLE_CLIENT_SECRET && c.env.JWT_SECRET),
    callbackUrl: `${origin}/api/auth/google/callback`,
  });
});

/**
 * GET /api/auth/google
 * Starts the Google OAuth 2.0 Authorization Code flow with PKCE (S256) and CSRF state protection.
 */
googleAuthRoute.get('/google', async (c) => {
  const mode = c.req.query('mode') === 'register' ? 'register' : 'login';
  const isMobile = c.req.query('client') === 'mobile';
  const origin = isMobile
    ? resolveAllowedFrontendOrigin(new URL(c.req.url).origin, c.env)
    : resolveAllowedFrontendOrigin(
        c.req.query('origin') || c.req.header('origin') || c.req.header('referer'),
        c.env,
      );

  if (!c.env.GOOGLE_CLIENT_ID || !c.env.GOOGLE_CLIENT_SECRET || !c.env.JWT_SECRET) {
    if (isMobile) {
      return c.redirect(`${MOBILE_OAUTH_CALLBACK_URI}?oauth_error=google_not_configured`);
    }
    return c.redirect(`${origin}/auth?mode=${mode}&oauth_error=google_not_configured`);
  }

  const nonce = generateSalt(16);
  const codeVerifier = generateCodeVerifier();
  const codeChallenge = await generateCodeChallenge(codeVerifier);
  const now = Math.floor(Date.now() / 1000);
  const signedState = await jwt.sign(
    {
      nonce,
      mode,
      origin,
      client: isMobile ? 'mobile' : 'web',
      purpose: 'google_oauth_state',
      iat: now,
      exp: now + 600,
    },
    c.env.JWT_SECRET,
  );

  // Persist PKCE verifier + nonce in KV so mobile Custom Tabs never fail on dropped cookies
  if (c.env.KV) {
    try {
      await c.env.KV.put(
        `oauth:state:${nonce}`,
        JSON.stringify({ nonce, verifier: codeVerifier, client: isMobile ? 'mobile' : 'web' }),
        { expirationTtl: 600 },
      );
    } catch (err) {
      console.warn('KV OAuth state store failed, relying on cookie:', err);
    }
  }

  setCookie(c, OAUTH_STATE_COOKIE, encodeOAuthStateCookie({ nonce, verifier: codeVerifier }), {
    httpOnly: true,
    sameSite: 'Lax',
    secure: origin.startsWith('https://'),
    path: '/',
    maxAge: 600,
  });

  const redirectUri = `${origin}/api/auth/google/callback`;
  const authUrl = new URL('https://accounts.google.com/o/oauth2/v2/auth');
  authUrl.searchParams.set('client_id', c.env.GOOGLE_CLIENT_ID);
  authUrl.searchParams.set('redirect_uri', redirectUri);
  authUrl.searchParams.set('response_type', 'code');
  authUrl.searchParams.set('scope', 'openid email profile');
  authUrl.searchParams.set('state', signedState);
  authUrl.searchParams.set('code_challenge', codeChallenge);
  authUrl.searchParams.set('code_challenge_method', 'S256');
  authUrl.searchParams.set('prompt', 'select_account');

  return c.redirect(authUrl.toString());
});

/**
 * GET /api/auth/google/callback
 * Verifies CSRF state & PKCE verifier, exchanges code for Google tokens, upserts user in D1,
 * and redirects back with a short-lived one-time exchange token.
 */
googleAuthRoute.get('/google/callback', async (c) => {
  const fallbackOrigin = normalizeOrigin(c.env.FRONTEND_URL) || 'http://localhost:5173';
  const code = c.req.query('code');
  const stateToken = c.req.query('state');
  const oauthError = c.req.query('error');
  const parsedStateCookie = decodeOAuthStateCookie(getCookie(c, OAUTH_STATE_COOKIE));

  deleteCookie(c, OAUTH_STATE_COOKIE, { path: '/' });

  if (!stateToken) {
    return c.redirect(`${fallbackOrigin}/auth?mode=login&oauth_error=missing_state`);
  }

  if (!c.env.JWT_SECRET) {
    return c.redirect(`${fallbackOrigin}/auth?mode=login&oauth_error=google_not_configured`);
  }

  let origin = fallbackOrigin;
  let mode: 'login' | 'register' = 'login';
  let isMobile = false;

  const buildCallbackRedirect = (params: Record<string, string>) => {
    const qs = new URLSearchParams(params).toString();
    if (isMobile) {
      return `${MOBILE_OAUTH_CALLBACK_URI}?${qs}`;
    }
    return `${origin}/auth?mode=${mode}&${qs}`;
  };

  try {
    const isValidState = await jwt.verify(stateToken, c.env.JWT_SECRET);
    if (!isValidState) {
      return c.redirect(`${fallbackOrigin}/auth?mode=login&oauth_error=invalid_state`);
    }

    const decoded = jwt.decode(stateToken);
    const payload = decoded?.payload as
      | { nonce?: string; mode?: string; origin?: string; client?: string; purpose?: string }
      | undefined;

    if (!payload || payload.purpose !== 'google_oauth_state') {
      return c.redirect(`${fallbackOrigin}/auth?mode=login&oauth_error=invalid_state`);
    }

    origin = resolveAllowedFrontendOrigin(payload.origin, c.env);
    mode = payload.mode === 'register' ? 'register' : 'login';
    isMobile = payload.client === 'mobile';

    let resolvedState = parsedStateCookie;
    if ((!resolvedState || !resolvedState.verifier || payload.nonce !== resolvedState.nonce) && payload.nonce && c.env.KV) {
      try {
        const kvRaw = await c.env.KV.get(`oauth:state:${payload.nonce}`);
        if (kvRaw) {
          const kvParsed = JSON.parse(kvRaw) as { nonce?: string; verifier?: string };
          if (kvParsed.nonce && kvParsed.verifier) {
            resolvedState = { nonce: kvParsed.nonce, verifier: kvParsed.verifier };
          }
          await c.env.KV.delete(`oauth:state:${payload.nonce}`);
        }
      } catch (err) {
        console.warn('KV OAuth state read failed:', err);
      }
    }

    if (!resolvedState || !resolvedState.verifier || payload.nonce !== resolvedState.nonce) {
      return c.redirect(buildCallbackRedirect({ oauth_error: 'csrf_mismatch' }));
    }
    var verifiedPkceVerifier = resolvedState.verifier;
  } catch {
    return c.redirect(`${fallbackOrigin}/auth?mode=login&oauth_error=invalid_state`);
  }

  if (oauthError) {
    return c.redirect(buildCallbackRedirect({ oauth_error: oauthError }));
  }

  if (!code || !c.env.GOOGLE_CLIENT_ID || !c.env.GOOGLE_CLIENT_SECRET) {
    return c.redirect(buildCallbackRedirect({ oauth_error: 'missing_code' }));
  }

  try {
    const redirectUri = `${origin}/api/auth/google/callback`;
    const tokenRes = await fetch('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        code,
        client_id: c.env.GOOGLE_CLIENT_ID,
        client_secret: c.env.GOOGLE_CLIENT_SECRET,
        redirect_uri: redirectUri,
        grant_type: 'authorization_code',
        code_verifier: verifiedPkceVerifier!,
      }),
    });

    if (!tokenRes.ok) {
      return c.redirect(buildCallbackRedirect({ oauth_error: 'token_exchange_failed' }));
    }

    const tokenJson = (await tokenRes.json()) as { access_token?: string };
    if (!tokenJson.access_token) {
      return c.redirect(buildCallbackRedirect({ oauth_error: 'missing_access_token' }));
    }

    const profileRes = await fetch('https://openidconnect.googleapis.com/v1/userinfo', {
      headers: { Authorization: `Bearer ${tokenJson.access_token}` },
    });

    if (!profileRes.ok) {
      return c.redirect(buildCallbackRedirect({ oauth_error: 'userinfo_failed' }));
    }

    const profile = (await profileRes.json()) as {
      email?: string;
      email_verified?: boolean;
      name?: string;
      picture?: string;
    };

    if (!profile.email || profile.email_verified === false) {
      return c.redirect(buildCallbackRedirect({ oauth_error: 'unverified_google_email' }));
    }

    const session = await upsertGoogleUserAndBuildSession(c.env, {
      email: profile.email,
      name: profile.name,
      picture: profile.picture,
    });

    // Issue a short-lived 60-second exchange token so the long-lived JWT never appears in URL history
    const now = Math.floor(Date.now() / 1000);
    const exchangeToken = await jwt.sign(
      {
        sub: session.user.id,
        jti: crypto.randomUUID(),
        purpose: 'google_exchange',
        iat: now,
        exp: now + 60,
      },
      c.env.JWT_SECRET,
    );

    return c.redirect(buildCallbackRedirect({ oauth_code: exchangeToken }));
  } catch (err) {
    console.error('Google OAuth callback error:', err);
    return c.redirect(buildCallbackRedirect({ oauth_error: 'oauth_callback_failed' }));
  }
});

/**
 * POST /api/auth/google/exchange
 * Exchanges the short-lived redirect code for a real LifeSolver session JWT + user metadata.
 */
const exchangeSchema = z.object({
  oauthCode: z.string().min(10, 'Invalid exchange code'),
});

googleAuthRoute.post('/google/exchange', async (c) => {
  try {
    if (!c.env.JWT_SECRET) {
      return jsonError(c, 'Server auth configuration missing', 'OAUTH_ERROR', 500);
    }

    const body = await c.req.json();
    const parsed = exchangeSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, 'Invalid Google OAuth exchange code', 'VALIDATION_ERROR', 400);
    }

    const valid = await jwt.verify(parsed.data.oauthCode, c.env.JWT_SECRET);
    if (!valid) {
      return jsonError(c, 'Google authorization code expired or invalid', 'INVALID_OAUTH_CODE', 401);
    }

    const decoded = jwt.decode(parsed.data.oauthCode);
    const payload = decoded?.payload as { sub?: string; purpose?: string; jti?: string } | undefined;
    if (!payload?.sub || payload.purpose !== 'google_exchange' || !payload.jti) {
      return jsonError(c, 'Invalid Google exchange payload', 'INVALID_OAUTH_CODE', 401);
    }

    const isFreshJti = await consumeExchangeJti(c.env, payload.jti);
    if (!isFreshJti) {
      return jsonError(c, 'Google authorization code has already been consumed', 'INVALID_OAUTH_CODE', 401);
    }

    const db = getDb(c.env);
    const user = await db.select().from(usersTable).where(eq(usersTable.id, payload.sub)).get();
    if (!user) {
      return jsonError(c, 'User record not found', 'USER_NOT_FOUND', 404);
    }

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
      subscription: subscription || { planId: 'free', status: 'active' },
    });
  } catch (err: any) {
    console.error('Google exchange error:', err);
    return jsonError(c, err?.message || 'Failed to exchange Google session', 'OAUTH_ERROR', 500);
  }
});

/**
 * POST /api/auth/google/token
 * Direct Google Identity Services (One-Tap / ID Token) verification endpoint.
 */
const idTokenSchema = z.object({
  credential: z.string().min(20, 'Google ID token is required'),
});

googleAuthRoute.post('/google/token', async (c) => {
  try {
    const allowedClientIds = [
      c.env.GOOGLE_CLIENT_ID,
      c.env.GOOGLE_IOS_CLIENT_ID,
      c.env.GOOGLE_ANDROID_CLIENT_ID,
    ].filter((id): id is string => Boolean(id && id.trim()));

    if (allowedClientIds.length === 0) {
      return jsonError(c, 'Google OAuth is not configured on this server', 'GOOGLE_NOT_CONFIGURED', 500);
    }

    const body = await c.req.json();
    const parsed = idTokenSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, 'Invalid Google credential', 'VALIDATION_ERROR', 400);
    }

    const verifyRes = await fetch(
      `https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(parsed.data.credential)}`,
    );
    if (!verifyRes.ok) {
      return jsonError(c, 'Invalid Google ID token', 'INVALID_GOOGLE_TOKEN', 401);
    }

    const info = (await verifyRes.json()) as {
      aud?: string;
      email?: string;
      email_verified?: string | boolean;
      name?: string;
      picture?: string;
    };

    if (!info.aud || !allowedClientIds.includes(info.aud)) {
      return jsonError(c, 'Google token audience mismatch', 'INVALID_GOOGLE_TOKEN', 401);
    }

    const emailVerified = info.email_verified === true || info.email_verified === 'true';
    if (!info.email || !emailVerified) {
      return jsonError(c, 'Google account email is not verified', 'UNVERIFIED_GOOGLE_EMAIL', 401);
    }

    const session = await upsertGoogleUserAndBuildSession(c.env, {
      email: info.email,
      name: info.name,
      picture: info.picture,
    });

    return jsonOk(c, session);
  } catch (err: any) {
    console.error('Google ID token auth error:', err);
    return jsonError(c, err?.message || 'Google authentication failed', 'OAUTH_ERROR', 500);
  }
});
