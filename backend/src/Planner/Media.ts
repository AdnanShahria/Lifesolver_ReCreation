import { Hono } from 'hono';
import { z } from 'zod';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { uploadImage } from '../_routers/ImageRouter';
import type { Env, AppVariables } from '../types';

const MAX_IMAGE_BYTES = 5 * 1024 * 1024; // 5 MB
const MAX_AUDIO_BYTES = 25 * 1024 * 1024; // 25 MB

const imageJsonSchema = z.object({
  base64: z.string().min(1, 'Please choose an image to upload.'),
  filename: z.string().trim().optional(),
  mimeType: z.string().trim().optional()
});

const voiceJsonSchema = z.object({
  audioBase64: z.string().min(1, 'Please attach a voice recording.'),
  mimeType: z.string().trim().optional()
});

function decodeBase64Payload(input: string): { bytes: Uint8Array; detectedMime?: string } {
  let detectedMime: string | undefined;
  let payload = input.trim();
  const dataUrlMatch = payload.match(/^data:([^;,]+);base64,(.+)$/i);
  if (dataUrlMatch) {
    detectedMime = dataUrlMatch[1].trim();
    payload = dataUrlMatch[2];
  }

  const cleaned = payload.replace(/\s+/g, '');
  const binStr = atob(cleaned);
  const bytes = new Uint8Array(binStr.length);
  for (let i = 0; i < binStr.length; i++) {
    bytes[i] = binStr.charCodeAt(i);
  }
  return { bytes, detectedMime };
}

function toExactArrayBuffer(bytes: Uint8Array): ArrayBuffer {
  const copy = new Uint8Array(bytes.byteLength);
  copy.set(bytes);
  return copy.buffer;
}

function sanitizeFilename(raw?: string): string {
  const base = (raw || 'image.png').split(/[\\/]/).pop() || 'image.png';
  const cleaned = base.replace(/[^a-zA-Z0-9._-]/g, '_');
  return cleaned || 'image.png';
}

export const mediaRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();
mediaRoute.use('*', authMiddleware);

// ── POST /api/planner/media/image ───────────────────
mediaRoute.post('/image', async (c) => {
  try {
    if (!c.env.R2_BUCKET) {
      return jsonError(c, 'File uploads are temporarily unavailable.', 'STORAGE_UNAVAILABLE', 503);
    }

    const contentType = c.req.header('content-type') || '';
    let buffer: ArrayBuffer;
    let filename = 'image.png';
    let mimeType = 'image/png';

    if (contentType.includes('multipart/form-data')) {
      const formData = await c.req.formData();
      const fileEntry = formData.get('file');
      if (!fileEntry || typeof fileEntry !== 'object' || !('arrayBuffer' in fileEntry)) {
        return jsonError(c, 'Please choose an image to upload.', 'VALIDATION_ERROR', 400);
      }
      const file = fileEntry as File;
      if (file.size <= 0) {
        return jsonError(c, 'Uploaded image file is empty', 'VALIDATION_ERROR', 400);
      }
      if (file.size > MAX_IMAGE_BYTES) {
        return jsonError(c, 'Image exceeds 5MB maximum size limit', 'VALIDATION_ERROR', 400);
      }
      buffer = await file.arrayBuffer();
      filename = sanitizeFilename(file.name || 'image.png');
      mimeType = file.type || 'image/png';
    } else {
      let body: unknown;
      try {
        body = await c.req.json();
      } catch {
        return jsonError(c, 'Invalid JSON body', 'VALIDATION_ERROR', 400);
      }
      const parsed = imageJsonSchema.safeParse(body);
      if (!parsed.success) {
        return jsonError(
          c,
          parsed.error.issues[0]?.message || 'Invalid image payload',
          'VALIDATION_ERROR',
          400
        );
      }

      let decoded: { bytes: Uint8Array; detectedMime?: string };
      try {
        decoded = decodeBase64Payload(parsed.data.base64);
      } catch {
        return jsonError(c, 'We could not read that image. Please try another file.', 'VALIDATION_ERROR', 400);
      }

      if (decoded.bytes.byteLength <= 0) {
        return jsonError(c, 'Decoded image is empty', 'VALIDATION_ERROR', 400);
      }
      if (decoded.bytes.byteLength > MAX_IMAGE_BYTES) {
        return jsonError(c, 'Image exceeds 5MB maximum size limit', 'VALIDATION_ERROR', 400);
      }

      buffer = toExactArrayBuffer(decoded.bytes);
      filename = sanitizeFilename(parsed.data.filename || 'image.png');
      mimeType = parsed.data.mimeType || decoded.detectedMime || 'image/png';
    }

    if (!mimeType.toLowerCase().startsWith('image/')) {
      return jsonError(c, 'Please upload an image file (PNG, JPG, or WebP).', 'VALIDATION_ERROR', 400);
    }

    const result = await uploadImage(buffer, filename, mimeType, c.env);
    const origin = new URL(c.req.url).origin;
    const absoluteUrl =
      result.url.startsWith('http://') || result.url.startsWith('https://')
        ? result.url
        : `${origin}/cdn/${result.key}`;

    return jsonOk(c, {
      url: absoluteUrl,
      key: result.key
    });
  } catch (error: any) {
    console.error('Planner image upload error:', error);
    return jsonError(c, 'Failed to upload image', 'IMAGE_UPLOAD_ERROR', 500);
  }
});

