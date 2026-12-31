// Binding types (DB, KV, R2_BUCKET, AI, VECTORIZE_INDEX, NOTIFICATION_QUEUE, ASSETS)
// are generated from wrangler.jsonc into worker-configuration.d.ts via `pnpm --filter @lifesolver/backend types`.
type DashboardManagedVarKeys =
  | 'ENVIRONMENT'
  | 'FRONTEND_URL'
  | 'DB_PRIMARY'
  | 'DB_REPLICA'
  | 'TURSO_URL'
  | 'AI_PROVIDER'
  | 'AI_FALLBACK'
  | 'IMAGE_PROVIDER'
  | 'EMAIL_PROVIDER'
  | 'VECTOR_PROVIDER'
  | 'PAYMENT_PROVIDER'
  | 'GMAIL_USER'
  | 'GMAIL_FROM_NAME'
  | 'GOOGLE_CLIENT_ID'
  | 'GOOGLE_CLIENT_SECRET'
  | 'ORBITMAIL_URL'
  | 'ORBITMAIL_API_URL'
  | 'ORBITMAIL_API_KEY'
  | 'ORBITMAIL_DEFAULT_SENDER_NAME'
  | 'ORBITMAIL_FROM'
  | 'ORBITMAIL_FROM_EMAIL';

export interface Env extends Omit<CloudflareEnv, DashboardManagedVarKeys> {
  // Secrets & runtime vars managed in Cloudflare Dashboard (production, preserved via `keep_vars: true`)
  // or `backend/.dev.vars` (local dev)
  ENVIRONMENT?: string;
  FRONTEND_URL?: string;
  DB_PRIMARY?: string;
  DB_REPLICA?: string;
  TURSO_URL?: string;
  AI_PROVIDER?: string;
  AI_FALLBACK?: string;
  IMAGE_PROVIDER?: string;
  EMAIL_PROVIDER?: string;
  VECTOR_PROVIDER?: string;
  PAYMENT_PROVIDER?: string;
  GMAIL_USER?: string;
  GMAIL_FROM_NAME?: string;
  ORBITMAIL_DEFAULT_SENDER_NAME?: string;
  JWT_SECRET: string;
  ADMIN_SESSION_SECRET: string;
  GROQ_API_KEY?: string;
  GROQ_MODEL?: string;
  OPENAI_API_KEY?: string;
  ANTHROPIC_API_KEY?: string;
  HUGGINGFACE_API_KEY?: string;
  R2_PUBLIC_URL?: string;
  IMGBB_API_KEY?: string;
  RESEND_API_KEY?: string;
  GMAIL_APP_PASSWORD?: string;
  SENDPULSE_API_USER?: string;
  SENDPULSE_API_KEY?: string;
  STRIPE_SECRET_KEY?: string;
  STRIPE_WEBHOOK_SECRET?: string;
  TURSO_AUTH_TOKEN?: string;
  GOOGLE_CLIENT_ID?: string;
  GOOGLE_CLIENT_SECRET?: string;
  GOOGLE_IOS_CLIENT_ID?: string;
  GOOGLE_ANDROID_CLIENT_ID?: string;
  ADMIN_EMAILS?: string;
  ORBITMAIL_URL?: string;
  ORBITMAIL_API_URL?: string;
  ORBITMAIL_API_KEY?: string;
  ORBITMAIL_FROM?: string;
  ORBITMAIL_FROM_EMAIL?: string;
  ORBITMAIL_FROM_NAME?: string;
  PASSKEY_RP_ID?: string;
  PASSKEY_RP_NAME?: string;
}

export interface UserPlan {
  plan: 'free' | 'pro' | 'elite';
  status: string;
  limits: {
    tasks: number;
    habits: number;
    notes: number;
    vault_storage_mb: number;
    ai_calls_per_day: number;
  };
  features: {
    ai_chat: boolean;
    flashcards: boolean;
    vault: boolean;
    extension_sync: boolean;
  };
}

export interface AppVariables {
  userId?: string;
  userEmail?: string;
  adminId?: string;
  adminEmail?: string;
  userPlan?: UserPlan;
}
