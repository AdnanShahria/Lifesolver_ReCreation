import React, { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  RiApps2Line,
  RiDatabase2Line,
  RiDeleteBin6Line,
  RiDownloadCloud2Line,
  RiGlobalLine,
  RiLightbulbFlashLine,
  RiLogoutBoxRLine,
  RiMapPinLine,
  RiMoneyDollarCircleLine,
  RiMoonLine,
  RiRefreshLine,
  RiSendPlaneLine,
  RiSettings3Line,
  RiShieldUserLine,
  RiSmartphoneLine,
  RiSunLine,
  RiCompass3Line,
  RiWallet3Line,
  RiWifiLine,
  RiWifiOffLine,
} from '@remixicon/react';
import { useTheme } from '../_core/ThemeContext';
import { useAuth } from '../_core/AuthContext';
import { useLanguage } from '../_core/LanguageContext';
import { useTour } from '../_core/tour/TourContext';
import type { Language } from '../_core/translations';
import { usePwa } from '../_core/pwa/PwaContext';
import { useOfflineSyncState } from '../_core/offline/syncQueue';
import { clearOfflineQueryCache, getStorageEstimate, type StorageHealthInfo } from '../_core/offline/idbPersister';
import { api, clearApiEtagCache } from '../_core/api';
import { clearSwApiCache } from '../_core/offline/registerSw';
import { DailyShutdownBanner, useDailyShutdown } from '../Focus/components/DailyShutdownBanner';
import {
  FINANCE_CURRENCY_STORAGE_KEY,
  formatCurrency,
  useFinanceCurrency,
  type FinanceCurrency,
} from '../Finance/hooks/useFinance';
import { Avatar } from '@/components/base/avatar/avatar';
import { Chip } from '@/components/base/badges/chip';
import { Button } from '@/components/base/buttons/button';
import { Divider } from '@/components/base/divider/divider';
import {
  SegmentedControl,
  SegmentedControlItem,
} from '@/components/base/segmented-control/segmented-control';
import { Select, SelectItem } from '@/components/base/select/select';
import { toast } from '@/components/base/toast/toast';
import { cx } from '@/utils/cx';

interface CurrencyOption {
  code: FinanceCurrency;
  symbol: string;
  label: string;
  name: string;
}

const CURRENCY_OPTIONS: CurrencyOption[] = [
  { code: 'BDT', symbol: '৳', label: '৳ BDT', name: 'Bangladeshi Taka' },
  { code: 'USD', symbol: '$', label: '$ USD', name: 'US Dollar' },
  { code: 'EUR', symbol: '€', label: '€ EUR', name: 'Euro' },
  { code: 'INR', symbol: '₹', label: '₹ INR', name: 'Indian Rupee' },
  { code: 'GBP', symbol: '£', label: '£ GBP', name: 'British Pound' },
];

