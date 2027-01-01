import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/repositories/auth_repository.dart';

/// Firebase-backed implementation of [AuthRepository].
///
/// Supports email/password and Google Sign-In via Firebase Auth.
///
/// Invariants upheld (same as [StubAuthRepository]):
/// 1. Initial stream state reflects the Firebase Auth persisted session.
///    If no session is cached, the first event is `null`.
/// 2. Signing out never modifies SQLite records, the household ID, or any
///    local financial data — it only clears the Firebase Auth session.
/// 3. [signOut] is idempotent: calling it when already signed out succeeds.
/// 4. All Firebase Auth errors are mapped to [AuthException] so callers
///    never need to import `firebase_auth` directly.
class FirebaseAuthRepository implements AuthRepository {
  final fb.FirebaseAuth _auth;
  final GoogleSignIn _googleSignIn;

  FirebaseAuthRepository({fb.FirebaseAuth? auth, GoogleSignIn? googleSignIn})
    : _auth = auth ?? fb.FirebaseAuth.instance,
      _googleSignIn = googleSignIn ?? GoogleSignIn();

  /// Maps a Firebase [fb.User] to our domain [AuthUser].
  ///
  /// In this domain, household membership role (owner vs member) is stored in
  /// SQLite and Firestore HouseholdUsers — not inferred from Firebase Auth tokens.
  /// AuthUser defaults to [UserRole.owner] as an initial placeholder until
  /// a specific household membership record is resolved.
  static AuthUser _toAuthUser(fb.User firebaseUser) {
    return AuthUser(
      uid: firebaseUser.uid,
      email: firebaseUser.email,
      displayName: firebaseUser.displayName,
      role: UserRole.owner, // Resolved via household membership
    );
  }

  @override
  Stream<AuthUser?> get authStateStream async* {
    // Emit the current cached state immediately upon subscription, satisfying
    // the AuthRepository invariant so the first await resolves synchronously.
    yield currentUser;
    yield* _auth.authStateChanges().map(
      (user) => user == null ? null : _toAuthUser(user),
    );
  }

  @override
  AuthUser? get currentUser {
    final user = _auth.currentUser;
    return user == null ? null : _toAuthUser(user);
  }

  @override
  Future<AuthUser> signInWithEmailPassword(
    String email,
    String password,
  ) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException('Sign-in succeeded but no user was returned');
      }
      return _toAuthUser(user);
    } on fb.FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseCode(e.code), cause: e);
    } catch (e) {
      throw AuthException('Sign-in failed', cause: e);
    }
  }

  @override
  Future<AuthUser> signUpWithEmailPassword(
    String email,
    String password,
  ) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException(
          'Registration succeeded but no user was returned',
        );
      }
      return _toAuthUser(user);
    } on fb.FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseCode(e.code), cause: e);
    } catch (e) {
      throw AuthException('Registration failed', cause: e);
    }
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    try {
      final googleAccount = await _googleSignIn.signIn();
      if (googleAccount == null) {
        // User cancelled the sign-in flow.
        throw const AuthException('Google sign-in was cancelled');
      }
      final googleAuth = await googleAccount.authentication;
      final credential = fb.GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final userCredential = await _auth.signInWithCredential(credential);
      final user = userCredential.user;
      if (user == null) {
        throw const AuthException(
          'Google sign-in succeeded but no user was returned',
        );
      }
      return _toAuthUser(user);
    } on fb.FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseCode(e.code), cause: e);
    } on PlatformException catch (e) {
      if (e.code == 'sign_in_canceled' || e.code == '12501') {
        throw const AuthException('Google sign-in was cancelled');
      } else if (e.code == 'network_error' || e.code == '7') {
        throw AuthException(
          'Network error during Google sign-in. Check your connection.',
          cause: e,
        );
      } else if (e.code == '10' || e.code == '12500') {
        throw AuthException(
          'Google Sign-In configuration error ($e.code). Ensure SHA fingerprints and Google Play Services are up to date.',
          cause: e,
        );
      }
      throw AuthException('Google sign-in failed (${e.code}): ${e.message ?? ''}', cause: e);
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException('Google sign-in failed', cause: e);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      // Sign out from Google first if a Google session is active, so
      // the next sign-in shows the account chooser rather than auto-signing in.
      if (await _googleSignIn.isSignedIn()) {
        await _googleSignIn.signOut();
      }
      await _auth.signOut();
    } on fb.FirebaseAuthException catch (e) {
      throw AuthException('Sign-out failed', cause: e);
    }
  }

  @override
  List<String> get currentAuthProviders {
    final user = _auth.currentUser;
    if (user == null) return const [];
    return user.providerData.map((p) => p.providerId).toList();
  }

  @override
  Future<void> reauthenticateWithPassword(String password) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw const AuthException('No active authenticated user with email found');
    }
    if (password.isEmpty) {
      throw const AuthException('Password must not be empty');
    }
    try {
      final credential = fb.EmailAuthProvider.credential(
        email: user.email!,
        password: password,
      );
      await user.reauthenticateWithCredential(credential);
    } on fb.FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseCode(e.code), cause: e);
    } catch (e) {
      throw AuthException('Password re-authentication failed', cause: e);
    }
  }

  @override
  Future<void> reauthenticateWithGoogle() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthException('No active authenticated user found');
    }
    try {
      final googleAccount = await _googleSignIn.signIn();
      if (googleAccount == null) {
        throw const AuthException('Google re-authentication was cancelled');
      }
      final googleAuth = await googleAccount.authentication;
      final credential = fb.GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      await user.reauthenticateWithCredential(credential);
    } on fb.FirebaseAuthException catch (e) {
      throw AuthException(mapFirebaseCode(e.code), cause: e);
    } on PlatformException catch (e) {
      if (e.code == 'sign_in_canceled' || e.code == '12501') {
        throw const AuthException('Google re-authentication was cancelled');
      }
      throw AuthException(
        'Google re-authentication failed (${e.code}): ${e.message ?? ''}',
        cause: e,
      );
    } on AuthException {
      rethrow;
    } catch (e) {
      throw AuthException('Google re-authentication failed', cause: e);
    }
  }

  /// Translates Firebase Auth error codes to human-readable messages.
  static String mapFirebaseCode(String code) {
    switch (code) {
      case 'user-not-found':
        return 'No account found for this email address';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password';
      case 'email-already-in-use':
        return 'An account already exists for this email';
      case 'weak-password':
        return 'Password is too weak — use at least 6 characters';
      case 'invalid-email':
        return 'The email address is not valid';
      case 'user-disabled':
        return 'This account has been disabled';
      case 'too-many-requests':
        return 'Too many attempts — please wait before trying again';
      case 'network-request-failed':
        return 'Network error — check your connection';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled';
      default:
        return 'Authentication error ($code)';
    }
  }
}
