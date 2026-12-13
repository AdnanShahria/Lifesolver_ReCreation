#!/usr/bin/env pwsh
<#
.SYNOPSIS
  Bootstraps Android & iOS platform folders for LifeSolver Flutter without
  requiring any manual --dart-define flags or manifest edits.
#>
$ErrorActionPreference = 'Stop'

$flutterCmd = Get-Command flutter -ErrorAction SilentlyContinue
if (-not $flutterCmd) {
  Write-Error "Flutter SDK not found in PATH. Install Flutter >= 3.29.0 and retry."
  exit 1
}

Push-Location $PSScriptRoot
try {
  if (-not (Test-Path 'android') -or -not (Test-Path 'ios')) {
    Write-Host "Generating Android & iOS platform folders (org: app.lifesolver)..." -ForegroundColor Cyan
    flutter create --platforms=android,ios --org app.lifesolver .
  } else {
    Write-Host "android/ and ios/ already exist. Checking manifests..." -ForegroundColor Yellow
  }

  # 1. Patch Android main AndroidManifest.xml
  $mainManifest = Join-Path $PSScriptRoot 'android\app\src\main\AndroidManifest.xml'
  if (Test-Path $mainManifest) {
    $xmlText = Get-Content $mainManifest -Raw

    if ($xmlText -notmatch 'android\.permission\.INTERNET') {
      $xmlText = $xmlText -replace '(<manifest[^>]*>)', "`$1`n    <uses-permission android:name=`"android.permission.INTERNET`"/>"
    }

    if ($xmlText -match 'android:allowBackup="true"') {
      $xmlText = $xmlText -replace 'android:allowBackup="true"', 'android:allowBackup="false"'
    } elseif ($xmlText -notmatch 'android:allowBackup=') {
      $xmlText = $xmlText -replace '<application', '<application android:allowBackup="false"'
    }

    if ($xmlText -notmatch 'com\.linusu\.flutter_web_auth_2\.CallbackActivity') {
      $callbackBlock = @"
        <activity
            android:name="com.linusu.flutter_web_auth_2.CallbackActivity"
            android:exported="true"
            android:taskAffinity="">
            <intent-filter android:label="flutter_web_auth_2">
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="lifesolver" />
            </intent-filter>
        </activity>
"@
      $xmlText = $xmlText -replace '</application>', "$callbackBlock`n    </application>"
    }

    Set-Content -Path $mainManifest -Value $xmlText -Encoding UTF8
    Write-Host "Patched android/app/src/main/AndroidManifest.xml" -ForegroundColor Green
  }

  # 2. Create debug-only AndroidManifest.xml (cleartext HTTP for local :8788 emulator dev only)
  $debugManifestDir = Join-Path $PSScriptRoot 'android\app\src\debug'
  $debugManifest = Join-Path $debugManifestDir 'AndroidManifest.xml'
  if (-not (Test-Path $debugManifestDir)) {
    New-Item -ItemType Directory -Path $debugManifestDir -Force | Out-Null
  }
  if (-not (Test-Path $debugManifest)) {
    @'
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET"/>
    <application android:usesCleartextTraffic="true"/>
</manifest>
'@ | Set-Content -Path $debugManifest -Encoding UTF8
    Write-Host "Created debug-only AndroidManifest.xml" -ForegroundColor Green
  } else {
    $dbgText = Get-Content $debugManifest -Raw
    if ($dbgText -notmatch 'usesCleartextTraffic') {
      $dbgText = $dbgText -replace '</manifest>', "    <application android:usesCleartextTraffic=`"true`"/>`n</manifest>"
      Set-Content -Path $debugManifest -Value $dbgText -Encoding UTF8
      Write-Host "Updated debug AndroidManifest.xml with cleartext dev flag" -ForegroundColor Green
    }
  }

  # 3. Patch iOS Info.plist for lifesolver:// OAuth callback scheme
  $infoPlist = Join-Path $PSScriptRoot 'ios\Runner\Info.plist'
  if (Test-Path $infoPlist) {
    $plistText = Get-Content $infoPlist -Raw
    if ($plistText -notmatch '<string>lifesolver</string>') {
      if ($plistText -match '<key>CFBundleURLTypes</key>\s*<array>') {
        $schemeEntry = @"
		<dict>
			<key>CFBundleTypeRole</key>
			<string>Editor</string>
			<key>CFBundleURLSchemes</key>
			<array>
				<string>lifesolver</string>
			</array>
		</dict>
"@
        $plistText = $plistText -replace '(<key>CFBundleURLTypes</key>\s*<array>)', "`$1`n$schemeEntry"
      } else {
        $urlTypesBlock = @"
	<key>CFBundleURLTypes</key>
	<array>
		<dict>
			<key>CFBundleTypeRole</key>
			<string>Editor</string>
			<key>CFBundleURLSchemes</key>
			<array>
				<string>lifesolver</string>
			</array>
		</dict>
	</array>
"@
        $plistText = $plistText -replace '</dict>\s*</plist>', "$urlTypesBlock`n</dict>`n</plist>"
      }
      Set-Content -Path $infoPlist -Value $plistText -Encoding UTF8
      Write-Host "Patched ios/Runner/Info.plist with lifesolver:// URL scheme" -ForegroundColor Green
    }
  }

  Write-Host "Installing Dart/Flutter packages..." -ForegroundColor Cyan
  flutter pub get

  Write-Host "`nSetup complete! Next steps:" -ForegroundColor Green
  Write-Host "  1. Local emulator run:   flutter run"
  Write-Host "  2. Release APK build:    flutter build apk --release"
} finally {
  Pop-Location
}
