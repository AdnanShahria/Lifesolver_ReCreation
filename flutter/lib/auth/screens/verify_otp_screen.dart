import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/api_client.dart';
import '../../_core/theme.dart';
import '../providers/auth_provider.dart';
import 'auth_widgets.dart';

class VerifyOtpScreen extends ConsumerStatefulWidget {
  const VerifyOtpScreen({
    super.key,
    required this.email,
    this.purpose = 'verification',
    this.deliveryFailed = false,
  });

  final String email;
  final String purpose;
  final bool deliveryFailed;

  @override
  ConsumerState<VerifyOtpScreen> createState() => _VerifyOtpScreenState();
}

class _VerifyOtpScreenState extends ConsumerState<VerifyOtpScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  final _otpController = TextEditingController();

  Timer? _cooldownTimer;
  int _secondsRemaining = 60;
  bool _isSubmitting = false;
  bool _isResending = false;
  String? _statusMessage;
  bool _statusIsError = true;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.email);
    if (widget.deliveryFailed) {
      _statusMessage =
          'Account created, but the verification email could not be delivered right now. Tap Resend code to retry.';
      _statusIsError = true;
      _secondsRemaining = 0;
    } else {
      _startCooldown(notify: false);
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _emailController.dispose();
    _otpController.dispose();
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

    final email = _emailController.text.trim();
    final emailError = AuthValidators.email(email);
    if (emailError != null) {
      setState(() {
        _isSubmitting = false;
        _statusMessage = emailError;
        _statusIsError = true;
      });
      return;
    }
    final code = _otpController.text.trim();

    try {
      await ref
          .read(authProvider.notifier)
          .verifyOtp(email, code, widget.purpose);
      if (!mounted) return;

      if (widget.purpose == 'reset_password') {
        context.go(
          '/reset-password?email=${Uri.encodeComponent(email)}',
        );
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Email verified.')),
      );
      final isAuthenticated =
          ref.read(authProvider).valueOrNull?.isAuthenticated ?? false;
      context.go(isAuthenticated ? '/home' : '/login');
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
          _statusMessage = 'Unable to verify code. Please try again.';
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
        _isSubmitting = false;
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
      await ref.read(authProvider.notifier).resendOtp(email, widget.purpose);
      if (!mounted) return;
      _startCooldown();
      setState(() {
        _statusMessage = 'A new 6-digit code was sent to $email.';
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
          _statusMessage = 'Could not resend code. Please try again.';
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
    final hasInitialEmail = widget.email.trim().isNotEmpty;

    return AuthBackdropScaffold(
      topBar: IconButton(
        tooltip: 'Back',
        style: IconButton.styleFrom(
          backgroundColor: CyberNoirTheme.boardCard,
          side: const BorderSide(color: CyberNoirTheme.boardSeparator),
        ),
        icon: const Icon(LucideIcons.arrowLeft, size: 18),
        onPressed: busy
            ? null
            : () {
                final isAuthed =
                    ref.read(authProvider).valueOrNull?.isAuthenticated ??
                        false;
                if (isAuthed) {
                  context.go('/home');
                } else {
                  context.go('/login');
                }
              },
      ),
      footer: TextButton(
        onPressed: (busy || _secondsRemaining > 0) ? null : _resendCode,
        child: _isResending
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: CyberNoirTheme.cyan400,
                ),
              )
            : Text(
                _secondsRemaining > 0
                    ? 'Resend code in ${_secondsRemaining}s'
                    : 'Resend code',
              ),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AuthHeader(
              icon: LucideIcons.shieldCheck,
              title: 'Verify your code',
              subtitle: hasInitialEmail
                  ? 'Sent to ${widget.email.trim()}'
                  : 'Enter your email and 6-digit code',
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
            if (!hasInitialEmail) ...[
              BoardInputField(
                controller: _emailController,
                label: 'Email address',
                hintText: 'you@example.com',
                prefixIcon: LucideIcons.mail,
                enabled: !busy,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                validator: AuthValidators.email,
              ),
              const SizedBox(height: 16),
            ],
            const Text(
              '6-digit verification code',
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
              onCompleted: _submit,
            ),
            const SizedBox(height: 22),
            BoardPrimaryButton(
              label: 'Verify code',
              isLoading: _isSubmitting,
              onPressed: busy ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
