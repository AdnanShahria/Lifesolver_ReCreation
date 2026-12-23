import { Hono } from 'hono';
import { z } from 'zod';
import { and, desc, eq, ne, sql } from 'drizzle-orm';
import { getDb } from '../_core/db';
import {
  accountsTable,
  billsTable,
  financeTable,
  flashcardsTable,
  focusSessionsTable,
  notesTable,
  tasksTable
} from '@lifesolver/database';
import { callAi, type AiMessage } from '../_routers/AiRouter';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { subscriptionMiddleware } from '../_core/subscription.middleware';
import type { Env, AppVariables } from '../types';

export const copilotRouter = new Hono<{ Bindings: Env; Variables: AppVariables }>();

copilotRouter.use('*', authMiddleware, subscriptionMiddleware);

const copilotActionSchema = z.discriminatedUnion('type', [
  z.object({
    id: z.string().min(1).max(120),
    type: z.literal('create_task'),
    label: z.string().min(1).max(160),
    payload: z.object({
      title: z.string().trim().min(1).max(240),
      dueDate: z.string().trim().max(40).optional().nullable(),
      priority: z.enum(['low', 'medium', 'high', 'urgent']).optional().default('medium'),
      notes: z.string().max(4000).optional().nullable()
    })
  }),
  z.object({
    id: z.string().min(1).max(120),
    type: z.literal('log_expense'),
    label: z.string().min(1).max(160),
    payload: z.object({
      amount: z.number().positive().max(1_000_000_000),
      category: z.string().trim().min(1).max(80),
      description: z.string().max(400).optional().nullable(),
      date: z.string().trim().max(20).optional().nullable(),
      accountId: z.string().max(120).optional().nullable()
    })
  }),
  z.object({
    id: z.string().min(1).max(120),
    type: z.literal('log_income'),
    label: z.string().min(1).max(160),
    payload: z.object({
      amount: z.number().positive().max(1_000_000_000),
      category: z.string().trim().min(1).max(80),
      description: z.string().max(400).optional().nullable(),
      date: z.string().trim().max(20).optional().nullable(),
      accountId: z.string().max(120).optional().nullable()
    })
  }),
  z.object({
    id: z.string().min(1).max(120),
    type: z.literal('create_note'),
    label: z.string().min(1).max(160),
    payload: z.object({
      title: z.string().trim().min(1).max(240),
      content: z.string().max(50_000).optional().default(''),
      noteType: z.enum(['note', 'checklist']).optional().default('note'),
      studySubject: z.string().max(120).optional().nullable()
    })
  }),
  z.object({
    id: z.string().min(1).max(120),
    type: z.literal('create_flashcard'),
    label: z.string().min(1).max(160),
    payload: z.object({
      front: z.string().trim().min(1).max(2000),
      back: z.string().trim().min(1).max(4000),
      deckName: z.string().trim().max(120).optional().default('General')
    })
  }),
  z.object({
    id: z.string().min(1).max(120),
    type: z.literal('start_focus'),
    label: z.string().min(1).max(160),
    payload: z.object({
      minutes: z.number().int().min(1).max(180).default(25),
      label: z.string().max(120).optional().nullable(),
      mode: z.enum(['pomodoro', 'stopwatch']).optional().default('pomodoro')
    })
  })
]);

export type CopilotAction = z.infer<typeof copilotActionSchema>;

const chatBodySchema = z.object({
  message: z.string().trim().min(1).max(4000),
  history: z
    .array(
      z.object({
        role: z.enum(['user', 'assistant']),
        content: z.string().max(4000)
      })
    )
    .max(16)
    .optional()
    .default([]),
  pageContext: z.string().max(120).optional().default('Copilot Studio')
});

const executeBodySchema = z.object({
  action: copilotActionSchema
});

interface Tier1Metrics {
  openTasks: number;
  overdueTasks: number;
  todayTasks: number;
  completedTasks: number;
  netBalance: number;
  todayIncome: number;
  todayExpense: number;
  totalNotes: number;
  dueFlashcards: number;
  todayFocusMinutes: number;
}

function getTodayIso(): string {
  return new Date().toISOString().slice(0, 10);
}

