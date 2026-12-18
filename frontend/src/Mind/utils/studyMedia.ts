export const MAX_IMAGE_UPLOAD_BYTES = 10 * 1024 * 1024;
export const MAX_PDF_UPLOAD_BYTES = 20 * 1024 * 1024;

let cachedWebpSupport: boolean | null = null;

export function supportsWebpEncoding(): boolean {
  if (cachedWebpSupport !== null) return cachedWebpSupport;
  if (typeof document === 'undefined') {
    cachedWebpSupport = false;
    return false;
  }
  try {
    const probe = document.createElement('canvas');
    probe.width = 1;
    probe.height = 1;
    cachedWebpSupport = probe.toDataURL('image/webp').startsWith('data:image/webp');
  } catch {
    cachedWebpSupport = false;
  }
  return cachedWebpSupport;
}

export function formatBytes(bytes: number): string {
  if (!Number.isFinite(bytes) || bytes <= 0) return '0 B';
  if (bytes < 1024) return `${bytes} B`;
  const kb = bytes / 1024;
  if (kb < 1024) return `${Math.round(kb)} KB`;
  const mb = kb / 1024;
  return `${mb.toFixed(1)} MB`;
}

export function estimateDataUrlBytes(dataUrl: string): number {
  const commaIdx = dataUrl.indexOf(',');
  if (commaIdx === -1) return dataUrl.length;
  return Math.floor((dataUrl.length - commaIdx - 1) * 0.75);
}

/**
 * Encodes a canvas into WebP (or JPEG fallback) with high visual clarity while
 * keeping each rasterized page/image within a tight byte budget.
 */
export function compressCanvasToOptimalDataUrl(
  canvas: HTMLCanvasElement,
  options?: {
    maxBytes?: number;
    initialQuality?: number;
    minQuality?: number;
  },
): string {
  const mime = supportsWebpEncoding() ? 'image/webp' : 'image/jpeg';
  const maxBytes = options?.maxBytes ?? 420_000;
  let quality = options?.initialQuality ?? 0.9;
  const minQuality = options?.minQuality ?? 0.78;

  let dataUrl = canvas.toDataURL(mime, quality);
  while (
    estimateDataUrlBytes(dataUrl) > maxBytes &&
    quality > minQuality + 0.001
  ) {
    quality = Math.max(minQuality, Number((quality - 0.04).toFixed(2)));
    dataUrl = canvas.toDataURL(mime, quality);
  }
  return dataUrl;
}

export async function compressImageFile(
  file: File,
  options?: {
    maxDimension?: number;
    maxBytes?: number;
  },
): Promise<{
  dataUrl: string;
  width: number;
  height: number;
  originalBytes: number;
  finalBytes: number;
}> {
  if (!file.type.startsWith('image/')) {
    throw new Error('Only image files are supported');
  }
  if (file.type === 'image/svg+xml') {
    throw new Error('SVG images are blocked for security; use PNG, JPEG, or WebP');
  }
  if (file.size > MAX_IMAGE_UPLOAD_BYTES) {
    throw new Error('Image must be 10MB or smaller');
  }

  const rawDataUrl = await new Promise<string>((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result || ''));
    reader.onerror = () => reject(new Error('Failed to read image file'));
    reader.readAsDataURL(file);
  });

  if (!rawDataUrl) {
    throw new Error('Empty image file');
  }

  const img = await new Promise<HTMLImageElement>((resolve, reject) => {
    const el = new Image();
    el.onload = () => resolve(el);
    el.onerror = () => reject(new Error('Invalid or corrupted image file'));
    el.src = rawDataUrl;
  });

  const maxDimension = options?.maxDimension ?? 1920;
  const maxBytes = options?.maxBytes ?? 550_000;
  const scale = Math.min(
    maxDimension / Math.max(1, img.width),
    maxDimension / Math.max(1, img.height),
    1,
  );
  const targetW = Math.max(1, Math.round(img.width * scale));
  const targetH = Math.max(1, Math.round(img.height * scale));
  const wasResized = targetW < img.width || targetH < img.height;

  const offscreen = document.createElement('canvas');
  offscreen.width = targetW;
  offscreen.height = targetH;
  const ctx = offscreen.getContext('2d');
  if (!ctx) {
    return {
      dataUrl: rawDataUrl,
      width: img.width,
      height: img.height,
      originalBytes: file.size,
      finalBytes: estimateDataUrlBytes(rawDataUrl),
    };
  }

  ctx.drawImage(img, 0, 0, targetW, targetH);
  const compressedUrl = compressCanvasToOptimalDataUrl(offscreen, {
    maxBytes,
    initialQuality: 0.92,
    minQuality: 0.8,
  });
  const compressedBytes = estimateDataUrlBytes(compressedUrl);

  if (
    !wasResized &&
    file.type !== 'image/png' &&
    file.size <= compressedBytes &&
    file.size <= maxBytes
  ) {
    return {
      dataUrl: rawDataUrl,
      width: img.width,
      height: img.height,
      originalBytes: file.size,
      finalBytes: file.size,
    };
  }

  return {
    dataUrl: compressedUrl,
    width: targetW,
    height: targetH,
    originalBytes: file.size,
    finalBytes: compressedBytes,
  };
}
