import React, { useState } from 'react';
import {
  Flag,
  Inbox,
  Tag,
  Mail,
  FileCode2,
  StickyNote,
  Settings2,
  ChevronRight,
  Check,
  Plus,
  Sparkles
} from 'lucide-react';
import type { PriorityLevel, TaskKind, TaskList } from '../types';
import { cx } from '@/utils/cx';

export interface QuickAddBoxSettings {
  smartNlp: boolean;
  keepFocusAfterAdd: boolean;
}

const SETTINGS_STORAGE_KEY = 'lifesolver.planner.quickadd.settings';

export function loadQuickAddSettings(): QuickAddBoxSettings {
  try {
    const raw = localStorage.getItem(SETTINGS_STORAGE_KEY);
    if (!raw) return { smartNlp: true, keepFocusAfterAdd: true };
    const parsed = JSON.parse(raw);
    return {
      smartNlp: parsed?.smartNlp !== undefined ? Boolean(parsed.smartNlp) : true,
      keepFocusAfterAdd:
        parsed?.keepFocusAfterAdd !== undefined ? Boolean(parsed.keepFocusAfterAdd) : true
    };
  } catch {
    return { smartNlp: true, keepFocusAfterAdd: true };
  }
}

export function saveQuickAddSettings(next: QuickAddBoxSettings): void {
  try {
    localStorage.setItem(SETTINGS_STORAGE_KEY, JSON.stringify(next));
  } catch {
    // ignore storage errors
  }
}

export interface QuickAddTemplate {
  id: string;
  label: string;
  title: string;
  priority: PriorityLevel;
  tags: string[];
  subtasks?: string[];
}

export const QUICK_ADD_TEMPLATES: QuickAddTemplate[] = [
  {
    id: 'deep-work',
    label: 'Deep Work Sprint',
    title: 'Deep Work Focus Block (90m)',
    priority: 'high',
    tags: ['focus', 'deep-work'],
    subtasks: ['Silence notifications', 'Define single deliverable', 'Log session notes']
  },
  {
    id: 'bug-triage',
    label: 'Bug Investigation',
    title: 'Investigate & fix issue',
    priority: 'urgent',
    tags: ['bug', 'triage'],
    subtasks: ['Reproduce locally', 'Identify root cause', 'Add regression check']
  },
  {
    id: 'client-followup',
    label: 'Client Follow-up',
    title: 'Follow up with client via OrbitMail',
    priority: 'medium',
    tags: ['client', 'comms']
  },
  {
    id: 'study-session',
    label: 'Study Session',
    title: 'Study & active recall review',
    priority: 'low',
    tags: ['study'],
    subtasks: ['Review key concepts', 'Practice problems']
  }
];

interface QuickAddPopoverProps {
  priority: PriorityLevel;
  onChangePriority: (priority: PriorityLevel) => void;
  listId: string | null;
  onChangeListId: (listId: string | null) => void;
  lists: TaskList[];
  tags: string[];
  availableTags?: string[];
  onChangeTags: (tags: string[]) => void;
  orbitmailNotify: boolean;
  onToggleOrbitmail: (next: boolean) => void;
  kind: TaskKind;
  onChangeKind: (kind: TaskKind) => void;
  settings: QuickAddBoxSettings;
  onChangeSettings: (next: QuickAddBoxSettings) => void;
  onApplyTemplate: (template: QuickAddTemplate) => void;
  onClose?: () => void;
  align?: 'left' | 'right';
}

const PRIORITY_FLAGS: Array<{
  id: PriorityLevel;
  label: string;
  colorHex: string;
  activeRing: string;
}> = [
  {
    id: 'urgent',
    label: 'Urgent',
    colorHex: '#E03131',
    activeRing: 'ring-2 ring-[#E03131]/50 bg-[#E03131]/12'
  },
  {
    id: 'high',
    label: 'High',
    colorHex: '#FFB000',
    activeRing: 'ring-2 ring-[#FFB000]/50 bg-[#FFB000]/12'
  },
  {
    id: 'low',
    label: 'Normal / Low',
    colorHex: '#4772FA',
    activeRing: 'ring-2 ring-[#4772FA]/50 bg-[#4772FA]/12'
  },
  {
    id: 'none',
    label: 'None',
    colorHex: '#8d8d93',
    activeRing: 'ring-2 ring-border-button-active bg-background-tertiary-default'
  }
];

