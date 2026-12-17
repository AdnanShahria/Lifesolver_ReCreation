<#
.SYNOPSIS
  LifeSolver Flutter CLI Runner & Fast APK Builder (`/app` or `app`).

.DESCRIPTION
  Interactive menu and direct-mode runner for the LifeSolver Flutter app (`flutter/`).
  Supports local dev API (:8788) and Cloudflare prod API targets, auto-booting the
  Android emulator, USB physical device runs, fast single-ABI ARM64 debug/release APKs,
  Chrome web dev, and SDK/platform repair.

.EXAMPLE
  ./scripts/app.ps1
  ./scripts/app.ps1 -Mode emulator-local
  ./scripts/app.ps1 -Mode apk-fast
  ./scripts/app.ps1 -Mode apk-release
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $false, Position = 0)]
    [ValidateSet('emulator-local', 'emulator-prod', 'phone', 'phone-rebuild', 'apk-fast', 'apk-release', 'web', 'doctor', 'ota-release')]
    [string]$Mode,

    [Parameter(Mandatory = $false)]
    [string]$Avd,

    [Parameter(Mandatory = $false)]
    [string]$DeviceId,

    [Parameter(Mandatory = $false)]
    [switch]$NoOpenExplorer,

    [Parameter(Mandatory = $false)]
    [switch]$ForceRebuild,

    [Parameter(Mandatory = $false)]
    [switch]$Help
)

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$FlutterDir = Join-Path $RepoRoot 'flutter'
$SetupPlatformsScript = Join-Path $FlutterDir 'setup_platforms.ps1'
$FallbackFlutterBin = 'C:\src\flutter\bin\flutter.bat'
$DefaultAvdName = 'Medium_Phone_API_37.0'
$LocalApiPort = 8788
$WebPort = 8090

function Write-Section {
    param([string]$Title)
    Write-Host ''
    Write-Host ('=' * 64) -ForegroundColor DarkCyan
    Write-Host "  $Title" -ForegroundColor Cyan
    Write-Host ('=' * 64) -ForegroundColor DarkCyan
}

function Write-Info {
    param([string]$Message)
    Write-Host "[app] $Message" -ForegroundColor Gray
}

function Write-Success {
    param([string]$Message)
    Write-Host "[app] $Message" -ForegroundColor Green
}

function Write-Warn {
    param([string]$Message)
    Write-Host "[app] $Message" -ForegroundColor Yellow
}

function Write-Err {
    param([string]$Message)
    Write-Host "[app] $Message" -ForegroundColor Red
}

function Resolve-FlutterExe {
    $candidates = New-Object System.Collections.Generic.List[string]

    foreach ($cmdName in @('flutter.bat', 'flutter')) {
        $cmd = Get-Command $cmdName -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Source -and (Test-Path $cmd.Source)) {
            $candidates.Add($cmd.Source)
        }
    }

    if (Test-Path $FallbackFlutterBin) {
        $candidates.Add($FallbackFlutterBin)
    }

    if ($env:FLUTTER_ROOT) {
        $envFlutter = Join-Path $env:FLUTTER_ROOT 'bin\flutter.bat'
        if (Test-Path $envFlutter) {
            $candidates.Add($envFlutter)
        }
    }

    $resolved = $candidates | Select-Object -First 1
    if (-not $resolved) {
        throw "Flutter SDK not found on PATH or at '$FallbackFlutterBin'. Install Flutter >= 3.29.0 or run option [7] after installing."
    }

    # Ensure Flutter's bin directory is on PATH for child scripts (e.g., setup_platforms.ps1)
    $flutterBinDir = Split-Path -Parent $resolved
    $pathEntries = @($env:PATH -split ';' | Where-Object { $_ })
    if ($pathEntries -notcontains $flutterBinDir) {
        $env:PATH = "$flutterBinDir;$env:PATH"
    }

    return $resolved
}

function Get-FlutterCachePaths {
    param([Parameter(Mandatory = $true)][string]$FlutterExe)

    $binDir = Split-Path -Parent $FlutterExe
    $flutterRoot = Split-Path -Parent $binDir
    $cacheDir = Join-Path $flutterRoot 'bin\cache'

    return [PSCustomObject]@{
        FlutterRoot = $flutterRoot
        CacheDir    = $cacheDir
        DartSdkDir  = Join-Path $cacheDir 'dart-sdk'
        DartExe     = Join-Path $cacheDir 'dart-sdk\bin\dart.exe'
        DartTmpDir  = Join-Path $cacheDir 'dart-sdk.tmp'
        LockFile    = Join-Path $cacheDir 'flutter.bat.lock'
    }
}

