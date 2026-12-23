import { Hono } from 'hono';
import { authMiddleware } from '../_core/auth.middleware';
import type { Env, AppVariables } from '../types';
import { registerTaskListAndCreateRoutes } from './tasks/taskListAndCreateRoutes';
import { registerTaskBatchAndTrashRoutes } from './tasks/taskBatchAndTrashRoutes';
import { registerTaskItemRoutes } from './tasks/taskItemRoutes';

export { resolveTodayIso, addDaysToIso, computeNextOccurrenceDate } from './tasks/taskDateHelpers';

export const tasksRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

tasksRoute.use('*', authMiddleware);

registerTaskListAndCreateRoutes(tasksRoute);
registerTaskBatchAndTrashRoutes(tasksRoute);
registerTaskItemRoutes(tasksRoute);
