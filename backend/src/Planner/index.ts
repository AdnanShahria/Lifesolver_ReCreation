import { Hono } from 'hono';
import { authMiddleware } from '../_core/auth.middleware';
import { createDomainCacheMiddleware } from '../_core/cache';
import { tasksRoute } from './Tasks';
import { listsRoute } from './Lists';
import { subtasksRoute } from './Subtasks';
import { orbitmailRoute } from './OrbitMail';
import { plannerSeedRoute } from './Seed';
import { mediaRoute, voiceRoute } from './Media';
import type { Env, AppVariables } from '../types';

export const plannerRouter = new Hono<{ Bindings: Env; Variables: AppVariables }>();

plannerRouter.use('*', authMiddleware);
plannerRouter.use(
  '*',
  createDomainCacheMiddleware('planner', {
    ttlSeconds: 120,
    skipPaths: ['/media', '/voice', '/orbitmail']
  })
);

// ── Mount Sub-Routers ───────────────────────────────
// Tasks: /api/planner/tasks/*
plannerRouter.route('/tasks', tasksRoute);

// Lists: /api/planner/lists/*
plannerRouter.route('/lists', listsRoute);

// OrbitMail: /api/planner/orbitmail/*
plannerRouter.route('/orbitmail', orbitmailRoute);

// Seed: /api/planner/seed
plannerRouter.route('/seed', plannerSeedRoute);

// Media & Voice: /api/planner/media/* and /api/planner/voice/*
plannerRouter.route('/media', mediaRoute);
plannerRouter.route('/voice', voiceRoute);

// Subtasks: /api/planner/subtasks/* and /api/planner/tasks/:taskId/subtasks
plannerRouter.route('/', subtasksRoute);

export * from './Tasks';
export * from './Lists';
export * from './Subtasks';
export * from './OrbitMail';
export * from './Seed';
export * from './Media';
