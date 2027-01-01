import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:digital_khetala_hisab_kitab/core/navigation/app_router.dart';
import 'package:digital_khetala_hisab_kitab/core/theme/app_theme.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

Widget _createTestNavApp({
  required AppDatabase db,
  Locale locale = const Locale('en'),
  required dynamic router,
}) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWith((ref) async => db),
      activeHouseholdIdProvider.overrideWith((ref) => 'hh-nav-test'),
    ],
    child: MaterialApp.router(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      routerConfig: router,
    ),
  );
}

Future<void> _flush(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('Bottom Navigation (P-11) & Screen Responsiveness Tests', () {
    const testHouseholdId = 'hh-nav-test';

    testWidgets(
      'Renders all 5 destinations with concise labels on narrow 360px screen without overflow',
      (WidgetTester tester) async {
        // Configure narrow screen (360x640 typical entry Android phone)
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        final now = DateTime.now().toUtc();
        await HouseholdDao(db).createHousehold(
          Household(id: testHouseholdId, name: 'Hilltop Farm', createdAt: now),
        );

        final router = createAppRouter();
        await tester.pumpWidget(_createTestNavApp(db: db, router: router));
        await tester.pumpAndSettle();

        // Verify all 5 navigation destinations exist and are visible
        expect(find.byType(NavigationDestination), findsNWidgets(5));
        expect(find.text('Dashboard'), findsOneWidget);
        expect(find.text('Workers'), findsOneWidget);
        expect(
          find.text('Work Types'),
          findsOneWidget,
        ); // Concise label (no wrapping)
        expect(find.text('Transactions'), findsOneWidget);
        expect(find.text('Settings'), findsOneWidget);

        // Verify zero render overflows
        expect(tester.takeException(), isNull);

        await _flush(tester);
      },
    );

    testWidgets(
      'Navigation works smoothly across all 5 destinations and back button returns to Dashboard',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        final now = DateTime.now().toUtc();
        await HouseholdDao(db).createHousehold(
          Household(id: testHouseholdId, name: 'Hilltop Farm', createdAt: now),
        );

        final router = createAppRouter();
        await tester.pumpWidget(_createTestNavApp(db: db, router: router));
        await tester.pumpAndSettle();

        // 1. Initial destination is Dashboard (index 0)
        final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
        expect(navBar.selectedIndex, equals(0));

        // 2. Navigate to Workers (index 1)
        await tester.tap(find.byIcon(Icons.people_outline));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          equals(1),
        );
        expect(find.text('No workers registered yet.'), findsOneWidget);

        // 3. Navigate to Work Types (index 2)
        await tester.tap(find.byIcon(Icons.grass_outlined));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          equals(2),
        );
        expect(find.text('Add Work Type'), findsWidgets);

        // 4. Navigate to Transactions (index 3; Produce Management is temporarily commented out)
        await tester.tap(find.byIcon(Icons.receipt_long_outlined));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          equals(3),
        );
        expect(find.text('Transaction History'), findsOneWidget);

        // 5. Navigate to Settings (index 4)
        await tester.tap(find.byIcon(Icons.settings_outlined));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          equals(4),
        );
        expect(find.text('Settings'), findsWidgets);

        // 6. Test Android system back navigation from Settings (index 4) -> must return to Dashboard (index 0)
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          equals(0),
        );

        await _flush(tester);
      },
    );

    testWidgets('Renders Nepali navigation destinations with concise labels', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final now = DateTime.now().toUtc();
      await HouseholdDao(db).createHousehold(
        Household(id: testHouseholdId, name: 'Hilltop Farm', createdAt: now),
      );

      final router = createAppRouter();
      await tester.pumpWidget(
        _createTestNavApp(db: db, locale: const Locale('ne'), router: router),
      );
      await tester.pumpAndSettle();

      // Verify Nepali concise labels in navigation bar
      expect(find.text('ड्यासबोर्ड'), findsOneWidget);
      expect(find.text('कामदारहरू'), findsOneWidget);
      expect(find.text('काम प्रकार'), findsOneWidget); // Concise Nepali label
      expect(find.text('कारोबार'), findsOneWidget);
      expect(find.text('सेटिङ'), findsOneWidget);

      expect(tester.takeException(), isNull);

      await _flush(tester);
    });
  });
}
