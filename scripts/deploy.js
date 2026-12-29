#!/usr/bin/env node
/**
 * LifeSolver Monorepo Production Deploy Orchestration
 * Deploys the D1 schema, frontend static assets, and Cloudflare Worker
 */
import { execSync } from 'node:child_process';

console.log('🚀 Deploying LifeSolver Single-Worker Edge Stack to Cloudflare...\n');

try {
  console.log('📦 1/3 Applying Database Migrations (D1)...');
  execSync('pnpm --filter @lifesolver/database push', { stdio: 'inherit' });

  console.log('🌐 2/3 Building Frontend SPA (@lifesolver/frontend -> frontend/dist)...');
  execSync('pnpm --filter @lifesolver/frontend build', { stdio: 'inherit' });

  console.log('⚡ 3/3 Deploying Single Cloudflare Worker (Backend API + Frontend Static Assets)...');
  execSync('pnpm --filter @lifesolver/backend run deploy', { stdio: 'inherit' });

  console.log('\n✨ LifeSolver successfully deployed as a single Cloudflare Worker project!');
} catch (error) {
  console.error('\n❌ Deployment failed:', error.message);
  process.exit(1);
}
