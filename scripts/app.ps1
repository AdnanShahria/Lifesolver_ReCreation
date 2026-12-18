<#
.SYNOPSIS
  LifeSolver Flutter CLI Runner, USB Live Sync & APK Builder (`app`).

.DESCRIPTION
  Terminal GUI and direct-mode runner for the LifeSolver Flutter app (`flutter/`).
  Supports USB physical phone live code push (`flutter run`), reliable VM Service attach,
  real-time sync detection for Dart/native changes, Android emulator, fast ARM64 APK builds,
  Chrome web dev, Cloudflare R2 OTA release, and device/logcat diagnostics.

.EXAMPLE
  ./scripts/app.ps1
  ./scripts/app.ps1 -Mode phone
  ./scripts/app.ps1 -Mode phone-rebuild
  ./scripts/app.ps1 -Mode emulator-local
  ./scripts/app.ps1 -Mode apk-fast
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $false, Position = 0)]
    [ValidateSet('emulator-local', 'emulator-prod', 'phone', 'phone-rebuild', 'phone-attach', 'phone-restart', 'phone-logs', 'apk-fast', 'apk-release', 'web', 'doctor', 'ota-release')]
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

# Ensure clean UTF-8 box-drawing & icon rendering in Windows PowerShell / Terminal
try {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    [Console]::InputEncoding = [System.Text.Encoding]::UTF8
    $OutputEncoding = [System.Text.Encoding]::UTF8
} catch {}

$RepoRoot = Split-Path -Parent $PSScriptRoot
$FlutterDir = Join-Path $RepoRoot 'flutter'
$SetupPlatformsScript = Join-Path $FlutterDir 'setup_platforms.ps1'
$FallbackFlutterBin = 'C:\src\flutter\bin\flutter.bat'
$DefaultAvdName = 'Medium_Phone_API_37.0'
$LocalApiPort = 8788
$WebPort = 8090
$AppPackage = 'app.lifesolver.lifesolver'
$ProdApiUrl = 'https://lifesolver.orbitsaas.cloud'

# ── Terminal GUI Box Drawing Helpers ────────────────────────────────────────
$script:BoxInnerWidth = 78

function Write-Section {
    param([string]$Title)
    Write-Host ''
    Write-BoxHeader -Title $Title -Subtitle $null -Color 'Cyan'
}

function Write-Info {
    param([string]$Message)
    Write-Host "  [app] $Message" -ForegroundColor Gray
}

function Write-Success {
    param([string]$Message)
    Write-Host "  [app] $Message" -ForegroundColor Green
}

function Write-Warn {
    param([string]$Message)
    Write-Host "  [app] $Message" -ForegroundColor Yellow
}

function Write-Err {
    param([string]$Message)
    Write-Host "  [app] $Message" -ForegroundColor Red
}

function Format-BoxCell {
    param(
        [string]$Text,
        [int]$Width = $script:BoxInnerWidth
    )
    if ($null -eq $Text) { $Text = '' }
    if ($Text.Length -gt $Width) {
        return $Text.Substring(0, [Math]::Max(0, $Width - 3)) + '...'
    }
    return $Text.PadRight($Width)
}

function Write-BoxHeader {
    param(
        [Parameter(Mandatory = $true)][string]$Title,
        [string]$Subtitle,
        [string]$Color = 'Cyan'
    )
    $w = $script:BoxInnerWidth
    $top = '  ' + [char]0x2554 + ([string][char]0x2550 * $w) + [char]0x2557
    $bot = '  ' + [char]0x255A + ([string][char]0x2550 * $w) + [char]0x255D
    Write-Host $top -ForegroundColor $Color
    Write-Host ('  ' + [char]0x2551 + (Format-BoxCell -Text "  $Title" -Width $w) + [char]0x2551) -ForegroundColor $Color
    if ($Subtitle) {
        Write-Host ('  ' + [char]0x2551 + (Format-BoxCell -Text "  $Subtitle" -Width $w) + [char]0x2551) -ForegroundColor DarkGray
    }
    Write-Host $bot -ForegroundColor $Color
}

function Write-StatusCard {
    param(
        [Parameter(Mandatory = $true)][string]$HeaderText,
        [Parameter(Mandatory = $true)][array]$Rows,
        [string]$BorderColor = 'Green',
        [string]$HeaderColor = 'Green'
    )
    $w = $script:BoxInnerWidth
    $top = '  ' + [char]0x250C + ([string][char]0x2500 * $w) + [char]0x2510
    $mid = '  ' + [char]0x251C + ([string][char]0x2500 * $w) + [char]0x2524
    $bot = '  ' + [char]0x2514 + ([string][char]0x2500 * $w) + [char]0x2518

    Write-Host $top -ForegroundColor $BorderColor
    Write-Host -NoNewline '  '
    Write-Host -NoNewline ([char]0x2502) -ForegroundColor $BorderColor
    Write-Host -NoNewline (Format-BoxCell -Text "  $HeaderText" -Width $w) -ForegroundColor $HeaderColor
    Write-Host ([char]0x2502) -ForegroundColor $BorderColor
    Write-Host $mid -ForegroundColor $BorderColor

    foreach ($row in $Rows) {
        $label = $row.Label.PadRight(13)
        $prefix = "  $label : "
        $valMax = $w - $prefix.Length
        $val = [string]$row.Value
        if ($val.Length -gt $valMax) {
            $val = $val.Substring(0, [Math]::Max(0, $valMax - 3)) + '...'
        }
        $valPadded = $val.PadRight($valMax)
        $valColor = if ($row.Color) { $row.Color } else { 'White' }

        Write-Host -NoNewline '  '
        Write-Host -NoNewline ([char]0x2502) -ForegroundColor $BorderColor
        Write-Host -NoNewline $prefix -ForegroundColor DarkGray
        Write-Host -NoNewline $valPadded -ForegroundColor $valColor
        Write-Host ([char]0x2502) -ForegroundColor $BorderColor
    }

    Write-Host $bot -ForegroundColor $BorderColor
}

