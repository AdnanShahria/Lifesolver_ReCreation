import React, { useState, useEffect } from 'react';
import { useAuth } from '../_core/AuthContext';
import { AuthShell, AuthField, AuthStatusAlert } from './AuthShell';
import { AuthCardHeader } from './AuthCardHeader';
import { Button } from '@/components/base/buttons/button';
import { LinkButton } from '@/components/base/buttons/link-button';
import { InputOtp } from '@/components/base/input-otp/input-otp';
import { Mail, RefreshCw, ArrowRight, ShieldCheck } from 'lucide-react';
import { cx } from '@/utils/cx';

interface VerifyOtpPageProps {
  initialEmail?: string;
  onNavigateLogin?: () => void;
  onSuccess?: () => void;
  embedded?: boolean;
}

export const VerifyOtpPage: React.FC<VerifyOtpPageProps> = ({
  initialEmail = '',
  onNavigateLogin,
  onSuccess,
  embedded = false,
}) => {
  const { verifyOtp, resendOtp, user } = useAuth();
  const [email, setEmail] = useState(initialEmail || user?.email || '');
  const [otpCode, setOtpCode] = useState('');
  const [isLoading, setIsLoading] = useState(false);
  const [isResending, setIsResending] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [successMessage, setSuccessMessage] = useState<string | null>(null);
  const [resendCooldown, setResendCooldown] = useState(0);

  useEffect(() => {
    if (resendCooldown > 0) {
      const timer = setTimeout(() => setResendCooldown((prev) => prev - 1), 1000);
      return () => clearTimeout(timer);
    }
  }, [resendCooldown]);

  const handleResend = async () => {
    if (resendCooldown > 0 || !email) return;
    setError(null);
    setIsResending(true);
    try {
      await resendOtp(email, 'verification');
      setSuccessMessage(`We sent a new 6-digit code to ${email}.`);
      setResendCooldown(60);
    } catch (err: any) {
      setError(err?.message || 'Failed to resend verification code');
    } finally {
      setIsResending(false);
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (otpCode.length !== 6) {
      setError('Enter the 6-digit verification code.');
      return;
    }
    setError(null);
    setSuccessMessage(null);
    setIsLoading(true);

    try {
      const verified = await verifyOtp(email, otpCode, 'verification');
      if (verified) {
        setSuccessMessage('Account verified successfully!');
        setTimeout(() => {
          onSuccess?.();
        }, 600);
      }
    } catch (err: any) {
      setError(err?.message || 'Failed to verify code');
    } finally {
      setIsLoading(false);
    }
  };

  const body = (
    <div className="space-y-4">
      {embedded && (
        <AuthCardHeader
          title="Verify your code"
          subtitle={
            email
              ? `Enter the 6-digit code sent to ${email}`
              : 'Enter your email and 6-digit verification code'
          }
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
          disabled={isLoading || isResending}
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          placeholder="you@example.com"
          leadingIcon={<Mail className="size-4.5" strokeWidth={1.75} />}
        />

        <div className="space-y-2">
          <div className="flex items-center justify-between gap-2">
            <span className="text-body-2-medium text-text-primary">6-digit code</span>
            <LinkButton
              type="button"
              size="xs"
              variant="primary"
              disabled={resendCooldown > 0 || isLoading || isResending}
              onClick={handleResend}
            >
              <span className="inline-flex items-center gap-1">
                <RefreshCw className={cx('size-3', isResending && 'animate-spin')} />
                <span>{resendCooldown > 0 ? `Resend in ${resendCooldown}s` : 'Resend code'}</span>
              </span>
            </LinkButton>
          </div>
          <InputOtp
            value={otpCode}
            onChange={setOtpCode}
            disabled={isLoading || isResending}
          />
        </div>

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
              <span>Verify code</span>
              <ArrowRight className="size-4" />
            </span>
          )}
        </Button>
      </form>

      {embedded && onNavigateLogin && (
        <div className="pt-2 text-center text-caption-1-regular text-text-secondary">
          Need to use a different email?{' '}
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
      title="Verify your code"
      subtitle={
        email
          ? `Enter the 6-digit code sent to ${email}`
          : 'Enter your email and 6-digit verification code'
      }
      useOfficialLogo={false}
      icon={<ShieldCheck className="size-5" strokeWidth={1.9} />}
      footerLink={{
        text: 'Need to use a different email?',
        actionText: 'Back to sign in',
        onClick: () => onNavigateLogin?.(),
      }}
    >
      {body}
    </AuthShell>
  );
};
