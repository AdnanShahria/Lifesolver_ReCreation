# Implementation Tasks: LifeSolver Flutter App v1

## Phase 0: Specification `[Spec]`
- [x] Create `.spec/flutter-app-v1/spec.md`, `plan.md`, and `tasks.md`

## Phase 1: Core, Auth & Planner Logic `[Logic]` (Owner: Logic Engineer)
- [x] Update `flutter/pubspec.yaml` with `google_sign_in: ^6.2.2` and `intl: ^0.19.0`
- [x] Create `flutter/lib/_core/env.dart` and `flutter/lib/_core/token_storage.dart`
- [x] Upgrade `flutter/lib/_core/api_client.dart` with `ApiException`, `unwrap<T>()`, and `onUnauthorized` 401 handler while preserving `FinanceApiService` compatibility
- [x] Create `flutter/lib/auth/models/app_user.dart`, `auth_state.dart`, `services/auth_api_service.dart`, and `providers/auth_provider.dart`
- [x] Create `flutter/lib/planner/models/` (`planner_enums.dart`, `task.dart`, `subtask.dart`, `task_list.dart`, `smart_counts.dart`)
- [x] Create `flutter/lib/planner/services/planner_api_service.dart` and `flutter/lib/planner/providers/planner_providers.dart`
- [x] Write unit tests in `flutter/test/` for model JSON parsing, envelope unwrapping, and smart-view query mapping

## Phase 2A: Shell, Onboarding, Auth & Home Hub UI `[UI-A]` (Owner: UI Engineer A)
- [x] Update `flutter/lib/_core/theme.dart` with semantic input/button/priority tokens
- [x] Create `flutter/lib/_core/router.dart` (`GoRouter` + auth redirect + shell routes) and update `flutter/lib/app.dart`
- [x] Create `flutter/lib/landing/onboarding_screen.dart` (4-slide mobile onboarding slider)
- [x] Create `flutter/lib/auth/screens/` (`login_screen.dart`, `register_screen.dart`, `verify_otp_screen.dart`, `forgot_password_screen.dart`, `reset_password_screen.dart`)
- [x] Create `flutter/lib/home/` (`app_shell.dart`, `home_hub_screen.dart`, `finance_shell_screen.dart`, `profile_screen.dart`)
- [x] Write `flutter/README.md` covering `flutter create`, `--dart-define`, Google OAuth (Android SHA-1 & iOS `Info.plist`), local HTTP config, and test instructions

## Phase 2B: Planner UI `[UI-B]` (Owner: UI Engineer B)
- [x] Create `flutter/lib/planner/screens/planner_screen.dart` with view switcher, search, and `PlannerDrawer`
- [x] Create `flutter/lib/planner/widgets/planner_drawer.dart` and `task_list_view.dart` (grouped sections, swipe actions + Undo, skeleton & empty states)
- [x] Create `flutter/lib/planner/sheets/quick_add_task_sheet.dart` and `create_list_sheet.dart`
- [x] Create `flutter/lib/planner/screens/task_detail_screen.dart` with full task editing and subtasks CRUD
- [x] Create `flutter/lib/planner/widgets/task_kanban_view.dart` (columns, drag-to-reorder, `+ Add Section`) and `eisenhower_matrix_view.dart` (Q1–Q4 grid)

## Phase 3: Security & QA Convergence `[Security]` `[QA]`
- [ ] Run `/claude-red` mobile/auth/API AppSec audit (`offensive-mobile`, `offensive-jwt`, `offensive-oauth`, `offensive-idor`) on `flutter/lib/**` and fix any Critical/High findings
- [x] Run static QA convergence check across all imports, symbol references, API contracts, null safety, and `spec.md` criteria
- [ ] Update `context/feature-checklist.md` and `context/flutter-spec.md` accurately
# Implementation Tasks: LifeSolver Flutter App v1

## Phase 0: Specification `[Spec]`
- [x] Create `.spec/flutter-app-v1/spec.md`, `plan.md`, and `tasks.md`

## Phase 1: Core, Auth & Planner Logic `[Logic]` (Owner: Logic Engineer)
- [x] Update `flutter/pubspec.yaml` with `google_sign_in: ^6.2.2` and `intl: ^0.19.0`
- [x] Create `flutter/lib/_core/env.dart` and `flutter/lib/_core/token_storage.dart`
- [x] Upgrade `flutter/lib/_core/api_client.dart` with `ApiException`, `unwrap<T>()`, and `onUnauthorized` 401 handler while preserving `FinanceApiService` compatibility
- [x] Create `flutter/lib/auth/models/app_user.dart`, `auth_state.dart`, `services/auth_api_service.dart`, and `providers/auth_provider.dart`
- [x] Create `flutter/lib/planner/models/` (`planner_enums.dart`, `task.dart`, `subtask.dart`, `task_list.dart`, `smart_counts.dart`)
- [x] Create `flutter/lib/planner/services/planner_api_service.dart` and `flutter/lib/planner/providers/planner_providers.dart`
- [x] Write unit tests in `flutter/test/` for model JSON parsing, envelope unwrapping, and smart-view query mapping

## Phase 2A: Shell, Onboarding, Auth & Home Hub UI `[UI-A]` (Owner: UI Engineer A)
- [x] Update `flutter/lib/_core/theme.dart` with semantic input/button/priority tokens
- [x] Create `flutter/lib/_core/router.dart` (`GoRouter` + auth redirect + shell routes) and update `flutter/lib/app.dart`
- [x] Create `flutter/lib/landing/onboarding_screen.dart` (4-slide mobile onboarding slider)
- [x] Create `flutter/lib/auth/screens/` (`login_screen.dart`, `register_screen.dart`, `verify_otp_screen.dart`, `forgot_password_screen.dart`, `reset_password_screen.dart`)
- [x] Create `flutter/lib/home/` (`app_shell.dart`, `home_hub_screen.dart`, `finance_shell_screen.dart`, `profile_screen.dart`)
- [x] Write `flutter/README.md` covering `flutter create`, `--dart-define`, Google OAuth (Android SHA-1 & iOS `Info.plist`), local HTTP config, and test instructions

## Phase 2B: Planner UI `[UI-B]` (Owner: UI Engineer B)
- [x] Create `flutter/lib/planner/screens/planner_screen.dart` with view switcher, search, and `PlannerDrawer`
- [x] Create `flutter/lib/planner/widgets/planner_drawer.dart` and `task_list_view.dart` (grouped sections, swipe actions + Undo, skeleton & empty states)
- [x] Create `flutter/lib/planner/sheets/quick_add_task_sheet.dart` and `create_list_sheet.dart`
- [x] Create `flutter/lib/planner/screens/task_detail_screen.dart` with full task editing and subtasks CRUD
- [x] Create `flutter/lib/planner/widgets/task_kanban_view.dart` (columns, drag-to-reorder, `+ Add Section`) and `eisenhower_matrix_view.dart` (Q1–Q4 grid)

## Phase 3: Security & QA Convergence `[Security]` `[QA]`
- [x] Run `/claude-red` mobile/auth/API AppSec audit (`offensive-mobile`, `offensive-jwt`, `offensive-oauth`, `offensive-idor`) on `flutter/lib/**` and fix any Critical/High findings
- [x] Run static QA convergence check across all imports, symbol references, API contracts, null safety, and `spec.md` criteria
- [x] Update `context/feature-checklist.md` and `context/flutter-spec.md` accurately
