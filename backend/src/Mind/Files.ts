import { Hono } from 'hono';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import type { Env, AppVariables } from '../types';

export const mindFilesRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

mindFilesRoute.use('*', authMiddleware);

const ALLOWED_TYPES = new Set([
  'application/pdf',
  'image/png',
  'image/jpeg',
  'image/webp',
  'image/gif',
]);

// ── POST /api/mind/files/upload ─────────────────────
mindFilesRoute.post('/upload', async (c) => {
  try {
    const userId = c.get('userId')!;
    const formData = await c.req.formData();
    const file = formData.get('file');

    if (!file || !(file instanceof File)) {
      return jsonError(c, 'Missing file field in multipart form', 'VALIDATION_ERROR', 400);
    }

    const mimeType = file.type || (file.name.toLowerCase().endsWith('.pdf') ? 'application/pdf' : 'application/octet-stream');
    if (!ALLOWED_TYPES.has(mimeType) && !file.name.toLowerCase().endsWith('.pdf')) {
      return jsonError(c, 'Only PDF and image files are supported', 'UNSUPPORTED_MEDIA_TYPE', 400);
    }

    // 25MB max for study PDFs & slide decks
    if (file.size > 25 * 1024 * 1024) {
      return jsonError(c, 'File must be 25MB or smaller', 'FILE_TOO_LARGE', 400);
    }

    const safeName = file.name.replace(/[^a-zA-Z0-9._-]/g, '_');
    const key = `mind/${userId}/${crypto.randomUUID()}-${safeName}`;
    const buffer = await file.arrayBuffer();

    let url = '';
    let storage: 'r2' | 'inline-client' = 'r2';

    if (c.env.R2_BUCKET) {
      await c.env.R2_BUCKET.put(key, buffer, {
        httpMetadata: {
          contentType: mimeType,
          contentDisposition: `inline; filename="${safeName}"`,
        },
      });
      const origin = new URL(c.req.url).origin;
      const publicBase = c.env.R2_PUBLIC_URL || `${origin}/cdn`;
      url = `${publicBase}/${key}`;
    } else {
      storage = 'inline-client';
    }

    return jsonOk(c, {
      file: {
        key,
        name: file.name,
        mimeType,
        size: file.size,
        url,
        storage,
      },
    }, 201);
  } catch (err) {
    console.error('POST /api/mind/files/upload error:', err);
    return jsonError(c, 'Failed to upload study file', 'MIND_FILE_UPLOAD_ERROR', 500);
  }
});