function Write-MenuGroup {
    param(
        [Parameter(Mandatory = $true)][string]$Title,
        [Parameter(Mandatory = $true)][array]$Items,
        [string]$AccentColor = 'Cyan'
    )
    Write-Host ''
    Write-Host "  $Title" -ForegroundColor $AccentColor
    foreach ($item in $Items) {
        $tag = "[$($item.Key)]".PadRight(5)
        Write-Host -NoNewline '    '
        Write-Host -NoNewline $tag -ForegroundColor $AccentColor
        Write-Host -NoNewline ' '
        Write-Host -NoNewline $item.Title -ForegroundColor White
        if ($item.Hint) {
            Write-Host "  $($item.Hint)" -ForegroundColor DarkGray
        } else {
            Write-Host ''
        }
    }
}

# ── SDK, ADB & Device Resolution ────────────────────────────────────────────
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
        throw "Flutter SDK not found on PATH or at '$FallbackFlutterBin'. Install Flutter >= 3.29.0 or run Doctor [D]."
    }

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
            $ans = Read-Host '  Trigger "flutter --version" now to complete the Dart SDK download? [Y/n]'
            $shouldRunVersion = [string]::IsNullOrWhiteSpace($ans) -or ($ans.Trim().ToLowerInvariant() -in @('y', 'yes'))
        }

        if ($shouldRunVersion) {
            Remove-StaleFlutterLocks -CachePaths $cache -ForceWhenDartMissing
            Write-Info 'Running "flutter --version" to complete SDK initialization...'
            & $flutterExe --version | Out-Host
            if ($LASTEXITCODE -ne 0 -or -not (Test-Path $cache.DartExe)) {
                throw 'Flutter SDK initialization did not complete cleanly. Try Doctor [D].'
            }
            Write-Success 'Flutter Dart SDK cache is ready.'
        } else {
            throw 'Flutter Dart SDK cache is not ready yet. Run Doctor [D] or "flutter --version".'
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

    Write-Warn 'flutter/android has not been generated yet.'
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

    $lines = Invoke-NativeQuiet -Executable $AdbExe -Arguments @('devices', '-l')
    $devices = New-Object System.Collections.Generic.List[object]

    foreach ($line in $lines) {
        $trimmed = ([string]$line).Trim()
        if (-not $trimmed -or $trimmed.StartsWith('List of devices') -or $trimmed.StartsWith('*')) {
            continue
        }
        if ($trimmed -match '^(\S+)\s+(\S+)(.*)$') {
            $id = $Matches[1]
            $state = $Matches[2]
            $meta = $Matches[3]
            $model = $null
            if ($meta -match 'model:(\S+)') {
                $model = $Matches[1]
            }
            $devices.Add([PSCustomObject]@{
                Id         = $id
                State      = $state
                Model      = $model
                IsEmulator = $id.StartsWith('emulator-')
            })
        }
    }

    return $devices
}

