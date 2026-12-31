# LifeSolver Rehosting Guide (New Cloudflare Account & Main Domain)

A practical, step-by-step guide to migrating **LifeSolver** (`lifesolver-recreation`) to a brand-new Cloudflare account and pointing it to your main domain, with minimal downtime and full rollback safety.

> **সংক্ষিপ্ত সারসংক্ষেপ (Bangla Summary):** এই গাইডে দেখানো হয়েছে কীভাবে নতুন Cloudflare অ্যাকাউন্টে LifeSolver-এর Single-Worker Stack (Backend API + Frontend Static Assets), D1, KV, R2, Vectorize, Queue, Secrets এবং Custom Domain সেটআপ করবেন, ডেটা মাইগ্রেট করবেন, এবং Google OAuth ও Flutter APK আপডেট করবেন।

---

## Architecture Note (How LifeSolver Is Hosted)

LifeSolver uses a **single Cloudflare Worker** architecture configured in [`backend/wrangler.jsonc`](../backend/wrangler.jsonc):

- **Worker name:** `lifesolver-recreation`
- **Entrypoint:** `backend/src/index.ts` (Hono API router)
- **Frontend SPA:** Built from `frontend/` into `frontend/dist` and served directly via Cloudflare Workers **Static Assets** (`binding: "ASSETS"`, `run_worker_first: false`).
- **Database:** Cloudflare D1 (`lifesolver-d1`) as primary (`DB_PRIMARY: "d1"`), with optional Turso libSQL replica (`DB_REPLICA: "turso"`).
- **Migrations directory:** `../database/migrations` (relative to `backend/`).
- **Cron trigger:** `0 1 * * *` (consolidated into 1 slot to stay inside Cloudflare Free plan's 5-cron/account quota).

> **টিপস:** এখানে আলাদা Cloudflare Pages প্রজেক্টের দরকার নেই—একটি Worker থেকেই ফ্রন্টএন্ড ও `/api/*`, `/adm/api/*` ব্যাকএন্ড সার্ভ হয়। চাইলে আলাদা Pages-এ হোস্ট করাও সম্ভব (Step 6-এ উভয় অপশন দেওয়া আছে)।

---

## Prerequisites & Current Inventory

### Tools required
- Node.js `22.x` and `pnpm` (`10.33.0` as used in CI)
- Wrangler CLI v4+ (`backend/package.json` uses `"wrangler": "^4.174.0"`)
- Access to:
  - Old Cloudflare account (only if exporting existing D1 / R2 data)
  - New Cloudflare account + DNS zone for your `<main-domain>` (e.g. `example.com` or `lifesolver.example.com`)
  - Google Cloud Console (OAuth 2.0 credentials)
  - Optional: Turso, Groq, Stripe, OrbitMail / Gmail / Resend accounts
  - Flutter SDK (`3.50.3` in CI) if rebuilding the Android APK

### Current Account-Specific Bindings (`backend/wrangler.jsonc`)

| Resource Type | Binding Name | Current Name / Value in Repo | Must Change on New Account? |
| --- | --- | --- | --- |
| Worker | — | `lifesolver-recreation` | Optional (keep name or rename) |
| D1 Database | `DB` | `lifesolver-d1` / `e8e10bd0-7d62-4f4d-a775-5d488b21a0b8` | **YES** (new `database_id`) |
| KV Namespace | `KV` | `57275317c39940e3b23366f6d090d47b` | **YES** (new `id`) |
| R2 Bucket | `R2_BUCKET` | `lifesolver-r2` | **YES** (create in new account; bucket names are per-account) |
| Workers AI | `AI` | `{ "binding": "AI" }` | No ID needed (auto-bound) |
| Vectorize Index | `VECTORIZE_INDEX` | `lifesolver-notes` | **YES** (create in new account) |
| Queue (Producer) | `NOTIFICATION_QUEUE` | `lifesolver-notifications` | **YES** (create in new account; requires Workers Paid or queue-enabled plan) |
| Static Assets | `ASSETS` | `../frontend/dist` | No change |
| Cron Trigger | — | `0 1 * * *` | No change |

### Current Hardcoded Domain / URL References to Update

Check and update these places if you change from `lifesolver.orbitsaas.cloud` to `<main-domain>`:

| File | Current Value | Purpose |
| --- | --- | --- |
| [`backend/wrangler.jsonc`](../backend/wrangler.jsonc) | `"FRONTEND_URL": "https://lifesolver.orbitsaas.cloud"` | Runtime CORS, OAuth origin, client-config |
| [`backend/wrangler.jsonc`](../backend/wrangler.jsonc) | `ORBITMAIL_URL`, `ORBITMAIL_API_URL`, `ORBITMAIL_FROM*`, `GMAIL_USER` | Outbound email sender settings |
| [`backend/src/index.ts`](../backend/src/index.ts) | Fallback `'https://lifesolver.orbitsaas.cloud'` in `apiCors` | Fallback CORS origin |
| [`backend/src/_routers/EmailRouter.ts`](../backend/src/_routers/EmailRouter.ts) | `EHLO lifesolver.orbitsaas.cloud` & OrbitMail defaults | SMTP HELO & email defaults |
| [`flutter/lib/_core/env.dart`](../flutter/lib/_core/env.dart) | `productionApiBaseUrl = 'https://lifesolver.orbitsaas.cloud'` | Default release API URL |
| [`.github/workflows/release-apk.yml`](../.github/workflows/release-apk.yml) | `downloadUrl: "https://lifesolver.orbitsaas.cloud/api/system/download-apk"` | OTA `version.json` download URL |
| [`extension/src/content/content.ts`](../extension/src/content/content.ts) | `host.endsWith('orbitsaas.cloud')` | Chrome extension host match |
| [`scripts/app.ps1`](../scripts/app.ps1) | `$ProdApiUrl` & `downloadUrl` | Local helper/release script |
| [`scripts/flutter-emulator.js`](../scripts/flutter-emulator.js) | Console log URL | Dev launcher log |
| [`frontend/src/Landing/LandingPage.tsx`](../frontend/src/Landing/LandingPage.tsx) | Footer link `https://orbitsaas.cloud` | Branding link (optional) |

---

## Step 1: Create New Cloudflare Account & Log In with Wrangler

1. Sign up at [dash.cloudflare.com](https://dash.cloudflare.com) and add your main domain (`<main-domain>`) to the account, updating nameservers at your registrar until DNS status is **Active**.
2. Install dependencies (from repo root):
   ```bash
   pnpm install --frozen-lockfile
   ```
3. Log out of the old account (if logged in) and authenticate Wrangler with the **new** account:
   ```bash
   cd backend
   npx wrangler logout
   npx wrangler login
   npx wrangler whoami
   ```
   Copy your new **Account ID** from the `whoami` output (or Cloudflare Dashboard sidebar).

> **টিপস (CI/CD এর জন্য):** GitHub Actions (`.github/workflows/db-sync.yml` এবং `release-apk.yml`) এর জন্য নতুন অ্যাকাউন্টে একটি API Token তৈরি করে (D1 Edit, R2 Edit, Workers Scripts Edit পারমিশনসহ) GitHub repository secrets-এ `CLOUDFLARE_API_TOKEN` এবং `CLOUDFLARE_ACCOUNT_ID` আপডেট করুন।

---

## Step 2: Provision D1, KV, R2, Vectorize, and Queue

Run all commands inside `backend/` while logged into the **new** Cloudflare account:

```bash
cd backend

# 1. Create D1 Database
npx wrangler d1 create lifesolver-d1
# -> Save the printed database_id!

# 2. Create KV Namespace
npx wrangler kv namespace create KV
# -> Save the printed namespace id!

# 3. Create R2 Bucket (for uploads, mind files & Android APK OTA releases)
npx wrangler r2 bucket create lifesolver-r2

# 4. Create Vectorize Index (for semantic search on notes)
# Match dimensions/metric to your embedding model (verify current index if migrating)
npx wrangler vectorize create lifesolver-notes --dimensions=768 --metric=cosine

# 5. Create Queue (requires Cloudflare Queues enabled on the account)
npx wrangler queues create lifesolver-notifications
```

> **নোট (Free Plan):** যদি নতুন অ্যাকাউন্টে Queues চালু না থাকে, তবে Workers Paid প্ল্যান ($5/mo) চালু করুন অথবা অস্থায়ীভাবে `wrangler.jsonc` থেকে `queues` ব্লক বাদ দিন (নোট: `probe`-এ `queue: false` দেখাবে)।

Now update [`backend/wrangler.jsonc`](../backend/wrangler.jsonc):
- Replace `d1_databases[0].database_id` with the new D1 `database_id`.
- Replace `kv_namespaces[0].id` with the new KV namespace `id`.
- Update `vars.FRONTEND_URL` to `https://<main-domain>` (e.g. `https://lifesolver.example.com`).
- Update `vars.TURSO_URL` (if using a new Turso replica) and email sender `vars` (`ORBITMAIL_*`, `GMAIL_USER`).

Regenerate TypeScript Worker binding types:
```bash
pnpm --filter @lifesolver/backend types
```

---

## Step 3: Run Migrations & Optional Data Export/Import from Old Account

### Option A: Fresh Empty Database (Apply Migrations)

Migrations live in [`database/migrations/`](../database/migrations/) (`0000_silky_tarot.sql` through `0012_passkeys.sql`).

```bash
cd backend
npx wrangler d1 migrations apply lifesolver-d1 --remote
```

Or using Drizzle Kit (requires `CLOUDFLARE_ACCOUNT_ID`, `CLOUDFLARE_D1_DATABASE_ID`, and `CLOUDFLARE_D1_API_TOKEN` in env, per [`database/drizzle.config.ts`](../database/drizzle.config.ts)):
```bash
pnpm --filter @lifesolver/database push
```

If you also use Turso as replica (`database/drizzle.turso.config.ts`):
```bash
pnpm --filter @lifesolver/database push:turso
```

### Option B: Migrate Existing Data from Old Account

> **সতর্কতা:** এক্সপোর্ট করার আগে পুরনো অ্যাকাউন্ট থেকে `wrangler login` অথবা আলাদা `CLOUDFLARE_API_TOKEN` ব্যবহার করুন।

```bash
# 1. Export full schema + data from OLD account
cd backend
npx wrangler d1 export lifesolver-d1 --remote --output=../backup-lifesolver-d1.sql

# 2. Switch Wrangler auth to NEW account
npx wrangler logout
npx wrangler login
npx wrangler whoami

# 3. Import SQL into NEW account's D1 database
npx wrangler d1 execute lifesolver-d1 --remote --file=../backup-lifesolver-d1.sql

# 4. Mark migrations as applied if needed, then verify any newer migrations
npx wrangler d1 migrations list lifesolver-d1 --remote
```

**Optional R2 file migration** (user uploads & latest APKs):
- Download critical objects (e.g. `releases/lifesolver-latest.apk`, `releases/lifesolver-armeabi-v7a.apk`, `releases/version.json`) via Wrangler or an S3-compatible tool like `rclone` using R2 S3 credentials, then upload them to the new `lifesolver-r2` bucket:
  ```bash
  npx wrangler r2 object put lifesolver-r2/releases/lifesolver-latest.apk --file=./lifesolver-latest.apk --remote
  npx wrangler r2 object put lifesolver-r2/releases/version.json --file=./version.json --remote
  ```
- Keep `backup-lifesolver-d1.sql` offline in a safe place (and **never** commit it to git).

---

## Step 4: Set Worker Secrets (`wrangler secret put`)

Secrets listed in [`backend/.dev.vars.example`](../backend/.dev.vars.example) and [`backend/src/types.ts`](../backend/src/types.ts) must be uploaded to the new Worker. Run from `backend/`:

### Required Core Secrets
```bash
npx wrangler secret put JWT_SECRET
npx wrangler secret put ADMIN_SESSION_SECRET
npx wrangler secret put ADMIN_EMAILS          # comma-separated super-admin emails
```

> **নিরাপত্তা টিপস:** নতুন অ্যাকাউন্টে যাওয়ার সময় `JWT_SECRET` ও `ADMIN_SESSION_SECRET` নতুন র‍্যান্ডম ভ্যালু দিয়ে সেট করুন (এতে পুরনো সেশন টোকেন বাতিল হবে, অথবা ইউজারদের লগইন চালু রাখতে চাইলে পুরনো ভ্যালু ব্যবহার করুন)।

### Google OAuth 2.0 Secrets
```bash
npx wrangler secret put GOOGLE_CLIENT_ID
npx wrangler secret put GOOGLE_CLIENT_SECRET
# Optional mobile native client IDs:
npx wrangler secret put GOOGLE_IOS_CLIENT_ID
npx wrangler secret put GOOGLE_ANDROID_CLIENT_ID
```

### AI Provider Secrets (pick what you use)
```bash
npx wrangler secret put GROQ_API_KEY          # primary (AI_PROVIDER=groq)
npx wrangler secret put OPENAI_API_KEY        # optional
npx wrangler secret put ANTHROPIC_API_KEY     # optional
npx wrangler secret put HUGGINGFACE_API_KEY   # optional
```

### Email Provider Secrets (OrbitMail / Gmail SMTP / Resend / SendPulse)
```bash
npx wrangler secret put ORBITMAIL_API_KEY     # primary when OrbitMail is configured
npx wrangler secret put GMAIL_APP_PASSWORD    # 16-char Gmail app password
npx wrangler secret put RESEND_API_KEY        # fallback
npx wrangler secret put SENDPULSE_API_USER    # optional
npx wrangler secret put SENDPULSE_API_KEY     # optional
```

### Storage, Database Replica & Billing Secrets
```bash
npx wrangler secret put R2_PUBLIC_URL         # e.g. https://<main-domain>/cdn (or custom R2 domain)
npx wrangler secret put IMGBB_API_KEY         # optional
npx wrangler secret put TURSO_AUTH_TOKEN      # if DB_REPLICA=turso
npx wrangler secret put STRIPE_SECRET_KEY     # if using Stripe billing
npx wrangler secret put STRIPE_WEBHOOK_SECRET # update webhook URL in Stripe dashboard too
```

Verify all secret names are present:
```bash
npx wrangler secret list
```

---

## Step 5: Deploy Backend Worker & Attach Custom Domain / Route

1. Build the frontend first so `frontend/dist` exists for the Worker's `assets` binding, and run checks:
   ```bash
   pnpm --filter @lifesolver/frontend build
   pnpm --filter @lifesolver/backend check
   ```
2. Deploy the Worker (Backend API + Frontend Static Assets together):
   ```bash
   pnpm --filter @lifesolver/backend run deploy
   ```
   (Or run the monorepo script [`scripts/deploy.js`](../scripts/deploy.js) once `CLOUDFLARE_D1_API_TOKEN` is exported.)
3. Attach your **Custom Domain** in Cloudflare Dashboard:
   - Go to **Workers & Pages** → `lifesolver-recreation` → **Settings** → **Domains & Routes** → **Add** → **Custom Domain**.
   - Recommended (Single-Worker setup): attach **`<main-domain>`** (e.g. `lifesolver.example.com` or apex `example.com`).
   - Alternative (Split API/UI): attach **`api.<main-domain>`** to the Worker (see Step 6 Option B).
   - Cloudflare automatically creates the DNS record and provisions the SSL/TLS certificate.

> **নোট:** চাইলে `backend/wrangler.jsonc`-এ `"routes"` যোগ করেও ডিক্লারেটিভভাবে কাস্টম ডোমেইন যুক্ত করা যায়:
> ```jsonc
> "routes": [
>   { "pattern": "<main-domain>", "custom_domain": true }
> ]
> ```

---

## Step 6: Frontend Deployment, Main Domain & CORS Configuration

### Option A: Single-Worker Static Assets (Default / Recommended)
- Already completed in Step 5! Both `https://<main-domain>/` (SPA) and `https://<main-domain>/api/*` (Worker API) run on the **same origin**, which avoids cross-origin cookie issues for OAuth and admin sessions.
- Ensure `backend/wrangler.jsonc` has:
  ```jsonc
  "vars": {
    "FRONTEND_URL": "https://<main-domain>"
  }
  ```
- Also update the fallback string in [`backend/src/index.ts`](../backend/src/index.ts) (`apiCors`) from `'https://lifesolver.orbitsaas.cloud'` to `'https://<main-domain>'`.

### Option B: Separate Frontend (Cloudflare Pages / External Host)
If you ever split frontend to Cloudflare Pages (or another static host):
1. Build command: `pnpm --filter @lifesolver/frontend build`
2. Output directory: `frontend/dist`
3. Attach `<main-domain>` to the Pages project and `api.<main-domain>` to the Worker.
4. Set `FRONTEND_URL` in the Worker to `https://<main-domain>` so `apiCors` in [`backend/src/index.ts`](../backend/src/index.ts) allows browser requests with `credentials: true`.
5. Note: Currently `frontend/vite.config.ts` proxies `/api` and `/adm/api` in local dev (`127.0.0.1:8788`) and production uses same-origin relative `/api/*` calls. If splitting origins, add a `VITE_API_URL=https://api.<main-domain>` build-time env var and wire it into the frontend API client base URL.

---

## Step 7: Update Google OAuth, Passkey (if added), Extension & Flutter APK

### 7.1 Google OAuth 2.0 (Google Cloud Console)
Based on [`backend/src/Auth/GoogleAuth.ts`](../backend/src/Auth/GoogleAuth.ts), the backend computes:
```ts
const redirectUri = `${origin}/api/auth/google/callback`;
```
In **Google Cloud Console → APIs & Services → Credentials → OAuth 2.0 Client ID**:
- **Authorized JavaScript origins:**
  - `https://<main-domain>`
  - Keep `http://localhost:5173` and `http://127.0.0.1:5173` for local dev
- **Authorized redirect URIs:**
  - `https://<main-domain>/api/auth/google/callback`
  - Keep `http://localhost:5173/api/auth/google/callback` for local dev
- Mobile browser PKCE uses the custom scheme `lifesolver://auth/callback` (no domain change needed there, only the HTTPS callback URL above).

### 7.2 Passkey / WebAuthn (`PASSKEY_RP_ID` & `PASSKEY_RP_NAME`)
- **Current repo status:** ES256 (ECDSA P-256) WebAuthn passkeys are live under [`backend/src/Auth/Passkey.ts`](../backend/src/Auth/Passkey.ts) (`/api/auth/passkey/*`, backed by migration `0012_passkeys.sql`).
- Set the following in `backend/wrangler.jsonc` (`vars`) or via `wrangler secret put` (defined in [`backend/src/types.ts`](../backend/src/types.ts)):
  - `PASSKEY_RP_ID` — `<main-domain>` (hostname only, no `https://` or path, e.g. `lifesolver.example.com`)
  - `PASSKEY_RP_NAME` — display name shown by the authenticator (e.g. `LifeSolver`)
- Note: Existing passkeys bound to an old domain (`orbitsaas.cloud`) **cannot** be transferred across different registrable domains; users will need to register a new passkey after cutover.

### 7.3 Chrome Extension (if used)
- Update the host check in [`extension/src/content/content.ts`](../extension/src/content/content.ts) to include `<main-domain>`, rebuild, and reload the extension.

### 7.4 Flutter Mobile App API Base URL & Rebuild APK
1. Update `productionApiBaseUrl` in [`flutter/lib/_core/env.dart`](../flutter/lib/_core/env.dart):
   ```dart
   static const String productionApiBaseUrl = 'https://<main-domain>';
   ```
   *(You can also override it at build time without editing code using `--dart-define=API_BASE_URL=https://<main-domain>`.)*
2. Update `downloadUrl` in [`.github/workflows/release-apk.yml`](../.github/workflows/release-apk.yml) to:
   `https://<main-domain>/api/system/download-apk`
3. Build release APKs (per-ABI, matching CI):
   ```bash
   cd flutter
   flutter pub get
   flutter build apk --release --split-per-abi \
     --dart-define=USE_PROD_API=true \
     --dart-define=API_BASE_URL=https://<main-domain>
   ```
4. Upload the new APKs and updated `version.json` to the new account's `lifesolver-r2` bucket (or push to `main` after updating GitHub secrets so `release-apk.yml` uploads automatically):
   ```bash
   cd ../backend
   npx wrangler r2 object put lifesolver-r2/releases/lifesolver-latest.apk --file=../flutter/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk --remote
   npx wrangler r2 object put lifesolver-r2/releases/lifesolver-armeabi-v7a.apk --file=../flutter/build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk --remote
   npx wrangler r2 object put lifesolver-r2/releases/version.json --file=../version.json --remote
   ```

---

## Step 8: Backup & Disaster Recovery

> **ব্যাকআপ ও অফলাইন নিরাপত্তা (Bangla Note):** Cloudflare সাময়িকভাবে ডাউন বা অ্যাকাউন্ট ব্লক হলেও ব্যবহারকারীর কাজ সাথে সাথে থেমে যায় না।

### Why Users Keep Working Offline
LifeSolver already ships client-side persistence in both web and mobile apps:
- **Web SPA (`frontend/src/_core/offline/`):**
  - `idbPersister.ts` — persists TanStack Query cache in IndexedDB (`idb-keyval`)
  - `draftStore.ts` — preserves unsaved note/task drafts locally
  - `syncQueue.ts` — queues offline mutations to replay once connectivity/API returns
  - `crossTabSync.ts` — keeps open browser tabs in sync
  - `sw.js` (stamped per build by `frontend/vite.config.ts`) — caches static app shell for offline loading
- **Flutter App (`flutter/lib/_core/offline/`):**
  - Local offline storage & sync queue so users can keep viewing and editing locally when the server is unreachable.

### Regular D1 Backup Commands (Run Weekly / Before Major Deploys)
```bash
# Export full D1 database (schema + data) to a timestamped local file
cd backend
npx wrangler d1 export lifesolver-d1 --remote --output="../backups/d1-$(date +%Y%m%d).sql"
```
On Windows PowerShell:
```powershell
cd backend
$stamp = Get-Date -Format "yyyyMMdd-HHmm"
npx wrangler d1 export lifesolver-d1 --remote --output="..\backups\d1-$stamp.sql"
```

### If the Cloudflare Account Is Banned or Unavailable
1. Keep **Turso replica** enabled (`DB_REPLICA: "turso"`) and up to date via `.github/workflows/db-sync.yml`.
2. Keep encrypted **off-Cloudflare copies** of:
   - Latest `d1-*.sql` dump
   - R2 release APKs / critical user files
   - Your secrets backup (password manager — **never** in git)
   - Android release keystore (`release.jks` + passwords) so future APKs can still update installed apps without signature mismatch
3. Spin up a fresh Cloudflare account using Steps 1–7, import the latest `d1-*.sql`, and repoint `<main-domain>` DNS. Since users' browsers/phones hold local caches in IndexedDB / local storage, recovery is fast and safe.

---

## Verification Checklist After Cutover

- [ ] `https://<main-domain>/api/system/probe` returns `status: "online"` and all expected bindings are `true` (`db`, `kv`, `r2`, `ai`, `vectorize`, `queue`, `assets`).
- [ ] `https://<main-domain>/api/system/client-config` shows the new `apiBaseUrl` (`https://<main-domain>`), `auth.google.enabled: true`, and `features.orbitmail: true` (if email configured).
- [ ] `https://<main-domain>/` loads the web SPA with valid HTTPS and zero console/CORS errors.
- [ ] Email/password login and signup work (and OTP/verification email arrives if enabled).
- [ ] Google OAuth login completes cleanly on both Web (`https://<main-domain>/api/auth/google/callback`) and Mobile (`lifesolver://auth/callback`).
- [ ] Admin routes (`/adm/api/*`) accept authorized `ADMIN_EMAILS` and reject unauthorized users.
- [ ] R2 works: file upload/read succeeds, and `https://<main-domain>/api/system/app-version` + `/api/system/download-apk` serve the latest APK.
- [ ] GitHub Actions secrets updated (`CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`, and `TURSO_*` if used).
- [ ] Flutter APK rebuilt and tested against `https://<main-domain>` with offline mode toggle verified.
- [ ] Old Cloudflare account kept in read-only standby for 48–72 hours before deleting old resources (DNS/rollback safety).