function getTomorrowIso(): string {
  return new Date(Date.now() + 86_400_000).toISOString().slice(0, 10);
}

function normalizeDigits(input: string): string {
  const bn = '০১২৩৪৫৬৭৮৯';
  let out = '';
  for (const ch of input) {
    const idx = bn.indexOf(ch);
    out += idx >= 0 ? String(idx) : ch;
  }
  return out;
}

async function extractAiText(aiResult: unknown): Promise<string> {
  if (aiResult instanceof Response) {
    if (!aiResult.ok) return '';
    const json = (await aiResult.json()) as {
      choices?: Array<{ message?: { content?: string } }>;
      response?: string;
    };
    return (json.choices?.[0]?.message?.content ?? json.response ?? '').trim();
  }
  if (aiResult && typeof aiResult === 'object') {
    const obj = aiResult as { response?: string; result?: { response?: string } };
    return (obj.response ?? obj.result?.response ?? '').trim();
  }
  return '';
}

function parseJsonResponse(raw: string): { reply?: string; actions?: unknown[] } | null {
  const trimmed = raw.trim();
  const fenced = trimmed.match(/```(?:json)?\s*([\s\S]*?)```/i);
  const candidate = fenced ? fenced[1].trim() : trimmed;
  const start = candidate.indexOf('{');
  const end = candidate.lastIndexOf('}');
  if (start === -1 || end <= start) return null;
  try {
    const parsed = JSON.parse(candidate.slice(start, end + 1)) as unknown;
    if (parsed && typeof parsed === 'object') {
      return parsed as { reply?: string; actions?: unknown[] };
    }
  } catch {
    return null;
  }
  return null;
}

function sanitizeActions(rawActions: unknown[]): CopilotAction[] {
  const valid: CopilotAction[] = [];
  for (const item of rawActions.slice(0, 6)) {
    if (!item || typeof item !== 'object') continue;
    const obj = item as Record<string, unknown>;
    const withId = {
      ...obj,
      id: typeof obj.id === 'string' && obj.id.trim() ? obj.id.trim() : crypto.randomUUID(),
      label: typeof obj.label === 'string' && obj.label.trim() ? obj.label.trim() : String(obj.type ?? 'Action')
    };
    const parsed = copilotActionSchema.safeParse(withId);
    if (parsed.success) {
      valid.push(parsed.data);
    }
  }
  return valid;
}

