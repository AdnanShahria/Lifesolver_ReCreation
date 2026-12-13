# Feature Specification: LifeSolver Flutter App v1

## Overview
Build the LifeSolver Flutter mobile client (`flutter/`, Android + iOS) using the existing Hono backend APIs (`/api/auth/*`, `/api/planner/*`, `/api/finance/*`) and `CyberNoirTheme` design system.
Version 1 delivers:
1. Mobile onboarding slider (Landing)
2. Full authentication (Login, Register, Verify OTP, Forgot/Reset Password, Google Sign-In via ID token, Logout, 401 auto-logout)
3. 8-module LifeSolver Hub (Planner and Finance open full experiences; Mind, Health, Focus, Assets, Network, Copilot display module names and a "Coming soon" sheet)
4. Planner (Task) module: Smart views + user Lists + List view + Quick add + Task detail + Subtasks (Phase 1), and Sectioned Kanban + Eisenhower Matrix (Phase 2).

Out of scope for v1:
- Offline Drift sync outbox (online-first API state via Riverpod)
- Biometric lock (`local_auth`)
- Backend modifications
- Running Flutter/Dart SDK build commands (no SDK installed on host; user runs `flutter create` and builds separately)

---

## User Stories & Acceptance Criteria

### US-1: Mobile Onboarding (Landing)
- **Given** an unauthenticated user launching the app for the first time (`onboarding_seen != true`),
- **When** bootstrap finishes,
- **Then** the user is routed to `/onboarding` showing a 4-slide onboarding experience (LifeSolver OS overview, Planner & Focus, Unified Finance, Privacy & Security) with Skip, Next, "Get started" (`/register`), and "Log in" (`/login`).
- **Given** the user taps Skip, Get started, or Log in,
- **When** they proceed past onboarding,
- **Then** `onboarding_seen` is persisted in secure storage so subsequent launches go directly to `/login` when unauthenticated.

### US-2: Authentication & Auth Guard
- **Given** an unauthenticated user trying to access `/home`, `/planner`, `/finance`, or `/me`,
- **When** the router evaluates `AuthState`,
- **Then** `go_router` redirects to `/login` (or `/onboarding` if never seen).
- **Given** a user submits valid credentials on `/login` or registers on `/register`,
- **When** `/api/auth/login` or `/api/auth/register` succeeds,
- **Then** the JWT is persisted under `jwt_token` in `FlutterSecureStorage`, `AuthState` becomes `authenticated(user)`, and the user lands on `/home` (or `/verify-otp` if `user.isVerified == false`).
- **Given** a user taps "Continue with Google",
- **When** `GoogleSignIn(serverClientId: Env.googleServerClientId)` returns an `idToken`,
- **Then** the app posts `{ "credential": idToken }` to `/api/auth/google/token`, stores the returned JWT, and enters `/home`.
- **Given** a user registers or triggers password recovery,
- **When** they verify a 6-digit OTP (`/verify-otp`) or reset password (`/reset-password`),
- **Then** `/api/auth/verify-otp` or `/api/auth/reset-password` executes with inline validation, error feedback, and 60s resend cooldown.
- **Given** any authenticated API request returns HTTP `401`,
- **When** the Dio interceptor catches it,
- **Then** `onUnauthorized` clears `jwt_token`, resets `AuthState` to `unauthenticated`, and redirects to `/login`.

### US-3: 8-Module Home Hub & Profile
- **Given** an authenticated user on `/home`,
- **When** the Home Hub renders,
- **Then** all 8 LifeSolver verticals (**Planner**, **Mind**, **Finance**, **Health**, **Focus**, **Assets**, **Network**, **Copilot**) are shown with distinct icons and labels.
- **When** the user taps **Planner**, it opens `/planner`; when they tap **Finance**, it opens `/finance` (the existing 3-tab Finance shell).
- **When** the user taps any of the other 6 modules, a clean "Coming soon" bottom sheet opens with the module name and brief description without crashing or navigating to an empty route.
- **Given** the user opens the **Me** tab (`/me`),
- **When** profile info loads from `AuthState`,
- **Then** their real name, email, and avatar/initial display alongside a Logout action that clears `jwt_token` and navigates to `/login`.

### US-4: Planner Phase 1 — Smart Views, Lists, Task List, Quick Add, Detail & Subtasks
- **Given** the user opens `/planner`,
- **When** `GET /api/planner/lists?today=YYYY-MM-DD` and `GET /api/planner/tasks?today=YYYY-MM-DD...` resolve,
- **Then** the drawer displays Smart Views (`Inbox`, `Today`, `Tomorrow`, `Next 7 Days`, `All`, `Completed`, `Won't do`, `Trash`, `Matrix`) with live `smartCounts` and user Lists (`activeCount`), excluding trashed tasks outside `Trash`.
- **When** the user taps the FAB to Quick Add a task with a title (and optional due date, priority, list),
- **Then** `POST /api/planner/tasks` creates the task and updates list/smart counts; `402` subscription limit errors display cleanly inline/snackbar.
- **When** the user toggles completion (checkbox or swipe right) or trashes a task (swipe left),
- **Then** `PATCH /api/planner/tasks/:id/status` or `DELETE /api/planner/tasks/:id` runs optimistically with an Undo snackbar; Trash view supports Restore (`POST /tasks/:id/restore`), Permanent Delete (`?permanent=true`), and Empty Trash (`POST /tasks/trash/empty`).
- **When** the user opens Task Detail,
- **Then** they can edit title, notes, priority, due date/time, list, Won't Do status, and manage subtasks (`POST /tasks/:taskId/subtasks`, `PUT /tasks/subtasks/:id`, `DELETE /tasks/subtasks/:id`).

### US-5: Planner Phase 2 — Sectioned Kanban & Eisenhower Matrix
- **Given** the user switches view mode to **Kanban**,
- **When** viewing a list (or Inbox),
- **Then** tasks render in horizontal columns (`Not Sectioned` + `columns[]`), support `+ Add Section` (`POST /api/planner/lists/:listId/columns`), and moving/long-press dragging a task between columns calls `POST /api/planner/tasks/:id/reorder`.
- **Given** the user switches view mode to **Matrix** (or opens the Matrix smart view),
- **When** the 2x2 Eisenhower grid renders,
- **Then** active tasks group by priority (`urgent` -> Q1 Do First, `high` -> Q2 Schedule, `medium` -> Q3 Delegate, `low`/`none` -> Q4 Eliminate), support quick-add with quadrant priority, and tap-to-open detail.

---

## Security & Accessibility Invariants
- **Token Security**: `jwt_token` and `onboarding_seen` reside exclusively in `FlutterSecureStorage`; tokens are never printed, logged, or placed in URLs.
- **No Hardcoded Secrets**: `GOOGLE_SERVER_CLIENT_ID`, `GOOGLE_IOS_CLIENT_ID`, and `API_BASE_URL` are supplied via `String.fromEnvironment(...)` (`--dart-define`).
- **Transport**: Local `http://10.0.2.2:8787` / `http://localhost:8787` fallback is strictly for local dev; production builds require HTTPS via `--dart-define=API_BASE_URL=https://...`.
- **Google OAuth Audience**: `GoogleSignIn` passes `serverClientId` (the backend's Web `GOOGLE_CLIENT_ID`) so `/api/auth/google/token` audience verification succeeds.
- **Accessibility**: Interactive touch targets >= `44x44` logical px; icon-only buttons carry `Semantics` / `tooltip`; body text >= `14sp`; contrast >= `4.5:1` on `CyberNoirTheme`; animations honor `MediaQuery.of(context).disableAnimations`.
