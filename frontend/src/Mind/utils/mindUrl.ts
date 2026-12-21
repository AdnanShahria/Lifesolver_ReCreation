import type { NoteFolder, NoteItem } from '../types';

export function slugifyMindSegment(raw: string): string {
  const cleaned = raw
    .trim()
    .toLowerCase()
    .replace(/\.pdf$/i, '')
    .replace(/[^a-z0-9\u0980-\u09ff]+/g, '-')
    .replace(/^-+|-+$/g, '');
  return cleaned || 'item';
}

export function getFolderChain(
  folders: NoteFolder[],
  folderId: string | null | undefined,
): NoteFolder[] {
  if (!folderId) return [];
  const byId = new Map<string, NoteFolder>(folders.map((f) => [f.id, f]));
  const chain: NoteFolder[] = [];
  const seen = new Set<string>();
  let curr = byId.get(folderId) ?? null;
  while (curr && !seen.has(curr.id)) {
    seen.add(curr.id);
    chain.unshift(curr);
    curr = curr.parentFolderId ? byId.get(curr.parentFolderId) ?? null : null;
  }
  return chain;
}

function isPdfNote(note: NoteItem): boolean {
  const title = (note.title || '').toLowerCase();
  if (title.endsWith('.pdf')) return true;
  const cd = note.canvasData as Record<string, unknown> | null | undefined;
  if (!cd) return false;
  if (typeof cd.pdfUrl === 'string' && cd.pdfUrl.trim()) return true;
  if (Array.isArray(cd.pages) && cd.pages.some((p: any) => Boolean(p?.pdfPageNumber))) {
    return true;
  }
  return false;
}

/**
 * Builds hierarchical URL path:
 * - Folder only: `/mind/<folder>/<subfolder>`
 * - Note / PDF: `/mind/<folder>/<subfolder>/<file-slug>.pdf` (or `<file-slug>`)
 */
export function buildMindPath(
  folders: NoteFolder[],
  folderId: string | null | undefined,
  note?: NoteItem | null,
): string {
  const chain = getFolderChain(folders, note?.folderId ?? folderId);
  const segments = chain.map((f) => encodeURIComponent(slugifyMindSegment(f.name)));
  if (note) {
    const base = slugifyMindSegment(note.title || 'untitled');
    const leaf = isPdfNote(note) ? `${base}.pdf` : base;
    segments.push(encodeURIComponent(leaf));
  }
  return segments.length > 0 ? `/mind/${segments.join('/')}` : '/mind';
}

/**
 * Matches a `/mind/*` pathname against ONLY the signed-in user's own folders & notes.
 * If another user copies a link they do not own, returns `{ folder: null, note: null }`.
 */
export function resolveMindPath(
  pathname: string,
  folders: NoteFolder[],
  notes: NoteItem[],
): { folder: NoteFolder | null; note: NoteItem | null } {
  const stripped = pathname.replace(/^\/mind\/?/i, '').replace(/\/+$/g, '');
  if (!stripped) return { folder: null, note: null };

  const parts = stripped
    .split('/')
    .map((p) => {
      try {
        return decodeURIComponent(p);
      } catch {
        return p;
      }
    })
    .filter(Boolean);

  if (parts.length === 0) return { folder: null, note: null };

  const lastSeg = parts[parts.length - 1];
  const lastSlug = slugifyMindSegment(lastSeg);

  // Try matching exact full path for a note first
  for (const n of notes) {
    const expected = buildMindPath(folders, n.folderId, n);
    if (expected.toLowerCase() === `/mind/${parts.map(encodeURIComponent).join('/')}`.toLowerCase()) {
      const f = n.folderId ? folders.find((fl) => fl.id === n.folderId) ?? null : null;
      return { folder: f, note: n };
    }
  }

  // Fallback: match folder chain
  const folderOnly = folders.find(
    (f) => slugifyMindSegment(f.name) === slugifyMindSegment(parts[parts.length - 1]),
  );
  if (folderOnly) return { folder: folderOnly, note: null };

  // Fallback: match note slug within the user's own notes
  const noteMatch = notes.find((n) => slugifyMindSegment(n.title || '') === lastSlug);
  if (noteMatch) {
    const f = noteMatch.folderId ? folders.find((fl) => fl.id === noteMatch.folderId) ?? null : null;
    return { folder: f, note: noteMatch };
  }

  return { folder: null, note: null };
}
