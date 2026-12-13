# LifeSolver Flutter Mobile Client

Mobile client for **LifeSolver OS** (Android & iOS), built with Flutter 3.29+, Riverpod 2.6, GoRouter 14.8, Dio, Flutter Secure Storage, Google Sign-In, and Cloudflare-driven runtime configuration.

---

## Zero-Config Architecture (No `--dart-define` Required)

You do **not** need to pass API keys, Google Client IDs, or server URLs when running or building the app:

1. **Secrets stay in Cloudflare** (`wrangler secret put` in production, or `backend/.dev.vars` locally):
   - `GOOGLE_CLIENT_ID` (Web OAuth Client ID)
   - `GOOGLE_CLIENT_SECRET` (required for Cloudflare browser PKCE fallback — works on **any** emulator or release APK without needing Android SHA-1 setup!)
   - Optional: `GOOGLE_IOS_CLIENT_ID`, `GOOGLE_ANDROID_CLIENT_ID`
2. **Public client config loads automatically at runtime** from `GET /api/system/client-config`:
   - Google OAuth client IDs and browser PKCE availability are fetched directly from the Worker.
   - If native Google Sign-In is unavailable (for example, missing SHA-1 in local debug or emulator without Play Services), the app automatically falls back to Cloudflare's secure browser PKCE flow (`lifesolver://auth/callback`) with zero extra configuration.
3. **Automatic Server Routing**:
   - **Debug (`flutter run`)**: Automatically targets local Wrangler (`http://10.0.2.2:8788` on Android emulator, `http://localhost:8788` on iOS simulator). You can also switch between **Local :8788**, **Cloudflare Production**, or a **LAN IP** inside the app via the Debug Server Switcher pill on Login / Register / Profile.
   - **Release (`flutter build apk --release` / `flutter build ipa`)**: Automatically targets `https://lifesolver.orbitsaas.cloud` over HTTPS (no `--dart-define` needed, and the debug switcher is compiled out).

---

## 1. Prerequisites

- Flutter SDK `>= 3.29.0` (Dart `>= 3.7.0`)
- Android Studio (Android emulator) and/or Xcode (iOS simulator)
- For local testing: `pnpm dev` from repo root (starts Wrangler backend on `:8788`)

---

## 2. One-Command Platform Setup

Run the bootstrap script once inside `flutter/` to generate `android/` & `ios/`, configure `INTERNET` + `lifesolver://` callback schemes + debug-only cleartext HTTP, and run `flutter pub get`:

**Windows (PowerShell):**
```powershell
cd flutter
powershell -ExecutionPolicy Bypass -File .\setup_platforms.ps1
```

**macOS / Linux:**
```bash
cd flutter
chmod +x setup_platforms.sh
./setup_platforms.sh
```

---

## 3. Running Locally or Building for Production

### Run on Local Emulator (against local `pnpm dev` on `:8788`)
```powershell
cd flutter
flutter run
```
Or from the repo root (auto-runs `adb reverse tcp:8788 tcp:8788` for physical Android USB devices):
```powershell
node scripts/flutter-emulator.js
```

### Run Local Emulator Directly Against Deployed Cloudflare Worker
```powershell
node scripts/flutter-emulator.js --prod
# or inside flutter/:
flutter run --dart-define=USE_PROD_API=true
```

### Build Release App (Cloudflare Production HTTPS)
```powershell
cd flutter
flutter build apk --release
# or App Bundle for Play Store:
flutter build appbundle --release
# or iOS:
flutter build ipa --release
```
*(Optional override if you deploy to a custom domain: `--dart-define=API_BASE_URL=https://api.yourdomain.com`)*

---

## 4. Cloudflare Google OAuth Setup (One-Time in Google Cloud + Cloudflare)

To make **"Continue with Google"** work everywhere (Web + Android + iOS + Emulators + Release APK):

1. In Google Cloud Console, add **Authorized redirect URIs** to your Web OAuth Client:
   - Production: `https://lifesolver.orbitsaas.cloud/api/auth/google/callback`
   - Local dev: `http://10.0.2.2:8788/api/auth/google/callback` and `http://localhost:8788/api/auth/google/callback`
2. Store your secrets in Cloudflare (or `backend/.dev.vars` locally):
   ```bash
   cd backend
   npx wrangler secret put GOOGLE_CLIENT_ID
   npx wrangler secret put GOOGLE_CLIENT_SECRET
   ```
3. *(Optional, for native one-tap Google sheet on Android/iOS)*: Create an Android OAuth Client (`app.lifesolver.lifesolver` + SHA-1) and/or iOS OAuth Client, and optionally set `GOOGLE_IOS_CLIENT_ID` via `wrangler secret put`. Without these, the Cloudflare browser PKCE flow still works automatically.

---

## 5. Verification

```powershell
cd flutter
flutter analyze
flutter test
```
