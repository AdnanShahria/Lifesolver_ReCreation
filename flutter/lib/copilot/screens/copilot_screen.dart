import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../_core/offline/offline_store.dart';
import '../../_core/responsive.dart';
import '../../_core/tutorial/tutorial_models.dart';
import '../../_core/tutorial/tutorial_overlay.dart';
import '../../_core/tutorial/tutorial_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../../focus/models/focus_enums.dart';
import '../../focus/providers/focus_providers.dart';
import '../../mind/providers/mind_providers.dart';
import '../../planner/providers/planner_providers.dart';
import '../models/copilot_models.dart';
import '../services/copilot_api_service.dart';
import '../services/local_command_parser.dart';
import '../widgets/orbit_action_card.dart';
import '../widgets/orbit_agent_thinking.dart';
import '../widgets/orbit_briefing_panel.dart';
import '../widgets/orbit_prompt_composer.dart';
import '../widgets/orbit_threads_sidebar.dart';

class _BriefingLiveState {
  const _BriefingLiveState({
    this.briefing,
    this.loading = false,
    this.error,
  });

  final CopilotBriefing? briefing;
  final bool loading;
  final String? error;
}

class CopilotScreen extends ConsumerStatefulWidget {
  const CopilotScreen({super.key});

  /// Clears cached cross-user briefing data on logout.
  static void resetCache() {
    _CopilotScreenState._cachedBriefing = null;
  }

  @override
  ConsumerState<CopilotScreen> createState() => _CopilotScreenState();
}

class _CopilotScreenState extends ConsumerState<CopilotScreen> {
  static CopilotBriefing? _cachedBriefing;
  static const int _maxThreads = 30;
  static const int _maxMessagesPerThread = 60;

  final CopilotApiService _api = CopilotApiService();
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final SpeechToText _speech = SpeechToText();

  final ValueNotifier<_BriefingLiveState> _briefingNotifier =
      ValueNotifier<_BriefingLiveState>(
    _BriefingLiveState(briefing: _cachedBriefing, loading: false),
  );

  List<OrbitThread> _threads = [];
  String _activeThreadId = '';
  bool _sending = false;
  bool _listening = false;
  bool _showBriefingRail = true;
  bool _showThreadsRail = false;
  String _scope = 'Auto';
  String _voiceLocale = 'en_US';

  OrbitThread get _activeThread {
    for (final t in _threads) {
      if (t.id == _activeThreadId) return t;
    }
    return _threads.first;
  }

  List<CopilotMessage> get _messages =>
      _threads.isEmpty ? const [] : _activeThread.messages;