function Resolve-PhysicalPhoneId {
    param(
        [Parameter(Mandatory = $true)][string]$AdbExe,
        [switch]$AllowPrompt
    )

    $allDevices = @(Get-AdbDevices -AdbExe $AdbExe)
    $physicalOnline = @($allDevices | Where-Object { (-not $_.IsEmulator) -and $_.State -eq 'device' })
    $physicalBlocked = @($allDevices | Where-Object { (-not $_.IsEmulator) -and $_.State -ne 'device' })

    if ($physicalOnline.Count -eq 0) {
        if ($physicalBlocked.Count -gt 0) {
            $details = ($physicalBlocked | ForEach-Object { "$($_.Id) ($($_.State))" }) -join ', '
            throw "Physical phone detected but not ready: $details. Unlock the phone and accept the USB Debugging prompt."
        }
        throw 'No physical Android phone detected via ADB. Connect via USB and enable USB Debugging.'
    }

    if ($DeviceId) {
        $match = $physicalOnline | Where-Object { $_.Id -eq $DeviceId } | Select-Object -First 1
        if (-not $match) {
            throw "Physical device '$DeviceId' not found online. Connected: $(($physicalOnline.Id) -join ', ')"
        }
        return $match
    }

    if ($physicalOnline.Count -eq 1 -or (-not $AllowPrompt)) {
        return $physicalOnline[0]
    }

    Write-Host '  Multiple physical devices detected:' -ForegroundColor Yellow
    for ($i = 0; $i -lt $physicalOnline.Count; $i++) {
        $label = if ($physicalOnline[$i].Model) { "$($physicalOnline[$i].Model) ($($physicalOnline[$i].Id))" } else { $physicalOnline[$i].Id }
        Write-Host "    [$($i + 1)] $label"
    }
    $pick = Read-Host '  Select device number [1]'
    $idx = 0
    if (-not [string]::IsNullOrWhiteSpace($pick)) {
        if (-not [int]::TryParse($pick.Trim(), [ref]$idx) -or $idx -lt 1 -or $idx -gt $physicalOnline.Count) {
            throw 'Invalid device selection.'
        }
        $idx -= 1
    }
    return $physicalOnline[$idx]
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
        [string]$PackageName = $AppPackage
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
                Write-Warn "Could not disable cached_apps_freezer (current: $verifyState). On ColorOS/OPPO, allow background activity for $PackageName in Settings."
            }
        } else {
            Write-Success "Debug keep-alive applied ($PackageName whitelisted, stay_on_while_plugged_in=3, freezer=disabled)."
        }
    } catch {
        Write-Warn "Could not apply Android debug session optimizations: $($_.Exception.Message)"
    }
}

function Test-AndroidDebugAppInstalled {
    param(
        [Parameter(Mandatory = $true)][string]$AdbExe,
        [Parameter(Mandatory = $true)][string]$TargetDeviceId,
        [string]$PackageName = $AppPackage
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

function Get-RunningAppPid {
    param(
        [Parameter(Mandatory = $true)][string]$AdbExe,
        [Parameter(Mandatory = $true)][string]$TargetDeviceId,
        [string]$PackageName = $AppPackage
    )
    try {
        $lines = Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $TargetDeviceId, 'shell', 'pidof', $PackageName)
        $raw = (($lines | Out-String)).Trim()
        if ($raw -match '^(\d+)') {
            return $Matches[1]
        }
    } catch {}
    return $null
}

function Get-LiveVmServiceForPid {
    param(
        [Parameter(Mandatory = $true)][string]$AdbExe,
        [Parameter(Mandatory = $true)][string]$TargetDeviceId,
        [Parameter(Mandatory = $true)][string]$AppPid
    )
    try {
        $lines = Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $TargetDeviceId, 'logcat', '-d', '-s', 'flutter')
        $matchedUrl = $null
        $matchedPort = $null
        $pattern = "^\S+\s+\S+\s+$AppPid\s+\d+\s+\w+\s+flutter\s*:\s*The Dart VM service is listening on (http://127\.0\.0\.1:(\d+)/\S+)"
        foreach ($line in $lines) {
            if (([string]$line) -match $pattern) {
                $matchedUrl = $Matches[1]
                $matchedPort = $Matches[2]
            }
        }
        if ($matchedUrl -and $matchedPort) {
            return [PSCustomObject]@{
                Url  = $matchedUrl
                Port = $matchedPort
            }
        }
    } catch {}
    return $null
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

    if (-not (Test-Path $stampPath)) {
        return [PSCustomObject]@{
            Required = $true
            Reason   = 'No previous phone install stamp found for this device'
        }
    }

    $refTime = (Get-Item $stampPath).LastWriteTime

    foreach ($fileRel in @('pubspec.yaml', 'pubspec.lock')) {
        $filePath = Join-Path $FlutterDir $fileRel
        if ((Test-Path $filePath) -and ((Get-Item $filePath).LastWriteTime -gt $refTime)) {
            return [PSCustomObject]@{
                Required = $true
                Reason   = "$fileRel changed since last install"
            }
        }
    }

    $libDir = Join-Path $FlutterDir 'lib'
    if (Test-Path $libDir) {
        $newerLib = Get-ChildItem -Path $libDir -Recurse -File -ErrorAction SilentlyContinue |
            Where-Object { $_.LastWriteTime -gt $refTime } |
            Select-Object -First 1
        if ($newerLib) {
            return [PSCustomObject]@{
                Required = $true
                Reason   = "Dart source changed ($($newerLib.Name))"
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
        Reason   = 'No lib/pubspec/assets/android changes'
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

function Invoke-SmartPhoneAttach {
    param(
        [Parameter(Mandatory = $true)][string]$FlutterExe,
        [Parameter(Mandatory = $true)][string]$AdbExe,
        [Parameter(Mandatory = $true)][string]$TargetDeviceId,
        [switch]$RestartApp
    )

    $pkg = $AppPackage

    # Clear stale VM service forwards (leaves adb reverse tcp:8788 untouched)
    Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $TargetDeviceId, 'forward', '--remove-all') | Out-Null

    if (-not $RestartApp) {
        $runningPid = Get-RunningAppPid -AdbExe $AdbExe -TargetDeviceId $TargetDeviceId -PackageName $pkg
        if ($runningPid) {
            $vm = Get-LiveVmServiceForPid -AdbExe $AdbExe -TargetDeviceId $TargetDeviceId -AppPid $runningPid
            if ($vm) {
                Write-Success "Found live VM Service for PID $runningPid on port $($vm.Port) - forwarding & attaching directly!"
                Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $TargetDeviceId, 'forward', "tcp:$($vm.Port)", "tcp:$($vm.Port)") | Out-Null
                Write-Info "Press 'r' (Hot Reload), 'R' (Hot Restart), or 'q' (Detach)."
                $code = Invoke-FlutterInAppDir -FlutterExe $FlutterExe -Arguments @(
                    'attach', '-d', $TargetDeviceId,
                    "--debug-url=$($vm.Url)",
                    '--dart-define=USE_PROD_API=true'
                )
                if ($code -ne 0) {
                    throw "flutter attach exited with code $code."
                }
                return
            }
            Write-Warn "App is running (PID $runningPid) but VM Service URL wasn't in logcat; restarting cleanly to attach..."
        } else {
            Write-Info 'App is not currently running on phone; starting cleanly while attaching...'
        }
    }

    # Restart cleanly: clear logcat first, start flutter attach listening BEFORE am start fires!
    Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $TargetDeviceId, 'shell', 'am', 'force-stop', $pkg) | Out-Null
    Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $TargetDeviceId, 'logcat', '-c') | Out-Null

    Write-Info 'Starting flutter attach listener first, then launching MainActivity on phone...'
    Write-Info "Once attached: press 'r' (Hot Reload), 'R' (Hot Restart), or 'q' (Quit)."

    $launchJob = Start-Job -ScriptBlock {
        param($adbPath, $devId, $packageId)
        Start-Sleep -Milliseconds 1500
        & $adbPath -s $devId shell am start -n "$packageId/.MainActivity" | Out-Null
    } -ArgumentList $AdbExe, $TargetDeviceId, $pkg

    try {
        $code = Invoke-FlutterInAppDir -FlutterExe $FlutterExe -Arguments @(
            'attach', '-d', $TargetDeviceId,
            '--app-id', $pkg,
            '--dart-define=USE_PROD_API=true'
        )
        if ($code -ne 0) {
            throw "flutter attach exited with code $code."
        }
    } finally {
        if ($launchJob) {
            Wait-Job -Job $launchJob -Timeout 3 | Out-Null
            Remove-Job -Job $launchJob -Force -ErrorAction SilentlyContinue
        }
    }
}