export const QuickAddPopover: React.FC<QuickAddPopoverProps> = ({
  priority,
  onChangePriority,
  listId,
  onChangeListId,
  lists,
  tags,
  availableTags = [],
  onChangeTags,
  orbitmailNotify,
  onToggleOrbitmail,
  kind,
  onChangeKind,
  settings,
  onChangeSettings,
  onApplyTemplate,
  onClose,
  align = 'right'
}) => {
  const [expandedPanel, setExpandedPanel] = useState<
    'list' | 'tags' | 'template' | 'settings' | null
  >(null);
  const [newTagText, setNewTagText] = useState('');

  const selectedList = lists.find((l) => l.id === listId);
  const allTagOptions = Array.from(new Set([...availableTags, ...tags]));

  const toggleSubpanel = (panel: 'list' | 'tags' | 'template' | 'settings') => {
    setExpandedPanel((prev) => (prev === panel ? null : panel));
  };

  const handleToggleTag = (tag: string) => {
    const clean = tag.trim().toLowerCase().replace(/^#/, '');
    if (!clean) return;
    if (tags.includes(clean)) {
      onChangeTags(tags.filter((t) => t !== clean));
    } else {
      onChangeTags([...tags, clean]);
    }
  };

  const handleAddQuickTag = (e: React.FormEvent) => {
    e.preventDefault();
    const clean = newTagText.trim().toLowerCase().replace(/^#/, '');
    if (!clean) return;
    if (!tags.includes(clean)) {
      onChangeTags([...tags, clean]);
    }
    setNewTagText('');
  };

  return (
    <div
      onClick={(e) => e.stopPropagation()}
      onMouseDown={(e) => e.stopPropagation()}
      className={cx(
        'td-popover-enter absolute top-full mt-2 z-50 w-64 rounded-2xl border border-border-button-default bg-background-primary-default/95 backdrop-blur-2xl shadow-sidebar p-2 text-xs text-text-primary select-none',
        align === 'right' ? 'right-0' : 'left-0'
      )}
    >
      {/* ── Priority Row ── */}
      <div className="px-2 pt-1 pb-2 border-b border-separator-border">
        <div className="text-[10px] font-semibold uppercase tracking-wider text-text-tertiary mb-1.5">
          Priority
        </div>
        <div className="grid grid-cols-4 gap-1.5">
          {PRIORITY_FLAGS.map((flag) => {
            const isSelected =
              flag.id === 'low'
                ? priority === 'low' || priority === 'medium'
                : priority === flag.id;
            return (
              <button
                key={flag.id}
                type="button"
                title={flag.label}
                onClick={() => onChangePriority(flag.id)}
                className={cx(
                  'td-pressable h-8 rounded-xl flex items-center justify-center transition-all hover:bg-background-secondary-default',
                  isSelected && flag.activeRing
                )}
              >
                <Flag
                  className="size-4"
                  style={{
                    color: flag.colorHex,
                    fill: isSelected ? flag.colorHex : 'transparent'
                  }}
                />
              </button>
            );
          })}
        </div>
      </div>

      {/* ── Menu Rows ── */}
      <div className="py-1 space-y-0.5">
        {/* List / Inbox */}
        <button
          type="button"
          onClick={() => toggleSubpanel('list')}
          className="td-pressable w-full flex items-center justify-between px-2.5 py-2 rounded-xl text-xs font-medium text-text-primary hover:bg-background-secondary-default"
        >
          <span className="flex items-center gap-2.5 min-w-0">
            {selectedList && !selectedList.isInbox ? (
              <span
                className="size-2.5 rounded-full shrink-0"
                style={{ backgroundColor: selectedList.color }}
              />
            ) : (
              <Inbox className="size-4 text-text-secondary shrink-0" />
            )}
            <span className="truncate">
              {selectedList ? selectedList.name : 'Inbox'}
            </span>
          </span>
          <ChevronRight
            className={cx(
              'size-3.5 text-text-tertiary transition-transform',
              expandedPanel === 'list' && 'rotate-90'
            )}
          />
        </button>

        {expandedPanel === 'list' && (
          <div className="td-section-collapse mx-1 mb-1 max-h-40 overflow-y-auto rounded-xl border border-separator-border bg-background-secondary-default/75 p-1 space-y-0.5">
            <button
              type="button"
              onClick={() => {
                onChangeListId(null);
                setExpandedPanel(null);
              }}
              className={cx(
                'w-full flex items-center justify-between px-2 py-1.5 rounded-lg text-[11px] font-medium hover:bg-background-primary-default',
                !listId ? 'text-accent-500 font-semibold' : 'text-text-secondary'
              )}
            >
              <span className="flex items-center gap-2">
                <Inbox className="size-3.5" />
                <span>Inbox</span>
              </span>
              {!listId && <Check className="size-3" />}
            </button>
            {lists
              .filter((l) => !l.isInbox)
              .map((l) => (
                <button
                  key={l.id}
                  type="button"
                  onClick={() => {
                    onChangeListId(l.id);
                    setExpandedPanel(null);
                  }}
                  className={cx(
                    'w-full flex items-center justify-between px-2 py-1.5 rounded-lg text-[11px] font-medium hover:bg-background-primary-default',
                    listId === l.id ? 'text-accent-500 font-semibold' : 'text-text-primary'
                  )}
                >
                  <span className="flex items-center gap-2 min-w-0">
                    <span
                      className="size-2 rounded-full shrink-0"
                      style={{ backgroundColor: l.color }}
                    />
                    <span className="truncate">{l.name}</span>
                  </span>
                  {listId === l.id && <Check className="size-3 shrink-0" />}
                </button>
              ))}
          </div>
        )}

        {/* Tags */}
        <button
          type="button"
          onClick={() => toggleSubpanel('tags')}
          className="td-pressable w-full flex items-center justify-between px-2.5 py-2 rounded-xl text-xs font-medium text-text-primary hover:bg-background-secondary-default"
        >
          <span className="flex items-center gap-2.5 min-w-0">
            <Tag className="size-4 text-text-secondary shrink-0" />
            <span>Tags</span>
            {tags.length > 0 && (
              <span className="px-1.5 py-0.5 rounded-full bg-accent-500/15 text-accent-500 text-[10px] font-mono tabular-nums">
                {tags.length}
              </span>
            )}
          </span>
          <ChevronRight
            className={cx(
              'size-3.5 text-text-tertiary transition-transform',
              expandedPanel === 'tags' && 'rotate-90'
            )}
          />
        </button>

        {expandedPanel === 'tags' && (
          <div className="td-section-collapse mx-1 mb-1 rounded-xl border border-separator-border bg-background-secondary-default/75 p-2 space-y-2">
            <form onSubmit={handleAddQuickTag} className="flex items-center gap-1">
              <input
                type="text"
                value={newTagText}
                onChange={(e) => setNewTagText(e.target.value)}
                placeholder="#tag name..."
                className="flex-1 min-w-0 px-2 py-1 rounded-lg border border-border-button-default bg-background-primary-default text-[11px] text-text-primary placeholder:text-text-placeholder focus:outline-none focus:border-accent-500"
              />
              <button
                type="submit"
                disabled={!newTagText.trim()}
                className="p-1 rounded-lg bg-accent-600 text-text-white disabled:opacity-40"
                title="Add tag"
              >
                <Plus className="size-3.5" />
              </button>
            </form>

            {allTagOptions.length > 0 ? (
              <div className="flex flex-wrap gap-1 max-h-28 overflow-y-auto">
                {allTagOptions.map((tg) => {
                  const active = tags.includes(tg);
                  return (
                    <button
                      key={tg}
                      type="button"
                      onClick={() => handleToggleTag(tg)}
                      className={cx(
                        'px-2 py-0.5 rounded-full text-[11px] font-medium border transition-colors',
                        active
                          ? 'bg-accent-500/15 text-accent-500 border-accent-500/40'
                          : 'bg-background-primary-default text-text-secondary border-separator-border hover:text-text-primary'
                      )}
                    >
                      #{tg}
                    </button>
                  );
                })}
              </div>
            ) : (
              <p className="text-[10px] text-text-tertiary">Type a tag above and press Enter.</p>
            )}
          </div>
        )}

        {/* OrbitMail Alert Toggle */}
        <button
          type="button"
          onClick={() => onToggleOrbitmail(!orbitmailNotify)}
          className="td-pressable w-full flex items-center justify-between px-2.5 py-2 rounded-xl text-xs font-medium text-text-primary hover:bg-background-secondary-default"
        >
          <span className="flex items-center gap-2.5">
            <Mail
              className={cx(
                'size-4 shrink-0',
                orbitmailNotify ? 'text-accent-500' : 'text-text-secondary'
              )}
            />
            <span>OrbitMail Reminder</span>
          </span>
          <span
            className={cx(
              'w-7 h-4 rounded-full p-0.5 transition-colors flex items-center',
              orbitmailNotify ? 'bg-accent-600 justify-end' : 'bg-background-tertiary-default justify-start'
            )}
          >
            <span className="size-3 rounded-full bg-white shadow-2xs" />
          </span>
        </button>

        {/* Add from Template */}
        <button
          type="button"
          onClick={() => toggleSubpanel('template')}
          className="td-pressable w-full flex items-center justify-between px-2.5 py-2 rounded-xl text-xs font-medium text-text-primary hover:bg-background-secondary-default"
        >
          <span className="flex items-center gap-2.5">
            <FileCode2 className="size-4 text-text-secondary shrink-0" />
            <span>Add from Template</span>
          </span>
          <ChevronRight
            className={cx(
              'size-3.5 text-text-tertiary transition-transform',
              expandedPanel === 'template' && 'rotate-90'
            )}
          />
        </button>

        {expandedPanel === 'template' && (
          <div className="td-section-collapse mx-1 mb-1 rounded-xl border border-separator-border bg-background-secondary-default/75 p-1 space-y-0.5">
            {QUICK_ADD_TEMPLATES.map((tpl) => (
              <button
                key={tpl.id}
                type="button"
                onClick={() => {
                  onApplyTemplate(tpl);
                  setExpandedPanel(null);
                  if (onClose) onClose();
                }}
                className="w-full flex items-center justify-between px-2 py-1.5 rounded-lg text-[11px] font-medium text-text-primary hover:bg-background-primary-default text-left"
              >
                <span className="truncate">{tpl.label}</span>
                <span className="text-[10px] font-mono text-text-tertiary uppercase">
                  {tpl.priority}
                </span>
              </button>
            ))}
          </div>
        )}

        {/* Convert to Note */}
        <button
          type="button"
          onClick={() => onChangeKind(kind === 'NOTE' ? 'TEXT' : 'NOTE')}
          className={cx(
            'td-pressable w-full flex items-center justify-between px-2.5 py-2 rounded-xl text-xs font-medium transition-colors hover:bg-background-secondary-default',
            kind === 'NOTE' ? 'text-accent-500 bg-accent-500/10' : 'text-text-primary'
          )}
        >
          <span className="flex items-center gap-2.5">
            <StickyNote
              className={cx(
                'size-4 shrink-0',
                kind === 'NOTE' ? 'text-accent-500' : 'text-text-secondary'
              )}
            />
            <span>{kind === 'NOTE' ? 'Convert to Task' : 'Convert to Note'}</span>
          </span>
          {kind === 'NOTE' && <Check className="size-3.5 text-accent-500" />}
        </button>
      </div>

      {/* ── Input Box Settings ── */}
      <div className="pt-1 mt-1 border-t border-separator-border">
        <button
          type="button"
          onClick={() => toggleSubpanel('settings')}
          className="td-pressable w-full flex items-center justify-between px-2.5 py-2 rounded-xl text-xs font-medium text-text-secondary hover:text-text-primary hover:bg-background-secondary-default"
        >
          <span className="flex items-center gap-2.5">
            <Settings2 className="size-4 shrink-0" />
            <span>Input Box Settings</span>
          </span>
          <ChevronRight
            className={cx(
              'size-3.5 text-text-tertiary transition-transform',
              expandedPanel === 'settings' && 'rotate-90'
            )}
          />
        </button>

        {expandedPanel === 'settings' && (
          <div className="td-section-collapse mx-1 mt-1 rounded-xl border border-separator-border bg-background-secondary-default/75 p-2 space-y-2 text-[11px]">
            <label className="flex items-center justify-between gap-2 cursor-pointer">
              <span className="flex items-center gap-1.5 text-text-primary">
                <Sparkles className="size-3 text-accent-500" />
                <span>Smart NLP parsing</span>
              </span>
              <input
                type="checkbox"
                checked={settings.smartNlp}
                onChange={(e) => {
                  const next = { ...settings, smartNlp: e.target.checked };
                  onChangeSettings(next);
                  saveQuickAddSettings(next);
                }}
                className="rounded accent-accent-600"
              />
            </label>

            <label className="flex items-center justify-between gap-2 cursor-pointer">
              <span className="text-text-primary">Keep focus after add</span>
              <input
                type="checkbox"
                checked={settings.keepFocusAfterAdd}
                onChange={(e) => {
                  const next = { ...settings, keepFocusAfterAdd: e.target.checked };
                  onChangeSettings(next);
                  saveQuickAddSettings(next);
                }}
                className="rounded accent-accent-600"
              />
            </label>
          </div>
        )}
      </div>
    </div>
  );
};
