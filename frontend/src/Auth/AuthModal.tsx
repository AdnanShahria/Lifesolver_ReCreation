import React, { useEffect, useState } from 'react';
import { AnimatePresence, motion, useReducedMotion } from 'motion/react';
import { useAuth } from '../_core/AuthContext';
import { useTheme } from '../_core/ThemeContext';
import { cx } from '@/utils/cx';
import { GoogleAuthButton } from './GoogleAuthButton';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { MagneticButton } from '@/components/libraries/obsidian/MagneticButton';
import {
  X,
  KeyRound,
  Mail,
  ArrowRight,
  CheckCircle2,
  Eye,
  EyeOff,
  RefreshCw,
  User as UserIcon,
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
  const [newPassword, setNewPassword] = useState('');
  const [name, setName] = useState('');
  const [otpCode, setOtpCode] = useState('');
  const [showPassword, setShowPassword] = useState(false);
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

  if (!isOpen) return null;

  const isSignUp = mode === 'register';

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
      setSuccessMessage('We sent a new 6-digit code to your email.');
      setResendCooldown(60);
      const timer = setInterval(() => {
        setResendCooldown((prev) => {
          if (prev <= 1) {
            clearInterval(timer);
            return 0;
          }
          return prev - 1;
        });
      }, 1000);
    } catch (err: any) {
      setError(err?.message || 'Failed to resend code');
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSuccessMessage(null);
    setIsLoading(true);

    try {
      if (mode === 'login') {
        await loginWithCredentials(email, password);
        onClose();
        onSuccess?.();
      } else if (mode === 'register') {
        const result = await register(name, email, password);
        if (result.requiresVerification) {
          setSuccessMessage('Account created. Enter the 6-digit code sent to your email.');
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
          setOtpCode('');
        }, 1200);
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
      ? 'Hello, friend.'
      : mode === 'verify-otp'
        ? 'Check your email.'
        : mode === 'forgot-password' || mode === 'reset-password'
          ? 'Reset password.'
          : 'Welcome back.';

  const overlayText =
    mode === 'register'
      ? 'Enter your details to create your LifeSolver workspace.'
      : mode === 'verify-otp'
        ? 'Enter the 6-digit code sent to your inbox.'
        : mode === 'forgot-password' || mode === 'reset-password'
          ? 'Reset your password securely with a 6-digit email code.'
          : 'Sign in to your LifeSolver account to continue.';

  const modeSubtitle =
    mode === 'login'
      ? 'Sign in to your LifeSolver account'
      : mode === 'register'
        ? 'Create your LifeSolver account'
        : mode === 'verify-otp'
          ? 'Enter the 6-digit code sent to your email'
          : mode === 'forgot-password'
            ? 'Enter your email to reset your password'
            : 'Choose a new password for your account';

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center p-4 sm:p-6"
      role="dialog"
      aria-modal="true"
      aria-labelledby="auth-modal-title"
    >
      {/* Backdrop */}
      <div
        className="fixed inset-0 bg-black/60 backdrop-blur-xl transition-opacity"
        onClick={onClose}
      />

      {/* Video-Inspired Dual-Pane Sliding Modal */}
      <AstryxSurface
        variant="elevated"
        className="td-popover-enter relative w-full max-w-205 rounded-[28px] overflow-hidden z-10 bg-background-primary-default border border-border-button-default shadow-[0_28px_72px_-16px_rgba(0,0,0,0.45)]"
      >
        <button
          type="button"
          onClick={onClose}
          className={cx(
            'absolute top-4 right-4 z-30 p-2 rounded-full transition-colors cursor-pointer focus:outline-none focus-visible:ring-2 focus-visible:ring-[#0071e3]/50',
            !isSignUp
              ? 'text-text-secondary md:text-text-white/80 hover:bg-white/15'
              : 'text-text-secondary hover:text-text-primary hover:bg-background-secondary-default',
          )}
          aria-label="Close dialog"
        >
          <X className="size-5" />
        </button>

        <div className="relative grid grid-cols-1 md:grid-cols-2 md:min-h-125">
          {/* Form Pane (Active side shifts smoothly with mode) */}
          <div
            className={cx(
              'p-6 sm:p-8 flex flex-col justify-center transition-all duration-300',
              isSignUp ? 'md:col-start-2' : 'md:col-start-1',
            )}
          >
            <div className="space-y-4">
              <div>
                <h2 id="auth-modal-title" className="text-2xl font-semibold font-apple-display tracking-tight text-text-primary">
                  {mode === 'login' && 'Login'}
                  {mode === 'register' && 'Sign Up'}
                  {mode === 'verify-otp' && 'Verify Email'}
                  {mode === 'forgot-password' && 'Reset Password'}
                  {mode === 'reset-password' && 'Set New Password'}
                </h2>
                <p className="text-caption-1-regular text-text-secondary mt-1">
                  {modeSubtitle}
                </p>
              </div>

              {(mode === 'login' || mode === 'register') && (
                <div className="space-y-3">
                  <GoogleAuthButton
                    onClick={handleGoogleContinue}
                    disabled={isLoading}
                    loading={googleLoading}
                    label="Continue with Google"
                  />
                  <div className="flex items-center gap-3">
                    <div className="flex-1 border-t border-separator-border" />
                    <span className="text-[11px] text-text-tertiary">or</span>
                    <div className="flex-1 border-t border-separator-border" />
                  </div>
                </div>
              )}

              {error && (
                <div className="p-3 rounded-xl bg-rose-500/10 border border-rose-500/25 text-rose-600 dark:text-rose-300 text-caption-1-medium flex items-center gap-2">
                  <span className="size-1.5 rounded-full bg-rose-500 shrink-0" />
                  <span>{error}</span>
                </div>
              )}

              {successMessage && (
                <div className="p-3 rounded-xl bg-emerald-500/10 border border-emerald-500/25 text-emerald-600 dark:text-emerald-300 text-caption-1-medium flex items-center gap-2">
                  <CheckCircle2 className="size-4 shrink-0" />
                  <span>{successMessage}</span>
                </div>
              )}

              <form onSubmit={handleSubmit} className="space-y-3.5">
                {mode === 'register' && (
                  <div className="relative">
                    <UserIcon className="size-4 text-text-tertiary absolute left-3 top-1/2 -translate-y-1/2" strokeWidth={1.75} />
                    <input
                      type="text"
                      required
                      value={name}
                      onChange={(e) => setName(e.target.value)}
                      placeholder="Full name"
                      className="w-full pl-9 pr-3 h-11 bg-transparent border-b-2 border-border-button-default focus:border-[#0071e3] text-body-2-regular text-text-primary placeholder:text-text-placeholder focus:outline-none transition-colors"
                    />
                  </div>
                )}

                <div className="relative">
                  <Mail className="size-4 text-text-tertiary absolute left-3 top-1/2 -translate-y-1/2" strokeWidth={1.75} />
                  <input
                    type="email"
                    required
                    value={email}
                    disabled={mode === 'verify-otp' || mode === 'reset-password'}
                    onChange={(e) => setEmail(e.target.value)}
                    placeholder="Email address"
                    className="w-full pl-9 pr-3 h-11 bg-transparent border-b-2 border-border-button-default focus:border-[#0071e3] text-body-2-regular text-text-primary placeholder:text-text-placeholder focus:outline-none transition-colors disabled:opacity-60"
                  />
                </div>

                {(mode === 'verify-otp' || mode === 'reset-password') && (
                  <div className="space-y-1.5">
                    <div className="flex items-center justify-between text-caption-1-medium">
                      <span className="text-text-secondary">6-digit code</span>
                      <button
                        type="button"
                        onClick={handleResend}
                        disabled={resendCooldown > 0 || isLoading}
                        className="text-[#0071e3] dark:text-[#64d2ff] disabled:opacity-50 inline-flex items-center gap-1 cursor-pointer"
                      >
                        <RefreshCw className={cx('size-3', isLoading && 'animate-spin')} />
                        <span>{resendCooldown > 0 ? `Resend in ${resendCooldown}s` : 'Resend'}</span>
                      </button>
                    </div>
                    <input
                      type="text"
                      required
                      maxLength={6}
                      value={otpCode}
                      onChange={(e) => setOtpCode(e.target.value.replace(/\D/g, ''))}
                      placeholder="000000"
                      className="w-full text-center tracking-[0.4em] font-mono text-lg h-11 bg-transparent border-b-2 border-border-button-default focus:border-[#0071e3] text-text-primary placeholder:text-text-placeholder focus:outline-none"
                    />
                  </div>
                )}

                {(mode === 'login' || mode === 'register') && (
                  <div className="relative">
                    <KeyRound className="size-4 text-text-tertiary absolute left-3 top-1/2 -translate-y-1/2" strokeWidth={1.75} />
                    <input
                      type={showPassword ? 'text' : 'password'}
                      required
                      value={password}
                      onChange={(e) => setPassword(e.target.value)}
                      placeholder="Password"
                      className="w-full pl-9 pr-10 h-11 bg-transparent border-b-2 border-border-button-default focus:border-[#0071e3] text-body-2-regular text-text-primary placeholder:text-text-placeholder focus:outline-none transition-colors"
                    />
                    <button
                      type="button"
                      onClick={() => setShowPassword(!showPassword)}
                      className="absolute right-2 top-1/2 -translate-y-1/2 p-1.5 text-text-tertiary hover:text-text-primary cursor-pointer"
                      aria-label="Toggle password visibility"
                    >
                      {showPassword ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
                    </button>
                  </div>
                )}

                {mode === 'reset-password' && (
                  <div className="relative">
                    <KeyRound className="size-4 text-text-tertiary absolute left-3 top-1/2 -translate-y-1/2" strokeWidth={1.75} />
                    <input
                      type={showPassword ? 'text' : 'password'}
                      required
                      value={newPassword}
                      onChange={(e) => setNewPassword(e.target.value)}
                      placeholder="New password (min 8 chars)"
                      className="w-full pl-9 pr-10 h-11 bg-transparent border-b-2 border-border-button-default focus:border-[#0071e3] text-body-2-regular text-text-primary placeholder:text-text-placeholder focus:outline-none transition-colors"
                    />
                    <button
                      type="button"
                      onClick={() => setShowPassword(!showPassword)}
                      className="absolute right-2 top-1/2 -translate-y-1/2 p-1.5 text-text-tertiary hover:text-text-primary cursor-pointer"
                      aria-label="Toggle password visibility"
                    >
                      {showPassword ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
                    </button>
                  </div>
                )}

                {mode === 'login' && (
                  <div className="flex justify-end">
                    <button
                      type="button"
                      onClick={() => {
                        setMode('forgot-password');
                        setError(null);
                        setSuccessMessage(null);
                      }}
                      className="text-caption-1-medium text-[#0071e3] dark:text-[#64d2ff] hover:underline cursor-pointer"
                    >
                      Forgot Password?
                    </button>
                  </div>
                )}

                <MagneticButton
                  type="submit"
                  disabled={isLoading}
                  className="w-full h-11 rounded-full bg-[#0071e3] hover:bg-[#0077ed] text-text-white font-semibold text-body-2-semibold flex items-center justify-center gap-2 transition-colors shadow-sm disabled:opacity-60"
                >
                  {isLoading ? (
                    <span className="size-4 border-2 border-white/25 border-t-white rounded-full animate-spin" />
                  ) : (
                    <>
                      <span>
                        {mode === 'login' && 'Login'}
                        {mode === 'register' && 'Sign Up'}
                        {mode === 'verify-otp' && 'Verify Code'}
                        {mode === 'forgot-password' && 'Send Reset Code'}
                        {mode === 'reset-password' && 'Set New Password'}
                      </span>
                      <ArrowRight className="size-4" />
                    </>
                  )}
                </MagneticButton>
              </form>

              <div className="text-center text-caption-1-regular text-text-secondary pt-1">
                {mode === 'login' ? (
                  <>
                    Don&apos;t have an account?{' '}
                    <button
                      type="button"
                      onClick={() => {
                        setMode('register');
                        setError(null);
                        setSuccessMessage(null);
                      }}
                      className="font-semibold text-[#0071e3] dark:text-[#64d2ff] hover:underline cursor-pointer"
                    >
                      Sign Up
                    </button>
                  </>
                ) : (
                  <>
                    Already have an account?{' '}
                    <button
                      type="button"
                      onClick={() => {
                        setMode('login');
                        setError(null);
                        setSuccessMessage(null);
                      }}
                      className="font-semibold text-[#0071e3] dark:text-[#64d2ff] hover:underline cursor-pointer"
                    >
                      Login
                    </button>
                  </>
                )}
              </div>
            </div>
          </div>

          {/* Diagonal Sliding Welcome Overlay (Desktop) */}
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
                ? 'linear-gradient(135deg, #091734 0%, #005bb5 52%, #0071e3 100%)'
                : 'linear-gradient(135deg, #0055ad 0%, #0071e3 54%, #3b82f6 100%)',
            }}
          >
            <div className={cx('flex items-center gap-2 text-xs font-semibold tracking-tight text-text-white/90', !isSignUp && 'pl-8')}>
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
                <p className="text-caption-1-regular text-text-white/85 leading-relaxed">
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
                    className="px-5 py-2 rounded-full border border-white/45 bg-white/10 hover:bg-white/20 text-text-white text-caption-1-semibold transition-colors cursor-pointer"
                  >
                    {isSignUp ? 'Login' : 'Sign Up'}
                  </button>
                </div>
              </motion.div>
            </AnimatePresence>

            <div className={cx('text-xs text-text-white/80', !isSignUp && 'text-right')}>
              Your tasks, notes, and finances in one place.
            </div>
          </motion.div>
        </div>
      </AstryxSurface>
    </div>
  );
};
