part of '../mcq_vault_view.dart';

class _McqQuizModal extends ConsumerStatefulWidget {
  const _McqQuizModal({required this.questions});

  final List<McqItem> questions;

  @override
  ConsumerState<_McqQuizModal> createState() => _McqQuizModalState();
}

class _McqQuizModalState extends ConsumerState<_McqQuizModal> {
  int _idx = 0;
  int _correct = 0;
  int? _picked;
  bool _finished = false;

  Future<void> _pick(int optionIdx) async {
    if (_picked != null) return;
    final q = widget.questions[_idx];
    final isRight = optionIdx == q.correctIndex;
    setState(() {
      _picked = optionIdx;
      if (isRight) _correct++;
    });
    try {
      await ref.read(mindMcqsProvider.notifier).attemptMcq(q.id, optionIdx);
    } catch (_) {}
  }

  void _next() {
    if (_idx + 1 >= widget.questions.length) {
      setState(() => _finished = true);
    } else {
      setState(() {
        _idx++;
        _picked = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final total = widget.questions.length;

    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.bgPrimary,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.borderButton),
      ),
      child: _finished
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.trophy, size: 40, color: c.amber),
                const SizedBox(height: 10),
                Text(
                  'Quiz Complete!',
                  style: FinanceTypography.display(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$_correct / $total correct (${((_correct / total) * 100).round()}%)',
                  style: FinanceTypography.mono(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.emerald,
                  ),
                ),
                const SizedBox(height: 18),
                ObsidianInteractiveButton(
                  label: 'Done',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            )
          : Builder(
              builder: (_) {
                final q = widget.questions[_idx];
                final safeCorrect = q.options.isEmpty
                    ? -1
                    : q.correctIndex.clamp(0, q.options.length - 1);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Question ${_idx + 1} / $total',
                          style: FinanceTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c.accent,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Icon(LucideIcons.x, size: 18, color: c.textSecondary),
                        ),
                      ],
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (_idx + 1) / total,
                        minHeight: 5,
                        backgroundColor: c.bgTertiary,
                        valueColor: AlwaysStoppedAnimation<Color>(c.accent),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      q.question,
                      style: FinanceTypography.display(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (var i = 0; i < q.options.length; i++)
                      Builder(
                        builder: (_) {
                          final revealed = _picked != null;
                          final isRight = i == safeCorrect;
                          final isPicked = i == _picked;
                          Color bg = c.bgSecondary;
                          Color border = c.borderButton;
                          Color fg = c.textPrimary;
                          if (revealed) {
                            if (isRight) {
                              bg = c.emeraldSoft;
                              border = c.emerald;
                              fg = c.emerald;
                            } else if (isPicked) {
                              bg = c.roseSoft;
                              border = c.rose;
                              fg = c.rose;
                            }
                          }
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: TdPressable(
                              onTap: () => _pick(i),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: bg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: border),
                                ),
                                child: Text(
                                  '${String.fromCharCode(65 + i)}. ${q.options[i]}',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: fg,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    if (_picked != null && q.explanation.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: c.emeraldSoft.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          q.explanation.trim(),
                          style: TextStyle(fontSize: 12.5, color: c.textPrimary),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    ObsidianInteractiveButton(
                      label: _idx + 1 >= total ? 'Finish Quiz' : 'Next Question',
                      icon: LucideIcons.arrowRight,
                      onPressed: _picked == null ? () {} : _next,
                    ),
                  ],
                );
              },
            ),
    );
  }
}

