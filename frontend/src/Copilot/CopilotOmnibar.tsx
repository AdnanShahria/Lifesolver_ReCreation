import React, { useEffect, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { ArrowUpRight, Mic, MicOff, Send, Sparkles, X } from 'lucide-react';
import { useAI } from '../_core/AIContext';
import { AgentThinking } from '@/components/application/agent-thinking/agent-thinking';
import { ActionPreviewCard } from './ActionPreviewCard';
import { useCopilot } from './useCopilot';

export const CopilotOmnibar: React.FC = () => {
  const navigate = useNavigate();
  const { isOmnibarOpen, closeOmnibar, toggleOmnibar, currentPageContext } = useAI();
  const { activeThread, sendMessage, executeAction, dismissAction, isSending } = useCopilot();
  const [input, setInput] = useState('');
  const [isListening, setIsListening] = useState(false);
  const inputRef = useRef<HTMLInputElement | null>(null);
  const recognitionRef = useRef<{ stop: () => void } | null>(null);

  const toggleVoice = () => {
    if (isListening) {
      recognitionRef.current?.stop();
      setIsListening(false);
      return;
    }
    const w = window as unknown as {
      SpeechRecognition?: new () => {
        lang: string;
        interimResults: boolean;
        onresult: ((e: { results: ArrayLike<ArrayLike<{ transcript: string }>> }) => void) | null;
        onerror: (() => void) | null;
        onend: (() => void) | null;
        start: () => void;
        stop: () => void;
      };
      webkitSpeechRecognition?: new () => {
        lang: string;
        interimResults: boolean;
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
    rec.lang = 'en-US';
    rec.interimResults = false;
    rec.onresult = (event) => {
      const transcript = event.results?.[0]?.[0]?.transcript?.trim();
      if (transcript) {
        setInput('');
        void sendMessage(transcript, currentPageContext);
      }
    };
    rec.onerror = () => setIsListening(false);
    rec.onend = () => setIsListening(false);
    recognitionRef.current = rec;
    setIsListening(true);
    rec.start();
  };

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault();
        toggleOmnibar();
      } else if (e.key === 'Escape' && isOmnibarOpen) {
        closeOmnibar();
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [closeOmnibar, isOmnibarOpen, toggleOmnibar]);

  useEffect(() => {
    if (isOmnibarOpen) {
      window.setTimeout(() => inputRef.current?.focus(), 40);
    }
  }, [isOmnibarOpen]);

  if (!isOmnibarOpen) return null;

  const lastMessages = (activeThread?.messages ?? []).slice(-4);

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!input.trim() || isSending) return;
    const text = input;
    setInput('');
    void sendMessage(text, currentPageContext);
  };

  return (
    <div
      className="fixed inset-0 z-50 flex items-start justify-center bg-black/55 backdrop-blur-sm p-4 pt-[10vh]"
      onClick={closeOmnibar}
    >
      <div
        className="w-full max-w-2xl overflow-hidden rounded-2xl border border-indigo-500/30 bg-white dark:bg-[#0d101c] shadow-2xl"
        onClick={(e) => e.stopPropagation()}
      >
        <form
          onSubmit={handleSubmit}
          className="flex items-center gap-2.5 border-b border-separator-border px-4 py-3"
        >
          <div className="flex size-8 shrink-0 items-center justify-center rounded-xl bg-indigo-500/15 text-indigo-500">
            <Sparkles className="size-4" />
          </div>
          <input
            ref={inputRef}
            type="text"
            value={input}
            onChange={(e) => setInput(e.target.value)}
            placeholder="Ask Orbit AI or enter a command in English / বাংলা..."
            className="flex-1 bg-transparent text-sm text-text-primary placeholder:text-text-tertiary outline-none"
          />
          <button
            type="button"
            onClick={toggleVoice}
            title="Voice command (free, on-device)"
            className={
              isListening
                ? 'inline-flex size-8 items-center justify-center rounded-xl bg-rose-500 text-white animate-pulse cursor-pointer'
                : 'inline-flex size-8 items-center justify-center rounded-xl border border-border-button-default text-text-secondary hover:text-indigo-500 cursor-pointer'
            }
          >
            {isListening ? <MicOff className="size-3.5" /> : <Mic className="size-3.5" />}
          </button>
          <button
            type="submit"
            disabled={!input.trim() || isSending}
            className="inline-flex size-8 items-center justify-center rounded-xl bg-indigo-600 text-white disabled:opacity-40 hover:bg-indigo-500 cursor-pointer"
          >
            <Send className="size-3.5" />
          </button>
          <button
            type="button"
            onClick={closeOmnibar}
            className="inline-flex size-8 items-center justify-center rounded-xl text-text-secondary hover:bg-background-secondary-default cursor-pointer"
          >
            <X className="size-4" />
          </button>
        </form>

        <div className="max-h-[55vh] overflow-y-auto p-4 space-y-3">
          {lastMessages.length === 0 ? (
            <div className="space-y-2">
              <div className="text-[11px] font-semibold uppercase tracking-wide text-text-tertiary">
                Try a multi-intent command
              </div>
              <div className="flex flex-wrap gap-2">
                {[
                  'Spent 120 BDT on snacks and remind me tomorrow to review anatomy',
                  'Start a 25 minute focus session',
                  'আজকের সামারি দাও',
                ].map((prompt) => (
                  <button
                    key={prompt}
                    type="button"
                    onClick={() => void sendMessage(prompt, currentPageContext)}
                    className="rounded-xl border border-separator-border bg-background-secondary-default/60 px-3 py-1.5 text-left text-xs text-text-secondary hover:border-indigo-500/40 hover:text-text-primary cursor-pointer"
                  >
                    {prompt}
                  </button>
                ))}
              </div>
            </div>
          ) : (
            lastMessages.map((msg) => (
              <div key={msg.id} className="space-y-2">
                <div
                  className={
                    msg.role === 'user'
                      ? 'ml-auto max-w-[85%] rounded-2xl bg-indigo-600 px-3.5 py-2 text-xs text-white'
                      : 'rounded-2xl border border-separator-border bg-background-secondary-default/60 px-3.5 py-2.5 text-xs text-text-primary whitespace-pre-wrap'
                  }
                >
                  {msg.content}
                </div>
                {msg.generatedBy === 'local' && (
                  <div className="text-[10px] font-mono font-semibold text-emerald-600 dark:text-emerald-400 px-1">
                    Local · 0 AI API cost
                  </div>
                )}
                {msg.actions && msg.actions.length > 0 && (
                  <div className="space-y-2 pl-1">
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
              <AgentThinking variant="stars" label="Orbit AI is thinking" showTimer />
            </div>
          )}
        </div>

        <div className="flex items-center justify-between border-t border-separator-border px-4 py-2 text-[11px] text-text-tertiary">
          <span>Actions always require your approval before saving.</span>
          <button
            type="button"
            onClick={() => {
              closeOmnibar();
              navigate('/copilot');
            }}
            className="inline-flex items-center gap-1 font-semibold text-indigo-500 hover:text-indigo-400 cursor-pointer"
          >
            <span>Open Orbit AI</span>
            <ArrowUpRight className="size-3.5" />
          </button>
        </div>
      </div>
    </div>
  );
};
