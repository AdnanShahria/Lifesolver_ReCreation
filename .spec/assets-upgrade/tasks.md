# Assets Module v2 — Implementation Tasks

- [x] `[Logic]` Extend `database/schema/Assets/inventory.ts` + create `database/migrations/0014_assets_share_links.sql` (`asset_share_links` table).
- [x] `[Logic]` Add `backend/src/Assets/integrations.ts` (AI Receipt OCR with regex fallback, CPSC Recall live check, Barcode lookup, OrbitMail Email Digest, Planner task creation, Finance entries lookup, Expiring Share Links CRUD + public handler).
- [x] `[Logic]` Mount integration routes in `backend/src/Assets/index.ts` and public `GET /api/assets/shared/:token` in `backend/src/index.ts` (before authMiddleware).
- [x] `[UI]` Upgrade `frontend/src/AssetsVault/types.ts` and `qrAndPdf.ts` (add barcode SVG helper + new API types).
- [x] `[UI]` Create `frontend/src/AssetsVault/AssetDetailDrawer.tsx` (rich slide-over drawer with provenance, warranties, maintenance, vault links, recall check, Planner task button, barcode/QR, PDF export).
- [x] `[UI]` Create `frontend/src/AssetsVault/AssetBatchDock.tsx` (Bencho spring floating bulk-action dock for selected inventory items).
- [x] `[UI]` Upgrade `frontend/src/AssetsVault/AssetEditorModal.tsx` (AI Receipt OCR panel, live Barcode lookup + camera `BarcodeDetector` modal, Finance entry cross-link, Transitions.dev motion, BoardUI semantic tokens).
- [x] `[UI]` Upgrade `frontend/src/AssetsVault/AssetsPage.tsx` (AstryxSurface, SpotlightCard on hero only, FlipCounter KPIs, MagneticButton primary CTA, BoardUI SegmentedControl tabs, Transitions.dev classes, multi-select batch dock, Recall batch scan, Email Digest trigger, Share Links manager, public `/assets/shared/:token` viewer route).
- [x] `[Security]` Audit all new endpoints & UI via `/claude-red` checklist (XSS, IDOR, SSRF, Share link exposure, HTML escaping) + run `check-tenant-isolation.mjs`.
- [x] `[QA]` Run `pnpm --filter @lifesolver/backend check` and `pnpm --filter @lifesolver/frontend build`.
