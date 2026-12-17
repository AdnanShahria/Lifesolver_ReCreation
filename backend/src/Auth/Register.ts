import { Hono } from 'hono';
import { z } from 'zod';
import { and, eq } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { usersTable, otpsTable } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { generateNumericOtp, hashPassword } from './crypto';
import { sendEmail } from '../_routers/EmailRouter';
import { savePendingRegistration } from './pending_registration';
import type { Env, AppVariables } from '../types';

export const registerRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

const registerSchema = z.object({
  name: z.string().trim().min(2, 'Name must be at least 2 characters'),
  email: z.string().trim().email('Invalid email address').toLowerCase(),
  password: z.string().min(8, 'Password must be at least 8 characters')
});

function buildVerificationEmailHtml(otpCode: string): string {
  return `
    <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 560px; margin: 0 auto; padding: 24px; background: #121212; color: #f4f4f5; border-radius: 16px; border: 1px solid #262626;">
      <div style="margin-bottom: 20px;">
        <span style="font-size: 20px; font-weight: 700; color: #22d3ee; letter-spacing: -0.4px;">LifeSolver</span>
        <span style="font-size: 13px; color: #a1a1aa; margin-left: 8px;">Account Verification</span>
      </div>
      <h2 style="font-size: 20px; font-weight: 600; color: #ffffff; margin: 0 0 10px 0;">Verify your email to create your account</h2>
      <p style="color: #a1a1aa; line-height: 1.6; font-size: 14px; margin: 0;">Enter this 6-digit code in LifeSolver to finish creating your account:</p>
      <div style="margin: 22px 0; text-align: center; background: #171717; padding: 18px; border-radius: 12px; border: 1px solid #3f3f46;">
        <span style="font-family: monospace; font-size: 32px; font-weight: 700; letter-spacing: 8px; color: #22d3ee;">${otpCode}</span>
      </div>
      <p style="color: #71717a; font-size: 12.5px; margin: 0;">This code expires in 15 minutes. No account is created until this code is verified.</p>
    </div>
  `;
}

registerRoute.post('/register', async (c) => {
  try {
    const body = await c.req.json();
    const parsed = registerSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid registration input', 'VALIDATION_ERROR', 400);
    }

    const { name, email, password } = parsed.data;
    const db = getDb(c.env);

    // Check if email is already registered
    const existing = await db
      .select({ id: usersTable.id, isVerified: usersTable.isVerified })
      .from(usersTable)
      .where(eq(usersTable.email, email))
      .get();

    if (existing && Boolean(existing.isVerified)) {
      return jsonError(c, 'An account with this email already exists', 'EMAIL_ALREADY_EXISTS', 409);
    }

    // Hash password with Web Crypto PBKDF2 (100k iterations + 16-byte random salt)
    const { hashHex, saltHex } = await hashPassword(password);

    if (existing) {
      // Legacy unverified account row from prior flow: update credentials, keep unverified until OTP is submitted
      await db
        .update(usersTable)
        .set({
          name,
          passwordHash: hashHex,
          passwordSalt: saltHex
        })
        .where(eq(usersTable.id, existing.id));
    } else {
      // Deferred account creation: hold signup details in KV until OTP verification succeeds
      await savePendingRegistration(c.env, {
        name,
        email,
        passwordHash: hashHex,
        passwordSalt: saltHex,
        createdAt: new Date().toISOString()
      });
    }

    // Clear prior verification OTPs for this email and issue a fresh 6-digit OTP
    await db
      .delete(otpsTable)
      .where(and(eq(otpsTable.email, email), eq(otpsTable.purpose, 'verification')));

    const otpCode = generateNumericOtp();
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
        html: buildVerificationEmailHtml(otpCode)
      },
      c.env
    );

    const emailDispatched = emailResult.status === 'sent';
    if (!emailDispatched) {
      console.error(
        `[Auth:Register] OTP email was NOT delivered to ${email} (provider=${emailResult.provider}). Ensure GMAIL_APP_PASSWORD, RESEND_API_KEY, or ORBITMAIL_API_KEY is configured.`
      );
    }

    return jsonOk(
      c,
      {
        pendingRegistration: !existing,
        requiresVerification: true,
        email,
        name,
        emailDispatched,
        emailProvider: emailResult.provider,
        message: emailDispatched
          ? 'Verification code sent to your email. Enter the 6-digit code to create your account.'
          : 'Verification email could not be delivered right now. Tap Resend code to retry.'
      },
      201
    );
  } catch (error: any) {
    console.error('Registration error:', error);
    return jsonError(c, error?.message || 'Failed to initiate registration', 'REGISTRATION_ERROR', 500);
  }
});