function Test-ActiveDartInSdk {
    param([Parameter(Mandatory = $true)][string]$FlutterRoot)

    try {
        $procs = Get-Process -Name 'dart' -ErrorAction SilentlyContinue
        foreach ($p in $procs) {
            if ($p.Path -and $p.Path.StartsWith($FlutterRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
                return $true
            }
        }
    } catch {
        return $false
    }
    return $false
}

function Remove-StaleFlutterLocks {
    param(
        [Parameter(Mandatory = $true)]$CachePaths,
        [switch]$ForceWhenDartMissing
    )

    $dartPresent = Test-Path $CachePaths.DartExe
    if ($dartPresent -and -not $ForceWhenDartMissing) {
        return
    }

    if (Test-ActiveDartInSdk -FlutterRoot $CachePaths.FlutterRoot) {
        Write-Warn 'A Dart process from this Flutter SDK is currently running; skipping lock cleanup.'
        return
    }

    if (Test-Path $CachePaths.LockFile) {
        Write-Warn "Removing stale lock file: $($CachePaths.LockFile)"
        Remove-Item -LiteralPath $CachePaths.LockFile -Force -ErrorAction SilentlyContinue
    }

    if ((-not $dartPresent) -and (Test-Path $CachePaths.DartTmpDir)) {
        Write-Warn "Removing incomplete Dart SDK temp folder: $($CachePaths.DartTmpDir)"
        Remove-Item -LiteralPath $CachePaths.DartTmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Initialize-FlutterReady {
    param(
        [switch]$AutoCompleteCache,
        [switch]$Interactive
    )

    $flutterExe = Resolve-FlutterExe
    $cache = Get-FlutterCachePaths -FlutterExe $flutterExe

    if (-not (Test-Path $cache.DartExe)) {
        Write-Warn "Flutter Dart SDK cache is incomplete ($($cache.DartSdkDir) not ready)."
        if (Test-Path $cache.DartTmpDir) {
            Write-Warn "Found interrupted download folder: $($cache.DartTmpDir)"
        }

        $shouldRunVersion = $AutoCompleteCache.IsPresent
        if (-not $shouldRunVersion -and $Interactive) {
            $ans = Read-Host 'Trigger "flutter --version" now to complete the Dart SDK download? [Y/n]'
            $shouldRunVersion = [string]::IsNullOrWhiteSpace($ans) -or ($ans.Trim().ToLowerInvariant() -in @('y', 'yes'))
        }

        if ($shouldRunVersion) {
            Remove-StaleFlutterLocks -CachePaths $cache -ForceWhenDartMissing
            Write-Info 'Running "flutter --version" to complete SDK initialization...'
            & $flutterExe --version | Out-Host
            if ($LASTEXITCODE -ne 0 -or -not (Test-Path $cache.DartExe)) {
                throw 'Flutter SDK initialization did not complete cleanly. Try option [7] (Setup / Repair).'
            }
            Write-Success 'Flutter Dart SDK cache is ready.'
        } else {
            throw 'Flutter Dart SDK cache is not ready yet. Run option [7] or "flutter --version" to finish downloading.'
        }
    }

    return $flutterExe
}

function Initialize-AndroidPlatform {
    param([Parameter(Mandatory = $true)][string]$FlutterExe)

    $androidDir = Join-Path $FlutterDir 'android'
    if (Test-Path $androidDir) {
        return
    }

    Write-Warn "flutter/android has not been generated yet."
    if (-not (Test-Path $SetupPlatformsScript)) {
        throw "Platform bootstrap script not found at '$SetupPlatformsScript'."
    }

    Write-Info 'Running flutter/setup_platforms.ps1 to generate Android/iOS platforms & manifests...'
    & powershell -NoProfile -ExecutionPolicy Bypass -File $SetupPlatformsScript | Out-Host
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $androidDir)) {
        throw 'setup_platforms.ps1 failed to generate flutter/android.'
    }
    Write-Success 'flutter/android generated and patched.'
}

function Resolve-AndroidSdkRoot {
    foreach ($candidate in @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, (Join-Path $env:LOCALAPPDATA 'Android\Sdk'))) {
        if ($candidate -and (Test-Path $candidate)) {
            if (-not $env:ANDROID_HOME) { $env:ANDROID_HOME = $candidate }
            if (-not $env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT = $candidate }
            return $candidate
        }
    }
    return $null
}

function Resolve-AdbExe {
    $sdkRoot = Resolve-AndroidSdkRoot
    if ($sdkRoot) {
        $sdkAdb = Join-Path $sdkRoot 'platform-tools\adb.exe'
        if (Test-Path $sdkAdb) {
            return $sdkAdb
        }
    }

    $cmd = Get-Command 'adb.exe' -ErrorAction SilentlyContinue
    if (-not $cmd) {
        $cmd = Get-Command 'adb' -ErrorAction SilentlyContinue
    }
    if ($cmd -and $cmd.Source -and (Test-Path $cmd.Source)) {
        return $cmd.Source
    }

    throw "adb.exe not found. Ensure Android SDK Platform-Tools is installed under '$env:LOCALAPPDATA\Android\Sdk\platform-tools'."
}

function Resolve-EmulatorExe {
    $sdkRoot = Resolve-AndroidSdkRoot
    if ($sdkRoot) {
        $sdkEmulator = Join-Path $sdkRoot 'emulator\emulator.exe'
        if (Test-Path $sdkEmulator) {
            return $sdkEmulator
        }
    }

    $cmd = Get-Command 'emulator.exe' -ErrorAction SilentlyContinue
    if (-not $cmd) {
        $cmd = Get-Command 'emulator' -ErrorAction SilentlyContinue
    }
    if ($cmd -and $cmd.Source -and (Test-Path $cmd.Source)) {
        return $cmd.Source
    }

    throw "emulator.exe not found. Ensure Android Emulator is installed under '$env:LOCALAPPDATA\Android\Sdk\emulator'."
}

