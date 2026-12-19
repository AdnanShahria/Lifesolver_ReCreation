import type { CopilotAction } from './types';

function normalizeDigits(input: string): string {
  const bn = '০১২৩৪৫৬৭৮৯';
  let out = '';
  for (const ch of input) {
    const idx = bn.indexOf(ch);
    out += idx >= 0 ? String(idx) : ch;
  }
  return out;
}

function getIsoDate(offsetDays = 0): string {
  return new Date(Date.now() + offsetDays * 86_400_000).toISOString().slice(0, 10);
}

function detectCategory(clause: string): string {
  if (/(food|snack|lunch|dinner|breakfast|tea|coffee|cha|meal|restaurant|biryani|burger|pizza|খাবার|নাস্তা|চা|দুপুরের|রাতের|সকালের)/i.test(clause)) {
    return 'Food & Dining';
  }
  if (/(bus|uber|pathao|rickshaw|cng|train|flight|fuel|petrol|transport|fare|ভাড়া|ভাড়া|রিকশা|বাস)/i.test(clause)) {
    return 'Transport';
  }
  if (/(bill|rent|wifi|internet|electric|gas|water|recharge|subscription|বিল|ভাড়া|ইন্টারনেট|রিচার্জ)/i.test(clause)) {
    return 'Bills';
  }
  if (/(shop|shirt|pant|shoe|book|medicine|grocery|market|bazar|কিনেছি|বাজার|বই|ওষুধ)/i.test(clause)) {
    return 'Shopping';
  }
  return 'General Expense';
}

/**
 * Zero-LLM-Cost client-side intent parser for structured English & Bengali commands.
 * Returns proposed approval-card actions instantly with 0 API calls when matched,
 * or `null` when the prompt should be routed to the cloud LLM.
 */
export function parseLocalCommand(
  rawInput: string,
): { actions: CopilotAction[]; reply: string } | null {
  const trimmed = rawInput.trim();
  if (!trimmed) return null;

  // Route open-ended questions, summaries, and analysis straight to the LLM
  if (
    trimmed.includes('?') ||
    /^(?:why|how|what|when|who|explain|analyze|compare|summarize|summary|briefing|give me my|show me|tell me)\b/i.test(trimmed) ||
    /(?:কেন|কিভাবে|কীভাবে|সামারি|হিসাব দেখাও|ব্যাখ্যা)/i.test(trimmed)
  ) {
    return null;
  }

  const normalized = normalizeDigits(trimmed);
  const todayIso = getIsoDate(0);
  const tomorrowIso = getIsoDate(1);
  const actions: CopilotAction[] = [];

  const clauses = normalized
    .split(/[,;\n]|(?:\band\b)|(?:\s+এবং\s+)|(?:\s+আর\s+)/i)
    .map((c) => c.trim())
    .filter(Boolean);

  for (const clause of clauses) {
    const cl = clause.toLowerCase();

    // 1. Income intent
    const incomeMatch = clause.match(
      /(?:received|earned|got|income|salary|freelance|বেতন|আয়|আয়|পেয়েছি|পেয়েছি)\D{0,16}(\d+(?:\.\d{1,2})?)/i,
    );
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
            date: /yesterday|গতকাল/i.test(cl) ? getIsoDate(-1) : todayIso,
          },
        });
        continue;
      }
    }

    // 2. Expense intent (e.g. "I spent 120 taka in food", "paid 500 for lunch", "১২০ টাকা চা খরচ")
    const expenseMatch =
      clause.match(/(?:spent|spend|paid|pay|bought|buy|cost|expense|খরচ|দিয়েছি|দিয়েছি|কিনেছি)\D{0,18}(\d+(?:\.\d{1,2})?)/i) ||
      clause.match(/(\d+(?:\.\d{1,2})?)\s*(?:bdt|tk|taka|টাকা|\$|usd|eur)\s*(?:on|in|for|spent|paid|খরচ|চা|খাবার|নাস্তা|ভাড়া|ভাড়া|বাজার)?/i);
    if (expenseMatch) {
      const amount = Number(expenseMatch[1]);
      if (Number.isFinite(amount) && amount > 0) {
        const category = detectCategory(cl);
        const desc = clause
          .replace(/(?:^i\s+|spent|spend|paid|pay|bought|buy|expense|cost|bdt|tk|taka|টাকা|খরচ|দিয়েছি|দিয়েছি|কিনেছি|\d+(?:\.\d{1,2})?|\bon\b|\bin\b|\bfor\b)/gi, ' ')
          .replace(/\s+/g, ' ')
          .trim();
        actions.push({
          id: crypto.randomUUID(),
          type: 'log_expense',
          label: `Log expense: ${amount} (${category})`,
          payload: {
            amount,
            category,
            description: desc || category,
            date: /yesterday|গতকাল/i.test(cl)
              ? getIsoDate(-1)
              : /tomorrow|আগামীকাল/i.test(cl)
                ? tomorrowIso
                : todayIso,
          },
        });
        continue;
      }
    }

    // 3. Focus session intent
    const focusMatch = clause.match(
      /(?:focus|pomodoro|timer|study|ফোকাস|পড়ব|পড়ব)\D{0,12}(\d{1,3})\s*(?:m|min|mins|minute|minutes|মিনিট)?/i,
    );
    if (focusMatch) {
      const mins = Math.min(180, Math.max(1, Number(focusMatch[1])));
      actions.push({
        id: crypto.randomUUID(),
        type: 'start_focus',
        label: `Start ${mins}m focus session`,
        payload: {
          minutes: mins,
          label: clause.slice(0, 60),
          mode: 'pomodoro',
        },
      });
      continue;
    }

    // 4. Task / Reminder intent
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
          notes: clause !== cleaned ? clause : null,
        },
      });
      continue;
    }

    // 5. Quick note intent
    if (/(?:create note|take a note|note:|নোট লিখ|নোট কর)/i.test(cl)) {
      const cleaned = clause
        .replace(/(?:create note|take a note|note:?|নোট লিখ|নোট কর)/gi, '')
        .trim();
      if (cleaned) {
        actions.push({
          id: crypto.randomUUID(),
          type: 'create_note',
          label: `Create note: ${cleaned.slice(0, 48)}`,
          payload: {
            title: cleaned.slice(0, 80),
            content: cleaned,
            noteType: 'note',
          },
        });
      }
    }
  }

  if (actions.length === 0) return null;

  const isBengali = /[\u0980-\u09FF]/.test(trimmed);
  const reply = isBengali
    ? `লোকাল পার্সারে (0 API কল) ${actions.length}টি অ্যাকশন তৈরি করা হয়েছে। নিচে যাচাই করে Approve করুন।`
    : `Parsed ${actions.length} action${actions.length === 1 ? '' : 's'} locally with zero AI API calls. Review and approve below.`;

  return { actions: actions.slice(0, 5), reply };
}
