import React, { useEffect, useState } from 'react';
import { AnimatePresence, motion } from 'motion/react';
import {
  Brain,
  Check,
  CheckCircle2,
  Flame,
  Maximize2,
  Minimize2,
  Pause,
  Play,
  Search,
  Sparkles,
  Square,
  Volume2,
  VolumeX,
  Wind,
  X,
} from 'lucide-react';
import { useQuery } from '@tanstack/react-query';
import { cx } from '@/utils/cx';
import { api } from '../../../_core/api';
import { Modal, ModalBody, ModalFooter, ModalHeader } from '@/components/base/modal/modal';
import { Drawer, DrawerBody, DrawerFooter, DrawerHeader } from '@/components/base/drawer/drawer';
import { Input } from '@/components/base/input/input';
import { NumberField } from '@/components/base/number-field/number-field';
import { Button } from '@/components/base/buttons/button';
import { Switch } from '@/components/base/switch/switch';
import { FlipCounter, MagneticButton } from '@/components/libraries/obsidian/MagneticButton';
import { BenchoTaskCheckbox } from '@/components/libraries/bencho/BenchoTaskCheckbox';
import { toast } from '@/components/base/toast/toast';
import { focusSfx } from '../../audio/focusSfx';
import { SOUND_LAYERS, STUDY_SOUND_PRESETS } from '../../audio/soundscapeEngine';
import { useFocusEngine } from '../../context/FocusContext';
import { useFocusMutations } from '../../hooks/useFocusQueries';
import {
  FOCUS_TIMER_COLORS,
  FOCUS_TIMER_ICONS,
  formatClock,
  type FocusMode,
  type FocusTimer,
} from '../../types';
import { BenchoSlideToConfirm, BenchoWakeSlider, FocusAmbientAura, FocusTimerAvatar } from '../FocusPrimitives';

export const SoundscapeDrawer: React.FC<{
  isOpen: boolean;
  onOpenChange: (open: boolean) => void;
}> = ({ isOpen, onOpenChange }) => {
  const { soundMix, setSoundVolume, isSoundMuted, toggleSoundMute, updateSettings } =
    useFocusEngine();

  const applyPreset = (preset: Record<string, number>) => {
    focusSfx.playPop(true);
    SOUND_LAYERS.forEach((l) => {
      setSoundVolume(l.id, preset[l.id] ?? 0);
    });
  };

  return (
    <Drawer isOpen={isOpen} onOpenChange={onOpenChange} placement="end" size="sm">
      {({ close }) => (
        <>
          <DrawerHeader
            title="Ambient Soundscape Mixer"
            description="Synthesized 100% locally via Web Audio API — zero bandwidth, offline ready."
          />
          <DrawerBody>
            <div className="flex flex-col gap-4">
              <div className="flex items-center justify-between gap-2 rounded-2xl border border-separator-border bg-background-secondary-default/70 p-3">
                <div className="flex items-center gap-2">
                  {isSoundMuted ? (
                    <VolumeX className="size-4 text-text-tertiary" />
                  ) : (
                    <Volume2 className="size-4 text-violet-400" />
                  )}
                  <span className="text-xs font-semibold text-text-primary">
                    {isSoundMuted ? 'Soundscape Muted' : 'Master Output Active'}
                  </span>
                </div>
                <Button size="small" variant="secondary" onClick={toggleSoundMute}>
                  {isSoundMuted ? 'Unmute' : 'Mute All'}
                </Button>
              </div>

              {/* Quick Mix Presets */}
              <div className="flex flex-wrap gap-1.5">
                {STUDY_SOUND_PRESETS.map((preset) => (
                  <button
                    key={preset.id}
                    type="button"
                    title={preset.subtitle}
                    onClick={() => {
                      const fullMix: Record<string, number> = {};
                      SOUND_LAYERS.forEach((l) => {
                        fullMix[l.id] = preset.mix[l.id] ?? 0;
                      });
                      applyPreset(fullMix);
                    }}
                    className="td-pressable rounded-full border border-border-button-default bg-background-secondary-default px-3 py-1 text-[11px] font-medium text-text-primary hover:border-violet-500/40 cursor-pointer"
                  >
                    {preset.name}
                  </button>
                ))}
              </div>

              <div className="flex flex-col gap-3">
                {SOUND_LAYERS.map((layer) => {
                  const val = soundMix[layer.id] ?? 0;
                  return (
                    <div
                      key={layer.id}
                      className={cx(
                        'rounded-2xl border p-3 transition-colors',
                        val > 0.01
                          ? 'border-violet-500/40 bg-violet-500/8'
                          : 'border-separator-border bg-background-secondary-default/45'
                      )}
                    >
                      <div className="flex items-center justify-between mb-1.5">
                        <div>
                          <div className="text-xs font-semibold text-text-primary">{layer.name}</div>
                          <div className="text-[11px] text-text-tertiary">{layer.subtitle}</div>
                        </div>
                        <span className="font-mono text-xs font-semibold text-violet-400 tabular-nums">
                          {Math.round(val * 100)}%
                        </span>
                      </div>
                      <BenchoWakeSlider
                        value={val}
                        onChange={(next) => setSoundVolume(layer.id, next)}
                        label={layer.name}
                      />
                    </div>
                  );
                })}
              </div>
            </div>
          </DrawerBody>
          <DrawerFooter>
            <Button
              variant="secondary"
              onClick={() => {
                void updateSettings({ soundscapeMix: soundMix });
                toast.success('Default soundscape mix saved');
              }}
            >
              Save Default Mix
            </Button>
            <Button onClick={close}>Done</Button>
          </DrawerFooter>
        </>
      )}
    </Drawer>
  );
};

/* ============================================================================
 * 5. Post-Session Flow Rating & Task Completion Modal
 * ==========================================================================*/
