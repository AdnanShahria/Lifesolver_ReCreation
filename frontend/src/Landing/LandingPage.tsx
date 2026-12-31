import React, { useState, useEffect } from 'react';
import { Link } from 'react-router-dom';
import { motion } from 'motion/react';
import {
  RiSparkling2Line,
  RiMenuLine,
  RiCloseLine,
  RiStarFill,
  RiArrowRightSLine,
  RiSunLine,
  RiMoonLine,
  RiStackLine,
  RiDownloadCloud2Line,
} from '@remixicon/react';
import { useAuth } from '../_core/AuthContext';
import { useTheme } from '../_core/ThemeContext';
import { CosmicStarfield } from './components/CosmicStarfield';
import { HeroWindow } from './components/HeroWindow';
import { OrbitFeatureBanner } from './components/OrbitFeatureBanner';
import { MissionVisionTabs } from './components/MissionVisionTabs';
import { VerticalsBento } from './components/VerticalsBento';
import { EquilibriumSimulator } from './components/EquilibriumSimulator';
import { WhyChooseLifeSolver } from './components/WhyChooseLifeSolver';
import { TransformationTable } from './components/TransformationTable';
import { SecurityArchitecture } from './components/SecurityArchitecture';
import { MobileLandingExperience } from './components/MobileLandingExperience';
import { DirectionalReveal, useScrollIntelligence } from './components/MotionReveal';
import { AuthModal } from '../Auth/AuthModal';
import { enableOfflineLocalMode } from '../Auth/passkeyClient';
import logoImg from '../assets/logo-192.png';
import { cx } from '@/utils/cx';
import { Avatar } from '@/components/base/avatar/avatar';
import { Chip } from '@/components/base/badges/chip';
import { StatusDot } from '@/components/base/badges/status-dot';
import { Button } from '@/components/base/buttons/button';
import { IconButton } from '@/components/base/buttons/icon-button';
import { LinkButton } from '@/components/base/buttons/link-button';
import { Divider } from '@/components/base/divider/divider';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';

const SECTION_ORDER = ['orbit-ai', 'mission-vision', 'features', 'simulator', 'why'];
const MOBILE_SECTION_ORDER = ['m-cockpit', 'm-orbit', 'm-services', 'm-compare', 'm-security'];

function useIsMobileViewport(): boolean {
  const [isMobile, setIsMobile] = useState<boolean>(() =>
    typeof window !== 'undefined' ? window.matchMedia('(max-width: 767px)').matches : false,
  );

  useEffect(() => {
    const mq = window.matchMedia('(max-width: 767px)');
    const onChange = (e: MediaQueryListEvent) => setIsMobile(e.matches);
    setIsMobile(mq.matches);
    mq.addEventListener('change', onChange);
    return () => mq.removeEventListener('change', onChange);
  }, []);

  return isMobile;
}

interface LandingPageProps {
  onEnterDashboard?: () => void;
}

