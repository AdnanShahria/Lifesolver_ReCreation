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
import { api } from '../../_core/api';
import { Modal, ModalBody, ModalFooter, ModalHeader } from '@/components/base/modal/modal';
import { Drawer, DrawerBody, DrawerFooter, DrawerHeader } from '@/components/base/drawer/drawer';
import { Input } from '@/components/base/input/input';
import { NumberField } from '@/components/base/number-field/number-field';
import { Button } from '@/components/base/buttons/button';
import { Switch } from '@/components/base/switch/switch';
import { FlipCounter, MagneticButton } from '@/components/libraries/obsidian/MagneticButton';
import { BenchoTaskCheckbox } from '@/components/libraries/bencho/BenchoTaskCheckbox';
import { toast } from '@/components/base/toast/toast';
import { focusSfx } from '../audio/focusSfx';
import { SOUND_LAYERS, STUDY_SOUND_PRESETS } from '../audio/soundscapeEngine';
import { useFocusEngine } from '../context/FocusContext';
import { useFocusMutations } from '../hooks/useFocusQueries';
import {
  FOCUS_TIMER_COLORS,
  FOCUS_TIMER_ICONS,
  formatClock,
  type FocusMode,
  type FocusTimer,
} from '../types';
import { BenchoSlideToConfirm, BenchoWakeSlider, FocusAmbientAura, FocusTimerAvatar } from './FocusPrimitives';