function Invoke-NativeQuiet {
    param(
        [Parameter(Mandatory = $true)][string]$Executable,
        [Parameter(Mandatory = $true)][string[]]$Arguments
    )

    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $Executable @Arguments 2>&1 | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] }
        return ,$output
    } finally {
        $ErrorActionPreference = $prevEap
    }
}

function Get-AdbDevices {
    param([Parameter(Mandatory = $true)][string]$AdbExe)

    $lines = Invoke-NativeQuiet -Executable $AdbExe -Arguments @('devices')
    $devices = New-Object System.Collections.Generic.List[object]

    foreach ($line in $lines) {
        $trimmed = ([string]$line).Trim()
        if (-not $trimmed -or $trimmed.StartsWith('List of devices') -or $trimmed.StartsWith('*')) {
            continue
        }
        if ($trimmed -match '^(\S+)\s+(\S+)') {
            $id = $Matches[1]
            $state = $Matches[2]
            $devices.Add([PSCustomObject]@{
                Id         = $id
                State      = $state
                IsEmulator = $id.StartsWith('emulator-')
            })
        }
    }

    return $devices
}

function Start-AndroidEmulator {
    param(
        [Parameter(Mandatory = $true)][string]$AdbExe,
        [string]$PreferredAvd
    )

    $existing = @(Get-AdbDevices -AdbExe $AdbExe | Where-Object { $_.IsEmulator -and $_.State -eq 'device' })
    if ($existing.Count -gt 0) {
        $emuId = $existing[0].Id
        Write-Success "Using already-booted Android emulator: $emuId"
        return $emuId
    }

    $emulatorExe = Resolve-EmulatorExe
    $avds = @(Invoke-NativeQuiet -Executable $emulatorExe -Arguments @('-list-avds') | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ })
    if ($avds.Count -eq 0) {
        throw 'No Android Virtual Devices (AVDs) found. Create one in Android Studio Device Manager.'
    }

    $selectedAvd = $null
    if ($PreferredAvd) {
        if ($avds -contains $PreferredAvd) {
            $selectedAvd = $PreferredAvd
        } else {
            throw "Requested AVD '$PreferredAvd' not found. Available AVDs: $($avds -join ', ')"
        }
    } elseif ($avds -contains $DefaultAvdName) {
        $selectedAvd = $DefaultAvdName
    } else {
        $selectedAvd = $avds[0]
    }

    Write-Info "Booting Android emulator '$selectedAvd'..."
    Start-Process -FilePath $emulatorExe -ArgumentList @('-avd', $selectedAvd) -WindowStyle Normal | Out-Null

    Write-Info 'Waiting for emulator ADB connection (adb wait-for-device)...'
    Invoke-NativeQuiet -Executable $AdbExe -Arguments @('wait-for-device') | Out-Null

    $deadline = (Get-Date).AddSeconds(120)
    $emuId = $null
    while ((Get-Date) -lt $deadline) {
        $online = @(Get-AdbDevices -AdbExe $AdbExe | Where-Object { $_.IsEmulator -and $_.State -eq 'device' })
        if ($online.Count -gt 0) {
            $emuId = $online[0].Id
            $bootLines = Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $emuId, 'shell', 'getprop', 'sys.boot_completed')
            $bootCompleted = (($bootLines | Out-String)).Trim()
            if ($bootCompleted -eq '1') {
                Write-Success "Emulator '$selectedAvd' ($emuId) booted and ready."
                return $emuId
            }
        }
        Start-Sleep -Seconds 2
    }

    if ($emuId) {
        Write-Warn "Emulator $emuId is online (boot animation may still be finishing)."
        return $emuId
    }

    throw "Timed out waiting for Android emulator '$selectedAvd' to come online."
}

function Invoke-AdbReverse {
    param(
        [Parameter(Mandatory = $true)][string]$AdbExe,
        [Parameter(Mandatory = $true)][string]$TargetDeviceId,
        [int]$Port = $LocalApiPort
    )

    try {
        Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $TargetDeviceId, 'reverse', "tcp:$Port", "tcp:$Port") | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-Success "ADB reverse enabled: device tcp:$Port -> host tcp:$Port ($TargetDeviceId)"
        } else {
            Write-Warn "adb reverse tcp:$Port failed for $TargetDeviceId (continuing anyway)."
        }
    } catch {
        Write-Warn "Could not configure adb reverse for ${TargetDeviceId}: $($_.Exception.Message)"
    }
}

