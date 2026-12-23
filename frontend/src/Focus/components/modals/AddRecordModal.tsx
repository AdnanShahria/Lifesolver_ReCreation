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

export const AddRecordModal: React.FC<{
  isOpen: boolean;
  onOpenChange: (open: boolean) => void;
  defaultTimerId?: string | null;
}> = ({ isOpen, onOpenChange, defaultTimerId }) => {
  const { timers } = useFocusEngine();
  const { createSession } = useFocusMutations();

  const [timerId, setTimerId] = useState<string>(defaultTimerId || '');
  const [label, setLabel] = useState('');
  const [durationMinutes, setDurationMinutes] = useState(40);
  const [dateStr, setDateStr] = useState(() => new Date().toISOString().slice(0, 10));
  const [startTime, setStartTime] = useState('09:00');
  const [note, setNote] = useState('');

  useEffect(() => {
    if (defaultTimerId) setTimerId(defaultTimerId);
  }, [defaultTimerId]);

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      const startedAt = new Date(`${dateStr}T${startTime}:00Z`).toISOString();
      const endedAt = new Date(
        new Date(startedAt).getTime() + durationMinutes * 60_000
      ).toISOString();
      const chosenTimer = timers.find((t) => t.id === timerId);

      await createSession.mutateAsync({
        type: chosenTimer?.mode || 'pomodoro',
        timerId: timerId || null,
        label: label.trim() || chosenTimer?.name || 'Manual Focus Record',
        durationMinutes,
        durationSeconds: durationMinutes * 60,
        plannedSeconds: durationMinutes * 60,
        startedAt,
        endedAt,
        status: 'manual',
        note: note.trim() || null,
      });
      focusSfx.playCompleteChime();
      toast.success('Focus record logged');
      onOpenChange(false);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to log record');
    }
  };

  return (
    <Modal isOpen={isOpen} onOpenChange={onOpenChange} size="md">
      {({ close }) => (
        <>
          <ModalHeader
            title="Add Focus Record"
            description="Backfill an offline or completed focus session to keep your timeline accurate."
          />
          <ModalBody>
            <form id="ls-record-form" onSubmit={(e) => void handleSave(e)} className="flex flex-col gap-4">
              <div>
                <label className="block text-xs font-medium text-text-secondary mb-1.5">
                  Timer Profile
                </label>
                <select
                  value={timerId}
                  onChange={(e) => setTimerId(e.target.value)}
                  className="w-full rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-2 text-sm text-text-primary outline-none focus:ring-2 focus:ring-violet-500/40"
                >
                  <option value="">General Focus</option>
                  {timers.map((t) => (
                    <option key={t.id} value={t.id}>
                      {t.name} ({t.defaultMinutes}m)
                    </option>
                  ))}
                </select>
              </div>

              <Input
                label="Session Label (optional)"
                placeholder="e.g. Organic Chemistry Review"
                value={label}
                onChange={setLabel}
              />

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-medium text-text-secondary mb-1.5">
                    Date
                  </label>
                  <input
                    type="date"
                    value={dateStr}
                    onChange={(e) => setDateStr(e.target.value)}
                    className="w-full rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-2 text-sm text-text-primary"
                  />
                </div>
                <div>
                  <label className="block text-xs font-medium text-text-secondary mb-1.5">
                    Start Time
                  </label>
                  <input
                    type="time"
                    value={startTime}
                    onChange={(e) => setStartTime(e.target.value)}
                    className="w-full rounded-xl border border-border-button-default bg-background-secondary-default px-3 py-2 text-sm text-text-primary"
                  />
                </div>
              </div>

              <NumberField
                label="Duration (Minutes)"
                value={durationMinutes}
                onChange={setDurationMinutes}
                minValue={1}
                maxValue={600}
              />

              <Input
                label="Focus Note (optional)"
                placeholder="Key takeaway or milestone achieved"
                value={note}
                onChange={setNote}
              />
            </form>
          </ModalBody>
          <ModalFooter>
            <Button variant="secondary" onClick={close}>
              Cancel
            </Button>
            <Button type="submit" form="ls-record-form">
              Save Record
            </Button>
          </ModalFooter>
        </>
      )}
    </Modal>
  );
};

/* ============================================================================
 * 3. Task, Timer & Mind Note Linker Modal (Matches TickTick's Task/Timer Switcher)
 * ==========================================================================*/
