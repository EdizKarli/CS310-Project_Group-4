import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';

/// Exception thrown by [AuthService] with a user-friendly error message.
class AuthServiceException implements Exception {
  const AuthServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Handles all Firebase Authentication and user-profile Firestore calls so UI
/// widgets and providers never talk to Firebase directly.
class AuthService {
  /// Creates an [AuthService], defaulting to the global Firebase instances
  /// while allowing optional overrides for testing.
  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  /// Emits the signed-in Firebase [User] (or `null` when signed out),
  /// including persisted sessions on app restart.
  Stream<User?> authStateChanges() => _auth.authStateChanges();

  /// Currently signed-in Firebase user, if any.
  User? get currentFirebaseUser => _auth.currentUser;

  /// Loads the [AppUser] profile for the currently signed-in user, or `null`
  /// if no user is signed in.
  Future<AppUser?> getCurrentUserProfile() async {
    final User? user = _auth.currentUser;
    if (user == null) return null;
    return _loadOrCreateUserProfile(user);
  }

  /// Creates a new account with email/password and stores its [AppUser] profile
  /// in Firestore (`users/{uid}`), enforcing unique user handles.
  Future<AppUser> signUp({
    required String handle,
    required String email,
    required String password,
  }) async {
    if (handle.replaceAll('@', '').trim().isEmpty) {
      throw const AuthServiceException('Please enter a valid user handle.');
    }

    final String cleanHandle = AppUser.normalizeHandle(handle);
    final String trimmedEmail = email.trim();
    // Track the newly created Auth user so we can roll it back if handle checks
    // or Firestore profile writes fail.
    User? createdUser;

    try {
      // Create the Firebase Auth account first so the Firestore uniqueness query
      // runs as an authenticated user under security rules.
      final UserCredential credential =
          await _auth.createUserWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );

      createdUser = credential.user;
      if (createdUser == null) {
        throw const AuthServiceException(
          'Could not create your account. Please try again.',
        );
      }

      // Enforce case-insensitive handle uniqueness via `handleLower`.
      final QuerySnapshot<Map<String, dynamic>> existingHandle = await _users
          .where('handleLower', isEqualTo: cleanHandle.toLowerCase())
          .limit(1)
          .get();

      if (existingHandle.docs.isNotEmpty) {
        await _rollbackCreatedUser(createdUser);
        createdUser = null;
        throw const AuthServiceException(
          'That user handle is already taken. Please choose another.',
        );
      }

      await createdUser.updateDisplayName(cleanHandle);

      final AppUser appUser = AppUser(
        uid: createdUser.uid,
        handle: cleanHandle,
        email: createdUser.email ?? trimmedEmail,
        createdAt: DateTime.now(),
      );

      // Persist the user profile under `users/{uid}` for profile & uniqueness lookups.
      await _users.doc(createdUser.uid).set(appUser.toMap());
      return appUser;
    } on FirebaseAuthException catch (e) {
      if (createdUser != null) await _rollbackCreatedUser(createdUser);
      throw AuthServiceException(_mapAuthError(e));
    } on FirebaseException catch (e) {
      if (createdUser != null) await _rollbackCreatedUser(createdUser);
      throw AuthServiceException(
        e.message?.trim().isNotEmpty == true
            ? e.message!.trim()
            : 'Could not save user profile. Please try again.',
      );
    } on AuthServiceException {
      rethrow;
    } catch (_) {
      if (createdUser != null) await _rollbackCreatedUser(createdUser);
      throw const AuthServiceException(
        'Unexpected error during sign up. Please try again.',
      );
    }
  }

  /// Deletes a newly created Firebase Auth user if sign-up fails before the
  /// Firestore profile is saved, falling back to sign-out if deletion fails.
  Future<void> _rollbackCreatedUser(User user) async {
    try {
      await user.delete();
    } catch (_) {
      try {
        await _auth.signOut();
      } catch (_) {}
    }
  }

  /// Signs in an existing user with email and password and returns their
  /// [AppUser] profile.
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final String trimmedEmail = email.trim();

    try {
      final UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );

      final User? user = credential.user;
      if (user == null) {
        throw const AuthServiceException(
          'Could not sign in. Please try again.',
        );
      }

      return await _loadOrCreateUserProfile(user);
    } on FirebaseAuthException catch (e) {
      throw AuthServiceException(_mapAuthError(e));
    } on FirebaseException catch (e) {
      throw AuthServiceException(
        e.message?.trim().isNotEmpty == true
            ? e.message!.trim()
            : 'Could not load your profile. Please try again.',
      );
    } on AuthServiceException {
      rethrow;
    } catch (_) {
      throw const AuthServiceException(
        'Unexpected error during login. Please try again.',
      );
    }
  }

  /// Sends a password reset email via Firebase Auth.
  Future<void> sendPasswordResetEmail({required String email}) async {
    final String trimmedEmail = email.trim();

    try {
      await _auth.sendPasswordResetEmail(email: trimmedEmail);
    } on FirebaseAuthException catch (e) {
      throw AuthServiceException(_mapAuthError(e));
    } catch (_) {
      throw const AuthServiceException(
        'Could not send reset email. Please try again.',
      );
    }
  }

  /// Signs the current user out of Firebase Auth.
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } on FirebaseAuthException catch (e) {
      throw AuthServiceException(_mapAuthError(e));
    } catch (_) {
      throw const AuthServiceException(
        'Could not log out. Please try again.',
      );
    }
    await _clearLocalCache();
  }

  Future<void> _clearLocalCache() async {
    try {
      await _firestore.terminate();
      await _firestore.clearPersistence();
    } catch (_) {}
  }

  /// Fetches `users/{uid}` from Firestore, or builds and backfills a fallback
  /// [AppUser] if the Firebase Auth account has no profile document yet.
  Future<AppUser> _loadOrCreateUserProfile(User user) async {
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _users.doc(user.uid).get();

    if (doc.exists && doc.data() != null) {
      return AppUser.fromMap(user.uid, doc.data()!);
    }

    final String email = user.email ?? '';
    final String fallbackHandle = (user.displayName ?? '').trim().isNotEmpty
        ? user.displayName!
        : (email.contains('@') ? email.split('@').first : 'cinedeb_user');

    final AppUser fallback = AppUser(
      uid: user.uid,
      handle: AppUser.normalizeHandle(fallbackHandle),
      email: email,
      createdAt: user.metadata.creationTime ?? DateTime.now(),
    );

    // Best-effort backfill if the user was created directly in Firebase Console.
    try {
      await _users.doc(user.uid).set(fallback.toMap());
    } catch (_) {
      // Ignore write failures here so sign-in still succeeds.
    }

    return fallback;
  }

  /// Maps Firebase Auth error codes (including newer `invalid-credential`)
  /// into readable messages for the UI.
  String _mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-not-found':
        return 'No account found with that email address.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return 'Incorrect email or password. Please try again.';
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Check your internet connection and try again.';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled in Firebase.';
      default:
        final String? msg = e.message?.trim();
        return (msg != null && msg.isNotEmpty)
            ? msg
            : 'Authentication failed. Please try again.';
    }
  }
}
