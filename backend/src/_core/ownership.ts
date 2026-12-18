import { eq, and } from 'drizzle-orm';
import { getDb } from './db';
import {
  accountsTable,
  budgetsTable,
  notesTable,
  noteFoldersTable
} from '@lifesolver/database';
import type { TenantOwnedTable } from './tenantDb';

type DbClient = ReturnType<typeof getDb>;

export async function assertOwnedRecord<T extends TenantOwnedTable>(
  db: DbClient,
  table: T,
  userId: string,
  id: string
): Promise<{ id: string } | undefined> {
  return db
    .select({ id: table.id })
    .from(table)
    .where(and(eq(table.id, id), eq(table.userId, userId)))
    .get() as Promise<{ id: string } | undefined>;
}

export async function assertOwnedAccount(
  db: DbClient,
  userId: string,
  accountId: string
): Promise<typeof accountsTable.$inferSelect | undefined> {
  return db
    .select()
    .from(accountsTable)
    .where(and(eq(accountsTable.id, accountId), eq(accountsTable.userId, userId)))
    .get();
}

export async function assertOwnedBudget(
  db: DbClient,
  userId: string,
  budgetId: string
): Promise<{ id: string } | undefined> {
  return assertOwnedRecord(db, budgetsTable, userId, budgetId);
}

export async function assertOwnedNote(
  db: DbClient,
  userId: string,
  noteId: string
): Promise<{ id: string } | undefined> {
  return assertOwnedRecord(db, notesTable, userId, noteId);
}

export async function assertOwnedNoteFolder(
  db: DbClient,
  userId: string,
  folderId: string
): Promise<{ id: string; parentFolderId: string | null } | undefined> {
  return db
    .select({
      id: noteFoldersTable.id,
      parentFolderId: noteFoldersTable.parentFolderId
    })
    .from(noteFoldersTable)
    .where(and(eq(noteFoldersTable.id, folderId), eq(noteFoldersTable.userId, userId)))
    .get();
}

/**
 * Walks ancestors of candidateParentId for userId to detect circular parent chains
 * (including direct self-parenting). Bounded to 50 hops for safety.
 */
export async function hasNoteFolderCycle(
  db: DbClient,
  userId: string,
  folderId: string,
  candidateParentId: string
): Promise<boolean> {
  if (candidateParentId === folderId) return true;

  const userFolders = await db
    .select({
      id: noteFoldersTable.id,
      parentFolderId: noteFoldersTable.parentFolderId
    })
    .from(noteFoldersTable)
    .where(eq(noteFoldersTable.userId, userId))
    .all();

  const parentMap = new Map<string, string | null>();
  for (const f of userFolders) {
    parentMap.set(f.id, f.parentFolderId ?? null);
  }

  const visited = new Set<string>([folderId]);
  let cursor: string | null = candidateParentId;
  let hops = 0;

  while (cursor && hops < 50) {
    if (visited.has(cursor)) return true;
    visited.add(cursor);
    cursor = parentMap.get(cursor) ?? null;
    hops += 1;
  }

  return false;
}
