import React, { useEffect, useState } from 'react';
import { Fingerprint, HardDrive, Plus, Trash2, ShieldCheck, AlertCircle, CheckCircle2 } from 'lucide-react';
import { cx } from '@/utils/cx';
import { useAuth } from '../_core/AuthContext';
import {
  authenticateWithPasskey,
  deletePasskey,
  detectDeviceLabel,
  enableOfflineLocalMode,
  isPasskeySupported,
  isPlatformAuthenticatorAvailable,
  listPasskeys,
  registerDevicePasskey,
  type PasskeySummary,
} from './passkeyClient';

interface PasskeyUnlockRowProps {
  email?: string;
  disabled?: boolean;
  onSuccess?: () => void;
  onOfflineContinue?: () => void;
  onError?: (message: string) => void;
  showOfflineButton?: boolean;
  className?: string;
}

/**
 * Compact companion actions under GoogleAuthButton:
 *  - "Unlock with Passkey" (WebAuthn platform authenticator)
 *  - Optional "Continue Offline / Local Mode" entry when backend is unreachable
 */
export const PasskeyUnlockRow: React.FC<PasskeyUnlockRowProps> = ({
  email,
  disabled = false,
  onSuccess,
  onOfflineContinue,
  onError,
  showOfflineButton = true,
  className,
}) => {
  const { login } = useAuth();
  const [supported, setSupported] = useState(false);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    let active = true;
    isPlatformAuthenticatorAvailable()
      .then((available) => {
        if (active) setSupported(available || isPasskeySupported());
      })
      .catch(() => {
        if (active) setSupported(isPasskeySupported());
      });
    return () => {
      active = false;
    };
  }, []);

  const handlePasskeySignIn = async () => {
    setLoading(true);
    try {
      const result = await authenticateWithPasskey(email);
      if (result.settings) {
        try {
          localStorage.setItem('ls_settings', JSON.stringify(result.settings));
        } catch {
          // Ignore storage error
        }
      }
      if (result.subscription) {
        try {
          localStorage.setItem('ls_subscription', JSON.stringify(result.subscription));
        } catch {
          // Ignore storage error
        }
      }
      login(result.token, result.user);
      onSuccess?.();
    } catch (err: any) {
      const msg = err?.message || 'Passkey unlock failed. Use Google or password instead.';
      onError?.(msg);
    } finally {
      setLoading(false);
    }
  };

  const handleOffline = () => {
    enableOfflineLocalMode();
    if (onOfflineContinue) {
      onOfflineContinue();
    } else if (typeof window !== 'undefined') {
      window.location.href = '/mind';
    }
  };

  if (!supported && !showOfflineButton) return null;

  return (
    <div className={cx('space-y-2', className)}>
      {supported && (
        <button
          type="button"
          onClick={handlePasskeySignIn}
          disabled={disabled || loading}
          className={cx(
            'w-full h-10.5 px-4 rounded-full button-press-motion',
            'border border-accent-500/35 bg-accent-500/8 hover:bg-accent-500/14',
            'text-body-2-semibold text-accent-700 dark:text-accent-300',
            'flex items-center justify-center gap-2 transition-colors duration-150',
            'outline-none focus-visible:ring-2 focus-visible:ring-offset-2 focus-visible:ring-border-focus-ring',
            'disabled:opacity-60 disabled:cursor-not-allowed cursor-pointer',
          )}
        >
          {loading ? (
            <span className="size-4 border-2 border-accent-500/30 border-t-accent-500 rounded-full animate-spin" />
          ) : (
            <Fingerprint className="size-4 shrink-0" strokeWidth={2} />
          )}
          <span>Unlock with Passkey</span>
        </button>
      )}

      {showOfflineButton && (
        <button
          type="button"
          onClick={handleOffline}
          disabled={disabled || loading}
          className={cx(
            'w-full h-9.5 px-4 rounded-full',
            'border border-separator-border bg-background-secondary-default/60 hover:bg-background-secondary-default',
            'text-caption-1-semibold text-text-secondary hover:text-text-primary',
            'flex items-center justify-center gap-2 transition-colors duration-150',
            'outline-none focus-visible:ring-2 focus-visible:ring-offset-2 focus-visible:ring-border-focus-ring',
            'disabled:opacity-60 disabled:cursor-not-allowed cursor-pointer',
          )}
        >
          <HardDrive className="size-3.5 shrink-0 text-emerald-500" strokeWidth={2} />
          <span>Continue Offline · Local Mode</span>
        </button>
      )}
    </div>
  );
};

/**
 * Signed-in device passkey management card ("Set up Hard Passkey").
 * Lets users register Face ID / Touch ID / Windows Hello after Google or email login.
 */
