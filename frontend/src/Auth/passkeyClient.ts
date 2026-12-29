import { api } from '../_core/api';
import type { User, UserSettings, UserSubscription } from '../_core/AuthContext';

export interface PasskeySummary {
  id: string;
  deviceName: string;
  transports: string[];
  createdAt: string | null;
  lastUsedAt: string | null;
}

export interface PasskeyAuthResult {
  token: string;
  user: User;
  settings?: UserSettings | null;
  subscription?: UserSubscription | null;
}

interface RegisterOptionsResponse {
  challengeId: string;
  options: {
    challenge: string;
    rp: { id: string; name: string };
    user: { id: string; name: string; displayName: string };
    pubKeyCredParams: Array<{ type: 'public-key'; alg: number }>;
    timeout?: number;
    attestation?: AttestationConveyancePreference;
    authenticatorSelection?: AuthenticatorSelectionCriteria;
    excludeCredentials?: Array<{ type: 'public-key'; id: string; transports?: AuthenticatorTransport[] }>;
  };
}

interface LoginOptionsResponse {
  challengeId: string;
  options: {
    challenge: string;
    rpId: string;
    timeout?: number;
    userVerification?: UserVerificationRequirement;
    allowCredentials?: Array<{ type: 'public-key'; id: string; transports?: AuthenticatorTransport[] }>;
  };
}

const OFFLINE_MODE_KEY = 'ls_offline_mode';
const LOCAL_PASSKEY_HINT_KEY = 'ls_passkey_enrolled_hint';