# ── Workflow Runners ────────────────────────────────────────────────────────
function Start-EmulatorMode {
    param([switch]$ProdApi)

    $label = if ($ProdApi) { 'Cloudflare Prod API' } else { "Local Dev API :$LocalApiPort" }
    Write-Section "Android Emulator ($label)"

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
        Write-Info "API Target: $ProdApiUrl"
    } else {
        Write-Info "API Target: Local Wrangler Dev (:$LocalApiPort)"
    }

    $code = Invoke-FlutterInAppDir -FlutterExe $flutterExe -Arguments $flutterArgs
    if ($code -ne 0) {
        throw "flutter run exited with code $code."
    }
}

function Start-PhoneMode {
    param(
        [switch]$ForceRebuildInstall,
        [switch]$AttachOnly,
        [switch]$RestartAndAttach
    )

    $title = if ($ForceRebuildInstall) {
        'Force Push New Code (Rebuild & Install APK on Phone)'
    } elseif ($RestartAndAttach) {
        'Clean Restart App & Attach Live Session'
    } elseif ($AttachOnly) {
        'Quick Live Attach (VM Service Connect)'
    } else {
        'Smart Sync & Run on Physical Phone (USB / ADB)'
    }
    Write-Section $title

    $flutterExe = Initialize-FlutterReady -AutoCompleteCache
    Initialize-AndroidPlatform -FlutterExe $flutterExe
    $adbExe = Resolve-AdbExe

    $phone = Resolve-PhysicalPhoneId -AdbExe $adbExe -AllowPrompt
    $targetId = $phone.Id
    $modelLabel = if ($phone.Model) { "$($phone.Model) ($targetId)" } else { $targetId }

    Write-Success "Target physical device: $modelLabel"
    Invoke-AdbReverse -AdbExe $adbExe -TargetDeviceId $targetId -Port $LocalApiPort
    Optimize-AndroidDebugSession -AdbExe $adbExe -TargetDeviceId $targetId
    Write-Info "API Target: Cloudflare Production ($ProdApiUrl)"

    if ($AttachOnly -or $RestartAndAttach) {
        $debugInstalled = Test-AndroidDebugAppInstalled -AdbExe $adbExe -TargetDeviceId $targetId -PackageName $AppPackage
        if (-not $debugInstalled) {
            Write-Warn "Debug build of $AppPackage not detected on $targetId; switching to full build & install..."
        } else {
            Invoke-SmartPhoneAttach -FlutterExe $flutterExe -AdbExe $adbExe -TargetDeviceId $targetId -RestartApp:$RestartAndAttach
            return
        }
    }

    $useForce = $ForceRebuild.IsPresent -or $ForceRebuildInstall.IsPresent
    $debugInstalled = $false
    $rebuildCheck = $null

    if (-not $useForce) {
        $debugInstalled = Test-AndroidDebugAppInstalled -AdbExe $adbExe -TargetDeviceId $targetId -PackageName $AppPackage
        if ($debugInstalled) {
            $rebuildCheck = Test-NativeRebuildRequired -TargetDeviceId $targetId
        }
    }

    if ((-not $useForce) -and $debugInstalled -and ($null -ne $rebuildCheck) -and (-not $rebuildCheck.Required)) {
        Write-Success "Phone already matches latest code ($($rebuildCheck.Reason)) - attaching live session!"
        Invoke-SmartPhoneAttach -FlutterExe $flutterExe -AdbExe $adbExe -TargetDeviceId $targetId
        return
    }

    if ($useForce) {
        Write-Info 'Force rebuild requested - compiling latest Dart/native code & installing APK on phone...'
    } elseif (-not $debugInstalled) {
        Write-Info "Debug build of $AppPackage not found on $targetId - compiling & installing APK..."
    } elseif ($null -ne $rebuildCheck) {
        Write-Info "$($rebuildCheck.Reason) - compiling & pushing new APK to phone..."
    }

    # Clean stale forwards before flutter run so VM service attaches cleanly
    Invoke-NativeQuiet -Executable $AdbExe -Arguments @('-s', $targetId, 'forward', '--remove-all') | Out-Null
    Write-Info "Once running on phone: press 'r' (Hot Reload), 'R' (Hot Restart), or 'q' (Quit cleanly to save sync stamp)."

    $code = Invoke-FlutterInAppDir -FlutterExe $flutterExe -Arguments @('run', '-d', $targetId, '--dart-define=USE_PROD_API=true')
    if ($code -ne 0) {
        throw "flutter run exited with code $code."
    }
    Save-PhoneInstallStamp -TargetDeviceId $targetId
    Write-Success "Saved sync stamp for $targetId."
}

