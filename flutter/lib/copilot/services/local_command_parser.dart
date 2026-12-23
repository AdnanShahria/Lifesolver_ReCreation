import '../models/copilot_models.dart';

/// Zero-LLM-Cost on-device intent parser for structured English & Bengali voice
/// and text commands. Returns proposed approval-card actions immediately with
/// 0 API calls when matched, or `null` when the prompt should go to the cloud LLM.
class LocalCommandParser {
  LocalCommandParser._();

  static String _normalizeDigits(String input) {
    const bn = '০১২৩৪৫৬৭৮৯';
    final buf = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      final idx = bn.indexOf(ch);
      buf.write(idx >= 0 ? idx.toString() : ch);
    }
    return buf.toString();
  }

  static String _isoDate(int offsetDays) {
    final d = DateTime.now().add(Duration(days: offsetDays));
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static String _detectCategory(String clause) {
    if (RegExp(
      r'(food|snack|lunch|dinner|breakfast|tea|coffee|cha|meal|restaurant|biryani|burger|pizza|খাবার|নাস্তা|চা|দুপুরের|রাতের|সকালের)',
      caseSensitive: false,
    ).hasMatch(clause)) {
      return 'Food & Dining';
    }
    if (RegExp(
      r'(bus|uber|pathao|rickshaw|cng|train|flight|fuel|petrol|transport|fare|ভাড়া|ভাড়া|রিকশা|বাস)',
      caseSensitive: false,
    ).hasMatch(clause)) {
      return 'Transport';
    }
    if (RegExp(
      r'(bill|rent|wifi|internet|electric|gas|water|recharge|subscription|বিল|ইন্টারনেট|রিচার্জ)',
      caseSensitive: false,
    ).hasMatch(clause)) {
      return 'Bills';
    }
    if (RegExp(
      r'(shop|shirt|pant|shoe|book|medicine|grocery|market|bazar|কিনেছি|বাজার|বই|ওষুধ)',
      caseSensitive: false,
    ).hasMatch(clause)) {
      return 'Shopping';
    }
    return 'General Expense';
  }

  static ({List<CopilotAction> actions, String reply})? parse(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;

    // Route open-ended questions, summaries, and analysis straight to the LLM
    if (trimmed.contains('?') ||
        RegExp(
          r'^(why|how|what|when|who|explain|analyze|compare|summarize|summary|briefing|give me my|show me|tell me)\b',
          caseSensitive: false,
        ).hasMatch(trimmed) ||
        RegExp(r'(কেন|কিভাবে|কীভাবে|সামারি|হিসাব দেখাও|ব্যাখ্যা)').hasMatch(trimmed)) {
      return null;
    }

    final normalized = _normalizeDigits(trimmed);
    final todayIso = _isoDate(0);
    final tomorrowIso = _isoDate(1);
    final actions = <CopilotAction>[];
    var seq = 0;

    final clauses = normalized
        .split(RegExp(r'[,;\n]|\band\b|\s+এবং\s+|\s+আর\s+', caseSensitive: false))
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty);

    for (final clause in clauses) {
      final cl = clause.toLowerCase();
      final idBase = '${DateTime.now().microsecondsSinceEpoch}_${seq++}';

      // 1. Income intent
      final incomeMatch = RegExp(
        r'(received|earned|got|income|salary|freelance|বেতন|আয়|আয়|পেয়েছি|পেয়েছি)\D{0,16}(\d+(?:\.\d{1,2})?)',
        caseSensitive: false,
      ).firstMatch(clause);
      if (incomeMatch != null) {
        final amount = double.tryParse(incomeMatch.group(2) ?? '');
        if (amount != null && amount > 0) {
          actions.add(
            CopilotAction(
              id: 'loc_$idBase',
              type: 'log_income',
              label: 'Log income: $amount',
              payload: {
                'amount': amount,
                'category': RegExp(r'salary|বেতন', caseSensitive: false).hasMatch(cl)
                    ? 'Salary'
                    : 'Other Income',
                'description': clause.length > 100 ? clause.substring(0, 100) : clause,
                'date': RegExp(r'yesterday|গতকাল', caseSensitive: false).hasMatch(cl)
                    ? _isoDate(-1)
                    : todayIso,
              },
            ),
          );
          continue;
        }
      }

      // 2. Expense intent
      final expMatchA = RegExp(
        r'(spent|spend|paid|pay|bought|buy|cost|expense|খরচ|দিয়েছি|দিয়েছি|কিনেছি)\D{0,18}(\d+(?:\.\d{1,2})?)',
        caseSensitive: false,
      ).firstMatch(clause);
      final expMatchB = RegExp(
        r'(\d+(?:\.\d{1,2})?)\s*(bdt|tk|taka|টাকা|\$|usd|eur)',
        caseSensitive: false,
      ).firstMatch(clause);
      final rawAmount = expMatchA?.group(2) ?? expMatchB?.group(1);
      if (rawAmount != null) {
        final amount = double.tryParse(rawAmount);
        if (amount != null && amount > 0) {
          final category = _detectCategory(cl);
          final desc = clause
              .replaceAll(
                RegExp(
                  r'(^i\s+|spent|spend|paid|pay|bought|buy|expense|cost|bdt|tk|taka|টাকা|খরচ|দিয়েছি|দিয়েছি|কিনেছি|\d+(?:\.\d{1,2})?|\bon\b|\bin\b|\bfor\b)',
                  caseSensitive: false,
                ),
                ' ',
              )
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
          actions.add(
            CopilotAction(
              id: 'loc_$idBase',
              type: 'log_expense',
              label: 'Log expense: $amount ($category)',
              payload: {
                'amount': amount,
                'category': category,
                'description': desc.isEmpty ? category : desc,
                'date': RegExp(r'yesterday|গতকাল', caseSensitive: false).hasMatch(cl)
                    ? _isoDate(-1)
                    : (RegExp(r'tomorrow|আগামীকাল', caseSensitive: false).hasMatch(cl)
                        ? tomorrowIso
                        : todayIso),
              },
            ),
          );
          continue;
        }
      }

      // 3. Focus session intent (supports both "focus 25 min" and "start a 25-minute focus session")
      final focusMatchAfter = RegExp(
        r'(focus|pomodoro|timer|study|ফোকাস|পড়ব|পড়ব)\D{0,14}(\d{1,3})\s*(m|min|mins|minute|minutes|মিনিট)?',
        caseSensitive: false,
      ).firstMatch(clause);
      final focusMatchBefore = RegExp(
        r'(\d{1,3})\s*[-\s]?(m|min|mins|minute|minutes|মিনিট)\D{0,18}(focus|pomodoro|timer|study|session|ফোকাস|পড়ব|পড়ব)',
        caseSensitive: false,
      ).firstMatch(clause);
      final rawMins = focusMatchAfter?.group(2) ?? focusMatchBefore?.group(1);
      if (rawMins != null) {
        final mins = (int.tryParse(rawMins) ?? 25).clamp(1, 180);
        final topicMatch = RegExp(
          r'(?:for|on|about|জন্য)\s+(.+)$',
          caseSensitive: false,
        ).firstMatch(clause);
        final sessionLabel = topicMatch != null
            ? topicMatch.group(1)!.trim()
            : (clause.length > 60 ? clause.substring(0, 60) : clause);
        actions.add(
          CopilotAction(
            id: 'loc_$idBase',
            type: 'start_focus',
            label: 'Start ${mins}m focus session',
            payload: {
              'minutes': mins,
              'label': sessionLabel.isEmpty ? 'Focus Session' : sessionLabel,
              'mode': 'pomodoro',
            },
          ),
        );
        continue;
      }

      // 4. Task / Reminder intent
      if (RegExp(
        r'(remind me|todo|task|deadline|assignment|submit|call|মনে করিয়ে|মনে করিয়ে|কাজ|টাস্ক)',
        caseSensitive: false,
      ).hasMatch(cl)) {
        final dueDate = RegExp(r'tomorrow|আগামীকাল', caseSensitive: false).hasMatch(cl)
            ? tomorrowIso
            : (RegExp(r'today|আজ|আজকে', caseSensitive: false).hasMatch(cl)
                ? todayIso
                : null);
        final cleaned = clause
            .replaceAll(
              RegExp(
                r'(remind me(\s+to|\s+of)?|todo:?|task:?|tomorrow|today|আগামীকাল|আজকে|আজ|মনে করিয়ে দিও|মনে করিয়ে দিও)',
                caseSensitive: false,
              ),
              '',
            )
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
        final title = cleaned.isEmpty ? clause : cleaned;
        actions.add(
          CopilotAction(
            id: 'loc_$idBase',
            type: 'create_task',
            label: 'Create task: ${title.length > 48 ? title.substring(0, 48) : title}',
            payload: {
              'title': title.length > 180 ? title.substring(0, 180) : title,
              'dueDate': dueDate,
              'priority': RegExp(r'(urgent|important|asap|জরুরি)', caseSensitive: false).hasMatch(cl)
                  ? 'high'
                  : 'medium',
              'notes': clause != cleaned ? clause : null,
            },
          ),
        );
        continue;
      }

      // 5. Quick note intent
      if (RegExp(r'(create note|take a note|note:|নোট লিখ|নোট কর)', caseSensitive: false)
          .hasMatch(cl)) {
        final cleaned = clause
            .replaceAll(
              RegExp(r'(create note|take a note|note:|নোট লিখ|নোট কর)', caseSensitive: false),
              '',
            )
            .trim();
        if (cleaned.isNotEmpty) {
          actions.add(
            CopilotAction(
              id: 'loc_$idBase',
              type: 'create_note',
              label: 'Create note: ${cleaned.length > 48 ? cleaned.substring(0, 48) : cleaned}',
              payload: {
                'title': cleaned.length > 80 ? cleaned.substring(0, 80) : cleaned,
                'content': cleaned,
                'noteType': 'note',
              },
            ),
          );
        }
      }
    }

    if (actions.isEmpty) return null;

    final isBengali = RegExp(r'[\u0980-\u09FF]').hasMatch(trimmed);
    final reply = isBengali
        ? 'লোকাল পার্সারে (0 API কল) ${actions.length}টি অ্যাকশন তৈরি হয়েছে। নিচে যাচাই করে Approve করুন।'
        : 'Parsed ${actions.length} action${actions.length == 1 ? '' : 's'} locally with zero AI API calls. Review and approve below.';

    return (actions: actions.take(5).toList(), reply: reply);
  }
}
