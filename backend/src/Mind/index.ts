import { Hono } from 'hono';
import { mindNotesRoute } from './Notes';
import { mindFoldersRoute } from './Folders';
import { mindFlashcardsRoute } from './Flashcards';
import type { Env, AppVariables } from '../types';

export const mindRouter = new Hono<{ Bindings: Env; Variables: AppVariables }>();

mindRouter.route('/notes', mindNotesRoute);
mindRouter.route('/folders', mindFoldersRoute);
mindRouter.route('/flashcards', mindFlashcardsRoute);

export * from './Notes';
export * from './Folders';
export * from './Flashcards';
