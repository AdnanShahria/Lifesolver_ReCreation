# LifeSolver Assets Module — Complete A-to-Z Blueprint & Feature Registry

> **Module Name:** **Assets** (kept unchanged per request)
> **Optional Subtitle / Future Naming Suggestions:** *Assets & Vault*, *Possessions*, *Home & Asset OS*, *Estate & Vault*
> **Route:** `/assets` (Web) · `/api/assets/*` (Cloudflare Worker / Hono API)
> **Frontend Path:** `frontend/src/AssetsVault/` *(kept separate from lowercase `frontend/src/assets/` which stores static brand images)*
> **Backend Path:** `backend/src/Assets/`
> **Database Schema:** `database/schema/Assets/inventory.ts` + `database/migrations/0013_assets_complete.sql`

---

## 1. Benchmark Apps Analyzed (A to Z Feature Extraction)

We analyzed **10 specialized apps** built strictly around personal/home inventory, warranties, maintenance, insurance, and document vaults:

1. **Homebox** (`homebox.software` / `sysadminsmedia/homebox`) — Open-source self-hosted home inventory, location tree, custom fields, templates, QR asset IDs, attachments, maintenance history, CSV import/export.
2. **Shelf (`shelf.nu`)** — Open-source asset & equipment tracking, QR label scanning/printing, hierarchical locations, **Kits & grouped items**, **check-in/check-out custody tracking**, reservations, immutable audit trail.
3. **Under My Roof** (`undermyroof.app`) — Apple gold-standard home inventory, **maintenance schedules & repair history**, **renovations/modifications**, **consumables tracking**, **insurance policy rules** (limits, deductibles, single-item caps, riders), **claims tracking**, **estate/heir tagging**, **moving box mode**, property details (paint codes, sq ft), serial number photos, private encrypted sync.
4. **Itemtopia** (`itemtopia.com`) — Multi-property mapping, **valuables & provenance tracking**, appraisals, service logs, insurance-ready binders, QR labels, AI-assisted entry.
5. **VaultlyKeep** (`vaultlykeep.com`) — Web-first receipt vault, **return/exchange window tracking** (separate from warranties), **escalating warranty reminders**, **resale provenance packs**, insurance PDF reports, shared family vault.
6. **StuffWatch** — Consumer asset & receipt tracker, **product safety recall monitoring** (CPSC / EU Safety Gate / UK OPSS / Health Canada), **contract/subscription cancel-by tracking**, food/consumable expiry tracking.
7. **Sortly** — Visual folders/sub-folders, barcode/QR tagging, **low-stock alerts**, date-based alerts, CSV/PDF reports, activity history, custom fields & tags.
8. **Recoin** (`recoin.house`) — Clean nested location inventory, warranty & insurance value tracking, household sharing.
9. **HomeZada** — Room-based property inventory, maintenance tied to warranty preservation, equity/value dashboard.
10. **Nest Egg** — Rapid barcode lookup, category-based insurance catalog, offline-first local storage with cloud backup.

---

## 2. Complete A-to-Z Feature Checklist (Every Feature Kept)

