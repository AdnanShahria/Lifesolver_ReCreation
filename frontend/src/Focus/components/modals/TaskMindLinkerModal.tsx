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
