import React from 'react';

export const CosmicStarfield: React.FC = () => {
  return (
    <div className="fixed inset-0 pointer-events-none overflow-hidden z-0" aria-hidden="true">
      {/* Subtle Architectural Coordinate Grid masked at the top hero focal region */}
      <div className="ls-architectural-grid absolute inset-x-0 top-0 h-205" />

      {/* Single Restrained Zenith Illumination for Hero Contrast */}
      <div
        className="absolute -top-48 left-1/2 -translate-x-1/2 w-240 h-130 rounded-full blur-[140px] opacity-60 dark:opacity-35"
        style={{
          background:
            'radial-gradient(ellipse at center, rgba(0, 113, 227, 0.12) 0%, rgba(99, 102, 241, 0.05) 50%, transparent 78%)',
        }}
      />
    </div>
  );
};
