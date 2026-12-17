import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/api_client.dart';
import '../../_core/theme.dart';
import '../providers/auth_provider.dart';
import 'auth_widgets.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    this.initialEmail,
  });

  final String? initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail ?? '');
  }

  @override
  void dispose() {
    _emailController.dispose();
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
      await ref.read(authProvider.notifier).forgotPassword(email);
      if (!mounted) return;
      context.go(
        '/reset-password?email=${Uri.encodeComponent(email)}&sent=1',
      );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorMessage = 'Could not send reset code. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthBackdropScaffold(
      topBar: IconButton(
        tooltip: 'Back to sign in',
        style: IconButton.styleFrom(
          backgroundColor: CyberNoirTheme.boardCard,
          side: const BorderSide(color: CyberNoirTheme.boardSeparator),
        ),
        icon: const Icon(LucideIcons.arrowLeft, size: 18),
        onPressed: _isSubmitting ? null : () => context.go('/login'),
      ),
      footer: TextButton(
        onPressed: _isSubmitting ? null : () => context.go('/login'),
        child: const Text('Back to sign in'),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AuthHeader(
              icon: LucideIcons.keyRound,
              title: 'Reset password',
              subtitle: 'We will send a 6-digit recovery code to your inbox.',
              accentColor: CyberNoirTheme.cyan400,
            ),
            const SizedBox(height: 22),
            if (_errorMessage != null) ...[
              AuthStatusBanner(message: _errorMessage!),
              const SizedBox(height: 18),
            ],
            BoardInputField(
              controller: _emailController,
              label: 'Email address',
              hintText: 'you@example.com',
              prefixIcon: LucideIcons.mail,
              enabled: !_isSubmitting,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.email],
              onFieldSubmitted: (_) => _submit(),
              validator: AuthValidators.email,
            ),
            const SizedBox(height: 22),
            BoardPrimaryButton(
              label: 'Send reset code',
              isLoading: _isSubmitting,
              onPressed: _isSubmitting ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
