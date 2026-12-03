import React from 'react';
import { ShieldCheck, Lock, Database, Globe, WifiOff } from 'lucide-react';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';

export const SecurityArchitecture: React.FC = () => {
  const specs = [
    {
      icon: Lock,
      title: 'Client-side zero-knowledge enclave',
      tech: 'AES-GCM-256 · PBKDF2 (100k iterations)',
      desc: 'Your asset vault, confidential journal, and private credentials are encrypted in local memory before sync. We hold zero keys and cannot decrypt your records.',
    },
    {
      icon: Globe,
      title: 'Sub-20ms Cloudflare distributed edge',
      tech: 'Cloudflare Workers · D1 Distributed SQLite',
      desc: 'Deployed across 300+ edge locations globally. Your personal operating system executes at the nearest edge enclave with zero central bottlenecks.',
    },
    {
      icon: Database,
      title: 'Relational cascade integrity',
      tech: '24 Normalized Tables · Strict Foreign Keys',
      desc: 'Unlike schemaless document stores that suffer silent drift, every task, habit, and ledger entry is governed by relational foreign keys.',
    },
    {
      icon: WifiOff,
      title: 'Offline-first deterministic outbox',
      tech: 'Local-First IndexedDB · Drift SQLite Engine',
      desc: 'Full execution remains instant offline or in flight. Mutations queue locally and reconcile deterministically when connectivity resumes.',
    },
  ];

  return (
    <section id="architecture" className="py-20 sm:py-28 relative">
      <div className="max-w-6xl mx-auto px-4 sm:px-6 lg:px-8">
        {/* Section Header */}
        <div className="text-center max-w-3xl mx-auto mb-14 space-y-4">
          <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-background-secondary-default border border-separator-border text-caption-1-medium text-text-secondary">
            <ShieldCheck className="size-3.5 text-emerald-600 dark:text-emerald-400" strokeWidth={1.75} />
            <span>Cryptographic & Edge Rigor</span>
          </div>
          <h2 className="text-3xl sm:text-5xl font-semibold font-apple-display tracking-apple-tight text-text-primary leading-[1.1]">
            Security enclave standards. Mathematically verified.
          </h2>
          <p className="text-base sm:text-lg text-text-secondary leading-relaxed">
            We do not ask for blind trust—we enforce it with client-side encryption, local-first execution, and zero telemetry.
          </p>
        </div>

        {/* 2x2 Specification Blueprint */}
        <div className="grid grid-cols-1 md:grid-cols-2 gap-5">
          {specs.map((item, idx) => {
            const Icon = item.icon;
            return (
              <SpotlightCard
                key={idx}
                spotlightColor="rgba(16, 185, 129, 0.08)"
                className="rounded-3xl ls-surface-card p-6 sm:p-8 space-y-5"
              >
                <div className="flex items-center justify-between">
                  <span className="size-11 rounded-2xl bg-emerald-500/10 border border-emerald-500/20 flex items-center justify-center text-emerald-600 dark:text-emerald-400">
                    <Icon className="size-5" strokeWidth={1.7} />
                  </span>
                  <span className="text-caption-1-medium font-mono text-text-tertiary">
                    Spec 0{idx + 1}
                  </span>
                </div>

                <div className="space-y-2">
                  <h3 className="text-title-2-semibold text-text-primary">
                    {item.title}
                  </h3>
                  <div className="text-caption-1-semibold font-mono text-emerald-600 dark:text-emerald-400">
                    {item.tech}
                  </div>
                  <p className="text-body-2-regular text-text-secondary leading-relaxed pt-1">
                    {item.desc}
                  </p>
                </div>
              </SpotlightCard>
            );
          })}
        </div>

        {/* Zero-Telemetry Mandate Bar */}
        <AstryxSurface
          variant="inset"
          className="mt-6 p-4 sm:px-6 rounded-2xl flex flex-col sm:flex-row items-center justify-between gap-3 text-caption-1-medium"
        >
          <div className="flex items-center gap-3 text-text-secondary">
            <span className="size-2 rounded-full bg-emerald-500 shrink-0" />
            <span>
              <strong className="text-text-primary font-semibold">Zero-telemetry mandate:</strong>{' '}
              We never track keystrokes, sell user profiles, or load third-party analytics scripts.
            </span>
          </div>
          <span className="font-mono text-text-tertiary shrink-0">
            SHA-256 Verified · Cloudflare Edge
          </span>
        </AstryxSurface>
      </div>
    </section>
  );
};
