import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/copilot_models.dart';

class OrbitThread {
  const OrbitThread({
    required this.id,
    required this.title,
    required this.updatedAtMs,
    this.messages = const [],
  });

  final String id;
  final String title;
  final int updatedAtMs;
  final List<CopilotMessage> messages;

  OrbitThread copyWith({
    String? title,
    int? updatedAtMs,
    List<CopilotMessage>? messages,
  }) {
    return OrbitThread(
      id: id,
      title: title ?? this.title,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      messages: messages ?? this.messages,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'updatedAtMs': updatedAtMs,
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory OrbitThread.fromJson(Map<String, dynamic> json) {
    final rawMsgs = json['messages'] as List<dynamic>? ?? const [];
    return OrbitThread(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'New Chat',
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
      messages: rawMsgs
          .whereType<Map>()
          .map((e) => CopilotMessage.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

/// Multi-thread conversation sidebar matching Web `CopilotPage.tsx`.
class OrbitThreadsSidebar extends StatelessWidget {
  const OrbitThreadsSidebar({
    super.key,
    required this.threads,
    required this.activeThreadId,
    required this.onNewChat,
    required this.onSelectThread,
    required this.onDeleteThread,
    this.onClose,
  });

  final List<OrbitThread> threads;
  final String activeThreadId;
  final VoidCallback onNewChat;
  final ValueChanged<String> onSelectThread;
  final ValueChanged<String> onDeleteThread;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: c.isDark ? const Color(0xFF0A0E18) : const Color(0xFFF8FAFC),
        border: Border(right: BorderSide(color: c.separator)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'CONVERSATIONS',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.85,
                        color: c.textTertiary,
                      ),
                    ),
                  ),
                  if (onClose != null)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: onClose,
                      icon: Icon(LucideIcons.x, size: 15, color: c.textSecondary),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: TdPressable(
                onTap: onNewChat,
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: c.indigo.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: c.indigo.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(LucideIcons.plus, size: 15, color: c.indigo),
                      const SizedBox(width: 6),
                      Text(
                        'New Chat',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.indigo,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                primary: false,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                itemCount: threads.length,
                itemBuilder: (_, idx) {
                  final t = threads[idx];
                  final isActive = t.id == activeThreadId;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Material(
                      color: isActive
                          ? c.indigo.withValues(alpha: 0.14)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => onSelectThread(t.id),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.messageSquare,
                                size: 13.5,
                                color: isActive ? c.indigo : c.textTertiary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  t.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: isActive
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: isActive
                                        ? c.textPrimary
                                        : c.textSecondary,
                                  ),
                                ),
                              ),
                              if (threads.length > 1)
                                IconButton(
                                  tooltip: 'Delete thread',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => onDeleteThread(t.id),
                                  icon: Icon(
                                    LucideIcons.trash2,
                                    size: 13,
                                    color: c.textTertiary,
                                  ),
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
          ],
        ),
      ),
    );
  }
}
