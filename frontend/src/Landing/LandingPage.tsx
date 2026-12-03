import React, { useState, useEffect } from 'react';
import { Link, useNavigate } from 'react-router-dom';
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
import { AuthModal } from '../Auth/AuthModal';
import logoImg from '../assets/logo-192.png';
import { cx } from '@/utils/cx';
import { Avatar } from '@/components/base/avatar/avatar';
import { Chip } from '@/components/base/badges/chip';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { MagneticButton } from '@/components/libraries/obsidian/MagneticButton';
import {
  Sparkles,
  Menu,
  X,
  Star,
  ChevronRight,
  Sun,
  Moon,
  Layers,
} from 'lucide-react';

interface LandingPageProps {
  onEnterDashboard?: () => void;
}

export const LandingPage: React.FC<LandingPageProps> = ({ onEnterDashboard }) => {
  const { isAuthenticated, loginWithCredentials } = useAuth();
  const navigate = useNavigate();
  const { theme, toggleTheme } = useTheme();

  const [isScrolled, setIsScrolled] = useState(false);
  const [scrollProgress, setScrollProgress] = useState(0);
  const [activeSection, setActiveSection] = useState('features');

  useEffect(() => {
    const handleScroll = () => {
      const scrollY = window.scrollY;
      setIsScrolled(scrollY > 20);

      const winHeight = document.documentElement.scrollHeight - window.innerHeight;
      if (winHeight > 0) {
        setScrollProgress((scrollY / winHeight) * 100);
      }

      const sections = ['why', 'simulator', 'mission-vision', 'orbit-ai', 'features'];
      let found = false;
      for (const section of sections) {
        const el = document.getElementById(section);
        if (el) {
          const rect = el.getBoundingClientRect();
          if (rect.top <= 250 && rect.bottom >= 120) {
            setActiveSection(section);
            found = true;
            break;
          }
        }
      }
      if (!found && scrollY < 250) {
        setActiveSection('features');
      }
    };

    window.addEventListener('scroll', handleScroll, { passive: true });
    return () => window.removeEventListener('scroll', handleScroll);
  }, []);

  useEffect(() => {
    const observer = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add('in-view');
          }
        });
      },
      { threshold: 0.08, rootMargin: '0px 0px -40px 0px' },
    );

    const revealElements = document.querySelectorAll('.apple-scroll-reveal');
    revealElements.forEach((el) => observer.observe(el));

    return () => observer.disconnect();
  }, []);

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

  const handleDevQuickSignIn = async () => {
    try {
      await loginWithCredentials('adnan@orbit.dev', 'Password123!');
      if (onEnterDashboard) {
        onEnterDashboard();
      } else {
        navigate('/dashboard');
      }
    } catch {
      openLogin();
    }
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
    { id: 'mission-vision', label: 'Ethos' },
    { id: 'simulator', label: 'Equilibrium' },
    { id: 'why', label: 'Why' },
  ];

  const testimonials = [
    {
      quote:
        'Before LifeSolver, my calendar was in Google, tasks in Linear, finances in QuickBooks, and workouts in a notes app. Unifying everything restored at least 15 hours of deep clarity each week.',
      initials: 'DR',
      color: 'neutral' as const,
      name: 'David Rao',
      role: 'Founder & CEO · Series B AI Infra',
    },
    {
      quote:
        'The client-side AES-256 vault gave me the security confidence to store sensitive IP and clinical research notes. And Orbit AI executes cross-module actions instead of just chatting.',
      initials: 'SL',
      color: 'blue' as const,
      name: 'Dr. Sarah Lin, MD',
      role: 'Neurosurgeon & Clinical Researcher',
    },
    {
      quote:
        'The offline-first SQLite synchronization is an engineering triumph. I can plan on long-haul flights without Wi-Fi, and every state change reconciles deterministically when I land.',
      initials: 'MV',
      color: 'pink' as const,
      name: 'Marcus Vance',
      role: 'Principal Systems Architect',
    },
  ];

  return (
    <div className="ls-landing-root min-h-screen selection:bg-[#0071e3]/20 selection:text-[#0071e3] relative overflow-x-hidden font-apple-text transition-colors duration-300">
      {/* ── 0. SCROLL PROGRESS HAIRLINE ─────────── */}
      <div
        className="fixed top-0 left-0 h-0.5 bg-[#0071e3] z-60 pointer-events-none transition-[width] duration-150"
        style={{ width: `${scrollProgress}%` }}
      />

      {/* ── 1. ARCHITECTURAL BACKGROUND GROUND ── */}
      <CosmicStarfield />

      {/* ── 2. QUIET FLOATING NAVIGATION CAPSULE ───────────────── */}
      <header className="fixed top-0 left-0 right-0 z-50 pt-3 sm:pt-4 px-4 sm:px-6 pointer-events-none">
        <div className="mx-auto pointer-events-auto w-full max-w-6xl">
          <nav
            className={cx(
              'ls-nav-capsule rounded-full px-4 sm:px-5 py-2.5 flex items-center justify-between transition-all duration-300',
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
                <span className="font-semibold text-base tracking-tight font-apple-display text-text-primary">
                  LifeSolver
                </span>
                <span className="text-[11px] text-[#0071e3] dark:text-[#64d2ff] font-mono font-semibold">
                  v3.2
                </span>
              </div>
            </button>

            {/* Desktop Navigation Links */}
            <div className="hidden md:flex items-center gap-1">
              {navItems.map((item) => {
                const isActive = activeSection === item.id;
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => scrollTo(item.id)}
                    className={cx(
                      'px-3.5 py-1.5 rounded-full text-caption-1-medium transition-colors duration-150 flex items-center gap-1.5 cursor-pointer',
                      isActive
                        ? 'bg-background-secondary-default text-text-primary border border-border-button-default font-semibold'
                        : 'text-text-secondary hover:text-text-primary border border-transparent',
                    )}
                  >
                    {item.withSparkle && (
                      <Sparkles
                        className="size-3 text-[#0071e3] dark:text-[#64d2ff]"
                        strokeWidth={1.75}
                      />
                    )}
                    <span>{item.label}</span>
                  </button>
                );
              })}
            </div>

            {/* Header Actions */}
            <div className="hidden sm:flex items-center gap-2.5">
              <button
                type="button"
                onClick={toggleTheme}
                className="p-2 rounded-full bg-background-secondary-default hover:bg-background-tertiary-default text-text-secondary hover:text-text-primary border border-border-button-default transition-colors cursor-pointer"
                title={theme === 'dark' ? 'Switch to Light Mode' : 'Switch to Dark Mode'}
                aria-label="Toggle theme appearance"
              >
                {theme === 'dark' ? (
                  <Sun className="size-4 text-amber-400" strokeWidth={1.75} />
                ) : (
                  <Moon className="size-4 text-[#0071e3]" strokeWidth={1.75} />
                )}
              </button>

              <Link
                to="/auth?mode=login"
                className="px-3.5 py-1.5 text-caption-1-medium text-text-secondary hover:text-text-primary rounded-full transition-colors"
              >
                Sign In
              </Link>

              <Link
                to="/auth?mode=register"
                className="px-4 py-2 rounded-full bg-[#0071e3] hover:bg-[#0077ed] text-text-white text-caption-1-semibold tracking-tight transition-colors shadow-xs"
              >
                Get Started
              </Link>
            </div>

            {/* Mobile Actions */}
            <div className="flex sm:hidden items-center gap-2">
              <button
                type="button"
                onClick={toggleTheme}
                className="p-1.5 rounded-full bg-background-secondary-default text-text-secondary border border-border-button-default"
                aria-label="Toggle theme appearance"
              >
                {theme === 'dark' ? (
                  <Sun className="size-4 text-amber-400" />
                ) : (
                  <Moon className="size-4 text-[#0071e3]" />
                )}
              </button>

              <button
                type="button"
                onClick={handleGetStarted}
                className="px-3 py-1.5 rounded-full bg-[#0071e3] text-text-white text-caption-1-semibold"
              >
                Get Started
              </button>

              <button
                type="button"
                onClick={() => setMobileMenuOpen(!mobileMenuOpen)}
                className="p-1.5 rounded-lg text-text-primary"
                aria-label="Toggle navigation"
              >
                {mobileMenuOpen ? <X className="size-5" /> : <Menu className="size-5" />}
              </button>
            </div>
          </nav>

          {/* Mobile Drawer */}
          {mobileMenuOpen && (
            <div className="td-popover-enter md:hidden mt-2 p-4 ls-nav-capsule rounded-2xl space-y-1.5 pointer-events-auto">
              {navItems.map((item) => (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => scrollTo(item.id)}
                  className={cx(
                    'block w-full text-left px-4 py-2.5 rounded-xl text-body-2-medium transition-colors',
                    activeSection === item.id
                      ? 'bg-background-secondary-default text-text-primary font-semibold'
                      : 'text-text-secondary hover:text-text-primary',
                  )}
                >
                  {item.label}
                </button>
              ))}
              <div className="pt-3 mt-2 border-t border-separator-border space-y-2">
                <Link
                  to="/auth?mode=register"
                  onClick={() => setMobileMenuOpen(false)}
                  className="w-full block py-2.5 rounded-full bg-[#0071e3] text-text-white text-caption-1-semibold text-center"
                >
                  Get Started
                </Link>
                {!isAuthenticated && (
                  <Link
                    to="/auth?mode=login"
                    onClick={() => setMobileMenuOpen(false)}
                    className="w-full block py-2 rounded-full bg-background-secondary-default text-text-primary text-caption-1-medium text-center border border-border-button-default"
                  >
                    Sign In
                  </Link>
                )}
              </div>
            </div>
          )}
        </div>
      </header>

      {/* ── 3. HERO EXPERIENCE (ASYMMETRIC EDITORIAL SPLIT) ─── */}
      <section className="pt-28 sm:pt-32 lg:pt-36 pb-16 lg:pb-24 relative z-10 apple-scroll-reveal in-view">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-10 lg:gap-10 xl:gap-12 items-center">
            {/* Left Column: Editorial Headline & Conversion */}
            <div className="lg:col-span-5 w-full min-w-0 flex flex-col items-center lg:items-start text-center lg:text-left space-y-6">
              <div className="inline-flex items-center gap-2.5 px-3.5 py-1.5 rounded-full bg-background-secondary-default border border-separator-border text-caption-1-medium text-text-secondary shrink-0">
                <Layers className="size-3.5 text-[#0071e3] dark:text-[#64d2ff]" strokeWidth={1.75} />
                <span>Personal Operating System</span>
                <Chip variant="caption" color="blue" className="font-mono">
                  v3.2
                </Chip>
              </div>

              <div className="space-y-3 w-full">
                <h1 className="text-4xl sm:text-5xl lg:text-[56px] font-semibold tracking-apple-tight font-apple-display text-text-primary leading-[1.06]">
                  LifeSolver
                </h1>
                <p className="text-title-2-medium sm:text-title-1-medium text-text-secondary font-apple-display tracking-tight leading-snug">
                  One relational OS for your time, mind, and capital.
                </p>
              </div>

              <p className="text-base text-text-secondary max-w-xl leading-relaxed">
                Manage daily tasks, financial ledgers, second-brain studies, and habits inside one local-first, encrypted workspace—guided by Orbit, your personal assistant.
              </p>

              {/* Primary & Secondary Actions */}
              <div className="flex flex-col sm:flex-row items-center justify-center lg:justify-start gap-3 pt-1 w-full sm:w-auto">
                <MagneticButton
                  type="button"
                  onClick={handleGetStarted}
                  className="w-full sm:w-auto px-7 py-3.5 rounded-full bg-[#0071e3] hover:bg-[#0077ed] text-text-white text-body-medium font-semibold flex items-center justify-center gap-2 shadow-sm min-h-12 transition-colors"
                >
                  <span>Get Started</span>
                  <ChevronRight className="size-4" />
                </MagneticButton>

                <button
                  type="button"
                  onClick={handleDevQuickSignIn}
                  className="w-full sm:w-auto px-6 py-3.5 rounded-full bg-background-primary-default hover:bg-background-secondary-default border border-border-button-default text-body-medium text-text-primary min-h-12 transition-colors cursor-pointer"
                >
                  Quick Sign In (Master User)
                </button>
              </div>

              {/* Quiet Metadata Line */}
              <div className="text-[11px] font-mono text-text-tertiary pt-1 flex items-center justify-center lg:justify-start gap-2 shrink-0">
                <span className="size-1.5 rounded-full bg-emerald-500" />
                <span>No credit card required · Local-first encrypted · Free to use</span>
              </div>
            </div>

            {/* Right Column: Interactive Cockpit Window */}
            <div className="lg:col-span-7 w-full min-w-0">
              <HeroWindow />
            </div>
          </div>
        </div>
      </section>

      {/* ── 4. ORBIT AI FEATURE WORKBENCH ─────────── */}
      <div className="apple-scroll-reveal">
        <OrbitFeatureBanner />
      </div>

      {/* ── 5. MISSION & VISION TABBED DOCTRINE ──── */}
      <div className="apple-scroll-reveal">
        <MissionVisionTabs />
      </div>

      {/* ── 6. THE 8 CORE VERTICALS BENTO MATRIX ───── */}
      <div className="apple-scroll-reveal">
        <VerticalsBento />
      </div>

      {/* ── 7. INTERACTIVE LIFE EQUILIBRIUM SIMULATOR ─────────── */}
      <div className="apple-scroll-reveal">
        <EquilibriumSimulator onOpenAuth={openRegister} />
      </div>

      {/* ── 8. WHY CHOOSE LIFESOLVER ─────────────────────────── */}
      <div className="apple-scroll-reveal">
        <WhyChooseLifeSolver />
      </div>

      {/* ── 9. INSTITUTIONAL SECURITY & EDGE CRYPTO RIGOR ─────── */}
      <div className="apple-scroll-reveal">
        <SecurityArchitecture />
      </div>

      {/* ── 10. THE BEFORE/AFTER TRANSFORMATION MATRIX ────────── */}
      <div className="apple-scroll-reveal">
        <TransformationTable />
      </div>

      {/* ── 11. OPERATOR ENDORSEMENTS ────────── */}
      <section className="py-20 sm:py-28 relative apple-scroll-reveal">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="text-center max-w-3xl mx-auto mb-14 space-y-4">
            <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-background-secondary-default border border-separator-border text-caption-1-medium text-text-secondary">
              <Star className="size-3.5 text-[#0071e3] dark:text-[#64d2ff] fill-[#0071e3] dark:fill-[#64d2ff]" />
              <span>Operator Endorsements</span>
            </div>
            <h2 className="text-3xl sm:text-5xl font-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.1]">
              Trusted by operators who refuse mental fragmentation.
            </h2>
            <p className="text-base sm:text-lg text-text-secondary leading-relaxed">
              How founders, researchers, and physicians consolidated their daily stack into LifeSolver.
            </p>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-3 gap-5">
            {testimonials.map((t, idx) => (
              <SpotlightCard
                key={idx}
                spotlightColor="rgba(0, 113, 227, 0.06)"
                className="rounded-3xl ls-surface-card p-6 sm:p-7 flex flex-col justify-between gap-6"
              >
                <p className="font-apple-serif text-base text-text-primary leading-relaxed">
                  "{t.quote}"
                </p>
                <div className="pt-4 border-t border-separator-border flex items-center gap-3">
                  <Avatar size="lg" color={t.color} initials={t.initials} />
                  <div className="min-w-0">
                    <div className="text-body-2-semibold text-text-primary truncate">{t.name}</div>
                    <div className="text-[11px] text-text-secondary font-mono truncate">{t.role}</div>
                  </div>
                </div>
              </SpotlightCard>
            ))}
          </div>
        </div>
      </section>

      {/* ── 12. FINAL CALL TO ACTION STAGE ─────────────────────────── */}
      <section className="py-20 relative apple-scroll-reveal">
        <div className="max-w-4xl mx-auto px-4 sm:px-6 lg:px-8">
          <SpotlightCard
            spotlightColor="rgba(0, 113, 227, 0.09)"
            className="ls-surface-card rounded-4xl p-8 sm:p-14 text-center relative overflow-hidden"
          >
            <AstryxSurface variant="glass" className="border-0 bg-transparent shadow-none">
              <div className="relative z-10 space-y-6">
                <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-background-secondary-default border border-separator-border text-caption-1-medium text-text-secondary">
                  <Layers className="size-3.5 text-[#0071e3]" strokeWidth={1.75} />
                  <span>Ready when you are</span>
                </div>

                <h2 className="text-3xl sm:text-5xl font-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.1]">
                  Command your life with serene equilibrium.
                </h2>

                <p className="text-base text-text-secondary max-w-lg mx-auto leading-relaxed">
                  Start using LifeSolver today and bring your time, attention, and capital into one system.
                </p>

                <div className="pt-2 flex flex-col sm:flex-row items-center justify-center gap-3.5">
                  <MagneticButton
                    type="button"
                    onClick={openRegister}
                    className="w-full sm:w-auto px-8 py-3.5 rounded-full bg-[#0071e3] hover:bg-[#0077ed] text-text-white text-body-medium font-semibold flex items-center justify-center gap-2 shadow-sm min-h-12 transition-colors"
                  >
                    <span>Get Started — It's Free</span>
                    <ChevronRight className="size-4" />
                  </MagneticButton>

                  <button
                    type="button"
                    onClick={handleDevQuickSignIn}
                    className="w-full sm:w-auto px-7 py-3.5 rounded-full bg-background-primary-default hover:bg-background-secondary-default border border-border-button-default text-text-primary font-medium text-body-medium min-h-12 transition-colors cursor-pointer"
                  >
                    Quick Sign In (Master User)
                  </button>
                </div>

                <div className="text-[11px] font-mono text-text-tertiary pt-1">
                  Zero telemetry · No credit card required · Works across all devices
                </div>
              </div>
            </AstryxSurface>
          </SpotlightCard>
        </div>
      </section>

      {/* ── 13. ARCHITECTURAL FOOTER ─────────── */}
      <footer className="border-t border-separator-border py-14 relative z-10 bg-background-secondary-default/40 text-caption-1-regular">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="grid grid-cols-1 md:grid-cols-4 gap-8 mb-12">
            {/* Col 1: Brand Identity */}
            <div className="space-y-4 md:col-span-1">
              <div className="flex items-center gap-3">
                <img
                  src={logoImg}
                  alt="LifeSolver Logo"
                  className="size-10 rounded-2xl object-cover border border-border-button-default"
                />
                <div>
                  <div className="flex items-baseline gap-1.5">
                    <span className="font-semibold text-text-primary text-base font-apple-display tracking-tight">
                      LifeSolver
                    </span>
                    <span className="text-[11px] text-[#0071e3] dark:text-[#64d2ff] font-mono font-semibold">
                      v3.2
                    </span>
                  </div>
                  <div className="text-[11px] text-text-tertiary font-mono">
                    Omniscient Life OS
                  </div>
                </div>
              </div>
              <p className="text-text-secondary leading-relaxed text-caption-1-regular">
                The interconnected life operating system unifying Planner, Mind, Finance, Health, Focus, and Assets around an autonomous AI core.
              </p>
              <div className="inline-flex items-center gap-2 px-2.5 py-1 rounded-full bg-background-primary-default border border-separator-border text-[11px] font-mono text-text-secondary">
                <span className="size-1.5 rounded-full bg-[#0071e3]" />
                <span>6-Node Hexagonal Mesh</span>
              </div>
            </div>

            {/* Col 2: The 6 Pillars */}
            <div className="space-y-3">
              <div className="font-semibold text-text-primary text-caption-1-semibold font-mono">
                The 6 Pillars
              </div>
              <ul className="space-y-2 text-text-secondary text-caption-1-regular">
                <li>
                  <button
                    type="button"
                    onClick={() => scrollTo('features')}
                    className="hover:text-text-primary transition-colors cursor-pointer"
                  >
                    Executive Planner
                  </button>
                </li>
                <li>
                  <button
                    type="button"
                    onClick={() => scrollTo('features')}
                    className="hover:text-text-primary transition-colors cursor-pointer"
                  >
                    Mind & Second Brain
                  </button>
                </li>
                <li>
                  <button
                    type="button"
                    onClick={() => scrollTo('features')}
                    className="hover:text-text-primary transition-colors cursor-pointer"
                  >
                    Sovereign Finance
                  </button>
                </li>
                <li>
                  <button
                    type="button"
                    onClick={() => scrollTo('features')}
                    className="hover:text-text-primary transition-colors cursor-pointer"
                  >
                    Health & Vitality
                  </button>
                </li>
                <li>
                  <button
                    type="button"
                    onClick={() => scrollTo('features')}
                    className="hover:text-text-primary transition-colors cursor-pointer"
                  >
                    Focus Shield & Habits
                  </button>
                </li>
                <li>
                  <button
                    type="button"
                    onClick={() => scrollTo('features')}
                    className="hover:text-text-primary transition-colors cursor-pointer"
                  >
                    Asset Ledger & Vault
                  </button>
                </li>
              </ul>
            </div>

            {/* Col 3: Architecture */}
            <div className="space-y-3">
              <div className="font-semibold text-text-primary text-caption-1-semibold font-mono">
                Architecture
              </div>
              <ul className="space-y-2 text-text-secondary text-caption-1-regular">
                <li>
                  <button
                    type="button"
                    onClick={() => scrollTo('orbit-ai')}
                    className="hover:text-text-primary transition-colors cursor-pointer"
                  >
                    Orbit AI Copilot Core
                  </button>
                </li>
                <li>
                  <button
                    type="button"
                    onClick={() => scrollTo('why')}
                    className="hover:text-text-primary transition-colors cursor-pointer"
                  >
                    Zero-Knowledge Vault
                  </button>
                </li>
                <li>
                  <button
                    type="button"
                    onClick={() => scrollTo('why')}
                    className="hover:text-text-primary transition-colors cursor-pointer"
                  >
                    Offline-First SQLite Cache
                  </button>
                </li>
                <li>
                  <Link
                    to="/auth"
                    className="hover:text-[#0071e3] text-[#0071e3] dark:text-[#64d2ff] transition-colors inline-flex items-center gap-1"
                  >
                    <span>Auth Portal & Sign In</span>
                    <span aria-hidden="true">→</span>
                  </Link>
                </li>
                <li>
                  <Link
                    to="/sysadmin"
                    className="hover:text-text-primary text-text-tertiary transition-colors inline-flex items-center gap-1"
                  >
                    <span>SysAdmin Cockpit</span>
                    <span aria-hidden="true">→</span>
                  </Link>
                </li>
              </ul>
            </div>

            {/* Col 4: System Status */}
            <div className="space-y-3">
              <div className="font-semibold text-text-primary text-caption-1-semibold font-mono">
                System Status
              </div>
              <p className="text-text-secondary leading-relaxed text-[11px]">
                Global Edge Enclave active. End-to-end PBKDF2 Web Crypto authentication. Zero third-party telemetry.
              </p>
              <div className="pt-1 text-emerald-600 dark:text-emerald-400 font-mono text-[11px] flex items-center gap-2">
                <span className="size-2 rounded-full bg-emerald-500" />
                <span>Cloudflare Distributed D1 Online</span>
              </div>
              <div className="text-text-tertiary font-mono text-[11px]">
                Latency: &lt;15ms global edge routing
              </div>
            </div>
          </div>

          <div className="pt-8 border-t border-separator-border flex flex-col sm:flex-row items-center justify-between text-[11px] text-text-tertiary font-mono gap-4">
            <div>
              © {new Date().getFullYear()} LifeSolver. All rights reserved by Orbit SaaS (
              <a
                href="https://orbitsaas.cloud"
                target="_blank"
                rel="noopener noreferrer"
                className="hover:text-text-primary underline underline-offset-2"
              >
                orbitsaas.cloud
              </a>
              ).
            </div>
            <div className="flex flex-wrap items-center gap-3">
              <span className="text-text-secondary">Local-First</span>
              <span>·</span>
              <span className="text-text-secondary">AES-256 Vault</span>
              <span>·</span>
              <span className="text-text-secondary">Hexagonal Life Mesh</span>
              <span>·</span>
              <span className="text-text-secondary">Apple HIG Craft</span>
            </div>
          </div>
        </div>
      </footer>

      {/* ── 14. AUTHENTICATION DIALOG ────────── */}
      <AuthModal
        isOpen={isAuthOpen}
        onClose={() => setIsAuthOpen(false)}
        initialMode={authMode}
      />
    </div>
  );
};