| # | Feature | Inspired By | DB Table / Column | Backend API | Frontend UI | Status |
|---|---|---|---|---|---|---|
| 1 | Item CRUD (name, brand, model, serial, barcode, description, quantity, cost, currency, store, purchase date, notes, status) | Homebox, Under My Roof | `inventory` | `GET/POST/PATCH/DELETE /inventory` | Inventory tab + Editor modal | Implemented |
| 2 | Auto-incrementing Asset Tag (`AST-0001`, customizable) | Homebox, Sortly, Shelf | `inventory.asset_tag` | Auto-assigned in `POST /inventory` | Badge + Search + QR Label | Implemented |
| 3 | Hierarchical Locations (`Property → Building → Room → Shelf → Box → Storage → Vehicle`) | Homebox, Recoin, Shelf | `asset_locations` | `/locations` CRUD | Locations & Kits tab + Filter | Implemented |
| 4 | Moving Box Mode (`moving_box_code` + packing location) | Under My Roof | `asset_locations.moving_box_code` | `/locations` | Locations tab badge | Implemented |
| 5 | Property Metadata (`paint_code`, `sq_ft`) | Under My Roof, HomeZada | `asset_locations.paint_code`, `sq_ft` | `/locations` | Locations tab editor | Implemented |
| 6 | Cross-cutting Colored Labels / Tags | Homebox, Sortly | `asset_labels`, `inventory.labels_json` | `/labels` CRUD | Filter bar + Settings + Badges | Implemented |
| 7 | Custom Metadata Fields (`text`, `number`, `date`, `url` clickable link, `boolean`) | Homebox, Sortly | `inventory.custom_fields_json` | `/inventory` | Asset Editor + Detail drawer | Implemented |
| 8 | Reusable Item Templates (defaults for category, warranty months, return days, depreciation, custom fields) | Homebox | `asset_templates` | `/templates` CRUD | Template selector + Settings | Implemented |
| 9 | Kits & Grouped Bundles (parent/child items) | Shelf.nu | `inventory.is_kit`, `parent_item_id` | `/inventory` | Locations & Kits tab | Implemented |
| 10 | Check-in / Check-out Custody Tracking (borrower, timestamp, due back) | Shelf.nu | `checked_out_to`, `checked_out_at`, `due_back_at` | `POST /inventory/:id/checkout` & `checkin` | Action buttons + Overdue alert | Implemented |
| 11 | Item Condition Tracking (`new`, `excellent`, `good`, `fair`, `poor`, `broken`) | Sortly, Itemtopia | `inventory.condition` | `/inventory` | Filter + Card badges | Implemented |
| 12 | Consumables & Low-Stock Threshold Alerts | Sortly, Under My Roof | `is_consumable`, `min_quantity` | `/inventory` + Alert Engine | Inventory badge + Overview alert | Implemented |
| 13 | Depreciation Engine (`none`, `straight_line`, `declining_balance`, useful life, salvage value) | Under My Roof, Enterprise | `current_value`, `depreciation_method`, `useful_life_years`, `salvage_value` | Calculated dynamically + stored | Overview KPI + Detail view | Implemented |
| 14 | Estate Planning / Heir Assignment | Under My Roof | `inventory.heir_assignee` | `/inventory` | Asset Editor + Detail view | Implemented |
| 15 | Store Return / Exchange Window Tracking (separate from warranties!) | VaultlyKeep, StuffWatch | `return_window_days`, `return_deadline` | Auto-computed on save + Alerts | Warranties & Returns tab | Implemented |
| 16 | Multi-Warranty Tracking (manufacturer, extended, retailer, credit card, statutory, service contract, insurance rider) | VaultlyKeep, Under My Roof | `warranties` | `/warranties` CRUD | Warranties & Returns tab | Implemented |
| 17 | Escalating Multi-Tier Warranty Reminders (`90 / 60 / 30 / 7 / 0` days) | VaultlyKeep, Under My Roof | `warranties.notified_*`, `asset_notifications` | Cron + `POST /notifications/evaluate` | Alerts tab + Countdown badges | Implemented |
| 18 | Warranty Claim Contacts (URL, phone, email, policy number) | Under My Roof | `warranties.claim_*`, `policy_number` | `/warranties` | Warranty cards | Implemented |
| 19 | Client-Side AES-256-GCM Encrypted Vault (Web Crypto API, zero-knowledge option) | Under My Roof, LifeSolver Spec | `vault_documents` (`r2_key`, `iv_hex`, `is_encrypted`, `checksum_sha256`) | `POST /vault/upload`, `GET /vault/:id/download` | Vault tab (encrypt/decrypt in browser) | Implemented |
| 20 | Document Categories (`receipt`, `warranty`, `manual`, `certificate`, `contract`, `deed`, `insurance_policy`, `appraisal`, `identity`, `other`) | Homebox, Under My Roof | `vault_documents.doc_type`, `category` | `/vault` | Vault tab filter | Implemented |
| 21 | Vault Renewal & Contract Cancel-By Reminders | StuffWatch, LifeSolver Spec | `vault_documents.expiry_date`, `cancel_by_date` | Alert Engine | Vault countdown + Alerts tab | Implemented |
| 22 | Routine Maintenance Schedules + Auto-Reschedule on Complete | Under My Roof, Homebox, HomeZada | `asset_maintenance_logs` (`recurrence_days`) | `POST /maintenance/:id/complete` | Maintenance tab | Implemented |
| 23 | Repair / Calibration / Renovation History & Warranty Preservation Flag | Under My Roof, HomeZada | `asset_maintenance_logs` (`log_type`, `cost`, `provider`, `parts_used`, `warranty_preserved`) | `/maintenance` | Maintenance tab | Implemented |
| 24 | Insurance Policies & Coverage Rules (limits, deductible, single-item cap, renewal, agent) | Under My Roof | `asset_insurance_policies` | `/insurance` CRUD | Insurance & Claims tab | Implemented |
| 25 | Insurance Coverage Adequacy / Gap Analysis | Under My Roof | Computed from `inventory` vs `asset_insurance_policies` | `GET /summary` | Overview + Insurance tab bar | Implemented |
| 26 | Insurance / Warranty / Return / Recall Claims Ledger | Under My Roof | `asset_claims` | `/claims` CRUD | Insurance & Claims tab | Implemented |
| 27 | Safety Recall Tracking & Status (`none`, `check_needed`, `recalled`, `resolved`) | StuffWatch | `inventory.recall_status`, `recall_note` | `/inventory` + Alert Engine | Inventory badge + Alerts tab | Implemented |
| 28 | Immutable Activity / Audit Trail | Shelf.nu, Sortly | `asset_audit_logs` | Auto-logged on mutations + `GET /audit` | Alerts & Settings tab | Implemented |
| 29 | Printable QR / Asset Label Generator (SVG label card, browser print-ready) | Homebox, Shelf.nu, Sortly | `inventory.asset_tag`, `id` | Client-side SVG generator | Inventory QR modal + Print | Implemented |
| 30 | CSV Bulk Export & CSV Import | Homebox, Sortly | `inventory` | `GET /inventory/export/csv`, `POST /inventory/import/csv` | Inventory toolbar | Implemented |
| 31 | Insurance-Ready & Resale Provenance PDF Export | Under My Roof, VaultlyKeep, Itemtopia | `GET /inventory/:id/provenance` + `inventory` | Backend provenance endpoint + `jspdf` | One-click PDF export button | Implemented |
| 32 | Per-User Notification Preferences (`90/60/30/7/0`, return days, maintenance, email/push/in-app) | VaultlyKeep, StuffWatch | `asset_notification_prefs` | `GET/PUT /notifications/prefs` | Alerts & Settings tab | Implemented |
| 33 | Notification Center & On-Demand Evaluator | All | `asset_notifications` | `GET /notifications`, `POST /notifications/evaluate`, read/read-all | Header badge + Alerts tab | Implemented |
| 34 | Offline-First Read Cache (TanStack Query + IndexedDB) | Nest Egg, LifeSolver PWA | Existing `idbPersister` | Existing `/api/assets/*` ETag 304 | Automatic via `api.ts` | Implemented |
| 35 | Finance Cross-Link (`financeEntryId` foreign key to ledger expense) | LifeSolver Cross-Module | `inventory.finance_entry_id` | `/inventory` | Asset Editor optional link | Implemented |
| 36 | Multi-Attachment Photo/Serial/Receipt/Manual Links per Item | Homebox, Under My Roof | `photo_r2_key`, `serial_photo_r2_key`, `receipt_r2_key`, `manual_r2_key` | `/vault/upload` + link to item | Vault + Item Detail | Implemented |
| 37 | **Phase 2 External Integration:** Automated AI Receipt OCR (parse vendor/price/date/return window) | VaultlyKeep, StuffWatch, Itemtopia | Uses existing `GROQ_API_KEY` / Workers AI | Planned: `POST /api/assets/ocr` | Planned: Upload receipt → auto-fill | Roadmap |
| 38 | **Phase 2 External Integration:** Live Government Recall Polling (US CPSC / EU Safety Gate / UK OPSS APIs) | StuffWatch | `inventory.recall_status`, `recall_note` | Planned: Cron fetch matching brand/model | Recall alerts already wired | Roadmap |
| 39 | **Phase 2 External Integration:** OrbitMail / Web Push Dispatch Consumer Worker | VaultlyKeep, Under My Roof | Existing `NOTIFICATION_QUEUE` + `ORBITMAIL_*` | Evaluator ready to enqueue jobs | Prefs toggles already saved | Roadmap |
| 40 | **Phase 2 External Integration:** Camera Barcode / QR Live Scanner & EAN Product Lookup | Nest Egg, Sortly, Shelf.nu | `inventory.barcode` | Planned: OpenFoodFacts/UPC lookup | Barcode field + manual input ready | Roadmap |
| 41 | **Phase 2 External Integration:** Shared Household / Family Read-Write Vault Invites | Recoin, VaultlyKeep, Under My Roof | Future `household_members` ACL | Single-tenant safe by default now | Roadmap | Roadmap |

