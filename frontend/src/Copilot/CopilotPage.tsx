import React, { useEffect, useRef, useState } from 'react';
import {
  Menu,
  MessageSquare,
  Mic,
  MicOff,
  PanelRight,
  Plus,
  Send,
  Sparkles,
  Trash2,
  X,
} from 'lucide-react';
import { Sidebar } from '../_core/Sidebar';
import { useTheme } from '../_core/ThemeContext';
import { useAI } from '../_core/AIContext';
import { cx } from '@/utils/cx';
import { AgentThinking } from '@/components/application/agent-thinking/agent-thinking';
import { ActionPreviewCard } from './ActionPreviewCard';
import { DailyBriefingPanel } from './DailyBriefingPanel';
import { useCopilot } from './useCopilot';

const STARTER_PROMPTS = [
  'Spent 120 BDT on snacks and remind me tomorrow to finish the assignment',
  'Give me my daily priorities and upcoming bills',
  'Start a 25 minute focus session for studying',
  'Create a flashcard: What is the Dielectric Constant of water? Answer: 78.5',
];

export const CopilotPage: React.FC = () => {
  const { theme, isDark, toggleTheme } = useTheme();
  const { setCurrentPageContext } = useAI();
  const {
    threads,
    activeThread,
    activeThreadId,
    setActiveThreadId,
    createNewThread,
    deleteThread,
    sendMessage,
    executeAction,
    dismissAction,
    isSending,
    briefingQuery,
  } = useCopilot();

  const [input, setInput] = useState('');
  const [isMobileDrawerOpen, setIsMobileDrawerOpen] = useState(false);
  const [showBriefingDrawer, setShowBriefingDrawer] = useState(true);
  const [voiceLang, setVoiceLang] = useState<'en-US' | 'bn-BD'>('en-US');
  const [isListening, setIsListening] = useState(false);
  const recognitionRef = useRef<{ stop: () => void } | null>(null);
  const scrollEndRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    setCurrentPageContext('Orbit AI');
    return () => {
      recognitionRef.current?.stop();
    };
  }, [setCurrentPageContext]);

  const toggleVoiceInput = () => {
    if (isListening) {
      recognitionRef.current?.stop();
      setIsListening(false);
      return;
    }
    const w = window as unknown as {
      SpeechRecognition?: new () => {
        lang: string;
        interimResults: boolean;
        maxAlternatives: number;
        onresult: ((e: { results: ArrayLike<ArrayLike<{ transcript: string }>> }) => void) | null;
        onerror: (() => void) | null;
        onend: (() => void) | null;
        start: () => void;
        stop: () => void;
      };
      webkitSpeechRecognition?: new () => {
        lang: string;
        interimResults: boolean;
        maxAlternatives: number;
        onresult: ((e: { results: ArrayLike<ArrayLike<{ transcript: string }>> }) => void) | null;
        onerror: (() => void) | null;
        onend: (() => void) | null;
        start: () => void;
        stop: () => void;
      };
    };
    const SpeechRec = w.SpeechRecognition || w.webkitSpeechRecognition;
    if (!SpeechRec) return;
    const rec = new SpeechRec();
    rec.lang = voiceLang;
    rec.interimResults = false;
    rec.maxAlternatives = 1;
    rec.onresult = (event) => {
      const transcript = event.results?.[0]?.[0]?.transcript?.trim();
      if (transcript) {
        setInput('');
        void sendMessage(transcript, 'Orbit AI');
      }
    };
    rec.onerror = () => setIsListening(false);
    rec.onend = () => setIsListening(false);
    recognitionRef.current = rec;
    setIsListening(true);
    rec.start();
  };

  useEffect(() => {
    scrollEndRef.current?.scrollIntoView({ behavior: 'smooth' });
  }, [activeThread?.messages.length, isSending]);

  const handleSend = (e?: React.FormEvent) => {
    e?.preventDefault();
    if (!input.trim() || isSending) return;
    const text = input;
    setInput('');
    void sendMessage(text, 'Copilot Studio');
  };

  return (
    <div
      className={cx(
        'min-h-screen flex transition-colors duration-200',
        isDark ? 'bg-[#08080a] text-zinc-100' : 'bg-[#f4f7fb] text-zinc-900',
      )}
    >
      {/* Column 1: Global Unified Sidebar */}
      <Sidebar currentVertical="copilot" theme={theme} onToggleTheme={toggleTheme} />

      {/* Mobile Drawer Backdrop */}
      {isMobileDrawerOpen && (
        <div
          className="fixed inset-0 z-30 bg-black/45 md:hidden"
          onClick={() => setIsMobileDrawerOpen(false)}
        />
      )}

      {/* Column 2: Threads & Quick Prompts Sidebar (persistent at md:) */}
      <aside
        className={cx(
          'fixed inset-y-0 left-0 z-40 w-[82vw] max-w-xs shrink-0 flex flex-col border-r border-separator-border bg-background-primary-default transition-transform duration-200 md:static md:z-10 md:w-56 lg:w-64',
          isMobileDrawerOpen ? 'translate-x-0' : '-translate-x-full md:translate-x-0',
        )}
      >
        <div className="flex items-center justify-between border-b border-separator-border px-3.5 py-3">
          <div className="flex items-center gap-2">
            <Sparkles className="size-4 text-indigo-500" />
            <span className="text-sm font-bold text-text-primary">Orbit AI</span>
          </div>
          <button
            type="button"
            onClick={() => setIsMobileDrawerOpen(false)}
            className="md:hidden inline-flex size-7 items-center justify-center rounded-lg text-text-secondary hover:bg-background-secondary-default"
          >
            <X className="size-4" />
          </button>
        </div>

        <div className="p-3">
          <button
            type="button"
            onClick={() => {
              createNewThread();
              setIsMobileDrawerOpen(false);
            }}
            className="w-full inline-flex items-center justify-center gap-1.5 rounded-xl bg-indigo-600 px-3 py-2 text-xs font-semibold text-white hover:bg-indigo-500 transition-colors cursor-pointer"
          >
            <Plus className="size-3.5" />
            <span>New Chat</span>
          </button>
        </div>

        <div className="flex-1 overflow-y-auto px-2.5 pb-4 space-y-1">
          <div className="px-2 pb-1 text-[10.5px] font-semibold uppercase tracking-wide text-text-tertiary">
            Conversations
          </div>
          {threads.map((thread) => {
            const active = thread.id === activeThreadId;
            return (
              <div
                key={thread.id}
                onClick={() => {
                  setActiveThreadId(thread.id);
                  setIsMobileDrawerOpen(false);
                }}
                className={cx(
                  'group flex items-center justify-between gap-2 rounded-xl px-2.5 py-2 text-xs cursor-pointer transition-colors',
                  active
                    ? 'bg-indigo-500/15 text-indigo-600 dark:text-indigo-300 font-semibold'
                    : 'text-text-secondary hover:bg-background-secondary-default hover:text-text-primary',
                )}
              >
                <div className="flex items-center gap-2 min-w-0">
                  <MessageSquare className="size-3.5 shrink-0 opacity-75" />
                  <span className="truncate">{thread.title}</span>
                </div>
                <button
                  type="button"
                  title="Delete conversation"
                  onClick={(e) => {
                    e.stopPropagation();
                    deleteThread(thread.id);
                  }}
                  className="opacity-0 group-hover:opacity-100 text-text-tertiary hover:text-rose-500 cursor-pointer"
                >
                  <Trash2 className="size-3.5" />
                </button>
              </div>
            );
          })}
        </div>
      </aside>

      {/* Column 3: Main Chat & Briefing Workspace */}
      <main className="flex-1 min-w-0 flex flex-col h-screen pb-14 md:pb-0">
        {/* Header */}
        <header className="flex items-center justify-between gap-2 border-b border-separator-border px-4 py-3 bg-background-primary-default/80 backdrop-blur-md">
          <div className="flex items-center gap-2.5 min-w-0">
            <button
              type="button"
              onClick={() => setIsMobileDrawerOpen(true)}
              className="md:hidden inline-flex size-8 items-center justify-center rounded-lg border border-border-button-default text-text-secondary"
            >
              <Menu className="size-4" />
            </button>
            <div className="min-w-0">
              <h1 className="text-sm font-bold text-text-primary truncate">
                {activeThread?.title || 'Orbit AI'}
              </h1>
              <p className="text-[11px] text-text-tertiary truncate">
                Voice &amp; text commands (English &amp; বাংলা) · Zero-API local parser
              </p>
            </div>
          </div>

          <button
            type="button"
            onClick={() => setShowBriefingDrawer((v) => !v)}
            className="hidden lg:inline-flex items-center gap-1.5 rounded-xl border border-border-button-default px-2.5 py-1.5 text-xs font-medium text-text-secondary hover:bg-background-secondary-default cursor-pointer"
          >
            <PanelRight className="size-3.5" />
            <span>{showBriefingDrawer ? 'Hide Briefing' : 'Show Briefing'}</span>
          </button>
        </header>

        <div className="flex-1 min-h-0 flex">
          {/* Message Stream */}
          <div className="flex-1 min-w-0 flex flex-col">
            <div className="flex-1 overflow-y-auto px-4 py-5">
              <div className="max-w-3xl mx-auto space-y-4">
                {(!activeThread || activeThread.messages.length === 0) ? (
                  <div className="space-y-5">
                    <div className="lg:hidden">
                      <DailyBriefingPanel
                        briefing={briefingQuery.data}
                        isLoading={briefingQuery.isLoading}
                        isFetching={briefingQuery.isFetching}
                        onRefresh={() => void briefingQuery.refetch()}
                      />
                    </div>

                    <div className="text-center py-4 space-y-1.5">
                      <div className="mx-auto flex size-11 items-center justify-center rounded-2xl bg-indigo-500/15 text-indigo-500 border border-indigo-500/25">
                        <Sparkles className="size-5" />
                      </div>
                      <h2 className="text-lg font-bold text-text-primary">
                        How can Orbit help today?
                      </h2>
                      <p className="text-xs text-text-secondary max-w-md mx-auto">
                        Type natural commands across Planner, Finance, Mind, and Focus. Every action renders an approval card before saving.
                      </p>
                    </div>

                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                      {STARTER_PROMPTS.map((prompt) => (
                        <button
                          key={prompt}
                          type="button"
                          onClick={() => void sendMessage(prompt, 'Copilot Studio')}
                          className="rounded-2xl border border-separator-border bg-white/80 dark:bg-[#101422]/85 p-3.5 text-left text-xs leading-relaxed text-text-secondary hover:border-indigo-500/40 hover:text-text-primary transition-colors cursor-pointer"
                        >
                          {prompt}
                        </button>
                      ))}
                    </div>
                  </div>
                ) : (
                  activeThread.messages.map((msg) => (
                    <div
                      key={msg.id}
                      className={cx(
                        'space-y-2',
                        msg.role === 'user' ? 'flex flex-col items-end' : 'flex flex-col items-start',
                      )}
                    >
                      <div
                        className={cx(
                          'max-w-[88%] rounded-2xl px-4 py-2.5 text-sm leading-relaxed whitespace-pre-wrap',
                          msg.role === 'user'
                            ? 'bg-indigo-600 text-white'
                            : 'border border-separator-border bg-white/90 dark:bg-[#111524] text-text-primary',
                        )}
                      >
                        {msg.content}
                      </div>
                      {msg.generatedBy === 'local' && (
                        <span className="text-[10px] font-mono font-semibold text-emerald-600 dark:text-emerald-400 px-1">
                          Local · 0 AI API cost
                        </span>
                      )}

                      {msg.actions && msg.actions.length > 0 && (
                        <div className="w-full max-w-[92%] space-y-2">
                          {msg.actions.map((act) => (
                            <ActionPreviewCard
                              key={act.action.id}
                              item={act}
                              onApprove={(updated) => void executeAction(msg.id, updated)}
                              onDismiss={() => dismissAction(msg.id, act.action.id)}
                            />
                          ))}
                        </div>
                      )}
                    </div>
                  ))
                )}

                {isSending && (
                  <div className="pt-1">
                    <AgentThinking variant="wave" label="Synthesizing across your Life OS" showTimer />
                  </div>
                )}
                <div ref={scrollEndRef} />
              </div>
            </div>

            {/* Composer */}
            <form
              onSubmit={handleSend}
              className="border-t border-separator-border bg-background-primary-default/85 backdrop-blur-md p-3.5"
            >
              <div className="max-w-3xl mx-auto flex items-end gap-2 rounded-2xl border border-border-button-default bg-background-secondary-default/55 p-2 focus-within:border-indigo-500 transition-colors">
                <textarea
                  rows={1}
                  value={input}
                  onChange={(e) => setInput(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === 'Enter' && !e.shiftKey) {
                      e.preventDefault();
                      handleSend();
                    }
                  }}
                  placeholder="Ask anything or type a command (English / বাংলা)..."
                  className="flex-1 resize-none bg-transparent px-2 py-1.5 text-sm text-text-primary placeholder:text-text-tertiary outline-none max-h-32"
                />
                <button
                  type="button"
                  title="Switch voice language"
                  onClick={() => setVoiceLang((l) => (l === 'en-US' ? 'bn-BD' : 'en-US'))}
                  className="inline-flex h-9 shrink-0 items-center justify-center rounded-xl border border-border-button-default px-2 text-[10.5px] font-mono font-semibold text-text-secondary hover:text-text-primary cursor-pointer"
                >
                  {voiceLang === 'en-US' ? 'EN' : 'BN'}
                </button>
                <button
                  type="button"
                  title={isListening ? 'Stop listening' : 'Voice command (on-device, free)'}
                  onClick={toggleVoiceInput}
                  className={cx(
                    'inline-flex size-9 shrink-0 items-center justify-center rounded-xl transition-colors cursor-pointer',
                    isListening
                      ? 'bg-rose-500 text-white animate-pulse'
                      : 'border border-border-button-default text-text-secondary hover:text-indigo-500',
                  )}
                >
                  {isListening ? <MicOff className="size-4" /> : <Mic className="size-4" />}
                </button>
                <button
                  type="submit"
                  disabled={!input.trim() || isSending}
                  className="inline-flex size-9 shrink-0 items-center justify-center rounded-xl bg-indigo-600 text-white disabled:opacity-40 hover:bg-indigo-500 transition-colors cursor-pointer"
                >
                  <Send className="size-4" />
                </button>
              </div>
            </form>
          </div>

          {/* Right Daily Briefing Rail on Wide Desktop */}
          {showBriefingDrawer && (
            <div className="hidden lg:block w-80 shrink-0 overflow-y-auto border-l border-separator-border p-4">
              <DailyBriefingPanel
                briefing={briefingQuery.data}
                isLoading={briefingQuery.isLoading}
                isFetching={briefingQuery.isFetching}
                onRefresh={() => void briefingQuery.refetch()}
                compact
              />
            </div>
          )}
        </div>
      </main>
    </div>
  );
};
