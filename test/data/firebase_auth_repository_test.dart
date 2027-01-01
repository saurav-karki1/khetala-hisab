import 'package:digital_khetala_hisab_kitab/data/auth/firebase_auth_repository.dart';
import 'package:digital_khetala_hisab_kitab/domain/repositories/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FirebaseAuthRepository - Error Code Mapping', () {
    test('maps user-not-found to friendly message', () {
      expect(
        FirebaseAuthRepository.mapFirebaseCode('user-not-found'),
        equals('No account found for this email address'),
      );
    });

    test('maps wrong-password and invalid-credential to friendly message', () {
      expect(
        FirebaseAuthRepository.mapFirebaseCode('wrong-password'),
        equals('Incorrect email or password'),
      );
      expect(
        FirebaseAuthRepository.mapFirebaseCode('invalid-credential'),
        equals('Incorrect email or password'),
      );
    });

    test('maps email-already-in-use to friendly message', () {
      expect(
        FirebaseAuthRepository.mapFirebaseCode('email-already-in-use'),
        equals('An account already exists for this email'),
      );
    });

    test('maps weak-password to friendly message', () {
      expect(
        FirebaseAuthRepository.mapFirebaseCode('weak-password'),
        equals('Password is too weak — use at least 6 characters'),
      );
    });

    test('maps invalid-email to friendly message', () {
      expect(
        FirebaseAuthRepository.mapFirebaseCode('invalid-email'),
        equals('The email address is not valid'),
      );
    });

    test('maps user-disabled to friendly message', () {
      expect(
        FirebaseAuthRepository.mapFirebaseCode('user-disabled'),
        equals('This account has been disabled'),
      );
    });

    test('maps too-many-requests to friendly message', () {
      expect(
        FirebaseAuthRepository.mapFirebaseCode('too-many-requests'),
        equals('Too many attempts — please wait before trying again'),
      );
    });

    test('maps network-request-failed to friendly message', () {
      expect(
        FirebaseAuthRepository.mapFirebaseCode('network-request-failed'),
        equals('Network error — check your connection'),
      );
    });

    test('maps operation-not-allowed to friendly message', () {
      expect(
        FirebaseAuthRepository.mapFirebaseCode('operation-not-allowed'),
        equals('This sign-in method is not enabled'),
      );
    });

    test('maps unknown error code with fallback template', () {
      expect(
        FirebaseAuthRepository.mapFirebaseCode('unknown-error-xyz'),
        equals('Authentication error (unknown-error-xyz)'),
      );
    });
  });

  group('AuthException toString formatting', () {
    test('formats message correctly without cause', () {
      const ex = AuthException('Invalid login');
      expect(ex.toString(), equals('AuthException: Invalid login'));
      expect(ex.message, equals('Invalid login'));
      expect(ex.cause, isNull);
    });

    test('formats message correctly with cause', () {
      final cause = Exception('Connection timeout');
      final ex = AuthException('Network failure', cause: cause);
      expect(
        ex.toString(),
        equals(
          'AuthException: Network failure (cause: Exception: Connection timeout)',
        ),
      );
      expect(ex.cause, equals(cause));
    });
  });
}
