import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:digital_khetala_hisab_kitab/core/navigation/app_router.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_type_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/main.dart';

Widget _createApp({
  required AppDatabase db,
  required GoRouter router,
  Locale locale = const Locale('en'),
}) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWith((ref) async {
        ref.onDispose(db.close);
        return db;
      }),
      localeProvider.overrideWith((ref) => locale),
    ],
    child: DigitalKhetalaApp(router: router),
  );
}

Future<void> _seedBaseData(AppDatabase db) async {
  final now = DateTime.now().toUtc();
  await HouseholdDao(db).createHousehold(
    Household(id: kDefaultHouseholdId, name: 'Test Farm', createdAt: now),
  );

  await WorkerDao(db).insertWorkerWithAudit(
    Worker(
      id: 'w-1',
      householdId: kDefaultHouseholdId,
      name: 'Ram',
      openingBalance: Money.zero,
      createdAt: now,
      clientId: 'c-w1',
    ),
    AuditEvent(
      id: 'a-w1',
      householdId: kDefaultHouseholdId,
      entityType: 'Worker',
      entityId: 'w-1',
      action: AuditAction.create,
      performedBy: 'test',
      timestamp: now,
    ),
  );
}

Future<void> _seedWorkType(AppDatabase db, WorkType wt) async {
  await WorkTypeDao(db).insertWorkTypeWithAudit(
    wt,
    AuditEvent(
      id: 'a-${wt.id}',
      householdId: kDefaultHouseholdId,
      entityType: 'WorkType',
      entityId: wt.id,
      action: AuditAction.create,
      performedBy: 'test',
      timestamp: DateTime.now().toUtc(),
    ),
  );
}

void main() {
  testWidgets(
    'Long work type name renders without overflow on 360px phone screen',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedBaseData(db);
      await _seedWorkType(
        db,
        WorkType(
          id: 'wt-long',
          householdId: kDefaultHouseholdId,
          nameEn: 'Tea / Crop Picking and Sorting',
          nameNe: 'चिया टिप्ने र छान्ने काम',
          defaultRate: Money.fromRupees(1000),
          unitLabelEn: 'Day',
          unitLabelNe: 'दिन',
          clientId: 'c-wt-long',
        ),
      );

      final router = createAppRouter();
      await tester.pumpWidget(_createApp(db: db, router: router));
      await tester.pumpAndSettle();

      router.push('/work-entries/record?workerId=w-1');
      await tester.pumpAndSettle();

      // Check after opening RecordWorkScreen
      await tester.tap(find.text('Select Work Type'));
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('Tea / Crop Picking'));
      await tester.pumpAndSettle();

      expect(find.text('रू 1,000'), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Work type picker filters by English name, Nepali name, and unit',
    (tester) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedBaseData(db);
      await _seedWorkType(
        db,
        WorkType(
          id: 'wt-1',
          householdId: kDefaultHouseholdId,
          nameEn: 'Tea Picking',
          nameNe: 'चिया टिप्ने',
          defaultRate: Money.fromRupees(1000),
          unitLabelEn: 'Day',
          unitLabelNe: 'दिन',
          clientId: 'c-wt1',
        ),
      );
      await _seedWorkType(
        db,
        WorkType(
          id: 'wt-2',
          householdId: kDefaultHouseholdId,
          nameEn: 'Ginger Harvest',
          nameNe: 'अदुवा खन्ने',
          defaultRate: Money.fromRupees(50),
          unitLabelEn: 'kg',
          unitLabelNe: 'किलो',
          clientId: 'c-wt2',
        ),
      );

      final router = createAppRouter();
      await tester.pumpWidget(_createApp(db: db, router: router));
      await tester.pumpAndSettle();

      router.push('/work-entries/record?workerId=w-1');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Select Work Type'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Tea Picking'), findsOneWidget);
      expect(find.textContaining('Ginger Harvest'), findsOneWidget);

      final searchField = find.byType(TextField).last;

      // Filter by English name
      await tester.enterText(searchField, 'ginger');
      await tester.pumpAndSettle();
      expect(find.textContaining('Tea Picking'), findsNothing);
      expect(find.textContaining('Ginger Harvest'), findsOneWidget);

      // Filter by Nepali name
      await tester.enterText(searchField, 'चिया');
      await tester.pumpAndSettle();
      expect(find.textContaining('Tea Picking'), findsOneWidget);
      expect(find.textContaining('Ginger Harvest'), findsNothing);

      // Filter by unit
      await tester.enterText(searchField, 'किलो');
      await tester.pumpAndSettle();
      expect(find.textContaining('Tea Picking'), findsNothing);
      expect(find.textContaining('Ginger Harvest'), findsOneWidget);

      // No match state
      await tester.enterText(searchField, 'nonexistent-task');
      await tester.pumpAndSettle();
      expect(find.text('No matching work types found.'), findsOneWidget);

      // Clear search restores full list
      await tester.tap(find.byIcon(Icons.clear));
      await tester.pumpAndSettle();
      expect(find.textContaining('Tea Picking'), findsOneWidget);
      expect(find.textContaining('Ginger Harvest'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Add Work Type from picker creates work type, preserves form, and auto-selects it',
    (tester) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      await _seedBaseData(db);

      final router = createAppRouter();
      await tester.pumpWidget(_createApp(db: db, router: router));
      await tester.pumpAndSettle();

      router.push('/work-entries/record?workerId=w-1');
      await tester.pumpAndSettle();

      // Fill a note before adding work type to verify state is preserved
      final notesField = find.widgetWithText(TextFormField, 'Notes (Optional)');
      await tester.enterText(notesField, 'Morning shift');
      await tester.pumpAndSettle();

      // Open empty picker and tap Add Work Type
      await tester.tap(find.text('Select Work Type'));
      await tester.pumpAndSettle();
      expect(find.text('No work types added yet.'), findsOneWidget);

      await tester.tap(find.text('Add Work Type'));
      await tester.pumpAndSettle();

      // Fill Add Work Type form
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Name (English)'),
        'Weeding',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Name (Nepali)'),
        'गोडमेल',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Default Rate (रू per unit)'),
        '750',
      );
      await tester.tap(find.text('Save Work Type'));
      await tester.pumpAndSettle();

      // Returned to Record Work Entry with new work type auto-selected
      expect(find.text('Weeding / गोडमेल'), findsOneWidget);
      expect(find.text('रू 750'), findsWidgets);
      expect(find.text('Morning shift'), findsOneWidget);

      // Verify persisted to SQLite
      final workTypes = await WorkTypeDao(
        db,
      ).getWorkTypesForHousehold(kDefaultHouseholdId);
      expect(workTypes, hasLength(1));
      expect(workTypes.first.nameEn, equals('Weeding'));
      expect(workTypes.first.defaultRate.inPaisa, equals(75000));

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );
}