function base64UrlToUint8Array(base64Url: string): Uint8Array {
  const padded = base64Url.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((base64Url.length + 3) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

function bufferToBase64Url(buffer: ArrayBuffer): string {
  const bytes = new Uint8Array(buffer);
  let binary = '';
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function toArrayBuffer(bytes: Uint8Array): ArrayBuffer {
  return bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
}

export function isPasskeySupported(): boolean {
  return (
    typeof window !== 'undefined' &&
    typeof window.PublicKeyCredential !== 'undefined' &&
    typeof navigator !== 'undefined' &&
    typeof navigator.credentials?.create === 'function' &&
    typeof navigator.credentials?.get === 'function'
  );
}

export async function isPlatformAuthenticatorAvailable(): Promise<boolean> {
  if (!isPasskeySupported()) return false;
  try {
    return await window.PublicKeyCredential.isUserVerifyingPlatformAuthenticatorAvailable();
  } catch {
    return false;
  }
}

export function detectDeviceLabel(): string {
  if (typeof navigator === 'undefined') return 'This device';
  const ua = navigator.userAgent;
  if (/iPhone/i.test(ua)) return 'iPhone Passkey (Face ID)';
  if (/iPad/i.test(ua)) return 'iPad Passkey';
  if (/Macintosh|Mac OS X/i.test(ua)) return 'Mac Passkey (Touch ID)';
  if (/Android/i.test(ua)) return 'Android Device Passkey';
  if (/Windows/i.test(ua)) return 'Windows Hello Passkey';
  return 'Device Passkey';
}

export function hasLocalPasskeyHint(): boolean {
  try {
    return localStorage.getItem(LOCAL_PASSKEY_HINT_KEY) === '1';
  } catch {
    return false;
  }
}

export function isOfflineLocalMode(): boolean {
  try {
    return localStorage.getItem(OFFLINE_MODE_KEY) === '1';
  } catch {
    return false;
  }
}

export function enableOfflineLocalMode(): void {
  try {
    localStorage.setItem(OFFLINE_MODE_KEY, '1');
  } catch {
    // Ignore storage errors in restricted browsing contexts
  }
}

export function disableOfflineLocalMode(): void {
  try {
    localStorage.removeItem(OFFLINE_MODE_KEY);
  } catch {
    // Ignore storage errors
  }
}

export async function registerDevicePasskey(deviceName?: string): Promise<PasskeySummary> {
  if (!isPasskeySupported()) {
    throw new Error('Passkeys are not supported in this browser.');
  }

  const { challengeId, options } = await api.post<RegisterOptionsResponse>(
    '/api/auth/passkey/register/options',
    {},
  );

  const publicKeyOptions: PublicKeyCredentialCreationOptions = {
    challenge: toArrayBuffer(base64UrlToUint8Array(options.challenge)),
    rp: options.rp,
    user: {
      id: toArrayBuffer(base64UrlToUint8Array(options.user.id)),
      name: options.user.name,
      displayName: options.user.displayName,
    },
    pubKeyCredParams: options.pubKeyCredParams,
    timeout: options.timeout ?? 60_000,
    attestation: options.attestation ?? 'none',
    authenticatorSelection: options.authenticatorSelection ?? {
      authenticatorAttachment: 'platform',
      residentKey: 'preferred',
      userVerification: 'preferred',
    },
    excludeCredentials: options.excludeCredentials?.map((cred) => ({
      type: cred.type,
      id: toArrayBuffer(base64UrlToUint8Array(cred.id)),
      ...(cred.transports ? { transports: cred.transports } : {}),
    })),
  };

  let credential: Credential | null;
  try {
    credential = await navigator.credentials.create({ publicKey: publicKeyOptions });
  } catch (err: any) {
    if (err?.name === 'NotAllowedError' || err?.name === 'AbortError') {
      throw new Error('Passkey setup was cancelled.');
    }
    throw new Error(err?.message || 'Unable to create a device passkey.');
  }

  if (!credential || !(credential instanceof PublicKeyCredential)) {
    throw new Error('No passkey credential was returned by the device.');
  }

  const response = credential.response as AuthenticatorAttestationResponse;
  const spkiBuffer = typeof response.getPublicKey === 'function' ? response.getPublicKey() : null;
  if (!spkiBuffer) {
    throw new Error(
      'This browser does not expose SPKI public keys yet (getPublicKey). Try Chrome, Edge, or Safari.',
    );
  }

  const authDataBuffer =
    typeof response.getAuthenticatorData === 'function'
      ? response.getAuthenticatorData()
      : null;

  if (!authDataBuffer) {
    throw new Error('This browser does not expose authenticator data for passkey verification.');
  }

  const publicKeyAlgorithm =
    typeof response.getPublicKeyAlgorithm === 'function'
      ? response.getPublicKeyAlgorithm()
      : undefined;

  const transports =
    typeof response.getTransports === 'function' ? response.getTransports() : undefined;

  const verifyResult = await api.post<{ passkey: PasskeySummary }>(
    '/api/auth/passkey/register/verify',
    {
      challengeId,
      credentialId: bufferToBase64Url(credential.rawId),
      clientDataJSON: bufferToBase64Url(response.clientDataJSON),
      authenticatorData: bufferToBase64Url(authDataBuffer),
      publicKey: bufferToBase64Url(spkiBuffer),
      publicKeyAlgorithm,
      transports,
      deviceName: (deviceName || detectDeviceLabel()).slice(0, 80),
    },
  );

  try {
    localStorage.setItem(LOCAL_PASSKEY_HINT_KEY, '1');
  } catch {
    // Ignore storage quota errors
  }

  return verifyResult.passkey;
}

export async function authenticateWithPasskey(email?: string): Promise<PasskeyAuthResult> {
  if (!isPasskeySupported()) {
    throw new Error('Passkeys are not supported in this browser.');
  }

  const { challengeId, options } = await api.post<LoginOptionsResponse>(
    '/api/auth/passkey/login/options',
    email?.trim() ? { email: email.trim().toLowerCase() } : {},
  );

  const publicKeyOptions: PublicKeyCredentialRequestOptions = {
    challenge: toArrayBuffer(base64UrlToUint8Array(options.challenge)),
    rpId: options.rpId,
    timeout: options.timeout ?? 60_000,
    userVerification: options.userVerification ?? 'preferred',
    ...(options.allowCredentials?.length
      ? {
          allowCredentials: options.allowCredentials.map((cred) => ({
            type: cred.type,
            id: toArrayBuffer(base64UrlToUint8Array(cred.id)),
            ...(cred.transports ? { transports: cred.transports } : {}),
          })),
        }
      : {}),
  };

  let credential: Credential | null;
  try {
    credential = await navigator.credentials.get({ publicKey: publicKeyOptions });
  } catch (err: any) {
    if (err?.name === 'NotAllowedError' || err?.name === 'AbortError') {
      throw new Error('Passkey sign-in was cancelled.');
    }
    throw new Error(err?.message || 'Unable to verify passkey on this device.');
  }

  if (!credential || !(credential instanceof PublicKeyCredential)) {
    throw new Error('No passkey assertion was returned.');
  }

  const response = credential.response as AuthenticatorAssertionResponse;
  const authResult = await api.post<PasskeyAuthResult>('/api/auth/passkey/login/verify', {
    challengeId,
    credentialId: bufferToBase64Url(credential.rawId),
    clientDataJSON: bufferToBase64Url(response.clientDataJSON),
    authenticatorData: bufferToBase64Url(response.authenticatorData),
    signature: bufferToBase64Url(response.signature),
  });

  disableOfflineLocalMode();
  return authResult;
}

export async function listPasskeys(): Promise<PasskeySummary[]> {
  const res = await api.get<{ passkeys: PasskeySummary[] }>('/api/auth/passkey');
  return res.passkeys || [];
}

export async function deletePasskey(id: string): Promise<void> {
  await api.delete(`/api/auth/passkey/${encodeURIComponent(id)}`);
}
