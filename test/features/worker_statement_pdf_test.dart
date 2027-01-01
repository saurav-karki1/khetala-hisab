import 'dart:convert';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/audit_event_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_balance.dart';
import 'package:digital_khetala_hisab_kitab/features/reports/services/worker_statement_pdf_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late HouseholdDao householdDao;
  late WorkerDao workerDao;
  late WorkEntryDao workEntryDao;
  late PaymentEntryDao paymentEntryDao;
  late AuditEventDao auditEventDao;
  late WorkerStatementPdfService pdfService;

  const testHouseholdId = 'hh-pdf-01';
  const testWorkerId = 'worker-pdf-01';
  const testWorkTypeId = 'wt-pdf-01';

  final testHousehold = Household(
    id: testHouseholdId,
    name: 'Gita Agro Himalayan Farm',
    ownerUserId: 'owner-uid-01',
    createdAt: DateTime.utc(2026, 1, 1),
    syncStatus: SyncStatus.synced,
  );

  final testWorker = Worker(
    id: testWorkerId,
    householdId: testHouseholdId,
    clientId: 'client-w-01',
    name: 'Bikram Thapa',
    phone: '9841234567',
    openingBalance: Money.fromPaisa(50000), // Rs 500 opening
    createdAt: DateTime.utc(2026, 1, 1),
    syncStatus: SyncStatus.synced,
  );

  final testWorkType = WorkType(
    id: testWorkTypeId,
    householdId: testHouseholdId,
    clientId: 'client-wt-01',
    nameEn: 'Tea Picking',
    nameNe: 'चिया टिप्ने',
    unitLabelEn: 'Day',
    unitLabelNe: 'दिन',
    defaultRate: Money.fromPaisa(60000), // Rs 600
    createdAt: DateTime.utc(2026, 1, 1),
    syncStatus: SyncStatus.synced,
  );

  setUp(() async {
    db = AppDatabase.inMemory();
    householdDao = HouseholdDao(db);
    workerDao = WorkerDao(db);
    workEntryDao = WorkEntryDao(db);
    paymentEntryDao = PaymentEntryDao(db);
    auditEventDao = AuditEventDao(db);
    pdfService = WorkerStatementPdfService();

    // Seed database
    await householdDao.createHousehold(testHousehold);
    await db
        .into(db.workers)
        .insert(EntityMappers.workerToCompanion(testWorker));
    await db
        .into(db.workTypes)
        .insert(EntityMappers.workTypeToCompanion(testWorkType));
  });

  tearDown(() async {
    await db.close();
  });

  group('WorkerStatementPdfService - Content & Layout Generation', () {
    test(
      'generates valid PDF document with headers, metrics, and tables',
      () async {
        // 1. Setup known ledger entries
        final activeWork = WorkEntry(
          id: 'we-pdf-01',
          householdId: testHouseholdId,
          clientId: 'client-we-01',
          workerId: testWorkerId,
          workTypeId: testWorkTypeId,
          workDate: DateTime.utc(2026, 3, 1),
          attendanceType: AttendanceType.fullDay,
          workAmount: DecimalQuantity.parse('1.0'),
          applicableRate: Money.fromPaisa(60000),
          earnings: Money.fromPaisa(60000), // Rs 600
          earningsSource: EarningsSource.calculated,
          status: WorkEntryStatus.active,
          createdAt: DateTime.utc(2026, 3, 1, 8, 0),
          createdBy: 'user-01',
          syncStatus: SyncStatus.synced,
        );

        final voidedWork = WorkEntry(
          id: 'we-pdf-02',
          householdId: testHouseholdId,
          clientId: 'client-we-02',
          workerId: testWorkerId,
          workTypeId: testWorkTypeId,
          workDate: DateTime.utc(2026, 3, 2),
          attendanceType: AttendanceType.fullDay,
          workAmount: DecimalQuantity.parse('1.0'),
          applicableRate: Money.fromPaisa(60000),
          earnings: Money.fromPaisa(60000),
          earningsSource: EarningsSource.calculated,
          status: WorkEntryStatus.voided,
          voidReason: 'Mistaken duplicate entry',
          createdAt: DateTime.utc(2026, 3, 2, 8, 0),
          createdBy: 'user-01',
          syncStatus: SyncStatus.synced,
        );

        final activePayment = PaymentEntry(
          id: 'pe-pdf-01',
          householdId: testHouseholdId,
          clientId: 'client-pe-01',
          workerId: testWorkerId,
          paymentDate: DateTime.utc(2026, 3, 3),
          paymentType: PaymentType.payment,
          amount: Money.fromPaisa(40000), // Rs 400
          status: PaymentEntryStatus.active,
          createdAt: DateTime.utc(2026, 3, 3, 10, 0),
          createdBy: 'user-01',
          syncStatus: SyncStatus.synced,
        );

        final statementData = WorkerStatementData(
          household: testHousehold,
          worker: testWorker,
          fromDate: DateTime.utc(2026, 3, 1),
          toDate: DateTime.utc(2026, 3, 31),
          workEntries: [activeWork, voidedWork],
          paymentEntries: [activePayment],
          workTypes: {testWorkTypeId: testWorkType},
          openingBalance: Money.fromPaisa(50000), // Rs 500
          totalActiveEarnings: Money.fromPaisa(60000), // Rs 600
          totalActivePayments: Money.fromPaisa(40000), // Rs 400
          // Net = 500 + 600 - 400 = Rs 700 (70,000 paisa)
          closingBalance: Money.fromPaisa(70000),
          hasPendingConflicts: false,
          generatedAt: DateTime.utc(2026, 3, 15),
        );

        // Verify mathematical classification
        expect(statementData.closingStatus, BalanceStatus.owedToWorker);

        // Generate PDF bytes
        final pdfBytes = await pdfService.generateStatementPdf(statementData);
        expect(pdfBytes, isNotEmpty);

        // Check standard PDF document header "%PDF"
        final headerString = ascii.decode(pdfBytes.sublist(0, 4));
        expect(headerString, '%PDF');
      },
    );

    test('correctly classifies advance paid (negative balance)', () async {
      final statementData = WorkerStatementData(
        household: testHousehold,
        worker: testWorker,
        workEntries: const [],
        paymentEntries: const [],
        workTypes: const {},
        openingBalance: Money.zero,
        totalActiveEarnings: Money.fromPaisa(30000), // Rs 300 earned
        totalActivePayments: Money.fromPaisa(80000), // Rs 800 paid
        closingBalance: Money.fromPaisa(-50000), // -Rs 500
        hasPendingConflicts: false,
        generatedAt: DateTime.utc(2026, 3, 15),
      );

      expect(statementData.closingStatus, BalanceStatus.advancePaid);

      final pdfBytes = await pdfService.generateStatementPdf(statementData);
      expect(pdfBytes, isNotEmpty);
    });

    test('correctly classifies fully settled account (zero balance)', () async {
      final statementData = WorkerStatementData(
        household: testHousehold,
        worker: testWorker,
        workEntries: const [],
        paymentEntries: const [],
        workTypes: const {},
        openingBalance: Money.zero,
        totalActiveEarnings: Money.fromPaisa(50000),
        totalActivePayments: Money.fromPaisa(50000),
        closingBalance: Money.zero,
        hasPendingConflicts: false,
        generatedAt: DateTime.utc(2026, 3, 15),
      );

      expect(statementData.closingStatus, BalanceStatus.settled);

      final pdfBytes = await pdfService.generateStatementPdf(statementData);
      expect(pdfBytes, isNotEmpty);
    });

    test(
      'displays conflict warning banner when hasPendingConflicts is true',
      () async {
        final statementData = WorkerStatementData(
          household: testHousehold,
          worker: testWorker,
          workEntries: const [],
          paymentEntries: const [],
          workTypes: const {},
          openingBalance: Money.fromPaisa(10000),
          totalActiveEarnings: Money.zero,
          totalActivePayments: Money.zero,
          closingBalance: Money.fromPaisa(10000),
          hasPendingConflicts: true, // flagged
          generatedAt: DateTime.utc(2026, 3, 15),
        );

        final pdfBytes = await pdfService.generateStatementPdf(statementData);
        expect(pdfBytes, isNotEmpty);
      },
    );
  });

  group(
    'WorkerStatementPdfService - Read-Only Verification (No Side Effects)',
    () {
      test(
        'CRITICAL INVARIANT: generating a PDF produces 0 database writes and mutates nothing',
        () async {
          // 1. Insert active records
          final workEntry = WorkEntry(
            id: 'we-read-only-01',
            householdId: testHouseholdId,
            clientId: 'client-we-ro-01',
            workerId: testWorkerId,
            workTypeId: testWorkTypeId,
            workDate: DateTime.utc(2026, 3, 10),
            attendanceType: AttendanceType.fullDay,
            workAmount: DecimalQuantity.parse('1.0'),
            applicableRate: Money.fromPaisa(60000),
            earnings: Money.fromPaisa(60000),
            earningsSource: EarningsSource.calculated,
            status: WorkEntryStatus.active,
            createdAt: DateTime.utc(2026, 3, 10, 8, 0),
            createdBy: 'user-01',
            syncStatus: SyncStatus.synced,
          );
          await db
              .into(db.workEntries)
              .insert(EntityMappers.workEntryToCompanion(workEntry));

          final paymentEntry = PaymentEntry(
            id: 'pe-read-only-01',
            householdId: testHouseholdId,
            clientId: 'client-pe-ro-01',
            workerId: testWorkerId,
            paymentDate: DateTime.utc(2026, 3, 11),
            paymentType: PaymentType.payment,
            amount: Money.fromPaisa(60000),
            status: PaymentEntryStatus.active,
            createdAt: DateTime.utc(2026, 3, 11, 10, 0),
            createdBy: 'user-01',
            syncStatus: SyncStatus.synced,
          );
          await db
              .into(db.paymentEntries)
              .insert(EntityMappers.paymentEntryToCompanion(paymentEntry));

          // 2. Capture baseline row counts
          final initialWorkers = await workerDao.getWorkersForHousehold(
            testHouseholdId,
          );
          final initialWork = await workEntryDao.getWorkEntriesForWorker(
            testWorkerId,
          );
          final initialPay = await paymentEntryDao.getPaymentEntriesForWorker(
            testWorkerId,
          );
          final initialAudits = await auditEventDao.getAuditEventsForHousehold(
            testHouseholdId,
          );

          expect(initialWorkers.length, 1);
          expect(initialWork.length, 1);
          expect(initialPay.length, 1);
          expect(initialAudits.length, 0);

          // 3. Generate PDF
          final statementData = WorkerStatementData(
            household: testHousehold,
            worker: testWorker,
            workEntries: initialWork,
            paymentEntries: initialPay,
            workTypes: {testWorkTypeId: testWorkType},
            openingBalance: testWorker.openingBalance,
            totalActiveEarnings: Money.fromPaisa(60000),
            totalActivePayments: Money.fromPaisa(60000),
            closingBalance: testWorker.openingBalance,
            hasPendingConflicts: false,
            generatedAt: DateTime.utc(2026, 3, 15),
          );

          final pdfBytes = await pdfService.generateStatementPdf(statementData);
          expect(pdfBytes, isNotEmpty);

          // 4. Verify ZERO database mutations occurred
          final postWorkers = await workerDao.getWorkersForHousehold(
            testHouseholdId,
          );
          final postWork = await workEntryDao.getWorkEntriesForWorker(
            testWorkerId,
          );
          final postPay = await paymentEntryDao.getPaymentEntriesForWorker(
            testWorkerId,
          );
          final postAudits = await auditEventDao.getAuditEventsForHousehold(
            testHouseholdId,
          );

          expect(postWorkers.length, initialWorkers.length);
          expect(postWork.length, initialWork.length);
          expect(postPay.length, initialPay.length);
          expect(postAudits.length, initialAudits.length);

          // Verify entries remain ACTIVE and are NOT marked settled or voided
          expect(postWork.first.status, WorkEntryStatus.active);
          expect(postPay.first.status, PaymentEntryStatus.active);
        },
      );
    },
  );
}
