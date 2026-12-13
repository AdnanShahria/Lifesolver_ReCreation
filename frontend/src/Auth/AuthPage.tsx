import React, { useEffect, useRef, useState } from 'react';
import { useSearchParams, useNavigate, Link } from 'react-router-dom';
import { AnimatePresence, motion, useReducedMotion } from 'motion/react';
import { useAuth } from '../_core/AuthContext';
import { useTheme } from '../_core/ThemeContext';
import logoImg from '../assets/logo-192.png';
import { VerifyOtpPage } from './VerifyOtpPage';
import { ForgotPasswordPage } from './ForgotPasswordPage';
import { ResetPasswordPage } from './ResetPasswordPage';
import { GoogleAuthButton } from './GoogleAuthButton';
import { cx } from '@/utils/cx';
import { Chip } from '@/components/base/badges/chip';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { MagneticButton } from '@/components/libraries/obsidian/MagneticButton';
import {
  ArrowLeft,
  ArrowRight,
  Check,
  Sun,
  Moon,
  LogOut,
  Wallet,
  Activity,
  Mail,
  KeyRound,
  User as UserIcon,
  Eye,
  EyeOff,
} from 'lucide-react';

export type AuthMode = 'login' | 'register' | 'verify-otp' | 'forgot-password' | 'reset-password';

