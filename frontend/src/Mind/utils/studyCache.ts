import { createStore, del, get, set } from 'idb-keyval';
import type { StudyCanvasData, StudyPageData } from '../types';

const draftStore = createStore('lifesolver-study-drafts-v1', 'drafts');
const mediaStore = createStore('lifesolver-study-media-v1', 'media');

export const IDB_MEDIA_PREFIX = 'idb://';
export const CLOUD_CANVAS_MAX_BYTES = 900_000;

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
      const hasRefs = page.images.some((im) =>
        im.dataUrl?.startsWith(IDB_MEDIA_PREFIX),
      );
      if (!hasRefs) return page;

      const nextImages = await Promise.all(
        page.images.map(async (im) => {
          if (!im.dataUrl?.startsWith(IDB_MEDIA_PREFIX)) return im;
          const mediaId = im.dataUrl.slice(IDB_MEDIA_PREFIX.length);
          const resolved = await loadStudyMedia(mediaId);
          if (!resolved) {
            missingMediaCount += 1;
            return im;
          }
          return { ...im, dataUrl: resolved };
        }),
      );
      return { ...page, images: nextImages };
    }),
  );

  return { pages: hydratedPages, missingMediaCount };
}

/**
 * Keeps Cloudflare D1 payloads safely under row size limits by offloading
 * heavy base64 images to persistent device IndexedDB (`idb://`) when needed.
 */
export async function dehydrateCanvasForCloud(
  canvasData: StudyCanvasData,
  maxBytes = CLOUD_CANVAS_MAX_BYTES,
): Promise<{ payload: StudyCanvasData; slimmed: boolean }> {
  const serializedLen = JSON.stringify(canvasData).length;
  if (serializedLen <= maxBytes) {
    return { payload: canvasData, slimmed: false };
  }

  const nextPages = await Promise.all(
    canvasData.pages.map(async (page) => {
      const hasInlineData = page.images.some((im) =>
        im.dataUrl?.startsWith('data:'),
      );
      if (!hasInlineData) return page;

      const nextImages = await Promise.all(
        page.images.map(async (im) => {
          if (!im.dataUrl?.startsWith('data:')) return im;
          await saveStudyMedia(im.id, im.dataUrl);
          return {
            ...im,
            dataUrl: `${IDB_MEDIA_PREFIX}${im.id}`,
          };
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
    slimmed: true,
  };
}
