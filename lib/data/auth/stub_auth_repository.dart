import 'dart:async';

import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/repositories/auth_repository.dart';

/// Offline/stub implementation of [AuthRepository] for development and tests.
///
/// This class simulates sign-in/sign-out state transitions using an in-process
/// [StreamController]. It never connects to Firebase or any remote service.
///
/// Invariants upheld:
/// - Initial state is `null` (offline/guest). No user is ever pre-authenticated.
/// - Signing in pushes an [AuthUser] with the given credentials.
/// - Signing out pushes `null`. Calling [signOut] when already signed out
///   is a no-op (idempotent).
/// - This class has zero knowledge of AppDatabase, DAOs, or household IDs.
///   It never reads or writes any SQLite record.
class StubAuthRepository implements AuthRepository {
  final _controller = StreamController<AuthUser?>.broadcast();
  AuthUser? _currentUser;

  @override
  Stream<AuthUser?> get authStateStream async* {
    // Emit the current state immediately upon subscription.
    yield _currentUser;
    yield* _controller.stream;
  }

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Future<AuthUser> signInWithEmailPassword(
    String email,
    String password,
  ) async {
    if (email.trim().isEmpty) {
      throw const AuthException('Email must not be empty');
    }
    if (password.isEmpty) {
      throw const AuthException('Password must not be empty');
    }
    final user = AuthUser(
      uid: 'stub-uid-${email.hashCode.abs()}',
      email: email.trim(),
      displayName: email.split('@').first,
      role: UserRole.owner,
    );
    _currentUser = user;
    _controller.add(user);
    return user;
  }

  @override
  Future<AuthUser> signUpWithEmailPassword(
    String email,
    String password,
  ) async {
    // Stub: sign-up behaves identically to sign-in for testing purposes.
    return signInWithEmailPassword(email, password);
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    final user = const AuthUser(
      uid: 'stub-google-uid-001',
      email: 'stub.google@example.com',
      displayName: 'Stub Google User',
      role: UserRole.owner,
    );
    _currentUser = user;
    _controller.add(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    if (_currentUser == null) return; // Already signed out — idempotent.
    _currentUser = null;
    _controller.add(null);
  }

  /// Provider IDs to simulate (defaults to `['password']`).
  List<String> stubProviders = ['password'];

  /// Test hook to simulate re-authentication failures.
  bool throwOnReauth = false;

  /// Test hook to set custom failure message.
  String? mockReauthError;

  @override
  List<String> get currentAuthProviders {
    if (_currentUser == null) return const [];
    return List.unmodifiable(stubProviders);
  }

  @override
  Future<void> reauthenticateWithPassword(String password) async {
    if (_currentUser == null) {
      throw const AuthException('No active authenticated user found');
    }
    if (throwOnReauth) {
      throw AuthException(mockReauthError ?? 'Incorrect email or password');
    }
    if (password.isEmpty || password == 'wrong-password') {
      throw const AuthException('Incorrect email or password');
    }
  }

  @override
  Future<void> reauthenticateWithGoogle() async {
    if (_currentUser == null) {
      throw const AuthException('No active authenticated user found');
    }
    if (throwOnReauth) {
      throw AuthException(
        mockReauthError ?? 'Google re-authentication was cancelled',
      );
    }
  }

  /// Releases the stream controller. Call this when the repository is no
  /// longer needed (e.g., in provider [onDispose] callbacks or test teardowns).
  void dispose() {
    _controller.close();
  }
}
