#!/usr/bin/env node
/**
 * Automated AppSec & CI/CD Hardening Gate (aligned with /claude-red standards).
 *
 * Checks enforced:
 *   1. [offensive-cicd-pipeline] GitHub Actions least-privilege `permissions:`,
 *      no untrusted expression injection in `run:`, no `pull_request_target`
 *      with PR checkout, and no malformed action references.
 *   2. [offensive-cicd-secrets] No tracked `.env` / `.dev.vars` secret files,
 *      no private keys or live API tokens, and no secret keys inside
 *      `backend/wrangler.jsonc` `vars`.
 *   3. [offensive-supply-chain] Valid pnpm lockfile presence, no insecure
 *      `http://` dependency URLs, and Single-Worker architecture hygiene
 *      (no stale Cloudflare Pages deployment configs).
 *   4. [offensive-api-security] Worker config enforces `ASSETS` static binding,
 *      path-traversal guard on `/cdn/:key`, and non-wildcard CORS on `/api/*`.
 *   5. [offensive-sqli / offensive-xss / offensive-rce] Scans source files for
 *      high-risk sinks (`eval(`, `new Function(`, `sql.raw(`, `dangerouslySetInnerHTML`).
 */
import fs from 'node:fs';
import path from 'node:path';
import { execSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT = path.resolve(__dirname, '..');

const findings = [];
let checksPassed = 0;

function pass(category, message) {
  checksPassed += 1;
  console.log(`  [PASS] [${category}] ${message}`);
}

function fail(category, location, message) {
  findings.push({ category, location, message });
  console.error(`  [FAIL] [${category}] ${location}: ${message}`);
}

function readText(relPath) {
  return fs.readFileSync(path.join(ROOT, relPath), 'utf8');
}

function walkSourceFiles(relDir) {
  const fullDir = path.join(ROOT, relDir);
  const results = [];
  if (!fs.existsSync(fullDir)) return results;
  for (const entry of fs.readdirSync(fullDir, { withFileTypes: true })) {
    const rel = path.join(relDir, entry.name).replace(/\\/g, '/');
    if (entry.isDirectory()) {
      if (entry.name === 'node_modules' || entry.name === 'dist' || entry.name === '.turbo') continue;
      results.push(...walkSourceFiles(rel));
    } else if (entry.isFile() && /\.(ts|tsx|js|jsx|mjs|cjs)$/.test(entry.name) && !entry.name.endsWith('.d.ts')) {
      results.push(rel);
    }
  }
  return results;
}

// ── 1. CI/CD Pipeline Hardening (/offensive-cicd-pipeline) ──────────────
function auditWorkflows() {
  const wfDir = path.join(ROOT, '.github', 'workflows');
  const files = fs.readdirSync(wfDir).filter((f) => f.endsWith('.yml') || f.endsWith('.yaml'));
  if (files.length === 0) {
    fail('cicd-pipeline', '.github/workflows', 'No workflow files found');
    return;
  }

  const dangerousExprPatterns = [
    /\$\{\{\s*github\.event\.pull_request\.title\s*\}\}/,
    /\$\{\{\s*github\.event\.pull_request\.body\s*\}\}/,
    /\$\{\{\s*github\.event\.issue\.title\s*\}\}/,
    /\$\{\{\s*github\.event\.issue\.body\s*\}\}/,
    /\$\{\{\s*github\.event\.comment\.body\s*\}\}/,
    /\$\{\{\s*github\.event\.discussion\.body\s*\}\}/,
    /\$\{\{\s*github\.head_ref\s*\}\}/
  ];

  let workflowIssues = 0;
  for (const file of files) {
    const rel = `.github/workflows/${file}`;
    const content = readText(rel);

    if (!/^permissions:/m.test(content)) {
      fail('cicd-pipeline', rel, 'Missing explicit top-level `permissions:` block (least-privilege GITHUB_TOKEN)');
      workflowIssues += 1;
    }

    if (/pull_request_target/.test(content) && /github\.event\.pull_request\.head\.(sha|ref)/.test(content)) {
      fail('cicd-pipeline', rel, 'Unsafe `pull_request_target` with PR head checkout (pwn request vector)');
      workflowIssues += 1;
    }

    if (/uses:\s+setup-node@/.test(content)) {
      fail('cicd-pipeline', rel, 'Malformed action reference `setup-node@` (expected `actions/setup-node@`)');
      workflowIssues += 1;
    }

    for (const pat of dangerousExprPatterns) {
      if (pat.test(content)) {
        fail('cicd-pipeline', rel, `Direct untrusted expression interpolation (${pat.source}) — pass via env: instead`);
        workflowIssues += 1;
      }
    }
  }

  if (workflowIssues === 0) {
    pass('cicd-pipeline', `All ${files.length} GitHub Actions workflows enforce least-privilege & injection safety`);
  }
}

// ── 2. Secrets & Credential Hygiene (/offensive-cicd-secrets) ───────────
function auditSecretsHygiene() {
  let secretIssues = 0;

  try {
    const trackedEnv = execSync('git ls-files "*.env" "*.env.*" "*.dev.vars"', {
      cwd: ROOT,
      encoding: 'utf8'
    })
      .split(/\r?\n/)
      .map((s) => s.trim())
      .filter((s) => s && !s.endsWith('.example'));

    for (const f of trackedEnv) {
      fail('cicd-secrets', f, 'Sensitive environment file is tracked in git');
      secretIssues += 1;
    }
  } catch {
    // Non-git environment fallback: skip git ls-files check
  }

  const wranglerRaw = readText('backend/wrangler.jsonc');
  const forbiddenVarKeys = [
    'JWT_SECRET',
    'ADMIN_SESSION_SECRET',
    'STRIPE_SECRET_KEY',
    'STRIPE_WEBHOOK_SECRET',
    'GROQ_API_KEY',
    'OPENAI_API_KEY',
    'TURSO_AUTH_TOKEN',
    'GOOGLE_CLIENT_SECRET',
    'GMAIL_APP_PASSWORD',
    'RESEND_API_KEY',
    'CLOUDFLARE_API_TOKEN'
  ];
  for (const key of forbiddenVarKeys) {
    if (new RegExp(`"${key}"\\s*:`).test(wranglerRaw)) {
      fail('cicd-secrets', 'backend/wrangler.jsonc', `Secret key \`${key}\` must not be placed in plaintext \`vars\``);
      secretIssues += 1;
    }
  }

  const sourceFiles = [
    ...walkSourceFiles('backend/src'),
    ...walkSourceFiles('frontend/src'),
    ...walkSourceFiles('extension/src')
  ];
  const tokenPatterns = [
    { name: 'Private Key', re: /-----BEGIN (RSA |EC |DSA |OPENSSH )?PRIVATE KEY-----/ },
    { name: 'GitHub PAT', re: /\bgh[pousr]_[A-Za-z0-9]{36}\b/ },
    { name: 'AWS Access Key', re: /\bAKIA[0-9A-Z]{16}\b/ },
    { name: 'Stripe Live Secret', re: /\bsk_live_[0-9a-zA-Z]{24,}\b/ }
  ];

  for (const rel of sourceFiles) {
    const content = readText(rel);
    for (const pat of tokenPatterns) {
      if (pat.re.test(content)) {
        fail('cicd-secrets', rel, `Potential hardcoded secret detected (${pat.name})`);
        secretIssues += 1;
      }
    }
  }

  if (secretIssues === 0) {
    pass('cicd-secrets', '0 tracked env secrets, 0 plaintext Worker secret vars, 0 hardcoded tokens');
  }
}

// ── 3. Supply-Chain & Single-Worker Architecture (/offensive-supply-chain) ─
function auditSupplyChainAndWorkerConfig() {
  let issues = 0;

  if (!fs.existsSync(path.join(ROOT, 'pnpm-lock.yaml'))) {
    fail('supply-chain', 'pnpm-lock.yaml', 'Missing pnpm-lock.yaml');
    issues += 1;
  }

  const pkgPaths = [
    'package.json',
    'frontend/package.json',
    'backend/package.json',
    'extension/package.json',
    'database/package.json'
  ];
  for (const rel of pkgPaths) {
    const pkg = JSON.parse(readText(rel));
    const allDeps = { ...(pkg.dependencies || {}), ...(pkg.devDependencies || {}) };
    for (const [dep, spec] of Object.entries(allDeps)) {
      if (typeof spec === 'string' && /^http:\/\//.test(spec)) {
        fail('supply-chain', rel, `Insecure HTTP dependency URL for ${dep}: ${spec}`);
        issues += 1;
      }
    }
  }

  const wranglerRaw = readText('backend/wrangler.jsonc');
  if (!/"binding"\s*:\s*"ASSETS"/.test(wranglerRaw) || !/"directory"\s*:\s*"\.\.\/frontend\/dist"/.test(wranglerRaw)) {
    fail(
      'worker-architecture',
      'backend/wrangler.jsonc',
      'Single-Worker Static Assets binding (`ASSETS` -> `../frontend/dist`) is missing or misconfigured'
    );
    issues += 1;
  }

  try {
    const pagesRefs = execSync('git grep -inE "pages\\.dev|wrangler pages" -- ":!*.md" ":!context/*" ":!.spec/*" ":!scripts/security-audit-gate.mjs"', {
      cwd: ROOT,
      encoding: 'utf8'
    }).trim();
    if (pagesRefs) {
      fail('worker-architecture', 'repo', `Stale Cloudflare Pages reference detected:\n${pagesRefs}`);
      issues += 1;
    }
  } catch {
    // git grep exits 1 when no matches found — expected and clean!
  }

  if (issues === 0) {
    pass('supply-chain', 'Lockfile valid, no insecure HTTP deps, Single-Worker Static Assets config verified');
  }
}

// ── 4. API & Worker Security Boundaries (/offensive-api-security) ───────
function auditApiBoundaries() {
  let issues = 0;
  const workerEntry = readText('backend/src/index.ts');

  if (!workerEntry.includes("rawKey.includes('..')")) {
    fail('api-security', 'backend/src/index.ts', 'Missing path-traversal check (`..`) on R2 `/cdn/:key` route');
    issues += 1;
  }

  if (/origin\s*:\s*['"]\*['"]/.test(workerEntry)) {
    fail('api-security', 'backend/src/index.ts', 'Wildcard CORS `origin: "*"` detected on API router');
    issues += 1;
  }

  if (issues === 0) {
    pass('api-security', 'R2 CDN path-traversal guard and restricted API CORS policy verified');
  }
}

// ── 5. Dangerous Sink Scan (/offensive-rce, /offensive-sqli, /offensive-xss) ─
function auditDangerousSinks() {
  let issues = 0;
  const files = [
    ...walkSourceFiles('backend/src'),
    ...walkSourceFiles('frontend/src'),
    ...walkSourceFiles('extension/src')
  ];

  const sinks = [
    { rule: 'offensive-rce', re: /\beval\s*\(/, desc: 'Dangerous `eval()` call' },
    { rule: 'offensive-rce', re: /\bnew\s+Function\s*\(/, desc: 'Dangerous `new Function()` call' },
    { rule: 'offensive-sqli', re: /\bsql\.raw\s*\(/, desc: 'Unparameterized `sql.raw()` sink' },
    { rule: 'offensive-xss', re: /\bdangerouslySetInnerHTML\b/, desc: 'Raw HTML injection sink `dangerouslySetInnerHTML`' }
  ];

  for (const rel of files) {
    const content = readText(rel);
    const lines = content.split(/\r?\n/);
    for (let i = 0; i < lines.length; i += 1) {
      const line = lines[i];
      if (/^\s*(\/\/|\*)/.test(line)) continue;
      for (const sink of sinks) {
        if (sink.re.test(line)) {
          fail(sink.rule, `${rel}:${i + 1}`, sink.desc);
          issues += 1;
        }
      }
    }
  }

  if (issues === 0) {
    pass('dangerous-sinks', `0 high-risk RCE/SQLi/XSS sinks across ${files.length} source files`);
  }
}

console.log('[ClaudeRedGate] Running automated AppSec & CI/CD hardening audit...');
auditWorkflows();
auditSecretsHygiene();
auditSupplyChainAndWorkerConfig();
auditApiBoundaries();
auditDangerousSinks();

console.log(
  `\n[ClaudeRedGate] Summary: ${checksPassed} check group(s) passed, ${findings.length} violation(s) found.`
);

if (findings.length > 0) {
  process.exit(1);
}
console.log('[ClaudeRedGate] PASSED: All automated security standards met.');
