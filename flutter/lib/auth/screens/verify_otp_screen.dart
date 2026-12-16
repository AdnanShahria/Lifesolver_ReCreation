import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

    return Scaffold(
      backgroundColor: CyberNoirTheme.bgRoot,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(LucideIcons.arrowLeft, size: 20),
          onPressed: busy
              ? null
              : () async {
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
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AuthHeader(
                      icon: LucideIcons.shieldCheck,
                      title: 'Verify your code',
                      subtitle: hasInitialEmail
                          ? 'Enter the 6-digit code sent to ${widget.email.trim()}.'
                          : 'Enter your email address and the 6-digit verification code.',
                      accentColor: CyberNoirTheme.emeraldGreen,
                    ),
                    const SizedBox(height: 24),
                    if (_statusMessage != null) ...[
                      AuthStatusBanner(
                        message: _statusMessage!,
                        isError: _statusIsError,
                      ),
                      const SizedBox(height: 20),
                    ],
                    if (!hasInitialEmail) ...[
                      TextFormField(
                        controller: _emailController,
                        enabled: !busy,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        validator: AuthValidators.email,
                        decoration: const InputDecoration(
                          labelText: 'Email address',
                          hintText: 'you@example.com',
                          prefixIcon: Icon(LucideIcons.mail, size: 18),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _otpController,
                      enabled: !busy,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      maxLength: 6,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 8,
                        color: CyberNoirTheme.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                      onFieldSubmitted: (_) => _submit(),
                      validator: AuthValidators.otpCode,
                      decoration: const InputDecoration(
                        labelText: '6-digit code',
                        hintText: '000000',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: busy ? null : _submit,
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Verify code'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton(
                        onPressed: (busy || _secondsRemaining > 0)
                            ? null
                            : _resendCode,
                        child: _isResending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(
                                _secondsRemaining > 0
                                    ? 'Resend code in ${_secondsRemaining}s'
                                    : 'Resend code',
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
