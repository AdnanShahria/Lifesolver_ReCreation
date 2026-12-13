# Feature Specification: LifeSolver Planner OS, Modular Widgets, OrbitMail & Super Admin Cockpit

## Overview
Deliver a complete, TickTick-inspired Planner OS (Inbox, Today, Tomorrow, Next 7 Days, Eisenhower Matrix, All Tasks, Lists & Folders, Tags, Filters, Completed, Won't Do, Trash) with ultra-minimal task capture, Sectioned Kanban Boards (`Not Sectioned` + custom sections + `+ Add Section` + inline quick-add + floating options popover), modular running/architecture widgets, OrbitMail reminder & digest integration, and a cryptographically gated Super Admin Telemetry & Broadcast Cockpit.

## Functional Requirements & Acceptance Criteria

### FR-1: Planner Views & Smart Counts
- **Given** a logged-in user opening `/planner`,
- **When** the sidebar and workspace load with their local date `?today=YYYY-MM-DD`,
- **Then** Smart Views display accurate live counts for **Inbox**, **Today** (today + overdue), **Tomorrow**, **Next 7 Days**, **Eisenhower Matrix**, **All Tasks** (pending), **Completed**, **Won't Do**, and **Trash**, and switching views filters tasks without showing `trashed` tasks outside Trash.

### FR-2: TickTick-Inspired Sectioned Kanban & Minimal Capture
- **Given** the user is in Board view on Inbox or any List (or Smart View),
- **When** they view the columns,
- **Then** they see `Not Sectioned` plus any custom sections (`task_columns`) and a `+ Add Section` control, with an inline minimal quick-add box at the top of each column featuring a Calendar trigger and Chevron (`v`) floating popover (`QuickAddPopover`) containing 4 Priority flags, List/Inbox picker, Tags picker, OrbitMail Reminder toggle, Add from Template, Convert to Note (`kind: 'NOTE'`), and Input Box Settings.
- **Given** the user opens `CreateTaskModal` or uses `QuickAddTaskInput`,
- **When** they enter only a task title and press `Enter`,
- **Then** the task is created immediately with zero mandatory secondary fields; optional chips and a `+ More` collapsible section remain accessible without clutter.

### FR-3: Trash Soft-Delete, Restore, Empty & Recurrence
- **Given** a user deletes a task,
- **When** `DELETE /api/planner/tasks/:id` is called without `?permanent=true`,
- **Then** the task moves to `status = 'trashed'` and appears only in Trash, where it can be restored (`POST /api/planner/tasks/:id/restore`) or permanently deleted (`?permanent=true` or `POST /api/planner/tasks/trash/empty`).
- **Given** a recurring task (`daily`, `weekdays`, `weekly`, `biweekly`, `monthly`, `yearly`) is marked `done`,
- **When** `PATCH /:id/status` or `PUT /:id` completes it,
- **Then** the next occurrence is spawned automatically using `repeatFrom` (`due_date` or `completion_date`).

### FR-4: Modular Widgets Architecture
- **Given** the user uses Planner or Dashboard,
- **When** they open the modular Planner Widgets Tray (or `ExecutivePlannerWidget` on `/dashboard`),
- **Then** an extensible `widgetRegistry.ts` renders live interactive widgets (Running Focus Timer, Task Pulse Counters, Eisenhower Mini-Matrix, 7-Day Load Strip, OrbitMail Digest Status) with user-toggleable visibility persisted in `localStorage`.

### FR-5: OrbitMail Integration
- **Given** OrbitMail credentials (`ORBITMAIL_API_URL`, `ORBITMAIL_API_KEY`) or fallback Gmail/Resend/DevLog are configured,
- **When** a user or admin triggers task reminders (`/api/planner/orbitmail/remind/:taskId`), daily digest (`/api/planner/orbitmail/send-digest`), or admin overdue broadcast (`/api/admin/planner/orbitmail/broadcast-overdue`),
- **Then** HTML-escaped emails are dispatched via `EmailRouter.ts`, logged to KV (`orbitmail:logs:${userId}` & `orbitmail:stats:global`), and surfaced in UI status cards.

### FR-6: Super Admin Cockpit (`/admin` & `/sysadmin`)
- **Given** an authenticated admin (`ls_adm_session` cookie OR Bearer JWT whose email is in `ADMIN_EMAILS` / `GMAIL_USER`),
- **When** they visit `/admin` or `/sysadmin`,
- **Then** they can inspect global Planner KPIs (Pending, Overdue, Today, Tomorrow, Next 7 Days, Inbox backlog, Completed, Completion Rate, Eisenhower distribution, Lists/Folders/Sections/Subtasks), per-user workload breakdowns, the Overdue Radar feed, OrbitMail digest broadcast (with dry-run preview), and live D1/KV/R2/AI system health + user roster. Non-admin users receive a clean 403 diagnostic view without leaking privileged data.

## Security & Accessibility Invariants
- All `/api/admin/*` and `/adm/api/*` routes are strictly gated by `adminMiddleware` (401 unauthenticated, 403 non-admin).
- All Planner mutations verify `userId` ownership on tasks, lists, columns, and subtasks (zero IDOR).
- All SQL queries use Drizzle ORM parameterized builders; `?today=YYYY-MM-DD` params are strictly regex-validated.
- All OrbitMail HTML email content escapes user-controlled strings (`escapeHtml`).
- UI uses BoardUI semantic tokens, respects `prefers-reduced-motion`, and maintains `>= 4.5:1` contrast in both Light and Dark themes.
