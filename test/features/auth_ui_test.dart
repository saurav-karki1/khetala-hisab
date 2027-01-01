import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:digital_khetala_hisab_kitab/core/navigation/app_router.dart';
import 'package:digital_khetala_hisab_kitab/data/auth/stub_auth_repository.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/repositories/auth_repository.dart';
import 'package:digital_khetala_hisab_kitab/main.dart';

class FailingAuthRepository extends StubAuthRepository {
  final String failureMessage;

  FailingAuthRepository({required this.failureMessage});

  @override
  Future<AuthUser> signInWithEmailPassword(
    String email,
    String password,
  ) async {
    throw AuthException(failureMessage);
  }

  @override
  Future<AuthUser> signInWithGoogle() async {
    throw AuthException(failureMessage);
  }
}

Widget _createAuthTestApp({
  required AppDatabase db,
  required AuthRepository authRepo,
  String initialLocation = '/login',
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWith((ref) async {
        ref.onDispose(db.close);
        return db;
      }),
      authRepositoryProvider.overrideWith((ref) => authRepo),
      localeProvider.overrideWith((ref) => locale),
    ],
    child: DigitalKhetalaApp(
      router: createAppRouter(initialLocation: initialLocation),
    ),
  );
}

Future<void> _seedHousehold(AppDatabase db) async {
  final now = DateTime.now().toUtc();
  await HouseholdDao(db).createHousehold(
    Household(id: kDefaultHouseholdId, name: 'Test Farm', createdAt: now),
  );
}

