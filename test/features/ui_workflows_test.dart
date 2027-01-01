import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:digital_khetala_hisab_kitab/core/navigation/app_router.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/backup/backup_serializer.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_type_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/main.dart';

Widget _createTestApp({
  required AppDatabase db,
  Locale locale = const Locale('en'),
  GoRouter? router,
}) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWith((ref) async {
        ref.onDispose(db.close);
        return db;
      }),
      localeProvider.overrideWith((ref) => locale),
    ],
    child: DigitalKhetalaApp(router: router ?? createAppRouter()),
  );
}

void main() {
  const testHouseholdId = kDefaultHouseholdId;

  group('UI User Journeys & Integration Workflows', () {
    testWidgets('Journey 1: Empty worker list and worker creation', (
      WidgetTester tester,
    ) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final now = DateTime.now().toUtc();
      await HouseholdDao(db).createHousehold(
        Household(id: testHouseholdId, name: 'Test Farm', createdAt: now),
      );

      final router = createAppRouter();
      await tester.pumpWidget(_createTestApp(db: db, router: router));
      await tester.pumpAndSettle();

      // 1. Navigate to Workers tab
      await tester.tap(find.byIcon(Icons.people_outline));
      await tester.pumpAndSettle();

      // Verify empty state is displayed
      expect(find.text('No workers registered yet.'), findsOneWidget);
      expect(find.text('Add Worker'), findsWidgets);

      // 2. Tap Add Worker action
      await tester.tap(find.text('Add Worker').first);
      await tester.pumpAndSettle();

      // Verify on Add Worker screen
      expect(find.text('Worker Name'), findsOneWidget);

      // 3. Fill in Worker form
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Worker Name'),
        'Shyam Thapa',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Phone Number (Optional)'),
        '9841000000',
      );
      await tester.enterText(find.byType(TextFormField).at(3), '1000');
      await tester.pumpAndSettle();

      // 4. Save Worker
      await tester.tap(find.text('Save Worker'));
      await tester.pumpAndSettle();

      // 5. Verify worker appears in the list
      expect(find.text('Shyam Thapa'), findsOneWidget);
      expect(find.text('9841000000'), findsOneWidget);

      // Verify persisted to SQLite
      final workerDao = WorkerDao(db);
      final workers = await workerDao.getWorkersForHousehold(testHouseholdId);
      expect(workers, hasLength(1));
      expect(workers.first.name, equals('Shyam Thapa'));
      expect(workers.first.openingBalance.inPaisa, equals(100000)); // 1000 NPR

      // Flush widget tree
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('Journey 2: Work entry saves correctly and updates balance', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      // Seed household, worker, and work type
      final now = DateTime.now().toUtc();
      await HouseholdDao(db).createHousehold(
        Household(id: testHouseholdId, name: 'Test Farm', createdAt: now),
      );

      final worker = Worker(
        id: 'w-01',
        householdId: testHouseholdId,
        name: 'Hari Maya',
        openingBalance: Money.zero,
        createdAt: now,
        clientId: 'c-w01',
      );
      await WorkerDao(db).insertWorkerWithAudit(
        worker,
        AuditEvent(
          id: 'a-01',
          householdId: testHouseholdId,
          entityType: 'Worker',
          entityId: 'w-01',
          action: AuditAction.create,
          performedBy: 'test',
          timestamp: now,
        ),
      );

      final workType = WorkType(
        id: 'wt-01',
        householdId: testHouseholdId,
        nameEn: 'Rice Planting',
        nameNe: 'धान रोप्ने',
        defaultRate: Money.fromRupees(800),
        unitLabelEn: 'day',
        unitLabelNe: 'दिन',
        clientId: 'c-wt01',
      );
      await WorkTypeDao(db).insertWorkTypeWithAudit(
        workType,
        AuditEvent(
          id: 'a-02',
          householdId: testHouseholdId,
          entityType: 'WorkType',
          entityId: 'wt-01',
          action: AuditAction.create,
          performedBy: 'test',
          timestamp: now,
        ),
      );

      final router = createAppRouter();
      await tester.pumpWidget(_createTestApp(db: db, router: router));
      await tester.pumpAndSettle();

      // Tap quick action: Record Work
      await tester.tap(find.text('Record Work'));
      await tester.pumpAndSettle();

      // Select worker
      await tester.tap(find.text('Select Worker'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hari Maya').last);
      await tester.pumpAndSettle();

      // Select work type
      await tester.tap(find.text('Select Work Type'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Rice Planting').last);
      await tester.pumpAndSettle();

      // Enter work quantity: 1.5 days
      final qtyFinder = find.widgetWithText(
        TextFormField,
        'Work Quantity / Amount',
      );
      await tester.enterText(qtyFinder, '1.5');
      await tester.pumpAndSettle();

      // Verify live earnings preview: 1.5 × 800 = 1200
      expect(find.text('रू 1,200'), findsWidgets);

      // Save work entry
      await tester.ensureVisible(find.text('Save Work Record'));
      await tester.tap(find.text('Save Work Record'));
      await tester.pumpAndSettle();

      // Verify work entry persisted in SQLite
      final workEntries = await WorkEntryDao(
        db,
      ).getWorkEntriesForWorker('w-01');
      expect(workEntries, hasLength(1));
      expect(workEntries.first.earnings.inPaisa, equals(120000)); // 1200 NPR
      expect(
        workEntries.first.applicableRate.inPaisa,
        equals(80000),
      ); // 800 NPR

      // Flush widget tree
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets(
      'Journey 3: Payment entry saves correctly and deducts from balance',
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
          Household(id: testHouseholdId, name: 'Test Farm', createdAt: now),
        );

        final worker = Worker(
          id: 'w-02',
          householdId: testHouseholdId,
          name: 'Rita Rai',
          openingBalance: Money.fromRupees(2000), // 2000 owed
          createdAt: now,
          clientId: 'c-w02',
        );
        await WorkerDao(db).insertWorkerWithAudit(
          worker,
          AuditEvent(
            id: 'a-01',
            householdId: testHouseholdId,
            entityType: 'Worker',
            entityId: 'w-02',
            action: AuditAction.create,
            performedBy: 'test',
            timestamp: now,
          ),
        );

        final router = createAppRouter();
        await tester.pumpWidget(_createTestApp(db: db, router: router));
        await tester.pumpAndSettle();

        // Tap quick action: Record Payment
        await tester.tap(find.text('Record Payment'));
        await tester.pumpAndSettle();

        // Select worker
        await tester.tap(find.text('Select Worker'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Rita Rai').last);
        await tester.pumpAndSettle();

        // Enter payment amount: 1500
        final amountFinder = find.widgetWithText(
          TextFormField,
          'Payment Amount (Whole Rupees)',
        );
        await tester.enterText(amountFinder, '1500');
        await tester.pumpAndSettle();

        // Save Payment
        await tester.ensureVisible(find.text('Save Payment'));
        await tester.tap(find.text('Save Payment'));
        await tester.pumpAndSettle();

        // Verify payment entry saved
        final payments = await PaymentEntryDao(
          db,
        ).getPaymentEntriesForWorker('w-02');
        expect(payments, hasLength(1));
        expect(payments.first.amount.inPaisa, equals(150000)); // 1500 NPR

        // Balance should be: 2000 - 1500 = 500 NPR owed
        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
        );
        addTearDown(container.dispose);
        await container.read(appDatabaseProvider.future);
        final balance = await container.read(
          workerBalanceProvider('w-02').future,
        );
        expect(balance.netBalance.inPaisa, equals(50000)); // 500 NPR
        expect(balance.isOwedToWorker, isTrue);

        // Flush widget tree
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );

    testWidgets('Journey 4: Form validation prevents invalid submissions', (
      WidgetTester tester,
    ) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final now = DateTime.now().toUtc();
      await HouseholdDao(db).createHousehold(
        Household(id: testHouseholdId, name: 'Test Farm', createdAt: now),
      );

      final router = createAppRouter();
      await tester.pumpWidget(_createTestApp(db: db, router: router));
      await tester.pumpAndSettle();

      // Open Add Worker
      await tester.tap(find.text('Add Worker').first);
      await tester.pumpAndSettle();

      // Leave name empty and tap Save
      await tester.tap(find.text('Save Worker'));
      await tester.pumpAndSettle();

      // Verify validation error
      expect(find.text('This field is required'), findsOneWidget);

      // Enter invalid opening balance (negative or decimal)
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Worker Name'),
        'Valid Name',
      );
      await tester.enterText(find.byType(TextFormField).at(3), '12.5');
      await tester.tap(find.text('Save Worker'));
      await tester.pumpAndSettle();

      expect(
        find.text('Please enter a valid whole rupee amount'),
        findsOneWidget,
      );

      // Flush widget tree
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets(
      'Journey 5: Historical WorkEntry rates remain unchanged after rate update',
      (WidgetTester tester) async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);

        final now = DateTime.now().toUtc();
        final wtDao = WorkTypeDao(db);
        final weDao = WorkEntryDao(db);

        await HouseholdDao(db).createHousehold(
          Household(id: testHouseholdId, name: 'Test Farm', createdAt: now),
        );

        await WorkerDao(db).insertWorkerWithAudit(
          Worker(
            id: 'w-01',
            householdId: testHouseholdId,
            name: 'Ram Bahadur',
            openingBalance: Money.zero,
            createdAt: now,
            clientId: 'c-w01',
          ),
          AuditEvent(
            id: 'a-00',
            householdId: testHouseholdId,
            entityType: 'Worker',
            entityId: 'w-01',
            action: AuditAction.create,
            performedBy: 'test',
            timestamp: now,
          ),
        );

        final workType = WorkType(
          id: 'wt-01',
          householdId: testHouseholdId,
          nameEn: 'Ploughing',
          nameNe: 'जोताई',
          defaultRate: Money.fromRupees(800),
          unitLabelEn: 'day',
          unitLabelNe: 'दिन',
          clientId: 'c-wt01',
        );
        await wtDao.insertWorkTypeWithAudit(
          workType,
          AuditEvent(
            id: 'a-01',
            householdId: testHouseholdId,
            entityType: 'WorkType',
            entityId: 'wt-01',
            action: AuditAction.create,
            performedBy: 'test',
            timestamp: now,
          ),
        );

        final workEntry = WorkEntry(
          id: 'we-01',
          householdId: testHouseholdId,
          workerId: 'w-01',
          workTypeId: 'wt-01',
          workDate: DateTime(2026, 10, 1),
          applicableRate: Money.fromRupees(800),
          workAmount: DecimalQuantity.parse('1', mustBePositive: true),
          earnings: Money.fromRupees(800),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: now,
          createdBy: 'test',
          clientId: 'c-we01',
        );
        await weDao.insertWorkEntryWithAudit(
          workEntry,
          AuditEvent(
            id: 'a-02',
            householdId: testHouseholdId,
            entityType: 'WorkEntry',
            entityId: 'we-01',
            action: AuditAction.create,
            performedBy: 'test',
            timestamp: now,
          ),
        );

        // Now rate increases to 1000 NPR
        final updatedWt = workType.copyWith(
          defaultRate: Money.fromRupees(1000),
        );
        await wtDao.updateWorkTypeWithAudit(
          updatedWt,
          AuditEvent(
            id: 'a-03',
            householdId: testHouseholdId,
            entityType: 'WorkType',
            entityId: 'wt-01',
            action: AuditAction.correct,
            performedBy: 'test',
            timestamp: now,
          ),
        );

        // Verify historical work entry is still 800 NPR
        final fetchedEntry = await weDao.getWorkEntryById('we-01');
        expect(fetchedEntry!.applicableRate.inPaisa, equals(80000));
        expect(fetchedEntry.earnings.inPaisa, equals(80000));
      },
    );

    testWidgets('Journey 6: Audited void workflow removes entry from balance', (
      WidgetTester tester,
    ) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final now = DateTime.now().toUtc();
      final weDao = WorkEntryDao(db);

      await HouseholdDao(db).createHousehold(
        Household(id: testHouseholdId, name: 'Test Farm', createdAt: now),
      );

      await WorkerDao(db).insertWorkerWithAudit(
        Worker(
          id: 'w-01',
          householdId: testHouseholdId,
          name: 'Bikram',
          openingBalance: Money.zero,
          createdAt: now,
          clientId: 'c-w01',
        ),
        AuditEvent(
          id: 'a-01',
          householdId: testHouseholdId,
          entityType: 'Worker',
          entityId: 'w-01',
          action: AuditAction.create,
          performedBy: 'test',
          timestamp: now,
        ),
      );

      await WorkTypeDao(db).insertWorkTypeWithAudit(
        WorkType(
          id: 'wt-01',
          householdId: testHouseholdId,
          nameEn: 'Ploughing',
          nameNe: 'जोताई',
          defaultRate: Money.fromRupees(800),
          unitLabelEn: 'day',
          unitLabelNe: 'दिन',
          clientId: 'c-wt01',
        ),
        AuditEvent(
          id: 'a-wt01',
          householdId: testHouseholdId,
          entityType: 'WorkType',
          entityId: 'wt-01',
          action: AuditAction.create,
          performedBy: 'test',
          timestamp: now,
        ),
      );

      final workEntry = WorkEntry(
        id: 'we-01',
        householdId: testHouseholdId,
        workerId: 'w-01',
        workTypeId: 'wt-01',
        workDate: DateTime(2026, 10, 1),
        applicableRate: Money.fromRupees(800),
        workAmount: DecimalQuantity.parse('1', mustBePositive: true),
        earnings: Money.fromRupees(800),
        earningsSource: EarningsSource.calculated,
        attendanceType: AttendanceType.fullDay,
        createdAt: now,
        createdBy: 'test',
        clientId: 'c-we01',
      );
      await weDao.insertWorkEntryWithAudit(
        workEntry,
        AuditEvent(
          id: 'a-02',
          householdId: testHouseholdId,
          entityType: 'WorkEntry',
          entityId: 'we-01',
          action: AuditAction.create,
          performedBy: 'test',
          timestamp: now,
        ),
      );

      // Void the work entry with mandatory reason
      final voided = workEntry.voidWithReason('Mistaken duplicate entry');
      await weDao.voidWorkEntryWithAudit(
        voided,
        AuditEvent(
          id: 'a-03',
          householdId: testHouseholdId,
          entityType: 'WorkEntry',
          entityId: 'we-01',
          action: AuditAction.voidAction,
          performedBy: 'test',
          timestamp: now,
          beforeSnapshot: 'status: active',
          afterSnapshot: 'status: voided, reason: Mistaken duplicate entry',
        ),
      );

      // Verify persisted state: record is NOT deleted, status is voided
      final fetched = await weDao.getWorkEntryById('we-01');
      expect(fetched, isNotNull);
      expect(fetched!.status, equals(WorkEntryStatus.voided));
      expect(fetched.voidReason, equals('Mistaken duplicate entry'));

      // Verify balance: excluded from balance calculation
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
      );
      addTearDown(container.dispose);
      await container.read(appDatabaseProvider.future);
      final balance = await container.read(
        workerBalanceProvider('w-01').future,
      );
      expect(balance.netBalance.inPaisa, equals(0));
      expect(balance.voidedWorkEntriesCount, equals(1));
    });

    testWidgets('Journey 7: English and Nepali localization switching', (
      WidgetTester tester,
    ) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final now = DateTime.now().toUtc();
      await HouseholdDao(db).createHousehold(
        Household(id: testHouseholdId, name: 'Test Farm', createdAt: now),
      );

      final router = createAppRouter();
      // Render with Nepali locale
      await tester.pumpWidget(
        _createTestApp(db: db, locale: const Locale('ne'), router: router),
      );
      await tester.pumpAndSettle();

      // Verify Nepali UI text rendered
      expect(find.text('सक्रिय कामदारहरू'), findsOneWidget);
      expect(find.text('द्रुत कार्यहरू'), findsOneWidget);
      expect(find.text('कामदार थप्नुहोस्'), findsWidgets);
      expect(find.text('काम रेकर्ड गर्नुहोस्'), findsOneWidget);
      expect(find.text('भुक्तानी रेकर्ड गर्नुहोस्'), findsOneWidget);

      // Flush widget tree
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('Journey 8: Backup serializer export and integrity checksum', (
      WidgetTester tester,
    ) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      final now = DateTime.now().toUtc();
      await HouseholdDao(db).createHousehold(
        Household(id: testHouseholdId, name: 'Khetala Farm', createdAt: now),
      );

      await WorkerDao(db).insertWorkerWithAudit(
        Worker(
          id: 'w-bk',
          householdId: testHouseholdId,
          name: 'Nabin',
          openingBalance: Money.fromRupees(500),
          createdAt: now,
          clientId: 'c-wbk',
        ),
        AuditEvent(
          id: 'a-bk',
          householdId: testHouseholdId,
          entityType: 'Worker',
          entityId: 'w-bk',
          action: AuditAction.create,
          performedBy: 'test',
          timestamp: now,
        ),
      );

      final serializer = BackupSerializer();
      final payload = await serializer.exportHousehold(db, testHouseholdId);

      expect(payload.formatVersion, equals(1));
      expect(payload.schemaVersion, equals(db.schemaVersion));
      expect(payload.checksum, startsWith('sha256:'));
      expect(payload.records.workers, hasLength(1));
      expect(payload.records.workers.first.name, equals('Nabin'));
      expect(serializer.verifyChecksum(payload), isTrue);

      final bytes = serializer.toJsonBytes(payload);
      final revalidated = serializer.parseAndValidate(bytes);
      expect(revalidated.records.workers.first.name, equals('Nabin'));
    });
  });
}