---

## 3. Unified Architecture (Same Database, Same Storage, Same Notification System)

### 3.1 Database — Cloudflare D1 (SQLite) + Drizzle ORM + Turso Replica
- **Single source of truth:** All 11 Assets tables live directly inside LifeSolver's existing D1 database (`lifesolver-d1`), using the same `user_id` foreign key cascading to `users(id)`.
- **Strict Tenant Isolation:** Every backend query uses `getTenantDb(c)` / `createTenantModuleRouter({ cacheDomain: 'assets' })` and passes `scripts/check-tenant-isolation.mjs`.
- **Backward Compatibility:** Existing `inventory`, `warranties`, and `vault_documents` columns are preserved; new columns are added cleanly with safe defaults via `0013_assets_complete.sql`.

### 3.2 Storage — Cloudflare R2 + LocalStorage / IndexedDB
- **Cloud Object Storage (`R2_BUCKET`):**
  - Scoped object key pattern: `assets/${userId}/${docId}/${sanitizedFileName}` — prevents cross-user key collisions.
  - Files are NEVER served via the unauthenticated `/cdn/*` public route for vault documents; they stream strictly through authenticated `GET /api/assets/vault/:id/download` with ownership checks.
- **Zero-Knowledge Client-Side Vault Encryption:**
  - Browser uses native **Web Crypto API (`PBKDF2` 100k iterations + `AES-GCM` 256-bit random IV)**.
  - Encryption passphrase **never leaves the browser** and is **never stored** in D1, KV, or LocalStorage.
  - Only the encrypted binary blob + `iv_hex` + `checksum_sha256` reach the Worker and R2.
