import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, desc, inArray } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { mindFilesTable, noteFoldersTable, type MindFile } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { assertOwnedNote, assertOwnedNoteFolder } from '../_core/ownership';
import type { Env, AppVariables } from '../types';

export const mindFilesRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

mindFilesRoute.use('*', authMiddleware);

type VerifiedMime =
  | 'application/pdf'
  | 'image/png'
  | 'image/jpeg'
  | 'image/webp'
  | 'image/gif';

const MAX_PDF_BYTES = 20 * 1024 * 1024;
const MAX_IMAGE_BYTES = 10 * 1024 * 1024;

const updateFileSchema = z.object({
  folderId: z.string().max(120).optional().nullable(),
  noteId: z.string().max(120).optional().nullable(),
  name: z.string().trim().min(1).max(200).optional(),
});

function formatMindFile(row: MindFile) {
  return {
    id: row.id,
    key: row.r2Key,
    name: row.name,
    mimeType: row.mimeType,
    size: row.sizeBytes,
    url: row.url,
    storage: row.storage as 'r2' | 'inline-client',
    folderId: row.folderId ?? null,
    noteId: row.noteId ?? null,
    createdAt: row.createdAt ?? new Date().toISOString(),
  };
}

async function collectDescendantFolderIds(
  db: ReturnType<typeof getDb>,
  userId: string,
  rootFolderId: string,
): Promise<string[]> {
  const userFolders = await db
    .select({
      id: noteFoldersTable.id,
      parentFolderId: noteFoldersTable.parentFolderId,
    })
    .from(noteFoldersTable)
    .where(eq(noteFoldersTable.userId, userId))
    .all();

  const childrenMap = new Map<string, string[]>();
  for (const f of userFolders) {
    if (!f.parentFolderId) continue;
    const list = childrenMap.get(f.parentFolderId) ?? [];
    list.push(f.id);
    childrenMap.set(f.parentFolderId, list);
  }

  const visited = new Set<string>();
  const queue = [rootFolderId];
  while (queue.length > 0) {
    const curr = queue.shift()!;
    if (visited.has(curr)) continue;
    visited.add(curr);
    for (const childId of childrenMap.get(curr) ?? []) {
      if (!visited.has(childId)) {
        queue.push(childId);
      }
    }
  }
  return Array.from(visited);
}

function detectFileType(bytes: Uint8Array): VerifiedMime | null {
  if (bytes.length < 4) return null;

  // PDF: %PDF-
  if (
    bytes.length >= 5 &&
    bytes[0] === 0x25 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x44 &&
    bytes[3] === 0x46 &&
    bytes[4] === 0x2d
  ) {
    return 'application/pdf';
  }

  // PNG: 89 50 4E 47 0D 0A 1A 0A
  if (
    bytes.length >= 8 &&
    bytes[0] === 0x89 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x4e &&
    bytes[3] === 0x47 &&
    bytes[4] === 0x0d &&
    bytes[5] === 0x0a &&
    bytes[6] === 0x1a &&
    bytes[7] === 0x0a
  ) {
    return 'image/png';
  }

  // JPEG: FF D8 FF
  if (bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return 'image/jpeg';
  }

  // GIF: GIF87a or GIF89a
  if (
    bytes.length >= 6 &&
    bytes[0] === 0x47 &&
    bytes[1] === 0x49 &&
    bytes[2] === 0x46 &&
    bytes[3] === 0x38 &&
    (bytes[4] === 0x37 || bytes[4] === 0x39) &&
    bytes[5] === 0x61
  ) {
    return 'image/gif';
  }

  // WebP: RIFF....WEBP
  if (
    bytes.length >= 12 &&
    bytes[0] === 0x52 &&
    bytes[1] === 0x49 &&
    bytes[2] === 0x46 &&
    bytes[3] === 0x46 &&
    bytes[8] === 0x57 &&
    bytes[9] === 0x45 &&
    bytes[10] === 0x42 &&
    bytes[11] === 0x50
  ) {
    return 'image/webp';
  }

  return null;
}

