import React, { useState } from 'react';
import { useAuth } from '../_core/AuthContext';
import { AuthShell, AuthField, AuthStatusAlert } from './AuthShell';
import { AuthCardHeader } from './AuthCardHeader';
import { Button } from '@/components/base/buttons/button';
import { LinkButton } from '@/components/base/buttons/link-button';
import { Mail, KeyRound, ArrowRight } from 'lucide-react';

interface ForgotPasswordPageProps {
  onNavigateLogin?: () => void;
  onNavigateResetPassword?: (email: string) => void;
  embedded?: boolean;
}

export const ForgotPasswordPage: React.FC<ForgotPasswordPageProps> = ({
  onNavigateLogin,
  onNavigateResetPassword,
  embedded = false,
}) => {
  const { forgotPassword } = useAuth();
  const [email, setEmail] = useState('');
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [submitted, setSubmitted] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setIsLoading(true);

    try {
      await forgotPassword(email);
      setSubmitted(true);
      setTimeout(() => {
        onNavigateResetPassword?.(email);
      }, 900);
    } catch (err: any) {
      setError(err?.message || 'Failed to send reset code');
    } finally {
      setIsLoading(false);
    }
  };

  const body = (
    <div className="space-y-4">
      {embedded && (
        <AuthCardHeader
          title="Reset password"
          subtitle="Enter your email to receive a 6-digit recovery code"
          icon={<KeyRound className="size-5" strokeWidth={1.9} />}
        />
      )}

      {error && <AuthStatusAlert message={error} tone="error" />}

      {submitted && (
        <AuthStatusAlert
          message="If an account exists with this email, we sent a 6-digit reset code."
          tone="success"
        />
      )}

      <form onSubmit={handleSubmit} className="space-y-4">
        <AuthField
          label="Email address"
          type="email"
          inputMode="email"
          autoComplete="email"
          required
          disabled={isLoading}
          value={email}
          onChange={(e) => setEmail(e.target.value)}
          placeholder="you@example.com"
          leadingIcon={<Mail className="size-4.5" strokeWidth={1.75} />}
        />

        <Button
          type="submit"
          variant="primary"
          disabled={isLoading}
          className="w-full h-11.5 text-body-semibold"
        >
          {isLoading ? (
            <span className="size-4.5 border-2 border-white/25 border-t-white rounded-full animate-spin" />
          ) : (
            <span className="inline-flex items-center gap-2">
              <span>Send reset code</span>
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
      title="Reset password"
      subtitle="Enter your email to receive a 6-digit recovery code"
      useOfficialLogo={false}
      icon={<KeyRound className="size-5" strokeWidth={1.9} />}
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
