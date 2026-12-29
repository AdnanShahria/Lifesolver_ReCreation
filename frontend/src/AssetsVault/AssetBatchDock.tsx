import React, { useState } from 'react';
import { motion, AnimatePresence } from 'motion/react';
import { ShieldCheck, MapPin, ShieldAlert, Trash2, X } from 'lucide-react';
import type { AssetLocation } from './types';

export interface AssetBatchDockProps {
  selectedCount: number;
  locations: AssetLocation[];
  isPending?: boolean;
  onMarkInsured: () => void;
  onAssignLocation: (locationId: string) => void;
  onCheckRecalls: () => void;
  onDeleteSelected: () => void;
  onClearSelection: () => void;
}

/**
 * Bencho-style spring-animated floating action dock for multi-selected asset batch operations.
 */
export const AssetBatchDock: React.FC<AssetBatchDockProps> = ({
  selectedCount,
  locations,
  isPending = false,
  onMarkInsured,
  onAssignLocation,
  onCheckRecalls,
  onDeleteSelected,
  onClearSelection,
}) => {
  const [targetLocation, setTargetLocation] = useState('');

  const handleAssign = (locId: string) => {
    setTargetLocation('');
    onAssignLocation(locId);
  };

  return (
    <AnimatePresence>
      {selectedCount > 0 && (
        <motion.div
          role="region"
          aria-label="Bulk asset actions"
          initial={{ opacity: 0, y: 28, scale: 0.94, filter: 'blur(4px)' }}
          animate={{ opacity: 1, y: 0, scale: 1, filter: 'blur(0px)' }}
          exit={{ opacity: 0, y: 24, scale: 0.95, filter: 'blur(3px)' }}
          transition={{ type: 'spring', stiffness: 460, damping: 32 }}
          className="fixed bottom-20 left-1/2 z-40 flex w-[calc(100vw-24px)] max-w-3xl -translate-x-1/2 flex-wrap items-center justify-center gap-1.5 rounded-2xl border border-border-button-default bg-background-primary-default/95 px-3 py-2.5 shadow-sidebar backdrop-blur-xl md:bottom-5 sm:w-auto sm:justify-start sm:gap-2"
        >
          <div className="flex items-center gap-2 pe-2 border-e border-separator-border">
            <span className="inline-flex size-6 items-center justify-center rounded-full bg-accent-600 text-[11px] font-semibold text-text-white tabular-nums">
              {selectedCount}
            </span>
            <span className="text-xs font-medium text-text-primary whitespace-nowrap">
              selected
            </span>
          </div>

          <button
            type="button"
            disabled={isPending}
            onClick={onMarkInsured}
            className="td-pressable inline-flex items-center gap-1.5 rounded-xl bg-emerald-500/12 px-2.5 py-1.5 text-[11px] font-semibold text-emerald-700 hover:bg-emerald-500/20 disabled:opacity-50 dark:text-emerald-300 cursor-pointer"
          >
            <ShieldCheck className="size-3.5" />
            <span>Mark Insured</span>
          </button>

          <div className="inline-flex items-center gap-1.5 rounded-xl bg-background-secondary-default px-2 py-1 border border-separator-border">
            <MapPin className="size-3.5 text-text-tertiary shrink-0" />
            <select
              aria-label="Assign location to selected assets"
              disabled={isPending}
              value={targetLocation}
              onChange={(e) => {
                if (e.target.value) handleAssign(e.target.value);
              }}
              className="bg-transparent text-[11px] font-medium text-text-primary outline-none disabled:opacity-50 cursor-pointer max-w-[140px]"
            >
              <option value="" className="bg-background-primary-default text-text-primary">
                Assign Location...
              </option>
              <option value="__none__" className="bg-background-primary-default text-text-primary">
                Unassigned
              </option>
              {locations.map((loc) => (
                <option
                  key={loc.id}
                  value={loc.id}
                  className="bg-background-primary-default text-text-primary"
                >
                  {loc.name}
                </option>
              ))}
            </select>
          </div>

          <button
            type="button"
            disabled={isPending}
            onClick={onCheckRecalls}
            className="td-pressable inline-flex items-center gap-1.5 rounded-xl bg-amber-500/12 px-2.5 py-1.5 text-[11px] font-semibold text-amber-700 hover:bg-amber-500/20 disabled:opacity-50 dark:text-amber-300 cursor-pointer"
          >
            <ShieldAlert className="size-3.5" />
            <span>Recall Check</span>
          </button>

          <button
            type="button"
            disabled={isPending}
            onClick={onDeleteSelected}
            className="td-pressable inline-flex items-center gap-1.5 rounded-xl bg-rose-500/12 px-2.5 py-1.5 text-[11px] font-semibold text-rose-700 hover:bg-rose-500/20 disabled:opacity-50 dark:text-rose-300 cursor-pointer"
          >
            <Trash2 className="size-3.5" />
            <span>Delete</span>
          </button>

          <button
            type="button"
            onClick={onClearSelection}
            aria-label="Clear selection"
            title="Clear selection"
            className="td-pressable ms-0.5 rounded-full p-1.5 text-text-tertiary hover:bg-background-secondary-default hover:text-text-primary cursor-pointer"
          >
            <X className="size-3.5" />
          </button>
        </motion.div>
      )}
    </AnimatePresence>
  );
};
