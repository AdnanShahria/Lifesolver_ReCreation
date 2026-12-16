import { Hono } from 'hono';
import { z } from 'zod';
import { eq } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { usersTable, settingsTable, subscriptionsTable, otpsTable } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { hashPassword, signUserToken } from './crypto';
import { sendEmail } from '../_routers/EmailRouter';
import type { Env, AppVariables } from '../types';

export const registerRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

const registerSchema = z.object({
  name: z.string().trim().min(2, 'Name must be at least 2 characters'),
  email: z.string().trim().email('Invalid email address').toLowerCase(),
  password: z.string().min(8, 'Password must be at least 8 characters')
});

registerRoute.post('/register', async (c) => {
  try {
    const body = await c.req.json();
    const parsed = registerSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid registration input', 'VALIDATION_ERROR', 400);
    }

    const { name, email, password } = parsed.data;
    const db = getDb(c.env);

    // Check if email already registered
    const existing = await db
      .select({ id: usersTable.id })
      .from(usersTable)
      .where(eq(usersTable.email, email))
      .get();

    if (existing) {
      return jsonError(c, 'An account with this email already exists', 'EMAIL_ALREADY_EXISTS', 409);
    }

    // Hash password with Web Crypto PBKDF2 (100k iterations + 16-byte random salt)
    const { hashHex, saltHex } = await hashPassword(password);
    const userId = `usr_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const settingId = `set_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const subId = `sub_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;

    const defaultSettings = {
      id: settingId,
      userId,
      theme: 'dark',
      currency: 'BDT',
      language: 'en',
      notificationsEnabled: 1,
      monthlyBudget: 0,
      dockShortcuts: JSON.stringify(['planner', 'mind', 'finance', 'health'])
    };

    const defaultSubscription = {
      id: subId,
      userId,
      planId: 'free',
      status: 'active'
    };

    // Batch user, settings, and free subscription creation in a single D1 roundtrip
    await db.batch([
      db.insert(usersTable).values({
        id: userId,
        name,
        email,
        passwordHash: hashHex,
        passwordSalt: saltHex,
        preferences: '{}',
        avatarUrl: null,
        isVerified: 0
      }),
      db.insert(settingsTable).values(defaultSettings),
      db.insert(subscriptionsTable).values(defaultSubscription)
    ]);

    const otpCode = Math.floor(100000 + Math.random() * 900000).toString();
    const otpId = `otp_${crypto.randomUUID().replace(/-/g, '').slice(0, 20)}`;
    const expiresAt = new Date(Date.now() + 15 * 60 * 1000).toISOString();

    await db.insert(otpsTable).values({
      id: otpId,
      email,
      otpCode,
      purpose: 'verification',
      expiresAt,
      attempts: 0
    });

    const emailResult = await sendEmail(
      {
        to: email,
        subject: 'Verify your LifeSolver account',
        html: `<div style="font-family:sans-serif;max-width:480px;margin:0 auto;padding:24px;">
        <h2>Verify your email</h2>
        <p>Use this 6-digit code to verify your LifeSolver account:</p>
        <div style="font-size:32px;font-weight:bold;letter-spacing:6px;margin:20px 0;">${otpCode}</div>
        <p style="color:#666;font-size:13px;">This code expires in 15 minutes.</p>
      </div>`
      },
      c.env
    );

    const emailDispatched = emailResult.status === 'sent';
    if (!emailDispatched) {
      console.error(
        `[Auth:Register] OTP email was NOT delivered to ${email} (provider=${emailResult.provider}). Ensure GMAIL_APP_PASSWORD, RESEND_API_KEY, or ORBITMAIL_API_KEY is configured.`
      );
    }

    // Sign JWT Session
    const token = await signUserToken(
      { id: userId, email, name },
      c.env.JWT_SECRET
    );

    return jsonOk(
      c,
      {
        token,
        user: {
          id: userId,
          name,
          email,
          isVerified: false,
          avatarUrl: null
        },
        settings: defaultSettings,
        subscription: {
          planId: 'free',
          status: 'active'
        },
        requiresVerification: true,
        emailDispatched,
        emailProvider: emailResult.provider,
        message: emailDispatched
          ? 'Verification code sent to your email.'
          : 'Account created, but verification email could not be delivered right now. Please tap Resend Code or check email settings.'
      },
      201
    );
  } catch (error: any) {
    console.error('Registration error:', error);
    return jsonError(c, error?.message || 'Failed to complete registration', 'REGISTRATION_ERROR', 500);
  }
});