function Show-PhoneDiagnosticsAndLogs {
    Write-Section 'USB Phone Connection Diagnostics & Flutter Logs'

    $adbExe = Resolve-AdbExe
    $phone = Resolve-PhysicalPhoneId -AdbExe $adbExe -AllowPrompt
    $targetId = $phone.Id
    $modelLabel = if ($phone.Model) { "$($phone.Model) ($targetId)" } else { $targetId }

    $installed = Test-AndroidDebugAppInstalled -AdbExe $adbExe -TargetDeviceId $targetId -PackageName $AppPackage
    $runningPid = Get-RunningAppPid -AdbExe $adbExe -TargetDeviceId $targetId -PackageName $AppPackage
    $vm = if ($runningPid) { Get-LiveVmServiceForPid -AdbExe $adbExe -TargetDeviceId $targetId -AppPid $runningPid } else { $null }
    $rebuild = Test-NativeRebuildRequired -TargetDeviceId $targetId
    $forwards = @(Invoke-NativeQuiet -Executable $adbExe -Arguments @('-s', $targetId, 'forward', '--list'))
    $reverses = @(Invoke-NativeQuiet -Executable $adbExe -Arguments @('-s', $targetId, 'reverse', '--list'))

    $rows = @(
        @{ Label = 'Device'; Value = $modelLabel; Color = 'Cyan' },
        @{ Label = 'Debug APK'; Value = $(if ($installed) { "Installed ($AppPackage)" } else { 'Not installed (debug)' }); Color = $(if ($installed) { 'Green' } else { 'Yellow' }) },
        @{ Label = 'App Process'; Value = $(if ($runningPid) { "Running (PID $runningPid)" } else { 'Not running' }); Color = $(if ($runningPid) { 'Green' } else { 'Yellow' }) },
        @{ Label = 'VM Service'; Value = $(if ($vm) { $vm.Url } else { 'Not detected in logcat for current PID' }); Color = $(if ($vm) { 'Green' } else { 'Yellow' }) },
        @{ Label = 'Code Sync'; Value = $(if ($rebuild.Required) { "Needs push: $($rebuild.Reason)" } else { 'Synced with phone' }); Color = $(if ($rebuild.Required) { 'Yellow' } else { 'Green' }) },
        @{ Label = 'ADB Forward'; Value = $(if ($forwards.Count -gt 0) { ($forwards -join '; ') } else { 'None' }); Color = 'White' },
        @{ Label = 'ADB Reverse'; Value = $(if ($reverses.Count -gt 0) { ($reverses -join '; ') } else { 'None' }); Color = 'White' }
    )

    Write-StatusCard -HeaderText 'LIVE DEVICE DIAGNOSTICS' -Rows $rows -BorderColor 'Cyan' -HeaderColor 'Cyan'

    Write-Host ''
    Write-Host '  Recent Flutter Logcat (last 20 lines):' -ForegroundColor Yellow
    $logLines = @(Invoke-NativeQuiet -Executable $adbExe -Arguments @('-s', $targetId, 'logcat', '-d', '-s', 'flutter') | Select-Object -Last 20)
    if ($logLines.Count -eq 0) {
        Write-Info '(No recent flutter logcat entries)'
    } else {
        foreach ($l in $logLines) {
            Write-Host "    $l" -ForegroundColor Gray
        }
    }

    Write-Host ''
    Write-Host '  Actions: [C] Clear stale ADB forwards  [L] Stream live logcat (Ctrl+C to stop)  [Enter] Back' -ForegroundColor DarkGray
    $act = Read-Host '  Choose action'
    if ($act) {
        $k = $act.Trim().ToUpperInvariant()
        if ($k -eq 'C') {
            Invoke-NativeQuiet -Executable $adbExe -Arguments @('-s', $targetId, 'forward', '--remove-all') | Out-Null
            Write-Success 'Cleared all ADB forward rules.'
        } elseif ($k -eq 'L') {
            Write-Info 'Streaming live flutter + AndroidRuntime errors (press Ctrl+C to stop)...'
            & $adbExe -s $targetId logcat -s flutter AndroidRuntime:E
        }
    }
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

    $pubspecPath = Join-Path $FlutterDir 'pubspec.yaml'
    $verLine = (Get-Content $pubspecPath | Where-Object { $_ -match '^version:\s*(.+)$' } | Select-Object -First 1)
    $rawVer = if ($verLine -match '^version:\s*([^\s+]+)\+?(\d*)') { $Matches[1] } else { '3.2.0' }
    $buildNum = if ($verLine -match '^version:\s*[^\s+]+\+(\d+)') { [int]$Matches[1] } else { 1 }

    $buildArgs = @('build', 'apk')
    if ($Release) {
        $buildArgs += @(
            '--release',
            '--target-platform', 'android-arm64',
            "--build-name=$rawVer",
            "--build-number=$buildNum",
            '--dart-define=USE_PROD_API=true',
            "--dart-define=APP_VERSION=$rawVer",
            "--dart-define=APP_BUILD_NUMBER=$buildNum"
        )
        $apkFileName = 'app-release.apk'
    } else {
        $buildArgs += @(
            '--debug',
            '--target-platform', 'android-arm64',
            "--build-name=$rawVer",
            "--build-number=$buildNum",
            '--dart-define=USE_PROD_API=true',
            "--dart-define=APP_VERSION=$rawVer",
            "--dart-define=APP_BUILD_NUMBER=$buildNum"
        )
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
                Write-Warn "adb install -r failed on $target (exit code $LASTEXITCODE). If installing over an APK signed by a different machine/CI, uninstall once with: adb uninstall $AppPackage"
            }
        } else {
            Write-Info 'No connected Android device/emulator found for auto-install.'
        }
    }

    if ((-not $Release) -or (-not $installed)) {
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
    Write-Section 'OTA Release (Cloudflare R2)'

    # Auto-bump monotonic build number (+1) so already-installed apps always detect the update
    $bumpScript = Join-Path $RepoRoot 'scripts\version-bump.mjs'
    if (Test-Path $bumpScript) {
        Write-Info 'Incrementing monotonic build number via scripts/version-bump.mjs...'
        & node $bumpScript build | Out-Host
        if ($LASTEXITCODE -ne 0) { throw 'Failed to bump version build number.' }
    }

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
    $metaJson = @{
        version      = $rawVer
        build        = $buildNum
        downloadUrl  = 'https://lifesolver.orbitsaas.cloud/api/system/download-apk'
        releaseNotes = "LifeSolver v$rawVer (build $buildNum)"
        updatedAt    = (Get-Date).ToUniversalTime().ToString('o')
    } | ConvertTo-Json
    # Write UTF-8 WITHOUT BOM so JSON parsers never fail on \uFEFF
    [System.IO.File]::WriteAllText($metaPath, $metaJson, [System.Text.UTF8Encoding]::new($false))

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
        'phone-attach'   { Start-PhoneMode -AttachOnly }
        'phone-restart'  { Start-PhoneMode -RestartAndAttach }
        'phone-logs'     { Show-PhoneDiagnosticsAndLogs }
        'apk-fast'       { Invoke-ApkBuild }
        'apk-release'    { Invoke-ApkBuild -Release }
        'ota-release'    { Invoke-OtaRelease }
        'web'            { Start-WebMode }
        'doctor'         { Invoke-DoctorAndRepair }
        default          { throw "Unsupported mode: $TargetMode" }
    }
}