- **LocalStorage & IndexedDB (Offline-First):**
  - Metadata & API responses persist via LifeSolver's existing TanStack Query `idbPersister` (IndexedDB) + ETag `304` cache in `api.ts`.
  - Non-sensitive UI state (selected tab, grid vs list view, compact filters) stores in `localStorage` under `lifesolver_assets_*`.
  - Never cache decrypted vault files or passphrases in `localStorage`.

### 3.3 Unified Notification & Background Pipeline
- **Zero Extra Cron Slots:** LifeSolver uses a consolidated daily Cloudflare Cron Trigger (`0 1 * * *`) in `backend/src/index.ts`.
- **Evaluator Function (`evaluateAssetsNotificationsForUser` & `evaluateAllAssetsNotifications`):**
  1. Checks **Warranties** against user's configured tier days (default: `[90, 60, 30, 7, 0]` days).
  2. Checks **Return Windows** (`inventory.return_deadline`, default `[7, 3, 1, 0]` days).
  3. Checks **Maintenance Schedules** (`asset_maintenance_logs.due_date`, due within N days or overdue).
  4. Checks **Low-Stock Consumables** (`is_consumable = 1` and `quantity <= min_quantity`).
  5. Checks **Vault Document Expiry & Contract Cancel-By Dates**.
  6. Checks **Checked-Out Overdue Items** (`due_back_at < today`).
  7. Checks **Active Safety Recalls** (`recall_status = 'recalled'`).
- **Deduplication:** Before inserting into `asset_notifications`, checks for an existing alert with matching `(user_id, entity_type, entity_id, alert_kind, due_date)` so daily cron runs never spam duplicate notifications.
- **Future Delivery Fan-Out (Queue-Ready):** If `env.NOTIFICATION_QUEUE` is bound and `emailEnabled` / `pushEnabled` is true in `asset_notification_prefs`, new alerts can be pushed directly to the queue for OrbitMail email digests and Web Push delivery.

### 3.4 Cross-Module Synergy inside LifeSolver
- **Finance:** `inventory.finance_entry_id` links an asset directly to the purchase transaction; depreciated asset value can feed Net Worth totals.
- **Planner:** Maintenance & return-window alerts can spawn actionable tasks in `/planner`.
- **Network:** Borrowers (`checked_out_to`), contractors (`provider`), insurance agents (`agent_name`), and heirs (`heir_assignee`) naturally connect to `/network` contacts.
- **Orbit AI (Copilot):** Natural-language queries like *"Which warranties expire in the next 60 days?"* or *"Total value of insured electronics in Bedroom?"* can query `/api/assets/summary` and `/api/assets/inventory`.

---

## 4. Security & Privacy Verification Notes
- Authenticated-only routes (`authMiddleware` + `createTenantModuleRouter`).
- Every table containing `user_id` is scoped through `getTenantDb(c)` or explicit `eq(table.userId, userId)`.
- File upload size enforced server-side (max 15 MB per file in Worker handler) and checked against plan `vault_storage_mb` quota.
- Vault downloads force `X-Content-Type-Options: nosniff` and `Cache-Control: private, no-store`.
- Strict Zero-Emoji policy enforced across the UI using `lucide-react` icons only.

---

## 5. How to Apply Migration & Run Locally

```bash
# 1. Apply D1 migration locally
cd backend
npx wrangler d1 execute lifesolver-d1 --local --file=../database/migrations/0013_assets_complete.sql

# 2. Typecheck & tenant-isolation check
pnpm --filter @lifesolver/backend check
pnpm --filter @lifesolver/frontend check

# 3. Build frontend
pnpm --filter @lifesolver/frontend build
```

> **Note for Production Deployment:** Run the same `0013_assets_complete.sql` migration with `--remote` against `lifesolver-d1` before deploying the updated Worker.
