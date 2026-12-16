import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../auth/models/auth_state.dart';
import '../auth/providers/auth_provider.dart';
import '../auth/screens/forgot_password_screen.dart';
import '../auth/screens/login_screen.dart';
import '../auth/screens/register_screen.dart';
import '../auth/screens/reset_password_screen.dart';
import '../auth/screens/verify_otp_screen.dart';
import '../home/app_shell.dart';
import '../home/coming_soon_module_screen.dart';
import '../home/finance_shell_screen.dart';
import '../home/home_hub_screen.dart';
import '../home/profile_screen.dart';
import '../landing/onboarding_screen.dart';
import '../planner/screens/planner_screen.dart';
import 'theme.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();

  ref.listen<AsyncValue<AuthState>>(authProvider, (_, __) {
    refreshNotifier.refresh();
  });
  ref.onDispose(refreshNotifier.dispose);

  const publicAuthRoutes = <String>{
    '/login',
    '/register',
    '/verify-otp',
    '/forgot-password',
    '/reset-password',
  };

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final location = state.uri.path;
      final authAsync = ref.read(authProvider);
      final authState = authAsync.valueOrNull;

      if ((authAsync.isLoading && authState == null) ||
          (authState == null && !authAsync.hasError) ||
          authState?.status == AuthStatus.unknown) {
        return location == '/splash' ? null : '/splash';
      }

      final effectiveState = authState ??
          const AuthState(
            status: AuthStatus.unauthenticated,
            onboardingSeen: false,
          );

      final isPublicAuth = publicAuthRoutes.contains(location);
      final isOnboarding = location == '/onboarding';
      final isSplash = location == '/splash';

      if (effectiveState.status == AuthStatus.unauthenticated) {
        if (!effectiveState.onboardingSeen) {
          if (isOnboarding || isPublicAuth) {
            return null;
          }
          return '/onboarding';
        }
        if (isSplash || isOnboarding || !isPublicAuth) {
          return '/login';
        }
        return null;
      }

      // Authenticated
      final isVerified = effectiveState.user?.isVerified ?? false;
      if (location == '/verify-otp') {
        return isVerified ? '/home' : null;
      }

      if (!isVerified && (location == '/login' || location == '/register')) {
        final email = effectiveState.user?.email ?? '';
        return '/verify-otp?email=${Uri.encodeComponent(email)}&purpose=verification';
      }

      if (isSplash || isOnboarding || isPublicAuth || location == '/') {
        return '/home';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        redirect: (_, __) => '/home',
      ),
      GoRoute(
        path: '/splash',
        builder: (context, state) => const _SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/verify-otp',
        builder: (context, state) {
          final rawPurpose = state.uri.queryParameters['purpose'];
          final purpose =
              rawPurpose == 'reset_password' ? 'reset_password' : 'verification';
          return VerifyOtpScreen(
            email: state.uri.queryParameters['email'] ?? '',
            purpose: purpose,
            deliveryFailed: state.uri.queryParameters['deliveryFailed'] == '1',
          );
        },
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => ForgotPasswordScreen(
          initialEmail: state.uri.queryParameters['email'],
        ),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) => ResetPasswordScreen(
          initialEmail: state.uri.queryParameters['email'] ?? '',
          codeSentNotice: state.uri.queryParameters['sent'] == '1',
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeHubScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/planner',
                builder: (context, state) => const PlannerScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/me',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/finance',
        builder: (context, state) => const FinanceShellScreen(),
      ),
      GoRoute(
        path: '/module/:key',
        builder: (context, state) => ComingSoonModuleScreen(
          moduleKey: state.pathParameters['key'] ?? '',
        ),
      ),
    ],
  );
});

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CyberNoirTheme.bgRoot,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: CyberNoirTheme.violetSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: CyberNoirTheme.borderAccent),
              ),
              child: const Icon(
                LucideIcons.sparkles,
                size: 26,
                color: CyberNoirTheme.primaryViolet,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'LifeSolver OS',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: CyberNoirTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: CyberNoirTheme.primaryViolet,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