function Optimize-AndroidDebugSession {
    param(
        [Parameter(Mandatory = $true)][string]$AdbExe,
        [Parameter(Mandatory = $true)][string]$TargetDeviceId,
        [string]$PackageName = 'app.lifesolver.lifesolver'
    )

    try {
        Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $TargetDeviceId, 'shell', 'dumpsys', 'deviceidle', 'whitelist', "+$PackageName") | Out-Null
        Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $TargetDeviceId, 'shell', 'settings', 'put', 'global', 'stay_on_while_plugged_in', '3') | Out-Null

        $freezerLines = Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $TargetDeviceId, 'shell', 'settings', 'get', 'global', 'cached_apps_freezer')
        $freezerState = (($freezerLines | Out-String)).Trim()
        if ($freezerState -ne 'disabled') {
            Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $TargetDeviceId, 'shell', 'settings', 'put', 'global', 'cached_apps_freezer', 'disabled') | Out-Null
            $verifyLines = Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $TargetDeviceId, 'shell', 'settings', 'get', 'global', 'cached_apps_freezer')
            $verifyState = (($verifyLines | Out-String)).Trim()
            if ($verifyState -eq 'disabled') {
                Write-Success "Disabled cached_apps_freezer on $TargetDeviceId to prevent background freeze disconnects."
            } else {
                Write-Warn "Could not disable cached_apps_freezer (current: $verifyState). On ColorOS/OPPO, disable App Quick Freeze & allow background activity for $PackageName in Settings."
            }
        } else {
            Write-Success "Debug keep-alive applied ($PackageName whitelisted, stay_on_while_plugged_in=3, cached_apps_freezer=disabled)."
        }
    } catch {
        Write-Warn "Could not apply Android debug session optimizations for ${TargetDeviceId}: $($_.Exception.Message)"
        Write-Warn "If disconnects persist on ColorOS/OPPO, allow background activity and disable App Quick Freeze for $PackageName in phone Settings."
    }
}

function Test-AndroidDebugAppInstalled {
    param(
        [Parameter(Mandatory = $true)][string]$AdbExe,
        [Parameter(Mandatory = $true)][string]$TargetDeviceId,
        [string]$PackageName = 'app.lifesolver.lifesolver'
    )

    try {
        $lines = Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $TargetDeviceId, 'shell', 'dumpsys', 'package', $PackageName)
        $text = ($lines | Out-String)
        $hasPkg = ($text -match [regex]::Escape("Package [$PackageName]")) -or ($text -match 'versionName=')
        $isDebuggable = $text -match 'flags=\[[^\]]*DEBUGGABLE'
        return ($hasPkg -and $isDebuggable)
    } catch {
        return $false
    }
}

function Save-PhoneInstallStamp {
    param([Parameter(Mandatory = $true)][string]$TargetDeviceId)

    try {
        $dartToolDir = Join-Path $FlutterDir '.dart_tool'
        if (-not (Test-Path $dartToolDir)) {
            New-Item -ItemType Directory -Path $dartToolDir -Force | Out-Null
        }
        $safeId = ($TargetDeviceId -replace '[^a-zA-Z0-9_-]', '_')
        $stampPath = Join-Path $dartToolDir "last_phone_install_$safeId.stamp"
        (Get-Date).ToUniversalTime().ToString('o') | Set-Content -Path $stampPath -Encoding UTF8
    } catch {
        Write-Warn "Could not save phone install timestamp: $($_.Exception.Message)"
    }
}

function Test-NativeRebuildRequired {
    param([Parameter(Mandatory = $true)][string]$TargetDeviceId)

    $safeId = ($TargetDeviceId -replace '[^a-zA-Z0-9_-]', '_')
    $stampPath = Join-Path $FlutterDir ".dart_tool\last_phone_install_$safeId.stamp"
    $debugApkPath = Join-Path $FlutterDir 'build\app\outputs\flutter-apk\app-debug.apk'

    $refTime = $null
    if (Test-Path $stampPath) {
        $refTime = (Get-Item $stampPath).LastWriteTime
    }
    if (Test-Path $debugApkPath) {
        $apkTime = (Get-Item $debugApkPath).LastWriteTime
        if (($null -eq $refTime) -or ($apkTime -gt $refTime)) {
            $refTime = $apkTime
        }
    }

    if ($null -eq $refTime) {
        return [PSCustomObject]@{
            Required = $true
            Reason   = 'No previous debug build/install stamp found'
        }
    }

    foreach ($fileRel in @('pubspec.yaml', 'pubspec.lock')) {
        $filePath = Join-Path $FlutterDir $fileRel
        if ((Test-Path $filePath) -and ((Get-Item $filePath).LastWriteTime -gt $refTime)) {
            return [PSCustomObject]@{
                Required = $true
                Reason   = "$fileRel changed since last install"
            }
        }
    }

    $assetsDir = Join-Path $FlutterDir 'assets'
    if (Test-Path $assetsDir) {
        $newerAsset = Get-ChildItem -Path $assetsDir -Recurse -File -ErrorAction SilentlyContinue |
            Where-Object { $_.LastWriteTime -gt $refTime } |
            Select-Object -First 1
        if ($newerAsset) {
            return [PSCustomObject]@{
                Required = $true
                Reason   = "Asset changed ($($newerAsset.Name))"
            }
        }
    }

    $androidDir = Join-Path $FlutterDir 'android'
    if (Test-Path $androidDir) {
        $newerAndroid = Get-ChildItem -Path $androidDir -Recurse -File -ErrorAction SilentlyContinue |
            Where-Object {
                ($_.FullName -notmatch '\\(\.gradle|build|\.cxx|\.idea)\\') -and
                ($_.Name -ne 'local.properties') -and
                ($_.LastWriteTime -gt $refTime)
            } |
            Select-Object -First 1
        if ($newerAndroid) {
            return [PSCustomObject]@{
                Required = $true
                Reason   = "Android native file changed ($($newerAndroid.Name))"
            }
        }
    }

    return [PSCustomObject]@{
        Required = $false
        Reason   = 'No pubspec/assets/android changes'
    }
}

