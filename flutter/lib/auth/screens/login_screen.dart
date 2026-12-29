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
import 'widgets/passkey_unlock_card.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  bool _isGoogleLoading = false;
  bool _isPasskeyLoading = false;
  bool _passkeySupported = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _checkPasskeyCapability();
  }

  Future<void> _checkPasskeyCapability() async {
    final supported =
        await ref.read(passkeyServiceProvider).isDeviceLockSupported();
    if (mounted) {
      setState(() => _passkeySupported = supported);
    }
  }

  Future<void> _unlockWithPasskey() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _isPasskeyLoading = true;
      _errorMessage = null;
    });

    try {
      final ok =
          await ref.read(authProvider.notifier).unlockWithDevicePasskey();
      if (!ok && mounted) {
        setState(
          () => _errorMessage =
              'Device passkey unlock was cancelled or unavailable.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'Unable to unlock with device passkey.');
      }
    } finally {
      if (mounted) {
        setState(() => _isPasskeyLoading = false);
      }
    }
  }

  Future<void> _continueOffline() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);
    await ref.read(authProvider.notifier).enterOfflineMode();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ref.read(authProvider.notifier).login(
            _emailController.text.trim(),
            _passwordController.text,
          );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'Unable to sign in. Please try again.');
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
          .signInWithGoogle(mode: 'login');
      if (result == null && mounted) {
        // User dismissed the Google sheet; keep screen clean with no error.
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
    final busy = _isSubmitting || _isGoogleLoading || _isPasskeyLoading;

    return AuthBackdropScaffold(
      topBar: kReleaseMode ? null : const DebugServerBanner(),
      footer: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text(
            'New to LifeSolver?',
            style: TextStyle(
              fontSize: 14,
              color: CyberNoirTheme.textSecondary,
            ),
          ),
          TextButton(
            onPressed: busy ? null : () => context.go('/register'),
            child: const Text('Create an account'),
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
                useOfficialLogo: true,
                title: 'Sign in',
                subtitle: 'Personal workspace',
              ),
              const SizedBox(height: 24),
              if (_errorMessage != null) ...[
                AuthStatusBanner(message: _errorMessage!),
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
              const SizedBox(height: 16),
              BoardInputField(
                controller: _passwordController,
                label: 'Password',
                labelTrailing: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: busy
                      ? null
                      : () {
                          final email = _emailController.text.trim();
                          final query = email.isNotEmpty
                              ? '?email=${Uri.encodeComponent(email)}'
                              : '';
                          context.go('/forgot-password$query');
                        },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      'Forgot password?',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: CyberNoirTheme.cyan400,
                      ),
                    ),
                  ),
                ),
                hintText: 'Enter your password',
                prefixIcon: LucideIcons.lock,
                enabled: !busy,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => _submit(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Enter your password.';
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
              ),
              const SizedBox(height: 22),
              BoardPrimaryButton(
                label: 'Sign in',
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
              const SizedBox(height: 12),
              PasskeyUnlockCard(
                showPasskeyButton: _passkeySupported,
                isPasskeyLoading: _isPasskeyLoading,
                disabled: busy,
                onPasskeyPressed: _unlockWithPasskey,
                onOfflinePressed: _continueOffline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