export const LandingPage: React.FC<LandingPageProps> = ({ onEnterDashboard }) => {
  const { isAuthenticated, user } = useAuth();
  const { theme, toggleTheme } = useTheme();
  const isMobile = useIsMobileViewport();
  const [avatarError, setAvatarError] = useState(false);

  useEffect(() => {
    setAvatarError(false);
  }, [user?.avatarUrl]);

  const userInitials = user?.name
    ? user.name.slice(0, 2).toUpperCase()
    : user?.email
      ? user.email.slice(0, 2).toUpperCase()
      : 'U';

  const {
    scrollDirection,
    isScrolled,
    scrollProgress,
    activeSection,
    setActiveSection,
  } = useScrollIntelligence(isMobile ? MOBILE_SECTION_ORDER : SECTION_ORDER);

  const [isAuthOpen, setIsAuthOpen] = useState(false);
  const [authMode, setAuthMode] = useState<'login' | 'register'>('login');
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);

  const openLogin = () => {
    setAuthMode('login');
    setIsAuthOpen(true);
  };

  const openRegister = () => {
    setAuthMode('register');
    setIsAuthOpen(true);
  };

  const scrollTo = (id: string) => {
    setMobileMenuOpen(false);
    setActiveSection(id);
    const element = document.getElementById(id);
    if (element) {
      element.scrollIntoView({ behavior: 'smooth' });
    }
  };

  const handleGetStarted = () => {
    if (isAuthenticated && onEnterDashboard) {
      onEnterDashboard();
    } else {
      openRegister();
    }
  };

  const navItems = [
    { id: 'features', label: 'Features' },
    { id: 'orbit-ai', label: 'Orbit AI', withSparkle: true },
    { id: 'mission-vision', label: 'Philosophy' },
    { id: 'simulator', label: 'Time Saved' },
    { id: 'why', label: 'Privacy' },
  ];

  const mobileNavItems = [
    { id: 'm-cockpit', label: 'Overview' },
    { id: 'm-orbit', label: 'Orbit AI' },
    { id: 'm-services', label: 'Features' },
    { id: 'm-compare', label: 'Compare' },
    { id: 'm-security', label: 'Privacy' },
  ];

  const testimonials = [
    {
      quote:
        'Before LifeSolver, my calendar was in one app, tasks in another, finances in spreadsheets, and workouts in notes. Putting everything in one place gave me back 15 hours of calm focus every week.',
      initials: 'DR',
      color: 'neutral' as const,
      name: 'David Rao',
      role: 'Founder & CEO',
    },
    {
      quote:
        'Having a private vault gave me complete peace of mind for clinical research notes and family documents. And Orbit AI actually helps adjust my day instead of just giving generic advice.',
      initials: 'SL',
      color: 'blue' as const,
      name: 'Dr. Sarah Lin, MD',
      role: 'Medical Director & Researcher',
    },
    {
      quote:
        'Being able to plan my entire week on long-haul flights without Wi-Fi — and having every note and task update automatically when I land — makes traveling effortless.',
      initials: 'MV',
      color: 'pink' as const,
      name: 'Marcus Vance',
      role: 'Product Strategist',
    },
  ];

  return (
    <div
      id="top"
      className="ls-landing-root min-h-screen selection:bg-accent-500/20 selection:text-accent-600 relative overflow-x-hidden font-sans transition-colors duration-300"
    >
      {/* ── 0. SCROLL PROGRESS HAIRLINE ─────────── */}
      <div
        className="fixed top-0 left-0 h-0.5 bg-accent-500 z-60 pointer-events-none transition-[width] duration-150"
        style={{ width: `${scrollProgress}%` }}
      />

      {/* ── 1. ARCHITECTURAL BACKGROUND GROUND ── */}
      <CosmicStarfield />

      {/* ── 2. INTELLIGENT FLOATING NAVIGATION CAPSULE ───────────────── */}
      <header className="fixed top-0 left-0 right-0 z-50 pt-3 sm:pt-4 px-4 sm:px-6 pointer-events-none">
        <div
          className={cx(
            'mx-auto pointer-events-auto w-full transition-[max-width] duration-300 ease-[cubic-bezier(0.16,1,0.3,1)]',
            isScrolled && scrollDirection === 'down' ? 'max-w-5xl' : 'max-w-6xl',
          )}
        >
          <motion.nav
            animate={{
              paddingTop: isScrolled && scrollDirection === 'down' ? 7 : 10,
              paddingBottom: isScrolled && scrollDirection === 'down' ? 7 : 10,
            }}
            transition={{ duration: 0.25, ease: [0.16, 1, 0.3, 1] }}
            className={cx(
              'ls-nav-capsule rounded-full px-4 sm:px-5 flex items-center justify-between transition-shadow duration-300',
              isScrolled && 'is-scrolled',
            )}
          >
            {/* Brand Mark */}
            <button
              type="button"
              onClick={() => window.scrollTo({ top: 0, behavior: 'smooth' })}
              className="flex items-center gap-2.5 cursor-pointer group shrink-0 text-left"
            >
              <img
                src={logoImg}
                alt="LifeSolver Logo"
                className="size-8 rounded-xl object-cover border border-border-button-default"
              />
              <div className="flex items-baseline gap-1.5">
                <span className="font-semibold text-headline-semibold tracking-tight font-apple-display text-text-primary">
                  LifeSolver
                </span>
                <span className="text-caption-2-semibold text-accent-600 font-mono">
                  v3.2
                </span>
              </div>
            </button>

            {/* Desktop Navigation Links with Gliding Active Pill */}
            <div className="hidden md:flex items-center gap-1">
              {navItems.map((item) => {
                const isActive = activeSection === item.id;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => scrollTo(item.id)}
                    className={cx(
                      'relative px-3.5 py-1.5 rounded-full text-caption-1-medium transition-colors duration-150 flex items-center gap-1.5 cursor-pointer',
                      isActive
                        ? 'text-text-primary font-semibold'
                        : 'text-text-secondary hover:text-text-primary',
                    )}
                  >
                    {isActive && (
                      <motion.span
                        layoutId="ls-active-nav-pill"
                        transition={{ type: 'spring', stiffness: 420, damping: 32 }}
                        className="absolute inset-0 rounded-full bg-text-primary/8 dark:bg-white/12 -z-10"
                      />
                    )}
                    {item.withSparkle && (
                      <RiSparkling2Line className="size-3.5 text-accent-600" aria-hidden />
                    )}
                    <span>{item.label}</span>
                  </button>
                );
              })}
            </div>

            {/* Header Actions (BoardUI Controls) */}
            <div className="hidden md:flex items-center gap-2">
              <a
                href="/api/system/download-apk"
                download="LifeSolver-latest.apk"
                title="Download Android App (APK)"
                aria-label="Download Android APK"
                className="inline-flex size-8 items-center justify-center rounded-full text-text-secondary hover:text-text-primary hover:bg-text-primary/8 transition-colors"
              >
                <RiDownloadCloud2Line className="size-4" aria-hidden />
              </a>

              <button
                type="button"
                onClick={(e) => toggleTheme({ clientX: e.clientX, clientY: e.clientY })}
                className="inline-flex size-8 items-center justify-center rounded-full text-text-secondary hover:text-text-primary hover:bg-text-primary/8 transition-colors cursor-pointer"
                title={theme === 'dark' ? 'Switch to Light Mode' : 'Switch to Dark Mode'}
                aria-label="Toggle theme appearance"
              >
                {theme === 'dark' ? (
                  <RiSunLine className="size-4 transition-transform duration-300 hover:rotate-45" aria-hidden />
                ) : (
                  <RiMoonLine className="size-4 transition-transform duration-300 hover:-rotate-12" aria-hidden />
                )}
              </button>

              {isAuthenticated && user ? (
                <Link
                  to="/dashboard"
                  className="inline-flex items-center gap-2 pl-1.5 pr-3.5 py-1 rounded-full bg-accent-600 hover:bg-accent-700 text-white text-body-2-semibold transition-colors shadow-xs"
                >
                  <span className="size-6 rounded-full overflow-hidden bg-white/20 flex items-center justify-center text-[10px] font-bold shrink-0">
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
                  </span>
                  <span>Dashboard</span>
                </Link>
              ) : (
                <>
                  <Link
                    to="/auth?mode=login"
                    className="px-3 py-1.5 text-body-2-medium text-text-secondary hover:text-text-primary rounded-full transition-colors"
                  >
                    Sign In
                  </Link>

                  <Link to="/auth?mode=register">
                    <Button variant="primary" size="small" className="rounded-full px-4">
                      Get Started
                    </Button>
                  </Link>
                </>
              )}
            </div>

            {/* Mobile Actions (Clean Logo + Single Menu Trigger — zero crowding) */}
            <div className="flex md:hidden items-center gap-1.5">
              {isAuthenticated && user && (
                <Link
                  to="/dashboard"
                  className="inline-flex items-center gap-1.5 pl-1 pr-2.5 py-1 rounded-full bg-accent-600 hover:bg-accent-700 text-white text-caption-1-semibold transition-colors"
                >
                  <span className="size-5 rounded-full overflow-hidden bg-white/20 flex items-center justify-center text-[9px] font-bold shrink-0">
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
                  </span>
                  <span>Dashboard</span>
                </Link>
              )}
              <IconButton
                size="small"
                icon={mobileMenuOpen ? RiCloseLine : RiMenuLine}
                onClick={() => setMobileMenuOpen(!mobileMenuOpen)}
                aria-label="Toggle navigation"
              />
            </div>
          </motion.nav>

          {/* Mobile Drawer */}
          {mobileMenuOpen && (
            <div className="td-popover-enter md:hidden mt-2 p-4 ls-nav-capsule rounded-2xl space-y-1.5 pointer-events-auto">
              {(isMobile ? mobileNavItems : navItems).map((item) => (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => scrollTo(item.id)}
                  className={cx(
                    'block w-full text-left px-3.5 py-2.5 rounded-xl text-body-2-medium transition-colors',
                    activeSection === item.id
                      ? 'bg-background-secondary-default text-text-primary font-semibold'
                      : 'text-text-secondary hover:text-text-primary',
                  )}
                >
                  {item.label}
                </button>
              ))}
              <div className="pt-3 mt-2 border-t border-separator-border flex items-center justify-between gap-3">
                <button
                  type="button"
                  onClick={(e) => toggleTheme({ clientX: e.clientX, clientY: e.clientY })}
                  className="inline-flex items-center gap-2 px-3 py-2 rounded-xl bg-background-secondary-default text-body-2-medium text-text-primary cursor-pointer"
                >
                  {theme === 'dark' ? (
                    <>
                      <RiSunLine className="size-4 text-status-yellow-text" aria-hidden />
                      <span>Light mode</span>
                    </>
                  ) : (
                    <>
                      <RiMoonLine className="size-4 text-accent-600" aria-hidden />
                      <span>Dark mode</span>
                    </>
                  )}
                </button>

                {isAuthenticated && user ? (
                  <Link
                    to="/dashboard"
                    onClick={() => setMobileMenuOpen(false)}
                    className="flex-1 inline-flex items-center justify-center gap-2 px-4 py-2 rounded-full bg-accent-600 hover:bg-accent-700 text-white text-body-2-semibold transition-colors"
                  >
                    <span className="size-5 rounded-full overflow-hidden bg-white/20 flex items-center justify-center text-[9px] font-bold shrink-0">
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
                    </span>
                    <span>Dashboard</span>
                  </Link>
                ) : (
                  <Link
                    to="/auth?mode=login"
                    onClick={() => setMobileMenuOpen(false)}
                    className="flex-1"
                  >
                    <Button variant="primary" size="small" className="w-full rounded-full">
                      Sign In
                    </Button>
                  </Link>
                )}
              </div>
            </div>
          )}
        </div>
      </header>

      {/* ── DEDICATED ULTRA-COMPACT MOBILE EXPERIENCE (< 768px) ─── */}
      {isMobile ? (
        <MobileLandingExperience
          onGetStarted={handleGetStarted}
          onOpenRegister={openRegister}
          scrollTo={scrollTo}
        />
      ) : (
        <>
      {/* ── 3. HERO EXPERIENCE (ASYMMETRIC EDITORIAL SPLIT) ─── */}
      <section className="pt-24 sm:pt-32 lg:pt-36 pb-10 sm:pb-16 lg:pb-24 relative z-10">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-8 lg:gap-10 xl:gap-12 items-center">
            {/* Left Column: Editorial Headline & Conversion */}
            <DirectionalReveal
              immediate
              direction="left"
              scrollDirection={scrollDirection}
              className="lg:col-span-5 w-full min-w-0 flex flex-col items-center lg:items-start text-center lg:text-left space-y-6"
            >
              <div className="ls-orbit-border inline-flex items-center gap-2 px-3.5 py-1.5 rounded-full bg-background-primary-default/80 text-caption-1-medium text-text-secondary shrink-0">
                <RiStackLine className="size-3.5 text-accent-600" aria-hidden />
                <span>All-in-One Life Workspace</span>
              </div>

              <div className="space-y-3 w-full">
                <h1 className="text-display-2-semibold sm:text-display-1-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.06]">
                  LifeSolver
                </h1>
                <p className="text-title-2-medium sm:text-title-1-medium text-text-secondary font-apple-display leading-snug">
                  One calm workspace for your schedule, money, notes, and goals.
                </p>
              </div>

              <p className="text-headline-regular text-text-secondary max-w-xl leading-relaxed">
                Replace 8 scattered apps with one private, effortless home for daily planning, budgets, learning, and habits — guided by Orbit, your personal AI assistant.
              </p>

              {/* Primary & Secondary BoardUI Actions */}
              <div className="flex flex-col sm:flex-row items-center justify-center lg:justify-start gap-3 pt-1 w-full sm:w-auto">
                <Button
                  variant="primary"
                  size="medium"
                  trailingIcon={RiArrowRightSLine}
                  onClick={handleGetStarted}
                  className="w-full sm:w-auto rounded-full px-7 h-11"
                >
                  Get Started Free
                </Button>

                <Button
                  variant="secondary"
                  size="medium"
                  onClick={openLogin}
                  className="w-full sm:w-auto rounded-full px-6 h-11"
                >
                  Sign In
                </Button>

                <Link
                  to="/mind"
                  onClick={() => enableOfflineLocalMode()}
                  className="w-full sm:w-auto inline-flex items-center justify-center gap-1.5 rounded-full px-4 h-11 text-body-2-semibold text-text-secondary hover:text-text-primary border border-dashed border-separator-border hover:border-accent-500/40 hover:bg-background-secondary-default/80 transition-colors"
                >
                  <StatusDot color="green" />
                  <span>Try Offline · Local Mode</span>
                </Link>
              </div>

              {/* Quiet Metadata Line */}
              <div className="text-caption-2-medium text-text-tertiary pt-1 flex items-center justify-center lg:justify-start gap-2 shrink-0">
                <StatusDot color="green" />
                <span>No credit card · Hard Passkey ready · Works offline with no database</span>
              </div>
            </DirectionalReveal>

            {/* Right Column: Interactive Cockpit Window */}
            <DirectionalReveal
              immediate
              direction="right"
              scrollDirection={scrollDirection}
              delay={0.08}
              className="lg:col-span-7 w-full min-w-0"
            >
              <HeroWindow />
            </DirectionalReveal>
          </div>
        </div>
      </section>

      {/* ── 4. ORBIT AI FEATURE WORKBENCH ─────────── */}
      <OrbitFeatureBanner scrollDirection={scrollDirection} />

      {/* ── 5. MISSION & VISION TABBED DOCTRINE ──── */}
      <MissionVisionTabs scrollDirection={scrollDirection} />

      {/* ── 6. THE 8 CORE VERTICALS BENTO MATRIX ───── */}
      <VerticalsBento scrollDirection={scrollDirection} />

      {/* ── 7. INTERACTIVE LIFE EQUILIBRIUM SIMULATOR ─────────── */}
      <EquilibriumSimulator onOpenAuth={openRegister} scrollDirection={scrollDirection} />

      {/* ── 8. WHY CHOOSE LIFESOLVER ─────────────────────────── */}
      <WhyChooseLifeSolver scrollDirection={scrollDirection} />

      {/* ── 9. INSTITUTIONAL SECURITY & EDGE CRYPTO RIGOR ─────── */}
      <SecurityArchitecture scrollDirection={scrollDirection} />

      {/* ── 10. THE BEFORE/AFTER TRANSFORMATION MATRIX ────────── */}
      <TransformationTable scrollDirection={scrollDirection} />

      {/* ── 11. OPERATOR ENDORSEMENTS ────────── */}
      <section className="ls-section-rule py-12 sm:py-24 relative">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8">
          <DirectionalReveal
            direction="auto"
            scrollDirection={scrollDirection}
            className="text-center max-w-3xl mx-auto mb-8 sm:mb-14 space-y-3 sm:space-y-4"
          >
            <Chip variant="subtle" color="blue" className="inline-flex items-center gap-1.5 rounded-full px-3">
              <RiStarFill className="size-3.5" aria-hidden />
              <span>Customer Stories</span>
            </Chip>
            <h2 className="text-title-1-semibold sm:text-display-2-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.12]">
              Loved by busy people who want clarity, not clutter.
            </h2>
            <p className="text-body-regular sm:text-headline-regular text-text-secondary leading-relaxed">
              See how founders, doctors, and professionals simplified their everyday routine with LifeSolver.
            </p>
          </DirectionalReveal>

          <div className="grid grid-cols-1 md:grid-cols-3 gap-3.5 sm:gap-5">
            {testimonials.map((t, idx) => {
              const dir = idx === 0 ? 'left' : idx === 2 ? 'right' : 'auto';
              return (
                <DirectionalReveal
                  key={idx}
                  direction={dir}
                  scrollDirection={scrollDirection}
                  delay={idx * 0.06}
                  className="flex"
                >
                  <SpotlightCard
                    spotlightColor="rgba(59, 130, 246, 0.06)"
                    className="group ls-top-sweep w-full rounded-2xl sm:rounded-3xl ls-surface-card p-5 sm:p-6 flex flex-col justify-between gap-4 sm:gap-5"
                  >
                    <p className="font-apple-serif text-body-regular sm:text-headline-regular text-text-primary leading-relaxed">
                      "{t.quote}"
                    </p>
                    <div className="pt-3.5 border-t border-separator-border flex items-center gap-3">
                      <Avatar size="md" color={t.color} initials={t.initials} />
                      <div className="min-w-0">
                        <div className="text-body-2-semibold text-text-primary truncate">{t.name}</div>
                        <div className="text-caption-2-medium text-text-secondary font-mono truncate">{t.role}</div>
                      </div>
                    </div>
                  </SpotlightCard>
                </DirectionalReveal>
              );
            })}
          </div>
        </div>
      </section>

      {/* ── 12. FINAL CALL TO ACTION STAGE ─────────────────────────── */}
      <section className="ls-section-rule py-12 sm:py-20 relative">
        <DirectionalReveal
          direction="auto"
          scrollDirection={scrollDirection}
          className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8"
        >
          <SpotlightCard
            spotlightColor="rgba(59, 130, 246, 0.09)"
            className="ls-surface-card ls-top-sweep rounded-3xl p-6 sm:p-12 text-center relative overflow-hidden"
          >
            <div className="relative z-10 space-y-5">
              <Chip variant="subtle" color="neutral" className="inline-flex items-center gap-1.5 rounded-full px-3">
                <RiStackLine className="size-3.5 text-accent-600" aria-hidden />
                <span>Ready when you are</span>
              </Chip>

              <h2 className="text-title-1-semibold sm:text-display-2-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.12]">
                Bring calm and clarity to every single day.
              </h2>

              <p className="text-body-regular sm:text-headline-regular text-text-secondary max-w-lg mx-auto leading-relaxed">
                Start using LifeSolver today and bring your schedule, goals, notes, and budget into one peaceful home.
              </p>

              <div className="pt-1 flex flex-col sm:flex-row items-center justify-center gap-3">
                <Button
                  variant="primary"
                  size="medium"
                  trailingIcon={RiArrowRightSLine}
                  onClick={openRegister}
                  className="w-full sm:w-auto rounded-full px-7 h-11"
                >
                  Create Free Account
                </Button>

                <Button
                  variant="secondary"
                  size="medium"
                  onClick={openLogin}
                  className="w-full sm:w-auto rounded-full px-6 h-11"
                >
                  Sign In
                </Button>
              </div>

              <div className="text-caption-2-medium text-text-tertiary">
                Private & ad-free · No credit card required · Works on all devices
              </div>
            </div>
          </SpotlightCard>
        </DirectionalReveal>
      </section>

      {/* ── 13. ARCHITECTURAL FOOTER ─────────── */}
      <footer className="border-t border-separator-border py-10 sm:py-14 relative z-10 bg-background-secondary-default/60 text-caption-1-regular">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="grid grid-cols-2 md:grid-cols-4 gap-6 sm:gap-8 mb-8 sm:mb-12">
            {/* Col 1: Brand Identity */}
            <div className="space-y-3 col-span-2 md:col-span-1">
              <div className="flex items-center gap-3">
                <img
                  src={logoImg}
                  alt="LifeSolver Logo"
                  className="size-10 rounded-2xl object-cover border border-border-button-default"
                />
                <div>
                  <div className="flex items-baseline gap-1.5">
                    <span className="font-semibold text-text-primary text-headline-semibold font-apple-display tracking-tight">
                      LifeSolver
                    </span>
                  </div>
                  <div className="text-caption-2-medium text-text-tertiary">
                    Your All-in-One Life App
                  </div>
                </div>
              </div>
              <p className="text-text-secondary leading-relaxed text-caption-1-regular">
                One calm workspace bringing together your daily planner, notes, budgets, habits, focus timer, and private vault — guided by Orbit AI.
              </p>
            </div>

            {/* Col 2: Features */}
            <div className="space-y-3">
              <div className="font-semibold text-text-primary text-caption-1-semibold">
                Features
              </div>
              <ul className="space-y-2 text-text-secondary text-caption-1-regular">
                {[
                  'Daily Planner',
                  'Notes & Flashcards',
                  'Money & Budgets',
                  'Health & Habits',
                  'Focus Timer',
                  'Private Document Vault',
                ].map((label) => (
                  <li key={label}>
                    <LinkButton
                      variant="secondary"
                      size="xs"
                      onClick={() => scrollTo('features')}
                    >
                      {label}
                    </LinkButton>
                  </li>
                ))}
              </ul>
            </div>

            {/* Col 3: Product */}
            <div className="space-y-3">
              <div className="font-semibold text-text-primary text-caption-1-semibold">
                Product
              </div>
              <ul className="space-y-2 text-text-secondary text-caption-1-regular">
                <li>
                  <LinkButton variant="secondary" size="xs" onClick={() => scrollTo('orbit-ai')}>
                    Orbit AI Assistant
                  </LinkButton>
                </li>
                <li>
                  <LinkButton variant="secondary" size="xs" onClick={() => scrollTo('why')}>
                    Privacy & Safety
                  </LinkButton>
                </li>
                <li>
                  <LinkButton variant="secondary" size="xs" onClick={() => scrollTo('simulator')}>
                    Time-Saved Calculator
                  </LinkButton>
                </li>
                <li>
                  <Link
                    to="/auth?mode=login"
                    className="text-accent-600 hover:underline underline-offset-3 text-caption-1-semibold inline-flex items-center gap-1"
                  >
                    <span>Sign In</span>
                    <span aria-hidden="true">→</span>
                  </Link>
                </li>
                <li>
                  <Link
                    to="/auth?mode=register"
                    className="text-text-secondary hover:text-text-primary hover:underline underline-offset-3 text-caption-1-medium inline-flex items-center gap-1"
                  >
                    <span>Create Free Account</span>
                    <span aria-hidden="true">→</span>
                  </Link>
                </li>
                <li>
                  <a
                    href="/api/system/download-apk"
                    download="LifeSolver-latest.apk"
                    className="text-text-secondary hover:text-text-primary hover:underline underline-offset-3 text-caption-1-medium inline-flex items-center gap-1.5"
                  >
                    <span>Download Android APK</span>
                    <span className="px-1.5 py-0.5 rounded bg-accent-600/15 text-accent-600 text-[10px] font-semibold">
                      Latest v3.2.2
                    </span>
                  </a>
                </li>
              </ul>
            </div>

            {/* Col 4: Built for You */}
            <div className="space-y-3 col-span-2 md:col-span-1">
              <div className="font-semibold text-text-primary text-caption-1-semibold">
                Built for Everyday Life
              </div>
              <p className="text-text-secondary leading-relaxed text-caption-2-regular">
                Private, ad-free, and ready wherever you go — phone, tablet, or desktop, online or offline.
              </p>
              <div className="pt-1 text-status-lime-text text-caption-2-medium flex items-center gap-2">
                <StatusDot color="green" />
                <span>All services running smoothly</span>
              </div>
            </div>
          </div>

          <Divider variant="single" className="mb-8" />

          <div className="flex flex-col sm:flex-row items-center justify-between text-caption-2-medium text-text-tertiary gap-4">
            <div>
              © {new Date().getFullYear()} LifeSolver by Orbit SaaS (
              <a
                href="https://orbitsaas.cloud"
                target="_blank"
                rel="noopener noreferrer"
                className="hover:text-text-primary underline underline-offset-2"
              >
                orbitsaas.cloud
              </a>
              ). All rights reserved.
            </div>
            <div className="flex flex-wrap items-center gap-3">
              <span className="text-text-secondary">Works Offline</span>
              <span>·</span>
              <span className="text-text-secondary">Private Vault</span>
              <span>·</span>
              <span className="text-text-secondary">Ad-Free Forever</span>
            </div>
          </div>
        </div>
      </footer>
        </>
      )}

      {/* ── 14. AUTHENTICATION DIALOG ────────── */}
      <AuthModal
        isOpen={isAuthOpen}
        onClose={() => setIsAuthOpen(false)}
        initialMode={authMode}
        onSuccess={onEnterDashboard}
      />
    </div>
  );
};
