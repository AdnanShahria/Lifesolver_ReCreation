import { Hono } from 'hono';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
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

// ── POST /api/mind/files/upload ─────────────────────
mindFilesRoute.post('/upload', async (c) => {
  try {
    const userId = c.get('userId')!;
    const formData = await c.req.formData();
    const file = formData.get('file');

    if (!file || !(file instanceof File)) {
      return jsonError(c, 'Missing file field in multipart form', 'VALIDATION_ERROR', 400);
    }

    if (file.size === 0) {
      return jsonError(c, 'Empty file cannot be uploaded', 'VALIDATION_ERROR', 400);
    }

    if (file.size > MAX_PDF_BYTES) {
      return jsonError(c, 'File must be 20MB or smaller', 'FILE_TOO_LARGE', 400);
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

    return jsonOk(
      c,
      {
        file: {
          key,
          name: safeName,
          mimeType: detectedMime,
          size: buffer.byteLength,
          url,
          storage,
        },
      },
      201,
    );
  } catch (err) {
    console.error('POST /api/mind/files/upload error:', err);
    return jsonError(c, 'Failed to upload study file', 'MIND_FILE_UPLOAD_ERROR', 500);
  }
});
