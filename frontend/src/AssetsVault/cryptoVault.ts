/**
 * Zero-Knowledge Client-Side Encryption for LifeSolver Vault.
 * Uses native Web Crypto API (PBKDF2 SHA-256 + AES-GCM 256-bit).
 * Passphrases never leave the browser and are never stored in D1/KV/localStorage.
 */

function toHex(bytes: Uint8Array): string {
  return Array.from(bytes)
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

function fromHex(hex: string): Uint8Array {
  const clean = hex.trim();
  const out = new Uint8Array(clean.length / 2);
  for (let i = 0; i < out.length; i++) {
    out[i] = parseInt(clean.slice(i * 2, i * 2 + 2), 16);
  }
  return out;
}

async function deriveKey(passphrase: string, salt: Uint8Array): Promise<CryptoKey> {
  const enc = new TextEncoder();
  const keyMaterial = await crypto.subtle.importKey(
    'raw',
    enc.encode(passphrase),
    'PBKDF2',
    false,
    ['deriveKey']
  );
  return crypto.subtle.deriveKey(
    {
      name: 'PBKDF2',
      salt: salt as BufferSource,
      iterations: 100_000,
      hash: 'SHA-256'
    },
    keyMaterial,
    { name: 'AES-GCM', length: 256 },
    false,
    ['encrypt', 'decrypt']
  );
}

export async function sha256Hex(buffer: ArrayBuffer): Promise<string> {
  const digest = await crypto.subtle.digest('SHA-256', buffer);
  return toHex(new Uint8Array(digest));
}

export async function encryptFileForVault(
  file: File,
  passphrase: string
): Promise<{ blob: Blob; ivHex: string; checksumSha256: string }> {
  const plainBuffer = await file.arrayBuffer();
  const checksumSha256 = await sha256Hex(plainBuffer);

  const salt = crypto.getRandomValues(new Uint8Array(16));
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const key = await deriveKey(passphrase, salt);

  const cipherBuffer = await crypto.subtle.encrypt(
    { name: 'AES-GCM', iv: iv as BufferSource },
    key,
    plainBuffer
  );

  // Prefix salt (16 bytes) + ciphertext
  const combined = new Uint8Array(16 + cipherBuffer.byteLength);
  combined.set(salt, 0);
  combined.set(new Uint8Array(cipherBuffer), 16);

  return {
    blob: new Blob([combined], { type: 'application/octet-stream' }),
    ivHex: toHex(iv),
    checksumSha256
  };
}

export async function decryptVaultBlob(
  encryptedBuffer: ArrayBuffer,
  ivHex: string,
  passphrase: string,
  mimeType: string
): Promise<Blob> {
  const combined = new Uint8Array(encryptedBuffer);
  if (combined.byteLength <= 16) {
    throw new Error('Encrypted payload is truncated or invalid.');
  }
  const salt = combined.slice(0, 16);
  const ciphertext = combined.slice(16);
  const iv = fromHex(ivHex);
  const key = await deriveKey(passphrase, salt);

  try {
    const plainBuffer = await crypto.subtle.decrypt(
      { name: 'AES-GCM', iv: iv as BufferSource },
      key,
      ciphertext as BufferSource
    );
    return new Blob([plainBuffer], { type: mimeType || 'application/octet-stream' });
  } catch {
    throw new Error('Incorrect passphrase or corrupted encrypted file.');
  }
}

export function formatBytes(bytes: number): string {
  if (!bytes || bytes <= 0) return '0 B';
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
}
