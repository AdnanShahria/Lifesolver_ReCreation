# Technical Implementation Plan: LifeSolver Flutter App v1

## 1. Architecture & File Ownership

### Logic Engineer (`flutter/pubspec.yaml`, `flutter/lib/_core/**`, `flutter/lib/auth/{models,services,providers}/**`, `flutter/lib/planner/{models,services,providers}/**`, `flutter/test/**`)
- **`flutter/pubspec.yaml`**: Add `google_sign_in: ^6.2.2` and `intl: ^0.19.0`; preserve all existing dependencies.
- **`flutter/lib/_core/env.dart`**: `Env.apiBaseUrl` (`API_BASE_URL` dart-define with `10.0.2.2:8787` Android / `localhost:8787` iOS fallback), `Env.googleServerClientId`, `Env.googleIosClientId`.
- **`flutter/lib/_core/token_storage.dart`**: `TokenStorage` wrapping `FlutterSecureStorage` for `jwt_token` and `onboarding_seen`.
- **`flutter/lib/_core/api_client.dart`**: `ApiException`, `ApiClient.unwrap<T>(Response, T Function(dynamic))`, `ApiClient.onUnauthorized` callback invoked on HTTP 401 (preserving `ApiClient.client` compatibility for `FinanceApiService`).
- **`flutter/lib/auth/{models,services,providers}/`**:
  - `AppUser` (`id`, `name`, `email`, `isVerified`, `avatarUrl`)
  - `AuthApiService` (`login`, `register`, `verifyOtp`, `resendOtp`, `forgotPassword`, `resetPassword`, `me`, `googleSignInWithToken`)
  - `AuthState` (`unknown`, `unauthenticated`, `authenticated(user)`) & `AuthNotifier` (`AsyncNotifier<AuthState>`, `authProvider`, `onboardingSeenProvider`)
- **`flutter/lib/planner/{models,services,providers}/`**:
  - Models: `PriorityLevel`, `TaskStatus`, `SmartView`, `PlannerViewMode`, `Subtask`, `TaskSection`, `TaskList`, `Task`, `SmartCounts`, `PlannerListsBundle` (defensive parsing for `0/1` ints vs `bool`, truncated `YYYY-MM-DD` due dates)
  - `PlannerApiService`: full CRUD for tasks, lists, columns/sections, subtasks, batch/reorder/restore/empty-trash with `?today=YYYY-MM-DD`
  - Providers: `plannerListsProvider`, `selectedViewProvider`, `plannerViewModeProvider`, `plannerSearchProvider`, `tasksProvider` (`AsyncNotifier<List<Task>>` mapping `SmartView` + `listId` to backend query params matching `usePlanner.ts`)
- **Unit tests (`flutter/test/`)**: JSON defensive parsing, `ApiClient.unwrap` envelope tests, `SmartView` -> query parameter mapping tests.

### UI Engineer A (`flutter/lib/app.dart`, `flutter/lib/_core/theme.dart`, `flutter/lib/_core/router.dart`, `flutter/lib/landing/**`, `flutter/lib/auth/screens/**`, `flutter/lib/home/**`, `flutter/README.md`)
- **`_core/theme.dart`**: Extend `CyberNoirTheme` with semantic surface/priority tokens and input/button themes without breaking existing Finance widgets.
- **`_core/router.dart`**: `GoRouter` with `refreshListenable` bound to `AuthNotifier`, redirect rules for `/splash`, `/onboarding`, `/login`, `/register`, `/verify-otp`, `/forgot-password`, `/reset-password`, `/home`, `/planner`, `/finance`, `/me`, `/module/:key`.
- **`landing/onboarding_screen.dart`**: 4-slide `PageView` onboarding with animated page indicator (respecting `disableAnimations`), Skip, Get started, and Log in CTAs.
- **`auth/screens/`**: `LoginScreen`, `RegisterScreen`, `VerifyOtpScreen`, `ForgotPasswordScreen`, `ResetPasswordScreen`.
- **`home/`**: `AppShell` (bottom nav: Home / Planner / Me), `HomeHubScreen` (8 vertical cards; Planner & Finance open, 6 open "Coming soon" sheet), `FinanceShellScreen` (hosts existing `FinanceScreen`, `AnalyticsScreen`, `BudgetsScreen` with back/exit), `ProfileScreen` (real user info + Logout).
- **`flutter/README.md`**: Setup steps (`flutter create --platforms=android,ios --org app.lifesolver .`, `flutter pub get`, `--dart-define` flags, Android/iOS Google OAuth & local HTTP setup, test commands).

### UI Engineer B (`flutter/lib/planner/screens/**`, `flutter/lib/planner/widgets/**`, `flutter/lib/planner/sheets/**`)
- **`PlannerScreen`**: AppBar (current view title, List/Kanban/Matrix toggle, Search toggle), Drawer (`SmartViews` with `smartCounts`, user `Lists` + New List, `Completed`, `Won't do`, `Trash` + Empty Trash).
- **Phase 1 Views & Sheets**:
  - `TaskListView`: grouped sections (`Overdue`, `Today`, `Upcoming`, `No date` or list sections), 44pt checkbox, swipe-to-complete & swipe-to-trash with Undo `SnackBar`, pull-to-refresh, loading skeletons, empty state.
  - `QuickAddTaskSheet`: minimal capture (title + due date, priority, list chips).
  - `CreateListSheet`: create custom list with color picker.
  - `TaskDetailScreen`: edit title, notes, priority, due date/time, list, Won't Do toggle, subtasks CRUD, trash/restore/permanent delete.
- **Phase 2 Views**:
  - `TaskKanbanView`: horizontal columns (`Not Sectioned` + list `columns[]`), `LongPressDraggable` + `DragTarget` reordering via `reorder`, `+ Add Section`.
  - `EisenhowerMatrixView`: 2x2 grid (`Q1 Do First / urgent`, `Q2 Schedule / high`, `Q3 Delegate / medium`, `Q4 Eliminate / low|none`) with quick-add per quadrant.

## 2. Verification & Security Gates
- **Security Audit (`/claude-red`)**: `offensive-mobile`, `offensive-jwt`, `offensive-oauth`, `offensive-idor` audit across `flutter/lib/**`.
- **Static QA Convergence**: Import resolution, zero stale references (`MainNavigationShell`, `MobileCommandCenterScreen`), Riverpod / go_router / google_sign_in v6 API correctness, null-safe JSON parsing, `spec.md` coverage.