function parseFallbackActions(prompt: string, todayIso: string): CopilotAction[] {
  const normalized = normalizeDigits(prompt);
  const lower = normalized.toLowerCase();
  const actions: CopilotAction[] = [];
  const tomorrowIso = getTomorrowIso();

  const clauses = normalized
    .split(/[,;\n]|(?:\band\b)|(?:\s+এবং\s+)|(?:\s+আর\s+)/i)
    .map((c) => c.trim())
    .filter(Boolean);

  for (const clause of clauses) {
    const cl = clause.toLowerCase();

    // Expense intent
    const expenseMatch =
      clause.match(/(?:spent|paid|bought|expense|cost|খরচ|দিয়েছি|দিয়েছি|কিনেছি)\D{0,12}(\d+(?:\.\d{1,2})?)/i) ||
      clause.match(/(\d+(?:\.\d{1,2})?)\s*(?:bdt|tk|taka|টাকা|\$|usd|eur)?\s*(?:on|for|spent|paid|খরচ|চা|খাবার|নাস্তা|ভাড়া|ভাড়া)/i);
    if (expenseMatch && !/(?:income|earned|received|salary|বেতন|আয়|আয়|পেয়েছি|পেয়েছি)/i.test(cl)) {
      const amount = Number(expenseMatch[1]);
      if (Number.isFinite(amount) && amount > 0) {
        const desc = clause.replace(/(?:spent|paid|bought|expense|bdt|tk|taka|টাকা|\d+(?:\.\d{1,2})?|on|for|খরচ)/gi, ' ').replace(/\s+/g, ' ').trim();
        const cat =
          /(snack|food|lunch|dinner|breakfast|tea|coffee|cha|খাবার|নাস্তা|চা)/i.test(cl)
            ? 'Food & Dining'
            : /(bus|uber|pathao|rickshaw|transport|ভাড়া|ভাড়া)/i.test(cl)
              ? 'Transport'
              : /(shop|shirt|book|buy|কিনেছি|বই)/i.test(cl)
                ? 'Shopping'
                : 'General Expense';
        actions.push({
          id: crypto.randomUUID(),
          type: 'log_expense',
          label: `Log expense: ${amount} (${cat})`,
          payload: {
            amount,
            category: cat,
            description: desc || clause.slice(0, 80),
            date: /tomorrow|আগামীকাল/i.test(cl) ? tomorrowIso : todayIso
          }
        });
        continue;
      }
    }

    // Income intent
    const incomeMatch = clause.match(/(?:received|earned|income|salary|got|বেতন|আয়|আয়|পেয়েছি|পেয়েছি)\D{0,12}(\d+(?:\.\d{1,2})?)/i);
    if (incomeMatch) {
      const amount = Number(incomeMatch[1]);
      if (Number.isFinite(amount) && amount > 0) {
        actions.push({
          id: crypto.randomUUID(),
          type: 'log_income',
          label: `Log income: ${amount}`,
          payload: {
            amount,
            category: /salary|বেতন/i.test(cl) ? 'Salary' : 'Other Income',
            description: clause.slice(0, 100),
            date: todayIso
          }
        });
        continue;
      }
    }

    // Focus intent
    const focusMatch = clause.match(/(?:focus|pomodoro|timer|study|ফোকাস|পড়ব|পড়ব)\D{0,10}(\d{1,3})\s*(?:m|min|mins|minutes|মিনিট)?/i);
    if (focusMatch) {
      const mins = Math.min(180, Math.max(1, Number(focusMatch[1])));
      actions.push({
        id: crypto.randomUUID(),
        type: 'start_focus',
        label: `Start ${mins}m focus session`,
        payload: {
          minutes: mins,
          label: clause.slice(0, 60),
          mode: 'pomodoro'
        }
      });
      continue;
    }

    // Task / Reminder intent
    if (/(?:remind me|todo|task|deadline|assignment|submit|call|মনে করিয়ে|মনে করিয়ে|কাজ|টাস্ক)/i.test(cl)) {
      const dueDate = /tomorrow|আগামীকাল/i.test(cl)
        ? tomorrowIso
        : /today|আজ|আজকে/i.test(cl)
          ? todayIso
          : null;
      const cleaned = clause
        .replace(/(?:remind me(?:\s+to|\s+of)?|todo:?|task:?|tomorrow|today|আগামীকাল|আজকে|আজ|মনে করিয়ে দিও|মনে করিয়ে দিও)/gi, '')
        .replace(/\s+/g, ' ')
        .trim();
      actions.push({
        id: crypto.randomUUID(),
        type: 'create_task',
        label: `Create task: ${(cleaned || clause).slice(0, 48)}`,
        payload: {
          title: (cleaned || clause).slice(0, 180),
          dueDate,
          priority: /(urgent|important|asap|জরুরি)/i.test(cl) ? 'high' : 'medium',
          notes: clause !== cleaned ? clause : null
        }
      });
    }
  }

  // Note intent if explicit
  if (actions.length === 0 && /(?:create note|take a note|note:|নোট লিখ|নোট কর)/i.test(lower)) {
    const cleaned = prompt.replace(/(?:create note|take a note|note:?|নোট লিখ|নোট কর)/gi, '').trim();
    if (cleaned) {
      actions.push({
        id: crypto.randomUUID(),
        type: 'create_note',
        label: `Create note: ${cleaned.slice(0, 48)}`,
        payload: {
          title: cleaned.slice(0, 80),
          content: cleaned,
          noteType: 'note'
        }
      });
    }
  }

  return actions.slice(0, 5);
}

async function invalidateTier1Cache(env: Env, userId: string): Promise<void> {
  if (!env.KV) return;
  try {
    await env.KV.delete(`copilot:t1:${userId}`);
  } catch {
    // Non-fatal
  }
}