  @override
  void initState() {
    super.initState();
    final initial = OrbitThread(
      id: 'thr_${DateTime.now().microsecondsSinceEpoch}',
      title: 'New Chat',
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _threads = [initial];
    _activeThreadId = initial.id;
    _loadThreads();
    _loadBriefing();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(appTutorialProvider.notifier)
            .maybeStartForFirstVisit(TutorialModule.copilot);
      }
    });
  }

  @override
  void dispose() {
    _speech.stop();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    _briefingNotifier.dispose();
    super.dispose();
  }

  String _activeUserScope() {
    final fromAuth = ref.read(authProvider).valueOrNull?.user?.id.trim();
    if (fromAuth != null && fromAuth.isNotEmpty) return fromAuth;
    final fromStore = OfflineStore.ownerUserId?.trim();
    if (fromStore != null && fromStore.isNotEmpty) return fromStore;
    return 'anon';
  }

  Future<File?> _threadsFile() async {
    if (kIsWeb) return null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final userId = _activeUserScope().replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      return File('${dir.path}/copilot_threads_$userId.json');
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadThreads() async {
    final file = await _threadsFile();
    if (file == null || !await file.exists()) return;
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is List && decoded.isNotEmpty) {
        final loaded = decoded
            .whereType<Map>()
            .map((e) => OrbitThread.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (loaded.isNotEmpty && mounted) {
          setState(() {
            _threads = loaded;
            _activeThreadId = loaded.first.id;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _saveThreads() async {
    final file = await _threadsFile();
    if (file == null) return;
    try {
      final trimmed = _threads.take(_maxThreads).map((t) {
        final msgs = t.messages.length > _maxMessagesPerThread
            ? t.messages.sublist(t.messages.length - _maxMessagesPerThread)
            : t.messages;
        return t.copyWith(messages: msgs).toJson();
      }).toList();
      await file.writeAsString(jsonEncode(trimmed));
    } catch (_) {}
  }

  void _updateActiveMessages(
    List<CopilotMessage> nextMessages, {
    String? newTitle,
  }) {
    final idx = _threads.indexWhere((t) => t.id == _activeThreadId);
    if (idx < 0) return;
    final current = _threads[idx];
    final updated = current.copyWith(
      title: newTitle ?? current.title,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      messages: nextMessages,
    );
    final nextList = List<OrbitThread>.from(_threads);
    nextList[idx] = updated;
    nextList.sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    setState(() => _threads = nextList);
    _saveThreads();
  }

  void _createNewThread() {
    HapticFeedback.selectionClick();
    final t = OrbitThread(
      id: 'thr_${DateTime.now().microsecondsSinceEpoch}',
      title: 'New Chat',
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    setState(() {
      _threads = [t, ..._threads].take(_maxThreads).toList();
      _activeThreadId = t.id;
    });
    _saveThreads();
  }

  void _deleteThread(String id) {
    HapticFeedback.selectionClick();
    if (_threads.length <= 1) {
      _updateActiveMessages(const [], newTitle: 'New Chat');
      return;
    }
    final next = _threads.where((t) => t.id != id).toList();
    setState(() {
      _threads = next;
      if (_activeThreadId == id) _activeThreadId = next.first.id;
    });
    _saveThreads();
  }

  Future<void> _loadBriefing() async {
    _briefingNotifier.value = _BriefingLiveState(
      briefing: _briefingNotifier.value.briefing ?? _cachedBriefing,
      loading: true,
      error: null,
    );
    try {
      final b = await _api.getBriefing();
      _cachedBriefing = b;
      if (!mounted) return;
      _briefingNotifier.value = _BriefingLiveState(
        briefing: b,
        loading: false,
        error: null,
      );
    } catch (_) {
      if (!mounted) return;
      _briefingNotifier.value = _BriefingLiveState(
        briefing: _briefingNotifier.value.briefing ?? _cachedBriefing,
        loading: false,
        error: 'Could not load your daily summary right now. Please try again.',
      );
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _toggleVoice() async {
    HapticFeedback.selectionClick();
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    try {
      final available = await _speech.initialize(
        onStatus: (s) {
          if ((s == 'done' || s == 'notListening') && mounted) {
            setState(() => _listening = false);
          }
        },
        onError: (e) {
          if (mounted) {
            setState(() => _listening = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Voice input error: ${e.errorMsg}')),
            );
          }
        },
      );
      if (!available) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Speech recognition unavailable or microphone permission denied.'),
            ),
          );
        }
        return;
      }
      if (mounted) setState(() => _listening = true);
      final baseText = _inputCtrl.text.trim();
      await _speech.listen(
        localeId: _voiceLocale,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
        onResult: (res) {
          if (!mounted) return;
          final words = res.recognizedWords.trim();
          final merged = baseText.isEmpty ? words : '$baseText $words';
          _inputCtrl.text = merged;
          _inputCtrl.selection =
              TextSelection.fromPosition(TextPosition(offset: merged.length));
          // Insert into input for review instead of auto-sending blindly
          if (res.finalResult) {
            setState(() => _listening = false);
          }
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() => _listening = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not start voice input right now. Please try again.'),
          ),
        );
      }
    }
  }

  Future<void> _send(String rawPrompt) async {
    final prompt = rawPrompt.trim();
    if (prompt.isEmpty || _sending) return;
    _inputCtrl.clear();
    if (_listening) {
      await _speech.stop();
      _listening = false;
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final userMsg = CopilotMessage(
      id: 'u_$nowMs',
      role: 'user',
      content: prompt,
      createdAtMs: nowMs,
    );

    final nextTitle = (_activeThread.messages.isEmpty ||
            _activeThread.title == 'New Chat')
        ? (prompt.length > 34 ? '${prompt.substring(0, 34)}…' : prompt)
        : null;

    _updateActiveMessages([..._messages, userMsg], newTitle: nextTitle);
    setState(() => _sending = true);
    _scrollToBottom();

    // 1. Try zero-API local parser first for structured EN/BN commands
    final localHit = LocalCommandParser.parse(prompt);
    if (localHit != null) {
      final hasFocusStart =
          localHit.actions.any((a) => a.type == 'start_focus');
      final botMsgId = 'a_${DateTime.now().millisecondsSinceEpoch}';
      final botMsg = CopilotMessage(
        id: botMsgId,
        role: 'assistant',
        content: hasFocusStart
            ? 'Starting your focus session right now — the floating mini-bar is active!'
            : localHit.reply,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
        generatedBy: 'local',
        actions: localHit.actions
            .map((a) => CopilotActionItem(action: a))
            .toList(),
      );
      _updateActiveMessages([..._messages, botMsg]);
      setState(() => _sending = false);
      _scrollToBottom();
      // Auto-execute start_focus immediately without requiring a second tap
      for (final a in localHit.actions) {
        if (a.type == 'start_focus') {
          await _approveAction(botMsgId, a);
          break;
        }
      }
      return;
    }

    // 2. Cloud LLM (/api/copilot/chat) — send the LATEST 8 messages (bug fixed!)
    final historySource = _messages;
    final recentSlice = historySource.length > 8
        ? historySource.sublist(historySource.length - 8)
        : historySource;
    final historyPayload = recentSlice
        .map((m) => {'role': m.role, 'content': m.content})
        .toList();

    try {
      final res = await _api.chat(
        message: prompt,
        history: historyPayload,
        pageContext: _scope == 'Auto' ? 'Copilot Studio' : '$_scope Workspace',
      );
      final botMsg = CopilotMessage(
        id: 'a_${DateTime.now().millisecondsSinceEpoch}',
        role: 'assistant',
        content: res.reply,
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
        generatedBy: res.generatedBy,
        actions:
            res.actions.map((a) => CopilotActionItem(action: a)).toList(),
      );
      _updateActiveMessages([..._messages, botMsg]);
    } catch (_) {
      final errMsg = CopilotMessage(
        id: 'a_${DateTime.now().millisecondsSinceEpoch}',
        role: 'assistant',
        content: 'Could not complete that right now. Please try again.',
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
        generatedBy: 'deterministic',
      );
      _updateActiveMessages([..._messages, errMsg]);
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToBottom();
    }
  }

  void _patchActionStatus(
    String msgId,
    String actionId,
    CopilotActionItem Function(CopilotActionItem) updater,
  ) {
    final next = _messages.map((m) {
      if (m.id != msgId) return m;
      return m.copyWith(
        actions: m.actions
            .map((a) => a.action.id == actionId ? updater(a) : a)
            .toList(),
      );
    }).toList();
    _updateActiveMessages(next);
  }

  Future<void> _approveAction(String msgId, CopilotAction editedAction) async {
    HapticFeedback.selectionClick();
    _patchActionStatus(
      msgId,
      editedAction.id,
      (a) => a.copyWith(status: CopilotActionStatus.executing),
    );

    if (editedAction.type == 'start_focus') {
      final mins = (editedAction.payload['minutes'] as num?)?.toInt() ?? 25;
      final label = editedAction.payload['label']?.toString() ?? 'Focus Session';
      final modeStr = editedAction.payload['mode']?.toString() ?? 'pomodoro';
      final notifier = ref.read(focusEngineProvider.notifier);
      notifier.setMode(
        modeStr == 'stopwatch' ? FocusMode.stopwatch : FocusMode.pomodoro,
      );
      notifier.setPlannedMinutes(mins.clamp(1, 180));
      notifier.startStudyFocus(
        title: label,
        minutes: mins.clamp(1, 180),
        mode: modeStr == 'stopwatch' ? FocusMode.stopwatch : FocusMode.pomodoro,
      );
      _patchActionStatus(
        msgId,
        editedAction.id,
        (a) => a.copyWith(
          status: CopilotActionStatus.executed,
          resultRoute: '/focus',
        ),
      );
      if (mounted) context.go('/focus');
      return;
    }

    try {
      final res = await _api.executeAction(editedAction);
      _patchActionStatus(
        msgId,
        editedAction.id,
        (a) => a.copyWith(
          status: CopilotActionStatus.executed,
          resultRoute: res.route,
        ),
      );
      // Full cross-domain provider + OfflineStore read cache invalidation
      await _invalidateDomainCaches(editedAction.type);
      _loadBriefing();
    } catch (_) {
      _patchActionStatus(
        msgId,
        editedAction.id,
        (a) => a.copyWith(
          status: CopilotActionStatus.error,
          errorMessage: 'Could not save this item right now. Please try again.',
        ),
      );
    }
  }

  Future<void> _invalidateDomainCaches(String actionType) async {
    switch (actionType) {
      case 'create_task':
        await OfflineStore.invalidateDomainReadCache('planner');
        ref.invalidate(tasksProvider);
        ref.invalidate(plannerListsProvider);
      case 'log_expense':
      case 'log_income':
        await OfflineStore.invalidateDomainReadCache('finance');
        ref.invalidate(financeBootstrapProvider);
        ref.invalidate(accountsProvider);
        ref.invalidate(ledgerProvider);
        ref.invalidate(financeAnalyticsProvider);
      case 'create_note':
        await OfflineStore.invalidateDomainReadCache('mind');
        ref.invalidate(mindNotesProvider);
        ref.invalidate(mindTreeNotesProvider);
      case 'create_flashcard':
        await OfflineStore.invalidateDomainReadCache('mind');
        ref.invalidate(mindFlashcardsProvider);
    }
  }

  void _showBriefingSheet(BuildContext context) {
    final c = FinanceColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: c.isDark ? const Color(0xFF0C101C) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        builder: (sheetCtx, scrollCtrl) => SingleChildScrollView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(18),
          child: ValueListenableBuilder<_BriefingLiveState>(
            valueListenable: _briefingNotifier,
            builder: (_, state, __) => OrbitBriefingPanel(
              briefing: state.briefing,
              loading: state.loading,
              error: state.error,
              onRefresh: _loadBriefing,
              onClose: () => Navigator.of(sheetCtx).pop(),
            ),
          ),
        ),
      ),
    );
  }

  void _showThreadsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => SizedBox(
        height: MediaQuery.sizeOf(sheetCtx).height * 0.75,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: OrbitThreadsSidebar(
            threads: _threads,
            activeThreadId: _activeThreadId,
            onNewChat: () {
              _createNewThread();
              Navigator.of(sheetCtx).pop();
            },
            onSelectThread: (id) {
              setState(() => _activeThreadId = id);
              Navigator.of(sheetCtx).pop();
            },
            onDeleteThread: _deleteThread,
            onClose: () => Navigator.of(sheetCtx).pop(),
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

    final suggestions = [
      'Spent 120 BDT on snacks and remind me tomorrow to finish assignment',
      'Give me my daily priorities and upcoming bills',
      'Start a 25 minute focus session for studying',
      'আজকের সামারি দাও',
    ];

    final chatWorkspace = Column(
      children: [
        // Top Header
        SafeArea(
          bottom: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.separator)),
            ),
            child: Row(
              key: TutorialTargets.copilotHeader,
              children: [
                if (!tablet)
                  IconButton(
                    tooltip: 'Back to Home',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => context.go('/home'),
                    icon: Icon(LucideIcons.arrowLeft, size: 18, color: c.textPrimary),
                  ),
                IconButton(
                  tooltip: 'Conversations',
                  visualDensity: VisualDensity.compact,
                  onPressed: wide
                      ? () => setState(() => _showThreadsRail = !_showThreadsRail)
                      : () => _showThreadsSheet(context),
                  icon: Icon(
                    LucideIcons.panelLeft,
                    size: 18,
                    color: _showThreadsRail && wide ? c.indigo : c.textSecondary,
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        c.indigo.withValues(alpha: 0.25),
                        c.sky.withValues(alpha: 0.18),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.indigo.withValues(alpha: 0.35)),
                  ),
                  child: Icon(LucideIcons.sparkles, size: 16, color: c.indigo),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Orbit AI',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FinanceTypography.display(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        'Type or speak naturally in EN / বাংলা',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: c.textTertiary),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Guide',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => showModuleTutorialSheet(
                    context,
                    ref,
                    preferredModule: TutorialModule.copilot,
                  ),
                  icon: Icon(LucideIcons.circleHelp, size: 17, color: c.textSecondary),
                ),
                IconButton(
                  tooltip: 'New chat',
                  visualDensity: VisualDensity.compact,
                  onPressed: _createNewThread,
                  icon: Icon(LucideIcons.squarePen, size: 17, color: c.textSecondary),
                ),
                TdPressable(
                  onTap: wide
                      ? () => setState(() => _showBriefingRail = !_showBriefingRail)
                      : () => _showBriefingSheet(context),
                  child: Container(
                    margin: const EdgeInsets.only(left: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: (wide && _showBriefingRail)
                          ? c.indigo.withValues(alpha: 0.16)
                          : c.bgSecondary,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: (wide && _showBriefingRail)
                            ? c.indigo.withValues(alpha: 0.4)
                            : c.borderButton,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.layoutPanelLeft,
                          size: 13.5,
                          color: (wide && _showBriefingRail)
                              ? c.indigo
                              : c.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Summary',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: (wide && _showBriefingRail)
                                ? c.indigo
                                : c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Chat Body
        Expanded(
          child: _messages.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  c.indigo.withValues(alpha: 0.24),
                                  c.sky.withValues(alpha: 0.18),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: c.indigo.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Icon(
                              LucideIcons.sparkles,
                              size: 24,
                              color: c.indigo,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'How can Orbit help today?',
                            textAlign: TextAlign.center,
                            style: FinanceTypography.display(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Enter natural commands across Planner, Finance, Mind, and Focus. Every action waits for your approval.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: c.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final s in suggestions)
                                TdPressable(
                                  onTap: () => _send(s),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.isDark
                                          ? const Color(0xFF101626)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: c.borderButton),
                                    ),
                                    child: Text(
                                      s,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                  ),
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
                  primary: false,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  itemCount: _messages.length + (_sending ? 1 : 0),
                  itemBuilder: (_, idx) {
                    if (_sending && idx == _messages.length) {
                      return const Padding(
                        padding: EdgeInsets.only(top: 8, bottom: 12),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: OrbitAgentThinking(),
                        ),
                      );
                    }
                    final msg = _messages[idx];
                    final isUser = msg.role == 'user';
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 780),
                        child: Align(
                          alignment: isUser
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(13),
                            constraints: BoxConstraints(
                              maxWidth: isUser ? 520 : 720,
                            ),
                            decoration: BoxDecoration(
                              color: isUser
                                  ? c.indigo.withValues(alpha: 0.18)
                                  : (c.isDark
                                      ? const Color(0xFF101522)
                                      : Colors.white),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isUser
                                    ? c.indigo.withValues(alpha: 0.35)
                                    : c.borderButton,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (!isUser && msg.generatedBy != null) ...[
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 6),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: msg.generatedBy == 'ai'
                                          ? c.indigoSoft
                                          : c.bgSecondary,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      msg.generatedBy == 'ai'
                                          ? 'AI'
                                          : (msg.generatedBy == 'local'
                                              ? 'Instant'
                                              : 'Assistant'),
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: msg.generatedBy == 'ai'
                                            ? c.indigo
                                            : c.textTertiary,
                                      ),
                                    ),
                                  ),
                                ],
                                SelectableText(
                                  msg.content,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    height: 1.45,
                                    color: c.textPrimary,
                                  ),
                                ),
                                for (final a in msg.actions)
                                  OrbitActionCard(
                                    key: ValueKey('${msg.id}_${a.action.id}'),
                                    item: a,
                                    onApprove: (edited) =>
                                        _approveAction(msg.id, edited),
                                    onDismiss: () => _patchActionStatus(
                                      msg.id,
                                      a.action.id,
                                      (it) => it.copyWith(
                                        status: CopilotActionStatus.dismissed,
                                      ),
                                    ),
                                    onOpenRoute: (route) => context.go(route),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),

        // Modern Elevated Prompt Composer
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: OrbitPromptComposer(
              key: TutorialTargets.copilotComposer,
              controller: _inputCtrl,
              sending: _sending,
              listening: _listening,
              scope: _scope,
              voiceLocale: _voiceLocale,
              onScopeChanged: (s) => setState(() => _scope = s),
              onVoiceLocaleToggle: () {
                setState(() {
                  _voiceLocale = _voiceLocale == 'en_US' ? 'bn_BD' : 'en_US';
                });
              },
              onToggleMic: _toggleVoice,
              onSubmit: () => _send(_inputCtrl.text),
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: c.canvasBg,
      body: tablet
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (wide && _showThreadsRail)
                  SizedBox(
                    width: 228,
                    child: OrbitThreadsSidebar(
                      threads: _threads,
                      activeThreadId: _activeThreadId,
                      onNewChat: _createNewThread,
                      onSelectThread: (id) =>
                          setState(() => _activeThreadId = id),
                      onDeleteThread: _deleteThread,
                    ),
                  ),
                Expanded(child: chatWorkspace),
                if (wide && _showBriefingRail)
                  Container(
                    width: 288,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      color: c.isDark ? const Color(0xFF0B0E17) : Colors.white,
                      border: Border(left: BorderSide(color: c.separator)),
                    ),
                    child: SafeArea(
                      left: false,
                      child: SingleChildScrollView(
                        primary: false,
                        padding: const EdgeInsets.all(16),
                        child: ValueListenableBuilder<_BriefingLiveState>(
                          valueListenable: _briefingNotifier,
                          builder: (_, state, __) => OrbitBriefingPanel(
                            briefing: state.briefing,
                            loading: state.loading,
                            error: state.error,
                            onRefresh: _loadBriefing,
                            onClose: () =>
                                setState(() => _showBriefingRail = false),
                          ),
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
