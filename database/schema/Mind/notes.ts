import { sqliteTable, text, integer, real, index } from 'drizzle-orm/sqlite-core';
import { sql } from 'drizzle-orm';
import { usersTable } from '../_core/users';

export const noteFoldersTable = sqliteTable('note_folders', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  name: text('name').notNull(),
  parentFolderId: text('parent_folder_id'),
  color: text('color').default('#8b5cf6'),
  icon: text('icon').default('folder'),
  orderIndex: integer('order_index').default(0),
  isCollapsed: integer('is_collapsed').default(0),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_note_folders_user').on(table.userId, table.parentFolderId)
]);

export const notesTable = sqliteTable('notes', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  folderId: text('folder_id').references(() => noteFoldersTable.id, { onDelete: 'set null' }),
  title: text('title').notNull(),
  content: text('content').default(''),
  noteType: text('note_type').default('note').notNull(), // 'note' | 'checklist' | 'study_canvas'
  checklistJson: text('checklist_json'), // JSON array: [{id, text, checked}]
  canvasJson: text('canvas_json'), // JSON Saber-style multi-page study canvas payload
  paperPattern: text('paper_pattern').default('none'), // 'none' | 'lined' | 'college' | 'grid' | 'dots' | 'cornell' | 'staffs'
  paperColor: text('paper_color').default('#FFFFFF'),
  studySubject: text('study_subject'),
  aiSummary: text('ai_summary'),
  markedSnippet: text('marked_snippet'),
  tags: text('tags'), // JSON array: ["tag1"]
  isPinned: integer('is_pinned').default(0),
  isFavorite: integer('is_favorite').default(0),
  isImportant: integer('is_important').default(0),
  color: text('color').default('default'),
  isArchived: integer('is_archived').default(0),
  isTrashed: integer('is_trashed').default(0),
  serialNumber: integer('serial_number').default(0),
  openCount: integer('open_count').notNull().default(0),
  lastOpenedAt: text('last_opened_at'),
  updatedAt: text('updated_at').default(sql`(datetime('now'))`),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_notes_user_state').on(table.userId, table.isTrashed, table.isArchived),
  index('idx_notes_user_folder').on(table.userId, table.folderId),
  index('idx_notes_user_pin_updated').on(table.userId, table.isPinned, table.updatedAt),
  index('idx_notes_user_important').on(table.userId, table.isTrashed, table.isArchived, table.isImportant)
]);

export const bookmarksTable = sqliteTable('bookmarks', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  url: text('url').notNull(),
  title: text('title').notNull(),
  description: text('description'),
  faviconUrl: text('favicon_url'),
  category: text('category').default('general'),
  isRead: integer('is_read').default(0),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
});

export const flashcardsTable = sqliteTable('flashcards', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  front: text('front').notNull(),
  back: text('back').notNull(),
  deckName: text('deck_name').default('General'),
  repetitions: integer('repetitions').default(0),
  interval: integer('interval').default(1), // days
  easeFactor: real('ease_factor').default(2.5),
  nextReviewDate: text('next_review_date').notNull(),
  noteId: text('note_id').references(() => notesTable.id, { onDelete: 'set null' }),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_flashcards_user').on(table.userId),
  index('idx_flashcards_user_review').on(table.userId, table.nextReviewDate)
]);

export const journalEntriesTable = sqliteTable('journal_entries', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  prompt: text('prompt').notNull(),
  content: text('content').notNull(),
  moodScore: integer('mood_score').default(3), // 1 to 5
  energyScore: integer('energy_score').default(3), // 1 to 5
  domain: text('domain'),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
});

export const mcqsTable = sqliteTable('mcqs', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  partName: text('part_name').default('Part 1').notNull(),
  subject: text('subject').default('General').notNull(),
  question: text('question').notNull(),
  optionsJson: text('options_json').notNull(), // JSON string[]
  correctIndex: integer('correct_index').default(0).notNull(),
  explanation: text('explanation').default(''),
  isImportant: integer('is_important').default(0),
  attemptsCount: integer('attempts_count').default(0),
  correctCount: integer('correct_count').default(0),
  lastResult: text('last_result'), // 'correct' | 'wrong' | null
  noteId: text('note_id').references(() => notesTable.id, { onDelete: 'set null' }),
  folderId: text('folder_id').references(() => noteFoldersTable.id, { onDelete: 'set null' }),
  tags: text('tags').default('[]'),
  difficulty: text('difficulty').default('medium'), // 'easy' | 'medium' | 'hard'
  lastReviewedAt: text('last_reviewed_at'),
  createdAt: text('created_at').default(sql`(datetime('now'))`),
  updatedAt: text('updated_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_mcqs_user_part').on(table.userId, table.partName, table.isImportant),
  index('idx_mcqs_user_folder').on(table.userId, table.folderId),
  index('idx_mcqs_user_reviewed').on(table.userId, table.lastReviewedAt)
]);

export const mindFilesTable = sqliteTable('mind_files', {
  id: text('id').primaryKey(),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  folderId: text('folder_id').references(() => noteFoldersTable.id, { onDelete: 'set null' }),
  noteId: text('note_id').references(() => notesTable.id, { onDelete: 'set null' }),
  name: text('name').notNull(),
  mimeType: text('mime_type').notNull(),
  sizeBytes: integer('size_bytes').default(0).notNull(),
  r2Key: text('r2_key').notNull(),
  url: text('url').default('').notNull(),
  storage: text('storage').default('r2').notNull(),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_mind_files_user_folder').on(table.userId, table.folderId),
  index('idx_mind_files_user_note').on(table.userId, table.noteId)
]);

export const noteShareLinksTable = sqliteTable('note_share_links', {
  id: text('id').primaryKey(),
  noteId: text('note_id').notNull().references(() => notesTable.id, { onDelete: 'cascade' }),
  userId: text('user_id').notNull().references(() => usersTable.id, { onDelete: 'cascade' }),
  token: text('token').notNull().unique(),
  permission: text('permission').default('view').notNull(), // 'view'
  expiresAt: text('expires_at').notNull(),
  createdAt: text('created_at').default(sql`(datetime('now'))`)
}, (table) => [
  index('idx_note_share_links_note').on(table.noteId),
  index('idx_note_share_links_user').on(table.userId)
]);

export type NoteFolder = typeof noteFoldersTable.$inferSelect;
export type Note = typeof notesTable.$inferSelect;
export type Bookmark = typeof bookmarksTable.$inferSelect;
export type Flashcard = typeof flashcardsTable.$inferSelect;
export type JournalEntry = typeof journalEntriesTable.$inferSelect;
export type McqItem = typeof mcqsTable.$inferSelect;
export type MindFile = typeof mindFilesTable.$inferSelect;
export type NoteShareLink = typeof noteShareLinksTable.$inferSelect;
export type NewNoteShareLink = typeof noteShareLinksTable.$inferInsert;