async function buildUserContext(db: ReturnType<typeof getDb>, env: Env, userId: string) {
  const todayIso = getTodayIso();
  const nowIso = new Date().toISOString();
  const cacheKey = `copilot:t1:${userId}`;

  let metrics: Tier1Metrics | null = null;
  if (env.KV) {
    try {
      const cached = await env.KV.get(cacheKey, 'json');
      if (cached && typeof cached === 'object') {
        metrics = cached as Tier1Metrics;
      }
    } catch {
      metrics = null;
    }
  }

  if (!metrics) {
    const [taskRows, accountRows, todayFinanceRows, noteRows, cardRows, focusRows] = await Promise.all([
      db
        .select({
          status: tasksTable.status,
          dueDate: tasksTable.dueDate
        })
        .from(tasksTable)
        .where(and(eq(tasksTable.userId, userId), ne(tasksTable.status, 'archived')))
        .all(),
      db
        .select({
          currentBalance: accountsTable.currentBalance,
          isActive: accountsTable.isActive,
          excludeFromNetWorth: accountsTable.excludeFromNetWorth
        })
        .from(accountsTable)
        .where(eq(accountsTable.userId, userId))
        .all(),
      db
        .select({
          type: financeTable.type,
          amount: financeTable.amount
        })
        .from(financeTable)
        .where(and(eq(financeTable.userId, userId), eq(financeTable.date, todayIso)))
        .all(),
      db
        .select({ count: sql<number>`count(*)` })
        .from(notesTable)
        .where(and(eq(notesTable.userId, userId), eq(notesTable.isTrashed, 0)))
        .get(),
      db
        .select({ nextReviewDate: flashcardsTable.nextReviewDate })
        .from(flashcardsTable)
        .where(eq(flashcardsTable.userId, userId))
        .all(),
      db
        .select({
          durationMinutes: focusSessionsTable.durationMinutes,
          startedAt: focusSessionsTable.startedAt,
          createdAt: focusSessionsTable.createdAt
        })
        .from(focusSessionsTable)
        .where(eq(focusSessionsTable.userId, userId))
        .all()
    ]);

    let openTasks = 0;
    let overdueTasks = 0;
    let todayTasks = 0;
    let completedTasks = 0;
    for (const t of taskRows) {
      if (t.status === 'done') {
        completedTasks += 1;
      } else if (t.status !== 'wont_do') {
        openTasks += 1;
        if (t.dueDate === todayIso) todayTasks += 1;
        else if (t.dueDate && t.dueDate < todayIso) overdueTasks += 1;
      }
    }

    const netBalance = accountRows
      .filter((a) => a.isActive === 1 && a.excludeFromNetWorth === 0)
      .reduce((sum, a) => sum + (a.currentBalance || 0), 0);

    let todayIncome = 0;
    let todayExpense = 0;
    for (const f of todayFinanceRows) {
      if (f.type === 'income') todayIncome += f.amount || 0;
      else if (f.type === 'expense') todayExpense += f.amount || 0;
    }

    const dueFlashcards = cardRows.filter((c) => !c.nextReviewDate || c.nextReviewDate <= nowIso).length;
    const todayFocusMinutes = focusRows
      .filter((s) => (s.startedAt ?? s.createdAt ?? '').startsWith(todayIso))
      .reduce((sum, s) => sum + (s.durationMinutes || 0), 0);

    metrics = {
      openTasks,
      overdueTasks,
      todayTasks,
      completedTasks,
      netBalance: Math.round(netBalance * 100) / 100,
      todayIncome: Math.round(todayIncome * 100) / 100,
      todayExpense: Math.round(todayExpense * 100) / 100,
      totalNotes: Number(noteRows?.count ?? 0),
      dueFlashcards,
      todayFocusMinutes
    };

    if (env.KV) {
      try {
        await env.KV.put(cacheKey, JSON.stringify(metrics), { expirationTtl: 60 });
      } catch {
        // Non-fatal
      }
    }
  }

  // Tier 2 targeted slices (no cache)
  const [topTasks, upcomingBills, recentNotes, recentTransactions] = await Promise.all([
    db
      .select({
        id: tasksTable.id,
        title: tasksTable.title,
        dueDate: tasksTable.dueDate,
        priority: tasksTable.priority,
        status: tasksTable.status
      })
      .from(tasksTable)
      .where(and(eq(tasksTable.userId, userId), eq(tasksTable.status, 'todo')))
      .orderBy(tasksTable.dueDate)
      .limit(5)
      .all(),
    db
      .select({
        id: billsTable.id,
        name: billsTable.name,
        amount: billsTable.amount,
        dueDate: billsTable.dueDate,
        status: billsTable.status
      })
      .from(billsTable)
      .where(and(eq(billsTable.userId, userId), ne(billsTable.status, 'paid')))
      .orderBy(billsTable.dueDate)
      .limit(4)
      .all(),
    db
      .select({
        id: notesTable.id,
        title: notesTable.title,
        noteType: notesTable.noteType,
        studySubject: notesTable.studySubject
      })
      .from(notesTable)
      .where(and(eq(notesTable.userId, userId), eq(notesTable.isTrashed, 0)))
      .orderBy(desc(notesTable.updatedAt))
      .limit(5)
      .all(),
    db
      .select({
        id: financeTable.id,
        type: financeTable.type,
        amount: financeTable.amount,
        category: financeTable.category,
        description: financeTable.description,
        date: financeTable.date
      })
      .from(financeTable)
      .where(eq(financeTable.userId, userId))
      .orderBy(desc(financeTable.date))
      .limit(5)
      .all()
  ]);

  return { todayIso, metrics, topTasks, upcomingBills, recentNotes, recentTransactions };
}