/* ============================================================================
 * 1. Add / Edit Custom Focus Timer Modal
 * ==========================================================================*/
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
export const TaskMindLinkerModal: React.FC<{
  isOpen: boolean;
  onOpenChange: (open: boolean) => void;
}> = ({ isOpen, onOpenChange }) => {
  const {
    timers,
    activeTimer,
    selectTimer,
    linkedTask,
    setLinkedTask,
    linkedMindNote,
    setLinkedMindNote,
  } = useFocusEngine();

  const [tab, setTab] = useState<'task' | 'timer' | 'mind'>('task');
  const [search, setSearch] = useState('');

  const { data: tasks = [] } = useQuery({
    queryKey: ['focus', 'planner-tasks-picker'],
    queryFn: async () => {
      const res = await api.get<{ tasks?: Array<{ id: string; title: string; status: string; dueDate?: string | null }> }>(
        '/api/planner/tasks?limit=120'
      );
      return Array.isArray(res) ? res : res.tasks || [];
    },
    enabled: isOpen,
    staleTime: 60_000,
  });

  const { data: mindNotes = [] } = useQuery({
    queryKey: ['focus', 'mind-notes-picker'],
    queryFn: async () => {
      const res = await api.get<{ notes?: Array<{ id: string; title: string; noteType?: string }> }>(
        '/api/mind/notes?limit=60'
      );
      return Array.isArray(res) ? res : res.notes || [];
    },
    enabled: isOpen,
    staleTime: 60_000,
  });

  const todayIso = new Date().toISOString().slice(0, 10);
  const q = search.trim().toLowerCase();

  const filteredTasks = tasks.filter((t) => t.title.toLowerCase().includes(q));
  const overdueTasks = filteredTasks.filter(
    (t) => t.status !== 'done' && t.dueDate && t.dueDate.slice(0, 10) < todayIso
  );
  const todayTasks = filteredTasks.filter(
    (t) => t.status !== 'done' && (!t.dueDate || t.dueDate.slice(0, 10) >= todayIso)
  );
  const completedTasks = filteredTasks.filter((t) => t.status === 'done').slice(0, 8);

  const filteredNotes = mindNotes.filter((n) => (n.title || 'Untitled').toLowerCase().includes(q));

  return (
    <Modal isOpen={isOpen} onOpenChange={onOpenChange} size="md">
      {({ close }) => (
        <>
          <ModalHeader
            title="Select Focus Target"
            description="Link a Planner Task, Custom Timer, or Mind Study Note to this session."
          />
          <ModalBody>
            <div className="flex flex-col gap-3">
              {/* Top Mode Switcher: Task | Timer | Mind */}
              <div className="grid grid-cols-3 gap-1 rounded-xl bg-background-secondary-default p-1 border border-separator-border">
                {(
                  [
                    { id: 'task', label: 'Task' },
                    { id: 'timer', label: 'Timer' },
                    { id: 'mind', label: 'Mind Note' },
                  ] as const
                ).map((item) => (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => {
                      focusSfx.playTick(1250, 0.03);
                      setTab(item.id);
                    }}
                    className={cx(
                      'td-pill-slide rounded-lg py-1.5 text-xs font-semibold cursor-pointer',
                      tab === item.id
                        ? 'bg-violet-500/20 text-violet-300 border border-violet-500/35'
                        : 'text-text-secondary hover:text-text-primary'
                    )}
                  >
                    {item.label}
                  </button>
                ))}
              </div>

              <div className="relative">
                <Search className="absolute left-3 top-1/2 -translate-y-1/2 size-4 text-text-tertiary" />
                <input
                  type="text"
                  value={search}
                  onChange={(e) => setSearch(e.target.value)}
                  placeholder={`Search ${tab === 'task' ? 'Planner tasks' : tab === 'timer' ? 'timers' : 'study notes'}...`}
                  className="w-full rounded-xl border border-border-button-default bg-background-secondary-default pl-9 pr-3 py-2 text-sm text-text-primary placeholder:text-text-tertiary outline-none focus:ring-2 focus:ring-violet-500/40"
                />
              </div>

              <div className="max-h-72 overflow-y-auto flex flex-col gap-3 pr-1">
                {tab === 'task' && (
                  <>
                    {overdueTasks.length > 0 && (
                      <div className="rounded-xl border border-separator-border bg-background-secondary-default/55 p-2.5">
                        <div className="text-[11px] font-semibold uppercase tracking-wider text-rose-400 mb-1.5">
                          Overdue
                        </div>
                        <div className="flex flex-col gap-1">
                          {overdueTasks.map((t) => (
                            <button
                              key={t.id}
                              type="button"
                              onClick={() => {
                                setLinkedTask({ id: t.id, title: t.title });
                                setLinkedMindNote(null);
                                focusSfx.playPop(true);
                                close();
                              }}
                              className={cx(
                                'td-pressable flex items-center justify-between rounded-lg px-2.5 py-2 text-left text-xs cursor-pointer',
                                linkedTask?.id === t.id
                                  ? 'bg-violet-500/20 text-violet-200'
                                  : 'hover:bg-background-tertiary-hover text-text-primary'
                              )}
                            >
                              <span className="truncate font-medium">{t.title}</span>
                              <span className="text-[11px] text-rose-400 shrink-0 ml-2">
                                {t.dueDate?.slice(5, 10)}
                              </span>
                            </button>
                          ))}
                        </div>
                      </div>
                    )}

                    <div className="rounded-xl border border-separator-border bg-background-secondary-default/55 p-2.5">
                      <div className="text-[11px] font-semibold uppercase tracking-wider text-text-tertiary mb-1.5">
                        Active & Today
                      </div>
                      {todayTasks.length === 0 ? (
                        <div className="text-xs text-text-tertiary py-3 text-center">
                          No matching active tasks
                        </div>
                      ) : (
                        <div className="flex flex-col gap-1">
                          {todayTasks.map((t) => (
                            <button
                              key={t.id}
                              type="button"
                              onClick={() => {
                                setLinkedTask({ id: t.id, title: t.title });
                                setLinkedMindNote(null);
                                focusSfx.playPop(true);
                                close();
                              }}
                              className={cx(
                                'td-pressable flex items-center justify-between rounded-lg px-2.5 py-2 text-left text-xs cursor-pointer',
                                linkedTask?.id === t.id
                                  ? 'bg-violet-500/20 text-violet-200'
                                  : 'hover:bg-background-tertiary-hover text-text-primary'
                              )}
                            >
                              <span className="truncate font-medium">{t.title}</span>
                              {t.dueDate && (
                                <span className="text-[11px] text-sky-400 shrink-0 ml-2">
                                  {t.dueDate.slice(5, 10)}
                                </span>
                              )}
                            </button>
                          ))}
                        </div>
                      )}
                    </div>

                    {completedTasks.length > 0 && (
                      <div className="rounded-xl border border-separator-border bg-background-secondary-default/35 p-2.5">
                        <div className="text-[11px] font-semibold uppercase tracking-wider text-text-tertiary mb-1.5">
                          Completed
                        </div>
                        <div className="flex flex-col gap-1">
                          {completedTasks.map((t) => (
                            <button
                              key={t.id}
                              type="button"
                              onClick={() => {
                                setLinkedTask({ id: t.id, title: t.title });
                                setLinkedMindNote(null);
                                focusSfx.playPop(true);
                                close();
                              }}
                              className="flex items-center justify-between rounded-lg px-2.5 py-1.5 text-left text-xs text-text-tertiary hover:bg-background-tertiary-hover cursor-pointer"
                            >
                              <span className="truncate line-through">{t.title}</span>
                            </button>
                          ))}
                        </div>
                      </div>
                    )}
                  </>
                )}

                {tab === 'timer' && (
                  <div className="flex flex-col gap-1.5">
                    {timers
                      .filter((t) => t.name.toLowerCase().includes(q))
                      .map((t) => (
                        <button
                          key={t.id}
                          type="button"
                          onClick={() => {
                            selectTimer(t);
                            setLinkedTask(null);
                            setLinkedMindNote(null);
                            close();
                          }}
                          className={cx(
                            'td-pressable flex items-center justify-between rounded-xl border p-2.5 text-left cursor-pointer',
                            activeTimer?.id === t.id
                              ? 'border-violet-500/60 bg-violet-500/15'
                              : 'border-separator-border bg-background-secondary-default/60 hover:bg-background-secondary-default'
                          )}
                        >
                          <div className="flex items-center gap-2.5">
                            <FocusTimerAvatar
                              icon={t.icon}
                              monogram={t.monogram}
                              color={t.color}
                              size="sm"
                            />
                            <div>
                              <div className="text-xs font-semibold text-text-primary">{t.name}</div>
                              <div className="text-[11px] text-text-tertiary capitalize">
                                {t.mode} • {t.defaultMinutes}m
                              </div>
                            </div>
                          </div>
                          {activeTimer?.id === t.id && (
                            <CheckCircle2 className="size-4 text-violet-400" />
                          )}
                        </button>
                      ))}
                  </div>
                )}

                {tab === 'mind' && (
                  <div className="flex flex-col gap-1.5">
                    {filteredNotes.length === 0 ? (
                      <div className="text-xs text-text-tertiary py-6 text-center">
                        No study notes found in Mind OS
                      </div>
                    ) : (
                      filteredNotes.map((n) => (
                        <button
                          key={n.id}
                          type="button"
                          onClick={() => {
                            setLinkedMindNote({ id: n.id, title: n.title || 'Study Note' });
                            setLinkedTask(null);
                            focusSfx.playPop(true);
                            close();
                          }}
                          className={cx(
                            'td-pressable flex items-center justify-between rounded-xl border p-2.5 text-left cursor-pointer',
                            linkedMindNote?.id === n.id
                              ? 'border-indigo-500/60 bg-indigo-500/15'
                              : 'border-separator-border bg-background-secondary-default/60 hover:bg-background-secondary-default'
                          )}
                        >
                          <div className="flex items-center gap-2.5 min-w-0">
                            <Brain className="size-4 text-indigo-400 shrink-0" />
                            <span className="truncate text-xs font-medium text-text-primary">
                              {n.title || 'Untitled Note'}
                            </span>
                          </div>
                        </button>
                      ))
                    )}
                  </div>
                )}
              </div>
            </div>
          </ModalBody>
          <ModalFooter>
            {(linkedTask || linkedMindNote || activeTimer) && (
              <Button
                variant="secondary"
                onClick={() => {
                  setLinkedTask(null);
                  setLinkedMindNote(null);
                  selectTimer(null);
                  close();
                }}
              >
                Clear Target
              </Button>
            )}
            <Button variant="secondary" onClick={close}>
              Close
            </Button>
          </ModalFooter>
        </>
      )}
    </Modal>
  );
};

