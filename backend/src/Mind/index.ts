import { Hono } from 'hono';
import { authMiddleware } from '../_core/auth.middleware';
import { createDomainCacheMiddleware } from '../_core/cache';
import { mindNotesRoute } from './Notes';
import { mindFoldersRoute } from './Folders';
import { mindFlashcardsRoute } from './Flashcards';
import { mindMcqsRoute } from './Mcqs';
import { mindFilesRoute } from './Files';
import { mindShareRoute } from './Share';
import type { Env, AppVariables } from '../types';

export const mindRouter = new Hono<{ Bindings: Env; Variables: AppVariables }>();

mindRouter.use('*', authMiddleware);
mindRouter.use(
  '*',
  createDomainCacheMiddleware('mind', {
    ttlSeconds: 120,
    skipPaths: ['/files', '/share']
  })
);

mindRouter.route('/notes', mindNotesRoute);
mindRouter.route('/folders', mindFoldersRoute);
mindRouter.route('/flashcards', mindFlashcardsRoute);
mindRouter.route('/mcqs', mindMcqsRoute);
mindRouter.route('/files', mindFilesRoute);
mindRouter.route('/share', mindShareRoute);

export * from './Notes';
export * from './Folders';
export * from './Flashcards';
export * from './Mcqs';
export * from './Files';
export * from './Share';
