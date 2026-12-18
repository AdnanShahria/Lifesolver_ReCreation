import React, { useState } from 'react';
import { Lock, Plus, ShieldCheck, Smartphone, Unlock, Volume2, X } from 'lucide-react';
import { cx } from '@/utils/cx';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { Switch } from '@/components/base/switch/switch';
import { NumberField } from '@/components/base/number-field/number-field';
import { Button } from '@/components/base/buttons/button';
import { InputOtp } from '@/components/base/input-otp/input-otp';
import { toast } from '@/components/base/toast/toast';
import { focusSfx } from '../audio/focusSfx';
import { useFocusEngine } from '../context/FocusContext';
import { useFocusMutations } from '../hooks/useFocusQueries';
import type { FloatingWindowStyle } from '../types';

export const FocusShieldSettingsView: React.FC<{ section: 'shield' | 'settings' }> = ({
  section,
}) => {
  const { settings, updateSettings } = useFocusEngine();
  const { lockDetox, unlockDetox } = useFocusMutations();

  const [allowInput, setAllowInput] = useState('');
  const [blockInput, setBlockInput] = useState('');
  const [detoxMinutes, setDetoxMinutes] = useState(30);
  const [detoxLockedUntil, setDetoxLockedUntil] = useState<string | null>(null);
  const [detoxCodeHint, setDetoxCodeHint] = useState<string | null>(null);
  const [otpCode, setOtpCode] = useState('');

  const toggleSetting = async (key: keyof typeof settings, nextValue: unknown) => {
    focusSfx.playPop(Boolean(nextValue));
    await updateSettings({ [key]: nextValue });
    toast.success('Focus preference saved');
  };

  const addDomain = async (listKey: 'allowlist' | 'blocklist', raw: string) => {
    const clean = raw.trim().toLowerCase().replace(/^https?:\/\//, '').split('/')[0];
    if (!clean) return;
    const current = settings[listKey];
    if (current.includes(clean)) return;
    await updateSettings({ [listKey]: [...current, clean] });
    focusSfx.playPop(true);
    if (listKey === 'allowlist') setAllowInput('');
    else setBlockInput('');
  };

  const removeDomain = async (listKey: 'allowlist' | 'blocklist', domain: string) => {
    focusSfx.playTick(900, 0.03);
    await updateSettings({ [listKey]: settings[listKey].filter((d) => d !== domain) });
  };

  const handleLockDetox = async () => {
    try {
      const res = await lockDetox.mutateAsync(detoxMinutes);
      setDetoxLockedUntil(res.lockedUntil);
      setDetoxCodeHint(res.emergencyCode);
      focusSfx.playStopThud();
      toast.info(`Dopamine Detox locked for ${res.minutes}m`);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to activate detox lock');
    }
  };

  const handleUnlockDetox = async () => {
    if (otpCode.length !== 6) {
      toast.error('Enter the 6-digit emergency unlock code');
      return;
    }
    try {
      await unlockDetox.mutateAsync(otpCode);
      setDetoxLockedUntil(null);
      setDetoxCodeHint(null);
      setOtpCode('');
      focusSfx.playCompleteChime();
      toast.success('Dopamine Detox unlocked');
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Invalid unlock code');
    }
  };

  if (section === 'shield') {
    return (
      <div className="flex flex-col gap-5">
        <div>
          <h1 className="text-lg font-bold text-text-primary">Focus Shield & Dopamine Detox</h1>
          <p className="text-xs text-text-secondary">
            Enforce Strict Mode, manage browser Allowlist/Blocklist rules, and activate emergency Detox locks.
          </p>
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
          {/* Strict Mode + Allowlist / Blocklist */}
          <AstryxSurface variant="elevated" className="p-5 flex flex-col gap-4">
            <div className="flex items-start justify-between gap-3">
              <div>
                <div className="text-sm font-bold text-text-primary">Strict Mode</div>
                <p className="text-xs text-text-secondary mt-0.5">
                  Switching to other browser tabs or non-allowlisted sites during Focus terminates the session without saving.
                </p>
              </div>
              <Switch
                isSelected={settings.strictMode}
                onChange={(v) => void toggleSetting('strictMode', v)}
              />
            </div>

            <div className="border-t border-separator-border pt-4">
              <div className="text-xs font-semibold text-text-primary mb-1">Allowlist (Permitted in Strict Mode)</div>
              <p className="text-[11px] text-text-tertiary mb-2.5">
                Domains you can safely visit while Strict Mode is active (e.g. docs.rs, github.com).
              </p>
              <div className="flex gap-2 mb-2.5">
                <input
                  type="text"
                  value={allowInput}
                  onChange={(e) => setAllowInput(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter') {
                      e.preventDefault();
                      void addDomain('allowlist', allowInput);
                    }
                  }}
                  placeholder="Add domain (e.g. scholar.google.com)"
                  className="flex-1 rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-1.5 text-xs text-text-primary outline-none"
                />
                <Button size="small" onClick={() => void addDomain('allowlist', allowInput)}>
                  <Plus className="size-3.5" />
                </Button>
              </div>
              <div className="flex flex-wrap gap-1.5">
                {settings.allowlist.length === 0 ? (
                  <span className="text-[11px] text-text-tertiary">No allowlisted domains yet</span>
                ) : (
                  settings.allowlist.map((d) => (
                    <span
                      key={d}
                      className="inline-flex items-center gap-1 rounded-full border border-emerald-500/30 bg-emerald-500/12 px-2.5 py-1 text-[11px] text-emerald-300"
                    >
                      {d}
                      <button
                        type="button"
                        onClick={() => void removeDomain('allowlist', d)}
                        className="hover:text-white cursor-pointer"
                      >
                        <X className="size-3" />
                      </button>
                    </span>
                  ))
                )}
              </div>
            </div>

            <div className="border-t border-separator-border pt-4">
              <div className="text-xs font-semibold text-text-primary mb-1">Extension Distraction Blocklist</div>
              <div className="flex gap-2 mb-2.5">
                <input
                  type="text"
                  value={blockInput}
                  onChange={(e) => setBlockInput(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter') {
                      e.preventDefault();
                      void addDomain('blocklist', blockInput);
                    }
                  }}
                  placeholder="Block domain (e.g. tiktok.com)"
                  className="flex-1 rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-1.5 text-xs text-text-primary outline-none"
                />
                <Button size="small" variant="secondary" onClick={() => void addDomain('blocklist', blockInput)}>
                  <Plus className="size-3.5" />
                </Button>
              </div>
              <div className="flex flex-wrap gap-1.5">
                {settings.blocklist.map((d) => (
                  <span
                    key={d}
                    className="inline-flex items-center gap-1 rounded-full border border-rose-500/30 bg-rose-500/12 px-2.5 py-1 text-[11px] text-rose-300"
                  >
                    {d}
                    <button
                      type="button"
                      onClick={() => void removeDomain('blocklist', d)}
                      className="hover:text-white cursor-pointer"
                    >
                      <X className="size-3" />
                    </button>
                  </span>
                ))}
              </div>
            </div>
          </AstryxSurface>

          {/* Dopamine Detox Lock with BoardUI InputOtp */}
          <AstryxSurface variant="elevated" className="p-5 flex flex-col gap-4 justify-between">
            <div className="flex flex-col gap-3">
              <div className="flex items-center gap-2">
                <ShieldCheck className="size-5 text-violet-400" />
                <h2 className="text-sm font-bold text-text-primary">Dopamine Detox Emergency Lock</h2>
              </div>
              <p className="text-xs text-text-secondary">
                Activate a cooling-period lock across your Focus Shield. Unlocking early requires entering your 6-digit emergency verification code.
              </p>

              {!detoxLockedUntil ? (
                <div className="flex flex-col gap-3 mt-2">
                  <NumberField
                    label="Lock Duration (Minutes)"
                    value={detoxMinutes}
                    onChange={setDetoxMinutes}
                    minValue={5}
                    maxValue={240}
                  />
                  <Button onClick={() => void handleLockDetox()}>
                    <Lock className="size-4 mr-1.5" />
                    Activate {detoxMinutes}m Detox Lock
                  </Button>
                </div>
              ) : (
                <div className="rounded-2xl border border-rose-500/35 bg-rose-500/10 p-4 flex flex-col gap-3">
                  <div className="text-xs font-semibold text-rose-300">
                    Detox Lock Active until {new Date(detoxLockedUntil).toLocaleTimeString()}
                  </div>
                  {detoxCodeHint && (
                    <div className="text-[11px] text-text-secondary">
                      Emergency Recovery Code: <span className="font-mono font-bold text-text-primary">{detoxCodeHint}</span>
                    </div>
                  )}
                  <InputOtp value={otpCode} onChange={setOtpCode} length={6} />
                  <Button variant="secondary" onClick={() => void handleUnlockDetox()}>
                    <Unlock className="size-4 mr-1.5" />
                    Verify OTP & Unlock
                  </Button>
                </div>
              )}
            </div>
          </AstryxSurface>
        </div>
      </div>
    );
  }

  // ── Full Focus Settings (TickTick Parity + LifeSolver Extras) ──
  return (
    <div className="flex flex-col gap-5">
      <div>
        <h1 className="text-lg font-bold text-text-primary">Focus Settings</h1>
        <p className="text-xs text-text-secondary">
          Configure Pomodoro intervals, Floating Window behavior, Anti Burn-in, Audio SFX, and Cross-Device Sync.
        </p>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
        {/* Pomo Intervals */}
        <AstryxSurface variant="elevated" className="p-5 flex flex-col gap-4">
          <h2 className="text-sm font-bold text-text-primary">Pomo Settings</h2>
          <div className="grid grid-cols-2 gap-3">
            <NumberField
              label="Default Pomo (min)"
              value={settings.pomoMinutes}
              onChange={(v) => void toggleSetting('pomoMinutes', v)}
              minValue={1}
              maxValue={360}
            />
            <NumberField
              label="Daily Focus Goal (min)"
              value={settings.dailyGoalMinutes}
              onChange={(v) => void toggleSetting('dailyGoalMinutes', v)}
              minValue={10}
              maxValue={960}
            />
            <NumberField
              label="Short Break (min)"
              value={settings.shortBreakMinutes}
              onChange={(v) => void toggleSetting('shortBreakMinutes', v)}
              minValue={1}
              maxValue={60}
            />
            <NumberField
              label="Long Break (min)"
              value={settings.longBreakMinutes}
              onChange={(v) => void toggleSetting('longBreakMinutes', v)}
              minValue={5}
              maxValue={120}
            />
          </div>
          <div className="flex flex-col gap-3 border-t border-separator-border pt-3">
            <Switch
              isSelected={settings.autoStartBreak}
              onChange={(v) => void toggleSetting('autoStartBreak', v)}
            >
              Auto-start break when Pomodoro finishes
            </Switch>
            <Switch
              isSelected={settings.autoStartNextPomo}
              onChange={(v) => void toggleSetting('autoStartNextPomo', v)}
            >
              Auto-start next Pomodoro after break
            </Switch>
          </div>
        </AstryxSurface>

        {/* Display, Floating Window & Hardware Toggles */}
        <AstryxSurface variant="elevated" className="p-5 flex flex-col gap-4">
          <h2 className="text-sm font-bold text-text-primary">Floating Window & Display</h2>

          <div>
            <div className="text-xs font-medium text-text-secondary mb-2">Floating Window Style</div>
            <div className="grid grid-cols-3 gap-2">
              {(['standard', 'compact', 'ring'] as FloatingWindowStyle[]).map((style) => (
                <button
                  key={style}
                  type="button"
                  onClick={() => void toggleSetting('floatingWindowStyle', style)}
                  className={cx(
                    'td-pressable rounded-xl border py-2 text-xs font-semibold capitalize cursor-pointer',
                    settings.floatingWindowStyle === style
                      ? 'border-violet-500/60 bg-violet-500/18 text-violet-300'
                      : 'border-border-button-default bg-background-secondary-default text-text-secondary'
                  )}
                >
                  {style}
                </button>
              ))}
            </div>
          </div>

          <div className="flex flex-col gap-3 border-t border-separator-border pt-3">
            <Switch
              isSelected={settings.autoFloatingWindow}
              onChange={(v) => void toggleSetting('autoFloatingWindow', v)}
            >
              Auto-open Floating Window (PiP) on start
            </Switch>
            <Switch
              isSelected={settings.autoFullscreen}
              onChange={(v) => void toggleSetting('autoFullscreen', v)}
            >
              Auto access Zen Full-Screen 5s after starting
            </Switch>
            <Switch
              isSelected={settings.antiBurnIn}
              onChange={(v) => void toggleSetting('antiBurnIn', v)}
            >
              Anti Burn-in (shift Zen elements subtly every minute)
            </Switch>
            <Switch
              isSelected={settings.syncAcrossDevices}
              onChange={(v) => void toggleSetting('syncAcrossDevices', v)}
            >
              Sync Focus state across Web, Extension & Flutter Mobile
            </Switch>
            <Switch
              isSelected={settings.uiSfxEnabled}
              onChange={(v) => void toggleSetting('uiSfxEnabled', v)}
            >
              <span className="inline-flex items-center gap-1.5">
                <Volume2 className="size-3.5 text-violet-400" />
                UI Micro-SFX (ticks, swooshes, pops & chimes)
              </span>
            </Switch>
            <Switch
              isSelected={settings.flipStartEnabled}
              onChange={(v) => void toggleSetting('flipStartEnabled', v)}
            >
              <span className="inline-flex items-center gap-1.5">
                <Smartphone className="size-3.5 text-indigo-400" />
                Flip Start (turn phone screen down to start — Flutter Mobile)
              </span>
            </Switch>
          </div>
        </AstryxSurface>
      </div>
    </div>
  );
};
