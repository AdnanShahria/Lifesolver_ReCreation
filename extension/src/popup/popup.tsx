import React, { useState, useEffect } from 'react';
import ReactDOM from 'react-dom/client';
import { Sparkles, Shield, EyeOff, Timer, ShieldAlert } from 'lucide-react';

interface FocusBridgeState {
  status: 'idle' | 'running' | 'paused' | 'break';
  mode?: string;
  label?: string;
  seconds?: number;
  strictMode?: boolean;
}

const PopupApp: React.FC = () => {
  const [feedEradicator, setFeedEradicator] = useState(true);
  const [focusState, setFocusState] = useState<FocusBridgeState>({ status: 'idle' });
  const [apiBaseUrl, setApiBaseUrl] = useState('http://localhost:5173');

  useEffect(() => {
    chrome.storage.local.get(['feedEradicatorActive', 'activeFocusBridge', 'apiBaseUrl'], (res) => {
      if (res.feedEradicatorActive !== undefined) {
        setFeedEradicator(Boolean(res.feedEradicatorActive));
      }
      if (res.activeFocusBridge) {
        setFocusState(res.activeFocusBridge as FocusBridgeState);
      }
      if (typeof res.apiBaseUrl === 'string' && res.apiBaseUrl.startsWith('http')) {
        setApiBaseUrl(res.apiBaseUrl);
      }
    });
  }, []);

  const toggleFeedEradicator = () => {
    const next = !feedEradicator;
    setFeedEradicator(next);
    chrome.storage.local.set({ feedEradicatorActive: next });
  };

  const mins = focusState.seconds ? Math.max(1, Math.ceil(focusState.seconds / 60)) : 0;

  return (
    <div style={{ padding: '16px', width: '280px', background: '#09090b', color: '#f8fafc', fontFamily: 'system-ui, sans-serif' }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '14px' }}>
        <div style={{ width: '28px', height: '28px', borderRadius: '8px', background: '#7c3aed', display: 'flex', alignItems: 'center', justifyContent: 'center' }}>
          <Sparkles size={15} color="#ffffff" />
        </div>
        <div>
          <div style={{ fontSize: '13px', fontWeight: 700 }}>LifeSolver Focus Shield</div>
          <div style={{ fontSize: '10px', color: '#a1a1aa' }}>Edge Focus Telemetry Active</div>
        </div>
      </div>

      {/* Synced Live Focus Session Pill */}
      <div style={{ background: '#18181b', borderRadius: '10px', padding: '10px 12px', border: '1px solid rgba(139, 92, 246, 0.25)', marginBottom: '10px' }}>
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
            <Timer size={14} color={focusState.status === 'running' ? '#10b981' : '#8b5cf6'} />
            <span style={{ fontSize: '12px', fontWeight: 600 }}>
              {focusState.status === 'running'
                ? `${focusState.label || 'Focus'} (${mins}m left)`
                : focusState.status === 'paused'
                  ? `${focusState.label || 'Focus'} (Paused)`
                  : 'No active session'}
            </span>
          </div>
          {focusState.strictMode && (
            <span style={{ display: 'inline-flex', alignItems: 'center', gap: '3px', fontSize: '10px', color: '#f43f5e', fontWeight: 600 }}>
              <ShieldAlert size={11} /> Strict
            </span>
          )}
        </div>
      </div>

      <div style={{ background: '#18181b', borderRadius: '10px', padding: '12px', border: '1px solid rgba(139, 92, 246, 0.2)', marginBottom: '12px' }}>
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <EyeOff size={15} color="#8b5cf6" />
            <span style={{ fontSize: '12px', fontWeight: 500 }}>Feed Eradicator</span>
          </div>
          <input
            type="checkbox"
            checked={feedEradicator}
            onChange={toggleFeedEradicator}
            style={{ cursor: 'pointer' }}
          />
        </div>
        <div style={{ fontSize: '10px', color: '#71717a', marginTop: '6px' }}>
          Hides algorithmic feeds on YouTube, X, and LinkedIn.
        </div>
      </div>

      <a
        href={`${apiBaseUrl.replace(':8788', ':5173')}/focus`}
        target="_blank"
        rel="noreferrer"
        style={{
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
          gap: '6px',
          textAlign: 'center',
          padding: '9px 12px',
          background: '#8b5cf6',
          color: '#ffffff',
          borderRadius: '8px',
          textDecoration: 'none',
          fontSize: '12px',
          fontWeight: 700,
        }}
      >
        <Shield size={14} />
        Open Focus OS
      </a>
    </div>
  );
};

ReactDOM.createRoot(document.getElementById('popup-root')!).render(<PopupApp />);
