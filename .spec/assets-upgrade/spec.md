# Assets Module v2 — Full Feature Completion & UI Library Craft Spec

## Goal
Make **every single feature** from `docs/ASSETS_BLUEPRINT.md` (including Phase 2 roadmap integrations) live and high quality, while upgrading the Assets UI components using **Adnan's UI/UX Library** (`BoardUI`, `Bencho`, `Transitions.dev`, `Aceternity UI`, `ObsidianUI`, `Meta Astryx`) governed by **Apple Design HIG** (semantic tokens, accessibility, `prefers-reduced-motion`, quiet chrome + one signature moment, zero emojis).

## Acceptance Criteria (`Given / When / Then`)
1. **AI Receipt / Invoice Extraction (`POST /api/assets/ocr`)**:
   - Given raw receipt/invoice text pasted or parsed from an uploaded file, when the user triggers AI Extract, the Worker calls `callAi` (Groq primary / Workers AI fallback) and returns structured fields (`itemName`, `brand`, `store`, `cost`, `currency`, `purchaseDate`, `returnWindowDays`, `warrantyExpiry`, `serialNumber`, `category`).
   - If AI keys/binding are unavailable, returns a deterministic regex-based fallback parse so the feature still works gracefully.
2. **Product Safety Recall Live Check (`POST /api/assets/recalls/check`)**:
   - Given an asset (or batch), queries the official US CPSC SaferProducts public REST API (`saferproducts.gov`) using bounded timeouts (`AbortSignal.timeout(6000)`), surfaces matching recall notices with title, date, hazard, and official URL, and persists `recallStatus`/`recallNote` when flagged.
3. **Barcode / UPC / EAN Lookup + Camera Scanner (`POST /api/assets/barcode/lookup`)**:
   - Given a barcode/UPC/EAN string (entered manually or scanned via native browser `BarcodeDetector`), looks up product metadata from OpenFoodFacts / UPCitemdb public endpoints with graceful fallback.
4. **Expiring Read-Only Share Links (`asset_share_links`)**:
   - Given an authenticated user, they can create expiring read-only inventory/insurance share links (for family or insurance adjuster), copy the URL, list active links, and revoke them.
   - Public `GET /api/assets/shared/:token` returns ONLY non-sensitive summary fields for that share (never encrypted vault blobs or passphrases) and rejects expired tokens with `404`.
5. **Email Digest via OrbitMail / EmailRouter (`POST /api/assets/notifications/send-digest`)**:
   - Given unread/active asset alerts, sends a formatted HTML + plain-text digest via `sendEmail()` (OrbitMail -> Gmail -> Resend -> devlog) and escapes all dynamic values with `escapeHtml()`.
6. **Planner Task Sync (`POST /api/assets/maintenance/:id/create-task` & `POST /api/assets/inventory/:id/create-return-task`)**:
   - Creates a real task row inside LifeSolver's existing `tasks` table so maintenance & return deadlines surface directly in `/planner`.
7. **Finance Ledger Cross-Link (`GET /api/assets/finance-entries`)**:
   - Returns recent user expense entries from `finance` table so `AssetEditorModal` lets users link any asset directly to its purchase transaction.
8. **Multi-Attachment Item Detail Drawer**:
   - Clicking an asset opens a BoardUI-styled slide-over detail drawer displaying full provenance, linked warranties, linked maintenance, linked encrypted vault docs, custom fields (clickable URLs), check-out custody, recall check button, Planner task button, printable SVG QR + barcode label, and Provenance Pack PDF export.
9. **UI Library Upgrade (`apple-design` × `/ui-ux-adnan-library`)**:
   - **BoardUI**: Semantic tokens (`bg-background-primary-default`, `text-text-primary`, `text-text-secondary`, `border-border-button-default`, `border-separator-border`), `SegmentedControl`, `Badge/Chip` style pills, `Progress` coverage bar, clean accessible inputs/modals.
   - **Meta Astryx**: `AstryxSurface` (`elevated` / `inset`) for KPI and card containers (quiet chrome, zero glass on scrolling data tables).
   - **Transitions.dev**: `td-popover-enter`, `td-row-settle`, `td-pressable`, `td-card-interactive`, `td-badge-enter` (all `prefers-reduced-motion` safe).
   - **Bencho**: Spring-animated floating batch selection dock (`AssetBatchDock` following `BenchoBatchDock` pattern) for multi-select bulk actions (mark insured, change location, check recalls, delete).
   - **ObsidianUI**: `FlipCounter` for live KPI figures + `MagneticButton` for the single primary `Add Asset` CTA.
   - **Aceternity UI**: `SpotlightCard` strictly on the Overview hero coverage card (one signature moment, restrained palette).
10. **Security Invariants (`/claude-red`)**:
    - Every tenant query scoped via `getTenantDb(c)` / `eq(table.userId, userId)`.
    - Zero SSRF: external fetch targets hardcoded to official hosts (`saferproducts.gov`, `world.openfoodfacts.org`, `api.upcitemdb.com`) with encoded query params and short timeouts.
    - All HTML email content escaped via `escapeHtml()`.
    - Share links use cryptographically random tokens (`crypto.randomUUID()` + random hex) and exclude encrypted vault blobs.
    - Zero emojis (`lucide-react` icons only), `>= 4.5:1` contrast, keyboard-accessible controls, `tabular-nums`.