export const SettingsPage: React.FC = () => {
  const navigate = useNavigate();
  const { theme, setTheme, toggleTheme } = useTheme();
  const { user, subscription, refreshUser, logout } = useAuth();
  const { language, setLanguage, autoDetectLanguage, t } = useLanguage();
  const { resetAllTours } = useTour();
  const [currency, setCurrency] = useFinanceCurrency();
  const [isRefreshing, setIsRefreshing] = useState(false);
  const [isAutoDetecting, setIsAutoDetecting] = useState(false);
  const { canInstall, isStandalone, promptInstall, updateAvailable, applyUpdate } = usePwa();
  const { isOnline, pendingCount, isSyncing, lastSyncedAt, syncNow } = useOfflineSyncState();
  const dailyShutdown = useDailyShutdown();
  const [storageInfo, setStorageInfo] = useState<StorageHealthInfo | null>(null);
  const [isClearingCache, setIsClearingCache] = useState(false);

  // Feature Request Form State
  const [reqTitle, setReqTitle] = useState('');
  const [reqCategory, setReqCategory] = useState('general');
  const [reqDescription, setReqDescription] = useState('');
  const [isSubmittingRequest, setIsSubmittingRequest] = useState(false);

  useEffect(() => {
    void getStorageEstimate().then(setStorageInfo);
  }, []);

  // Sync currency & language from backend /api/settings on mount
  useEffect(() => {
    let cancelled = false;
    api
      .get<{ currency?: string; language?: string }>('/api/settings')
      .then((res) => {
        if (cancelled || !res) return;
        const allowedCurrencies: FinanceCurrency[] = ['BDT', 'USD', 'EUR', 'INR', 'GBP'];
        if (res.currency && allowedCurrencies.includes(res.currency as FinanceCurrency)) {
          setCurrency(res.currency as FinanceCurrency);
        }
        if (res.language === 'en' || res.language === 'bn') {
          setLanguage(res.language);
        }
      })
      .catch(() => {
        // Offline or unauthenticated fallback uses localStorage
      });
    return () => {
      cancelled = true;
    };
  }, [setCurrency, setLanguage]);

  const handleInstallPwa = async () => {
    const accepted = await promptInstall();
    if (accepted) {
      toast.success('LifeSolver installed!', {
        description: 'You can now launch LifeSolver directly from your home screen or desktop.',
      });
    }
  };

  const handleClearLocalCache = async () => {
    setIsClearingCache(true);
    try {
      clearApiEtagCache();
      clearSwApiCache();
      await clearOfflineQueryCache();
      const updated = await getStorageEstimate();
      setStorageInfo(updated);
      toast.success('Local read cache cleared', {
        description: 'Pending offline edits were safely preserved.',
      });
    } finally {
      setIsClearingCache(false);
    }
  };

  const selectedCurrencyMeta =
    CURRENCY_OPTIONS.find((item) => item.code === currency) ?? CURRENCY_OPTIONS[0];

  const userInitials = user?.name
    ? user.name
        .split(' ')
        .map((part) => part[0])
        .join('')
        .slice(0, 2)
        .toUpperCase()
    : user?.email
      ? user.email.slice(0, 2).toUpperCase()
      : 'LS';

  const planLabel =
    subscription?.planId === 'elite'
      ? 'Elite Plan'
      : subscription?.planId === 'pro'
        ? 'Pro Plan'
        : 'Free Plan';

  const planChipColor =
    subscription?.planId === 'elite'
      ? 'purple'
      : subscription?.planId === 'pro'
        ? 'blue'
        : 'neutral';

  const handleCurrencyChange = (next: FinanceCurrency) => {
    if (next === currency) return;
    setCurrency(next);
    void api.put('/api/settings', { currency: next }).catch(() => {});
    const meta = CURRENCY_OPTIONS.find((item) => item.code === next);
    toast.success(`Currency set to ${meta?.label ?? next}`, {
      description: `Finance amounts will format in ${meta?.name ?? next}.`,
    });
  };

  const handleLanguageChange = (next: Language) => {
    if (next === language) return;
    setLanguage(next);
    void api.put('/api/settings', { language: next }).catch(() => {});
    toast.success(next === 'bn' ? 'ভাষা বাংলায় সেট করা হয়েছে' : 'Language set to English');
  };

  const handleAutoDetectLocale = async () => {
    setIsAutoDetecting(true);
    try {
      const defaults = await autoDetectLanguage();
      if (!defaults) {
        toast.error('Could not detect country defaults');
        return;
      }
      const allowedCurrencies: FinanceCurrency[] = ['BDT', 'USD', 'EUR', 'INR', 'GBP'];
      const detectedCurrency = allowedCurrencies.includes(defaults.currency as FinanceCurrency)
        ? (defaults.currency as FinanceCurrency)
        : 'USD';
      const detectedLang: Language = defaults.language === 'bn' ? 'bn' : 'en';

      setCurrency(detectedCurrency);
      setLanguage(detectedLang);
      await api
        .put('/api/settings', { currency: detectedCurrency, language: detectedLang })
        .catch(() => {});

      toast.success(`Detected ${defaults.country}`, {
        description: `Applied ${detectedCurrency} (${defaults.currencySymbol}) and ${detectedLang === 'bn' ? 'বাংলা (Bengali)' : 'English'}.`,
      });
    } finally {
      setIsAutoDetecting(false);
    }
  };

  const handleSubmitFeatureRequest = async (e: React.FormEvent) => {
    e.preventDefault();
    const trimmedTitle = reqTitle.trim();
    const trimmedDesc = reqDescription.trim();
    if (!trimmedTitle || !trimmedDesc) {
      toast.error('Please enter both a title and description');
      return;
    }

    setIsSubmittingRequest(true);
    try {
      await api.post('/api/feedback/feature-requests', {
        title: trimmedTitle,
        description: trimmedDesc,
        category: reqCategory,
        platform: 'web',
      });
      setReqTitle('');
      setReqDescription('');
      setReqCategory('general');
      toast.success(t('featureRequestSuccess'));
    } catch {
      toast.error('Failed to submit feature request. Please try again.');
    } finally {
      setIsSubmittingRequest(false);
    }
  };

  const handleThemeSelect = (next: 'light' | 'dark') => {
    if (next === theme) return;
    setTheme(next);
    toast.success(`Appearance set to ${next === 'dark' ? 'Dark' : 'Light'} mode`);
  };

  const handleRefreshProfile = async () => {
    setIsRefreshing(true);
    try {
      await refreshUser();
      toast.success('Account profile synced');
    } catch {
      toast.error('Could not refresh account profile');
    } finally {
      setIsRefreshing(false);
    }
  };

  const handleLogout = () => {
    logout();
    toast.info('Signed out of LifeSolver');
    navigate('/auth?mode=login');
  };

  return (
    <div className="flex h-full w-full overflow-hidden bg-background-secondary-default font-sans text-text-primary">

      <main className="min-w-0 flex-1 overflow-y-auto px-4 py-6 pb-24 sm:px-8 sm:py-8 sm:pb-16">
        <div className="mx-auto max-w-4xl space-y-6">
          {/* Page Header */}
          <header className="flex flex-wrap items-center justify-between gap-4">
            <div className="flex items-center gap-3">
              <div className="flex size-11 shrink-0 items-center justify-center rounded-2xl border border-border-button-default bg-background-primary-default text-foreground-icon-primary shadow-xs">
                <RiSettings3Line className="size-5" aria-hidden />
              </div>
              <div>
                <h1 className="text-title-1-semibold text-text-primary">{t('settings')}</h1>
                <p className="text-body-regular text-text-secondary">
                  {t('settingsSubtitle')}
                </p>
              </div>
            </div>

            <Button
              variant="secondary"
              leadingIcon={RiWallet3Line}
              onClick={() => navigate('/finance')}
            >
              {t('openFinance')}
            </Button>
          </header>

          {/* Daily Shutdown Curfew Banner (when past cutoff) */}
          <DailyShutdownBanner />

          {/* Finance Currency Preference */}
          <section className="rounded-3xl border border-border-button-default bg-background-primary-default p-6 shadow-xs">
            <div className="flex flex-col gap-5">
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div className="flex items-start gap-3">
                  <div className="flex size-10 shrink-0 items-center justify-center rounded-2lg bg-background-tertiary-default text-foreground-icon-secondary">
                    <RiMoneyDollarCircleLine className="size-5" aria-hidden />
                  </div>
                  <div className="space-y-0.5">
                    <h2 className="text-title-3-semibold text-text-primary">
                      {t('currencyPreference')}
                    </h2>
                    <p className="text-body-regular text-text-secondary">
                      {t('currencyPreferenceDesc')}
                    </p>
                  </div>
                </div>

                <div className="flex flex-wrap items-center gap-2">
                  <Button
                    variant="secondary"
                    size="small"
                    leadingIcon={RiMapPinLine}
                    disabled={isAutoDetecting}
                    onClick={() => void handleAutoDetectLocale()}
                  >
                    {isAutoDetecting ? t('autoDetecting') : t('autoDetectCountry')}
                  </Button>
                  <Chip variant="subtle" color="cyan">
                    Sample: {formatCurrency(12450.5, currency)}
                  </Chip>
                </div>
              </div>

              <Divider />

              <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
                <div className="space-y-1">
                  <p className="text-body-medium text-text-primary">Quick selector</p>
                  <p className="text-body-2-regular text-text-tertiary">
                    Active: {selectedCurrencyMeta.name} ({selectedCurrencyMeta.code})
                  </p>
                </div>

                <div className="flex flex-col gap-3 sm:items-end">
                  <SegmentedControl
                    aria-label="Finance currency preference"
                    selectedKeys={new Set([currency])}
                    onSelectionChange={(keys) => {
                      const next = Array.from(keys)[0] as FinanceCurrency | undefined;
                      if (next) handleCurrencyChange(next);
                    }}
                    className="hidden sm:inline-flex"
                  >
                    {CURRENCY_OPTIONS.map((opt) => (
                      <SegmentedControlItem key={opt.code} id={opt.code}>
                        {opt.label}
                      </SegmentedControlItem>
                    ))}
                  </SegmentedControl>

                  <Select
                    aria-label="Select finance currency"
                    selectedKey={currency}
                    onSelectionChange={(key) => {
                      if (key != null) handleCurrencyChange(String(key) as FinanceCurrency);
                    }}
                    className="w-full sm:hidden"
                  >
                    {CURRENCY_OPTIONS.map((opt) => (
                      <SelectItem key={opt.code} id={opt.code} textValue={`${opt.label} ${opt.name}`}>
                        <span className="font-mono text-body-medium">{opt.symbol}</span>
                        <span className="flex-1 truncate">{opt.code} — {opt.name}</span>
                      </SelectItem>
                    ))}
                  </Select>
                </div>
              </div>
            </div>
          </section>

          {/* Language & Localization */}
          <section data-tour="settings-language" className="rounded-3xl border border-border-button-default bg-background-primary-default p-6 shadow-xs">
            <div className="flex flex-col gap-5">
              <div className="flex items-start gap-3">
                <div className="flex size-10 shrink-0 items-center justify-center rounded-2lg bg-background-tertiary-default text-foreground-icon-secondary">
                  <RiGlobalLine className="size-5" aria-hidden />
                </div>
                <div className="space-y-0.5">
                  <h2 className="text-title-3-semibold text-text-primary">
                    {t('languagePreference')}
                  </h2>
                  <p className="text-body-regular text-text-secondary">
                    {t('languagePreferenceDesc')}
                  </p>
                </div>
              </div>

              <Divider />

              <div className="flex flex-wrap items-center justify-between gap-4">
                <div className="space-y-0.5">
                  <p className="text-body-medium text-text-primary">Interface language</p>
                  <p className="text-body-2-regular text-text-tertiary">
                    Active: {language === 'bn' ? 'বাংলা (Bengali)' : 'English'}
                  </p>
                </div>

                <SegmentedControl
                  aria-label="Interface language"
                  selectedKeys={new Set([language])}
                  onSelectionChange={(keys) => {
                    const next = Array.from(keys)[0] as Language | undefined;
                    if (next) handleLanguageChange(next);
                  }}
                >
                  <SegmentedControlItem id="en">English</SegmentedControlItem>
                  <SegmentedControlItem id="bn">বাংলা (Bengali)</SegmentedControlItem>
                </SegmentedControl>
              </div>
            </div>
          </section>

          {/* Appearance */}
          <section data-tour="settings-theme" className="rounded-3xl border border-border-button-default bg-background-primary-default p-6 shadow-xs">
            <div className="flex flex-col gap-5">
              <div className="flex items-start gap-3">
                <div className="flex size-10 shrink-0 items-center justify-center rounded-2lg bg-background-tertiary-default text-foreground-icon-secondary">
                  {theme === 'dark' ? (
                    <RiMoonLine className="size-5" aria-hidden />
                  ) : (
                    <RiSunLine className="size-5" aria-hidden />
                  )}
                </div>
                <div className="space-y-0.5">
                  <h2 className="text-title-3-semibold text-text-primary">Appearance</h2>
                  <p className="text-body-regular text-text-secondary">
                    Switch between Light and Dark mode across the entire workspace.
                  </p>
                </div>
              </div>

              <Divider />

              <div className="flex flex-wrap items-center justify-between gap-4">
                <div className="space-y-0.5">
                  <p className="text-body-medium text-text-primary">Color theme</p>
                  <p className="text-body-2-regular text-text-tertiary">
                    Currently using {theme === 'dark' ? 'Dark' : 'Light'} mode.
                  </p>
                </div>

                <SegmentedControl
                  aria-label="Color theme"
                  selectedKeys={new Set([theme])}
                  onSelectionChange={(keys) => {
                    const next = Array.from(keys)[0] as 'light' | 'dark' | undefined;
                    if (next) handleThemeSelect(next);
                  }}
                >
                  <SegmentedControlItem id="light">
                    <RiSunLine className="size-4" aria-hidden />
                    <span>Light</span>
                  </SegmentedControlItem>
                  <SegmentedControlItem id="dark">
                    <RiMoonLine className="size-4" aria-hidden />
                    <span>Dark</span>
                  </SegmentedControlItem>
                </SegmentedControl>
              </div>
            </div>
          </section>

          {/* Daily Shutdown Curfew Timer */}
          <section className="rounded-3xl border border-border-button-default bg-background-primary-default p-6 shadow-xs">
            <div className="flex flex-col gap-5">
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div className="flex items-start gap-3">
                  <div className="flex size-10 shrink-0 items-center justify-center rounded-2lg bg-background-tertiary-default text-foreground-icon-secondary">
                    <RiMoonLine className="size-5" aria-hidden />
                  </div>
                  <div className="space-y-0.5">
                    <h2 className="text-title-3-semibold text-text-primary">
                      Daily Shutdown Curfew
                    </h2>
                    <p className="text-body-regular text-text-secondary">
                      Set a gentle bedtime cutoff to remind you to wrap up studying and rest.
                    </p>
                  </div>
                </div>

                <Chip
                  variant="subtle"
                  color={
                    !dailyShutdown.settings.enabled
                      ? 'neutral'
                      : dailyShutdown.isPastCutoff
                        ? 'purple'
                        : 'blue'
                  }
                >
                  {!dailyShutdown.settings.enabled
                    ? 'Off'
                    : dailyShutdown.isPastCutoff
                      ? 'Curfew active'
                      : `In ${dailyShutdown.countdownLabel}`}
                </Chip>
              </div>

              <Divider />

              <div className="flex flex-wrap items-center justify-between gap-4">
                <div className="space-y-0.5">
                  <p className="text-body-medium text-text-primary">Wind-down reminder</p>
                  <p className="text-body-2-regular text-text-tertiary tabular-nums">
                    {dailyShutdown.settings.enabled
                      ? dailyShutdown.isPastCutoff
                        ? `Past your ${dailyShutdown.displayCutoff} cutoff time.`
                        : `Countdown to ${dailyShutdown.displayCutoff}: ${dailyShutdown.countdownLabel}`
                      : `Saved locally under ls_daily_shutdown (default 11:00 PM).`}
                  </p>
                </div>

                <div className="flex flex-wrap items-center gap-3">
                  <label className="flex items-center gap-2 text-body-2-regular text-text-secondary">
                    <span>Cutoff</span>
                    <input
                      type="time"
                      aria-label="Daily shutdown cutoff time"
                      value={dailyShutdown.settings.cutoffTime}
                      onChange={(e) => {
                        const val = e.target.value;
                        if (val) {
                          dailyShutdown.updateSettings({ cutoffTime: val });
                          dailyShutdown.resetDismiss();
                        }
                      }}
                      className="h-9 rounded-xl border border-border-button-default bg-background-secondary-default px-3 text-body-regular text-text-primary tabular-nums focus:outline-none"
                    />
                  </label>

                  <SegmentedControl
                    aria-label="Daily shutdown curfew"
                    selectedKeys={new Set([dailyShutdown.settings.enabled ? 'on' : 'off'])}
                    onSelectionChange={(keys) => {
                      const next = Array.from(keys)[0] as 'on' | 'off' | undefined;
                      if (!next) return;
                      const enabled = next === 'on';
                      dailyShutdown.updateSettings({ enabled });
                      if (enabled) dailyShutdown.resetDismiss();
                      toast.success(
                        enabled
                          ? `Daily shutdown curfew enabled (${dailyShutdown.settings.cutoffTime})`
                          : 'Daily shutdown curfew paused',
                      );
                    }}
                  >
                    <SegmentedControlItem id="off">Off</SegmentedControlItem>
                    <SegmentedControlItem id="on">On</SegmentedControlItem>
                  </SegmentedControl>
                </div>
              </div>
            </div>
          </section>

          {/* Offline-First & Installed App */}
          <section data-tour="settings-apk" className="rounded-3xl border border-border-button-default bg-background-primary-default p-6 shadow-xs">
            <div className="flex flex-col gap-5">
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div className="flex items-start gap-3">
                  <div className="flex size-10 shrink-0 items-center justify-center rounded-2lg bg-background-tertiary-default text-foreground-icon-secondary">
                    <RiDatabase2Line className="size-5" aria-hidden />
                  </div>
                  <div className="space-y-0.5">
                    <h2 className="text-title-3-semibold text-text-primary">
                      Offline-First &amp; Installed App
                    </h2>
                    <p className="text-body-regular text-text-secondary">
                      Persistent IndexedDB cache, background mutation sync, and native PWA status bar matching.
                    </p>
                  </div>
                </div>

                <Chip variant="subtle" color={isOnline ? 'lime' : 'yellow'}>
                  {isOnline ? 'Online' : 'Offline Mode'}
                </Chip>
              </div>

              <Divider />

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
                <div className="rounded-2xl border border-separator-border bg-background-secondary-default p-3.5">
                  <div className="flex items-center gap-1.5 text-caption-1-medium text-text-tertiary">
                    {isOnline ? <RiWifiLine className="size-3.5 text-emerald-500" /> : <RiWifiOffLine className="size-3.5 text-amber-500" />}
                    <span>Sync Queue</span>
                  </div>
                  <p className="mt-1 text-body-medium text-text-primary tabular-nums">
                    {pendingCount === 0
                      ? 'All changes synced'
                      : `${pendingCount} pending change${pendingCount === 1 ? '' : 's'}`}
                  </p>
                  {lastSyncedAt && (
                    <p className="mt-0.5 text-[11px] text-text-tertiary">
                      Last synced {new Date(lastSyncedAt).toLocaleTimeString()}
                    </p>
                  )}
                </div>

                <div className="rounded-2xl border border-separator-border bg-background-secondary-default p-3.5">
                  <div className="flex items-center gap-1.5 text-caption-1-medium text-text-tertiary">
                    <RiApps2Line className="size-3.5 text-cyan-500" />
                    <span>App Installation</span>
                  </div>
                  <p className="mt-1 text-body-medium text-text-primary">
                    {isStandalone ? 'Installed Standalone PWA' : canInstall ? 'Ready to Install' : 'Browser Tab Mode'}
                  </p>
                </div>

                <div className="rounded-2xl border border-separator-border bg-background-secondary-default p-3.5">
                  <p className="text-caption-1-medium text-text-tertiary">Persistent Device Storage</p>
                  <p className="mt-1 text-body-medium text-text-primary tabular-nums">
                    {storageInfo ? `${storageInfo.usageMb} MB used` : 'Checking...'}
                    {storageInfo?.persisted ? ' · Protected' : ''}
                  </p>
                </div>
              </div>

              <div className="flex flex-wrap items-center gap-2.5">
                {pendingCount > 0 && (
                  <Button
                    variant="primary"
                    size="small"
                    leadingIcon={RiRefreshLine}
                    disabled={!isOnline || isSyncing}
                    onClick={() => void syncNow()}
                  >
                    {isSyncing ? 'Syncing...' : `Sync ${pendingCount} Queued`}
                  </Button>
                )}

                <a
                  href="/api/system/download-apk"
                  download="LifeSolver-latest.apk"
                  className="inline-flex h-8 items-center justify-center gap-1.5 rounded-xl bg-accent-600 px-3 text-caption-1-semibold text-white shadow-xs hover:bg-accent-700 transition-colors"
                >
                  <RiSmartphoneLine className="size-4" aria-hidden />
                  <span>Android App (APK)</span>
                </a>

                <Button
                  variant="secondary"
                  size="small"
                  leadingIcon={RiCompass3Line}
                  data-tour="tour-replay"
                  onClick={resetAllTours}
                >
                  {language === 'bn' ? 'টিউটোরিয়াল পুনরায় দেখুন' : 'Replay Tutorial'}
                </Button>

                {canInstall && !isStandalone && (
                  <Button
                    variant="primary"
                    size="small"
                    leadingIcon={RiDownloadCloud2Line}
                    onClick={() => void handleInstallPwa()}
                  >
                    Install LifeSolver App
                  </Button>
                )}

                {updateAvailable && (
                  <Button
                    variant="secondary"
                    size="small"
                    leadingIcon={RiRefreshLine}
                    onClick={applyUpdate}
                  >
                    Apply App Update
                  </Button>
                )}

                <Button
                  variant="secondary"
                  size="small"
                  leadingIcon={RiDeleteBin6Line}
                  disabled={isClearingCache}
                  onClick={() => void handleClearLocalCache()}
                >
                  {isClearingCache ? 'Clearing...' : 'Clear Read Cache'}
                </Button>
              </div>
            </div>
          </section>

          {/* Feature Request Submission */}
          <section className="rounded-3xl border border-border-button-default bg-background-primary-default p-6 shadow-xs">
            <form onSubmit={(e) => void handleSubmitFeatureRequest(e)} className="flex flex-col gap-5">
              <div className="flex items-start gap-3">
                <div className="flex size-10 shrink-0 items-center justify-center rounded-2lg bg-background-tertiary-default text-foreground-icon-secondary">
                  <RiLightbulbFlashLine className="size-5" aria-hidden />
                </div>
                <div className="space-y-0.5">
                  <h2 className="text-title-3-semibold text-text-primary">
                    {t('featureRequest')}
                  </h2>
                  <p className="text-body-regular text-text-secondary">
                    {t('featureRequestDesc')}
                  </p>
                </div>
              </div>

              <Divider />

              <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
                <div className="sm:col-span-2">
                  <label
                    htmlFor="feature-req-title"
                    className="mb-1.5 block text-caption-1-medium text-text-secondary"
                  >
                    {t('featureRequestTitle')}
                  </label>
                  <input
                    id="feature-req-title"
                    type="text"
                    required
                    maxLength={160}
                    value={reqTitle}
                    onChange={(e) => setReqTitle(e.target.value)}
                    placeholder={t('featureRequestTitlePlaceholder')}
                    className="h-10 w-full rounded-xl border border-border-button-default bg-background-secondary-default px-3 text-body-regular text-text-primary placeholder:text-text-tertiary focus:outline-none"
                  />
                </div>

                <div>
                  <label
                    htmlFor="feature-req-category"
                    className="mb-1.5 block text-caption-1-medium text-text-secondary"
                  >
                    {t('featureRequestCategory')}
                  </label>
                  <select
                    id="feature-req-category"
                    value={reqCategory}
                    onChange={(e) => setReqCategory(e.target.value)}
                    className="h-10 w-full rounded-xl border border-border-button-default bg-background-secondary-default px-3 text-body-regular text-text-primary focus:outline-none"
                  >
                    <option value="general">General</option>
                    <option value="mind">Mind &amp; Study Canvas</option>
                    <option value="focus">Focus Timer</option>
                    <option value="planner">Planner &amp; Tasks</option>
                    <option value="finance">Finance</option>
                    <option value="settings">Settings &amp; i18n</option>
                  </select>
                </div>
              </div>

              <div>
                <label
                  htmlFor="feature-req-description"
                  className="mb-1.5 block text-caption-1-medium text-text-secondary"
                >
                  {t('featureRequestDetails')}
                </label>
                <textarea
                  id="feature-req-description"
                  required
                  rows={3}
                  maxLength={4000}
                  value={reqDescription}
                  onChange={(e) => setReqDescription(e.target.value)}
                  placeholder={t('featureRequestDetailsPlaceholder')}
                  className="w-full resize-y rounded-xl border border-border-button-default bg-background-secondary-default p-3 text-body-regular text-text-primary placeholder:text-text-tertiary focus:outline-none"
                />
              </div>

              <div className="flex justify-end">
                <Button
                  type="submit"
                  variant="primary"
                  size="small"
                  leadingIcon={RiSendPlaneLine}
                  disabled={isSubmittingRequest}
                >
                  {isSubmittingRequest ? t('featureRequestSubmitting') : t('featureRequestSubmit')}
                </Button>
              </div>
            </form>
          </section>

          {/* Account & Data */}
          <section className="rounded-3xl border border-border-button-default bg-background-primary-default p-6 shadow-xs">
            <div className="flex flex-col gap-5">
              <div className="flex flex-wrap items-start justify-between gap-3">
                <div className="flex items-start gap-3">
                  <div className="flex size-10 shrink-0 items-center justify-center rounded-2lg bg-background-tertiary-default text-foreground-icon-secondary">
                    <RiShieldUserLine className="size-5" aria-hidden />
                  </div>
                  <div className="space-y-0.5">
                    <h2 className="text-title-3-semibold text-text-primary">Account &amp; Data</h2>
                    <p className="text-body-regular text-text-secondary">
                      Active profile session and local workspace preferences.
                    </p>
                  </div>
                </div>

                <Chip variant="subtle" color={planChipColor}>
                  {planLabel}
                </Chip>
              </div>

              <Divider />

              <div className="flex flex-wrap items-center justify-between gap-4 rounded-2xl border border-separator-border bg-background-secondary-default p-4">
                <div className="flex min-w-0 items-center gap-3">
                  <Avatar
                    size="lg"
                    color="blue"
                    src={user?.avatarUrl ?? undefined}
                    alt={user?.name ?? 'User avatar'}
                    initials={userInitials}
                  />
                  <div className="min-w-0 space-y-0.5">
                    <div className="flex flex-wrap items-center gap-2">
                      <p className="truncate text-headline-semibold text-text-primary">
                        {user?.name || 'LifeSolver Member'}
                      </p>
                      <Chip
                        variant="caption"
                        color={user?.isVerified ? 'lime' : 'yellow'}
                      >
                        {user?.isVerified ? 'Verified' : 'Unverified'}
                      </Chip>
                    </div>
                    <p className="truncate text-body-2-regular text-text-secondary">
                      {user?.email || 'No active email found'}
                    </p>
                  </div>
                </div>

                <div className="flex flex-wrap items-center gap-2">
                  <Button
                    variant="secondary"
                    size="small"
                    leadingIcon={RiRefreshLine}
                    disabled={isRefreshing}
                    onClick={handleRefreshProfile}
                  >
                    {isRefreshing ? 'Syncing...' : 'Sync Profile'}
                  </Button>
                  <Button
                    variant="danger"
                    size="small"
                    leadingIcon={RiLogoutBoxRLine}
                    onClick={handleLogout}
                  >
                    Sign Out
                  </Button>
                </div>
              </div>

              <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
                <div className={cx('rounded-2xl border border-separator-border bg-background-secondary-default p-3.5')}>
                  <p className="text-caption-1-medium text-text-tertiary">Default Currency</p>
                  <p className="mt-1 text-body-medium text-text-primary">
                    {selectedCurrencyMeta.label} ({selectedCurrencyMeta.name})
                  </p>
                </div>
                <div className="rounded-2xl border border-separator-border bg-background-secondary-default p-3.5">
                  <p className="text-caption-1-medium text-text-tertiary">Theme Mode</p>
                  <p className="mt-1 text-body-medium text-text-primary">
                    {theme === 'dark' ? 'Dark Mode' : 'Light Mode'}
                  </p>
                </div>
                <div className="rounded-2xl border border-separator-border bg-background-secondary-default p-3.5">
                  <p className="text-caption-1-medium text-text-tertiary">Preference Key</p>
                  <p className="mt-1 truncate font-mono text-caption-1-medium text-text-secondary">
                    {FINANCE_CURRENCY_STORAGE_KEY}
                  </p>
                </div>
              </div>
            </div>
          </section>
        </div>
      </main>
    </div>
  );
};

export default SettingsPage;
