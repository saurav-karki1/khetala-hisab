import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';

/// Abstract contract for authentication operations.
///
/// Implementations must satisfy the following invariants:
///
/// 1. **Offline first**: The initial state is always `null` (no signed-in
///    user). Offline use must work without ever calling [signInWithEmailPassword],
///    [signUpWithEmailPassword], or [signInWithGoogle].
///
/// 2. **Isolation**: Signing in or out must never modify, clear, reassign, or
///    recreate local SQLite records, the household ID, or any financial data.
///    Authentication is a pure overlay on top of the local database.
///
/// 3. **Idempotent sign-out**: Calling [signOut] when already signed out must
///    complete without throwing.
abstract interface class AuthRepository {
  /// A stream that emits the current [AuthUser] whenever authentication
  /// state changes. Emits `null` when the user is signed out or offline.
  ///
  /// The stream must emit immediately upon subscription with the current
  /// state so that the first `await` resolves without waiting for an event.
  Stream<AuthUser?> get authStateStream;

  /// The synchronously available current user, or `null` if signed out /
  /// offline. May return `null` before the async sign-in resolves.
  AuthUser? get currentUser;

  /// Signs in with an email address and password.
  ///
  /// Throws [AuthException] on invalid credentials or network errors.
  Future<AuthUser> signInWithEmailPassword(String email, String password);

  /// Creates a new account with an email address and password, then signs in.
  ///
  /// Throws [AuthException] if the email is already registered or the
  /// password fails validation.
  Future<AuthUser> signUpWithEmailPassword(String email, String password);

  /// Launches the Google Sign-In flow and returns the signed-in user.
  ///
  /// Throws [AuthException] if the flow is cancelled or fails.
  Future<AuthUser> signInWithGoogle();

  /// Signs out the current user.
  ///
  /// The [authStateStream] will emit `null` after this completes.
  /// The local household ID and all SQLite records remain unchanged.
  Future<void> signOut();

  /// Returns the list of provider IDs for the currently signed-in user
  /// (e.g. `['password']`, `['google.com']`), or empty if signed out.
  List<String> get currentAuthProviders;

  /// Re-authenticates the currently signed-in user using their password.
  ///
  /// Throws [AuthException] on invalid credentials, network errors, or
  /// if no signed-in user exists.
  Future<void> reauthenticateWithPassword(String password);

  /// Re-authenticates the currently signed-in user using Google Sign-In.
  ///
  /// Throws [AuthException] on cancellation, credential mismatch, network errors,
  /// or if no signed-in user exists.
  Future<void> reauthenticateWithGoogle();
}

/// Thrown by [AuthRepository] implementations when an authentication
/// operation cannot complete.
class AuthException implements Exception {
  final String message;
  final Object? cause;

  const AuthException(this.message, {this.cause});

  @override
  String toString() =>
      'AuthException: $message'
      '${cause != null ? ' (cause: $cause)' : ''}';
}