function buildDeterministicBriefing(ctx: Awaited<ReturnType<typeof buildUserContext>>): string {
  const { metrics, upcomingBills } = ctx;
  const parts: string[] = [];
  parts.push(
    `You have ${metrics.openTasks} open task${metrics.openTasks === 1 ? '' : 's'} (${metrics.todayTasks} due today, ${metrics.overdueTasks} overdue).`
  );
  parts.push(
    `Net balance is ${metrics.netBalance.toLocaleString()} with ${metrics.todayExpense.toLocaleString()} spent today.`
  );
  if (metrics.dueFlashcards > 0 || upcomingBills.length > 0) {
    const extras: string[] = [];
    if (metrics.dueFlashcards > 0) extras.push(`${metrics.dueFlashcards} flashcards due`);
    if (upcomingBills.length > 0) extras.push(`${upcomingBills.length} unpaid bill${upcomingBills.length === 1 ? '' : 's'}`);
    parts.push(`Attention needed: ${extras.join(' and ')}.`);
  }
  return parts.join(' ');
}

// ── GET /api/copilot/briefing ───────────────────────
copilotRouter.get('/briefing', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);
    const ctx = await buildUserContext(db, c.env, userId);

    let summary = '';
    let generatedBy: 'ai' | 'deterministic' = 'deterministic';

    try {
      const aiRes = await callAi(
        {
          stream: false,
          maxTokens: 512,
          messages: [
            {
              role: 'system',
              content:
                'You are Orbit Copilot inside LifeSolver. Write a crisp 2-3 sentence daily executive briefing from the JSON context. Never use emojis. Be encouraging, practical, and prioritize overdue tasks, bills, or due flashcards.'
            },
            {
              role: 'user',
              content: JSON.stringify({
                today: ctx.todayIso,
                metrics: ctx.metrics,
                topTasks: ctx.topTasks.map((t) => ({ title: t.title, dueDate: t.dueDate, priority: t.priority })),
                upcomingBills: ctx.upcomingBills.map((b) => ({ name: b.name, amount: b.amount, dueDate: b.dueDate }))
              })
            }
          ]
        },
        c.env
      );
      summary = await extractAiText(aiRes);
      if (summary) generatedBy = 'ai';
    } catch {
      summary = '';
    }

    if (!summary) {
      summary = buildDeterministicBriefing(ctx);
      generatedBy = 'deterministic';
    }

    return jsonOk(c, {
      metrics: ctx.metrics,
      topTasks: ctx.topTasks,
      upcomingBills: ctx.upcomingBills,
      recentNotes: ctx.recentNotes,
      summary,
      generatedBy,
      generatedAt: new Date().toISOString()
    });
  } catch (err) {
    console.error('GET /api/copilot/briefing error:', err);
    return jsonError(c, "I couldn't load your daily summary right now. Please try again in a moment.", 'COPILOT_BRIEFING_ERROR', 500);
  }
});

