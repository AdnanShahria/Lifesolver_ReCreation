import { sqliteTable, text, integer, index } from 'drizzle-orm/sqlite-core';
import { sql } from 'drizzle-orm';
import { usersTable } from './users';

export const passkeysTable = sqliteTable(
  'passkeys',
  {
    id: text('id').primaryKey(),
    userId: text('user_id')
      .notNull()
      .references(() => usersTable.id, { onDelete: 'cascade' }),
    credentialId: text('credential_id').notNull().unique(),
    /** Base64URL-encoded SPKI DER public key (ES256 / P-256) */
    publicKey: text('public_key').notNull(),
    counter: integer('counter').notNull().default(0),
    /** JSON-encoded array of AuthenticatorTransport values (e.g. ["internal","hybrid"]) */
    transports: text('transports'),
    deviceName: text('device_name'),
    aaguid: text('aaguid'),
    createdAt: text('created_at').default(sql`(datetime('now'))`),
    lastUsedAt: text('last_used_at'),
  },
  (table) => [
    index('idx_passkeys_user_id').on(table.userId),
    index('idx_passkeys_credential_id').on(table.credentialId),
  ],
);

export type Passkey = typeof passkeysTable.$inferSelect;
export type NewPasskey = typeof passkeysTable.$inferInsert;
