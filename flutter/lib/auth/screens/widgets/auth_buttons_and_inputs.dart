part of '../auth_widgets.dart';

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