// ── POST /api/copilot/chat ──────────────────────────
copilotRouter.post('/chat', async (c) => {
  try {
    const userId = c.get('userId')!;
    const rawBody = await c.req.json();
    const parsed = chatBodySchema.safeParse(rawBody);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Please enter a message so I can help.', 'VALIDATION_ERROR', 400);
    }

    const { message, history, pageContext } = parsed.data;
    const db = getDb(c.env);
    const ctx = await buildUserContext(db, c.env, userId);

    const systemPrompt = [
      'You are Orbit Copilot, the omniscient personal AI assistant for LifeSolver.',
      'Respond in the SAME language as the user (English or Bengali). Never use emojis.',
      'You NEVER write directly to the database. Instead, propose structured actions for user approval.',
      'Always respond ONLY with valid JSON matching this exact shape:',
      '{ "reply": "concise helpful answer", "actions": [ { "id": "uuid", "type": "create_task|log_expense|log_income|create_note|create_flashcard|start_focus", "label": "short action title", "payload": { ... } } ] }',
      'Action payload schemas:',
      '- create_task: { title, dueDate?: "YYYY-MM-DD", priority?: "low"|"medium"|"high"|"urgent", notes? }',
      '- log_expense: { amount: number, category: string, description?, date?: "YYYY-MM-DD" }',
      '- log_income: { amount: number, category: string, description?, date?: "YYYY-MM-DD" }',
      '- create_note: { title, content, noteType?: "note"|"checklist", studySubject? }',
      '- create_flashcard: { front, back, deckName? }',
      '- start_focus: { minutes: number, label?, mode?: "pomodoro"|"stopwatch" }',
      `Today: ${ctx.todayIso}. Current page: ${pageContext}.`,
      `User Context: ${JSON.stringify({
        metrics: ctx.metrics,
        topTasks: ctx.topTasks.map((t) => ({ title: t.title, dueDate: t.dueDate, priority: t.priority })),
        upcomingBills: ctx.upcomingBills.map((b) => ({ name: b.name, amount: b.amount, dueDate: b.dueDate })),
        recentTransactions: ctx.recentTransactions.map((t) => ({ type: t.type, amount: t.amount, category: t.category, date: t.date })),
        recentNotes: ctx.recentNotes.map((n) => n.title)
      })}`
    ].join('\n');

    const messages: AiMessage[] = [
      { role: 'system', content: systemPrompt },
      ...history.slice(-8).map((h) => ({ role: h.role, content: h.content })),
      { role: 'user', content: message }
    ];

    let reply = '';
    let actions: CopilotAction[] = [];
    let generatedBy: 'ai' | 'deterministic' = 'deterministic';

    try {
      const aiRes = await callAi({ stream: false, maxTokens: 900, messages }, c.env);
      const rawText = await extractAiText(aiRes);
      if (rawText) {
        generatedBy = 'ai';
        const structured = parseJsonResponse(rawText);
        if (structured) {
          reply = typeof structured.reply === 'string' ? structured.reply.trim() : '';
          actions = Array.isArray(structured.actions) ? sanitizeActions(structured.actions) : [];
        } else {
          reply = rawText;
          actions = parseFallbackActions(message, ctx.todayIso);
        }
      }
    } catch {
      generatedBy = 'deterministic';
    }

    if (!reply) {
      actions = parseFallbackActions(message, ctx.todayIso);
      if (actions.length > 0) {
        reply =
          /[\u0980-\u09FF]/.test(message)
            ? `আমি নিচে ${actions.length}টি আইটেম প্রস্তুত করেছি। বিস্তারিত দেখে সংরক্ষণ করতে Confirm চাপুন।`
            : `I prepared ${actions.length} item${actions.length === 1 ? '' : 's'} below. Check the details and tap Confirm to save.`;
      } else {
        reply = buildDeterministicBriefing(ctx);
      }
    }

    return jsonOk(c, {
      reply,
      actions,
      generatedBy,
      metrics: ctx.metrics
    });
  } catch (err) {
    console.error('POST /api/copilot/chat error:', err);
    return jsonError(c, "I couldn't understand that request just now. Please try again.", 'COPILOT_CHAT_ERROR', 500);
  }
});