# ── Live Telemetry & Dashboard Renderer ─────────────────────────────────────
function Get-PreflightSummary {
    $flutterReady = $false
    $flutterStatus = 'Not found'
    $flutterColor = 'Red'
    try {
        $fExe = Resolve-FlutterExe
        $cache = Get-FlutterCachePaths -FlutterExe $fExe
        if (Test-Path $cache.DartExe) {
            $flutterReady = $true
            $flutterStatus = "Ready ($fExe)"
            $flutterColor = 'Green'
        } else {
            $flutterStatus = 'Incomplete Dart SDK cache (run [D] to repair)'
            $flutterColor = 'Yellow'
        }
    } catch {
        $flutterStatus = "Missing ($($_.Exception.Message))"
        $flutterColor = 'Red'
    }

    $phoneText = 'Not connected via USB'
    $phoneColor = 'DarkGray'
    $appStateText = 'Connect phone via USB Debugging'
    $appStateColor = 'DarkGray'
    $syncText = 'Waiting for USB phone'
    $syncColor = 'DarkGray'
    $emuText = "None running (default AVD: $DefaultAvdName)"
    $emuColor = 'DarkGray'
    $overallReady = $flutterReady

    try {
        $adb = Resolve-AdbExe
        $devs = @(Get-AdbDevices -AdbExe $adb)
        $phones = @($devs | Where-Object { -not $_.IsEmulator })
        $emus = @($devs | Where-Object { $_.IsEmulator })

        if ($emus.Count -gt 0) {
            $emuText = ($emus | ForEach-Object { "$($_.Id) [$($_.State)]" }) -join ', '
            $emuColor = 'Green'
        }

        if ($phones.Count -gt 0) {
            $onlinePhone = $phones | Where-Object { $_.State -eq 'device' } | Select-Object -First 1
            if ($onlinePhone) {
                $m = if ($onlinePhone.Model) { "$($onlinePhone.Model) ($($onlinePhone.Id))" } else { $onlinePhone.Id }
                $phoneText = "$([char]0x2713) $m · USB Online"
                $phoneColor = 'Green'

                $installed = Test-AndroidDebugAppInstalled -AdbExe $adb -TargetDeviceId $onlinePhone.Id -PackageName $AppPackage
                $runningPid = Get-RunningAppPid -AdbExe $adb -TargetDeviceId $onlinePhone.Id -PackageName $AppPackage
                if ($installed) {
                    $pidPart = if ($runningPid) { "Running (PID $runningPid)" } else { 'Installed (Stopped)' }
                    $appStateText = "$pidPart · Debuggable"
                    $appStateColor = if ($runningPid) { 'Green' } else { 'Cyan' }
                } else {
                    $appStateText = 'Debug APK not installed yet'
                    $appStateColor = 'Yellow'
                }

                $rebuild = Test-NativeRebuildRequired -TargetDeviceId $onlinePhone.Id
                if ($rebuild.Required) {
                    $syncText = "$([char]0x26A0) $($rebuild.Reason) · Run [1] or [2]"
                    $syncColor = 'Yellow'
                } else {
                    $syncText = "$([char]0x2713) Phone matches latest code · Ready for [3] Attach"
                    $syncColor = 'Green'
                }
            } else {
                $p0 = $phones[0]
                $phoneText = "$([char]0x26A0) $($p0.Id) [$($p0.State)] - Accept USB prompt on phone"
                $phoneColor = 'Yellow'
                $overallReady = $false
            }
        }
    } catch {
        $phoneText = 'ADB unavailable (check Android SDK platform-tools)'
        $phoneColor = 'Red'
        $overallReady = $false
    }

    return [PSCustomObject]@{
        OverallReady  = $overallReady
        FlutterText   = $flutterStatus
        FlutterColor  = $flutterColor
        PhoneText     = $phoneText
        PhoneColor    = $phoneColor
        AppStateText  = $appStateText
        AppStateColor = $appStateColor
        SyncText      = $syncText
        SyncColor     = $syncColor
        EmuText       = $emuText
        EmuColor      = $emuColor
    }
}

