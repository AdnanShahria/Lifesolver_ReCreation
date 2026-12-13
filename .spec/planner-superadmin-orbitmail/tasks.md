# Implementation Tasks

## Backend & Contracts `[Logic]`
- [x] Update `backend/src/types.ts` and `backend/.dev.vars.example` with Admin & OrbitMail env bindings
- [x] Upgrade `backend/src/_core/admin.middleware.ts` (cookie + allowlisted Bearer JWT, strict `purpose === 'session'` & `exp` check, 401/403)
- [x] Upgrade `backend/src/_routers/EmailRouter.ts` with `sendViaOrbitMail`, `EmailDispatchResult`, and `escapeHtml`
- [x] Enhance `backend/src/Planner/Tasks.ts` (Inbox lookup fix, `trashed` exclusion/restore/empty, `?today`, `orbitmailNotify`, ownership verification across `listId`/`columnId`/`parentTaskId`/`budgetId`, recurring task next-occurrence spawn)
- [x] Enhance `backend/src/Planner/Lists.ts` (live `smartCounts` including `overdue`, `pending`, `trashed`, `orbitmail`, `eisenhower`, Inbox columns, `folderId` ownership verification)
- [x] Create `backend/src/Planner/OrbitMail.ts` and mount in `backend/src/Planner/index.ts`
- [x] Upgrade `backend/src/Admin/AdminRouter.ts` and `backend/src/index.ts` (`adminMiddleware`, `/me`, `/metrics`, `/planner/overview`, `/planner/orbitmail/broadcast-overdue`, `scheduled()`, admin CORS restriction)
- [x] Update `frontend/src/Planner/types.ts`, `frontend/src/Planner/hooks/usePlanner.ts`, and create `frontend/src/Admin/hooks/useAdmin.ts`

## Planner UI & Modular Widgets `[UI-Planner]`
- [x] Enhance `frontend/src/components/libraries/transitions/transitions.css` with reduced-motion safe micro-animations
- [x] Create `frontend/src/Planner/components/QuickAddPopover.tsx` (TickTick floating options menu)
- [x] Refactor `frontend/src/Planner/components/QuickAddTaskInput.tsx` and `CreateTaskModal.tsx` for ultra-minimal capture
- [x] Upgrade `frontend/src/Planner/components/PlannerSidebar.tsx` (semantic tokens, Today/Tomorrow/7Days/Inbox/Matrix/All/Lists/Tags/Filters/Completed/Won't Do/Trash)
- [x] Upgrade `frontend/src/Planner/components/TaskKanbanView.tsx` (Sectioned Kanban with `Not Sectioned`, custom sections, `+ Add Section`, inline quick-add + popover, collapsible groups + `View More`, drag-and-drop)
- [x] Upgrade `frontend/src/Planner/components/TaskListView.tsx`, `EisenhowerMatrixView.tsx`, `TaskDetailDrawer.tsx`, `PlannerInsightsBar.tsx`
- [x] Build `frontend/src/Planner/widgets/widgetRegistry.ts` and `PlannerWidgetsTray.tsx`
- [x] Integrate everything cleanly in `frontend/src/Planner/PlannerPage.tsx` and `frontend/src/Dashboard/ExecutivePlannerWidget.tsx`

## Super Admin Cockpit `[UI-Admin]`
- [x] Create `frontend/src/Admin/SuperAdminPage.tsx`, `PlannerTelemetryTab.tsx`, `OrbitMailControlTab.tsx`, `SystemUsersTab.tsx`, `index.ts`
- [x] Wire `/admin` and `/sysadmin` in `frontend/src/App.tsx`

## Security & Verification `[Security]` `[QA]`
- [x] Run `/claude-red` AppSec audit across backend & frontend changes and remediate all findings
- [x] Update `scripts/test-planner-contracts.ts` and run `pnpm check`, `pnpm build:frontend`, and contract tests (`58/58` passed)
