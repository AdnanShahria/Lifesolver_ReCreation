import 'package:flutter_test/flutter_test.dart';
import 'package:lifesolver/auth/models/app_user.dart';
import 'package:lifesolver/auth/models/auth_state.dart';
import 'package:lifesolver/auth/services/auth_api_service.dart';

void main() {
  group('AppUser.fromJson defensive parsing', () {
    test('parses integer/string isVerified and trims blank avatarUrl', () {
      final user = AppUser.fromJson({
        'id': 42,
        'name': 'Alex Morgan',
        'email': 'alex@example.com',
        'isVerified': 1,
        'avatarUrl': '   ',
      });

      expect(user.id, '42');
      expect(user.name, 'Alex Morgan');
      expect(user.email, 'alex@example.com');
      expect(user.isVerified, isTrue);
      expect(user.avatarUrl, isNull);
      expect(user.initials, 'AM');
    });

    test('handles missing optional keys cleanly', () {
      final user = AppUser.fromJson(<String, dynamic>{});

      expect(user.id, '');
      expect(user.name, '');
      expect(user.email, '');
      expect(user.isVerified, isFalse);
      expect(user.avatarUrl, isNull);
      expect(user.initials, '?');
    });
  });

  group('AuthResult & MeResult defensive parsing', () {
    test('handles missing user map and flexible requiresVerification', () {
      final result = AuthResult.fromJson({
        'token': 'jwt_abc',
        'user': null,
        'requiresVerification': 1,
      });

      expect(result.token, 'jwt_abc');
      expect(result.user.id, '');
      expect(result.requiresVerification, isTrue);
      expect(result.settings, isNull);
      expect(result.subscription, isNull);
    });

    test('MeResult.fromJson parses nested user, settings, and subscription', () {
      final me = MeResult.fromJson({
        'user': {
          'id': 'usr_1',
          'name': 'Sam',
          'email': 'sam@example.com',
          'isVerified': 'true',
          'avatarUrl': 'https://example.com/avatar.png',
        },
        'settings': {'theme': 'dark'},
        'subscription': {'planId': 'pro', 'status': 'active'},
      });

      expect(me.user.id, 'usr_1');
      expect(me.user.isVerified, isTrue);
      expect(me.user.avatarUrl, 'https://example.com/avatar.png');
      expect(me.settings?['theme'], 'dark');
      expect(me.subscription?['planId'], 'pro');
    });
  });

  group('RegisterResult defensive parsing (deferred OTP flow)', () {
    test('parses pending registration without JWT token cleanly', () {
      final reg = RegisterResult.fromJson(
        {
          'pendingRegistration': true,
          'requiresVerification': true,
          'email': 'pending@example.com',
          'emailDispatched': true,
          'message': 'Verification code sent.',
        },
        fallbackEmail: 'pending@example.com',
      );

      expect(reg.session, isNull);
      expect(reg.pendingRegistration, isTrue);
      expect(reg.requiresVerification, isTrue);
      expect(reg.email, 'pending@example.com');
      expect(reg.emailDispatched, isTrue);
    });
  });

  group('AuthState', () {
    test('isAuthenticated requires authenticated status and non-null user', () {
      const noUser = AuthState(status: AuthStatus.authenticated);
      expect(noUser.isAuthenticated, isFalse);

      const valid = AuthState(
        status: AuthStatus.authenticated,
        user: AppUser(id: '1', name: 'A', email: 'a@b.com'),
      );
      expect(valid.isAuthenticated, isTrue);
    });
  });
}
