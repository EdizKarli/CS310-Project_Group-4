import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';

/// Shared authentication state exposed across the app via Provider.
class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthService? authService}) {
    _authService = authService;
    if (_authService != null || Firebase.apps.isNotEmpty) {
      _startAuthListener();
    } else {
      _isInitializing = false;
    }
  }

  AuthService? _authService;
  AuthService get _service => _authService ??= AuthService();

  StreamSubscription<User?>? _authSubscription;
  bool _disposed = false;
  bool _isAuthActionInProgress = false;

  AppUser? _user;
  bool _isInitializing = true;
  bool _isBusy = false;
  String? _errorMessage;

  AppUser? get user => _user;
  bool get isInitializing => _isInitializing;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _user != null;

  String get currentHandle => _user?.handle ?? 'cinedeb_user';
  String get currentDisplayHandle => _user?.displayHandle ?? '@cinedeb_user';
  String? get currentUid => _user?.uid;

  void _startAuthListener() {
    _authSubscription = _service.authStateChanges().listen(
      _onAuthStateChanged,
      onError: (_) {
        _isInitializing = false;
        _errorMessage = 'Could not verify your session.';
        _safeNotify();
      },
    );
  }

  Future<void> _onAuthStateChanged(User? firebaseUser) async {
    if (_isAuthActionInProgress) return;

    if (firebaseUser == null) {
      _user = null;
      _isInitializing = false;
      _safeNotify();
      return;
    }

    if (_user?.uid == firebaseUser.uid && !_isInitializing) {
      return;
    }

    try {
      _user = await _service.getCurrentUserProfile();
    } on AuthServiceException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Could not load your user profile.';
    } finally {
      _isInitializing = false;
      _safeNotify();
    }
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _safeNotify();
  }

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    _isAuthActionInProgress = true;
    _safeNotify();

    try {
      _user = await _service.signIn(email: email, password: password);
      return true;
    } on AuthServiceException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not sign in. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      _isAuthActionInProgress = false;
      _safeNotify();
    }
  }

  Future<bool> signUp({
    required String handle,
    required String email,
    required String password,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    _isAuthActionInProgress = true;
    _safeNotify();

    try {
      _user = await _service.signUp(
        handle: handle,
        email: email,
        password: password,
      );
      return true;
    } on AuthServiceException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not create your account. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      _isAuthActionInProgress = false;
      _safeNotify();
    }
  }

  Future<bool> sendPasswordResetEmail({required String email}) async {
    _isBusy = true;
    _errorMessage = null;
    _safeNotify();

    try {
      await _service.sendPasswordResetEmail(email: email);
      return true;
    } on AuthServiceException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not send reset email. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      _safeNotify();
    }
  }

  Future<bool> signOut() async {
    _isBusy = true;
    _errorMessage = null;
    _isAuthActionInProgress = true;
    _safeNotify();

    try {
      await _service.signOut();
      _user = null;
      return true;
    } on AuthServiceException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Could not log out. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      _isAuthActionInProgress = false;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _authSubscription?.cancel();
    super.dispose();
  }
}