// ── POST /api/copilot/execute ───────────────────────
copilotRouter.post('/execute', async (c) => {
  try {
    const userId = c.get('userId')!;
    const rawBody = await c.req.json();
    const parsed = executeBodySchema.safeParse(rawBody);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Something looked off with that item. Please try again.', 'VALIDATION_ERROR', 400);
    }

    const { action } = parsed.data;
    const db = getDb(c.env);
    const todayIso = getTodayIso();

    if (action.type === 'start_focus') {
      return jsonOk(c, { executed: true, clientAction: true, action });
    }

    if (action.type === 'create_task') {
      const id = crypto.randomUUID();
      await db.insert(tasksTable).values({
        id,
        userId,
        title: action.payload.title,
        description: action.payload.notes ?? null,
        status: 'todo',
        priority: action.payload.priority ?? 'medium',
        dueDate: action.payload.dueDate ?? null
      });
      await invalidateTier1Cache(c.env, userId);
      return jsonOk(c, { executed: true, id, route: '/planner', actionType: action.type }, 201);
    }

    if (action.type === 'log_expense' || action.type === 'log_income') {
      const id = crypto.randomUUID();
      const txType = action.type === 'log_expense' ? 'expense' : 'income';
      let accountId = action.payload.accountId ?? null;
      if (accountId) {
        const owned = await db
          .select({ id: accountsTable.id })
          .from(accountsTable)
          .where(and(eq(accountsTable.id, accountId), eq(accountsTable.userId, userId)))
          .get();
        if (!owned) accountId = null;
      }
      if (!accountId) {
        const firstAcc = await db
          .select({ id: accountsTable.id })
          .from(accountsTable)
          .where(and(eq(accountsTable.userId, userId), eq(accountsTable.isActive, 1)))
          .limit(1)
          .get();
        accountId = firstAcc?.id ?? null;
      }

      await db.insert(financeTable).values({
        id,
        userId,
        accountId,
        type: txType,
        amount: action.payload.amount,
        category: action.payload.category,
        description: action.payload.description ?? null,
        date: action.payload.date || todayIso
      });

      if (accountId) {
        const delta = txType === 'income' ? action.payload.amount : -action.payload.amount;
        await db
          .update(accountsTable)
          .set({ currentBalance: sql`${accountsTable.currentBalance} + ${delta}` })
          .where(and(eq(accountsTable.id, accountId), eq(accountsTable.userId, userId)));
      }

      await invalidateTier1Cache(c.env, userId);
      return jsonOk(c, { executed: true, id, route: '/finance', actionType: action.type }, 201);
    }

    if (action.type === 'create_note') {
      const id = crypto.randomUUID();
      await db.insert(notesTable).values({
        id,
        userId,
        title: action.payload.title,
        content: action.payload.content ?? '',
        noteType: action.payload.noteType ?? 'note',
        studySubject: action.payload.studySubject ?? null
      });
      await invalidateTier1Cache(c.env, userId);
      return jsonOk(c, { executed: true, id, route: '/mind', actionType: action.type }, 201);
    }

    if (action.type === 'create_flashcard') {
      const id = crypto.randomUUID();
      await db.insert(flashcardsTable).values({
        id,
        userId,
        front: action.payload.front,
        back: action.payload.back,
        deckName: action.payload.deckName || 'General',
        repetitions: 0,
        interval: 1,
        easeFactor: 2.5,
        nextReviewDate: new Date().toISOString()
      });
      await invalidateTier1Cache(c.env, userId);
      return jsonOk(c, { executed: true, id, route: '/mind', actionType: action.type }, 201);
    }

    return jsonError(c, "I can't save that type of item just yet.", 'INVALID_ACTION', 400);
  } catch (err) {
    console.error('POST /api/copilot/execute error:', err);
    return jsonError(c, "Couldn't save that right now. Please try again.", 'COPILOT_EXECUTE_ERROR', 500);
  }
});
