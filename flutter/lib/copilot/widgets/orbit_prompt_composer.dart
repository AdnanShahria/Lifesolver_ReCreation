import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';

/// Elevated rounded-2xl glass Orbit AI prompt composer with animated focus glow,
/// Scope selector, EN/বাংলা voice locale toggle, pulsing Mic button,
/// and crisp upward arrow send button (`LucideIcons.arrowUp`).
class OrbitPromptComposer extends StatefulWidget {
  const OrbitPromptComposer({
    super.key,
    required this.controller,
    required this.sending,
    required this.listening,
    required this.scope,
    required this.voiceLocale,
    required this.onScopeChanged,
    required this.onVoiceLocaleToggle,
    required this.onToggleMic,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final bool sending;
  final bool listening;
  final String scope; // 'Auto' | 'Planner' | 'Finance' | 'Mind' | 'Focus'
  final String voiceLocale; // 'en_US' | 'bn_BD'
  final ValueChanged<String> onScopeChanged;
  final VoidCallback onVoiceLocaleToggle;
  final VoidCallback onToggleMic;
  final VoidCallback onSubmit;

  @override
  State<OrbitPromptComposer> createState() => _OrbitPromptComposerState();
}

class _OrbitPromptComposerState extends State<OrbitPromptComposer>
    with SingleTickerProviderStateMixin {
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;
  late final AnimationController _micPulseCtrl;

  static const _scopes = ['Auto', 'Planner', 'Finance', 'Mind', 'Focus'];

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
    widget.controller.addListener(_onTextChanged);
    _micPulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didUpdateWidget(covariant OrbitPromptComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
    if (widget.listening && !_micPulseCtrl.isAnimating) {
      _micPulseCtrl.repeat(reverse: true);
    } else if (!widget.listening && _micPulseCtrl.isAnimating) {
      _micPulseCtrl.stop();
      _micPulseCtrl.value = 0;
    }
  }

  void _onFocusChanged() {
    if (mounted) setState(() => _focused = _focusNode.hasFocus);
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    widget.controller.removeListener(_onTextChanged);
    _micPulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final hasText = widget.controller.text.trim().isNotEmpty;
    final canSend = hasText && !widget.sending;
    final isBn = widget.voiceLocale == 'bn_BD';

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: c.isDark ? const Color(0xFF101522) : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: widget.listening
                  ? c.rose.withValues(alpha: 0.72)
                  : _focused
                      ? c.indigo.withValues(alpha: 0.7)
                      : c.borderButton,
              width: (_focused || widget.listening) ? 1.4 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: widget.listening
                    ? c.rose.withValues(alpha: 0.22)
                    : _focused
                        ? c.indigo.withValues(alpha: c.isDark ? 0.28 : 0.14)
                        : Colors.black.withValues(alpha: c.isDark ? 0.35 : 0.08),
                blurRadius: _focused ? 24 : 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Text input
              Focus(
                onKeyEvent: (_, event) {
                  if (event is KeyDownEvent &&
                      event.logicalKey == LogicalKeyboardKey.enter &&
                      !HardwareKeyboard.instance.isShiftPressed) {
                    if (canSend) widget.onSubmit();
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focusNode,
                  minLines: 1,
                  maxLines: 5,
                  textInputAction: TextInputAction.newline,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.4,
                    color: c.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: widget.listening
                        ? (isBn ? 'শুনছি... কথা বলুন' : 'Listening... speak now')
                        : 'Ask Orbit AI anything or give a command...',
                    hintStyle: TextStyle(
                      fontSize: 14,
                      color: widget.listening ? c.rose : c.textTertiary,
                    ),
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Bottom integrated toolbar
              Row(
                children: [
                  // Scope selector pill
                  PopupMenuButton<String>(
                    tooltip: 'AI Context Scope',
                    color: c.isDark ? const Color(0xFF141B2D) : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: c.borderButton),
                    ),
                    onSelected: widget.onScopeChanged,
                    itemBuilder: (_) => [
                      for (final s in _scopes)
                        PopupMenuItem(
                          value: s,
                          child: Row(
                            children: [
                              Icon(
                                s == widget.scope
                                    ? LucideIcons.check
                                    : LucideIcons.sparkles,
                                size: 13,
                                color: s == widget.scope
                                    ? c.indigo
                                    : c.textTertiary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                s,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: s == widget.scope
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                    child: Container(
                      height: 30,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: c.indigo.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: c.indigo.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.sparkles, size: 12, color: c.indigo),
                          const SizedBox(width: 5),
                          Text(
                            widget.scope,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: c.indigo,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            LucideIcons.chevronDown,
                            size: 12,
                            color: c.indigo,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),

                  // Voice Locale Toggle (EN / বাংলা)
                  TdPressable(
                    onTap: widget.onVoiceLocaleToggle,
                    child: Container(
                      height: 30,
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      decoration: BoxDecoration(
                        color: c.bgSecondary,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: c.borderButton),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.globe,
                            size: 11.5,
                            color: c.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isBn ? 'বাংলা' : 'EN',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const Spacer(),

                  // Pulsing Voice Mic Button
                  AnimatedBuilder(
                    animation: _micPulseCtrl,
                    builder: (_, __) {
                      final pulse = widget.listening ? _micPulseCtrl.value : 0.0;
                      return TdPressable(
                        onTap: widget.onToggleMic,
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: widget.listening
                                ? c.rose.withValues(alpha: 0.22 + 0.16 * pulse)
                                : c.bgSecondary,
                            border: Border.all(
                              color: widget.listening
                                  ? c.rose
                                  : c.borderButton,
                            ),
                          ),
                          child: Icon(
                            widget.listening
                                ? LucideIcons.micOff
                                : LucideIcons.mic,
                            size: 16,
                            color: widget.listening ? c.rose : c.textSecondary,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 8),

                  // Crisp Upward-Arrow Send Button
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 160),
                    opacity: (canSend || widget.sending) ? 1.0 : 0.42,
                    child: TdPressable(
                      onTap: canSend ? widget.onSubmit : null,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: canSend
                                ? [c.indigo, c.sky]
                                : [c.bgTertiary, c.bgTertiary],
                          ),
                          boxShadow: canSend
                              ? [
                                  BoxShadow(
                                    color: c.indigo.withValues(alpha: 0.4),
                                    blurRadius: 12,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : null,
                        ),
                        child: Center(
                          child: widget.sending
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Icon(
                                  LucideIcons.arrowUp,
                                  size: 18,
                                  color: canSend
                                      ? Colors.white
                                      : c.textTertiary,
                                ),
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
    );
  }
}