// ── GET /api/mind/files ─────────────────────────────
mindFilesRoute.get('/', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);

    const folderId = (c.req.query('folderId') || '').trim();
    const noteId = (c.req.query('noteId') || '').trim();
    const includeSubfolders = c.req.query('includeSubfolders') !== '0';

    const conditions = [eq(mindFilesTable.userId, userId)];

    if (folderId) {
      const folderIds = includeSubfolders
        ? await collectDescendantFolderIds(db, userId, folderId)
        : [folderId];
      conditions.push(inArray(mindFilesTable.folderId, folderIds));
    }
    if (noteId) {
      conditions.push(eq(mindFilesTable.noteId, noteId));
    }

    const rows = await db
      .select()
      .from(mindFilesTable)
      .where(and(...conditions))
      .orderBy(desc(mindFilesTable.createdAt))
      .all();

    return jsonOk(c, { files: rows.map(formatMindFile) });
  } catch (err) {
    console.error('GET /api/mind/files error:', err);
    return jsonError(c, 'Failed to load study files', 'MIND_FILES_LOAD_ERROR', 500);
  }
});

// ── POST /api/mind/files/upload ─────────────────────
mindFilesRoute.post('/upload', async (c) => {
  try {
    const userId = c.get('userId')!;
    const formData = await c.req.formData();
    const file = formData.get('file');
    const rawFolderId = formData.get('folderId');
    const rawNoteId = formData.get('noteId');
    const resolvedFolderId =
      typeof rawFolderId === 'string' && rawFolderId.trim().length > 0
        ? rawFolderId.trim()
        : null;
    const resolvedNoteId =
      typeof rawNoteId === 'string' && rawNoteId.trim().length > 0
        ? rawNoteId.trim()
        : null;

    if (!file || !(file instanceof File)) {
      return jsonError(c, 'Missing file field in multipart form', 'VALIDATION_ERROR', 400);
    }

    if (file.size === 0) {
      return jsonError(c, 'Empty file cannot be uploaded', 'VALIDATION_ERROR', 400);
    }

    if (file.size > MAX_PDF_BYTES) {
      return jsonError(c, 'File must be 20MB or smaller', 'FILE_TOO_LARGE', 400);
    }

    const db = getDb(c.env);
    if (resolvedFolderId) {
      const folder = await assertOwnedNoteFolder(db, userId, resolvedFolderId);
      if (!folder) {
        return jsonError(c, 'Folder not found', 'FOLDER_NOT_FOUND', 404);
      }
    }
    if (resolvedNoteId) {
      const note = await assertOwnedNote(db, userId, resolvedNoteId);
      if (!note) {
        return jsonError(c, 'Note not found', 'NOT_FOUND', 404);
      }
    }

    const buffer = await file.arrayBuffer();
    const head = new Uint8Array(buffer, 0, Math.min(16, buffer.byteLength));
    const detectedMime = detectFileType(head);

    if (!detectedMime) {
      return jsonError(
        c,
        'Invalid or unsupported file signature. Only genuine PDF and PNG/JPEG/WebP/GIF images are allowed.',
        'UNSUPPORTED_MEDIA_TYPE',
        400,
      );
    }

    const maxBytes = detectedMime === 'application/pdf' ? MAX_PDF_BYTES : MAX_IMAGE_BYTES;
    if (buffer.byteLength > maxBytes) {
      return jsonError(
        c,
        detectedMime === 'application/pdf'
          ? 'PDF must be 20MB or smaller'
          : 'Image must be 10MB or smaller',
        'FILE_TOO_LARGE',
        400,
      );
    }

    const safeName =
      file.name
        .replace(/^\.+/, '')
        .replace(/[^a-zA-Z0-9._-]/g, '_')
        .slice(0, 120) || 'study-file';
    const key = `mind/${userId}/${crypto.randomUUID()}-${safeName}`;

    let url = '';
    let storage: 'r2' | 'inline-client' = 'r2';

    if (c.env.R2_BUCKET) {
      await c.env.R2_BUCKET.put(key, buffer, {
        httpMetadata: {
          contentType: detectedMime,
          contentDisposition: `inline; filename="${safeName}"`,
          cacheControl: 'private, max-age=31536000, immutable',
        },
      });
      const origin = new URL(c.req.url).origin;
      const publicBase = c.env.R2_PUBLIC_URL || `${origin}/cdn`;
      url = `${publicBase}/${key}`;
    } else {
      storage = 'inline-client';
    }

    const fileId = crypto.randomUUID();
    const now = new Date().toISOString();

    await db.insert(mindFilesTable).values({
      id: fileId,
      userId,
      folderId: resolvedFolderId,
      noteId: resolvedNoteId,
      name: safeName,
      mimeType: detectedMime,
      sizeBytes: buffer.byteLength,
      r2Key: key,
      url,
      storage,
      createdAt: now,
    });

    return jsonOk(
      c,
      {
        file: {
          id: fileId,
          key,
          name: safeName,
          mimeType: detectedMime,
          size: buffer.byteLength,
          url,
          storage,
          folderId: resolvedFolderId,
          noteId: resolvedNoteId,
          createdAt: now,
        },
      },
      201,
    );
  } catch (err) {
    console.error('POST /api/mind/files/upload error:', err);
    return jsonError(c, 'Failed to upload study file', 'MIND_FILE_UPLOAD_ERROR', 500);
  }
});