function Invoke-FlutterInAppDir {
    param(
        [Parameter(Mandatory = $true)][string]$FlutterExe,
        [Parameter(Mandatory = $true)][string[]]$Arguments
    )

    if (-not (Test-Path $FlutterDir)) {
        throw "Flutter project directory not found at '$FlutterDir'."
    }

    Write-Info "Running: flutter $($Arguments -join ' ')"
    Push-Location $FlutterDir
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & $FlutterExe @Arguments | Out-Host
        if ($null -eq $LASTEXITCODE) {
            return 0
        }
        return [int]$LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prevEap
        Pop-Location
    }
}

function Start-EmulatorMode {
    param([switch]$ProdApi)

    $label = if ($ProdApi) { 'Cloudflare Prod API' } else { "Local Dev API :$LocalApiPort" }
    Write-Section "Run on Android Emulator ($label)"

    $flutterExe = Initialize-FlutterReady -AutoCompleteCache
    Initialize-AndroidPlatform -FlutterExe $flutterExe
    $adbExe = Resolve-AdbExe
    $emuId = Start-AndroidEmulator -AdbExe $adbExe -PreferredAvd $Avd

    if (-not $ProdApi) {
        Invoke-AdbReverse -AdbExe $adbExe -TargetDeviceId $emuId -Port $LocalApiPort
    }

    $flutterArgs = @('run', '-d', $emuId)
    if ($ProdApi) {
        $flutterArgs += '--dart-define=USE_PROD_API=true'
        Write-Info 'API Target: Cloudflare Production'
    } else {
        Write-Info "API Target: Local Wrangler Dev (:$LocalApiPort)"
    }

    $code = Invoke-FlutterInAppDir -FlutterExe $flutterExe -Arguments $flutterArgs
    if ($code -ne 0) {
        throw "flutter run exited with code $code."
    }
}

function Start-PhoneMode {
    param([switch]$ForceRebuildInstall)

    Write-Section 'Run on Connected Physical Phone (USB / ADB)'

    $flutterExe = Initialize-FlutterReady -AutoCompleteCache
    Initialize-AndroidPlatform -FlutterExe $flutterExe
    $adbExe = Resolve-AdbExe

    $allDevices = @(Get-AdbDevices -AdbExe $adbExe)
    $physicalOnline = @($allDevices | Where-Object { (-not $_.IsEmulator) -and $_.State -eq 'device' })
    $physicalBlocked = @($allDevices | Where-Object { (-not $_.IsEmulator) -and $_.State -ne 'device' })

    if ($physicalOnline.Count -eq 0) {
        if ($physicalBlocked.Count -gt 0) {
            $details = ($physicalBlocked | ForEach-Object { "$($_.Id) ($($_.State))" }) -join ', '
            throw "Physical phone detected but not ready: $details. Unlock the phone and accept the USB Debugging prompt."
        }
        throw 'No physical Android phone detected via ADB. Connect via USB and enable USB Debugging.'
    }

    $targetId = $null
    if ($DeviceId) {
        $match = $physicalOnline | Where-Object { $_.Id -eq $DeviceId } | Select-Object -First 1
        if (-not $match) {
            throw "Physical device '$DeviceId' not found online. Connected: $(($physicalOnline.Id) -join ', ')"
        }
        $targetId = $match.Id
    } elseif ($physicalOnline.Count -eq 1) {
        $targetId = $physicalOnline[0].Id
    } else {
        Write-Host 'Multiple physical devices detected:' -ForegroundColor Yellow
        for ($i = 0; $i -lt $physicalOnline.Count; $i++) {
            Write-Host "  [$($i + 1)] $($physicalOnline[$i].Id)"
        }
        $pick = Read-Host 'Select device number [1]'
        $idx = 0
        if (-not [string]::IsNullOrWhiteSpace($pick)) {
            if (-not [int]::TryParse($pick.Trim(), [ref]$idx) -or $idx -lt 1 -or $idx -gt $physicalOnline.Count) {
                throw 'Invalid device selection.'
            }
            $idx -= 1
        }
        $targetId = $physicalOnline[$idx].Id
    }

    Write-Success "Target physical device: $targetId"
    Invoke-AdbReverse -AdbExe $adbExe -TargetDeviceId $targetId -Port $LocalApiPort
    Optimize-AndroidDebugSession -AdbExe $adbExe -TargetDeviceId $targetId
    Write-Info 'API Target: Cloudflare Production (https://lifesolver.orbitsaas.cloud)'

    $pkg = 'app.lifesolver.lifesolver'
    $useForce = $ForceRebuild.IsPresent -or $ForceRebuildInstall.IsPresent
    $debugInstalled = $false
    $rebuildCheck = $null

    if (-not $useForce) {
        $debugInstalled = Test-AndroidDebugAppInstalled -AdbExe $adbExe -TargetDeviceId $targetId -PackageName $pkg
        if ($debugInstalled) {
            $rebuildCheck = Test-NativeRebuildRequired -TargetDeviceId $targetId
        }
    }

    if ((-not $useForce) -and $debugInstalled -and ($null -ne $rebuildCheck) -and (-not $rebuildCheck.Required)) {
        Write-Success "Already installed (debug) & $($rebuildCheck.Reason) - fast updating via flutter attach (no reinstall)!"
        Write-Info "Press 'r' (Hot Reload) or 'R' (Hot Restart) once attached. Use '3F' or -ForceRebuild to force a full APK reinstall."

        Invoke-NativeQuiet -Executable $adbExe -Arguments @('-s', $targetId, 'shell', 'am', 'force-stop', $pkg) | Out-Null
        Invoke-NativeQuiet -Executable $adbExe -Arguments @('-s', $targetId, 'shell', 'am', 'start', '-n', "$pkg/.MainActivity") | Out-Null
        Start-Sleep -Milliseconds 600

        $code = Invoke-FlutterInAppDir -FlutterExe $flutterExe -Arguments @('attach', '-d', $targetId, '--app-id', $pkg, '--dart-define=USE_PROD_API=true')
        if ($code -ne 0) {
            throw "flutter attach exited with code $code."
        }
        return
    }

    if ($useForce) {
        Write-Info 'Force rebuild requested - running full Gradle build & APK install.'
    } elseif (-not $debugInstalled) {
        Write-Info "Debug build of $pkg not detected on $targetId - running full Gradle build & APK install."
    } elseif ($null -ne $rebuildCheck) {
        Write-Info "$($rebuildCheck.Reason) - running full Gradle build & APK install."
    }

    Write-Info "Tip: If USB/ADB disconnects mid-session, run 'flutter attach -d $targetId' in flutter/ to reconnect without rebuilding."
    $code = Invoke-FlutterInAppDir -FlutterExe $flutterExe -Arguments @('run', '-d', $targetId, '--dart-define=USE_PROD_API=true')
    if ($code -ne 0) {
        throw "flutter run exited with code $code."
    }
    Save-PhoneInstallStamp -TargetDeviceId $targetId
}

