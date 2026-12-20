import { jsPDF } from 'jspdf';
import { api } from '../../_core/api';

export interface ShareLinkResult {
  id: string;
  noteId: string;
  token: string;
  permission: 'view';
  expiresAt: string;
  shareUrl: string;
}

export interface PdfPageInput {
  title?: string;
  dataUrl: string;
  width?: number;
  height?: number;
}

/**
 * Creates a public expiring read-only share link for a Mind note.
 */
export async function createShareLink(
  noteId: string,
  expiresInDays = 7
): Promise<ShareLinkResult> {
  return api.post<ShareLinkResult>(`/api/mind/notes/${encodeURIComponent(noteId)}/share`, {
    expiresInDays,
  });
}

/**
 * Opens the native OS/browser share sheet when available, falling back to clipboard copy.
 */
export async function shareNoteWithSystemSheet(params: {
  title: string;
  text?: string;
  url: string;
}): Promise<'shared' | 'copied' | 'cancelled'> {
  if (typeof navigator !== 'undefined' && typeof navigator.share === 'function') {
    try {
      await navigator.share({
        title: params.title,
        text: params.text || params.title,
        url: params.url,
      });
      return 'shared';
    } catch (err) {
      if (err instanceof DOMException && err.name === 'AbortError') {
        return 'cancelled';
      }
      // Fall through to clipboard copy
    }
  }

  if (typeof navigator !== 'undefined' && navigator.clipboard?.writeText) {
    await navigator.clipboard.writeText(params.url);
    return 'copied';
  }

  return 'cancelled';
}

/**
 * Exports one or more rendered canvas page data URLs into a downloadable PDF using jsPDF.
 */
export async function exportPagesToPdf(
  pages: PdfPageInput[],
  filename = 'LifeSolver-Study-Note.pdf'
): Promise<void> {
  if (!pages.length) {
    throw new Error('No pages provided for PDF export.');
  }

  const safeFilename = filename.toLowerCase().endsWith('.pdf') ? filename : `${filename}.pdf`;
  const pdf = new jsPDF({ orientation: 'portrait', unit: 'pt', format: 'a4' });
  const pageWidth = pdf.internal.pageSize.getWidth();
  const pageHeight = pdf.internal.pageSize.getHeight();
  const margin = 24;

  pages.forEach((page, index) => {
    if (index > 0) {
      pdf.addPage();
    }

    let topOffset = margin;
    if (page.title) {
      pdf.setFontSize(11);
      pdf.setTextColor(60, 60, 60);
      pdf.text(page.title, margin, margin + 10);
      topOffset = margin + 22;
    }

    const availW = pageWidth - margin * 2;
    const availH = pageHeight - topOffset - margin;

    let drawW = availW;
    let drawH = availH;
    if (page.width && page.height && page.width > 0 && page.height > 0) {
      const ratio = Math.min(availW / page.width, availH / page.height);
      drawW = page.width * ratio;
      drawH = page.height * ratio;
    }

    const x = margin + (availW - drawW) / 2;
    const format = page.dataUrl.startsWith('data:image/jpeg') ? 'JPEG' : 'PNG';
    pdf.addImage(page.dataUrl, format, x, topOffset, drawW, drawH);
  });

  pdf.save(safeFilename);
}