// ── PATCH /api/mind/files/:id ───────────────────────
mindFilesRoute.patch('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateFileSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid file update payload', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const existing = await db
      .select()
      .from(mindFilesTable)
      .where(and(eq(mindFilesTable.id, id), eq(mindFilesTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'File not found', 'NOT_FOUND', 404);
    }

    const data = parsed.data;
    const updates: Partial<typeof mindFilesTable.$inferInsert> = {};

    if (data.folderId !== undefined) {
      if (data.folderId) {
        const folder = await assertOwnedNoteFolder(db, userId, data.folderId);
        if (!folder) {
          return jsonError(c, 'Folder not found', 'FOLDER_NOT_FOUND', 404);
        }
      }
      updates.folderId = data.folderId;
    }

    if (data.noteId !== undefined) {
      if (data.noteId) {
        const note = await assertOwnedNote(db, userId, data.noteId);
        if (!note) {
          return jsonError(c, 'Note not found', 'NOT_FOUND', 404);
        }
      }
      updates.noteId = data.noteId;
    }

    if (data.name !== undefined) {
      updates.name = data.name;
    }

    const updated =
      Object.keys(updates).length > 0
        ? await db
            .update(mindFilesTable)
            .set(updates)
            .where(and(eq(mindFilesTable.id, id), eq(mindFilesTable.userId, userId)))
            .returning()
            .get()
        : existing;

    return jsonOk(c, { file: formatMindFile(updated ?? existing) });
  } catch (err) {
    console.error('PATCH /api/mind/files/:id error:', err);
    return jsonError(c, 'Failed to update study file', 'MIND_FILE_UPDATE_ERROR', 500);
  }
});

// ── DELETE /api/mind/files/:id ──────────────────────
mindFilesRoute.delete('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(mindFilesTable)
      .where(and(eq(mindFilesTable.id, id), eq(mindFilesTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'File not found', 'NOT_FOUND', 404);
    }

    await db
      .delete(mindFilesTable)
      .where(and(eq(mindFilesTable.id, id), eq(mindFilesTable.userId, userId)));

    if (c.env.R2_BUCKET && existing.r2Key) {
      try {
        await c.env.R2_BUCKET.delete(existing.r2Key);
      } catch (r2Err) {
        console.warn('R2 delete warning for mind file:', r2Err);
      }
    }

    return jsonOk(c, { deleted: true, id });
  } catch (err) {
    console.error('DELETE /api/mind/files/:id error:', err);
    return jsonError(c, 'Failed to delete study file', 'MIND_FILE_DELETE_ERROR', 500);
  }
});
