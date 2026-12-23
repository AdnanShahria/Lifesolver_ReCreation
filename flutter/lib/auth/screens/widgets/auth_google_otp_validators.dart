part of '../auth_widgets.dart';

class GoogleAuthButton extends StatefulWidget {
  const GoogleAuthButton({
    super.key,
    required this.isLoading,
    required this.onPressed,
    this.label = 'Continue with Google',
  });

  final bool isLoading;
  final VoidCallback? onPressed;
  final String label;

  @override
  State<GoogleAuthButton> createState() => _GoogleAuthButtonState();
}

class _GoogleAuthButtonState extends State<GoogleAuthButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.isLoading;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled ? widget.onPressed : null,
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: const Cubic(0.22, 1, 0.36, 1),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: double.infinity,
            height: 48,
            decoration: BoxDecoration(
              color: _pressed
                  ? const Color(0xFF26262C)
                  : const Color(0xFF1C1C20),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: _pressed
                    ? CyberNoirTheme.textMuted
                    : CyberNoirTheme.boardBorder,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 16,
                  right: 16,
                  height: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.white.withValues(alpha: 0.1),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                Center(
                  child: widget.isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: CyberNoirTheme.cyan400,
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CustomPaint(painter: _GoogleLogoPainter()),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              widget.label,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: CyberNoirTheme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Official 4-color Google "G" mark vector painter.
class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final strokeWidth = w * 0.21;
    final rect = Rect.fromCircle(
      center: center,
      radius: (w - strokeWidth) / 2,
    );

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    // Red top-left arc
    canvas.drawArc(rect, -2.35, 1.65, false, arcPaint(const Color(0xFFEA4335)));
    // Yellow left arc
    canvas.drawArc(rect, 2.35, 1.55, false, arcPaint(const Color(0xFFFBBC05)));
    // Green bottom arc
    canvas.drawArc(rect, 0.72, 1.63, false, arcPaint(const Color(0xFF34A853)));
    // Blue right arc + horizontal bar
    canvas.drawArc(rect, -0.05, 0.8, false, arcPaint(const Color(0xFF4285F4)));
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(w * 0.5, h * 0.41, w * 0.46, strokeWidth * 0.92),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Live 4-segment Password Strength Meter ported from BoardUI `Meter`.
class BoardPasswordStrengthMeter extends StatelessWidget {
  const BoardPasswordStrengthMeter({
    super.key,
    required this.password,
  });

  final String password;

  @override
  Widget build(BuildContext context) {
    if (password.isEmpty) return const SizedBox.shrink();

    int points = 0;
    final hasMinLength = password.length >= 8;
    if (hasMinLength) points++;
    if (password.length >= 12) points++;
    if (RegExp(r'[a-z]').hasMatch(password) &&
        RegExp(r'[A-Z]').hasMatch(password)) {
      points++;
    }
    if (RegExp(r'\d').hasMatch(password)) points++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) points++;

    final int score;
    final String label;
    final Color color;
    if (!hasMinLength || points <= 1) {
      score = 1;
      label = 'Weak';
      color = CyberNoirTheme.roseRed;
    } else if (points == 2) {
      score = 2;
      label = 'Fair';
      color = CyberNoirTheme.amberOrange;
    } else if (points <= 4) {
      score = 3;
      label = 'Good';
      color = CyberNoirTheme.cyan400;
    } else {
      score = 4;
      label = 'Strong';
      color = CyberNoirTheme.emeraldGreen;
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: List.generate(4, (index) {
              final active = index < score;
              return Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 4,
                  margin: EdgeInsets.only(right: index < 3 ? 6 : 0),
                  decoration: BoxDecoration(
                    color: active ? color : CyberNoirTheme.boardBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Strength: $label',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: color,
                ),
              ),
              Text(
                hasMinLength ? '8+ chars ok' : '${password.length}/8 chars',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: hasMinLength
                      ? CyberNoirTheme.emeraldGreen
                      : CyberNoirTheme.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// BoardUI InputOTP-styled 6-box verification code input.
class BoardOtpInput extends StatefulWidget {
  const BoardOtpInput({
    super.key,
    required this.controller,
    this.enabled = true,
    this.validator,
    this.onCompleted,
  });

  final TextEditingController controller;
  final bool enabled;
  final FormFieldValidator<String>? validator;
  final VoidCallback? onCompleted;

  @override
  State<BoardOtpInput> createState() => _BoardOtpInputState();
}

class _BoardOtpInputState extends State<BoardOtpInput> {
  late final List<TextEditingController> _boxControllers;
  late final List<FocusNode> _focusNodes;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _boxControllers = List.generate(6, (_) => TextEditingController());
    _focusNodes = List.generate(
      6,
      (i) => FocusNode(
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.backspace &&
              _boxControllers[i].text.isEmpty &&
              i > 0) {
            _boxControllers[i - 1].clear();
            _syncParentController();
            _focusNodes[i - 1].requestFocus();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
      ),
    );
    for (final node in _focusNodes) {
      node.addListener(() {
        if (mounted) setState(() {});
      });
    }
    _applyFromParent();
    widget.controller.addListener(_applyFromParent);
  }

  void _applyFromParent() {
    if (_syncing) return;
    final digits = widget.controller.text.replaceAll(RegExp(r'\D'), '');
    for (int i = 0; i < 6; i++) {
      final char = i < digits.length ? digits[i] : '';
      if (_boxControllers[i].text != char) {
        _boxControllers[i].text = char;
      }
    }
  }

  void _syncParentController([FormFieldState<String>? fieldState]) {
    _syncing = true;
    final combined = _boxControllers.map((c) => c.text).join();
    widget.controller.value = TextEditingValue(
      text: combined,
      selection: TextSelection.collapsed(offset: combined.length),
    );
    fieldState?.didChange(combined);
    _syncing = false;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_applyFromParent);
    for (final c in _boxControllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      initialValue: widget.controller.text,
      validator: (val) => widget.validator?.call(widget.controller.text),
      builder: (fieldState) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: List.generate(6, (index) {
                final isFocused = _focusNodes[index].hasFocus;
                final hasDigit = _boxControllers[index].text.isNotEmpty;
                final borderColor = fieldState.hasError
                    ? CyberNoirTheme.roseRed
                    : (isFocused
                        ? CyberNoirTheme.cyan500
                        : (hasDigit
                            ? CyberNoirTheme.cyan500.withValues(alpha: 0.45)
                            : CyberNoirTheme.boardBorder));

                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: index < 5 ? 8 : 0),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      height: 52,
                      decoration: BoxDecoration(
                        color: isFocused
                            ? const Color(0xFF1E2228)
                            : CyberNoirTheme.boardInput,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: borderColor,
                          width: isFocused ? 1.8 : 1.0,
                        ),
                      ),
                      child: Center(
                        child: TextField(
                          controller: _boxControllers[index],
                          focusNode: _focusNodes[index],
                          enabled: widget.enabled,
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: CyberNoirTheme.textPrimary,
                          ),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            counterText: '',
                            contentPadding: EdgeInsets.zero,
                          ),
                          onChanged: (raw) {
                            final clean = raw.replaceAll(RegExp(r'\D'), '');
                            if (clean.length > 1) {
                              for (int i = 0; i < 6; i++) {
                                _boxControllers[i].text =
                                    i < clean.length ? clean[i] : '';
                              }
                              _syncParentController(fieldState);
                              final target =
                                  clean.length >= 6 ? 5 : clean.length;
                              _focusNodes[target].requestFocus();
                              if (clean.length >= 6) {
                                widget.onCompleted?.call();
                              }
                              return;
                            }

                            _syncParentController(fieldState);
                            if (clean.isNotEmpty && index < 5) {
                              _focusNodes[index + 1].requestFocus();
                            } else if (clean.isNotEmpty &&
                                index == 5 &&
                                widget.controller.text.length == 6) {
                              widget.onCompleted?.call();
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
            if (fieldState.hasError) ...[
              const SizedBox(height: 6),
              Text(
                fieldState.errorText!,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: CyberNoirTheme.roseRed,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Shared email and password validation helpers.
class AuthValidators {
  AuthValidators._();

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? email(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Enter your email address.';
    if (!_emailPattern.hasMatch(trimmed)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? otpCode(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Enter the 6-digit verification code.';
    if (trimmed.length != 6 || int.tryParse(trimmed) == null) {
      return 'Code must be 6 digits.';
    }
    return null;
  }
}

