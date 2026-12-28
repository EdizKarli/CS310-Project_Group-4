import 'dart:async';

import 'package:cinedeb/models/app_user.dart';
import 'package:cinedeb/providers/auth_provider.dart';
import 'package:cinedeb/services/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter_test/flutter_test.dart';

class _FakeUser implements User {
  _FakeUser({required this.uid, this.email, this.displayName});

  @override
  final String uid;

  @override
  final String? email;

  @override
  final String? displayName;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ProfileFailsAuthService implements AuthService {
  _ProfileFailsAuthService(this._users);

  final Stream<User?> _users;

  @override
  Stream<User?> authStateChanges() => _users;

  @override
  Future<AppUser?> getCurrentUserProfile() async {
    throw const AuthServiceException('Could not load your user profile.');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<AuthProvider> openAppAs(User user) async {
    final StreamController<User?> users = StreamController<User?>();
    addTearDown(users.close);

    final AuthProvider provider = AuthProvider(
      authService: _ProfileFailsAuthService(users.stream),
    );
    addTearDown(provider.dispose);

    final Completer<void> ready = Completer<void>();
    provider.addListener(() {
      if (!provider.isInitializing && !ready.isCompleted) ready.complete();
    });

    users.add(user);
    await ready.future;
    return provider;
  }

  group('AuthProvider when the profile cannot be loaded', () {
    test('a signed-in user stays signed in', () async {
      final AuthProvider auth = await openAppAs(
        _FakeUser(
          uid: 'u9',
          email: 'fan@example.com',
          displayName: 'movie_fan',
        ),
      );

      expect(auth.isInitializing, isFalse);
      expect(auth.isAuthenticated, isTrue);
      expect(auth.currentUid, 'u9');
      expect(auth.currentHandle, 'movie_fan');
      expect(auth.errorMessage, isNull);
    });

    test('the handle comes from the email when there is no display name',
        () async {
      final AuthProvider auth = await openAppAs(
        _FakeUser(uid: 'u10', email: 'critic@example.com'),
      );

      expect(auth.isAuthenticated, isTrue);
      expect(auth.currentHandle, 'critic');
      expect(auth.user?.email, 'critic@example.com');
    });
  });
}
