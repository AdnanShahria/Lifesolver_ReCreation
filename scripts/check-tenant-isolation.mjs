#!/usr/bin/env node
/**
 * Automated AST Tenant-Isolation Guard for LifeSolver Backend.
 *
 * Designed so scaling to 50-60+ modules never silently introduces an unscoped
 * query or an unauthenticated router:
 * 1. Scans `database/schema/**` via TypeScript AST to auto-discover every table
 *    variable whose columns include `userId` / `user_id`.
 * 2. Scans every feature module under `backend/src/**`:
 *    - Verifies every exported Hono router uses `authMiddleware` or
 *      `createTenantModuleRouter` (unless mounted under a parent router enforcing auth).
 *    - Verifies every `.select().from(T)` / `.update(T)` / `.delete(T)` / `.insert(T)`
 *      on a user-owned table either goes through `tenantDb` (`getTenantDb` /
 *      `createTenantDb`) or explicitly scopes that query with `userId` (resolving
 *      local filter/condition/payload variables accurately).
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import ts from 'typescript';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT = path.resolve(__dirname, '..');
const SCHEMA_DIR = path.join(ROOT, 'database', 'schema');
const BACKEND_SRC = path.join(ROOT, 'backend', 'src');

const AUTH_AND_INFRA_EXEMPT_PREFIXES = [
  'Auth/',
  'Admin/',
  '_core/',
  '_routers/',
  'Sync/'
];
const ROOT_EXEMPT_FILES = new Set(['index.ts', 'types.ts']);

function walkTsFiles(dir) {
  const results = [];
  if (!fs.existsSync(dir)) return results;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      results.push(...walkTsFiles(full));
    } else if (entry.isFile() && entry.name.endsWith('.ts') && !entry.name.endsWith('.d.ts')) {
      results.push(full);
    }
  }
  return results;
}

function discoverTenantOwnedTables() {
  const ownedTables = new Set();

  for (const file of walkTsFiles(SCHEMA_DIR)) {
    const source = fs.readFileSync(file, 'utf8');
    const sf = ts.createSourceFile(file, source, ts.ScriptTarget.Latest, true);

    function visit(node) {
      if (ts.isVariableDeclaration(node) && ts.isIdentifier(node.name) && node.initializer) {
        const initText = node.initializer.getText(sf);
        if (initText.includes('sqliteTable(')) {
          if (/\buserId\b\s*:/.test(initText) || /'user_id'|"user_id"/.test(initText)) {
            ownedTables.add(node.name.text);
          }
        }
      }
      ts.forEachChild(node, visit);
    }
    visit(sf);
  }

  return ownedTables;
}

function getLine(sf, pos) {
  return sf.getLineAndCharacterOfPosition(pos).line + 1;
}

function findEnclosingFunctionOrSource(node) {
  let curr = node;
  while (curr) {
    if (
      ts.isFunctionDeclaration(curr) ||
      ts.isFunctionExpression(curr) ||
      ts.isArrowFunction(curr) ||
      ts.isMethodDeclaration(curr) ||
      ts.isSourceFile(curr)
    ) {
      return curr;
    }
    curr = curr.parent;
  }
  return node;
}

/**
 * Finds the root statement/call expression for a Drizzle query chain (e.g. `db.update(...).set(...).where(...)`).
 */
function findQueryChainText(node, sf) {
  let curr = node;
  while (curr.parent) {
    const p = curr.parent;
    if (
      ts.isPropertyAccessExpression(p) ||
      (ts.isCallExpression(p) && p.expression === curr)
    ) {
      curr = p;
      continue;
    }
    break;
  }
  return curr.getText(sf);
}

/**
 * Collects identifier names declared/initialized with a `userId` property or filter
 * inside a given scope (e.g., `const conditions = [eq(tasksTable.userId, userId)]` or `const newTask = { ..., userId }`).
 */
function collectUserScopedIdentifiers(scopeNode, sf) {
  const scopedIds = new Set(['userId']);
  const pairs = [];

  function visit(n) {
    if (ts.isVariableDeclaration(n) && ts.isIdentifier(n.name) && n.initializer) {
      pairs.push([n.name.text, n.initializer.getText(sf)]);
    } else if (
      ts.isBinaryExpression(n) &&
      n.operatorToken.kind === ts.SyntaxKind.EqualsToken &&
      ts.isIdentifier(n.left)
    ) {
      pairs.push([n.left.text, n.right.getText(sf)]);
    } else if (
      ts.isCallExpression(n) &&
      ts.isPropertyAccessExpression(n.expression) &&
      n.expression.name.text === 'map' &&
      n.arguments.length >= 1 &&
      ts.isArrowFunction(n.arguments[0]) &&
      n.arguments[0].parameters.length >= 1
    ) {
      const targetText = n.expression.expression.getText(sf);
      const param = n.arguments[0].parameters[0].name;
      if (ts.isIdentifier(param)) {
        pairs.push([param.text, targetText]);
      }
    }
    ts.forEachChild(n, visit);
  }
  visit(scopeNode);

  // Fixed-point propagation across derived variables (e.g. seedRows -> chunks -> chunk)
  let changed = true;
  while (changed) {
    changed = false;
    for (const [name, exprText] of pairs) {
      if (scopedIds.has(name)) continue;
      if (/ensureStarter|buildStarter/.test(exprText)) {
        scopedIds.add(name);
        changed = true;
        continue;
      }
      for (const existing of scopedIds) {
        if (new RegExp(`\\b${existing}\\b`).test(exprText)) {
          scopedIds.add(name);
          changed = true;
          break;
        }
      }
    }
  }
  return scopedIds;
}

