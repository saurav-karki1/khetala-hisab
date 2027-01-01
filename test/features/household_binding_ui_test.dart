import 'package:digital_khetala_hisab_kitab/data/auth/stub_auth_repository.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/services/household_binding_service.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/features/settings/screens/settings_screen.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';
import 'package:drift/drift.dart' as drift;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late StubAuthRepository stubAuth;

  const testHouseholdId = 'test-household-bind-ui';

  setUp(() async {
    db = AppDatabase.inMemory();
    stubAuth = StubAuthRepository();

    final householdDao = HouseholdDao(db);
    await householdDao.createHousehold(
      Household(
        id: testHouseholdId,
        name: 'Gita Agro Farm',
        ownerUserId: 'local-owner-01', // Unlinked initial state
        createdAt: DateTime.utc(2026, 1, 1),
        syncStatus: SyncStatus.synced,
      ),
    );
  });

  tearDown(() async {
    stubAuth.dispose();
    await db.close();
  });

  Widget createWidgetUnderTest() {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWith((ref) async => db),
        authRepositoryProvider.overrideWithValue(stubAuth),
        activeHouseholdIdProvider.overrideWith((ref) => testHouseholdId),
        householdBindingServiceProvider.overrideWithValue(
          HouseholdBindingService(db: db),
        ),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsScreen(),
      ),
    );
  }

  group('Household Linking UI Workflow', () {
    testWidgets(
      'does not show Link Household card when user is offline/guest',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pumpAndSettle();

        // Guest mode card is present
        expect(find.text('Offline / Guest Mode'), findsOneWidget);
        // Link Household card is NOT present
        expect(find.text('Link Household to Cloud'), findsNothing);
        expect(find.text('Link to My Account'), findsNothing);
      },
    );

    testWidgets(
      'does not show manual Link Household card when user is signed in (automatic linking)',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // Sign in user
        await stubAuth.signInWithEmailPassword(
          'gita@khetala.np',
          'password123',
        );

        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pumpAndSettle();

        // Signed in user displayed
        expect(find.textContaining('gita@khetala.np'), findsWidgets);
        // Manual Link Household card is removed per Requirement 3 (handled automatically)
        expect(find.text('Link Household to Cloud'), findsNothing);
        expect(find.text('Link to My Account'), findsNothing);
      },
    );

    testWidgets(
      'shows linked badge and cloud sync section when household is bound to owner',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final user = await stubAuth.signInWithEmailPassword(
          'gita@khetala.np',
          'password123',
        );

        // Bind household to this user (simulating auto-binding upon sign-in)
        await (db.update(
          db.households,
        )..where((t) => t.id.equals(testHouseholdId))).write(
          HouseholdsCompanion(
            ownerUserId: drift.Value(user.uid),
            syncStatus: const drift.Value('synced'),
          ),
        );

        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pumpAndSettle();

        // Verify Linked badge and Cloud Sync section with Sync Now button
        expect(find.text('Linked to Cloud (Owner)'), findsOneWidget);
        expect(find.text('Cloud Synchronization'), findsOneWidget);
        expect(find.text('Sync Now'), findsOneWidget);
      },
    );
  });
}
