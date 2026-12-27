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
    // Only subscribe to Firebase Auth when Firebase is initialized (keeps
    // isolated widget tests working without calling Firebase.initializeApp).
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
  // Prevents `_onAuthStateChanged` from racing with active `signIn`/`signUp`/
  // `signOut` calls (e.g. reading Firestore before profile creation or rollback).
  bool _isAuthActionInProgress = false;

  AppUser? _user;
  bool _isInitializing = true;
  bool _isBusy = false;
  String? _errorMessage;

  /// Currently signed-in user profile, or `null` when signed out.
  AppUser? get user => _user;

  /// True while checking the persisted Firebase session on app startup.
  bool get isInitializing => _isInitializing;

  /// True while an auth request (login, sign up, reset, logout) is running.
  bool get isBusy => _isBusy;

  /// Latest user-facing authentication error message, if any.
  String? get errorMessage => _errorMessage;

  /// Whether a user is currently signed in.
  bool get isAuthenticated => _user != null;

  /// Active user's handle without `@`, falling back to a default placeholder.
  String get currentHandle => _user?.handle ?? 'cinedeb_user';

  /// Active user's handle formatted with a leading `@`.
  String get currentDisplayHandle => _user?.displayHandle ?? '@cinedeb_user';

  /// Active Firebase user ID, or `null` when signed out.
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
    // Let the active signIn/signUp/signOut method own `_user` until it finishes.
    if (_isAuthActionInProgress) return;

    if (firebaseUser == null) {
      _user = null;
      _isInitializing = false;
      _safeNotify();
      return;
    }

    // Skip redundant Firestore fetches if this user's profile is already loaded.
    if (_user?.uid == firebaseUser.uid && !_isInitializing) {
      return;
    }

    try {
      _user = await _service.getCurrentUserProfile();
    } catch (_) {
      _user = _basicUser(firebaseUser);
    } finally {
      _isInitializing = false;
      _safeNotify();
    }
  }

  AppUser _basicUser(User firebaseUser) {
    final String email = firebaseUser.email ?? '';
    final String name = (firebaseUser.displayName ?? '').trim();
    return AppUser(
      uid: firebaseUser.uid,
      handle: AppUser.normalizeHandle(
        name.isNotEmpty
            ? name
            : (email.contains('@') ? email.split('@').first : 'cinedeb_user'),
      ),
      email: email,
      createdAt: DateTime.now(),
    );
  }

  /// Clears any stored error message and notifies listeners.
  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _safeNotify();
  }

  /// Signs in with email and password; returns `true` on success or `false`
  /// with [errorMessage] populated on failure.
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

  /// Registers a new user with a unique `@handle`; returns `true` on success.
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

  /// Sends a password reset email; returns `true` on success.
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

  /// Signs out the current user and clears cached profile state.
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

  /// Guards `notifyListeners()` against async callbacks arriving after dispose.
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