export const PasskeyManagerCard: React.FC<{ className?: string }> = ({ className }) => {
  const [supported, setSupported] = useState(false);
  const [passkeys, setPasskeys] = useState<PasskeySummary[]>([]);
  const [loading, setLoading] = useState(false);
  const [registering, setRegistering] = useState(false);
  const [status, setStatus] = useState<{ tone: 'success' | 'error'; message: string } | null>(null);

  const load = async () => {
    setLoading(true);
    try {
      const items = await listPasskeys();
      setPasskeys(items);
    } catch {
      // Backend might be offline or migration not yet run — fail quietly
      setPasskeys([]);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    setSupported(isPasskeySupported());
    void load();
  }, []);

  const handleRegister = async () => {
    setStatus(null);
    setRegistering(true);
    try {
      const created = await registerDevicePasskey(detectDeviceLabel());
      setPasskeys((prev) => [created, ...prev]);
      setStatus({
        tone: 'success',
        message: 'Hard Passkey enabled! You can unlock with this device next time.',
      });
    } catch (err: any) {
      setStatus({
        tone: 'error',
        message: err?.message || 'Could not register passkey on this device.',
      });
    } finally {
      setRegistering(false);
    }
  };

  const handleDelete = async (id: string) => {
    setStatus(null);
    try {
      await deletePasskey(id);
      setPasskeys((prev) => prev.filter((p) => p.id !== id));
    } catch (err: any) {
      setStatus({
        tone: 'error',
        message: err?.message || 'Failed to remove passkey.',
      });
    }
  };

  return (
    <div
      className={cx(
        'rounded-2xl border border-separator-border bg-background-tertiary-default/55 p-4 space-y-3',
        className,
      )}
    >
      <div className="flex items-start justify-between gap-3">
        <div className="flex items-start gap-2.5 min-w-0">
          <span className="size-8 rounded-xl bg-accent-500/12 border border-accent-500/25 flex items-center justify-center shrink-0 text-accent-500">
            <ShieldCheck className="size-4" strokeWidth={2} />
          </span>
          <div className="min-w-0">
            <div className="text-body-2-semibold text-text-primary">Hard Passkey</div>
            <div className="text-caption-1-regular text-text-secondary">
              Use Face ID, Touch ID, or Windows Hello to unlock without re-entering passwords.
            </div>
          </div>
        </div>
      </div>

      {status && (
        <div
          role={status.tone === 'error' ? 'alert' : 'status'}
          className={cx(
            'flex items-center gap-2 rounded-xl px-3 py-2 text-caption-1-medium border',
            status.tone === 'error'
              ? 'bg-notification-error-background/50 border-rose-500/30 text-text-primary'
              : 'bg-emerald-500/10 border-emerald-500/30 text-text-primary',
          )}
        >
          {status.tone === 'error' ? (
            <AlertCircle className="size-3.5 text-rose-500 shrink-0" />
          ) : (
            <CheckCircle2 className="size-3.5 text-emerald-500 shrink-0" />
          )}
          <span>{status.message}</span>
        </div>
      )}

      {supported ? (
        <button
          type="button"
          onClick={handleRegister}
          disabled={registering}
          className={cx(
            'w-full h-9.5 px-3.5 rounded-full border border-accent-500/40',
            'bg-accent-500/10 hover:bg-accent-500/18 text-accent-700 dark:text-accent-300',
            'text-caption-1-semibold flex items-center justify-center gap-1.5 transition-colors cursor-pointer',
            'disabled:opacity-60 disabled:cursor-not-allowed',
          )}
        >
          {registering ? (
            <span className="size-3.5 border-2 border-accent-500/30 border-t-accent-500 rounded-full animate-spin" />
          ) : (
            <Plus className="size-3.5" strokeWidth={2.5} />
          )}
          <span>{passkeys.length > 0 ? 'Add another device passkey' : 'Set up Hard Passkey on this device'}</span>
        </button>
      ) : (
        <p className="text-caption-1-regular text-text-tertiary">
          Your current browser doesn&apos;t support WebAuthn passkeys. Try Chrome, Edge, or Safari.
        </p>
      )}

      {loading ? (
        <div className="text-caption-2-regular text-text-tertiary">Checking registered devices...</div>
      ) : passkeys.length > 0 ? (
        <ul className="space-y-1.5 pt-1">
          {passkeys.map((pk) => (
            <li
              key={pk.id}
              className="flex items-center justify-between gap-2 rounded-xl bg-background-primary-default/70 border border-separator-border/70 px-3 py-2"
            >
              <div className="flex items-center gap-2 min-w-0">
                <Fingerprint className="size-3.5 text-accent-500 shrink-0" />
                <div className="min-w-0">
                  <div className="text-caption-1-semibold text-text-primary truncate">{pk.deviceName}</div>
                  <div className="text-[11px] text-text-tertiary">
                    {pk.lastUsedAt
                      ? `Last used ${new Date(pk.lastUsedAt).toLocaleDateString()}`
                      : 'Registered · ready to use'}
                  </div>
                </div>
              </div>
              <button
                type="button"
                onClick={() => handleDelete(pk.id)}
                className="p-1.5 rounded-lg text-text-tertiary hover:text-rose-500 hover:bg-rose-500/10 transition-colors cursor-pointer"
                aria-label={`Remove ${pk.deviceName}`}
              >
                <Trash2 className="size-3.5" />
              </button>
            </li>
          ))}
        </ul>
      ) : null}
    </div>
  );
};
