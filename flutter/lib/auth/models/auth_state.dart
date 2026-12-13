import 'app_user.dart';

enum AuthStatus {
  unknown,
  unauthenticated,
  authenticated,
}

/// Immutable authentication state exposed by `authProvider`.
class AuthState {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.onboardingSeen = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final AppUser? user;
  final bool onboardingSeen;
  final String? errorMessage;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && user != null;

  AuthState copyWith({
    AuthStatus? status,
    AppUser? user,
    bool clearUser = false,
    bool? onboardingSeen,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      onboardingSeen: onboardingSeen ?? this.onboardingSeen,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AuthState &&
        other.status == status &&
        other.user == user &&
        other.onboardingSeen == onboardingSeen &&
        other.errorMessage == errorMessage;
  }

  @override
  int get hashCode =>
      Object.hash(status, user, onboardingSeen, errorMessage);
}