Future<void> _flush(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  const testHouseholdId = kDefaultHouseholdId;

  group('Authentication UI Tests', () {
    testWidgets('Sign-in form validation displays proper error messages', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.inMemory();
      final authRepo = StubAuthRepository();
      addTearDown(() {
        db.close();
        authRepo.dispose();
      });

      await tester.pumpWidget(
        _createAuthTestApp(
          db: db,
          authRepo: authRepo,
          initialLocation: '/login',
        ),
      );
      await tester.pumpAndSettle();

      // Tap Sign In with empty fields
      final signInButtonFinder = find.widgetWithText(FilledButton, 'Sign In');
      expect(signInButtonFinder, findsOneWidget);
      await tester.tap(signInButtonFinder);
      await tester.pumpAndSettle();

      // Required validation
      expect(find.text('This field is required'), findsNWidgets(2));

      // Enter invalid email
      final emailField = find.widgetWithText(TextFormField, 'Email Address');
      await tester.enterText(emailField, 'invalid-email');
      await tester.tap(signInButtonFinder);
      await tester.pumpAndSettle();
      expect(find.text('Please enter a valid email address'), findsOneWidget);

      // Enter short password
      final passwordField = find.widgetWithText(TextFormField, 'Password');
      await tester.enterText(passwordField, '123');
      await tester.tap(signInButtonFinder);
      await tester.pumpAndSettle();
      expect(
        find.text('Password must be at least 6 characters'),
        findsOneWidget,
      );

      await _flush(tester);
    });

    testWidgets('Sign-in failure displays error message banner', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.inMemory();
      final failingAuthRepo = FailingAuthRepository(
        failureMessage: 'Incorrect email or password',
      );
      addTearDown(() {
        db.close();
        failingAuthRepo.dispose();
      });

      await tester.pumpWidget(
        _createAuthTestApp(
          db: db,
          authRepo: failingAuthRepo,
          initialLocation: '/login',
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email Address'),
        'farmer@farm.np',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'validPassword123',
      );

      final signInButton = find.widgetWithText(FilledButton, 'Sign In');
      await tester.tap(signInButton);
      await tester.pumpAndSettle();

      expect(find.text('Incorrect email or password'), findsOneWidget);

      await _flush(tester);
    });

    testWidgets('Successful sign-in navigates to Dashboard', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.inMemory();
      final authRepo = StubAuthRepository();
      addTearDown(() {
        db.close();
        authRepo.dispose();
      });

      await _seedHousehold(db);

      await tester.pumpWidget(
        _createAuthTestApp(
          db: db,
          authRepo: authRepo,
          initialLocation: '/login',
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email Address'),
        'farmer@khetala.np',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'password123',
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
      await tester.pumpAndSettle();

      // Navigated to Dashboard
      expect(find.text('Dashboard'), findsWidgets);
      expect(authRepo.currentUser?.email, equals('farmer@khetala.np'));

      await _flush(tester);
    });

    testWidgets(
      'Registration screen validates passwords and password mismatch',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.inMemory();
        final authRepo = StubAuthRepository();
        addTearDown(() {
          db.close();
          authRepo.dispose();
        });

        await _seedHousehold(db);

        await tester.pumpWidget(
          _createAuthTestApp(
            db: db,
            authRepo: authRepo,
            initialLocation: '/register',
          ),
        );
        await tester.pumpAndSettle();

        // Mismatched passwords
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email Address'),
          'new@farm.np',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password'),
          'secret123',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Confirm Password'),
          'different123',
        );

        await tester.tap(find.widgetWithText(FilledButton, 'Create Account'));
        await tester.pumpAndSettle();

        expect(find.text('Passwords do not match'), findsOneWidget);

        // Correct matching password
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Confirm Password'),
          'secret123',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Create Account'));
        await tester.pumpAndSettle();

        // Successful registration lands on Dashboard
        expect(find.text('Dashboard'), findsWidgets);
        expect(authRepo.currentUser?.email, equals('new@farm.np'));

        await _flush(tester);
      },
    );

    testWidgets(
      'Continue Offline bypasses sign-in and preserves local records access',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.inMemory();
        final authRepo = StubAuthRepository();
        addTearDown(() {
          db.close();
          authRepo.dispose();
        });

        // Seed local household and worker
        final now = DateTime.now().toUtc();
        await HouseholdDao(db).createHousehold(
          Household(id: testHouseholdId, name: 'Local Farm', createdAt: now),
        );
        await WorkerDao(db).insertWorkerWithAudit(
          Worker(
            id: 'w-offline-1',
            householdId: testHouseholdId,
            name: 'Shyam Bahadur',
            createdAt: now,
            clientId: 'w-c-1',
          ),
          AuditEvent(
            id: 'aud-1',
            householdId: testHouseholdId,
            entityType: 'Worker',
            entityId: 'w-offline-1',
            action: AuditAction.create,
            performedBy: 'offline-test',
            timestamp: now,
          ),
        );

        await tester.pumpWidget(
          _createAuthTestApp(
            db: db,
            authRepo: authRepo,
            initialLocation: '/login',
          ),
        );
        await tester.pumpAndSettle();

        // Tap Continue Offline in AppBar actions
        final continueOfflineFinder = find.widgetWithText(
          TextButton,
          'Continue Offline',
        );
        expect(continueOfflineFinder, findsOneWidget);
        await tester.tap(continueOfflineFinder);
        await tester.pumpAndSettle();

        // Arrives at Dashboard
        expect(find.text('Dashboard'), findsWidgets);
        expect(authRepo.currentUser, isNull); // User remains guest

        // Navigate to Workers tab
        await tester.tap(find.byIcon(Icons.people_outline));
        await tester.pumpAndSettle();

        // Worker created offline is accessible
        expect(find.text('Shyam Bahadur'), findsOneWidget);

        await _flush(tester);
      },
    );

    testWidgets(
      'Settings screen shows session state and handles sign-out safely',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.inMemory();
        final authRepo = StubAuthRepository();
        addTearDown(() {
          db.close();
          authRepo.dispose();
        });

        await _seedHousehold(db);

        // Pre-authenticate user
        await authRepo.signInWithEmailPassword('ram@khetala.np', 'secret123');

        await tester.pumpWidget(
          _createAuthTestApp(
            db: db,
            authRepo: authRepo,
            initialLocation: '/settings',
          ),
        );
        await tester.pumpAndSettle();

        // Verify signed in state is visible
        expect(find.text('Account & Sync Session'), findsOneWidget);
        expect(find.textContaining('ram@khetala.np'), findsWidgets);
        expect(find.widgetWithText(OutlinedButton, 'Sign Out'), findsOneWidget);

        // Tap Sign Out
        await tester.tap(find.widgetWithText(OutlinedButton, 'Sign Out'));
        await tester.pumpAndSettle();

        // Confirmation dialog appears
        expect(
          find.text(
            'Signing out will not delete your local records or change your local household.',
          ),
          findsOneWidget,
        );

        // Confirm sign out in dialog
        final confirmButtonFinder = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Sign Out'),
        );
        await tester.tap(confirmButtonFinder);
        await tester.pumpAndSettle();

        // Successfully signed out
        expect(authRepo.currentUser, isNull);
        expect(find.text('Offline / Guest Mode'), findsOneWidget);
        expect(
          find.text('All records are stored locally on this device.'),
          findsOneWidget,
        );
        expect(find.widgetWithText(FilledButton, 'Sign In'), findsOneWidget);

        await _flush(tester);
      },
    );
  });
}
