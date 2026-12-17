import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';

/// BoardUI Default Dark + Aceternity Cyan Spotlight scaffold & AuthCard shell.
class AuthBackdropScaffold extends StatelessWidget {
  const AuthBackdropScaffold({
    super.key,
    required this.child,
    this.topBar,
    this.footer,
  });

  final Widget child;
  final Widget? topBar;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: CyberNoirTheme.boardBgFull,
      body: Stack(
        children: [
          // Top Aceternity radial cyan spotlight
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.78),
                    radius: 1.05,
                    colors: [
                      CyberNoirTheme.cyan500.withValues(alpha: 0.16),
                      CyberNoirTheme.logoCyan.withValues(alpha: 0.04),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                if (topBar != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: topBar!,
                    ),
                  ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 20,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _AuthCardContainer(
                              reduceMotion: reduceMotion,
                              child: child,
                            ),
                            if (footer != null) ...[
                              const SizedBox(height: 16),
                              footer!,
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthCardContainer extends StatelessWidget {
  const _AuthCardContainer({
    required this.child,
    required this.reduceMotion,
  });

  final Widget child;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: CyberNoirTheme.boardCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: CyberNoirTheme.boardSeparator),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.48),
            blurRadius: 36,
            offset: const Offset(0, 18),
          ),
          BoxShadow(
            color: CyberNoirTheme.cyan500.withValues(alpha: 0.05),
            blurRadius: 40,
            spreadRadius: -8,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            // Top 1px cyan specular hairline
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      CyberNoirTheme.cyan400.withValues(alpha: 0.55),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
              child: child,
            ),
          ],
        ),
      ),
    );

    if (reduceMotion) return card;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 240),
      curve: const Cubic(0.22, 1, 0.36, 1),
      builder: (context, t, childWidget) {
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 0.97 + 0.03 * t,
            child: childWidget,
          ),
        );
      },
      child: card,
    );
  }
}

/// Horizontal BoardUI Auth header row:
/// [48px cyan-rimmed icon/logo badge] [Title (Line 1) / Subtitle (Line 2)]
class AuthHeader extends StatelessWidget {
  const AuthHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon = LucideIcons.lock,
    this.useOfficialLogo = false,
    this.accentColor = CyberNoirTheme.cyan400,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool useOfficialLogo;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final Widget badge;
    if (useOfficialLogo) {
      badge = Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFF030712),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: CyberNoirTheme.cyan400.withValues(alpha: 0.38),
          ),
          boxShadow: [
            BoxShadow(
              color: CyberNoirTheme.logoCyan.withValues(alpha: 0.25),
              blurRadius: 16,
              spreadRadius: -2,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: Image.asset(
            'assets/images/logo.png',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Icon(
              icon,
              size: 22,
              color: accentColor,
            ),
          ),
        ),
      );
    } else {
      badge = Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: accentColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accentColor.withValues(alpha: 0.32)),
          boxShadow: [
            BoxShadow(
              color: accentColor.withValues(alpha: 0.18),
              blurRadius: 14,
              spreadRadius: -4,
            ),
          ],
        ),
        child: Icon(icon, size: 22, color: accentColor),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        badge,
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: CyberNoirTheme.textPrimary,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: CyberNoirTheme.textSecondary,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// BoardUI Primary Pill CTA Button ported 1:1 from `button.tsx` + `boardui.css`.
class BoardPrimaryButton extends StatefulWidget {
  const BoardPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.trailingIcon = LucideIcons.arrowRight,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? trailingIcon;

  @override
  State<BoardPrimaryButton> createState() => _BoardPrimaryButtonState();
}

