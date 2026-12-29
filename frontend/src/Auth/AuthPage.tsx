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
import { PasskeyManagerCard, PasskeyUnlockRow } from './PasskeyCard';
import { AuthField, AuthStatusAlert } from './AuthShell';
import { AuthCardHeader } from './AuthCardHeader';
import { PasswordStrengthMeter } from './PasswordStrengthMeter';
import { cx } from '@/utils/cx';
import { Button } from '@/components/base/buttons/button';
import { LinkButton } from '@/components/base/buttons/link-button';
import { Divider } from '@/components/base/divider/divider';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import {
  ArrowLeft,
  ArrowRight,
  Check,
  CheckCircle2,
  Sun,
  Moon,
  LogOut,
  Wallet,
  Activity,
  Mail,
  Lock,
  ShieldCheck,
  User as UserIcon,
  UserPlus,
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
  const [regConfirmPassword, setRegConfirmPassword] = useState('');
  const [showRegPassword, setShowRegPassword] = useState(false);
  const [showRegConfirm, setShowRegConfirm] = useState(false);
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

    if (regPassword.length < 8) {
      setRegError('Password must be at least 8 characters.');
      return;
    }
    if (regConfirmPassword !== regPassword) {
      setRegError('Passwords do not match.');
      return;
    }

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
      ? 'Start your workspace.'
      : currentMode === 'verify-otp'
        ? 'Check your email.'
        : currentMode === 'forgot-password' || currentMode === 'reset-password'
          ? 'Reset password.'
          : 'Welcome back.';

  const overlayDescription =
    currentMode === 'register'
      ? 'Create your LifeSolver account to bring Planner, Finance, and daily focus into one calm workspace.'
      : currentMode === 'verify-otp'
        ? 'Enter the 6-digit verification code sent to your inbox to continue.'
        : currentMode === 'forgot-password' || currentMode === 'reset-password'
          ? 'Reset your password securely using a 6-digit verification code sent to your email.'
          : 'Sign in to your personal workspace across Planner, Finance, and synced devices.';

  const userInitials = user?.name
    ? user.name.slice(0, 2).toUpperCase()
    : user?.email
      ? user.email.slice(0, 2).toUpperCase()
      : 'U';

  const leftClip = 'polygon(0% 0%, 100% 0%, 84% 100%, 0% 100%)';
  const rightClip = 'polygon(0% 0%, 100% 0%, 100% 100%, 16% 100%)';
  const regPasswordsMatch = regConfirmPassword.length > 0 && regConfirmPassword === regPassword;

  return (
    <div className="ls-landing-root min-h-screen flex flex-col justify-between selection:bg-accent-500/20 selection:text-accent-400 relative overflow-x-hidden font-apple-text transition-colors duration-300">
      {/* ── Architectural Cyan Circuit Backdrop ── */}
      <div className="fixed inset-0 pointer-events-none overflow-hidden z-0" aria-hidden="true">
        <div className="ls-architectural-grid absolute inset-0 opacity-60" />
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
          <circle cx="260" cy="240" r="3.5" fill="#00c5ff" fillOpacity="0.65" />
          <circle cx="1180" cy="240" r="3.5" fill="#00c5ff" fillOpacity="0.65" />
          <circle cx="220" cy="560" r="3.5" fill="#06b6d4" fillOpacity="0.65" />
          <circle cx="1220" cy="560" r="3.5" fill="#06b6d4" fillOpacity="0.65" />
          <defs>
            <linearGradient id="ls-circuit-grad" x1="0" y1="0" x2="1440" y2="800" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stopColor="#06b6d4" stopOpacity="0.06" />
              <stop offset="35%" stopColor="#00c5ff" stopOpacity="0.45" />
              <stop offset="65%" stopColor="#0891b2" stopOpacity="0.45" />
              <stop offset="100%" stopColor="#06b6d4" stopOpacity="0.06" />
            </linearGradient>
          </defs>
        </svg>
        <div
          className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-240 h-130 rounded-full blur-[150px] opacity-45 dark:opacity-30"
          style={{
            background:
              'radial-gradient(ellipse at center, rgba(6, 182, 212, 0.2) 0%, rgba(0, 197, 255, 0.08) 55%, transparent 80%)',
          }}
        />
      </div>

      {/* ── Top Navigation Bar ── */}
      <header className="relative z-20 w-full max-w-6xl mx-auto px-4 sm:px-6 py-4 sm:py-5 flex items-center justify-between">
        <Link
          to="/"
          className="flex items-center gap-2.5 group focus:outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring rounded-xl p-1 -m-1"
          aria-label="Return to LifeSolver home"
        >
          <img
            src={logoImg}
            alt="LifeSolver"
            className="size-9 rounded-xl object-cover border border-accent-500/35 shadow-[0_0_16px_-4px_rgba(6,182,212,0.45)]"
          />
          <span className="font-semibold text-base tracking-tight font-apple-display ls-brand-shimmer">
            LifeSolver
          </span>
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
              <Moon className="size-4 text-accent-600" strokeWidth={1.75} />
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
          <SpotlightCard
            spotlightColor="rgba(6, 182, 212, 0.14)"
            className="relative w-full max-w-md rounded-3xl p-6 sm:p-8 border border-border-button-default bg-background-primary-default/95 dark:bg-background-secondary-default/92 backdrop-blur-2xl shadow-xl"
          >
            <div
              aria-hidden="true"
              className="pointer-events-none absolute top-0 inset-x-0 h-px bg-linear-to-r from-transparent via-accent-400/55 to-transparent"
            />
            <div className="flex items-center gap-2 text-caption-1-semibold text-emerald-500 mb-4">
              <span className="size-2 rounded-full bg-emerald-500" />
              <span>Signed in</span>
            </div>

            <div className="flex items-center gap-3.5 pb-4 border-b border-separator-border">
              <div className="size-12 rounded-2xl overflow-hidden bg-accent-500/12 border border-accent-500/30 flex items-center justify-center font-semibold text-base text-accent-600 dark:text-accent-400 shrink-0">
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
              You&apos;re signed in to your personal workspace and ready to continue.
            </p>

            <div className="mt-5 space-y-2.5">
              <Button
                type="button"
                variant="primary"
                onClick={() => navigate('/dashboard')}
                className="w-full h-11.5 text-body-semibold"
              >
                <span className="inline-flex items-center gap-2">
                  <span>Go to Dashboard</span>
                  <ArrowRight className="size-4" />
                </span>
              </Button>

              <Button
                type="button"
                variant="secondary"
                onClick={() => navigate('/finance')}
                className="w-full h-11"
              >
                <span className="inline-flex items-center gap-2">
                  <Wallet className="size-4 text-accent-500" />
                  <span>Open Finance</span>
                </span>
              </Button>

              <button
                type="button"
                onClick={() => navigate('/sysadmin')}
                className="w-full h-10.5 rounded-full border border-separator-border bg-background-primary-default/70 hover:bg-background-secondary-default text-text-secondary hover:text-text-primary font-medium text-caption-1-semibold flex items-center justify-center gap-2 transition-colors cursor-pointer"
              >
                <Activity className="size-4 text-emerald-500" />
                <span>System Status</span>
              </button>
            </div>

            <div className="mt-5">
              <PasskeyManagerCard />
            </div>

            <div className="mt-5 pt-4 border-t border-separator-border flex items-center justify-between text-caption-1-semibold">
              <LinkButton
                type="button"
                size="xs"
                variant="primary"
                onClick={() => setShowSwitchForm(true)}
              >
                Switch account
              </LinkButton>
              <button
                type="button"
                onClick={logout}
                className="text-rose-500 hover:text-rose-400 flex items-center gap-1 cursor-pointer"
              >
                <LogOut className="size-3.5" />
                <span>Log out</span>
              </button>
            </div>
          </SpotlightCard>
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
                <SegmentedControlItem id="login">Sign in</SegmentedControlItem>
                <SegmentedControlItem id="register">Create account</SegmentedControlItem>
                <SegmentedControlItem id="forgot-password">Recovery</SegmentedControlItem>
              </SegmentedControl>
            </div>

            {/* ── UNIFIED DUAL-PANE BOARDUI + SPOTLIGHT AUTH CONTAINER ── */}
            <SpotlightCard
              spotlightColor="rgba(6, 182, 212, 0.12)"
              className={cx(
                'relative w-full rounded-3xl overflow-hidden md:min-h-146',
                'border border-border-button-default',
                'bg-background-primary-default/95 dark:bg-background-secondary-default/95',
                'backdrop-blur-2xl shadow-xl',
              )}
            >
              {/* Top 1px cyan specular hairline */}
              <div
                aria-hidden="true"
                className="pointer-events-none absolute top-0 inset-x-0 z-30 h-px bg-linear-to-r from-transparent via-accent-400/55 to-transparent"
              />

              <div className="grid grid-cols-1 md:grid-cols-2 md:min-h-146">
                {/* ════════════════════════════════════════════════════════
                    LEFT PANE: SIGN IN / OTP / PASSWORD RECOVERY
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
                      <AuthCardHeader
                        title="Sign in"
                        subtitle="Personal workspace"
                        useOfficialLogo
                      />

                      {loginError && <AuthStatusAlert message={loginError} tone="error" />}

                      <form onSubmit={handleLoginSubmit} className="space-y-4">
                        <AuthField
                          label="Email address"
                          type="email"
                          inputMode="email"
                          autoComplete="email"
                          required
                          disabled={loginLoading || googleLoading}
                          value={loginEmail}
                          onChange={(e) => setLoginEmail(e.target.value)}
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
                              disabled={loginLoading || googleLoading}
                              onClick={() => setMode('forgot-password')}
                            >
                              Forgot password?
                            </LinkButton>
                          }
                          type={showLoginPassword ? 'text' : 'password'}
                          autoComplete="current-password"
                          required
                          disabled={loginLoading || googleLoading}
                          value={loginPassword}
                          onChange={(e) => setLoginPassword(e.target.value)}
                          placeholder="Enter your password"
                          leadingIcon={<Lock className="size-4.5" strokeWidth={1.75} />}
                          trailingAddon={
                            <button
                              type="button"
                              onClick={() => setShowLoginPassword(!showLoginPassword)}
                              className="p-1.5 rounded-lg text-foreground-icon-tertiary hover:text-text-primary transition-colors focus:outline-none cursor-pointer"
                              aria-label={showLoginPassword ? 'Hide password' : 'Show password'}
                            >
                              {showLoginPassword ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
                            </button>
                          }
                        />

                        <label
                          onClick={() => !loginLoading && setKeepLoggedIn(!keepLoggedIn)}
                          className="flex items-center gap-2.5 cursor-pointer select-none text-caption-1-medium text-text-secondary pt-0.5"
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

                        <Button
                          type="submit"
                          variant="primary"
                          disabled={loginLoading || googleLoading}
                          className="w-full h-11.5 text-body-semibold"
                        >
                          {loginLoading ? (
                            <span className="size-4.5 border-2 border-white/25 border-t-white rounded-full animate-spin" />
                          ) : (
                            <span className="inline-flex items-center gap-2">
                              <span>Sign in</span>
                              <ArrowRight className="size-4" />
                            </span>
                          )}
                        </Button>
                      </form>

                      <Divider>
                        <span className="text-caption-1-medium text-text-tertiary">or</span>
                      </Divider>

                      <GoogleAuthButton
                        onClick={() => handleGoogleContinue('login')}
                        disabled={loginLoading}
                        loading={googleLoading}
                        label="Continue with Google"
                      />

                      <PasskeyUnlockRow
                        email={loginEmail}
                        disabled={loginLoading || googleLoading}
                        onSuccess={handleAuthSuccess}
                        onOfflineContinue={() => navigate('/mind')}
                        onError={(msg) => setLoginError(msg)}
                      />

                      <div className="text-center text-body-2-regular text-text-secondary pt-1">
                        New to LifeSolver?{' '}
                        <LinkButton
                          type="button"
                          size="small"
                          variant="primary"
                          onClick={() => setMode('register')}
                        >
                          Create an account
                        </LinkButton>
                      </div>
                    </div>
                  ) : currentMode === 'verify-otp' ? (
                    <div className="max-w-sm mx-auto w-full">
                      <VerifyOtpPage
                        embedded
                        initialEmail={targetEmail}
                        onNavigateLogin={() => setMode('login')}
                        onSuccess={handleAuthSuccess}
                      />
                    </div>
                  ) : currentMode === 'forgot-password' ? (
                    <div className="max-w-sm mx-auto w-full">
                      <ForgotPasswordPage
                        embedded
                        onNavigateLogin={() => setMode('login')}
                        onNavigateResetPassword={(email) => setMode('reset-password', { email })}
                      />
                    </div>
                  ) : (
                    <div className="max-w-sm mx-auto w-full">
                      <ResetPasswordPage
                        embedded
                        initialEmail={targetEmail}
                        onNavigateLogin={() => setMode('login')}
                      />
                    </div>
                  )}
                </div>

                {/* ════════════════════════════════════════════════════════
                    RIGHT PANE: CREATE ACCOUNT
                    ════════════════════════════════════════════════════════ */}
                <div
                  className={cx(
                    'p-6 sm:p-9 lg:p-10 flex flex-col justify-center transition-all duration-300',
                    isSignUp
                      ? 'flex opacity-100 translate-x-0'
                      : 'hidden md:flex md:opacity-0 md:pointer-events-none md:translate-x-4',
                  )}
                >
                  <div className="space-y-4 max-w-sm mx-auto w-full">
                    <AuthCardHeader
                      title="Create your account"
                      subtitle="Set up your personal workspace"
                      useOfficialLogo={false}
                      icon={<UserPlus className="size-5" strokeWidth={1.9} />}
                    />

                    {regError && <AuthStatusAlert message={regError} tone="error" />}

                    <form onSubmit={handleRegisterSubmit} className="space-y-3.5">
                      <AuthField
                        label="Full name"
                        type="text"
                        autoComplete="name"
                        required
                        disabled={regLoading || googleLoading}
                        value={regName}
                        onChange={(e) => setRegName(e.target.value)}
                        placeholder="Alex Morgan"
                        leadingIcon={<UserIcon className="size-4.5" strokeWidth={1.75} />}
                      />

                      <AuthField
                        label="Email address"
                        type="email"
                        inputMode="email"
                        autoComplete="email"
                        required
                        disabled={regLoading || googleLoading}
                        value={regEmail}
                        onChange={(e) => setRegEmail(e.target.value)}
                        placeholder="you@example.com"
                        leadingIcon={<Mail className="size-4.5" strokeWidth={1.75} />}
                      />

                      <AuthField
                        label="Password"
                        type={showRegPassword ? 'text' : 'password'}
                        autoComplete="new-password"
                        required
                        minLength={8}
                        disabled={regLoading || googleLoading}
                        value={regPassword}
                        onChange={(e) => setRegPassword(e.target.value)}
                        placeholder="Minimum 8 characters"
                        leadingIcon={<Lock className="size-4.5" strokeWidth={1.75} />}
                        trailingAddon={
                          <button
                            type="button"
                            onClick={() => setShowRegPassword(!showRegPassword)}
                            className="p-1.5 rounded-lg text-foreground-icon-tertiary hover:text-text-primary transition-colors focus:outline-none cursor-pointer"
                            aria-label={showRegPassword ? 'Hide password' : 'Show password'}
                          >
                            {showRegPassword ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
                          </button>
                        }
                        helperText={<PasswordStrengthMeter password={regPassword} />}
                      />

                      <AuthField
                        label="Confirm password"
                        labelTrailing={
                          regPasswordsMatch ? (
                            <span className="inline-flex items-center gap-1 text-caption-1-semibold text-emerald-500">
                              <CheckCircle2 className="size-3.5" />
                              <span>Matched</span>
                            </span>
                          ) : null
                        }
                        type={showRegConfirm ? 'text' : 'password'}
                        autoComplete="new-password"
                        required
                        disabled={regLoading || googleLoading}
                        value={regConfirmPassword}
                        onChange={(e) => setRegConfirmPassword(e.target.value)}
                        placeholder="Re-enter your password"
                        leadingIcon={<ShieldCheck className="size-4.5" strokeWidth={1.75} />}
                        trailingAddon={
                          <button
                            type="button"
                            onClick={() => setShowRegConfirm(!showRegConfirm)}
                            className="p-1.5 rounded-lg text-foreground-icon-tertiary hover:text-text-primary transition-colors focus:outline-none cursor-pointer"
                            aria-label={showRegConfirm ? 'Hide confirm password' : 'Show confirm password'}
                          >
                            {showRegConfirm ? <EyeOff className="size-4" /> : <Eye className="size-4" />}
                          </button>
                        }
                      />

                      <Button
                        type="submit"
                        variant="primary"
                        disabled={regLoading || googleLoading}
                        className="w-full h-11.5 text-body-semibold mt-1"
                      >
                        {regLoading ? (
                          <span className="size-4.5 border-2 border-white/25 border-t-white rounded-full animate-spin" />
                        ) : (
                          <span className="inline-flex items-center gap-2">
                            <span>Create account</span>
                            <ArrowRight className="size-4" />
                          </span>
                        )}
                      </Button>
                    </form>

                    <Divider>
                      <span className="text-caption-1-medium text-text-tertiary">or</span>
                    </Divider>

                    <GoogleAuthButton
                      onClick={() => handleGoogleContinue('register')}
                      disabled={regLoading}
                      loading={googleLoading}
                      label="Continue with Google"
                    />

                    <div className="text-center text-body-2-regular text-text-secondary pt-1">
                      Already have an account?{' '}
                      <LinkButton
                        type="button"
                        size="small"
                        variant="primary"
                        onClick={() => setMode('login')}
                      >
                        Sign in
                      </LinkButton>
                    </div>
                  </div>
                </div>
              </div>

              {/* ════════════════════════════════════════════════════════
                  DIAGONAL SLIDING CYAN-OBSIDIAN WELCOME OVERLAY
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
                    ? 'linear-gradient(135deg, #061824 0%, #0e7490 54%, #06b6d4 100%)'
                    : 'linear-gradient(135deg, #0e7490 0%, #06b6d4 58%, #22d3ee 100%)',
                }}
              >
                <div
                  aria-hidden="true"
                  className="pointer-events-none absolute inset-0 opacity-25"
                  style={{
                    background:
                      'radial-gradient(circle at 25% 20%, rgba(255,255,255,0.42) 0%, transparent 55%)',
                  }}
                />

                <div
                  className={cx(
                    'relative z-10 flex items-center gap-2.5 text-sm font-semibold tracking-tight text-text-white',
                    !isSignUp && 'pl-10',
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
                    <p className="text-body-2-regular text-text-white/90 leading-relaxed">
                      {overlayDescription}
                    </p>
                    <div className={cx('pt-2 flex', isSignUp ? 'justify-start' : 'justify-end')}>
                      <button
                        type="button"
                        onClick={() => setMode(isSignUp ? 'login' : 'register')}
                        className="px-6 py-2.5 rounded-full border border-white/45 bg-white/12 hover:bg-white/22 text-text-white text-body-2-semibold backdrop-blur-sm transition-colors cursor-pointer"
                      >
                        {isSignUp ? 'Sign in' : 'Create account'}
                      </button>
                    </div>
                  </motion.div>
                </AnimatePresence>

                <div
                  className={cx(
                    'relative z-10 flex items-center gap-2 text-xs text-text-white/85',
                    isSignUp ? 'justify-start' : 'justify-end',
                  )}
                >
                  <span>Your tasks, notes, and finances in one calm place.</span>
                </div>
              </motion.div>
            </SpotlightCard>

            {isAuthenticated && showSwitchForm && (
              <div className="text-center">
                <LinkButton
                  type="button"
                  size="small"
                  variant="primary"
                  onClick={() => setShowSwitchForm(false)}
                >
                  ← Return to active session ({user?.email})
                </LinkButton>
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