function Show-Dashboard {
    param([Parameter(Mandatory = $true)]$Summary)

    try { Clear-Host } catch {}
    Write-Host ''
    Write-BoxHeader `
        -Title "$([char]0x25C6)  L I F E S O L V E R   F L U T T E R   O S" `
        -Subtitle 'USB Live Code Sync, VM Service Control & APK Release Studio' `
        -Color 'Cyan'

    Write-Host ''
    $cardBorder = if ($Summary.OverallReady) { 'Green' } else { 'Yellow' }
    $cardTitle = if ($Summary.OverallReady) {
        "$([char]0x2713)  Environment Ready  $([char]0x2022)  Prod API: $ProdApiUrl"
    } else {
        "$([char]0x26A0)  Attention Needed"
    }

    Write-StatusCard -HeaderText $cardTitle -BorderColor $cardBorder -HeaderColor $cardBorder -Rows @(
        @{ Label = 'Flutter SDK'; Value = $Summary.FlutterText; Color = $Summary.FlutterColor },
        @{ Label = 'USB Phone'; Value = $Summary.PhoneText; Color = $Summary.PhoneColor },
        @{ Label = 'App Process'; Value = $Summary.AppStateText; Color = $Summary.AppStateColor },
        @{ Label = 'Code Sync'; Value = $Summary.SyncText; Color = $Summary.SyncColor },
        @{ Label = 'Emulator'; Value = $Summary.EmuText; Color = $Summary.EmuColor }
    )

    Write-MenuGroup -Title 'USB PHONE  ·  PUSH CODE & LIVE CONNECTION' -AccentColor 'Green' -Items @(
        @{ Key = '1'; Title = 'Smart Push & Run'; Hint = '(Auto-pushes new Dart/APK changes or attaches if synced)' },
        @{ Key = '2'; Title = 'Force Push New Code'; Hint = '(Always rebuilds & installs fresh APK to phone)' },
        @{ Key = '3'; Title = 'Quick Live Attach'; Hint = '(Connects VM Service to running app for Hot Reload)' },
        @{ Key = '4'; Title = 'Restart App & Attach'; Hint = '(Clean restart + listener-first attach, fixes hang)' },
        @{ Key = '5'; Title = 'Phone Diagnostics & Logs'; Hint = '(Inspect PID, VM Service port, forwards & logcat)' }
    )

    Write-MenuGroup -Title 'EMULATOR & WEB PREVIEW' -AccentColor 'Cyan' -Items @(
        @{ Key = '6'; Title = 'Android Emulator (Local Dev API :8788)'; Hint = '' },
        @{ Key = '7'; Title = 'Android Emulator (Production API)'; Hint = '' },
        @{ Key = '8'; Title = 'Web Preview (Chrome :8090)'; Hint = '' }
    )

    Write-MenuGroup -Title 'APK BUILDS & CLOUDFLARE RELEASE' -AccentColor 'Magenta' -Items @(
        @{ Key = '9'; Title = 'Fast Debug APK (ARM64)'; Hint = '(Build + auto-install if device connected)' },
        @{ Key = '10'; Title = 'Release APK (ARM64)'; Hint = '(Production build + auto-install)' },
        @{ Key = '11'; Title = 'Publish OTA Release (Cloudflare R2)'; Hint = '' }
    )

    Write-Host ''
    Write-Host '  [R] Refresh Status    [D] Doctor / Repair SDK    [Q] Quit' -ForegroundColor DarkGray
    Write-Host ''
}

function Show-Usage {
    Write-Host @'
LifeSolver Flutter Runner & USB Control Center

Usage:
  app                   Open Terminal GUI dashboard
  app -Mode <mode>      Run a mode directly

Modes:
  phone                 Smart Push & Run on connected USB phone
  phone-rebuild         Force rebuild & reinstall APK on connected USB phone
  phone-attach          Quick Live Attach (VM Service) to running app on phone
  phone-restart         Clean restart app & attach VM Service
  phone-logs            Show USB diagnostics, forwards & flutter logcat
  emulator-local        Run on Android Emulator targeting Local Dev API (:8788)
  emulator-prod         Run on Android Emulator targeting Cloudflare Prod API
  web                   Run Flutter web app on localhost:8090 (Chrome)
  apk-fast              Build single-ABI ARM64 debug APK + auto-install
  apk-release           Build ARM64 release APK + auto-install
  ota-release           Build Release APK & publish OTA to Cloudflare R2
  doctor                Clean stale locks, run flutter doctor, pub get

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
        Show-Dashboard -Summary $summary

        # Check Dart cache readiness upfront in interactive mode
        try {
            $fExe = Resolve-FlutterExe
            $cache = Get-FlutterCachePaths -FlutterExe $fExe
            if (-not (Test-Path $cache.DartExe)) {
                Initialize-FlutterReady -Interactive | Out-Null
            }
        } catch {
            Write-Warn $_.Exception.Message
        }

        $choice = Read-Host '  Select option [1-11, R, D, Q]'
        if ($null -eq $choice) {
            exit 0
        }

        $trimmed = $choice.Trim().ToUpperInvariant()

        if ($trimmed -in @('Q', 'QUIT', 'EXIT', '0')) {
            Write-Info 'Bye.'
            exit 0
        }
        if ($trimmed -in @('R', 'REFRESH', '')) {
            continue
        }

        $modeMap = @{
            '1'  = 'phone'
            '2'  = 'phone-rebuild'
            '3F' = 'phone-rebuild'
            '3'  = 'phone-attach'
            '4'  = 'phone-restart'
            '5'  = 'phone-logs'
            '6'  = 'emulator-local'
            '7'  = 'emulator-prod'
            '8'  = 'web'
            '9'  = 'apk-fast'
            '10' = 'apk-release'
            '11' = 'ota-release'
            'D'  = 'doctor'
            '7D' = 'doctor'
        }

        if (-not $modeMap.ContainsKey($trimmed)) {
            Write-Warn "Invalid selection '$choice'. Enter 1-11, R, D, or Q."
            Start-Sleep -Milliseconds 900
            continue
        }

        try {
            Invoke-SelectedMode -TargetMode $modeMap[$trimmed]
        } catch {
            Write-Err $_.Exception.Message
        }

        Write-Host ''
        $again = Read-Host '  Press Enter to return to dashboard, or Q to quit'
        if ($again -and $again.Trim().ToUpperInvariant() -in @('Q', 'QUIT', 'EXIT')) {
            exit 0
        }
    }
} catch {
    Write-Err $_.Exception.Message
    exit 1
}
