import React from 'react';
import { CloudOff, RefreshCw, Sparkles } from 'lucide-react';
import { useOfflineSyncState } from '../offline/syncQueue';
import { usePwa } from './PwaContext';

export const OfflineSyncBanner: React.FC = () => {
  const { isOnline, pendingCount, isSyncing, syncNow } = useOfflineSyncState();
  const { updateAvailable, applyUpdate } = usePwa();

  if (isOnline && pendingCount === 0 && !isSyncing && !updateAvailable) {
    return null;
  }

  return (
    <div className="fixed bottom-4 right-4 z-50 flex flex-col items-end gap-2 pointer-events-none">
      {updateAvailable && (
        <button
          type="button"
          onClick={applyUpdate}
          className="pointer-events-auto flex items-center gap-2 rounded-full border border-cyan-500/35 bg-zinc-900/95 px-3.5 py-2 text-xs font-semibold text-white shadow-xl backdrop-blur-xl transition-transform hover:scale-[1.02] dark:bg-zinc-900/95"
        >
          <Sparkles className="size-3.5 text-cyan-400" />
          <span>Update Ready</span>
          <span className="rounded-full bg-cyan-500/20 px-2 py-0.5 text-[10px] font-bold text-cyan-300">
            Reload
          </span>
        </button>
      )}

      {(!isOnline || pendingCount > 0 || isSyncing) && (
        <div
          className={`pointer-events-auto flex items-center gap-2.5 rounded-full border px-3.5 py-2 text-xs font-medium shadow-xl backdrop-blur-xl transition-all ${
            !isOnline
              ? 'border-amber-500/35 bg-zinc-950/92 text-amber-100'
              : 'border-cyan-500/30 bg-zinc-950/92 text-zinc-100'
          }`}
        >
          {!isOnline ? (
            <CloudOff className="size-3.5 shrink-0 text-amber-400" />
          ) : (
            <RefreshCw
              className={`size-3.5 shrink-0 text-cyan-400 ${isSyncing ? 'animate-spin' : ''}`}
            />
          )}

          <span>
            {!isOnline
              ? pendingCount > 0
                ? `Offline · ${pendingCount} change${pendingCount === 1 ? '' : 's'} queued`
                : 'Offline Mode · Local cache active'
              : isSyncing
                ? `Syncing ${pendingCount} queued change${pendingCount === 1 ? '' : 's'}...`
                : `${pendingCount} change${pendingCount === 1 ? '' : 's'} pending`}
          </span>

          {isOnline && pendingCount > 0 && !isSyncing && (
            <button
              type="button"
              onClick={() => void syncNow()}
              className="rounded-full bg-cyan-500/20 px-2 py-0.5 text-[10px] font-bold text-cyan-300 hover:bg-cyan-500/30 transition-colors"
            >
              Sync Now
            </button>
          )}
        </div>
      )}
    </div>
  );
};
