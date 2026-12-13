#!/usr/bin/env node
/**
 * LifeSolver Flutter Mobile Runner
 *
 * Launches the Flutter app on a connected Android emulator / iOS simulator
 * without requiring manual --dart-define flags.
 *
 * Usage:
 *   node scripts/flutter-emulator.js          # Connects to local backend (:8788)
 *   node scripts/flutter-emulator.js --prod   # Connects to Cloudflare production
 */
import { execSync, spawn } from 'node:child_process';
import { existsSync } from 'node:fs';
import path from 'node:path';
import process from 'node:process';

const useProd = process.argv.includes('--prod');
const flutterDir = path.resolve(process.cwd(), 'flutter');
const hasAndroid = existsSync(path.join(flutterDir, 'android'));
const hasIos = existsSync(path.join(flutterDir, 'ios'));

console.log('LifeSolver Flutter Mobile Runner\n');

try {
  execSync('flutter --version', { stdio: 'ignore' });
} catch {
  console.error(
    'Flutter SDK not found in PATH. Install Flutter >= 3.29.0, then run:\n' +
      (process.platform === 'win32'
        ? '  cd flutter && powershell -ExecutionPolicy Bypass -File .\\setup_platforms.ps1'
        : '  cd flutter && ./setup_platforms.sh'),
  );
  process.exit(1);
}

if (!hasAndroid && !hasIos) {
  console.error(
    'Platform folders (android/ or ios/) are not generated yet.\n' +
      'Run the platform bootstrap script first:\n' +
      (process.platform === 'win32'
        ? '  cd flutter && powershell -ExecutionPolicy Bypass -File .\\setup_platforms.ps1'
        : '  cd flutter && ./setup_platforms.sh'),
  );
  process.exit(1);
}

// Best-effort adb reverse so physical Android USB devices can also hit localhost:8788
try {
  execSync('adb reverse tcp:8788 tcp:8788', { stdio: 'ignore' });
} catch {
  // Ignore if adb is unavailable or no Android device is attached
}

let targetDeviceId = null;
try {
  const rawDevices = execSync('flutter devices --machine', {
    cwd: flutterDir,
    encoding: 'utf8',
    stdio: ['ignore', 'pipe', 'ignore'],
  });
  const devices = JSON.parse(rawDevices);
  if (Array.isArray(devices)) {
    const mobile = devices.filter(
      (d) =>
        d &&
        typeof d.id === 'string' &&
        (d.targetPlatform?.startsWith('android') ||
          d.targetPlatform?.startsWith('ios')),
    );
    if (mobile.length === 1) {
      targetDeviceId = mobile[0].id;
      console.log(`Detected mobile target: ${mobile[0].name} (${targetDeviceId})`);
    } else if (mobile.length > 1) {
      console.log(
        `Detected ${mobile.length} mobile targets; Flutter will prompt or use default.`,
      );
    } else {
      console.log(
        'No booted Android emulator or iOS simulator found. Boot one and retry, or choose a device below.',
      );
    }
  }
} catch {
  // Fall back to standard flutter run
}

const args = ['run'];
if (targetDeviceId) {
  args.push('-d', targetDeviceId);
}
if (useProd) {
  args.push('--dart-define=USE_PROD_API=true');
  console.log('API Target: Cloudflare Production (https://lifesolver.orbitsaas.cloud)');
} else {
  console.log('API Target: Local Wrangler Dev (:8788)');
}

console.log(`\nRunning: flutter ${args.join(' ')}\n`);

const child = spawn('flutter', args, {
  cwd: flutterDir,
  stdio: 'inherit',
  shell: process.platform === 'win32',
});

child.on('exit', (code) => {
  process.exit(code ?? 0);
});
