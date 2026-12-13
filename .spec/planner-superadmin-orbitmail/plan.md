# Technical Implementation Plan

## Architecture & Module Ownership

### 1. Backend & Shared Contracts (`Logic Engineer`)
- **`backend/src/types.ts` & `backend/.dev.vars.example`**: Add `ADMIN_EMAILS`, `ORBITMAIL_API_URL`, `ORBITMAIL_API_KEY`, `ORBITMAIL_FROM_EMAIL`, `ORBITMAIL_FROM_NAME`, and `adminEmail` on `AppVariables`.
- **`backend/src/_core/admin.middleware.ts`**: Support HMAC-JWT `ls_adm_session` cookie OR `Authorization: Bearer <token>` verified via `JWT_SECRET` against `ADMIN_EMAILS` / `GMAIL_USER`. Return 401 vs 403 accurately.
- **`backend/src/_routers/EmailRouter.ts`**: Add `escapeHtml`, `EmailDispatchResult`, and `sendViaOrbitMail` adapter with fallback chain OrbitMail -> Gmail SMTP -> Resend -> DevLog.
- **`backend/src/Planner/Tasks.ts` & `Lists.ts`**: Support `'trashed'` status, `orbitmailNotify` mapped to `contextType: 'orbitmail'`, timezone-accurate `?today=YYYY-MM-DD`, Inbox `isInbox = 1` resolution, soft-delete/restore/empty-trash, ownership checks on reorder, automatic next-occurrence spawning on completion of recurring tasks, and full `smartCounts` (including `overdue`, `pending`, `inProgress`, `completedToday`, `trashed`, `orbitmail`, `eisenhower`).
- **`backend/src/Planner/OrbitMail.ts` & `index.ts`**: Endpoints `GET /status`, `POST /send-digest`, `POST /remind/:taskId` with KV dispatch logs.
- **`backend/src/Admin/AdminRouter.ts` & `backend/src/index.ts`**: Protect with `adminMiddleware`, add `GET /me`, enrich `GET /metrics`, add `GET /planner/overview` and `POST /planner/orbitmail/broadcast-overdue`, and hook `scheduled()` safely.
- **`frontend/src/Planner/types.ts`, `frontend/src/Planner/hooks/usePlanner.ts`, `frontend/src/Admin/hooks/useAdmin.ts`**: Sync types, local `getIsoDate`, server `smartCounts`, new column/trash/orbitmail hooks, and admin hooks.

### 2. Visual Direction (`apple-design` × `/ui-ux-adnan-library` × `unslop`)
- **Direction**: *Calm, exact, tactile* personal command center inspired by TickTick dark/light workspaces (`image copy 3.png`, `image copy 4.png`).
- **Tokens & Surfaces**: Semantic BoardUI CSS tokens only (`bg-background-primary-default`, `bg-background-secondary-default`, `text-text-primary`, `border-separator-border`). Frosted blur reserved strictly for floating popovers, modal sheets, and `BenchoBatchDock`.
- **Motion**: Reduced-motion safe pure CSS transitions (`transitions.css`) + `BenchoTaskCheckbox` + `FlipCounter` + `MagneticButton` for primary CTA.

### 3. Security Controls (`/claude-red`)
- Parameterized Drizzle queries only; strict `/^\d{4}-\d{2}-\d{2}$/` date validation.
- Ownership checks on task, list, column, and subtask IDs (`eq(..., userId)`).
- HTML entity escaping (`escapeHtml`) on all dynamic values inside OrbitMail HTML payloads.
