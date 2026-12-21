import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../auth/models/auth_state.dart';
import '../auth/providers/auth_provider.dart';
import 'offline/session_state_store.dart';
import '../auth/screens/forgot_password_screen.dart';
import '../auth/screens/login_screen.dart';
import '../auth/screens/register_screen.dart';
import '../auth/screens/reset_password_screen.dart';
import '../auth/screens/splash_screen.dart';
import '../auth/screens/verify_otp_screen.dart';
import '../copilot/screens/copilot_screen.dart';
import '../focus/screens/focus_screen.dart';
import '../home/app_shell.dart';
import '../home/coming_soon_module_screen.dart';
import '../home/finance_shell_screen.dart';
import '../home/home_hub_screen.dart';
import '../home/profile_screen.dart';
import '../landing/onboarding_screen.dart';
import '../mind/screens/mind_screen.dart';
import '../planner/screens/planner_screen.dart';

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

  final router = GoRouter(
    restorationScopeId: 'router',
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
        final target = SessionStateStore.cachedLastRoute;
        return target.isNotEmpty ? target : '/home';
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
        builder: (context, state) => const LifeSolverSplashScreen(),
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
        restorationScopeId: 'shell',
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
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/finance',
                builder: (context, state) => const FinanceShellScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/mind',
                builder: (context, state) => const MindScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/focus',
                builder: (context, state) => const FocusScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/copilot',
                builder: (context, state) => const CopilotScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/module/:key',
        builder: (context, state) => ComingSoonModuleScreen(
          moduleKey: state.pathParameters['key'] ?? '',
        ),
      ),
    ],
  );

  void onRouteChanged() {
    final uri = router.routeInformationProvider.value.uri.path;
    if (SessionStateStore.isAllowedRoute(uri)) {
      SessionStateStore.update(lastRoute: uri);
    }
  }

  router.routerDelegate.addListener(onRouteChanged);
  ref.onDispose(() {
    router.routerDelegate.removeListener(onRouteChanged);
    router.dispose();
  });

  return router;
});
