# LifeSolver Cross-Module Integration Matrix

This document maps all state flows connecting the 8 Core Verticals:

1. **Planner <-> Finance**:
   - Marking a task with an expected cost as `done` can automatically log an expense in the Cash Ledger.
   - Users can select which Financial Account (e.g., bKash, Bank, PayPal, or Cash) the task expense is drawn from.
   - Budgets link directly to planned projects and milestones.

2. **Planner <-> Second Mind**:
   - High-yield study chapters or note checklists can be exported into daily Planner tasks with estimated durations.

3. **Second Mind <-> Copilot**:
   - Orbit AI digests note highlights and extracts SuperMemo SM-2 spaced repetition cards.
   - Vectorize indexes note content embeddings for semantic RAG retrieval.

4. **Health <-> Second Mind (Journal)**:
   - Daily mood and energy ratings correlate with habit streaks and sleep scores in the weekly AI synthesis.

5. **Focus <-> Extension <-> Health**:
   - Extension screen time telemetry and friction events sync to Cloudflare D1.
   - Screen time graphs display total daily focus minutes versus blocked distractions.

6. **Assets <-> Finance <-> Planner <-> Second Mind <-> Vault (Full Hub)**:
   - **Finance <-> Assets (Two-Way)**:
     - Link an asset to an existing Finance expense (`GET /api/assets/finance-entries` -> `inventory.financeEntryId`).
     - Log a new Finance expense directly from an asset (`POST /api/assets/inventory/:id/create-finance-expense`).
     - Global currency setting (`BDT ৳`, `USD`, `EUR`, `INR`, `GBP`) syncs live via `useFinanceCurrency()`.
   - **Planner <-> Assets**:
     - Send routine/repair maintenance directly to Planner (`POST /api/assets/maintenance/:id/create-task`).
     - Send return-window reminders directly to Planner (`POST /api/assets/inventory/:id/create-return-task`).
     - Send warranty expiry review reminders (30 days before expiry) to Planner (`POST /api/assets/warranties/:id/create-task`).
   - **Second Mind <-> Assets (Automated Invoice Archive)**:
     - Uploading any invoice/receipt/warranty/contract/manual to Assets Vault (`POST /api/assets/vault/upload`) automatically ensures an **`Assets`** folder exists inside **Second Mind** (`note_folders`) and writes a structured linked note inside it (`tags: ['assets', docType, 'invoice']`).
     - Existing Vault documents can also be synced on-demand via `POST /api/assets/vault/:id/sync-mind`.
   - **Vault, Notifications & Offline-First**:
     - Encrypted document vault stores receipts and certificates in R2 with browser-side AES-GCM-256 encryption.
     - Daily cron (`0 1 * * *`) runs `evaluateAllAssetsNotifications(env)` for `90/60/30/7/0d` warranties, return windows, maintenance, low stock, contract cancel-by dates, overdue checkouts, and recalls, plus OrbitMail email digest (`POST /api/assets/notifications/send-digest`).
     - Full offline-first outbox queueing via `syncQueue.ts` (`'assets'` domain) + ETag 304 cache + IndexedDB persistence.
     - Public expiring read-only inventory share links (`GET /api/assets/shared/:token` -> `/assets/shared/:token`) exclude encrypted vault blobs and sensitive IDs.

7. **Network <-> Planner**:
   - Commitment reminders with friends, family, or mentors automatically inject into the daily schedule.
   - Debts / Loans in Finance link to Network contacts for automated repayment reminders.
