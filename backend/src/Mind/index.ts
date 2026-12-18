import { Hono } from 'hono';
import { mindNotesRoute } from './Notes';
import { mindFoldersRoute } from './Folders';
import { mindFlashcardsRoute } from './Flashcards';
import { mindMcqsRoute } from './Mcqs';
import { mindFilesRoute } from './Files';
import type { Env, AppVariables } from '../types';

export const mindRouter = new Hono<{ Bindings: Env; Variables: AppVariables }>();

mindRouter.route('/notes', mindNotesRoute);
mindRouter.route('/folders', mindFoldersRoute);
mindRouter.route('/flashcards', mindFlashcardsRoute);
mindRouter.route('/mcqs', mindMcqsRoute);
mindRouter.route('/files', mindFilesRoute);

export * from './Notes';
export * from './Folders';
export * from './Flashcards';
export * from './Mcqs';
export * from './Files';