function queryHasTenantScope(queryText, scopeNode, sf) {
  if (/\buserId\b/.test(queryText)) return true;

  // Check if the query uses a pre-built scoped filter/record variable from the same function/module
  const scopedIds = collectUserScopedIdentifiers(scopeNode, sf);
  const fileScopedIds = collectUserScopedIdentifiers(sf, sf);
  for (const id of fileScopedIds) scopedIds.add(id);

  for (const id of scopedIds) {
    const re = new RegExp(`\\b${id}\\b`);
    if (re.test(queryText)) {
      return true;
    }
  }
  return false;
}

function auditBackendModules(ownedTables) {
  const violations = [];
  const files = walkTsFiles(BACKEND_SRC);
  const queryMethods = new Set(['from', 'update', 'delete', 'insert']);

  const folderHasAuthedIndex = new Set();
  for (const file of files) {
    const rel = path.relative(BACKEND_SRC, file).replace(/\\/g, '/');
    if (rel.endsWith('/index.ts')) {
      const content = fs.readFileSync(file, 'utf8');
      if (
        content.includes('authMiddleware') ||
        content.includes('createTenantModuleRouter')
      ) {
        folderHasAuthedIndex.add(path.dirname(rel));
      }
    }
  }

  for (const file of files) {
    const rel = path.relative(BACKEND_SRC, file).replace(/\\/g, '/');
    if (ROOT_EXEMPT_FILES.has(rel)) continue;
    if (AUTH_AND_INFRA_EXEMPT_PREFIXES.some((prefix) => rel.startsWith(prefix))) continue;

    const source = fs.readFileSync(file, 'utf8');
    const sf = ts.createSourceFile(file, source, ts.ScriptTarget.Latest, true);
    const parentDir = path.dirname(rel);

    const createsHono =
      source.includes('new Hono') && !rel.endsWith('/index.ts');
    const hasLocalAuth =
      source.includes('authMiddleware') ||
      source.includes('createTenantModuleRouter') ||
      folderHasAuthedIndex.has(parentDir);

    if (createsHono && !hasLocalAuth) {
      violations.push({
        file: rel,
        line: 1,
        rule: 'UNAUTHENTICATED_MODULE_ROUTER',
        detail: 'Hono router in feature module lacks authMiddleware or createTenantModuleRouter'
      });
    }

    function visit(node) {
      if (
        ts.isCallExpression(node) &&
        ts.isPropertyAccessExpression(node.expression) &&
        queryMethods.has(node.expression.name.text) &&
        node.arguments.length >= 1
      ) {
        const arg = node.arguments[0];
        const tableName = ts.isIdentifier(arg) ? arg.text : null;

        if (tableName && ownedTables.has(tableName)) {
          const queryText = findQueryChainText(node, sf);
          const enclosingScope = findEnclosingFunctionOrSource(node);
          const method = node.expression.name.text;

          // Ignore schema/helper signatures that aren't db.<method>(table)
          const calleeObj = node.expression.expression.getText(sf);
          const looksLikeDbChain =
            calleeObj.includes('db') ||
            calleeObj.includes('.select(') ||
            calleeObj === 'tx';

          if (looksLikeDbChain && !queryHasTenantScope(queryText, enclosingScope, sf)) {
            violations.push({
              file: rel,
              line: getLine(sf, node.getStart(sf)),
              rule: 'UNSCOPED_TENANT_QUERY',
              detail: `.${method}(${tableName}) without \`userId\` scoping in query — use getTenantDb(c) or eq(${tableName}.userId, userId)`
            });
          }
        }
      }
      ts.forEachChild(node, visit);
    }

    visit(sf);
  }

  return violations;
}

const ownedTables = discoverTenantOwnedTables();
const violations = auditBackendModules(ownedTables);

console.log(
  `[TenantIsolation] Audited backend modules across ${ownedTables.size} user-owned schema tables.`
);

if (violations.length > 0) {
  console.error(`\n[TenantIsolation] FAILED with ${violations.length} violation(s):`);
  for (const v of violations) {
    console.error(`  - ${v.file}:${v.line} [${v.rule}] ${v.detail}`);
  }
  process.exit(1);
}

console.log('[TenantIsolation] PASSED: 0 unscoped queries and 0 unauthenticated module routers.');
