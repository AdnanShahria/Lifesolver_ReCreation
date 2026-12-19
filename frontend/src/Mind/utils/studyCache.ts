import { createStore, del, get, set } from 'idb-keyval';
import type { StudyCanvasData, StudyPageData } from '../types';

const draftStore = createStore('lifesolver-study-drafts-v1', 'drafts');
const mediaStore = createStore('lifesolver-study-media-v1', 'media');

export const IDB_MEDIA_PREFIX = 'idb://';
export const LOCAL_MEDIA_PREFIX = 'local://';
export const CLOUD_CANVAS_MAX_BYTES = 900_000;

function readImageUri(im: { dataUrl?: string; src?: string }): string {
  return (im.dataUrl || im.src || '').trim();
}

export interface StudyDraftSnapshot {
  noteId: string | null;
  title: string;
  studySubject: string;
  isImportant: boolean;
  markedSnippet: string;
  activePageIndex: number;
  darkPaper: boolean;
  darkBackdrop: boolean;
  sourcePdfName?: string;
  sourcePdfUrl?: string;
  sourcePdfPageCount?: number;
  pages: StudyPageData[];
  savedAt: number;
  pendingCloudSync: boolean;
}

export async function requestPersistentStorage(): Promise<boolean> {
  try {
    if (typeof navigator === 'undefined' || !navigator.storage?.persist) {
      return false;
    }
    const already = await navigator.storage.persisted?.();
    if (already) return true;
    return await navigator.storage.persist();
  } catch {
    return false;
  }
}

export function getDraftKey(
  ownerId: string | null | undefined,
  noteId: string | null,
): string {
  return `${ownerId || 'guest'}::${noteId || 'new'}`;
}

export async function saveStudyDraft(
  ownerId: string | null | undefined,
  noteId: string | null,
  draft: StudyDraftSnapshot,
): Promise<void> {
  try {
    await set(getDraftKey(ownerId, noteId), draft, draftStore);
  } catch {
    // Ignore storage errors (e.g. private browsing quota blocks)
  }
}

export async function loadStudyDraft(
  ownerId: string | null | undefined,
  noteId: string | null,
): Promise<StudyDraftSnapshot | null> {
  try {
    const found = await get<StudyDraftSnapshot>(
      getDraftKey(ownerId, noteId),
      draftStore,
    );
    return found ?? null;
  } catch {
    return null;
  }
}

export async function clearStudyDraft(
  ownerId: string | null | undefined,
  noteId: string | null,
): Promise<void> {
  try {
    await del(getDraftKey(ownerId, noteId), draftStore);
  } catch {
    // Ignore storage errors
  }
}

export async function saveStudyMedia(
  mediaId: string,
  dataUrl: string,
): Promise<void> {
  try {
    await set(mediaId, dataUrl, mediaStore);
  } catch {
    // Ignore storage errors
  }
}

export async function loadStudyMedia(mediaId: string): Promise<string | null> {
  try {
    const val = await get<string>(mediaId, mediaStore);
    return val ?? null;
  } catch {
    return null;
  }
}

export async function hydrateCanvasPages(pages: StudyPageData[]): Promise<{
  pages: StudyPageData[];
  missingMediaCount: number;
}> {
  let missingMediaCount = 0;
  const hydratedPages = await Promise.all(
    pages.map(async (page) => {
      const hasRefs = page.images.some((im) => {
        const uri = readImageUri(im);
        return uri.startsWith(IDB_MEDIA_PREFIX) || (!im.dataUrl && Boolean(im.src));
      });
      if (!hasRefs) return page;

      const nextImages = await Promise.all(
        page.images.map(async (im) => {
          const uri = readImageUri(im);
          if (uri.startsWith(IDB_MEDIA_PREFIX)) {
            const mediaId = uri.slice(IDB_MEDIA_PREFIX.length);
            const resolved = await loadStudyMedia(mediaId);
            if (!resolved) {
              missingMediaCount += 1;
              return im;
            }
            return { ...im, dataUrl: resolved, src: resolved };
          }
          if (!im.dataUrl && uri) {
            return { ...im, dataUrl: uri, src: uri };
          }
          return im;
        }),
      );
      return { ...page, images: nextImages };
    }),
  );

  return { pages: hydratedPages, missingMediaCount };
}

/**
 * Keeps Cloudflare D1 payloads safely under row size limits by uploading inline
 * base64 images to R2 cloud storage when available and falling back to device IndexedDB (`idb://`).
 */
export async function dehydrateCanvasForCloud(
  canvasData: StudyCanvasData,
  optionsOrMaxBytes?:
    | number
    | {
        maxBytes?: number;
        alwaysUploadInlineMedia?: boolean;
        uploadImage?: (dataUrl: string, id: string) => Promise<string | null>;
      },
): Promise<{ payload: StudyCanvasData; slimmed: boolean }> {
  const opts =
    typeof optionsOrMaxBytes === 'number'
      ? { maxBytes: optionsOrMaxBytes }
      : (optionsOrMaxBytes ?? {});
  const maxBytes = opts.maxBytes ?? CLOUD_CANVAS_MAX_BYTES;
  const alwaysUpload = Boolean(opts.alwaysUploadInlineMedia && opts.uploadImage);
  const serializedLen = JSON.stringify(canvasData).length;
  if (serializedLen <= maxBytes && !alwaysUpload) {
    return { payload: canvasData, slimmed: false };
  }

  let didSlim = false;
  const nextPages = await Promise.all(
    canvasData.pages.map(async (page) => {
      const hasInlineData = page.images.some((im) =>
        readImageUri(im).startsWith('data:'),
      );
      if (!hasInlineData) return page;

      const nextImages = await Promise.all(
        page.images.map(async (im) => {
          const uri = readImageUri(im);
          if (!uri.startsWith('data:')) return im;
          await saveStudyMedia(im.id, uri);
          if (opts.uploadImage) {
            try {
              const remoteUrl = await opts.uploadImage(uri, im.id);
              if (
                remoteUrl &&
                (remoteUrl.startsWith('https://') ||
                  remoteUrl.startsWith('http://') ||
                  remoteUrl.startsWith('/cdn/'))
              ) {
                didSlim = true;
                return { ...im, dataUrl: remoteUrl, src: remoteUrl };
              }
            } catch {
              // Fallback below if offline or upload failed
            }
          }
          if (serializedLen > maxBytes) {
            didSlim = true;
            return {
              ...im,
              dataUrl: `${IDB_MEDIA_PREFIX}${im.id}`,
              src: `${IDB_MEDIA_PREFIX}${im.id}`,
            };
          }
          return { ...im, dataUrl: uri, src: uri };
        }),
      );
      return { ...page, images: nextImages };
    }),
  );

  return {
    payload: {
      ...canvasData,
      pages: nextPages,
    },
    slimmed: didSlim,
  };
}
