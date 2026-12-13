import type { Context, Next } from 'hono';
import jwt from '@tsndr/cloudflare-worker-jwt';
import { getCookie } from 'hono/cookie';
import { jsonError } from './response';
import type { Env, AppVariables } from '../types';

function getAllowedAdminEmails(env: Env): Set<string> {
  const allowlist = new Set<string>();
  if (env.ADMIN_EMAILS) {
    for (const raw of env.ADMIN_EMAILS.split(',')) {
      const normalized = raw.trim().toLowerCase();
      if (normalized) {
        allowlist.add(normalized);
      }
    }
  }
  // Only allow GMAIL_USER fallback outside production when ADMIN_EMAILS isn't configured
  if (env.ENVIRONMENT !== 'production' && allowlist.size === 0) {
    const gmailOwner = (env as { GMAIL_USER?: string }).GMAIL_USER?.trim()?.toLowerCase();
    if (gmailOwner) {
      allowlist.add(gmailOwner);
    }
  }
  return allowlist;
}

export async function adminMiddleware(c: Context<{ Bindings: Env; Variables: AppVariables }>, next: Next) {
  const sessionCookie = getCookie(c, 'ls_adm_session');
  const authHeader = c.req.header('Authorization');
  const bearerToken =
    authHeader && authHeader.startsWith('Bearer ') ? authHeader.substring(7).trim() : '';

  if (!sessionCookie && !bearerToken) {
    return jsonError(c, 'Admin authentication required', 'UNAUTHORIZED', 401);
  }

  // 1. Try HMAC-JWT `ls_adm_session` cookie
  if (sessionCookie) {
    try {
      const isValid = await jwt.verify(sessionCookie, c.env.ADMIN_SESSION_SECRET);
      if (isValid) {
        const { payload } = jwt.decode<{ role?: string; adminId?: string; email?: string; exp?: number }>(sessionCookie);
        if (typeof payload?.exp !== 'number' || payload.role !== 'admin') {
          if (!bearerToken) {
            return jsonError(c, 'Insufficient privileges', 'FORBIDDEN', 403);
          }
        } else {
          c.set('adminId', payload.adminId || 'admin');
          if (payload.email) {
            c.set('adminEmail', payload.email.trim().toLowerCase());
          }
          await next();
          return;
        }
      } else if (!bearerToken) {
        return jsonError(c, 'Admin session expired or invalid', 'UNAUTHORIZED', 401);
      }
    } catch {
      if (!bearerToken) {
        return jsonError(c, 'Admin session expired or invalid', 'UNAUTHORIZED', 401);
      }
    }
  }

  // 2. Try standard Bearer JWT against ADMIN_EMAILS / GMAIL_USER allowlist
  if (bearerToken) {
    try {
      const isValid = await jwt.verify(bearerToken, c.env.JWT_SECRET);
      if (!isValid) {
        return jsonError(c, 'Invalid or expired token', 'UNAUTHORIZED', 401);
      }

      const { payload } = jwt.decode<{ sub?: string; email?: string; purpose?: string }>(bearerToken);
      if (!payload?.sub || !payload?.email) {
        return jsonError(c, 'Invalid token payload', 'UNAUTHORIZED', 401);
      }
      if (payload.purpose !== 'session') {
        return jsonError(c, 'Invalid token type', 'UNAUTHORIZED', 401);
      }

      const normalizedEmail = payload.email.trim().toLowerCase();
      const allowlist = getAllowedAdminEmails(c.env);
      if (!allowlist.has(normalizedEmail)) {
        return jsonError(c, 'Super Admin privileges required for this account', 'FORBIDDEN', 403);
      }

      c.set('adminId', payload.sub);
      c.set('adminEmail', normalizedEmail);
      await next();
      return;
    } catch {
      return jsonError(c, 'Admin authentication failure', 'UNAUTHORIZED', 401);
    }
  }

  return jsonError(c, 'Admin authentication required', 'UNAUTHORIZED', 401);
}
