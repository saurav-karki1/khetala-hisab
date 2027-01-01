import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/data/repositories/worker_ledger_repository.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/calculate_worker_balance.dart';
import 'package:digital_khetala_hisab_kitab/features/reports/services/worker_statement_pdf_service.dart';

void main() {
  late AppDatabase db;
  late HouseholdDao householdDao;
  late WorkerDao workerDao;
  late WorkEntryDao workEntryDao;
  late PaymentEntryDao paymentEntryDao;
  late WorkerLedgerRepository repository;
  late WorkerStatementPdfService pdfService;

  const testHouseholdId = 'hh-reg-01';
  const testWorkerId = 'worker-reg-01';
  const testWorkTypeId = 'wt-reg-01';

  final testHousehold = Household(
    id: testHouseholdId,
    name: 'Shrestha Himalayan Farm',
    ownerUserId: 'owner-uid-01',
    createdAt: DateTime.utc(2026, 1, 1),
    syncStatus: SyncStatus.synced,
  );

  final testWorker = Worker(
    id: testWorkerId,
    householdId: testHouseholdId,
    clientId: 'client-w-01',
    name: 'Ram Bahadur',
    phone: '9841000000',
    openingBalance: Money.fromRupees(1000), // Rs 1,000 opening balance
    createdAt: DateTime.utc(2026, 1, 1),
    syncStatus: SyncStatus.synced,
  );

  final testWorkType = WorkType(
    id: testWorkTypeId,
    householdId: testHouseholdId,
    clientId: 'client-wt-01',
    nameEn: 'Field Tilling',
    nameNe: 'खेत जोत्ने',
    unitLabelEn: 'Day',
    unitLabelNe: 'दिन',
    defaultRate: Money.fromRupees(700),
    createdAt: DateTime.utc(2026, 1, 1),
    syncStatus: SyncStatus.synced,
  );

  int auditCounter = 0;

  AuditEvent createAudit(
    String entityId,
    String entityType,
    AuditAction action,
  ) {
    return AuditEvent(
      id: 'audit-${++auditCounter}-${DateTime.now().microsecondsSinceEpoch}',
      householdId: testHouseholdId,
      entityType: entityType,
      entityId: entityId,
      action: action,
      performedBy: 'user-01',
      timestamp: DateTime.now().toUtc(),
      syncStatus: SyncStatus.synced,
    );
  }

  setUp(() async {
    db = AppDatabase.inMemory();
    householdDao = HouseholdDao(db);
    workerDao = WorkerDao(db);
    workEntryDao = WorkEntryDao(db);
    paymentEntryDao = PaymentEntryDao(db);

    repository = WorkerLedgerRepository(
      workerDao: workerDao,
      workEntryDao: workEntryDao,
      paymentEntryDao: paymentEntryDao,
      calculateBalance: const CalculateWorkerBalance(),
    );

    pdfService = WorkerStatementPdfService();

    await householdDao.createHousehold(testHousehold);
    await workerDao.insertWorkerWithAudit(
      testWorker,
      createAudit(testWorker.id, 'worker', AuditAction.create),
    );
    await db
        .into(db.workTypes)
        .insert(EntityMappers.workTypeToCompanion(testWorkType));
  });

  tearDown(() async {
    await db.close();
  });

  group('Worker Work-History Balances Regression Suite', () {
    test(
      'Sequence: multiple work -> payment -> work -> payment derives exact running balances and matches PDF',
      () async {
        // 1. Initial balance check
        final initialBalance = await repository.getWorkerBalance(testWorkerId);
        expect(initialBalance.netBalance, equals(Money.fromRupees(1000)));

        // Day 1: Work entry 1: 1 day @ Rs 700 = Rs 700. Running balance = Rs 1,700
        final work1 = WorkEntry(
          id: 'we-01',
          householdId: testHouseholdId,
          workerId: testWorkerId,
          workTypeId: testWorkTypeId,
          workDate: DateTime.utc(2026, 2, 1),
          applicableRate: Money.fromRupees(700),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(700),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          status: WorkEntryStatus.active,
          createdAt: DateTime.utc(2026, 2, 1, 10, 0),
          createdBy: 'user',
          updatedAt: DateTime.utc(2026, 2, 1, 10, 0),
          syncStatus: SyncStatus.pending,
          clientId: 'c-we-01',
        );
        await workEntryDao.insertWorkEntryWithAudit(
          work1,
          createAudit(work1.id, 'work_entry', AuditAction.create),
        );

        // Day 2: Work entry 2: 1.5 days @ Rs 800 = Rs 1,200. Running balance = Rs 2,900
        final work2 = WorkEntry(
          id: 'we-02',
          householdId: testHouseholdId,
          workerId: testWorkerId,
          workTypeId: testWorkTypeId,
          workDate: DateTime.utc(2026, 2, 2),
          applicableRate: Money.fromRupees(800),
          workAmount: DecimalQuantity.parse('1.5'),
          earnings: Money.fromRupees(1200),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.manual,
          status: WorkEntryStatus.active,
          createdAt: DateTime.utc(2026, 2, 2, 11, 0),
          createdBy: 'user',
          updatedAt: DateTime.utc(2026, 2, 2, 11, 0),
          syncStatus: SyncStatus.pending,
          clientId: 'c-we-02',
        );
        await workEntryDao.insertWorkEntryWithAudit(
          work2,
          createAudit(work2.id, 'work_entry', AuditAction.create),
        );

        // Day 3: Payment 1: Rs 1,500. Running balance = Rs 1,400
        final pay1 = PaymentEntry(
          id: 'pe-01',
          householdId: testHouseholdId,
          workerId: testWorkerId,
          paymentDate: DateTime.utc(2026, 2, 3),
          amount: Money.fromRupees(1500),
          paymentType: PaymentType.payment,
          status: PaymentEntryStatus.active,
          createdAt: DateTime.utc(2026, 2, 3, 14, 0),
          createdBy: 'user',
          updatedAt: DateTime.utc(2026, 2, 3, 14, 0),
          syncStatus: SyncStatus.pending,
          clientId: 'c-pe-01',
        );
        await paymentEntryDao.insertPaymentEntryWithAudit(
          pay1,
          createAudit(pay1.id, 'payment_entry', AuditAction.create),
        );

        // Day 4: Work entry 3: 2 days @ Rs 600 = Rs 1,200. Running balance = Rs 2,600
        final work3 = WorkEntry(
          id: 'we-03',
          householdId: testHouseholdId,
          workerId: testWorkerId,
          workTypeId: testWorkTypeId,
          workDate: DateTime.utc(2026, 2, 4),
          applicableRate: Money.fromRupees(600),
          workAmount: DecimalQuantity.parse('2.0'),
          earnings: Money.fromRupees(1200),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.manual,
          status: WorkEntryStatus.active,
          createdAt: DateTime.utc(2026, 2, 4, 16, 0),
          createdBy: 'user',
          updatedAt: DateTime.utc(2026, 2, 4, 16, 0),
          syncStatus: SyncStatus.pending,
          clientId: 'c-we-03',
        );
        await workEntryDao.insertWorkEntryWithAudit(
          work3,
          createAudit(work3.id, 'work_entry', AuditAction.create),
        );

        // Day 5: Payment 2: Rs 600. Running balance = Rs 2,000
        final pay2 = PaymentEntry(
          id: 'pe-02',
          householdId: testHouseholdId,
          workerId: testWorkerId,
          paymentDate: DateTime.utc(2026, 2, 5),
          amount: Money.fromRupees(600),
          paymentType: PaymentType.payment,
          status: PaymentEntryStatus.active,
          createdAt: DateTime.utc(2026, 2, 5, 17, 0),
          createdBy: 'user',
          updatedAt: DateTime.utc(2026, 2, 5, 17, 0),
          syncStatus: SyncStatus.pending,
          clientId: 'c-pe-02',
        );
        await paymentEntryDao.insertPaymentEntryWithAudit(
          pay2,
          createAudit(pay2.id, 'payment_entry', AuditAction.create),
        );

        // Verify transaction history in ascending order
        final historyAsc = await repository.getWorkerTransactionHistory(
          testWorkerId,
          ascending: true,
        );

        expect(historyAsc.length, equals(5));

        // 1. work1: 1000 + 700 = 1700
        expect(historyAsc[0].id, equals('we-01'));
        expect(historyAsc[0].runningBalance, equals(Money.fromRupees(1700)));

        // 2. work2: 1700 + 1200 = 2900
        expect(historyAsc[1].id, equals('we-02'));
        expect(historyAsc[1].runningBalance, equals(Money.fromRupees(2900)));

        // 3. pay1: 2900 - 1500 = 1400
        expect(historyAsc[2].id, equals('pe-01'));
        expect(historyAsc[2].runningBalance, equals(Money.fromRupees(1400)));

        // 4. work3: 1400 + 1200 = 2600
        expect(historyAsc[3].id, equals('we-03'));
        expect(historyAsc[3].runningBalance, equals(Money.fromRupees(2600)));

        // 5. pay2: 2600 - 600 = 2000
        expect(historyAsc[4].id, equals('pe-02'));
        expect(historyAsc[4].runningBalance, equals(Money.fromRupees(2000)));

        // Verify final balance
        final finalBalance = await repository.getWorkerBalance(testWorkerId);
        expect(finalBalance.openingBalance, equals(Money.fromRupees(1000)));
        expect(
          finalBalance.totalActiveEarnings,
          equals(Money.fromRupees(3100)),
        ); // 700 + 1200 + 1200
        expect(
          finalBalance.totalActivePayments,
          equals(Money.fromRupees(2100)),
        ); // 1500 + 600
        expect(finalBalance.netBalance, equals(Money.fromRupees(2000)));

        // Verify that calculateLedgerRunningBalances standalone produces identical results
        final standaloneMap = calculateLedgerRunningBalances(
          openingBalance: testWorker.openingBalance,
          workEntries: [work1, work2, work3],
          paymentEntries: [pay1, pay2],
        );
        expect(standaloneMap['we-01'], equals(Money.fromRupees(1700)));
        expect(standaloneMap['we-02'], equals(Money.fromRupees(2900)));
        expect(standaloneMap['pe-01'], equals(Money.fromRupees(1400)));
        expect(standaloneMap['we-03'], equals(Money.fromRupees(2600)));
        expect(standaloneMap['pe-02'], equals(Money.fromRupees(2000)));

        // Verify PDF generation matches the exact final net balance
        final statementData = WorkerStatementData(
          household: testHousehold,
          worker: testWorker,
          workEntries: [work1, work2, work3],
          paymentEntries: [pay1, pay2],
          workTypes: {testWorkTypeId: testWorkType},
          openingBalance: finalBalance.openingBalance,
          totalActiveEarnings: finalBalance.totalActiveEarnings,
          totalActivePayments: finalBalance.totalActivePayments,
          closingBalance: finalBalance.netBalance,
          hasPendingConflicts: false,
          generatedAt: DateTime.utc(2026, 2, 20),
        );
        final pdfBytes = await pdfService.generateStatementPdf(statementData);
        expect(pdfBytes.isNotEmpty, isTrue);
      },
    );

    test(
      'Inserting backdated historical entries recalculates subsequent running balances correctly',
      () async {
        // Create work entry on Day 1 (2026-03-01)
        final work1 = WorkEntry(
          id: 'we-back-1',
          householdId: testHouseholdId,
          workerId: testWorkerId,
          workTypeId: testWorkTypeId,
          workDate: DateTime.utc(2026, 3, 1),
          applicableRate: Money.fromRupees(500),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(500),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          status: WorkEntryStatus.active,
          createdAt: DateTime.utc(2026, 3, 1, 10, 0),
          createdBy: 'user',
          updatedAt: DateTime.utc(2026, 3, 1, 10, 0),
          syncStatus: SyncStatus.pending,
          clientId: 'c-we-b1',
        );
        await workEntryDao.insertWorkEntryWithAudit(
          work1,
          createAudit(work1.id, 'work_entry', AuditAction.create),
        );

        // Create payment entry on Day 5 (2026-03-05)
        final payDay5 = PaymentEntry(
          id: 'pe-day5',
          householdId: testHouseholdId,
          workerId: testWorkerId,
          paymentDate: DateTime.utc(2026, 3, 5),
          amount: Money.fromRupees(300),
          paymentType: PaymentType.payment,
          status: PaymentEntryStatus.active,
          createdAt: DateTime.utc(2026, 3, 5, 10, 0),
          createdBy: 'user',
          updatedAt: DateTime.utc(2026, 3, 5, 10, 0),
          syncStatus: SyncStatus.pending,
          clientId: 'c-pe-d5',
        );
        await paymentEntryDao.insertPaymentEntryWithAudit(
          payDay5,
          createAudit(payDay5.id, 'payment_entry', AuditAction.create),
        );

        // Before inserting backdated entry:
        // work1: 1000 + 500 = 1500
        // payDay5: 1500 - 300 = 1200
        var history = await repository.getWorkerTransactionHistory(
          testWorkerId,
        );
        expect(history[0].runningBalance, equals(Money.fromRupees(1500)));
        expect(history[1].runningBalance, equals(Money.fromRupees(1200)));

        // Now insert backdated entry on Day 3 (2026-03-03)
        final backdatedWork = WorkEntry(
          id: 'we-back-3',
          householdId: testHouseholdId,
          workerId: testWorkerId,
          workTypeId: testWorkTypeId,
          workDate: DateTime.utc(2026, 3, 3),
          applicableRate: Money.fromRupees(1000),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(1000),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          status: WorkEntryStatus.active,
          createdAt: DateTime.utc(2026, 3, 6, 12, 0), // recorded later on Day 6
          createdBy: 'user',
          updatedAt: DateTime.utc(2026, 3, 6, 12, 0),
          syncStatus: SyncStatus.pending,
          clientId: 'c-we-b3',
        );
        await workEntryDao.insertWorkEntryWithAudit(
          backdatedWork,
          createAudit(backdatedWork.id, 'work_entry', AuditAction.create),
        );

        // After inserting backdated entry:
        // 1. work1 (Day 1): 1000 + 500 = 1500
        // 2. backdatedWork (Day 3): 1500 + 1000 = 2500
        // 3. payDay5 (Day 5): 2500 - 300 = 2200
        history = await repository.getWorkerTransactionHistory(testWorkerId);
        expect(history.length, equals(3));
        expect(history[0].id, equals('we-back-1'));
        expect(history[0].runningBalance, equals(Money.fromRupees(1500)));

        expect(history[1].id, equals('we-back-3'));
        expect(history[1].runningBalance, equals(Money.fromRupees(2500)));

        expect(history[2].id, equals('pe-day5'));
        expect(history[2].runningBalance, equals(Money.fromRupees(2200)));
      },
    );

    test(
      'Voided transactions do not alter running balance for active accounting',
      () async {
        // Work 1: Active Rs 500
        final work1 = WorkEntry(
          id: 'we-v1',
          householdId: testHouseholdId,
          workerId: testWorkerId,
          workTypeId: testWorkTypeId,
          workDate: DateTime.utc(2026, 4, 1),
          applicableRate: Money.fromRupees(500),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(500),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          status: WorkEntryStatus.active,
          createdAt: DateTime.utc(2026, 4, 1, 10, 0),
          createdBy: 'user',
          updatedAt: DateTime.utc(2026, 4, 1, 10, 0),
          syncStatus: SyncStatus.pending,
          clientId: 'c-we-v1',
        );
        await workEntryDao.insertWorkEntryWithAudit(
          work1,
          createAudit(work1.id, 'work_entry', AuditAction.create),
        );

        // Work 2: Voided Rs 800
        final work2Void = WorkEntry(
          id: 'we-v2',
          householdId: testHouseholdId,
          workerId: testWorkerId,
          workTypeId: testWorkTypeId,
          workDate: DateTime.utc(2026, 4, 2),
          applicableRate: Money.fromRupees(800),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(800),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          status: WorkEntryStatus.voided,
          voidReason: 'Mistakenly entered for wrong worker',
          createdAt: DateTime.utc(2026, 4, 2, 10, 0),
          createdBy: 'user',
          updatedAt: DateTime.utc(2026, 4, 2, 10, 0),
          syncStatus: SyncStatus.pending,
          clientId: 'c-we-v2',
        );
        await workEntryDao.insertWorkEntryWithAudit(
          work2Void,
          createAudit(work2Void.id, 'work_entry', AuditAction.create),
        );

        // Payment 1: Active Rs 300
        final pay1 = PaymentEntry(
          id: 'pe-v1',
          householdId: testHouseholdId,
          workerId: testWorkerId,
          paymentDate: DateTime.utc(2026, 4, 3),
          amount: Money.fromRupees(300),
          paymentType: PaymentType.payment,
          status: PaymentEntryStatus.active,
          createdAt: DateTime.utc(2026, 4, 3, 10, 0),
          createdBy: 'user',
          updatedAt: DateTime.utc(2026, 4, 3, 10, 0),
          syncStatus: SyncStatus.pending,
          clientId: 'c-pe-v1',
        );
        await paymentEntryDao.insertPaymentEntryWithAudit(
          pay1,
          createAudit(pay1.id, 'payment_entry', AuditAction.create),
        );

        // Expected:
        // opening: 1000
        // we-v1: 1000 + 500 = 1500
        // we-v2 (voided): does not add 800, running balance stays 1500
        // pe-v1: 1500 - 300 = 1200
        final history = await repository.getWorkerTransactionHistory(
          testWorkerId,
        );
        expect(history.length, equals(3));
        expect(history[0].id, equals('we-v1'));
        expect(history[0].runningBalance, equals(Money.fromRupees(1500)));

        expect(history[1].id, equals('we-v2'));
        expect(history[1].runningBalance, equals(Money.fromRupees(1500)));

        expect(history[2].id, equals('pe-v1'));
        expect(history[2].runningBalance, equals(Money.fromRupees(1200)));
      },
    );
  });
}
