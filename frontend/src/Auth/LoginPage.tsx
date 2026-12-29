import React, { useState } from 'react';
import { useAuth } from '../_core/AuthContext';
import { AuthShell, AuthField, AuthStatusAlert } from './AuthShell';
import { AuthCardHeader } from './AuthCardHeader';
import { GoogleAuthButton } from './GoogleAuthButton';
import { PasskeyUnlockRow } from './PasskeyCard';
import { Button } from '@/components/base/buttons/button';
import { LinkButton } from '@/components/base/buttons/link-button';
import { Divider } from '@/components/base/divider/divider';
import { Mail, Lock, ArrowRight, Eye, EyeOff, Check } from 'lucide-react';
import { cx } from '@/utils/cx';

interface LoginPageProps {
  onNavigateRegister?: () => void;
  onNavigateForgotPassword?: () => void;
  onSuccess?: () => void;
}

export const LoginPage: React.FC<LoginPageProps> = ({
  onNavigateRegister,
  onNavigateForgotPassword,
  onSuccess,
}) => {
  const { loginWithCredentials, startGoogleAuth } = useAuth();

  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [keepLoggedIn, setKeepLoggedIn] = useState(true);
  const [isLoading, setIsLoading] = useState(false);
  const [googleLoading, setGoogleLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const busy = isLoading || googleLoading;

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setIsLoading(true);

    try {
      await loginWithCredentials(email, password);
      onSuccess?.();
    } catch (err: any) {
      setError(err?.message || 'Invalid email or password');
    } finally {
      setIsLoading(false);
    }
  };

  const handleGoogleContinue = async () => {
    setError(null);
    setGoogleLoading(true);
    try {
      await startGoogleAuth('login');
    } catch (err: any) {
      setError(err?.message || 'Google authentication failed');
      setGoogleLoading(false);
    }
  };

  return (
    <AuthShell
      title="Sign in"
      subtitle="Personal workspace"
      useOfficialLogo
      footerLink={{
        text: 'New to LifeSolver?',
        actionText: 'Create an account',
        onClick: () => onNavigateRegister?.(),
      }}
    >
      {error && <AuthStatusAlert message={error} tone="error" />}

      <form onSubmit={handleSubmit} className="space-y-4">
        <AuthField
          label="Email address"
          type="email"
          inputMode="email"
          autoComplete="email"
          autoCapitalize="none"
          autoCorrect="off"
          required
          disabled={busy}
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          placeholder="you@example.com"
          leadingIcon={<Mail className="size-4.5" strokeWidth={1.75} />}
        />

        <AuthField
          label="Password"
          labelTrailing={
            <LinkButton
              type="button"
              size="xs"
              variant="primary"
              disabled={busy}
              onClick={() => onNavigateForgotPassword?.()}
            >
              Forgot password?
            </LinkButton>
          }
          type={showPassword ? 'text' : 'password'}
          autoComplete="current-password"
          required
          disabled={busy}
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          placeholder="Enter your password"
          leadingIcon={<Lock className="size-4.5" strokeWidth={1.75} />}
          trailingAddon={
            <button
              type="button"
              onClick={() => setShowPassword(!showPassword)}
              className="p-1.5 rounded-lg text-foreground-icon-tertiary hover:text-text-primary transition-colors focus:outline-none cursor-pointer"
              aria-label={showPassword ? 'Hide password' : 'Show password'}
            >
              {showPassword ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
            </button>
          }
        />

        <div className="flex items-center justify-between pt-0.5">
          <label
            onClick={() => !busy && setKeepLoggedIn(!keepLoggedIn)}
            className="flex items-center gap-2.5 cursor-pointer select-none text-caption-1-medium text-text-secondary"
          >
            <span
              className={cx(
                'size-4 rounded-md border flex items-center justify-center transition-colors duration-150',
                keepLoggedIn
                  ? 'bg-button-primary border-accent-500 text-text-white shadow-checkbox-selected'
                  : 'border-border-checkbox-default bg-background-tertiary-default',
              )}
            >
              {keepLoggedIn && <Check className="size-3" strokeWidth={3} />}
            </span>
            <span>Keep me signed in</span>
          </label>
        </div>

        <Button
          type="submit"
          variant="primary"
          disabled={busy}
          className="w-full h-11.5 text-body-semibold"
        >
          {isLoading ? (
            <span className="size-4.5 border-2 border-white/25 border-t-white rounded-full animate-spin" />
          ) : (
            <span className="inline-flex items-center gap-2">
              <span>Sign in</span>
              <ArrowRight className="size-4" />
            </span>
          )}
        </Button>
      </form>

      <Divider className="py-1">
        <span className="text-caption-1-medium text-text-tertiary">or</span>
      </Divider>

      <GoogleAuthButton
        onClick={handleGoogleContinue}
        disabled={busy}
        loading={googleLoading}
        label="Continue with Google"
      />

      <PasskeyUnlockRow
        email={email}
        disabled={busy}
        onSuccess={() => onSuccess?.()}
        onOfflineContinue={() => onSuccess?.()}
        onError={(msg) => setError(msg)}
      />
    </AuthShell>
  );
};
