# 📱 LifeSolver Flutter Mobile Architecture (v1)

## 1. Directory Structure (`flutter/lib/`)
- **`_core/`**:
  - `env.dart` — Zero-config environment resolution: defaults to `http://10.0.2.2:8788` (Android) / `http://localhost:8788` (iOS) in debug and `https://lifesolver.orbitsaas.cloud` in release builds, with optional `--dart-define` overrides (`API_BASE_URL`, `USE_PROD_API`, `GOOGLE_SERVER_CLIENT_ID`, `GOOGLE_IOS_CLIENT_ID`) and debug-only runtime override.
  - `client_config.dart` — Fetches public runtime config (`MobileClientConfig`, Google client IDs, browser PKCE flags, feature flags) from Cloudflare Worker `GET /api/system/client-config` and manages debug server switching.
  - `debug_server_banner.dart` — Debug-only (`kReleaseMode` guarded) server target pill + switcher bottom sheet (`Local :8788`, `Cloudflare Cloud`, custom LAN URL).
  - `token_storage.dart` — `FlutterSecureStorage` wrapper for `jwt_token`, `onboarding_seen`, and debug server override (with `encryptedSharedPreferences` on Android and `unlocked_this_device` on iOS).
  - `api_client.dart` — Shared Dio HTTP client with dynamic `Env.apiBaseUrl`, `resetClient()`, automatic Bearer JWT injection (skipped on public auth/config paths), `401` `onUnauthorized` auto-logout hook, `ApiException`, and `{ ok: true, data }` envelope unwrapping.
  - `router.dart` — `GoRouter` auth guard (`StatefulShellRoute.indexedStack` for `/home`, `/planner`, `/me`, plus `/finance`, `/onboarding`, `/login`, `/register`, `/verify-otp`, `/forgot-password`, `/reset-password`, `/module/:key`).
  - `theme.dart` — `CyberNoirTheme` dark design system tokens.
- **`landing/`**:
  - `onboarding_screen.dart` — 4-slide mobile onboarding slider (`LifeSolver OS`, `Planner OS`, `Unified Finance`, `Private by Design`).
- **`auth/`**:
  - `models/` (`app_user.dart`, `auth_state.dart`)
  - `services/auth_api_service.dart` — Email/password login, register, OTP verify/resend, forgot/reset password, `/me`, and hybrid Google Sign-In (native ID-token via `/api/auth/google/token` with automatic fallback to Cloudflare browser PKCE `/api/auth/google?client=mobile` -> `lifesolver://auth/callback` -> `/api/auth/google/exchange`).
  - `providers/auth_provider.dart` — `AuthNotifier` (`AsyncNotifierProvider<AuthNotifier, AuthState>`).
  - `screens/` (`login_screen.dart`, `register_screen.dart`, `verify_otp_screen.dart`, `forgot_password_screen.dart`, `reset_password_screen.dart`, `auth_widgets.dart`).
- **`home/`**:
  - `app_shell.dart` — Bottom `NavigationBar` (`Home`, `Planner`, `Me`).
  - `home_hub_screen.dart` — 8-vertical Hub (`Planner` and `Finance` active; `Mind`, `Health`, `Focus`, `Assets`, `Network`, `Copilot` show module names + "Coming soon" sheet).
  - `finance_shell_screen.dart` — 3-tab Finance wrapper (`Records`, `Chart`, `Reports`) with Home Hub back navigation.
  - `profile_screen.dart` — Authenticated user profile + Logout.
- **`planner/`**:
  - `models/` (`planner_enums.dart`, `task.dart`, `subtask.dart`, `task_list.dart`, `smart_counts.dart`)
  - `services/planner_api_service.dart` & `providers/planner_providers.dart`
  - `screens/` (`planner_screen.dart`, `task_detail_screen.dart`)
  - `widgets/` (`planner_drawer.dart`, `task_list_view.dart`, `task_kanban_view.dart`, `eisenhower_matrix_view.dart`, `planner_ui_helpers.dart`)
  - `sheets/` (`quick_add_task_sheet.dart`, `create_list_sheet.dart`)
- **`finance/`**: Existing Finance accounts, ledger, analytics, and budgets module (scoped to authenticated user).

## 2. State Management & Sync
- **Online-First Riverpod (`flutter_riverpod`)**: `AsyncNotifierProvider` across Auth, Client Config, Planner, and Finance, reacting to the authenticated user ID so caches clear automatically on logout / `401`.
- **Deferred for Future Releases**: `drift` offline-first sync outbox and `local_auth` biometric unlock remain declared in `pubspec.yaml` for future implementation and are not active in v1.

## 3. Bootstrap & Running
Run `flutter/setup_platforms.ps1` (Windows) or `flutter/setup_platforms.sh` (macOS/Linux) once to generate `android/` and `ios/` with `lifesolver://` deep links and debug cleartext config, then:
- `flutter run` (or `node scripts/flutter-emulator.js`) for local emulator against `:8788`
- `flutter build apk --release` / `flutter build ipa --release` for Cloudflare production (`https://lifesolver.orbitsaas.cloud`)