export const voiceRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();
voiceRoute.use('*', authMiddleware);

// ── POST /api/planner/voice/transcribe ──────────────
voiceRoute.post('/transcribe', async (c) => {
  try {
    const contentType = c.req.header('content-type') || '';
    let bytes: Uint8Array;
    let mimeType = 'audio/webm';

    if (contentType.includes('multipart/form-data')) {
      const formData = await c.req.formData();
      const audioEntry = formData.get('audio') ?? formData.get('file');
      if (!audioEntry || typeof audioEntry !== 'object' || !('arrayBuffer' in audioEntry)) {
        return jsonError(c, 'Please attach a voice recording.', 'VALIDATION_ERROR', 400);
      }
      const file = audioEntry as File;
      if (file.size <= 0) {
        return jsonError(c, 'Uploaded audio file is empty', 'VALIDATION_ERROR', 400);
      }
      if (file.size > MAX_AUDIO_BYTES) {
        return jsonError(c, 'Audio exceeds 25MB maximum size limit', 'VALIDATION_ERROR', 400);
      }
      bytes = new Uint8Array(await file.arrayBuffer());
      mimeType = file.type || 'audio/webm';
    } else {
      let body: unknown;
      try {
        body = await c.req.json();
      } catch {
        return jsonError(c, 'Invalid JSON body', 'VALIDATION_ERROR', 400);
      }
      const parsed = voiceJsonSchema.safeParse(body);
      if (!parsed.success) {
        return jsonError(
          c,
          parsed.error.issues[0]?.message || 'Invalid audio payload',
          'VALIDATION_ERROR',
          400
        );
      }

      let decoded: { bytes: Uint8Array; detectedMime?: string };
      try {
        decoded = decodeBase64Payload(parsed.data.audioBase64);
      } catch {
        return jsonError(c, 'We could not read that recording. Please try again.', 'VALIDATION_ERROR', 400);
      }

      if (decoded.bytes.byteLength <= 0) {
        return jsonError(c, 'Decoded audio is empty', 'VALIDATION_ERROR', 400);
      }
      if (decoded.bytes.byteLength > MAX_AUDIO_BYTES) {
        return jsonError(c, 'Audio exceeds 25MB maximum size limit', 'VALIDATION_ERROR', 400);
      }

      bytes = decoded.bytes;
      mimeType = parsed.data.mimeType || decoded.detectedMime || 'audio/webm';
    }

    if (!c.env.AI && !c.env.GROQ_API_KEY) {
      return jsonError(c, 'Voice-to-text is temporarily unavailable.', 'AI_UNAVAILABLE', 503);
    }

    let text = '';
    let transcribed = false;

    if (c.env.AI) {
      try {
        const aiResult = await c.env.AI.run('@cf/openai/whisper', {
          audio: Array.from(bytes)
        });
        if (aiResult && typeof aiResult === 'object' && 'text' in aiResult && typeof aiResult.text === 'string') {
          text = aiResult.text.trim();
          transcribed = true;
        }
      } catch (err) {
        console.warn('Workers AI Whisper error, checking Groq fallback:', err);
      }
    }

    if (!transcribed && c.env.GROQ_API_KEY) {
      const lowerMime = mimeType.toLowerCase();
      const ext = lowerMime.includes('mp4') || lowerMime.includes('m4a')
        ? 'm4a'
        : lowerMime.includes('wav')
          ? 'wav'
          : lowerMime.includes('ogg')
            ? 'ogg'
            : lowerMime.includes('mpeg') || lowerMime.includes('mp3')
              ? 'mp3'
              : 'webm';

      const groqForm = new FormData();
      groqForm.append(
        'file',
        new Blob([toExactArrayBuffer(bytes)], { type: mimeType }),
        `recording.${ext}`
      );
      groqForm.append('model', 'whisper-large-v3-turbo');

      const groqRes = await fetch('https://api.groq.com/openai/v1/audio/transcriptions', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${c.env.GROQ_API_KEY}`
        },
        body: groqForm
      });

      if (!groqRes.ok) {
        const errBody = await groqRes.text().catch(() => '');
        console.error('Groq Whisper error:', groqRes.status, errBody);
        return jsonError(c, 'Failed to transcribe audio', 'TRANSCRIPTION_ERROR', 500);
      }

      const groqJson = (await groqRes.json()) as { text?: string };
      text = typeof groqJson.text === 'string' ? groqJson.text.trim() : '';
      transcribed = true;
    }

    if (!transcribed) {
      return jsonError(c, 'Failed to transcribe audio', 'TRANSCRIPTION_ERROR', 500);
    }

    return jsonOk(c, { text });
  } catch (error: any) {
    console.error('Planner voice transcribe error:', error);
    return jsonError(c, 'Failed to transcribe audio', 'TRANSCRIPTION_ERROR', 500);
  }
});
