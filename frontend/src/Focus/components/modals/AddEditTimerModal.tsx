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

export const AddEditTimerModal: React.FC<{
  isOpen: boolean;
  onOpenChange: (open: boolean) => void;
  editingTimer?: FocusTimer | null;
}> = ({ isOpen, onOpenChange, editingTimer }) => {
  const { createTimer, updateTimer } = useFocusMutations();
  const [name, setName] = useState('');
  const [useMonogram, setUseMonogram] = useState(false);
  const [monogram, setMonogram] = useState('S');
  const [icon, setIcon] = useState('target');
  const [color, setColor] = useState('#8b5cf6');
  const [mode, setMode] = useState<FocusMode>('pomodoro');
  const [defaultMinutes, setDefaultMinutes] = useState(25);
  const [isPinned, setIsPinned] = useState(true);

  useEffect(() => {
    if (editingTimer) {
      setName(editingTimer.name);
      setUseMonogram(Boolean(editingTimer.monogram));
      setMonogram(editingTimer.monogram || editingTimer.name.slice(0, 1).toUpperCase() || 'F');
      setIcon(editingTimer.icon || 'target');
      setColor(editingTimer.color || '#8b5cf6');
      setMode(editingTimer.mode);
      setDefaultMinutes(editingTimer.defaultMinutes);
      setIsPinned(editingTimer.isPinned);
    } else {
      setName('');
      setUseMonogram(false);
      setMonogram('S');
      setIcon('target');
      setColor('#8b5cf6');
      setMode('pomodoro');
      setDefaultMinutes(25);
      setIsPinned(true);
    }
  }, [editingTimer, isOpen]);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) {
      toast.error('Please enter a timer name');
      return;
    }
    try {
      const payload = {
        name: name.trim(),
        icon,
        monogram: useMonogram ? (monogram.trim() || name.trim().slice(0, 1)).toUpperCase() : null,
        color,
        mode,
        defaultMinutes,
        isPinned,
      };
      if (editingTimer) {
        await updateTimer.mutateAsync({ id: editingTimer.id, ...payload });
        toast.success('Timer updated');
      } else {
        await createTimer.mutateAsync(payload);
        toast.success('Custom timer created');
      }
      focusSfx.playPop(true);
      onOpenChange(false);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to save timer');
    }
  };

  return (
    <Modal isOpen={isOpen} onOpenChange={onOpenChange} size="md">
      {({ close }) => (
        <>
          <ModalHeader
            title={editingTimer ? 'Edit Focus Timer' : 'Add Timer'}
            description="Create a dedicated Pomodoro, Stopwatch, or Flowtime profile."
          />
          <ModalBody>
            <form id="ls-timer-form" onSubmit={(e) => void handleSubmit(e)} className="flex flex-col gap-4">
              <div className="flex items-center gap-3">
                <FocusTimerAvatar
                  icon={icon}
                  monogram={useMonogram ? monogram : null}
                  color={color}
                  size="lg"
                />
                <div className="flex-1">
                  <Input
                    label="Timer Name"
                    placeholder="e.g. Study, Deep Coding, Exam Prep"
                    value={name}
                    onChange={(v) => setName(v)}
                    isRequired
                  />
                </div>
              </div>

              {/* Color Swatches */}
              <div>
                <div className="text-xs font-medium text-text-secondary mb-2">Accent Color</div>
                <div className="flex flex-wrap items-center gap-2">
                  {FOCUS_TIMER_COLORS.map((hex) => (
                    <button
                      key={hex}
                      type="button"
                      onClick={() => {
                        focusSfx.playTick(1300, 0.03);
                        setColor(hex);
                      }}
                      className={cx(
                        'td-pressable size-7 rounded-full border-2 cursor-pointer transition-transform',
                        color === hex ? 'scale-110 border-white shadow-md' : 'border-transparent opacity-80 hover:opacity-100'
                      )}
                      style={{ backgroundColor: hex }}
                    />
                  ))}
                </div>
              </div>

              {/* Icon vs Monogram */}
              <div>
                <div className="flex items-center justify-between mb-2">
                  <span className="text-xs font-medium text-text-secondary">Badge Icon</span>
                  <button
                    type="button"
                    onClick={() => {
                      focusSfx.playPop(true);
                      setUseMonogram((v) => !v);
                    }}
                    className="text-xs font-medium text-violet-400 hover:underline cursor-pointer"
                  >
                    {useMonogram ? 'Switch to Vector Icons' : 'Use Letter Monogram'}
                  </button>
                </div>

                {useMonogram ? (
                  <Input
                    label="Monogram Letter (1–2 chars)"
                    value={monogram}
                    onChange={(v) => setMonogram(v.slice(0, 2).toUpperCase())}
                    placeholder="A"
                  />
                ) : (
                  <div className="grid grid-cols-8 gap-1.5 rounded-2xl border border-separator-border bg-background-secondary-default/55 p-2.5 max-h-40 overflow-y-auto">
                    {FOCUS_TIMER_ICONS.map((item) => {
                      const IconComp = item.icon;
                      const selected = icon === item.id;
                      return (
                        <button
                          key={item.id}
                          type="button"
                          title={item.label}
                          onClick={() => {
                            focusSfx.playTick(1250, 0.03);
                            setIcon(item.id);
                          }}
                          className={cx(
                            'td-pressable flex size-9 items-center justify-center rounded-xl border cursor-pointer',
                            selected
                              ? 'border-violet-500 bg-violet-500/20 text-violet-300'
                              : 'border-transparent text-text-secondary hover:bg-background-tertiary-hover hover:text-text-primary'
                          )}
                        >
                          <IconComp className="size-4" />
                        </button>
                      );
                    })}
                  </div>
                )}
              </div>

              {/* Timer Mode */}
              <div>
                <div className="text-xs font-medium text-text-secondary mb-2">Timer Mode</div>
                <div className="grid grid-cols-3 gap-2">
                  {(
                    [
                      { id: 'pomodoro', label: 'Pomo', desc: 'Countdown' },
                      { id: 'stopwatch', label: 'Stopwatch', desc: 'Count-up' },
                      { id: 'flowtime', label: 'Flowtime', desc: 'Smart break' },
                    ] as const
                  ).map((m) => (
                    <button
                      key={m.id}
                      type="button"
                      onClick={() => {
                        focusSfx.playTick(1350, 0.03);
                        setMode(m.id);
                      }}
                      className={cx(
                        'td-pressable flex flex-col items-start rounded-xl border p-2.5 text-left cursor-pointer',
                        mode === m.id
                          ? 'border-violet-500/60 bg-violet-500/15 text-text-primary'
                          : 'border-border-button-default bg-background-secondary-default text-text-secondary hover:text-text-primary'
                      )}
                    >
                      <span className="text-xs font-semibold">{m.label}</span>
                      <span className="text-[10px] text-text-tertiary">{m.desc}</span>
                    </button>
                  ))}
                </div>
              </div>

              {mode !== 'stopwatch' && (
                <NumberField
                  label="Default Duration (Minutes)"
                  value={defaultMinutes}
                  onChange={(v) => setDefaultMinutes(v)}
                  minValue={1}
                  maxValue={360}
                />
              )}

              <Switch
                isSelected={isPinned}
                onChange={(val) => {
                  focusSfx.playPop(val);
                  setIsPinned(val);
                }}
              >
                Pin to Focus Sidebar Quick Timers
              </Switch>
            </form>
          </ModalBody>
          <ModalFooter>
            <Button variant="secondary" onClick={close}>
              Cancel
            </Button>
            <Button type="submit" form="ls-timer-form">
              <Check className="size-4 mr-1" />
              {editingTimer ? 'Save Changes' : 'Create Timer'}
            </Button>
          </ModalFooter>
        </>
      )}
    </Modal>
  );
};

/* ============================================================================
 * 2. Manual Backfill (+ Add Record) Modal
 * ==========================================================================*/
