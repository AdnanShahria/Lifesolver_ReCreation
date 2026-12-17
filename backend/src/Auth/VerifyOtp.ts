import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, desc } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { otpsTable, usersTable, settingsTable, subscriptionsTable } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { signUserToken, timingSafeEqual } from './crypto';
import {
  buildDefaultUserRecords,
  deletePendingRegistration,
  getPendingRegistration
} from './pending_registration';
import type { Env, AppVariables } from '../types';

export const verifyOtpRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

const verifyOtpSchema = z.object({
  email: z.string().trim().email('Invalid email address').toLowerCase(),
  otpCode: z.string().trim().length(6, 'Verification code must be 6 digits'),
  purpose: z.enum(['verification', 'reset_password', 'detox']).default('verification')
});

verifyOtpRoute.post('/verify-otp', async (c) => {
  try {
    const body = await c.req.json();
    const parsed = verifyOtpSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid OTP payload', 'VALIDATION_ERROR', 400);
    }

    const { email, otpCode, purpose } = parsed.data;
    const db = getDb(c.env);

    // Fetch the latest OTP record for this email and purpose
    const otpRecord = await db
      .select()
      .from(otpsTable)
      .where(and(eq(otpsTable.email, email), eq(otpsTable.purpose, purpose)))
      .orderBy(desc(otpsTable.createdAt))
      .get();

    if (!otpRecord) {
      return jsonError(c, 'No active verification code found for this account', 'OTP_NOT_FOUND', 400);
    }

    // Check expiration
    const isExpired = new Date(otpRecord.expiresAt).getTime() < Date.now();
    if (isExpired) {
      await db.delete(otpsTable).where(eq(otpsTable.id, otpRecord.id));
      return jsonError(c, 'Verification code has expired. Please request a new one.', 'OTP_EXPIRED', 400);
    }

    // Check maximum attempts (5 max)
    if ((otpRecord.attempts ?? 0) >= 5) {
      await db.delete(otpsTable).where(eq(otpsTable.id, otpRecord.id));
      return jsonError(c, 'Too many incorrect attempts. Please request a new code.', 'MAX_ATTEMPTS_EXCEEDED', 400);
    }

    // Timing-safe match check
    const isMatch = timingSafeEqual(otpRecord.otpCode, otpCode);
    if (!isMatch) {
      // Increment attempts
      await db
        .update(otpsTable)
        .set({ attempts: (otpRecord.attempts ?? 0) + 1 })
        .where(eq(otpsTable.id, otpRecord.id));

      const remaining = 4 - (otpRecord.attempts ?? 0);
      return jsonError(
        c,
        `Incorrect verification code. ${remaining > 0 ? remaining + ' attempt(s) remaining.' : 'Code invalidated.'}`,
        'INVALID_OTP',
        400
      );
    }

    if (purpose === 'verification') {
      const existingUser = await db
        .select()
        .from(usersTable)
        .where(eq(usersTable.email, email))
        .get();

      if (!existingUser) {
        const pending = await getPendingRegistration(c.env, email);
        if (!pending) {
          await db.delete(otpsTable).where(eq(otpsTable.id, otpRecord.id));
          return jsonError(
            c,
            'Your signup session expired. Please create your account again.',
            'REGISTRATION_EXPIRED',
            400
          );
        }

        const userId = `usr_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
        const { defaultSettings, defaultSubscription } = buildDefaultUserRecords(userId);

        await db.batch([
          db.insert(usersTable).values({
            id: userId,
            name: pending.name,
            email: pending.email,
            passwordHash: pending.passwordHash,
            passwordSalt: pending.passwordSalt,
            preferences: '{}',
            avatarUrl: null,
            isVerified: 1
          }),
          db.insert(settingsTable).values(defaultSettings),
          db.insert(subscriptionsTable).values(defaultSubscription)
        ]);

        await deletePendingRegistration(c.env, email);
        await db.delete(otpsTable).where(eq(otpsTable.id, otpRecord.id));

        const token = await signUserToken(
          { id: userId, email: pending.email, name: pending.name },
          c.env.JWT_SECRET
        );

        return jsonOk(c, {
          verified: true,
          purpose,
          token,
          user: {
            id: userId,
            name: pending.name,
            email: pending.email,
            isVerified: true,
            avatarUrl: null
          },
          settings: defaultSettings,
          subscription: defaultSubscription,
          message: 'Account created and verified successfully.'
        });
      }

      // Legacy unverified user row: mark verified and issue session token
      await db
        .update(usersTable)
        .set({ isVerified: 1 })
        .where(eq(usersTable.id, existingUser.id));

      await deletePendingRegistration(c.env, email);
      await db.delete(otpsTable).where(eq(otpsTable.id, otpRecord.id));

      const [token, settings, subscription] = await Promise.all([
        signUserToken(
          { id: existingUser.id, email: existingUser.email, name: existingUser.name },
          c.env.JWT_SECRET
        ),
        db.select().from(settingsTable).where(eq(settingsTable.userId, existingUser.id)).get(),
        db.select().from(subscriptionsTable).where(eq(subscriptionsTable.userId, existingUser.id)).get()
      ]);

      return jsonOk(c, {
        verified: true,
        purpose,
        token,
        user: {
          id: existingUser.id,
          name: existingUser.name,
          email: existingUser.email,
          isVerified: true,
          avatarUrl: existingUser.avatarUrl
        },
        settings: settings || null,
        subscription: subscription || { planId: 'free', status: 'active' },
        message: 'Email verified successfully.'
      });
    }

    // Delete used OTP for non-registration purposes (reset_password, detox)
    await db.delete(otpsTable).where(eq(otpsTable.id, otpRecord.id));

    return jsonOk(c, {
      verified: true,
      purpose,
      message: 'Code validated.'
    });
  } catch (error: any) {
    console.error('Verify OTP error:', error);
    return jsonError(c, error?.message || 'Failed to verify code', 'VERIFICATION_ERROR', 500);
  }
});
