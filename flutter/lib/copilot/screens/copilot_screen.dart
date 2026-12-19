import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../_core/responsive.dart';
import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../home/widgets/desktop_sidebar.dart';
import '../../mind/providers/mind_providers.dart';
import '../../planner/providers/planner_providers.dart';
import '../models/copilot_models.dart';
import '../services/copilot_api_service.dart';
import '../services/local_command_parser.dart';

/// Vertical 8: Orbit AI Copilot Studio (English & Bengali, Zero Auto-Writes).
class CopilotScreen extends ConsumerStatefulWidget {
  const CopilotScreen({super.key});

  @override
  ConsumerState<CopilotScreen> createState() => _CopilotScreenState();
}

class _CopilotScreenState extends ConsumerState<CopilotScreen> {
  static const _starters = <String>[
    'Spent 120 BDT on snacks and remind me tomorrow to finish assignment',
    'Give me my daily priorities and upcoming bills',
    'Start a 25 minute focus session for studying',
    'আজকের সামারি দাও',
  ];

  final CopilotApiService _api = CopilotApiService();
  final SpeechToText _speech = SpeechToText();
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  List<CopilotMessage> _messages = [];
  CopilotBriefing? _briefing;
  bool _loadingBriefing = false;
  bool _sending = false;
  bool _isListening = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadHistory());
    unawaited(_loadBriefing());
  }

  @override
  void dispose() {
    _speech.stop();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleVoice() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    try {
      final ok = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (!ok || !mounted) return;
      setState(() => _isListening = true);
      await _speech.listen(
        listenOptions: SpeechListenOptions(listenMode: ListenMode.dictation),
        onResult: (res) {
          if (!mounted) return;
          final words = res.recognizedWords.trim();
          if (words.isEmpty) return;
          _inputCtrl.text = words;
          if (res.finalResult) {
            setState(() => _isListening = false);
            unawaited(_send(words));
          }
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
    }
  }

  Future<File?> _historyFile() async {
    if (kIsWeb) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/lifesolver_offline_v1');
      if (!await dir.exists()) await dir.create(recursive: true);
      return File('${dir.path}/copilot_history.json');
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadHistory() async {
    try {
      final f = await _historyFile();
      if (f == null || !await f.exists()) return;
      final decoded = jsonDecode(await f.readAsString());
      if (decoded is List && mounted) {
        setState(() {
          _messages = decoded
              .whereType<Map>()
              .map((e) => CopilotMessage.fromJson(Map<String, dynamic>.from(e)))
              .toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _saveHistory() async {
    try {
      final f = await _historyFile();
      if (f == null) return;
      final bounded = _messages.length > 60
          ? _messages.sublist(_messages.length - 60)
          : _messages;
      await f.writeAsString(
        jsonEncode(bounded.map((m) => m.toJson()).toList()),
        flush: true,
      );
    } catch (_) {}
  }

  Future<void> _loadBriefing() async {
    if (_loadingBriefing) return;
    setState(() => _loadingBriefing = true);
    try {
      final b = await _api.getBriefing();
      if (mounted) setState(() => _briefing = b);
    } catch (_) {
      // Offline — keep existing briefing snapshot
    } finally {
      if (mounted) setState(() => _loadingBriefing = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _sending) return;
    _inputCtrl.clear();
    HapticFeedback.selectionClick();

    final history = _messages
        .take(8)
        .map((m) => {'role': m.role, 'content': m.content})
        .toList();
    final userMsg = CopilotMessage(
      id: 'u_${DateTime.now().microsecondsSinceEpoch}',
      role: 'user',
      content: text,
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
    );

    setState(() {
      _messages = [..._messages, userMsg];
    });
    _scrollToBottom();
    unawaited(_saveHistory());

    // Zero-LLM-cost fast path: parse structured English/Bengali commands on-device
    final localMatch = LocalCommandParser.parse(text);
    if (localMatch != null) {
      final localMsg = CopilotMessage(
        id: 'a_${DateTime.now().microsecondsSinceEpoch}',
        role: 'assistant',
        content: localMatch.reply,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
        generatedBy: 'local',
        actions: localMatch.actions
            .map((a) => CopilotActionItem(action: a))
            .toList(),
      );
      if (mounted) {
        setState(() => _messages = [..._messages, localMsg]);
      }
      _scrollToBottom();
      unawaited(_saveHistory());
      return;
    }

    setState(() => _sending = true);

    try {
      final res = await _api.chat(message: text, history: history);
      final assistantMsg = CopilotMessage(
        id: 'a_${DateTime.now().microsecondsSinceEpoch}',
        role: 'assistant',
        content: res.reply.isEmpty ? 'Done.' : res.reply,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
        generatedBy: res.generatedBy,
        actions: res.actions
            .map((a) => CopilotActionItem(action: a))
            .toList(),
      );
      if (mounted) {
        setState(() => _messages = [..._messages, assistantMsg]);
      }
    } catch (_) {
      final offlineMsg = CopilotMessage(
        id: 'a_${DateTime.now().microsecondsSinceEpoch}',
        role: 'assistant',
        content:
            'Unable to reach Orbit Copilot right now. Check your internet connection and try again.',
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
        generatedBy: 'offline',
      );
      if (mounted) {
        setState(() => _messages = [..._messages, offlineMsg]);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToBottom();
      unawaited(_saveHistory());
    }
  }

  void _updateAction(
    String messageId,
    String actionId,
    CopilotActionItem Function(CopilotActionItem) transform,
  ) {
    setState(() {
      _messages = _messages.map((m) {
        if (m.id != messageId) return m;
        return m.copyWith(
          actions: m.actions
              .map((item) => item.action.id == actionId ? transform(item) : item)
              .toList(),
        );
      }).toList();
    });
    unawaited(_saveHistory());
  }

  Future<void> _approveAction(String messageId, CopilotAction action) async {
    HapticFeedback.selectionClick();
    _updateAction(
      messageId,
      action.id,
      (item) => item.copyWith(status: CopilotActionStatus.executing),
    );
    try {
      if (action.type == 'start_focus') {
        _updateAction(
          messageId,
          action.id,
          (item) => item.copyWith(
            status: CopilotActionStatus.executed,
            resultRoute: '/focus',
          ),
        );
        if (mounted) context.go('/focus');
        return;
      }

      final res = await _api.executeAction(action);
      _updateAction(
        messageId,
        action.id,
        (item) => item.copyWith(
          status: CopilotActionStatus.executed,
          resultRoute: res.route,
        ),
      );

      if (action.type == 'create_task') {
        ref.invalidate(tasksProvider);
        ref.invalidate(plannerListsProvider);
      } else if (action.type == 'log_expense' || action.type == 'log_income') {
        ref.invalidate(accountsProvider);
        ref.invalidate(ledgerProvider);
      } else if (action.type == 'create_note' || action.type == 'create_flashcard') {
        ref.invalidate(mindNotesProvider);
        ref.invalidate(mindFlashcardsProvider);
      }
      unawaited(_loadBriefing());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${action.displayTitle} saved.')),
        );
      }
    } catch (err) {
      _updateAction(
        messageId,
        action.id,
        (item) => item.copyWith(
          status: CopilotActionStatus.error,
          errorMessage: err.toString(),
        ),
      );
    }
  }

  void _clearChat() {
    HapticFeedback.selectionClick();
    setState(() => _messages = []);
    unawaited(_saveHistory());
  }

  void _showBriefingSheet(BuildContext context, FinanceColors c) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.bgPrimary,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: _BriefingPanel(
              c: c,
              briefing: _briefing,
              loading: _loadingBriefing,
              onRefresh: _loadBriefing,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final tablet = isTabletOrDesktop(context);
    final wide = isWideDesktop(context);

    final chatWorkspace = Column(
      children: [
        // Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: c.isDark ? const Color(0xFF0D1019) : Colors.white,
            border: Border(bottom: BorderSide(color: c.separator)),
          ),
          child: SafeArea(
            bottom: false,
            child: Row(
              children: [
                if (!tablet) ...[
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(LucideIcons.arrowLeft, size: 19),
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/home');
                      }
                    },
                  ),
                  const SizedBox(width: 4),
                ],
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: c.indigo.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(LucideIcons.sparkles, size: 17, color: c.indigo),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Orbit AI',
                        style: FinanceTypography.display(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        'Voice & text (EN / বাংলা) · Zero-API local parser',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (!wide)
                  IconButton(
                    tooltip: 'Daily Briefing',
                    icon: Icon(LucideIcons.layoutDashboard, size: 18, color: c.indigo),
                    onPressed: () => _showBriefingSheet(context, c),
                  ),
                IconButton(
                  tooltip: 'Clear chat',
                  icon: Icon(LucideIcons.trash2, size: 18, color: c.textSecondary),
                  onPressed: _messages.isEmpty ? null : _clearChat,
                ),
              ],
            ),
          ),
        ),

        // Message list
        Expanded(
          child: _messages.isEmpty
              ? SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Column(
                        children: [
                          if (!wide) ...[
                            _BriefingPanel(
                              c: c,
                              briefing: _briefing,
                              loading: _loadingBriefing,
                              onRefresh: _loadBriefing,
                            ),
                            const SizedBox(height: 18),
                          ],
                          const SizedBox(height: 16),
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: c.indigo.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: c.indigo.withValues(alpha: 0.28),
                              ),
                            ),
                            child: Icon(
                              LucideIcons.sparkles,
                              size: 24,
                              color: c.indigo,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'How can Orbit help today?',
                            style: FinanceTypography.display(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Enter natural commands across Planner, Finance, Mind, and Focus. Every action waits for your approval.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              for (final prompt in _starters)
                                ActionChip(
                                  label: Text(
                                    prompt,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                  backgroundColor: c.isDark
                                      ? const Color(0xFF141826)
                                      : Colors.white,
                                  side: BorderSide(color: c.borderButton),
                                  onPressed: () => unawaited(_send(prompt)),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                  itemCount: _messages.length + (_sending ? 1 : 0),
                  itemBuilder: (ctx, i) {
                    if (i >= _messages.length) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: c.indigo,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Orbit AI is thinking...',
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    final msg = _messages[i];
                    final isUser = msg.role == 'user';
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: isUser
                                ? CrossAxisAlignment.end
                                : CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: isUser
                                      ? c.indigo
                                      : (c.isDark
                                          ? const Color(0xFF121625)
                                          : Colors.white),
                                  borderRadius: BorderRadius.circular(16),
                                  border: isUser
                                      ? null
                                      : Border.all(color: c.borderButton),
                                ),
                                child: Text(
                                  msg.content,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    height: 1.45,
                                    color: isUser ? Colors.white : c.textPrimary,
                                  ),
                                ),
                              ),
                              if (msg.generatedBy == 'local')
                                Padding(
                                  padding: const EdgeInsets.only(top: 3, left: 4),
                                  child: Text(
                                    'Local · 0 AI API cost',
                                    style: FinanceTypography.mono(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: c.emerald,
                                    ),
                                  ),
                                ),
                              for (final act in msg.actions)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: _ActionApprovalCard(
                                    c: c,
                                    item: act,
                                    onApprove: () => unawaited(
                                      _approveAction(msg.id, act.action),
                                    ),
                                    onDismiss: () => _updateAction(
                                      msg.id,
                                      act.action.id,
                                      (it) => it.copyWith(
                                        status: CopilotActionStatus.dismissed,
                                      ),
                                    ),
                                    onOpenRoute: act.resultRoute == null
                                        ? null
                                        : () => context.go(act.resultRoute!),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),

        // Composer
        Container(
          padding: EdgeInsets.fromLTRB(
            14,
            10,
            14,
            MediaQuery.paddingOf(context).bottom + 10,
          ),
          decoration: BoxDecoration(
            color: c.isDark ? const Color(0xFF0D1019) : Colors.white,
            border: Border(top: BorderSide(color: c.separator)),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: InputDecoration(
                        hintText: 'Ask Orbit or type a command...',
                        filled: true,
                        fillColor: c.isDark
                            ? const Color(0xFF151926)
                            : const Color(0xFFF1F5F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: _isListening
                        ? 'Stop listening'
                        : 'Voice command (on-device, free)',
                    style: IconButton.styleFrom(
                      backgroundColor: _isListening
                          ? c.rose
                          : (c.isDark
                              ? const Color(0xFF1A1F30)
                              : const Color(0xFFE2E8F0)),
                      foregroundColor: _isListening ? Colors.white : c.indigo,
                      minimumSize: const Size(44, 44),
                    ),
                    onPressed: _toggleVoice,
                    icon: Icon(
                      _isListening ? LucideIcons.micOff : LucideIcons.mic,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: c.indigo,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(44, 44),
                    ),
                    onPressed: _sending ? null : () => _send(_inputCtrl.text),
                    icon: const Icon(LucideIcons.send, size: 18),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: c.isDark ? const Color(0xFF08080A) : const Color(0xFFF4F7FB),
      body: tablet
          ? Row(
              children: [
                const DesktopSidebar(currentVertical: 'copilot'),
                Expanded(child: chatWorkspace),
                if (wide)
                  Container(
                    width: 288,
                    decoration: BoxDecoration(
                      border: Border(left: BorderSide(color: c.separator)),
                      color: c.isDark ? const Color(0xFF0B0E17) : Colors.white,
                    ),
                    child: SafeArea(
                      left: false,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: _BriefingPanel(
                          c: c,
                          briefing: _briefing,
                          loading: _loadingBriefing,
                          onRefresh: _loadBriefing,
                        ),
                      ),
                    ),
                  ),
              ],
            )
          : chatWorkspace,
    );
  }
}

class _BriefingPanel extends StatelessWidget {
  const _BriefingPanel({
    required this.c,
    required this.briefing,
    required this.loading,
    required this.onRefresh,
  });

  final FinanceColors c;
  final CopilotBriefing? briefing;
  final bool loading;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final m = briefing?.metrics;
    final numFmt = NumberFormat('#,##0.##');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(LucideIcons.sparkles, size: 16, color: c.indigo),
            const SizedBox(width: 7),
            Text(
              'Daily Briefing',
              style: FinanceTypography.display(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
            const Spacer(),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: loading ? null : onRefresh,
              icon: Icon(LucideIcons.refreshCw, size: 15, color: c.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (loading && briefing == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: LinearProgressIndicator(),
          )
        else
          Text(
            briefing?.summary ?? 'Connect to load your live daily summary.',
            style: TextStyle(fontSize: 12.5, height: 1.45, color: c.textSecondary),
          ),
        if (m != null) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MiniKpi(c: c, label: 'Open Tasks', value: '${m.openTasks}', color: c.accent),
              _MiniKpi(
                c: c,
                label: 'Net Balance',
                value: numFmt.format(m.netBalance),
                color: c.emerald,
              ),
              _MiniKpi(
                c: c,
                label: 'Due Cards',
                value: '${m.dueFlashcards}',
                color: c.cyan,
              ),
              _MiniKpi(
                c: c,
                label: 'Focus Today',
                value: '${m.todayFocusMinutes}m',
                color: c.amber,
              ),
            ],
          ),
        ],
        if (briefing != null && briefing!.topTaskTitles.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Top Priorities',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: c.textTertiary,
            ),
          ),
          const SizedBox(height: 6),
          for (final title in briefing!.topTaskTitles.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                children: [
                  Icon(LucideIcons.circleDot, size: 12, color: c.accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: c.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _MiniKpi extends StatelessWidget {
  const _MiniKpi({
    required this.c,
    required this.label,
    required this.value,
    required this.color,
  });

  final FinanceColors c;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 118,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 10, color: c.textSecondary)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: FinanceTypography.mono(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionApprovalCard extends StatelessWidget {
  const _ActionApprovalCard({
    required this.c,
    required this.item,
    required this.onApprove,
    required this.onDismiss,
    this.onOpenRoute,
  });

  final FinanceColors c;
  final CopilotActionItem item;
  final VoidCallback onApprove;
  final VoidCallback onDismiss;
  final VoidCallback? onOpenRoute;

  @override
  Widget build(BuildContext context) {
    final action = item.action;
    final done = item.status == CopilotActionStatus.executed;
    final dismissed = item.status == CopilotActionStatus.dismissed;
    final executing = item.status == CopilotActionStatus.executing;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: done
            ? c.emerald.withValues(alpha: 0.08)
            : (c.isDark ? const Color(0xFF121627) : Colors.white),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: done
              ? c.emerald.withValues(alpha: 0.4)
              : c.indigo.withValues(alpha: 0.30),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(action.icon, size: 15, color: done ? c.emerald : c.indigo),
              const SizedBox(width: 6),
              Text(
                action.displayTitle,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: done ? c.emerald : c.indigo,
                ),
              ),
              const Spacer(),
              if (done)
                Text(
                  'Done',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: c.emerald,
                  ),
                )
              else if (dismissed)
                Text(
                  'Dismissed',
                  style: TextStyle(fontSize: 11, color: c.textTertiary),
                ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            action.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: dismissed ? c.textTertiary : c.textPrimary,
            ),
          ),
          if (item.errorMessage != null) ...[
            const SizedBox(height: 4),
            Text(
              item.errorMessage!,
              style: TextStyle(fontSize: 11.5, color: c.rose),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (done && onOpenRoute != null)
                TextButton.icon(
                  onPressed: onOpenRoute,
                  icon: const Text('Open'),
                  label: const Icon(LucideIcons.arrowRight, size: 14),
                )
              else if (executing)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: c.indigo),
                )
              else if (!done && !dismissed) ...[
                TextButton(
                  onPressed: onDismiss,
                  child: const Text('Dismiss'),
                ),
                const SizedBox(width: 6),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: c.indigo,
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: onApprove,
                  icon: const Icon(LucideIcons.check, size: 14),
                  label: const Text('Approve'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
