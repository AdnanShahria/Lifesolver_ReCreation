import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/api_client.dart';
import '../../_core/debug_server_banner.dart';
import '../../_core/theme.dart';
import '../providers/auth_provider.dart';
import 'auth_widgets.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isSubmitting = false;
  bool _isGoogleLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final email = _emailController.text.trim();
    try {
      final result = await ref.read(authProvider.notifier).register(
            _nameController.text.trim(),
            email,
            _passwordController.text,
          );
      if (!mounted) return;
      if (result.requiresVerification ||
          result.pendingRegistration ||
          !(result.session?.user.isVerified ?? false)) {
        final deliveryParam =
            result.emailDispatched ? '' : '&deliveryFailed=1';
        context.go(
          '/verify-otp?email=${Uri.encodeComponent(email)}&purpose=verification$deliveryParam',
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorMessage = 'Unable to create account. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _signInWithGoogle() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _isGoogleLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await ref
          .read(authProvider.notifier)
          .signInWithGoogle(mode: 'register');
      if (result == null && mounted) {
        setState(() => _isGoogleLoading = false);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorMessage = 'Google sign-in failed. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _isSubmitting || _isGoogleLoading;
    final passwordsMatch = _confirmController.text.isNotEmpty &&
        _confirmController.text == _passwordController.text;

    return AuthBackdropScaffold(
      topBar: kReleaseMode ? null : const DebugServerBanner(),
      footer: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text(
            'Already have an account?',
            style: TextStyle(
              fontSize: 14,
              color: CyberNoirTheme.textSecondary,
            ),
          ),
          TextButton(
            onPressed: busy ? null : () => context.go('/login'),
            child: const Text('Sign in'),
          ),
        ],
      ),
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AuthHeader(
                icon: LucideIcons.userPlus,
                title: 'Create your account',
                subtitle: 'Set up your personal workspace',
                accentColor: CyberNoirTheme.cyan400,
              ),
              const SizedBox(height: 22),
              if (_errorMessage != null) ...[
                AuthStatusBanner(message: _errorMessage!),
                const SizedBox(height: 18),
              ],
              BoardInputField(
                controller: _nameController,
                label: 'Full name',
                hintText: 'Alex Morgan',
                prefixIcon: LucideIcons.user,
                enabled: !busy,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.length < 2) {
                    return 'Name must be at least 2 characters.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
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
              BoardInputField(
                controller: _passwordController,
                label: 'Password',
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
                  tooltip:
                      _obscurePassword ? 'Show password' : 'Hide password',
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
                label: 'Confirm password',
                labelTrailing: passwordsMatch
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.checkCircle2,
                            size: 13,
                            color: CyberNoirTheme.emeraldGreen,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Matched',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: CyberNoirTheme.emeraldGreen,
                            ),
                          ),
                        ],
                      )
                    : null,
                hintText: 'Re-enter your password',
                prefixIcon: LucideIcons.shieldCheck,
                enabled: !busy,
                obscureText: _obscureConfirm,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                onFieldSubmitted: (_) => _submit(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Confirm your password.';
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
                label: 'Create account',
                isLoading: _isSubmitting,
                onPressed: busy ? null : _submit,
              ),
              const SizedBox(height: 18),
              const AuthOrDivider(),
              const SizedBox(height: 18),
              GoogleAuthButton(
                isLoading: _isGoogleLoading,
                onPressed: busy ? null : _signInWithGoogle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
