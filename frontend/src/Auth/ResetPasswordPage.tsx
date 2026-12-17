import React, { useState } from 'react';
import { useAuth } from '../_core/AuthContext';
import { AuthShell, AuthField, AuthStatusAlert } from './AuthShell';
import { AuthCardHeader } from './AuthCardHeader';
import { PasswordStrengthMeter } from './PasswordStrengthMeter';
import { Button } from '@/components/base/buttons/button';
import { LinkButton } from '@/components/base/buttons/link-button';
import { InputOtp } from '@/components/base/input-otp/input-otp';
import { Mail, Lock, ShieldCheck, ArrowRight, Eye, EyeOff } from 'lucide-react';

interface ResetPasswordPageProps {
  initialEmail?: string;
  onNavigateLogin?: () => void;
  embedded?: boolean;
}

export const ResetPasswordPage: React.FC<ResetPasswordPageProps> = ({
  initialEmail = '',
  onNavigateLogin,
  embedded = false,
}) => {
  const { resetPassword } = useAuth();
  const [email, setEmail] = useState(initialEmail);
  const [otpCode, setOtpCode] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [successMessage, setSuccessMessage] = useState<string | null>(null);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (otpCode.length !== 6) {
      setError('Enter the 6-digit reset code.');
      return;
    }
    setError(null);
    setSuccessMessage(null);
    setIsLoading(true);

    try {
      await resetPassword(email, otpCode, newPassword);
      setSuccessMessage('Password updated. Redirecting to sign in...');
      setTimeout(() => {
        onNavigateLogin?.();
      }, 1100);
    } catch (err: any) {
      setError(err?.message || 'Failed to reset password');
    } finally {
      setIsLoading(false);
    }
  };

  const body = (
    <div className="space-y-4">
      {embedded && (
        <AuthCardHeader
          title="Choose a new password"
          subtitle="Enter the 6-digit recovery code and set your new password"
          icon={<ShieldCheck className="size-5" strokeWidth={1.9} />}
        />
      )}

      {error && <AuthStatusAlert message={error} tone="error" />}
      {successMessage && <AuthStatusAlert message={successMessage} tone="success" />}

      <form onSubmit={handleSubmit} className="space-y-4">
        <AuthField
          label="Email address"
          type="email"
          inputMode="email"
          required
          disabled={isLoading}
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          placeholder="you@example.com"
          leadingIcon={<Mail className="size-4.5" strokeWidth={1.75} />}
        />

        <div className="space-y-2">
          <span className="block text-body-2-medium text-text-primary">6-digit reset code</span>
          <InputOtp value={otpCode} onChange={setOtpCode} disabled={isLoading} />
        </div>

        <AuthField
          label="New password"
          type={showPassword ? 'text' : 'password'}
          autoComplete="new-password"
          required
          minLength={8}
          disabled={isLoading}
          value={newPassword}
          onChange={(e) => setNewPassword(e.target.value)}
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
          helperText={<PasswordStrengthMeter password={newPassword} />}
        />

        <Button
          type="submit"
          variant="primary"
          disabled={isLoading || otpCode.length !== 6}
          className="w-full h-11.5 text-body-semibold"
        >
          {isLoading ? (
            <span className="size-4.5 border-2 border-white/25 border-t-white rounded-full animate-spin" />
          ) : (
            <span className="inline-flex items-center gap-2">
              <span>Reset password</span>
              <ArrowRight className="size-4" />
            </span>
          )}
        </Button>
      </form>

      {embedded && onNavigateLogin && (
        <div className="pt-2 text-center text-caption-1-regular text-text-secondary">
          Remember your password?{' '}
          <LinkButton type="button" size="xs" variant="primary" onClick={onNavigateLogin}>
            Back to sign in
          </LinkButton>
        </div>
      )}
    </div>
  );

  if (embedded) return body;

  return (
    <AuthShell
      title="Choose a new password"
      subtitle="Enter the 6-digit recovery code and set your new password"
      useOfficialLogo={false}
      icon={<ShieldCheck className="size-5" strokeWidth={1.9} />}
      footerLink={{
        text: 'Remember your password?',
        actionText: 'Back to sign in',
        onClick: () => onNavigateLogin?.(),
      }}
    >
      {body}
    </AuthShell>
  );
};
