#!/usr/bin/env node
/**
 * Synchronizes version and monotonic Android build number across the entire monorepo.
 * Usage:
 *   node scripts/version-bump.mjs            (bumps Android/OTA build number +1, keeps semver)
 *   node scripts/version-bump.mjs patch      (bumps patch semver +1 and build +1)
 *   node scripts/version-bump.mjs minor      (bumps minor semver +1 and build +1)
 *   node scripts/version-bump.mjs major      (bumps major semver +1 and build +1)
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT = path.resolve(__dirname, '..');

const mode = (process.argv[2] || 'build').toLowerCase();
if (!['build', 'patch', 'minor', 'major'].includes(mode)) {
  console.error('Usage: node scripts/version-bump.mjs [build|patch|minor|major]');
  process.exit(1);
}

const pubspecPath = path.join(ROOT, 'flutter', 'pubspec.yaml');
const pubspecText = fs.readFileSync(pubspecPath, 'utf8');
const verMatch = pubspecText.match(/^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)/m);
if (!verMatch) {
  console.error('Could not parse version: X.Y.Z+BUILD in flutter/pubspec.yaml');
  process.exit(1);
}

let major = Number(verMatch[1]);
let minor = Number(verMatch[2]);
let patch = Number(verMatch[3]);
let build = Number(verMatch[4]) + 1;

if (mode === 'patch') patch += 1;
if (mode === 'minor') {
  minor += 1;
  patch = 0;
}
if (mode === 'major') {
  major += 1;
  minor = 0;
  patch = 0;
}

const nextSemver = `${major}.${minor}.${patch}`;
const nextPubspecVersion = `${nextSemver}+${build}`;

// 1. flutter/pubspec.yaml
fs.writeFileSync(
  pubspecPath,
  pubspecText.replace(/^version:\s*.+$/m, `version: ${nextPubspecVersion}`),
  'utf8'
);

// 2. Package.json files + extension/manifest.json
for (const rel of [
  'package.json',
  'backend/package.json',
  'frontend/package.json',
  'database/package.json',
  'extension/manifest.json'
]) {
  const full = path.join(ROOT, rel);
  if (!fs.existsSync(full)) continue;
  const json = JSON.parse(fs.readFileSync(full, 'utf8'));
  json.version = nextSemver;
  fs.writeFileSync(full, JSON.stringify(json, null, 2) + '\n', 'utf8');
}

// 3. backend/src/index.ts probe/client-config/app-version fallback
const backendIndexPath = path.join(ROOT, 'backend', 'src', 'index.ts');
if (fs.existsSync(backendIndexPath)) {
  const src = fs.readFileSync(backendIndexPath, 'utf8');
  const updated = src.replace(/(version:\s*)'[^']+'/g, `$1'${nextSemver}'`);
  fs.writeFileSync(backendIndexPath, updated, 'utf8');
}

// 4. flutter/lib/_core/ota_updater.dart fallback constants
const otaPath = path.join(ROOT, 'flutter', 'lib', '_core', 'ota_updater.dart');
if (fs.existsSync(otaPath)) {
  const src = fs.readFileSync(otaPath, 'utf8');
  const updated = src
    .replace(
      /(fallbackBuildNumber\s*=\s*int\.fromEnvironment\(\s*'APP_BUILD_NUMBER',\s*defaultValue:\s*)\d+(\s*,?\s*\))/m,
      `$1${build}$2`
    )
    .replace(
      /(fallbackVersion\s*=\s*String\.fromEnvironment\(\s*'APP_VERSION',\s*defaultValue:\s*)'[^']+'(\s*,?\s*\))/m,
      `$1'${nextSemver}'$2`
    );
  fs.writeFileSync(otaPath, updated, 'utf8');
}

console.log(
  JSON.stringify({
    version: nextSemver,
    build,
    pubspecVersion: nextPubspecVersion
  })
);
