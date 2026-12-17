import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifesolver/_core/client_config.dart';
import 'package:lifesolver/_core/theme.dart';
import 'package:lifesolver/auth/screens/login_screen.dart';
import 'package:lifesolver/auth/screens/register_screen.dart';
import 'package:lifesolver/auth/screens/splash_screen.dart';

class _FakeClientConfigService extends ClientConfigService {
  @override
  Future<MobileClientConfig> fetchConfig() async {
    return MobileClientConfig.fallback();
  }
}

Widget _wrapScreen(Widget child) {
  return ProviderScope(
    overrides: [
      clientConfigServiceProvider.overrideWithValue(_FakeClientConfigService()),
    ],
    child: MaterialApp(
      theme: CyberNoirTheme.darkTheme,
      home: child,
    ),
  );
}

void main() {
  group('LifeSolverSplashScreen', () {
    testWidgets(
      'displays LifeSolver without OS suffix and without CircularProgressIndicator',
      (tester) async {
        await tester.pumpWidget(_wrapScreen(const LifeSolverSplashScreen()));
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('LifeSolver'), findsOneWidget);
        expect(find.text('LifeSolver OS'), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      },
    );
  });

  group('LoginScreen BoardUI Cyan redesign', () {
    testWidgets(
      'renders horizontal header, inputs, Google button, and Create an account',
      (tester) async {
        await tester.pumpWidget(_wrapScreen(const LoginScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Sign in'), findsNWidgets(2)); // Header + CTA button
        expect(find.text('Personal workspace'), findsOneWidget);
        expect(find.text('Email address'), findsOneWidget);
        expect(find.text('Password'), findsOneWidget);
        expect(find.text('Forgot password?'), findsOneWidget);
        expect(find.text('Continue with Google'), findsOneWidget);
        expect(find.text('New to LifeSolver?'), findsOneWidget);
        expect(find.text('Create an account'), findsOneWidget);
      },
    );
  });

  group('RegisterScreen BoardUI Cyan redesign', () {
    testWidgets(
      'renders Create your account, live password strength meter, and Google button',
      (tester) async {
        await tester.pumpWidget(_wrapScreen(const RegisterScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Create your account'), findsOneWidget);
        expect(find.text('Set up your personal workspace'), findsOneWidget);
        expect(find.text('Full name'), findsOneWidget);
        expect(find.text('Email address'), findsOneWidget);
        expect(find.text('Password'), findsOneWidget);
        expect(find.text('Confirm password'), findsOneWidget);
        expect(find.text('Create account'), findsOneWidget);
        expect(find.text('Continue with Google'), findsOneWidget);

        // Type into password field and verify BoardPasswordStrengthMeter appears
        final passwordField = find.byType(TextField).at(2);
        await tester.enterText(passwordField, 'StrongPass1!');
        await tester.pump();

        expect(find.textContaining('Strength:'), findsOneWidget);
        expect(find.text('8+ chars ok'), findsOneWidget);
      },
    );
  });
}
