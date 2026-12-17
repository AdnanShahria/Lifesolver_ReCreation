import React, { useState } from 'react';
import { useAuth } from '../_core/AuthContext';
import { AuthShell, AuthField, AuthStatusAlert } from './AuthShell';
import { GoogleAuthButton } from './GoogleAuthButton';
import { PasswordStrengthMeter } from './PasswordStrengthMeter';
import { Button } from '@/components/base/buttons/button';
import { Divider } from '@/components/base/divider/divider';
import {
  Mail,
  Lock,
  ShieldCheck,
  User as UserIcon,
  UserPlus,
  ArrowRight,
  Eye,
  EyeOff,
  CheckCircle2,
} from 'lucide-react';

interface RegisterPageProps {
  onNavigateLogin?: () => void;
  onNavigateVerifyOtp?: (email: string) => void;
  onSuccess?: () => void;
}

export const RegisterPage: React.FC<RegisterPageProps> = ({
  onNavigateLogin,
  onNavigateVerifyOtp,
  onSuccess,
}) => {
  const { register, startGoogleAuth } = useAuth();

  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [showConfirm, setShowConfirm] = useState(false);
  const [isLoading, setIsLoading] = useState(false);
  const [googleLoading, setGoogleLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const busy = isLoading || googleLoading;
  const passwordsMatch = confirmPassword.length > 0 && confirmPassword === password;

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);

    if (password.length < 8) {
      setError('Password must be at least 8 characters.');
      return;
    }
    if (confirmPassword !== password) {
      setError('Passwords do not match.');
      return;
    }

    setIsLoading(true);
    try {
      const result = await register(name, email, password);
      if (result.requiresVerification) {
        onNavigateVerifyOtp?.(email);
      } else {
        onSuccess?.();
      }
    } catch (err: any) {
      setError(err?.message || 'Failed to create account');
    } finally {
      setIsLoading(false);
    }
  };

  const handleGoogleContinue = async () => {
    setError(null);
    setGoogleLoading(true);
    try {
      await startGoogleAuth('register');
    } catch (err: any) {
      setError(err?.message || 'Google authentication failed');
      setGoogleLoading(false);
    }
  };

  return (
    <AuthShell
      title="Create your account"
      subtitle="Set up your personal workspace across Planner and Finance"
      useOfficialLogo={false}
      icon={<UserPlus className="size-5" strokeWidth={1.9} />}
      footerLink={{
        text: 'Already have an account?',
        actionText: 'Sign in',
        onClick: () => onNavigateLogin?.(),
      }}
    >
      {error && <AuthStatusAlert message={error} tone="error" />}

      <form onSubmit={handleSubmit} className="space-y-4">
        <AuthField
          label="Full name"
          type="text"
          autoComplete="name"
          required
          disabled={busy}
          value={name}
          onChange={(e) => setName(e.target.value)}
          placeholder="Alex Morgan"
          leadingIcon={<UserIcon className="size-4.5" strokeWidth={1.75} />}
        />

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
          type={showPassword ? 'text' : 'password'}
          autoComplete="new-password"
          required
          minLength={8}
          disabled={busy}
          value={password}
          onChange={(e) => setPassword(e.target.value)}
          placeholder="Minimum 8 characters"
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
          helperText={<PasswordStrengthMeter password={password} />}
        />

        <AuthField
          label="Confirm password"
          labelTrailing={
            passwordsMatch ? (
              <span className="inline-flex items-center gap-1 text-caption-1-semibold text-emerald-500">
                <CheckCircle2 className="size-3.5" />
                <span>Matched</span>
              </span>
            ) : null
          }
          type={showConfirm ? 'text' : 'password'}
          autoComplete="new-password"
          required
          disabled={busy}
          value={confirmPassword}
          onChange={(e) => setConfirmPassword(e.target.value)}
          placeholder="Re-enter your password"
          leadingIcon={<ShieldCheck className="size-4.5" strokeWidth={1.75} />}
          trailingAddon={
            <button
              type="button"
              onClick={() => setShowConfirm(!showConfirm)}
              className="p-1.5 rounded-lg text-foreground-icon-tertiary hover:text-text-primary transition-colors focus:outline-none cursor-pointer"
              aria-label={showConfirm ? 'Hide confirm password' : 'Show confirm password'}
            >
              {showConfirm ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
            </button>
          }
        />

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
              <span>Create account</span>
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
    </AuthShell>
  );
};
