import { Hono } from 'hono';
import { authMiddleware } from '../_core/auth.middleware';
import { createDomainCacheMiddleware } from '../_core/cache';
import { timersRoute } from './Timers';
import { sessionsRoute } from './Sessions';
import { statsRoute } from './Stats';
import { settingsRoute } from './Settings';
import type { AppVariables, Env } from '../types';

export const focusRouter = new Hono<{ Bindings: Env; Variables: AppVariables }>();

focusRouter.use('*', authMiddleware);
focusRouter.use(
  '*',
  createDomainCacheMiddleware('focus', {
    ttlSeconds: 60,
    skipPaths: ['/active-state', '/extension-sync', '/detox'],
  })
);

focusRouter.route('/timers', timersRoute);
focusRouter.route('/sessions', sessionsRoute);
focusRouter.route('/stats', statsRoute);
focusRouter.route('/', settingsRoute);

export * from './Timers';
export * from './Sessions';
export * from './Stats';
export * from './Settings';