class _BoardPrimaryButtonState extends State<BoardPrimaryButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.isLoading;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: enabled
            ? (_) {
                HapticFeedback.lightImpact();
                setState(() => _pressed = true);
              }
            : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled ? widget.onPressed : null,
        child: AnimatedScale(
          scale: _pressed ? 0.965 : 1.0,
          duration: const Duration(milliseconds: 120),
          curve: const Cubic(0.22, 1, 0.36, 1),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 50,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: !enabled
                    ? const [Color(0xFF27272A), Color(0xFF1F1F23)]
                    : (_pressed
                        ? const [CyberNoirTheme.cyan600, CyberNoirTheme.cyan700]
                        : const [
                            CyberNoirTheme.cyan500,
                            CyberNoirTheme.cyan600,
                          ]),
              ),
              border: Border.all(
                color: enabled
                    ? Colors.white.withValues(alpha: 0.22)
                    : CyberNoirTheme.boardSeparator,
              ),
              boxShadow: enabled
                  ? [
                      BoxShadow(
                        color: CyberNoirTheme.cyan600.withValues(alpha: 0.44),
                        blurRadius: 18,
                        spreadRadius: -4,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              children: [
                if (enabled)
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
                            Colors.white.withValues(alpha: 0.35),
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
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.label,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: enabled
                                    ? Colors.white
                                    : CyberNoirTheme.textMuted,
                              ),
                            ),
                            if (widget.trailingIcon != null) ...[
                              const SizedBox(width: 8),
                              Icon(
                                widget.trailingIcon,
                                size: 17,
                                color: enabled
                                    ? Colors.white
                                    : CyberNoirTheme.textMuted,
                              ),
                            ],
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

/// BoardUI Input Field ported from `input.tsx` (`rounded-2lg`, filled surface,
/// 150ms cyan focus ring, leading icon focus tint, clean top label).
class BoardInputField extends StatefulWidget {
  const BoardInputField({
    super.key,
    required this.controller,
    required this.label,
    this.labelTrailing,
    this.hintText,
    this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.enabled = true,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.validator,
    this.onFieldSubmitted,
    this.onChanged,
    this.helperWidget,
  });

  final TextEditingController controller;
  final String label;
  final Widget? labelTrailing;
  final String? hintText;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final bool obscureText;
  final bool enabled;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onFieldSubmitted;
  final ValueChanged<String>? onChanged;
  final Widget? helperWidget;

  @override
  State<BoardInputField> createState() => _BoardInputFieldState();
}

class _BoardInputFieldState extends State<BoardInputField> {
  final FocusNode _focusNode = FocusNode();
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
  }

  void _handleFocusChange() {
    if (mounted) {
      setState(() => _isFocused = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      initialValue: widget.controller.text,
      validator: (val) => widget.validator?.call(widget.controller.text),
      builder: (fieldState) {
        final hasError = fieldState.hasError;
        final borderColor = hasError
            ? CyberNoirTheme.roseRed
            : (_isFocused
                ? CyberNoirTheme.cyan500
                : CyberNoirTheme.boardBorder.withValues(alpha: 0.7));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.label,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: CyberNoirTheme.textPrimary,
                  ),
                ),
                if (widget.labelTrailing != null) widget.labelTrailing!,
              ],
            ),
            const SizedBox(height: 6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              constraints: const BoxConstraints(minHeight: 48),
              decoration: BoxDecoration(
                color: !widget.enabled
                    ? CyberNoirTheme.boardInput.withValues(alpha: 0.5)
                    : (_isFocused
                        ? const Color(0xFF1E2228)
                        : CyberNoirTheme.boardInput),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: borderColor,
                  width: _isFocused || hasError ? 1.6 : 1.0,
                ),
                boxShadow: _isFocused && !hasError
                    ? [
                        BoxShadow(
                          color: CyberNoirTheme.cyan500.withValues(alpha: 0.18),
                          blurRadius: 12,
                          spreadRadius: 0,
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  if (widget.prefixIcon != null) ...[
                    const SizedBox(width: 12),
                    Icon(
                      widget.prefixIcon,
                      size: 18,
                      color: hasError
                          ? CyberNoirTheme.roseRed
                          : (_isFocused
                              ? CyberNoirTheme.cyan400
                              : CyberNoirTheme.textMuted),
                    ),
                    const SizedBox(width: 10),
                  ] else
                    const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: widget.controller,
                      focusNode: _focusNode,
                      enabled: widget.enabled,
                      obscureText: widget.obscureText,
                      keyboardType: widget.keyboardType,
                      textInputAction: widget.textInputAction,
                      textCapitalization: widget.textCapitalization,
                      autofillHints: widget.autofillHints,
                      onSubmitted: widget.onFieldSubmitted,
                      onChanged: (value) {
                        fieldState.didChange(value);
                        widget.onChanged?.call(value);
                      },
                      style: const TextStyle(
                        fontSize: 15,
                        color: CyberNoirTheme.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: widget.hintText,
                        hintStyle: const TextStyle(
                          fontSize: 14,
                          color: CyberNoirTheme.textMuted,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 13,
                        ),
                      ),
                    ),
                  ),
                  if (widget.suffixIcon != null)
                    widget.suffixIcon!
                  else
                    const SizedBox(width: 12),
                ],
              ),
            ),
            if (hasError) ...[
              const SizedBox(height: 6),
              Text(
                fieldState.errorText!,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: CyberNoirTheme.roseRed,
                ),
              ),
            ],
            if (widget.helperWidget != null) widget.helperWidget!,
          ],
        );
      },
    );
  }
}

/// BoardUI Notification-style inline status banner with circular icon disc.
class AuthStatusBanner extends StatelessWidget {
  const AuthStatusBanner({
    super.key,
    required this.message,
    this.isError = true,
  });

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color =
        isError ? CyberNoirTheme.roseRed : CyberNoirTheme.emeraldGreen;
    final discBg = isError
        ? CyberNoirTheme.errorSurface
        : CyberNoirTheme.successSurface;
    final border = isError
        ? CyberNoirTheme.errorBorder
        : CyberNoirTheme.emeraldGreen.withValues(alpha: 0.35);

    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C20),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: discBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isError ? LucideIcons.alertCircle : LucideIcons.checkCircle2,
                size: 16,
                color: color,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: CyberNoirTheme.textPrimary,
                  height: 1.38,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// BoardUI Divider separating email credentials from Google Sign-In.
class AuthOrDivider extends StatelessWidget {
  const AuthOrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 1,
            color: CyberNoirTheme.boardSeparator,
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'or',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: CyberNoirTheme.textMuted,
            ),
          ),
        ),
        Expanded(
          child: Container(
            height: 1,
            color: CyberNoirTheme.boardSeparator,
          ),
        ),
      ],
    );
  }
}

/// BoardUI SocialButton-styled Google Sign-In pill with 4-color official G mark.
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
