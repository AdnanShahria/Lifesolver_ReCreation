import { Hono, type Context } from 'hono';
import { eq, and, inArray, type SQL } from 'drizzle-orm';
import type { AnySQLiteColumn, SQLiteTableWithColumns } from 'drizzle-orm/sqlite-core';
import { getDb } from './db';
import { authMiddleware } from './auth.middleware';
import { createDomainCacheMiddleware, type CacheDomain } from './cache';
import { jsonError } from './response';
import type { Env, AppVariables } from '../types';

export type DbClient = ReturnType<typeof getDb>;

export type TenantOwnedTable = SQLiteTableWithColumns<any> & {
  id: AnySQLiteColumn;
  userId: AnySQLiteColumn;
};

export class TenantContextError extends Error {
  constructor(message = 'Authenticated userId is required for tenant-scoped data access') {
    super(message);
    this.name = 'TenantContextError';
  }
}

/**
 * Fails closed if a handler or service runs without a verified JWT `userId`.
 */
export function requireTenantId(c: Context<{ Bindings: Env; Variables: AppVariables }>): string {
  const userId = c.get('userId');
  if (!userId || typeof userId !== 'string' || !userId.trim()) {
    throw new TenantContextError();
  }
  return userId;
}

/**
 * Returns a tenant-locked repository wrapper where every read, insert, update,
 * delete, and ownership assertion automatically injects `userId`.
 * Use this in all existing and future vertical modules so cross-user access is
 * impossible by construction.
 */
export function createTenantDb(db: DbClient, userId: string) {
  if (!userId || typeof userId !== 'string' || !userId.trim()) {
    throw new TenantContextError();
  }

  return {
    userId,
    raw: db,

    async findById<T extends TenantOwnedTable>(
      table: T,
      id: string,
      extraWhere?: SQL
    ): Promise<T['$inferSelect'] | undefined> {
      const scope = and(eq(table.id, id), eq(table.userId, userId));
      return db
        .select()
        .from(table)
        .where(extraWhere ? and(scope, extraWhere) : scope)
        .get() as Promise<T['$inferSelect'] | undefined>;
    },

    async findMany<T extends TenantOwnedTable>(
      table: T,
      extraWhere?: SQL
    ): Promise<Array<T['$inferSelect']>> {
      const scope = eq(table.userId, userId);
      return db
        .select()
        .from(table)
        .where(extraWhere ? and(scope, extraWhere) : scope)
        .all() as Promise<Array<T['$inferSelect']>>;
    },

    async insertOne<T extends TenantOwnedTable>(
      table: T,
      values: Omit<T['$inferInsert'], 'userId'> & { userId?: string }
    ): Promise<T['$inferSelect']> {
      const safeValues = { ...values, userId } as T['$inferInsert'];
      return db.insert(table).values(safeValues).returning().get() as Promise<T['$inferSelect']>;
    },

    async insertMany<T extends TenantOwnedTable>(
      table: T,
      rows: Array<Omit<T['$inferInsert'], 'userId'> & { userId?: string }>
    ): Promise<Array<T['$inferSelect']>> {
      if (rows.length === 0) return [];
      const safeRows = rows.map((r) => ({ ...r, userId })) as Array<T['$inferInsert']>;
      return db.insert(table).values(safeRows).returning() as Promise<Array<T['$inferSelect']>>;
    },

    async updateById<T extends TenantOwnedTable>(
      table: T,
      id: string,
      updates: Partial<Omit<T['$inferInsert'], 'id' | 'userId'>>,
      extraWhere?: SQL
    ): Promise<T['$inferSelect'] | undefined> {
      const { userId: _ignoredUser, id: _ignoredId, ...safeUpdates } = updates as Record<
        string,
        unknown
      >;
      const scope = and(eq(table.id, id), eq(table.userId, userId));
      return db
        .update(table)
        .set(safeUpdates as Partial<T['$inferInsert']>)
        .where(extraWhere ? and(scope, extraWhere) : scope)
        .returning()
        .get() as Promise<T['$inferSelect'] | undefined>;
    },

    async updateWhere<T extends TenantOwnedTable>(
      table: T,
      updates: Partial<Omit<T['$inferInsert'], 'id' | 'userId'>>,
      extraWhere: SQL
    ): Promise<Array<T['$inferSelect']>> {
      const { userId: _ignoredUser, id: _ignoredId, ...safeUpdates } = updates as Record<
        string,
        unknown
      >;
      return db
        .update(table)
        .set(safeUpdates as Partial<T['$inferInsert']>)
        .where(and(eq(table.userId, userId), extraWhere))
        .returning() as Promise<Array<T['$inferSelect']>>;
    },

    async deleteById<T extends TenantOwnedTable>(
      table: T,
      id: string,
      extraWhere?: SQL
    ): Promise<boolean> {
      const scope = and(eq(table.id, id), eq(table.userId, userId));
      const deleted = await db
        .delete(table)
        .where(extraWhere ? and(scope, extraWhere) : scope)
        .returning({ id: table.id })
        .get();
      return Boolean(deleted);
    },

    async deleteWhere<T extends TenantOwnedTable>(
      table: T,
      extraWhere: SQL
    ): Promise<number> {
      const deleted = await db
        .delete(table)
        .where(and(eq(table.userId, userId), extraWhere))
        .returning({ id: table.id });
      return deleted.length;
    },

    async assertOwned<T extends TenantOwnedTable>(table: T, id: string): Promise<boolean> {
      const row = await db
        .select({ id: table.id })
        .from(table)
        .where(and(eq(table.id, id), eq(table.userId, userId)))
        .get();
      return Boolean(row);
    },

    async assertOwnedMany<T extends TenantOwnedTable>(
      table: T,
      ids: string[]
    ): Promise<boolean> {
      const uniqueIds = Array.from(new Set(ids.filter(Boolean)));
      if (uniqueIds.length === 0) return true;
      for (let i = 0; i < uniqueIds.length; i += 80) {
        const chunk = uniqueIds.slice(i, i + 80);
        const rows = await db
          .select({ id: table.id })
          .from(table)
          .where(and(eq(table.userId, userId), inArray(table.id, chunk)))
          .all();
        if (rows.length !== chunk.length) return false;
      }
      return true;
    }
  };
}

export type TenantDb = ReturnType<typeof createTenantDb>;

export function getTenantDb(
  c: Context<{ Bindings: Env; Variables: AppVariables }>
): TenantDb {
  const userId = requireTenantId(c);
  return createTenantDb(getDb(c.env), userId);
}

/**
 * Factory for any future vertical router (modules #1..#60).
 * Guarantees `authMiddleware`, fails closed if `userId` is missing,
 * and wires domain read-through cache automatically when `cacheDomain` is set.
 */
export function createTenantModuleRouter(options?: {
  cacheDomain?: CacheDomain;
  cacheTtlSeconds?: number;
  skipCachePaths?: string[];
}) {
  const router = new Hono<{ Bindings: Env; Variables: AppVariables }>();

  router.use('*', authMiddleware);
  router.use('*', async (c, next) => {
    const userId = c.get('userId');
    if (!userId || !userId.trim()) {
      return jsonError(c, 'Tenant authentication context required', 'UNAUTHORIZED', 401);
    }
    await next();
  });

  if (options?.cacheDomain) {
    router.use(
      '*',
      createDomainCacheMiddleware(options.cacheDomain, {
        ttlSeconds: options.cacheTtlSeconds ?? 120,
        skipPaths: options.skipCachePaths
      })
    );
  }

  return router;
}
