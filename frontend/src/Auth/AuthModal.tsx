import React, { useEffect, useState } from 'react';
import { AnimatePresence, motion, useReducedMotion } from 'motion/react';
import { useAuth } from '../_core/AuthContext';
import { useTheme } from '../_core/ThemeContext';
import { cx } from '@/utils/cx';
import logoImg from '../assets/logo-192.png';
import { GoogleAuthButton } from './GoogleAuthButton';
import { PasskeyUnlockRow } from './PasskeyCard';
import { AuthField, AuthStatusAlert } from './AuthShell';
import { AuthCardHeader } from './AuthCardHeader';
import { PasswordStrengthMeter } from './PasswordStrengthMeter';
import { Button } from '@/components/base/buttons/button';
import { LinkButton } from '@/components/base/buttons/link-button';
import { Divider } from '@/components/base/divider/divider';
import { InputOtp } from '@/components/base/input-otp/input-otp';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import {
  X,
  Lock,
  Mail,
  ArrowRight,
  Eye,
  EyeOff,
  RefreshCw,
  User as UserIcon,
  UserPlus,
  ShieldCheck,
  KeyRound,
  CheckCircle2,
} from 'lucide-react';

interface AuthModalProps {
  isOpen: boolean;
  onClose: () => void;
  initialMode?: 'login' | 'register' | 'verify-otp' | 'forgot-password' | 'reset-password';
  onSuccess?: () => void;
}

