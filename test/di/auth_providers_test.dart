/// Provider-level tests for Task 5A.1 authentication domain.
///
/// Verifies:
/// 1. Initial auth state is offline/guest (null).
/// 2. Sign-in transitions currentUser to a non-null AuthUser.
/// 3. Sign-out resets currentUser to null.
/// 4. [activeHouseholdIdProvider] is NEVER mutated by auth state changes.
/// 5. [appDatabaseProvider] and [workerDaoProvider] remain usable while offline.
/// 6. [workerDaoProvider] remains usable after sign-out.
/// 7. [isAuthenticatedProvider] reflects auth state correctly.
library;

import 'package:digital_khetala_hisab_kitab/data/auth/stub_auth_repository.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/repositories/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// ---------------------------------------------------------------------------
// Fixture helpers
// ---------------------------------------------------------------------------

/// Builds a [ProviderContainer] with an in-memory DB and a fresh
/// [StubAuthRepository] so tests are fully isolated.
ProviderContainer makeContainer() {
  final db = AppDatabase.inMemory();
  final stub = StubAuthRepository();

  final container = ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWith((ref) async {
        ref.onDispose(db.close);
        return db;
      }),
      authRepositoryProvider.overrideWith((ref) {
        ref.onDispose(stub.dispose);
        return stub;
      }),
    ],
  );
  return container;
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  // ─────────────────────────────────────────────────────────────────────────
  // 1. Initial state — offline/guest
  // ─────────────────────────────────────────────────────────────────────────

  group('Initial auth state — offline/guest', () {
    test('currentUserProvider is null before any sign-in', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      // Wait for the stream to settle.
      await container.read(authStateProvider.future);

      final user = container.read(currentUserProvider);
      expect(user, isNull, reason: 'No user should be signed in by default');
    });

    test('isAuthenticatedProvider is false before any sign-in', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      await container.read(authStateProvider.future);

      expect(container.read(isAuthenticatedProvider), isFalse);
    });

    test('authStateProvider emits null as first event', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      final repo = container.read(authRepositoryProvider);
      final firstEvent = await repo.authStateStream.first;
      expect(firstEvent, isNull);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 2. Sign-in transition
  // ─────────────────────────────────────────────────────────────────────────

  group('Sign-in state transition', () {
    test('currentUser is non-null after email/password sign-in', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      final repo = container.read(authRepositoryProvider);
      final user = await repo.signInWithEmailPassword(
        'hari@farm.np',
        'secret123',
      );

      expect(user, isA<AuthUser>());
      expect(user.email, equals('hari@farm.np'));
      expect(user.role, equals(UserRole.owner));
      expect(repo.currentUser, equals(user));
    });

    test('currentUser is non-null after Google sign-in', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      final repo = container.read(authRepositoryProvider);
      final user = await repo.signInWithGoogle();

      expect(user, isA<AuthUser>());
      expect(user.uid, isNotEmpty);
      expect(repo.currentUser, equals(user));
    });

    test('authStateStream emits the signed-in user', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      final repo = container.read(authRepositoryProvider);

      // Collect stream events: skip the initial null.
      final events = <AuthUser?>[];
      final subscription = repo.authStateStream.listen(events.add);
      addTearDown(subscription.cancel);

      await repo.signInWithEmailPassword('sita@farm.np', 'pass456');

      // Give the stream time to emit.
      await Future<void>.delayed(Duration.zero);

      expect(events, contains(isA<AuthUser>()));
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 3. Sign-out transition
  // ─────────────────────────────────────────────────────────────────────────

  group('Sign-out state transition', () {
    test('currentUser is null after sign-out', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      final repo = container.read(authRepositoryProvider);
      await repo.signInWithEmailPassword('hari@farm.np', 'secret123');
      expect(repo.currentUser, isNotNull);

      await repo.signOut();
      expect(repo.currentUser, isNull);
    });

    test(
      'sign-out when already signed out does not throw (idempotent)',
      () async {
        final container = makeContainer();
        addTearDown(container.dispose);

        final repo = container.read(authRepositoryProvider);
        // Already offline — calling signOut must succeed silently.
        await expectLater(repo.signOut(), completes);
      },
    );

    test('authStateStream emits null after sign-out', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      final repo = container.read(authRepositoryProvider);

      await repo.signInWithEmailPassword('a@b.np', 'pw');
      expect(repo.currentUser, isNotNull);

      await repo.signOut();
      // Allow all microtasks and stream deliveries to flush.
      await Future<void>.delayed(Duration.zero);

      // Verify via the synchronous currentUser getter — the definitive state.
      expect(
        repo.currentUser,
        isNull,
        reason: 'currentUser must be null after sign-out',
      );

      // Also verify stream emits null by taking the next event directly.
      final nextEvent = await repo.authStateStream.first.timeout(
        const Duration(seconds: 2),
      );
      expect(
        nextEvent,
        isNull,
        reason: 'authStateStream first event after sign-out must be null',
      );
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 4. activeHouseholdIdProvider is NEVER mutated by auth changes
  // ─────────────────────────────────────────────────────────────────────────

  group('Household isolation — auth must not touch household ID', () {
    test(
      'activeHouseholdIdProvider equals kDefaultHouseholdId before sign-in',
      () {
        final container = makeContainer();
        addTearDown(container.dispose);

        expect(
          container.read(activeHouseholdIdProvider),
          equals(kDefaultHouseholdId),
        );
      },
    );

    test('activeHouseholdIdProvider unchanged after sign-in', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      final before = container.read(activeHouseholdIdProvider);

      final repo = container.read(authRepositoryProvider);
      await repo.signInWithEmailPassword('x@y.np', 'pw');

      final after = container.read(activeHouseholdIdProvider);
      expect(after, equals(before));
      expect(after, equals(kDefaultHouseholdId));
    });

    test('activeHouseholdIdProvider unchanged after sign-out', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      final repo = container.read(authRepositoryProvider);
      await repo.signInWithEmailPassword('x@y.np', 'pw');
      await repo.signOut();

      expect(
        container.read(activeHouseholdIdProvider),
        equals(kDefaultHouseholdId),
      );
    });

    test(
      'full sign-in → sign-out cycle leaves household ID untouched',
      () async {
        final container = makeContainer();
        addTearDown(container.dispose);

        final householdId = container.read(activeHouseholdIdProvider);

        final repo = container.read(authRepositoryProvider);
        await repo.signInWithEmailPassword('a@b.np', 'pw1');
        await repo.signOut();
        await repo.signInWithGoogle();
        await repo.signOut();

        expect(container.read(activeHouseholdIdProvider), equals(householdId));
      },
    );
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 5 & 6. Database providers remain usable while offline and after sign-out
  // ─────────────────────────────────────────────────────────────────────────

  group('Database providers — usable offline and after sign-out', () {
    test('appDatabaseProvider resolves while no user is signed in', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      // currentUser is null (offline).
      expect(container.read(currentUserProvider), isNull);

      // Database must still be accessible.
      final db = await container.read(appDatabaseProvider.future);
      expect(db, isA<AppDatabase>());
    });

    test('workerDaoProvider is accessible while offline', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      await container.read(appDatabaseProvider.future);

      expect(container.read(currentUserProvider), isNull);
      expect(container.read(workerDaoProvider), isA<WorkerDao>());
    });

    test('workerDaoProvider is accessible after sign-out', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      await container.read(appDatabaseProvider.future);

      final repo = container.read(authRepositoryProvider);
      await repo.signInWithEmailPassword('hari@farm.np', 'pw');
      await repo.signOut();

      expect(container.read(currentUserProvider), isNull);

      // DAO must still work — sign-out must not close or invalidate the DB.
      expect(container.read(workerDaoProvider), isA<WorkerDao>());
    });

    test(
      'multiple sign-in/out cycles do not break workerDaoProvider',
      () async {
        final container = makeContainer();
        addTearDown(container.dispose);

        await container.read(appDatabaseProvider.future);
        final repo = container.read(authRepositoryProvider);

        for (var i = 0; i < 3; i++) {
          await repo.signInWithEmailPassword('user$i@farm.np', 'pw');
          await repo.signOut();
          expect(container.read(workerDaoProvider), isA<WorkerDao>());
        }
      },
    );
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 7. isAuthenticatedProvider
  // ─────────────────────────────────────────────────────────────────────────

  group('isAuthenticatedProvider', () {
    test('is false while offline', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      await container.read(authStateProvider.future);
      expect(container.read(isAuthenticatedProvider), isFalse);
    });

    test('is true after sign-in', () async {
      final container = makeContainer();
      addTearDown(container.dispose);

      final repo = container.read(authRepositoryProvider);
      await repo.signInWithEmailPassword('a@b.np', 'pw');
      await container.read(authStateProvider.future);

      // Re-read after state has settled via the StreamProvider.
      // The stub emits synchronously so we just need a microtask boundary.
      await Future<void>.delayed(Duration.zero);

      expect(container.read(isAuthenticatedProvider), isTrue);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // 8. AuthRepository interface type check
  // ─────────────────────────────────────────────────────────────────────────

  group('authRepositoryProvider — type', () {
    test('returns an AuthRepository instance', () {
      final container = makeContainer();
      addTearDown(container.dispose);

      expect(container.read(authRepositoryProvider), isA<AuthRepository>());
    });

    test('stub implementation is a StubAuthRepository', () {
      final container = makeContainer();
      addTearDown(container.dispose);

      expect(container.read(authRepositoryProvider), isA<StubAuthRepository>());
    });
  });
}