function Open-ApkInExplorer {
    param(
        [Parameter(Mandatory = $true)][string]$ApkPath,
        [Parameter(Mandatory = $true)][string]$ApkDir
    )

    if ($NoOpenExplorer) {
        return
    }

    if (Test-Path $ApkPath) {
        Start-Process -FilePath 'explorer.exe' -ArgumentList @("/select,`"$ApkPath`"") | Out-Null
    } elseif (Test-Path $ApkDir) {
        Start-Process -FilePath 'explorer.exe' -ArgumentList @("`"$ApkDir`"") | Out-Null
    }
}

function Invoke-ApkBuild {
    param([switch]$Release)

    $modeLabel = if ($Release) { 'Release APK (Production API, ARM64)' } else { 'Fast Debug APK (ARM64)' }
    Write-Section $modeLabel

    $flutterExe = Initialize-FlutterReady -AutoCompleteCache
    Initialize-AndroidPlatform -FlutterExe $flutterExe

    $buildArgs = @('build', 'apk')
    if ($Release) {
        $buildArgs += @('--release', '--target-platform', 'android-arm64', '--dart-define=USE_PROD_API=true')
        $apkFileName = 'app-release.apk'
    } else {
        $buildArgs += @('--debug', '--target-platform', 'android-arm64', '--dart-define=USE_PROD_API=true')
        $apkFileName = 'app-debug.apk'
    }

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    $code = Invoke-FlutterInAppDir -FlutterExe $flutterExe -Arguments $buildArgs
    $stopwatch.Stop()

    if ($code -ne 0) {
        throw "flutter build apk exited with code $code."
    }

    $apkDir = Join-Path $FlutterDir 'build\app\outputs\flutter-apk'
    $apkPath = Join-Path $apkDir $apkFileName
    if (-not (Test-Path $apkPath)) {
        throw "Expected APK not found at '$apkPath'."
    }

    $sizeMb = [Math]::Round(((Get-Item $apkPath).Length / 1MB), 2)
    Write-Success ("Built in {0:N1}s: {1} ({2:N2} MB)" -f $stopwatch.Elapsed.TotalSeconds, $apkPath, $sizeMb)

    $installed = $false
    $adbExe = $null
    try {
        $adbExe = Resolve-AdbExe
    } catch {
        $adbExe = $null
    }

    if ($adbExe) {
        $onlineDevices = @(Get-AdbDevices -AdbExe $adbExe | Where-Object { $_.State -eq 'device' })
        if ($onlineDevices.Count -gt 0) {
            # Prefer physical device if both physical and emulator are connected
            $preferred = $onlineDevices | Sort-Object @{ Expression = { $_.IsEmulator }; Ascending = $true } | Select-Object -First 1
            $target = if ($DeviceId) { $DeviceId } else { $preferred.Id }

            Write-Info "Installing APK onto connected device '$target' via adb install -r..."
            & $adbExe -s $target install -r $apkPath | Out-Host
            if ($LASTEXITCODE -eq 0) {
                Write-Success "APK installed successfully on $target."
                $installed = $true
                if (-not $Release) {
                    Save-PhoneInstallStamp -TargetDeviceId $target
                }
            } else {
                Write-Warn "adb install -r failed on $target (exit code $LASTEXITCODE)."
            }
        } else {
            Write-Info 'No connected Android device/emulator found for auto-install.'
        }
    }

    if (-not $Release) {
        # Fast Debug APK always opens Explorer to the APK folder
        Open-ApkInExplorer -ApkPath $apkPath -ApkDir $apkDir
    } elseif (-not $installed) {
        # Release APK opens Explorer when not auto-installed on a device
        Open-ApkInExplorer -ApkPath $apkPath -ApkDir $apkDir
    }
}

function Start-WebMode {
    Write-Section "Run Flutter App on Localhost (Chrome Web :$WebPort)"

    $flutterExe = Initialize-FlutterReady -AutoCompleteCache
    $code = Invoke-FlutterInAppDir -FlutterExe $flutterExe -Arguments @('run', '-d', 'chrome', "--web-port=$WebPort")
    if ($code -ne 0) {
        throw "flutter run -d chrome exited with code $code."
    }
}

function Invoke-DoctorAndRepair {
    Write-Section 'Setup / Repair Flutter SDK, Android Platforms & Doctor'

    $flutterExe = Resolve-FlutterExe
    $cache = Get-FlutterCachePaths -FlutterExe $flutterExe

    Remove-StaleFlutterLocks -CachePaths $cache

    if (-not (Test-Path $cache.DartExe)) {
        Write-Info 'Dart SDK missing; running "flutter --version" to download/repair...'
        & $flutterExe --version | Out-Host
        if ($LASTEXITCODE -ne 0) {
            throw 'Failed to initialize Flutter Dart SDK.'
        }
    }

    Write-Info 'Running flutter doctor...'
    & $flutterExe doctor | Out-Host

    $androidDir = Join-Path $FlutterDir 'android'
    if (-not (Test-Path $androidDir)) {
        Initialize-AndroidPlatform -FlutterExe $flutterExe
    } else {
        Write-Success "flutter/android already exists ($androidDir)."
    }

    Write-Info 'Running flutter pub get...'
    $code = Invoke-FlutterInAppDir -FlutterExe $flutterExe -Arguments @('pub', 'get')
    if ($code -ne 0) {
        throw "flutter pub get exited with code $code."
    }

    Write-Success 'Flutter SDK, Android platforms, and dependencies are healthy.'
}

function Invoke-OtaRelease {
    Write-Info 'Building Release APK for Cloudflare R2 OTA...'
    Invoke-ApkBuild -Release

    $apkPath = Join-Path $FlutterDir 'build\app\outputs\flutter-apk\app-release.apk'
    if (-not (Test-Path $apkPath)) {
        throw "Release APK not found at $apkPath"
    }

    $pubspecPath = Join-Path $FlutterDir 'pubspec.yaml'
    $verLine = (Get-Content $pubspecPath | Where-Object { $_ -match '^version:\s*(.+)$' } | Select-Object -First 1)
    $rawVer = if ($verLine -match '^version:\s*([^\s+]+)\+?(\d*)') { $Matches[1] } else { '3.2.0' }
    $buildNum = if ($verLine -match '^version:\s*[^\s+]+\+(\d+)') { [int]$Matches[1] } else { 1 }

    $metaPath = Join-Path $env:TEMP 'lifesolver-version.json'
    @{
        version      = $rawVer
        build        = $buildNum
        downloadUrl  = 'https://lifesolver.orbitsaas.cloud/api/system/download-apk'
        releaseNotes = "LifeSolver v$rawVer (build $buildNum)"
        updatedAt    = (Get-Date).ToUniversalTime().ToString('o')
    } | ConvertTo-Json | Set-Content -Path $metaPath -Encoding UTF8

    Write-Info 'Uploading APK and version.json to Cloudflare R2 (lifesolver-r2)...'
    Push-Location (Join-Path $RepoRoot 'backend')
    try {
        npx wrangler r2 object put lifesolver-r2/releases/lifesolver-latest.apk --file="$apkPath" --remote | Out-Host
        if ($LASTEXITCODE -ne 0) { throw 'Failed to upload APK to R2.' }
        npx wrangler r2 object put lifesolver-r2/releases/version.json --file="$metaPath" --remote | Out-Host
        if ($LASTEXITCODE -ne 0) { throw 'Failed to upload version.json to R2.' }
    } finally {
        Pop-Location
    }
    Write-Success "OTA Release v$rawVer+$buildNum published to Cloudflare R2!"
}

function Invoke-SelectedMode {
    param([Parameter(Mandatory = $true)][string]$TargetMode)

    switch ($TargetMode) {
        'emulator-local' { Start-EmulatorMode }
        'emulator-prod'  { Start-EmulatorMode -ProdApi }
        'phone'          { Start-PhoneMode }
        'phone-rebuild'  { Start-PhoneMode -ForceRebuildInstall }
        'apk-fast'       { Invoke-ApkBuild }
        'apk-release'    { Invoke-ApkBuild -Release }
        'ota-release'    { Invoke-OtaRelease }
        'web'            { Start-WebMode }
        'doctor'         { Invoke-DoctorAndRepair }
        default          { throw "Unsupported mode: $TargetMode" }
    }
}

function Show-Banner {
    param([string]$FlutterStatus, [string]$AndroidStatus, [string]$DeviceSummary)

    Write-Host ''
    Write-Host '  LifeSolver CLI' -ForegroundColor White
    Write-Host '  ─────────────────────────────────────────' -ForegroundColor DarkGray
    Write-Host "  Flutter : $FlutterStatus" -ForegroundColor DarkGray
    Write-Host "  Devices : $DeviceSummary" -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  1. Emulator (Local API)'
    Write-Host '  2. Emulator (Production API)'
    Write-Host '  3. Physical Phone (USB - Smart Fast Update) [3F = Force Reinstall]'
    Write-Host '  4. Fast Debug APK'
    Write-Host '  5. Release APK (ARM64)'
    Write-Host '  6. Web (Chrome :8090)'
    Write-Host '  7. Doctor / Repair'
    Write-Host '  8. OTA Release (Cloudflare R2)' -ForegroundColor Cyan
    Write-Host '  Q. Quit' -ForegroundColor DarkGray
    Write-Host ''
}

function Get-PreflightSummary {
    $flutterStatus = 'Not found'
    try {
        $fExe = Resolve-FlutterExe
        $cache = Get-FlutterCachePaths -FlutterExe $fExe
        if (Test-Path $cache.DartExe) {
            $flutterStatus = "Ready ($fExe)"
        } else {
            $flutterStatus = "Incomplete cache ($($cache.DartSdkDir) missing - choose [7] or press [1]-[6] to finish)"
        }
    } catch {
        $flutterStatus = "Missing ($($_.Exception.Message))"
    }

    $androidDir = Join-Path $FlutterDir 'android'
    $androidStatus = if (Test-Path $androidDir) { 'flutter/android ready' } else { 'flutter/android not generated yet (auto-runs setup_platforms.ps1)' }

    $deviceSummary = 'None'
    try {
        $adb = Resolve-AdbExe
        $devs = @(Get-AdbDevices -AdbExe $adb)
        if ($devs.Count -gt 0) {
            $deviceSummary = ($devs | ForEach-Object { "$($_.Id) [$($_.State)]" }) -join ', '
        } else {
            $deviceSummary = "None booted (default AVD: $DefaultAvdName)"
        }
    } catch {
        $deviceSummary = 'adb unavailable'
    }

    return @{
        Flutter = $flutterStatus
        Android = $androidStatus
        Devices = $deviceSummary
    }
}

function Show-Usage {
    Write-Host @'
LifeSolver Flutter Runner & APK Builder

Usage:
  /app                  Open interactive menu
  app                   Open interactive menu (via app.cmd or PowerShell profile)
  app -Mode <mode>      Run a mode directly

Modes:
  emulator-local        Run on Android Emulator targeting Local Dev API (:8788)
  emulator-prod         Run on Android Emulator targeting Cloudflare Prod API
  phone                 Run on connected physical Android phone (auto fast-attach if already installed)
  phone-rebuild         Force full Gradle rebuild & APK reinstall on connected physical phone
  apk-fast              Build single-ABI ARM64 debug APK (Prod API) + auto-install + open folder
  apk-release           Build ARM64 release APK (prod API) + auto-install or open folder
  web                   Run Flutter web app on localhost:8090 (Chrome)
  doctor                Clean stale locks if needed, run flutter doctor, setup platforms & pub get

Optional flags:
  -Avd <name>           Preferred AVD name (default: Medium_Phone_API_37.0)
  -DeviceId <id>        Specific ADB device serial
  -NoOpenExplorer       Skip opening Windows Explorer after APK builds
  -ForceRebuild         Force full Gradle rebuild & APK reinstall in phone mode
'@
}

if ($Help) {
    Show-Usage
    exit 0
}

try {
    if ($PSBoundParameters.ContainsKey('Mode') -and $Mode) {
        Invoke-SelectedMode -TargetMode $Mode
        exit 0
    }

    while ($true) {
        $summary = Get-PreflightSummary
        Show-Banner -FlutterStatus $summary.Flutter -AndroidStatus $summary.Android -DeviceSummary $summary.Devices

        # Check Dart cache readiness upfront in interactive mode so the user gets an immediate warning & offer
        try {
            $fExe = Resolve-FlutterExe
            $cache = Get-FlutterCachePaths -FlutterExe $fExe
            if (-not (Test-Path $cache.DartExe)) {
                Initialize-FlutterReady -Interactive | Out-Null
            }
        } catch {
            Write-Warn $_.Exception.Message
        }

        $choice = Read-Host 'Select an option [1-8, Q]'
        if ($null -eq $choice) {
            exit 0
        }

        $trimmed = $choice.Trim().ToUpperInvariant()
        $modeMap = @{
            '1'  = 'emulator-local'
            '2'  = 'emulator-prod'
            '3'  = 'phone'
            '3F' = 'phone-rebuild'
            '4'  = 'apk-fast'
            '5' = 'apk-release'
            '6' = 'web'
            '7' = 'doctor'
            '8' = 'ota-release'
        }

        if ($trimmed -in @('Q', 'QUIT', 'EXIT', '0')) {
            Write-Info 'Bye.'
            exit 0
        }

        if (-not $modeMap.ContainsKey($trimmed)) {
            Write-Warn "Invalid selection '$choice'. Enter 1-8 or Q."
            continue
        }

        try {
            Invoke-SelectedMode -TargetMode $modeMap[$trimmed]
        } catch {
            Write-Err $_.Exception.Message
        }

        Write-Host ''
        $again = Read-Host 'Press Enter to return to menu, or Q to quit'
        if ($again -and $again.Trim().ToUpperInvariant() -in @('Q', 'QUIT', 'EXIT')) {
            exit 0
        }
    }
} catch {
    Write-Err $_.Exception.Message
    exit 1
}