export const AuthPage: React.FC = () => {
  const [searchParams, setSearchParams] = useSearchParams();
  const navigate = useNavigate();
  const {
    user,
    isAuthenticated,
    logout,
    loginWithCredentials,
    register,
    startGoogleAuth,
    exchangeGoogleOAuthCode,
  } = useAuth();
  const { isDark, toggleTheme } = useTheme();
  const prefersReduced = useReducedMotion();

  const currentMode = (searchParams.get('mode') as AuthMode) || 'login';
  const targetEmail = searchParams.get('email') || user?.email || '';
  const isSignUp = currentMode === 'register';

  const [showSwitchForm, setShowSwitchForm] = useState(false);
  const [avatarError, setAvatarError] = useState(false);
  const exchangedCodeRef = useRef<string | null>(null);
  const mountedRef = useRef(true);

  useEffect(() => {
    mountedRef.current = true;
    return () => {
      mountedRef.current = false;
    };
  }, []);

  useEffect(() => {
    setAvatarError(false);
  }, [user?.avatarUrl]);

  // Login Form State
  const [loginEmail, setLoginEmail] = useState('');
  const [loginPassword, setLoginPassword] = useState('');
  const [showLoginPassword, setShowLoginPassword] = useState(false);
  const [keepLoggedIn, setKeepLoggedIn] = useState(true);
  const [loginLoading, setLoginLoading] = useState(false);
  const [loginError, setLoginError] = useState<string | null>(null);

  // Register Form State
  const [regName, setRegName] = useState('');
  const [regEmail, setRegEmail] = useState('');
  const [regPassword, setRegPassword] = useState('');
  const [showRegPassword, setShowRegPassword] = useState(false);
  const [regLoading, setRegLoading] = useState(false);
  const [regError, setRegError] = useState<string | null>(null);
  const [googleLoading, setGoogleLoading] = useState(false);

  const setMode = (mode: AuthMode, extraParams: Record<string, string> = {}) => {
    setLoginError(null);
    setRegError(null);
    const params = new URLSearchParams(searchParams);
    params.set('mode', mode);
    Object.entries(extraParams).forEach(([k, v]) => params.set(k, v));
    setSearchParams(params);
  };

  const handleAuthSuccess = () => {
    navigate('/dashboard');
  };

  // Handle Google OAuth redirect return (?oauth_code=... or ?oauth_error=...)
  useEffect(() => {
    const oauthCode = searchParams.get('oauth_code');
    const oauthError = searchParams.get('oauth_error');

    if (oauthError) {
      const errorMessages: Record<string, string> = {
        access_denied: 'Google sign-in was cancelled.',
        csrf_mismatch: 'Sign-in session expired. Please try again.',
        invalid_state: 'Sign-in session expired. Please try again.',
        missing_state: 'Sign-in session expired. Please try again.',
        google_not_configured: 'Google sign-in is not configured on the server yet.',
        unverified_google_email: 'Please verify your Google email address before signing in.',
      };
      const message =
        errorMessages[oauthError] || 'Google sign-in could not be completed. Please try again.';
      if (isSignUp) setRegError(message);
      else setLoginError(message);

      const cleaned = new URLSearchParams(searchParams);
      cleaned.delete('oauth_error');
      setSearchParams(cleaned, { replace: true });
      return;
    }

    if (oauthCode) {
      if (exchangedCodeRef.current === oauthCode) return;
      exchangedCodeRef.current = oauthCode;
      setGoogleLoading(true);
      exchangeGoogleOAuthCode(oauthCode)
        .then(() => {
          if (mountedRef.current) navigate('/dashboard', { replace: true });
        })
        .catch((err: any) => {
          if (!mountedRef.current) return;
          const msg = err?.message || 'Google sign-in could not be completed. Please try again.';
          if (isSignUp) setRegError(msg);
          else setLoginError(msg);
          const cleaned = new URLSearchParams(searchParams);
          cleaned.delete('oauth_code');
          setSearchParams(cleaned, { replace: true });
        })
        .finally(() => {
          if (mountedRef.current) setGoogleLoading(false);
        });
    }
  }, [searchParams]);

  const handleLoginSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setLoginError(null);
    setLoginLoading(true);
    try {
      await loginWithCredentials(loginEmail, loginPassword);
      handleAuthSuccess();
    } catch (err: any) {
      setLoginError(err?.message || 'Invalid email or password');
    } finally {
      setLoginLoading(false);
    }
  };

  const handleRegisterSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setRegError(null);
    setRegLoading(true);
    try {
      const result = await register(regName, regEmail, regPassword);
      if (result.requiresVerification) {
        setMode('verify-otp', { email: regEmail });
      } else {
        handleAuthSuccess();
      }
    } catch (err: any) {
      setRegError(err?.message || 'Failed to create account');
    } finally {
      setRegLoading(false);
    }
  };

  const handleGoogleContinue = async (targetMode: 'login' | 'register') => {
    setLoginError(null);
    setRegError(null);
    setGoogleLoading(true);
    try {
      await startGoogleAuth(targetMode);
    } catch (err: any) {
      const msg = err?.message || 'Unable to start Google authentication';
      if (targetMode === 'register') setRegError(msg);
      else setLoginError(msg);
      setGoogleLoading(false);
    }
  };

  const overlayTitle =
    currentMode === 'register'
      ? 'Hello, friend.'
      : currentMode === 'verify-otp'
        ? 'Check your email.'
        : currentMode === 'forgot-password' || currentMode === 'reset-password'
          ? 'Reset password.'
          : 'Welcome back.';

  const overlayDescription =
    currentMode === 'register'
      ? 'Enter your details to create your LifeSolver account and organize your day in one place.'
      : currentMode === 'verify-otp'
        ? 'Enter the 6-digit verification code sent to your inbox to continue.'
        : currentMode === 'forgot-password' || currentMode === 'reset-password'
          ? 'Reset your password securely using a 6-digit verification code sent to your email.'
          : 'Sign in to access your tasks, notes, and finances.';

  const userInitials = user?.name
    ? user.name.slice(0, 2).toUpperCase()
    : user?.email
      ? user.email.slice(0, 2).toUpperCase()
      : 'U';

  const leftClip = 'polygon(0% 0%, 100% 0%, 84% 100%, 0% 100%)';
  const rightClip = 'polygon(0% 0%, 100% 0%, 100% 100%, 16% 100%)';

  return (
    <div className="ls-landing-root min-h-screen flex flex-col justify-between selection:bg-[#0071e3]/20 selection:text-[#0071e3] relative overflow-x-hidden font-apple-text transition-colors duration-300">
      {/* ── Architectural Circuit Backdrop (Video-Inspired Subtle Precision Traces) ── */}
      <div className="fixed inset-0 pointer-events-none overflow-hidden z-0" aria-hidden="true">
        <div className="ls-architectural-grid absolute inset-0 opacity-65" />
        <svg
          className="absolute inset-0 size-full opacity-35 dark:opacity-45"
          viewBox="0 0 1440 800"
          fill="none"
          preserveAspectRatio="xMidYMid slice"
        >
          <path
            d="M0 240 H260 L320 180 H520 M1440 240 H1180 L1120 180 H920 M0 560 H220 L290 630 H520 M1440 560 H1220 L1150 630 H920"
            stroke="url(#ls-circuit-grad)"
            strokeWidth="1.25"
          />
          <circle cx="260" cy="240" r="3.5" fill="#0071e3" fillOpacity="0.6" />
          <circle cx="1180" cy="240" r="3.5" fill="#0071e3" fillOpacity="0.6" />
          <circle cx="220" cy="560" r="3.5" fill="#6366f1" fillOpacity="0.6" />
          <circle cx="1220" cy="560" r="3.5" fill="#6366f1" fillOpacity="0.6" />
          <defs>
            <linearGradient id="ls-circuit-grad" x1="0" y1="0" x2="1440" y2="800" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stopColor="#0071e3" stopOpacity="0.05" />
              <stop offset="35%" stopColor="#0071e3" stopOpacity="0.45" />
              <stop offset="65%" stopColor="#6366f1" stopOpacity="0.45" />
              <stop offset="100%" stopColor="#0071e3" stopOpacity="0.05" />
            </linearGradient>
          </defs>
        </svg>
        <div
          className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-240 h-130 rounded-full blur-[150px] opacity-45 dark:opacity-30"
          style={{
            background:
              'radial-gradient(ellipse at center, rgba(0, 113, 227, 0.16) 0%, rgba(99, 102, 241, 0.08) 55%, transparent 80%)',
          }}
        />
      </div>

      {/* ── Top Navigation Bar ── */}
      <header className="relative z-20 w-full max-w-6xl mx-auto px-4 sm:px-6 py-4 sm:py-5 flex items-center justify-between">
        <Link
          to="/"
          className="flex items-center gap-2.5 group focus:outline-none focus-visible:ring-2 focus-visible:ring-[#0071e3]/40 rounded-xl p-1 -m-1"
          aria-label="Return to LifeSolver home"
        >
          <img
            src={logoImg}
            alt="LifeSolver"
            className="size-9 rounded-xl object-cover border border-border-button-default"
          />
          <div className="flex items-baseline gap-1.5">
            <span className="font-semibold text-base tracking-tight font-apple-display text-text-primary group-hover:text-[#0071e3] transition-colors">
              LifeSolver
            </span>
            <Chip variant="caption" color="blue" className="font-mono">
              OS 3.2
            </Chip>
          </div>
        </Link>

        <div className="flex items-center gap-2.5">
          <button
            type="button"
            onClick={toggleTheme}
            className="p-2 rounded-full bg-background-primary-default hover:bg-background-secondary-default border border-border-button-default text-text-secondary hover:text-text-primary transition-colors cursor-pointer"
            title={`Switch to ${isDark ? 'Light' : 'Dark'} mode`}
            aria-label="Toggle theme appearance"
          >
            {isDark ? (
              <Sun className="size-4 text-amber-400" strokeWidth={1.75} />
            ) : (
              <Moon className="size-4 text-[#0071e3]" strokeWidth={1.75} />
            )}
          </button>

          <Link
            to="/"
            className="inline-flex items-center gap-1.5 text-caption-1-semibold px-3.5 py-2 rounded-full bg-background-primary-default hover:bg-background-secondary-default border border-border-button-default text-text-secondary hover:text-text-primary transition-colors"
          >
            <ArrowLeft className="size-3.5" />
            <span className="hidden sm:inline">Back to Overview</span>
          </Link>
        </div>
      </header>

      {/* ── Main Auth Stage ── */}
      <main className="relative z-10 w-full max-w-5xl mx-auto px-4 sm:px-6 py-4 sm:py-8 flex-1 flex flex-col items-center justify-center">
        {isAuthenticated && user && !showSwitchForm ? (
          <AstryxSurface
            variant="elevated"
            className="ls-surface-card w-full max-w-md rounded-4xl p-6 sm:p-8"
          >
            <div className="flex items-center gap-2 text-caption-1-semibold text-emerald-600 dark:text-emerald-400 mb-4">
              <span className="size-2 rounded-full bg-emerald-500" />
              <span>Signed in</span>
            </div>

            <div className="flex items-center gap-3.5 pb-4 border-b border-separator-border">
              <div className="size-12 rounded-2xl overflow-hidden bg-[#0071e3]/10 border border-[#0071e3]/25 flex items-center justify-center font-semibold text-base text-[#0071e3] dark:text-[#64d2ff] shrink-0">
                {user.avatarUrl && !avatarError ? (
                  <img
                    src={user.avatarUrl}
                    alt={user.name || 'User avatar'}
                    referrerPolicy="no-referrer"
                    onError={() => setAvatarError(true)}
                    className="size-full object-cover"
                  />
                ) : (
                  <span>{userInitials}</span>
                )}
              </div>
              <div className="min-w-0">
                <div className="font-semibold text-base text-text-primary truncate">{user.name}</div>
                <div className="text-caption-1-regular text-text-secondary truncate">{user.email}</div>
              </div>
            </div>

            <p className="mt-3.5 text-body-2-regular text-text-secondary leading-relaxed">
              You&apos;re signed in and ready to continue.
            </p>

            <div className="mt-5 space-y-2.5">
              <MagneticButton
                type="button"
                onClick={() => navigate('/dashboard')}
                className="w-full min-h-12 rounded-2xl bg-[#0071e3] hover:bg-[#0077ed] text-text-white font-semibold text-body-2-semibold flex items-center justify-center gap-2 transition-colors"
              >
                <span>Go to Dashboard</span>
                <ArrowRight className="size-4" />
              </MagneticButton>

              <button
                type="button"
                onClick={() => navigate('/finance')}
                className="w-full min-h-11 rounded-2xl border border-border-button-default bg-background-secondary-default hover:bg-background-tertiary-default text-text-primary font-medium text-body-2-medium flex items-center justify-center gap-2 transition-colors cursor-pointer"
              >
                <Wallet className="size-4 text-[#0071e3]" />
                <span>Open Finance</span>
              </button>

              <button
                type="button"
                onClick={() => navigate('/sysadmin')}
                className="w-full min-h-11 rounded-2xl border border-separator-border bg-background-primary-default hover:bg-background-secondary-default text-text-secondary hover:text-text-primary font-medium text-caption-1-medium flex items-center justify-center gap-2 transition-colors cursor-pointer"
              >
                <Activity className="size-4 text-emerald-500" />
                <span>System Status</span>
              </button>
            </div>

            <div className="mt-5 pt-4 border-t border-separator-border flex items-center justify-between text-caption-1-semibold">
              <button
                type="button"
                onClick={() => setShowSwitchForm(true)}
                className="text-[#0071e3] dark:text-[#64d2ff] hover:underline cursor-pointer"
              >
                Switch account
              </button>
              <button
                type="button"
                onClick={logout}
                className="text-rose-500 hover:text-rose-600 flex items-center gap-1 cursor-pointer"
              >
                <LogOut className="size-3.5" />
                <span>Log out</span>
              </button>
            </div>
          </AstryxSurface>
        ) : (
          <div className="w-full max-w-230 space-y-4">
            {/* Mobile Compact Mode Switcher */}
            <div className="flex md:hidden justify-center">
              <SegmentedControl
                aria-label="Authentication mode"
                selectedKeys={[
                  currentMode === 'forgot-password' || currentMode === 'reset-password'
                    ? 'forgot-password'
                    : currentMode === 'verify-otp'
                      ? 'register'
                      : currentMode,
                ]}
                onSelectionChange={(keys) => {
                  const next = Array.from(keys)[0] as AuthMode | undefined;
                  if (next) setMode(next);
                }}
              >
                <SegmentedControlItem id="login">Sign In</SegmentedControlItem>
                <SegmentedControlItem id="register">Sign Up</SegmentedControlItem>
                <SegmentedControlItem id="forgot-password">Recovery</SegmentedControlItem>
              </SegmentedControl>
            </div>

            {/* ── UNIFIED DUAL-PANE DIAGONAL SLIDING AUTH CONTAINER ── */}
            <AstryxSurface
              variant="elevated"
              className="ls-surface-card relative w-full rounded-[28px] overflow-hidden md:min-h-142.5 shadow-[0_24px_64px_-16px_rgba(17,17,20,0.16)] dark:shadow-[0_30px_80px_-18px_rgba(0,0,0,0.85)]"
            >
              <div className="grid grid-cols-1 md:grid-cols-2 md:min-h-142.5">
                {/* ════════════════════════════════════════════════════════
                    LEFT PANE: LOGIN / OTP / PASSWORD RECOVERY
                    ════════════════════════════════════════════════════════ */}
                <div
                  className={cx(
                    'p-6 sm:p-9 lg:p-10 flex flex-col justify-center transition-all duration-300',
                    isSignUp
                      ? 'hidden md:flex md:opacity-0 md:pointer-events-none md:-translate-x-4'
                      : 'flex opacity-100 translate-x-0',
                  )}
                >
                  {currentMode === 'login' ? (
                    <div className="space-y-5 max-w-sm mx-auto w-full">
                      <div className="space-y-1.5">
                        <h1 className="text-2xl sm:text-3xl font-semibold font-apple-display tracking-tight text-text-primary">
                          Login
                        </h1>
                        <p className="text-body-2-regular text-text-secondary">
                          Sign in to your LifeSolver account.
                        </p>
                      </div>

                      {loginError && (
                        <div className="p-3 rounded-xl bg-rose-500/10 border border-rose-500/25 text-rose-600 dark:text-rose-300 text-caption-1-medium flex items-center gap-2">
                          <span className="size-1.5 rounded-full bg-rose-500 shrink-0" />
                          <span>{loginError}</span>
                        </div>
                      )}

                      <form onSubmit={handleLoginSubmit} className="space-y-4">
                        <div>
                          <label className="block text-caption-1-medium text-text-secondary mb-1">
                            Email address
                          </label>
                          <div className="relative">
                            <Mail className="size-4 text-text-tertiary absolute left-3 top-1/2 -translate-y-1/2" strokeWidth={1.75} />
                            <input
                              type="email"
                              inputMode="email"
                              autoComplete="email"
                              required
                              value={loginEmail}
                              onChange={(e) => setLoginEmail(e.target.value)}
                              placeholder="name@domain.com"
                              className="w-full pl-9 pr-3 h-11 bg-transparent border-b-2 border-border-button-default focus:border-[#0071e3] text-body-regular text-text-primary placeholder:text-text-placeholder focus:outline-none transition-colors"
                            />
                          </div>
                        </div>

                        <div>
                          <div className="flex items-center justify-between mb-1">
                            <label className="text-caption-1-medium text-text-secondary">
                              Password
                            </label>
                            <button
                              type="button"
                              onClick={() => setMode('forgot-password')}
                              className="text-caption-1-medium text-[#0071e3] dark:text-[#64d2ff] hover:underline cursor-pointer"
                            >
                              Forgot Password?
                            </button>
                          </div>
                          <div className="relative">
                            <KeyRound className="size-4 text-text-tertiary absolute left-3 top-1/2 -translate-y-1/2" strokeWidth={1.75} />
                            <input
                              type={showLoginPassword ? 'text' : 'password'}
                              autoComplete="current-password"
                              required
                              value={loginPassword}
                              onChange={(e) => setLoginPassword(e.target.value)}
                              placeholder="Enter your password"
                              className="w-full pl-9 pr-10 h-11 bg-transparent border-b-2 border-border-button-default focus:border-[#0071e3] text-body-regular text-text-primary placeholder:text-text-placeholder focus:outline-none transition-colors"
                            />
                            <button
                              type="button"
                              onClick={() => setShowLoginPassword(!showLoginPassword)}
                              className="absolute right-2 top-1/2 -translate-y-1/2 p-1.5 text-text-tertiary hover:text-text-primary cursor-pointer"
                              aria-label="Toggle password visibility"
                            >
                              {showLoginPassword ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
                            </button>
                          </div>
                        </div>

                        <label
                          onClick={() => setKeepLoggedIn(!keepLoggedIn)}
                          className="flex items-center gap-2.5 cursor-pointer select-none text-caption-1-regular text-text-secondary pt-0.5"
                        >
                          <span
                            className={cx(
                              'size-4 rounded-md border flex items-center justify-center transition-colors',
                              keepLoggedIn
                                ? 'bg-[#0071e3] border-[#0071e3] text-text-white'
                                : 'border-border-button-default bg-background-secondary-default',
                            )}
                          >
                            {keepLoggedIn && <Check className="size-3" strokeWidth={3} />}
                          </span>
                          <span>Keep me signed in</span>
                        </label>

                        <MagneticButton
                          type="submit"
                          disabled={loginLoading}
                          className="w-full h-11 rounded-full bg-[#0071e3] hover:bg-[#0077ed] text-text-white font-semibold text-body-2-semibold flex items-center justify-center gap-2 transition-colors shadow-sm disabled:opacity-60"
                        >
                          {loginLoading ? (
                            <span className="size-4 border-2 border-white/25 border-t-white rounded-full animate-spin" />
                          ) : (
                            <>
                              <span>Login</span>
                              <ArrowRight className="size-4" />
                            </>
                          )}
                        </MagneticButton>
                      </form>

                      <div className="flex items-center gap-3 py-0.5">
                        <div className="flex-1 border-t border-separator-border" />
                        <span className="text-[11px] text-text-tertiary">or</span>
                        <div className="flex-1 border-t border-separator-border" />
                      </div>

                      <GoogleAuthButton
                        onClick={() => handleGoogleContinue('login')}
                        disabled={loginLoading}
                        loading={googleLoading}
                        label="Continue with Google"
                      />

                      <div className="text-center text-caption-1-regular text-text-secondary pt-1">
                        Don&apos;t have an account?{' '}
                        <button
                          type="button"
                          onClick={() => setMode('register')}
                          className="font-semibold text-[#0071e3] dark:text-[#64d2ff] hover:underline cursor-pointer"
                        >
                          Sign Up
                        </button>
                      </div>
                    </div>
                  ) : currentMode === 'verify-otp' ? (
                    <div className="max-w-sm mx-auto w-full">
                      <VerifyOtpPage
                        initialEmail={targetEmail}
                        onNavigateLogin={() => setMode('login')}
                        onSuccess={handleAuthSuccess}
                      />
                    </div>
                  ) : currentMode === 'forgot-password' ? (
                    <div className="max-w-sm mx-auto w-full">
                      <ForgotPasswordPage
                        onNavigateLogin={() => setMode('login')}
                        onNavigateResetPassword={(email) => setMode('reset-password', { email })}
                      />
                    </div>
                  ) : (
                    <div className="max-w-sm mx-auto w-full">
                      <ResetPasswordPage
                        initialEmail={targetEmail}
                        onNavigateLogin={() => setMode('login')}
                      />
                    </div>
                  )}
                </div>

                {/* ════════════════════════════════════════════════════════
                    RIGHT PANE: SIGN UP
                    ════════════════════════════════════════════════════════ */}
                <div
                  className={cx(
                    'p-6 sm:p-9 lg:p-10 flex flex-col justify-center transition-all duration-300',
                    isSignUp
                      ? 'flex opacity-100 translate-x-0'
                      : 'hidden md:flex md:opacity-0 md:pointer-events-none md:translate-x-4',
                  )}
                >
                  <div className="space-y-5 max-w-sm mx-auto w-full">
                    <div className="space-y-1.5">
                      <h1 className="text-2xl sm:text-3xl font-semibold font-apple-display tracking-tight text-text-primary">
                        Sign Up
                      </h1>
                      <p className="text-body-2-regular text-text-secondary">
                        Create your LifeSolver account.
                      </p>
                    </div>

                    {regError && (
                      <div className="p-3 rounded-xl bg-rose-500/10 border border-rose-500/25 text-rose-600 dark:text-rose-300 text-caption-1-medium flex items-center gap-2">
                        <span className="size-1.5 rounded-full bg-rose-500 shrink-0" />
                        <span>{regError}</span>
                      </div>
                    )}

                    <form onSubmit={handleRegisterSubmit} className="space-y-4">
                      <div>
                        <label className="block text-caption-1-medium text-text-secondary mb-1">
                          Full name
                        </label>
                        <div className="relative">
                          <UserIcon className="size-4 text-text-tertiary absolute left-3 top-1/2 -translate-y-1/2" strokeWidth={1.75} />
                          <input
                            type="text"
                            autoComplete="name"
                            required
                            value={regName}
                            onChange={(e) => setRegName(e.target.value)}
                            placeholder="Your full name"
                            className="w-full pl-9 pr-3 h-11 bg-transparent border-b-2 border-border-button-default focus:border-[#0071e3] text-body-regular text-text-primary placeholder:text-text-placeholder focus:outline-none transition-colors"
                          />
                        </div>
                      </div>

                      <div>
                        <label className="block text-caption-1-medium text-text-secondary mb-1">
                          Email address
                        </label>
                        <div className="relative">
                          <Mail className="size-4 text-text-tertiary absolute left-3 top-1/2 -translate-y-1/2" strokeWidth={1.75} />
                          <input
                            type="email"
                            inputMode="email"
                            autoComplete="email"
                            required
                            value={regEmail}
                            onChange={(e) => setRegEmail(e.target.value)}
                            placeholder="name@domain.com"
                            className="w-full pl-9 pr-3 h-11 bg-transparent border-b-2 border-border-button-default focus:border-[#0071e3] text-body-regular text-text-primary placeholder:text-text-placeholder focus:outline-none transition-colors"
                          />
                        </div>
                      </div>

                      <div>
                        <label className="block text-caption-1-medium text-text-secondary mb-1">
                          Password
                        </label>
                        <div className="relative">
                          <KeyRound className="size-4 text-text-tertiary absolute left-3 top-1/2 -translate-y-1/2" strokeWidth={1.75} />
                          <input
                            type={showRegPassword ? 'text' : 'password'}
                            autoComplete="new-password"
                            required
                            minLength={8}
                            value={regPassword}
                            onChange={(e) => setRegPassword(e.target.value)}
                            placeholder="Minimum 8 characters"
                            className="w-full pl-9 pr-10 h-11 bg-transparent border-b-2 border-border-button-default focus:border-[#0071e3] text-body-regular text-text-primary placeholder:text-text-placeholder focus:outline-none transition-colors"
                          />
                          <button
                            type="button"
                            onClick={() => setShowRegPassword(!showRegPassword)}
                            className="absolute right-2 top-1/2 -translate-y-1/2 p-1.5 text-text-tertiary hover:text-text-primary cursor-pointer"
                            aria-label="Toggle password visibility"
                          >
                            {showRegPassword ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
                          </button>
                        </div>
                      </div>

                      <MagneticButton
                        type="submit"
                        disabled={regLoading}
                        className="w-full h-11 rounded-full bg-[#0071e3] hover:bg-[#0077ed] text-text-white font-semibold text-body-2-semibold flex items-center justify-center gap-2 transition-colors shadow-sm disabled:opacity-60"
                      >
                        {regLoading ? (
                          <span className="size-4 border-2 border-white/25 border-t-white rounded-full animate-spin" />
                        ) : (
                          <>
                            <span>Sign Up</span>
                            <ArrowRight className="size-4" />
                          </>
                        )}
                      </MagneticButton>
                    </form>

                    <div className="flex items-center gap-3 py-0.5">
                      <div className="flex-1 border-t border-separator-border" />
                      <span className="text-[11px] text-text-tertiary">or</span>
                      <div className="flex-1 border-t border-separator-border" />
                    </div>

                    <GoogleAuthButton
                      onClick={() => handleGoogleContinue('register')}
                      disabled={regLoading}
                      loading={googleLoading}
                      label="Continue with Google"
                    />

                    <div className="text-center text-caption-1-regular text-text-secondary pt-1">
                      Already have an account?{' '}
                      <button
                        type="button"
                        onClick={() => setMode('login')}
                        className="font-semibold text-[#0071e3] dark:text-[#64d2ff] hover:underline cursor-pointer"
                      >
                        Login
                      </button>
                    </div>
                  </div>
                </div>
              </div>

              {/* ════════════════════════════════════════════════════════
                  DIAGONAL SLIDING WELCOME OVERLAY (Desktop Animated Cut)
                  ════════════════════════════════════════════════════════ */}
              <motion.div
                initial={false}
                animate={{
                  x: isSignUp ? '0%' : '85.185%',
                  clipPath: isSignUp ? leftClip : rightClip,
                }}
                transition={
                  prefersReduced
                    ? { duration: 0 }
                    : { type: 'spring', stiffness: 250, damping: 28, mass: 0.9 }
                }
                className="hidden md:flex absolute inset-y-0 left-0 w-[54%] z-20 flex-col justify-between p-10 text-text-white overflow-hidden"
                style={{
                  background: isDark
                    ? 'linear-gradient(135deg, #091734 0%, #005bb5 52%, #0071e3 100%)'
                    : 'linear-gradient(135deg, #0055ad 0%, #0071e3 54%, #3b82f6 100%)',
                }}
              >
                {/* Subtle diagonal specular edge */}
                <div
                  aria-hidden="true"
                  className="pointer-events-none absolute inset-0 opacity-20"
                  style={{
                    background:
                      'radial-gradient(circle at 25% 20%, rgba(255,255,255,0.45) 0%, transparent 55%)',
                  }}
                />

                <div
                  className={cx(
                    'relative z-10 flex items-center gap-2 text-xs font-semibold tracking-tight text-text-white/90',
                    !isSignUp && 'pl-10',
                  )}
                >
                  <span>LifeSolver</span>
                </div>

                <AnimatePresence mode="wait">
                  <motion.div
                    key={currentMode}
                    initial={prefersReduced ? { opacity: 1 } : { opacity: 0, y: 12 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={prefersReduced ? { opacity: 1 } : { opacity: 0, y: -12 }}
                    transition={{ duration: 0.24, ease: [0.16, 1, 0.3, 1] }}
                    className={cx('relative z-10 space-y-5 max-w-xs', isSignUp ? 'pr-8' : 'pl-12 ml-auto text-right')}
                  >
                    <h2 className="text-3xl lg:text-4xl font-semibold font-apple-display tracking-tight text-text-white leading-tight">
                      {overlayTitle}
                    </h2>
                    <p className="text-body-2-regular text-text-white/85 leading-relaxed">
                      {overlayDescription}
                    </p>
                    <div className={cx('pt-2 flex', isSignUp ? 'justify-start' : 'justify-end')}>
                      <button
                        type="button"
                        onClick={() => setMode(isSignUp ? 'login' : 'register')}
                        className="px-6 py-2.5 rounded-full border border-white/45 bg-white/10 hover:bg-white/20 text-text-white text-body-2-semibold transition-colors cursor-pointer"
                      >
                        {isSignUp ? 'Login' : 'Sign Up'}
                      </button>
                    </div>
                  </motion.div>
                </AnimatePresence>

                <div
                  className={cx(
                    'relative z-10 flex items-center gap-2 text-xs text-text-white/80',
                    isSignUp ? 'justify-start' : 'justify-end',
                  )}
                >
                  <span>Your tasks, notes, and finances in one place.</span>
                </div>
              </motion.div>
            </AstryxSurface>

            {isAuthenticated && showSwitchForm && (
              <div className="text-center">
                <button
                  type="button"
                  onClick={() => setShowSwitchForm(false)}
                  className="text-caption-1-semibold text-[#0071e3] dark:text-[#64d2ff] hover:underline cursor-pointer"
                >
                  ← Return to active session ({user?.email})
                </button>
              </div>
            )}
          </div>
        )}
      </main>

      {/* ── Minimalist Footer ── */}
      <footer className="relative z-10 w-full border-t border-separator-border py-4 px-4 sm:px-6 text-caption-1-regular text-text-secondary">
        <div className="max-w-6xl mx-auto flex flex-col sm:flex-row items-center justify-between gap-3">
          <div>© {new Date().getFullYear()} LifeSolver</div>
          <div className="flex items-center gap-4 text-xs">
            <Link to="/" className="hover:text-text-primary transition-colors">
              Home
            </Link>
            <span>·</span>
            <Link to="/sysadmin" className="hover:text-text-primary transition-colors">
              SysAdmin
            </Link>
          </div>
        </div>
      </footer>
    </div>
  );
};