/* ============================================================================
 * 4. Multi-Layer Procedural Soundscape Mixer Drawer
 * ==========================================================================*/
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
export const ZenFullscreenOverlay: React.FC = () => {
  const {
    isZenFullscreen,
    setZenFullscreen,
    phase,
    remainingSeconds,
    activeLabel,
    activeColor,
    settings,
    pauseSession,
    resumeSession,
    stopSession,
    startSession,
    skipBreak,
  } = useFocusEngine();

  const [burnOffset, setBurnOffset] = useState({ x: 0, y: 0 });
  const [breathPhase, setBreathPhase] = useState<'Inhale' | 'Hold' | 'Exhale'>('Inhale');

  // OLED Anti Burn-in subtle shift every 60s
  useEffect(() => {
    if (!isZenFullscreen || !settings.antiBurnIn) {
      setBurnOffset({ x: 0, y: 0 });
      return;
    }
    const id = window.setInterval(() => {
      setBurnOffset({
        x: Math.round((Math.random() - 0.5) * 10),
        y: Math.round((Math.random() - 0.5) * 10),
      });
    }, 60_000);
    return () => window.clearInterval(id);
  }, [isZenFullscreen, settings.antiBurnIn]);

  // 4-4-4 Box Breathing cycle during break
  useEffect(() => {
    if (!isZenFullscreen || phase !== 'break') return;
    const states: Array<'Inhale' | 'Hold' | 'Exhale'> = ['Inhale', 'Hold', 'Exhale', 'Hold'];
    let idx = 0;
    const id = window.setInterval(() => {
      idx = (idx + 1) % states.length;
      setBreathPhase(states[idx]);
    }, 4000);
    return () => window.clearInterval(id);
  }, [isZenFullscreen, phase]);

  useEffect(() => {
    if (!isZenFullscreen) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setZenFullscreen(false);
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [isZenFullscreen, setZenFullscreen]);

  return (
    <AnimatePresence>
      {isZenFullscreen && (
        <motion.div
          initial={{ opacity: 0, scale: 0.98 }}
          animate={{ opacity: 1, scale: 1 }}
          exit={{ opacity: 0, scale: 0.98 }}
          transition={{ duration: 0.28, ease: [0.16, 1, 0.3, 1] }}
          className="fixed inset-0 z-[120] flex flex-col items-center justify-center bg-[#060609] text-zinc-100 select-none overflow-hidden"
        >
          <FocusAmbientAura color={activeColor} active={phase === 'running' || phase === 'break'} className="size-[420px]" />

          <button
            type="button"
            onClick={() => {
              focusSfx.playSwoosh('left');
              setZenFullscreen(false);
            }}
            className="td-pressable absolute top-6 right-6 flex items-center gap-2 rounded-full border border-white/15 bg-white/5 px-4 py-2 text-xs font-medium text-zinc-300 hover:bg-white/12 cursor-pointer"
          >
            <Minimize2 className="size-3.5" />
            Exit Zen (Esc)
          </button>

          <motion.div
            animate={{ x: burnOffset.x, y: burnOffset.y }}
            transition={{ duration: 1.2, ease: 'easeInOut' }}
            className="relative z-10 flex flex-col items-center gap-6"
          >
            <div className="flex items-center gap-2 rounded-full border border-white/10 bg-white/5 px-3.5 py-1 text-xs font-semibold uppercase tracking-widest text-zinc-300">
              <span className="size-2 rounded-full" style={{ backgroundColor: activeColor }} />
              {activeLabel}
            </div>

            <div className="font-mono text-7xl sm:text-8xl font-bold tracking-tight tabular-nums">
              <FlipCounter value={formatClock(remainingSeconds)} />
            </div>

            {phase === 'break' && (
              <motion.div
                animate={{ scale: breathPhase === 'Inhale' ? 1.15 : breathPhase === 'Exhale' ? 0.92 : 1.05 }}
                transition={{ duration: 3.6, ease: 'easeInOut' }}
                className="flex items-center gap-2 rounded-full border border-emerald-500/30 bg-emerald-500/12 px-5 py-2 text-sm font-medium text-emerald-300"
              >
                <Wind className="size-4" />
                Guided Breathing: {breathPhase}
              </motion.div>
            )}

            <div className="flex items-center gap-4 mt-2">
              {phase === 'idle' ? (
                <MagneticButton
                  onClick={() => startSession()}
                  className="rounded-full bg-violet-600 px-8 py-3.5 text-sm font-semibold text-white shadow-lg shadow-violet-600/30"
                >
                  <span className="flex items-center gap-2">
                    <Play className="size-4 fill-current" /> Start Focus
                  </span>
                </MagneticButton>
              ) : phase === 'paused' ? (
                <MagneticButton
                  onClick={resumeSession}
                  className="rounded-full bg-violet-600 px-8 py-3.5 text-sm font-semibold text-white shadow-lg shadow-violet-600/30"
                >
                  <span className="flex items-center gap-2">
                    <Play className="size-4 fill-current" /> Resume
                  </span>
                </MagneticButton>
              ) : phase === 'break' ? (
                <Button variant="secondary" onClick={skipBreak}>
                  Skip Break
                </Button>
              ) : (
                <MagneticButton
                  onClick={pauseSession}
                  className="rounded-full bg-violet-600 px-8 py-3.5 text-sm font-semibold text-white shadow-lg shadow-violet-600/30"
                >
                  <span className="flex items-center gap-2">
                    <Pause className="size-4 fill-current" /> Pause
                  </span>
                </MagneticButton>
              )}

              {phase !== 'idle' && phase !== 'break' && (
                settings.strictMode ? (
                  <BenchoSlideToConfirm onConfirm={() => void stopSession(true)} />
                ) : (
                  <button
                    type="button"
                    onClick={() => void stopSession(false)}
                    className="td-pressable flex size-12 items-center justify-center rounded-full border border-white/15 bg-white/8 text-zinc-200 hover:bg-rose-500/20 hover:text-rose-300 cursor-pointer"
                    title="Stop & Save"
                  >
                    <Square className="size-4 fill-current" />
                  </button>
                )
              )}
            </div>
          </motion.div>
        </motion.div>
      )}
    </AnimatePresence>
  );
};