export const AuthModal: React.FC<AuthModalProps> = ({
  isOpen,
  onClose,
  initialMode = 'login',
  onSuccess,
}) => {
  const {
    loginWithCredentials,
    startGoogleAuth,
    register,
    verifyOtp,
    resendOtp,
    forgotPassword,
    resetPassword,
  } = useAuth();
  const { isDark } = useTheme();
  const prefersReduced = useReducedMotion();

  const [mode, setMode] = useState<'login' | 'register' | 'verify-otp' | 'forgot-password' | 'reset-password'>(initialMode);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [name, setName] = useState('');
  const [otpCode, setOtpCode] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [showConfirm, setShowConfirm] = useState(false);
  const [isLoading, setIsLoading] = useState(false);
  const [googleLoading, setGoogleLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [successMessage, setSuccessMessage] = useState<string | null>(null);
  const [resendCooldown, setResendCooldown] = useState(0);

  useEffect(() => {
    if (isOpen) {
      setMode(initialMode);
      setError(null);
      setSuccessMessage(null);
    }
  }, [isOpen, initialMode]);

  useEffect(() => {
    if (resendCooldown <= 0) return;
    const timer = setTimeout(() => setResendCooldown((prev) => prev - 1), 1000);
    return () => clearTimeout(timer);
  }, [resendCooldown]);

  if (!isOpen) return null;

  const isSignUp = mode === 'register';
  const busy = isLoading || googleLoading;
  const passwordsMatch = confirmPassword.length > 0 && confirmPassword === password;

  const handleGoogleContinue = async () => {
    setGoogleLoading(true);
    setError(null);
    try {
      await startGoogleAuth(mode === 'register' ? 'register' : 'login');
    } catch (err: any) {
      setError(err?.message || 'Unable to start Google authentication');
      setGoogleLoading(false);
    }
  };

  const handleResend = async () => {
    if (resendCooldown > 0 || !email) return;
    setError(null);
    try {
      const purpose = mode === 'reset-password' ? 'reset_password' : 'verification';
      await resendOtp(email, purpose);
      setSuccessMessage(`We sent a new 6-digit code to ${email}.`);
      setResendCooldown(60);
    } catch (err: any) {
      setError(err?.message || 'Failed to resend code');
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSuccessMessage(null);

    if (mode === 'register') {
      if (password.length < 8) {
        setError('Password must be at least 8 characters.');
        return;
      }
      if (confirmPassword !== password) {
        setError('Passwords do not match.');
        return;
      }
    }
    if ((mode === 'verify-otp' || mode === 'reset-password') && otpCode.length !== 6) {
      setError('Enter the 6-digit code.');
      return;
    }

    setIsLoading(true);
    try {
      if (mode === 'login') {
        await loginWithCredentials(email, password);
        onClose();
        onSuccess?.();
      } else if (mode === 'register') {
        const result = await register(name, email, password);
        if (result.requiresVerification) {
          setSuccessMessage('Verification code sent. Enter the 6-digit code from your email to create your account.');
          setMode('verify-otp');
        } else {
          onClose();
          onSuccess?.();
        }
      } else if (mode === 'verify-otp') {
        const verified = await verifyOtp(email, otpCode, 'verification');
        if (verified) {
          setSuccessMessage('Account verified successfully.');
          setTimeout(() => {
            onClose();
            onSuccess?.();
          }, 600);
        }
      } else if (mode === 'forgot-password') {
        await forgotPassword(email);
        setSuccessMessage('If an account exists, we sent a 6-digit reset code to your email.');
        setMode('reset-password');
      } else if (mode === 'reset-password') {
        await resetPassword(email, otpCode, newPassword);
        setSuccessMessage('Password reset successfully. You can now sign in.');
        setTimeout(() => {
          setMode('login');
          setPassword('');
          setConfirmPassword('');
          setOtpCode('');
        }, 1100);
      }
    } catch (err: any) {
      setError(err?.message || 'Authentication error occurred');
    } finally {
      setIsLoading(false);
    }
  };

  const leftClip = 'polygon(0% 0%, 100% 0%, 84% 100%, 0% 100%)';
  const rightClip = 'polygon(0% 0%, 100% 0%, 100% 100%, 16% 100%)';

  const overlayTitle =
    mode === 'register'
      ? 'Start your workspace.'
      : mode === 'verify-otp'
        ? 'Check your email.'
        : mode === 'forgot-password' || mode === 'reset-password'
          ? 'Reset password.'
          : 'Welcome back.';

  const overlayText =
    mode === 'register'
      ? 'Create your LifeSolver workspace across Planner and Finance.'
      : mode === 'verify-otp'
        ? 'Enter the 6-digit code sent to your inbox.'
        : mode === 'forgot-password' || mode === 'reset-password'
          ? 'Reset your password securely with a 6-digit email code.'
          : 'Sign in to your personal workspace to continue.';

  const headerTitle =
    mode === 'login'
      ? 'Sign in'
      : mode === 'register'
        ? 'Create your account'
        : mode === 'verify-otp'
          ? 'Verify your code'
          : mode === 'forgot-password'
            ? 'Reset password'
            : 'Choose a new password';

  const headerSubtitle =
    mode === 'login'
      ? 'Personal workspace'
      : mode === 'register'
        ? 'Set up your personal workspace'
        : mode === 'verify-otp'
          ? 'Enter the 6-digit code sent to your email'
          : mode === 'forgot-password'
            ? 'Enter your email to receive a reset code'
            : 'Enter your code and choose a new password';

  const headerIcon =
    mode === 'register' ? (
      <UserPlus className="size-5" strokeWidth={1.9} />
    ) : mode === 'verify-otp' ? (
      <ShieldCheck className="size-5" strokeWidth={1.9} />
    ) : (
      <KeyRound className="size-5" strokeWidth={1.9} />
    );

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center p-4 sm:p-6"
      role="dialog"
      aria-modal="true"
      aria-labelledby="auth-modal-title"
    >
      {/* Backdrop */}
      <div
        className="fixed inset-0 bg-black/70 backdrop-blur-xl transition-opacity"
        onClick={onClose}
      />

      {/* BoardUI + Aceternity Spotlight Dual-Pane Sliding Modal */}
      <SpotlightCard
        spotlightColor="rgba(6, 182, 212, 0.12)"
        className={cx(
          'td-popover-enter relative w-full max-w-215 rounded-3xl overflow-hidden z-10',
          'bg-background-primary-default/95 dark:bg-background-secondary-default/95',
          'border border-border-button-default shadow-xl',
        )}
      >
        <div
          aria-hidden="true"
          className="pointer-events-none absolute top-0 inset-x-0 z-30 h-px bg-linear-to-r from-transparent via-accent-400/55 to-transparent"
        />

        <button
          type="button"
          onClick={onClose}
          className={cx(
            'absolute top-4 right-4 z-30 p-2 rounded-full transition-colors cursor-pointer focus:outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring',
            !isSignUp
              ? 'text-text-secondary md:text-text-white/85 hover:bg-white/15'
              : 'text-text-secondary hover:text-text-primary hover:bg-background-tertiary-default',
          )}
          aria-label="Close dialog"
        >
          <X className="size-5" />
        </button>

        <div className="relative grid grid-cols-1 md:grid-cols-2 md:min-h-134">
          {/* Form Pane */}
          <div
            className={cx(
              'p-6 sm:p-8 flex flex-col justify-center transition-all duration-300',
              isSignUp ? 'md:col-start-2' : 'md:col-start-1',
            )}
          >
            <div className="space-y-4">
              <div id="auth-modal-title">
                <AuthCardHeader
                  title={headerTitle}
                  subtitle={headerSubtitle}
                  useOfficialLogo={mode === 'login'}
                  icon={headerIcon}
                />
              </div>

              {error && <AuthStatusAlert message={error} tone="error" />}
              {successMessage && <AuthStatusAlert message={successMessage} tone="success" />}

              <form onSubmit={handleSubmit} className="space-y-3.5">
                {mode === 'register' && (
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
                )}

                <AuthField
                  label="Email address"
                  type="email"
                  inputMode="email"
                  autoComplete="email"
                  required
                  disabled={busy || mode === 'verify-otp' || mode === 'reset-password'}
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  placeholder="you@example.com"
                  leadingIcon={<Mail className="size-4.5" strokeWidth={1.75} />}
                />

                {(mode === 'verify-otp' || mode === 'reset-password') && (
                  <div className="space-y-2">
                    <div className="flex items-center justify-between gap-2">
                      <span className="text-body-2-medium text-text-primary">6-digit code</span>
                      <LinkButton
                        type="button"
                        size="xs"
                        variant="primary"
                        disabled={resendCooldown > 0 || busy}
                        onClick={handleResend}
                      >
                        <span className="inline-flex items-center gap-1">
                          <RefreshCw className={cx('size-3', isLoading && 'animate-spin')} />
                          <span>{resendCooldown > 0 ? `Resend in ${resendCooldown}s` : 'Resend'}</span>
                        </span>
                      </LinkButton>
                    </div>
                    <InputOtp
                      value={otpCode}
                      onChange={setOtpCode}
                      disabled={busy}
                    />
                  </div>
                )}

                {(mode === 'login' || mode === 'register') && (
                  <AuthField
                    label="Password"
                    labelTrailing={
                      mode === 'login' ? (
                        <LinkButton
                          type="button"
                          size="xs"
                          variant="primary"
                          disabled={busy}
                          onClick={() => {
                            setMode('forgot-password');
                            setError(null);
                            setSuccessMessage(null);
                          }}
                        >
                          Forgot password?
                        </LinkButton>
                      ) : null
                    }
                    type={showPassword ? 'text' : 'password'}
                    autoComplete={mode === 'register' ? 'new-password' : 'current-password'}
                    required
                    disabled={busy}
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    placeholder={mode === 'register' ? 'Minimum 8 characters' : 'Enter your password'}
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
                    helperText={
                      mode === 'register' ? <PasswordStrengthMeter password={password} /> : undefined
                    }
                  />
                )}

                {mode === 'register' && (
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
                )}

                {mode === 'reset-password' && (
                  <AuthField
                    label="New password"
                    type={showPassword ? 'text' : 'password'}
                    autoComplete="new-password"
                    required
                    minLength={8}
                    disabled={busy}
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
                )}

                <Button
                  type="submit"
                  variant="primary"
                  disabled={busy}
                  className="w-full h-11 text-body-semibold"
                >
                  {isLoading ? (
                    <span className="size-4.5 border-2 border-white/25 border-t-white rounded-full animate-spin" />
                  ) : (
                    <span className="inline-flex items-center gap-2">
                      <span>
                        {mode === 'login' && 'Sign in'}
                        {mode === 'register' && 'Create account'}
                        {mode === 'verify-otp' && 'Verify code'}
                        {mode === 'forgot-password' && 'Send reset code'}
                        {mode === 'reset-password' && 'Reset password'}
                      </span>
                      <ArrowRight className="size-4" />
                    </span>
                  )}
                </Button>
              </form>

              {(mode === 'login' || mode === 'register') && (
                <div className="space-y-3">
                  <Divider>
                    <span className="text-caption-1-medium text-text-tertiary">or</span>
                  </Divider>
                  <GoogleAuthButton
                    onClick={handleGoogleContinue}
                    disabled={isLoading}
                    loading={googleLoading}
                    label="Continue with Google"
                  />
                  {mode === 'login' && (
                    <PasskeyUnlockRow
                      email={email}
                      disabled={busy}
                      onSuccess={() => {
                        onClose();
                        onSuccess?.();
                      }}
                      onOfflineContinue={() => {
                        onClose();
                        onSuccess?.();
                      }}
                      onError={(msg) => setError(msg)}
                    />
                  )}
                </div>
              )}

              <div className="text-center text-body-2-regular text-text-secondary pt-1">
                {mode === 'login' ? (
                  <>
                    New to LifeSolver?{' '}
                    <LinkButton
                      type="button"
                      size="small"
                      variant="primary"
                      onClick={() => {
                        setMode('register');
                        setError(null);
                        setSuccessMessage(null);
                      }}
                    >
                      Create an account
                    </LinkButton>
                  </>
                ) : (
                  <>
                    Already have an account?{' '}
                    <LinkButton
                      type="button"
                      size="small"
                      variant="primary"
                      onClick={() => {
                        setMode('login');
                        setError(null);
                        setSuccessMessage(null);
                      }}
                    >
                      Sign in
                    </LinkButton>
                  </>
                )}
              </div>
            </div>
          </div>

          {/* Diagonal Sliding Cyan-Obsidian Welcome Overlay (Desktop) */}
          <motion.div
            initial={false}
            animate={{
              x: isSignUp ? '0%' : '85.185%',
              clipPath: isSignUp ? leftClip : rightClip,
            }}
            transition={
              prefersReduced
                ? { duration: 0 }
                : { type: 'spring', stiffness: 260, damping: 28, mass: 0.9 }
            }
            className="hidden md:flex absolute inset-y-0 left-0 w-[54%] z-20 flex-col justify-between p-9 text-text-white overflow-hidden"
            style={{
              background: isDark
                ? 'linear-gradient(135deg, #061824 0%, #0e7490 54%, #06b6d4 100%)'
                : 'linear-gradient(135deg, #0e7490 0%, #06b6d4 58%, #22d3ee 100%)',
            }}
          >
            <div
              className={cx(
                'flex items-center gap-2.5 text-sm font-semibold tracking-tight text-text-white',
                !isSignUp && 'pl-8',
              )}
            >
              <img
                src={logoImg}
                alt="LifeSolver"
                className="size-7 rounded-lg object-cover border border-white/30 shadow-sm"
              />
              <span>LifeSolver</span>
            </div>

            <AnimatePresence mode="wait">
              <motion.div
                key={mode}
                initial={prefersReduced ? { opacity: 1 } : { opacity: 0, y: 10 }}
                animate={{ opacity: 1, y: 0 }}
                exit={prefersReduced ? { opacity: 1 } : { opacity: 0, y: -10 }}
                transition={{ duration: 0.2, ease: [0.16, 1, 0.3, 1] }}
                className={cx('space-y-4 max-w-65', isSignUp ? 'pr-6' : 'pl-10 ml-auto text-right')}
              >
                <h3 className="text-3xl font-semibold font-apple-display tracking-tight text-text-white">
                  {overlayTitle}
                </h3>
                <p className="text-caption-1-regular text-text-white/90 leading-relaxed">
                  {overlayText}
                </p>
                <div className={cx('pt-1 flex', isSignUp ? 'justify-start' : 'justify-end')}>
                  <button
                    type="button"
                    onClick={() => {
                      setMode(isSignUp ? 'login' : 'register');
                      setError(null);
                      setSuccessMessage(null);
                    }}
                    className="px-5 py-2 rounded-full border border-white/45 bg-white/12 hover:bg-white/22 text-text-white text-caption-1-semibold backdrop-blur-sm transition-colors cursor-pointer"
                  >
                    {isSignUp ? 'Sign in' : 'Create account'}
                  </button>
                </div>
              </motion.div>
            </AnimatePresence>

            <div className={cx('text-xs text-text-white/85', !isSignUp && 'text-right')}>
              Your tasks, notes, and finances in one calm place.
            </div>
          </motion.div>
        </div>
      </SpotlightCard>
    </div>
  );
};
