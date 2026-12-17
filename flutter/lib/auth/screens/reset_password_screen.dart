import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/api_client.dart';
import '../../_core/theme.dart';
import '../providers/auth_provider.dart';
import 'auth_widgets.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({
    super.key,
    this.initialEmail = '',
    this.codeSentNotice = false,
  });

  final String initialEmail;
  final bool codeSentNotice;

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isSubmitting = false;
  bool _isResending = false;
  Timer? _cooldownTimer;
  int _secondsRemaining = 0;

  String? _statusMessage;
  bool _statusIsError = true;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
    if (widget.codeSentNotice) {
      _statusMessage =
          'If an account exists for that email, a 6-digit reset code has been sent.';
      _statusIsError = false;
      _startCooldown(notify: false);
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _startCooldown({bool notify = true}) {
    _cooldownTimer?.cancel();
    if (notify && mounted) {
      setState(() => _secondsRemaining = 60);
    } else {
      _secondsRemaining = 60;
    }
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
      } else {
        setState(() => _secondsRemaining -= 1);
      }
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _statusMessage = null;
    });

    try {
      await ref.read(authProvider.notifier).resetPassword(
            _emailController.text.trim(),
            _otpController.text.trim(),
            _passwordController.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password updated. Sign in with your new password.'),
        ),
      );
      context.go('/login');
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = e.message;
          _statusIsError = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _statusMessage = 'Unable to reset password. Please try again.';
          _statusIsError = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _resendCode() async {
    final email = _emailController.text.trim();
    final emailError = AuthValidators.email(email);
    if (emailError != null) {
      setState(() {
        _statusMessage = emailError;
        _statusIsError = true;
      });
      return;
    }

    setState(() {
      _isResending = true;
      _statusMessage = null;
    });

    try {
      await ref.read(authProvider.notifier).forgotPassword(email);
      if (!mounted) return;
      _startCooldown();
      setState(() {
        _statusMessage = 'Reset code sent to $email.';
        _statusIsError = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = e.message;
          _statusIsError = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _statusMessage = 'Could not resend reset code. Please try again.';
          _statusIsError = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _isSubmitting || _isResending;

    return AuthBackdropScaffold(
      topBar: IconButton(
        tooltip: 'Back to sign in',
        style: IconButton.styleFrom(
          backgroundColor: CyberNoirTheme.boardCard,
          side: const BorderSide(color: CyberNoirTheme.boardSeparator),
        ),
        icon: const Icon(LucideIcons.arrowLeft, size: 18),
        onPressed: busy ? null : () => context.go('/login'),
      ),
      footer: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            TextButton(
              onPressed: (busy || _secondsRemaining > 0) ? null : _resendCode,
              child: Text(
                _secondsRemaining > 0
                    ? 'Resend in ${_secondsRemaining}s'
                    : 'Resend code',
              ),
            ),
            TextButton(
              onPressed: busy ? null : () => context.go('/login'),
              child: const Text('Back to sign in'),
            ),
          ],
        ),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AuthHeader(
              icon: LucideIcons.shieldCheck,
              title: 'Choose a new password',
              subtitle: 'Enter your 6-digit code and new password',
              accentColor: CyberNoirTheme.cyan400,
            ),
            const SizedBox(height: 22),
            if (_statusMessage != null) ...[
              AuthStatusBanner(
                message: _statusMessage!,
                isError: _statusIsError,
              ),
              const SizedBox(height: 18),
            ],
            BoardInputField(
              controller: _emailController,
              label: 'Email address',
              hintText: 'you@example.com',
              prefixIcon: LucideIcons.mail,
              enabled: !busy,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              validator: AuthValidators.email,
            ),
            const SizedBox(height: 14),
            const Text(
              '6-digit reset code',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: CyberNoirTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            BoardOtpInput(
              controller: _otpController,
              enabled: !busy,
              validator: AuthValidators.otpCode,
            ),
            const SizedBox(height: 14),
            BoardInputField(
              controller: _passwordController,
              label: 'New password',
              hintText: 'Minimum 8 characters',
              prefixIcon: LucideIcons.lock,
              enabled: !busy,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              onChanged: (_) => setState(() {}),
              validator: (value) {
                if (value == null || value.length < 8) {
                  return 'Password must be at least 8 characters.';
                }
                return null;
              },
              suffixIcon: IconButton(
                constraints: const BoxConstraints(
                  minWidth: 44,
                  minHeight: 44,
                ),
                tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                onPressed: busy
                    ? null
                    : () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                icon: Icon(
                  _obscurePassword ? LucideIcons.eye : LucideIcons.eyeOff,
                  size: 18,
                  color: CyberNoirTheme.textSecondary,
                ),
              ),
              helperWidget: BoardPasswordStrengthMeter(
                password: _passwordController.text,
              ),
            ),
            const SizedBox(height: 14),
            BoardInputField(
              controller: _confirmController,
              label: 'Confirm new password',
              hintText: 'Re-enter your new password',
              prefixIcon: LucideIcons.checkCircle2,
              enabled: !busy,
              obscureText: _obscureConfirm,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Confirm your new password.';
                }
                if (value != _passwordController.text) {
                  return 'Passwords do not match.';
                }
                return null;
              },
              suffixIcon: IconButton(
                constraints: const BoxConstraints(
                  minWidth: 44,
                  minHeight: 44,
                ),
                tooltip: _obscureConfirm
                    ? 'Show confirm password'
                    : 'Hide confirm password',
                onPressed: busy
                    ? null
                    : () => setState(
                          () => _obscureConfirm = !_obscureConfirm,
                        ),
                icon: Icon(
                  _obscureConfirm ? LucideIcons.eye : LucideIcons.eyeOff,
                  size: 18,
                  color: CyberNoirTheme.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 22),
            BoardPrimaryButton(
              label: 'Reset password',
              isLoading: _isSubmitting,
              onPressed: busy ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
