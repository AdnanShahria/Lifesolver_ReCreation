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

export const CompletionFeedbackModal: React.FC = () => {
  const {
    completionReceipt,
    dismissCompletionReceipt,
    rateCompletedSession,
    startBreak,
  } = useFocusEngine();
  const [markDone, setMarkDone] = useState(false);
  const [selectedRating, setSelectedRating] = useState<1 | 2 | 3>(3);

  useEffect(() => {
    setMarkDone(false);
    setSelectedRating(3);
  }, [completionReceipt?.session.id]);

  return (
    <Modal
      isOpen={Boolean(completionReceipt)}
      onOpenChange={(open) => {
        if (!open) dismissCompletionReceipt();
      }}
      size="sm"
    >
      {({ close }) => (
        <>
          <ModalHeader
            title="Session Complete"
            description={`Logged ${completionReceipt?.session.durationMinutes ?? 0}m on "${completionReceipt?.session.label || 'Focus'}".`}
          />
          <ModalBody>
            <div className="flex flex-col gap-4">
              <div>
                <div className="text-xs font-medium text-text-secondary mb-2">
                  How did your focus feel?
                </div>
                <div className="grid grid-cols-3 gap-2">
                  {(
                    [
                      { rating: 3, label: 'Deep Flow', icon: Flame, tone: 'text-violet-400 border-violet-500/50 bg-violet-500/15' },
                      { rating: 2, label: 'Steady', icon: Sparkles, tone: 'text-emerald-400 border-emerald-500/50 bg-emerald-500/15' },
                      { rating: 1, label: 'Distracted', icon: Wind, tone: 'text-amber-400 border-amber-500/50 bg-amber-500/15' },
                    ] as const
                  ).map((opt) => {
                    const Icon = opt.icon;
                    const active = selectedRating === opt.rating;
                    return (
                      <button
                        key={opt.rating}
                        type="button"
                        onClick={() => {
                          focusSfx.playPop(true);
                          setSelectedRating(opt.rating);
                        }}
                        className={cx(
                          'td-pressable flex flex-col items-center gap-1.5 rounded-xl border p-3 text-xs font-semibold cursor-pointer',
                          active
                            ? opt.tone
                            : 'border-separator-border bg-background-secondary-default text-text-secondary'
                        )}
                      >
                        <Icon className="size-4" />
                        <span>{opt.label}</span>
                      </button>
                    );
                  })}
                </div>
              </div>

              {completionReceipt?.linkedTaskTitle && (
                <div className="flex items-center gap-3 rounded-xl border border-separator-border bg-background-secondary-default/70 p-3">
                  <BenchoTaskCheckbox
                    checked={markDone}
                    onClick={() => {
                      focusSfx.playPop(!markDone);
                      setMarkDone((v) => !v);
                    }}
                  />
                  <div className="min-w-0 flex-1">
                    <div className="text-xs font-semibold text-text-primary truncate">
                      Mark "{completionReceipt.linkedTaskTitle}" Done
                    </div>
                    <div className="text-[11px] text-text-tertiary">
                      Sync directly with Planner OS
                    </div>
                  </div>
                </div>
              )}
            </div>
          </ModalBody>
          <ModalFooter>
            <Button
              variant="secondary"
              onClick={() => {
                void rateCompletedSession(selectedRating, markDone);
                startBreak(completionReceipt?.recommendedBreakMinutes);
                close();
              }}
            >
              Take {completionReceipt?.recommendedBreakMinutes ?? 5}m Break
            </Button>
            <Button
              onClick={() => {
                void rateCompletedSession(selectedRating, markDone);
                close();
              }}
            >
              Save & Continue
            </Button>
          </ModalFooter>
        </>
      )}
    </Modal>
  );
};

/* ============================================================================
 * 6. Zen Full-Screen Overlay (Anti Burn-in Shift + Break Breathing Coach)
 * ==========================================================================*/
