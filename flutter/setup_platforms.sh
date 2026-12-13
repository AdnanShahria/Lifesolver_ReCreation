#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

if ! command -v flutter >/dev/null 2>&1; then
  echo "Error: Flutter SDK not found in PATH. Install Flutter >= 3.29.0 and retry." >&2
  exit 1
fi

if [ ! -d "android" ] || [ ! -d "ios" ]; then
  echo "Generating Android & iOS platform folders (org: app.lifesolver)..."
  flutter create --platforms=android,ios --org app.lifesolver .
else
  echo "android/ and ios/ already exist. Checking manifests..."
fi

MAIN_MANIFEST="android/app/src/main/AndroidManifest.xml"
DEBUG_MANIFEST="android/app/src/debug/AndroidManifest.xml"
INFO_PLIST="ios/Runner/Info.plist"

if command -v python3 >/dev/null 2>&1; then
  python3 - "$MAIN_MANIFEST" "$INFO_PLIST" <<'PY'
import pathlib, re, sys

main_manifest = pathlib.Path(sys.argv[1])
info_plist = pathlib.Path(sys.argv[2])

if main_manifest.exists():
    text = main_manifest.read_text(encoding="utf-8")
    if "android.permission.INTERNET" not in text:
        text = re.sub(
            r"(<manifest[^>]*>)",
            r'\1\n    <uses-permission android:name="android.permission.INTERNET"/>',
            text,
            count=1,
        )
    if 'android:allowBackup="true"' in text:
        text = text.replace('android:allowBackup="true"', 'android:allowBackup="false"')
    elif "android:allowBackup=" not in text:
        text = text.replace("<application", '<application android:allowBackup="false"', 1)

    if "com.linusu.flutter_web_auth_2.CallbackActivity" not in text:
        callback = (
            '        <activity\n'
            '            android:name="com.linusu.flutter_web_auth_2.CallbackActivity"\n'
            '            android:exported="true"\n'
            '            android:taskAffinity="">\n'
            '            <intent-filter android:label="flutter_web_auth_2">\n'
            '                <action android:name="android.intent.action.VIEW" />\n'
            '                <category android:name="android.intent.category.DEFAULT" />\n'
            '                <category android:name="android.intent.category.BROWSABLE" />\n'
            '                <data android:scheme="lifesolver" />\n'
            '            </intent-filter>\n'
            '        </activity>\n'
        )
        text = text.replace("</application>", callback + "    </application>", 1)
    main_manifest.write_text(text, encoding="utf-8")

if info_plist.exists():
    plist = info_plist.read_text(encoding="utf-8")
    if "<string>lifesolver</string>" not in plist:
        entry = (
            "\t\t<dict>\n"
            "\t\t\t<key>CFBundleTypeRole</key>\n"
            "\t\t\t<string>Editor</string>\n"
            "\t\t\t<key>CFBundleURLSchemes</key>\n"
            "\t\t\t<array>\n"
            "\t\t\t\t<string>lifesolver</string>\n"
            "\t\t\t</array>\n"
            "\t\t</dict>\n"
        )
        if re.search(r"<key>CFBundleURLTypes</key>\s*<array>", plist):
            plist = re.sub(
                r"(<key>CFBundleURLTypes</key>\s*<array>)",
                r"\1\n" + entry,
                plist,
                count=1,
            )
        else:
            block = (
                "\t<key>CFBundleURLTypes</key>\n"
                "\t<array>\n"
                + entry
                + "\t</array>\n"
            )
            plist = re.sub(r"</dict>\s*</plist>", block + "</dict>\n</plist>", plist, count=1)
        info_plist.write_text(plist, encoding="utf-8")
PY
else
  echo "Warning: python3 not found; please apply CallbackActivity and Info.plist URL scheme patches from flutter/README.md manually."
fi

mkdir -p "$(dirname "$DEBUG_MANIFEST")"
if [ ! -f "$DEBUG_MANIFEST" ]; then
  cat > "$DEBUG_MANIFEST" <<'EOF'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET"/>
    <application android:usesCleartextTraffic="true"/>
</manifest>
EOF
fi

echo "Installing Dart/Flutter packages..."
flutter pub get

echo ""
echo "Setup complete! Next steps:"
echo "  1. Local emulator run:   flutter run"
echo "  2. Release APK build:    flutter build apk --release"
