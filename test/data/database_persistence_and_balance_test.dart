import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_type_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/repositories/worker_ledger_repository.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_balance.dart';

void main() {
  group('Database On-Disk Persistence and Reopening', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('khetala_db_test_');
      dbFile = File('${tempDir.path}/test_khetala.sqlite');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('Data survives database close and reopens intact', () async {
      // 1. First session: open DB, insert records
      var db = AppDatabase.onDisk(dbFile);
      var householdDao = HouseholdDao(db);
      var workerDao = WorkerDao(db);
      var workTypeDao = WorkTypeDao(db);
      var workEntryDao = WorkEntryDao(db);
      var paymentEntryDao = PaymentEntryDao(db);

      await householdDao.createHousehold(
        Household(
          id: 'h1',
          name: 'Hilltop Farm',
          createdAt: DateTime.utc(2026, 4, 1),
        ),
      );

      await workerDao.insertWorkerWithAudit(
        Worker(
          id: 'w1',
          householdId: 'h1',
          name: 'Nabin Chemjong',
          openingBalance: Money.fromRupees(1500),
          createdAt: DateTime.utc(2026, 4, 1),
          clientId: 'client_w1',
        ),
        AuditEvent(
          id: 'aud_w1',
          householdId: 'h1',
          entityType: 'Worker',
          entityId: 'w1',
          action: AuditAction.create,
          performedBy: 'user_1',
          timestamp: DateTime.utc(2026, 4, 1),
        ),
      );

      await workTypeDao.insertWorkTypeWithAudit(
        WorkType(
          id: 'wt1',
          householdId: 'h1',
          nameEn: 'Tea Picking',
          nameNe: 'चिया टिप्ने',
          defaultRate: const Money.fromPaisa(33),
          unitLabelEn: 'kg',
          unitLabelNe: 'किलो',
          clientId: 'client_wt1',
        ),
        AuditEvent(
          id: 'aud_wt1',
          householdId: 'h1',
          entityType: 'WorkType',
          entityId: 'wt1',
          action: AuditAction.create,
          performedBy: 'user_1',
          timestamp: DateTime.utc(2026, 4, 1),
        ),
      );

      await workEntryDao.insertWorkEntryWithAudit(
        WorkEntry(
          id: 'we1',
          householdId: 'h1',
          workerId: 'w1',
          workTypeId: 'wt1',
          workDate: DateTime.utc(2026, 4, 2),
          applicableRate: const Money.fromPaisa(33),
          workAmount: DecimalQuantity.parse('15.5'),
          earnings: const Money.fromPaisa(
            512,
          ), // 15.5 * 33 = 511.5 -> 512 paisa
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.manual,
          createdAt: DateTime.utc(2026, 4, 2),
          createdBy: 'user_1',
          clientId: 'client_we1',
        ),
        AuditEvent(
          id: 'aud_we1',
          householdId: 'h1',
          entityType: 'WorkEntry',
          entityId: 'we1',
          action: AuditAction.create,
          performedBy: 'user_1',
          timestamp: DateTime.utc(2026, 4, 2),
        ),
      );

      await paymentEntryDao.insertPaymentEntryWithAudit(
        PaymentEntry(
          id: 'pe1',
          householdId: 'h1',
          workerId: 'w1',
          paymentDate: DateTime.utc(2026, 4, 3),
          amount: Money.fromRupees(1000), // 100,000 paisa
          paymentType: PaymentType.payment,
          createdAt: DateTime.utc(2026, 4, 3),
          createdBy: 'user_1',
          clientId: 'client_pe1',
        ),
        AuditEvent(
          id: 'aud_pe1',
          householdId: 'h1',
          entityType: 'PaymentEntry',
          entityId: 'pe1',
          action: AuditAction.create,
          performedBy: 'user_1',
          timestamp: DateTime.utc(2026, 4, 3),
        ),
      );

      // Close the database session
      await db.close();

      // 2. Second session: re-open DB from the same file on disk
      db = AppDatabase.onDisk(dbFile);
      workerDao = WorkerDao(db);
      workEntryDao = WorkEntryDao(db);
      paymentEntryDao = PaymentEntryDao(db);
      var ledgerRepo = WorkerLedgerRepository(
        workerDao: workerDao,
        workEntryDao: workEntryDao,
        paymentEntryDao: paymentEntryDao,
      );

      final reloadedWorker = await workerDao.getWorkerById('w1');
      expect(reloadedWorker, isNotNull);
      expect(reloadedWorker!.name, 'Nabin Chemjong');
      expect(reloadedWorker.openingBalance.inRupees, 1500);

      final balance = await ledgerRepo.getWorkerBalance('w1');
      // Opening balance = 1,500 rupees (150,000 paisa)
      // Active earnings = 512 paisa
      // Active payments = 1,000 rupees (100,000 paisa)
      // Net = 150000 + 512 - 100000 = 50512 paisa (रू 505.12)
      expect(balance.netBalance.inPaisa, 50512);
      expect(balance.status, BalanceStatus.owedToWorker);
      expect(balance.statusDescription, 'रू 505.12 owed to worker');

      await db.close();
    });
  });

  group('WorkerLedgerRepository - Balance Calculation Integration', () {
    late AppDatabase db;
    late WorkerDao workerDao;
    late WorkTypeDao workTypeDao;
    late WorkEntryDao workEntryDao;
    late PaymentEntryDao paymentEntryDao;
    late WorkerLedgerRepository ledgerRepo;

    setUp(() async {
      db = AppDatabase.inMemory();
      final householdDao = HouseholdDao(db);
      workerDao = WorkerDao(db);
      workTypeDao = WorkTypeDao(db);
      workEntryDao = WorkEntryDao(db);
      paymentEntryDao = PaymentEntryDao(db);
      ledgerRepo = WorkerLedgerRepository(
        workerDao: workerDao,
        workEntryDao: workEntryDao,
        paymentEntryDao: paymentEntryDao,
      );

      await householdDao.createHousehold(
        Household(
          id: 'h1',
          name: 'Tea Estate',
          createdAt: DateTime.utc(2026, 4, 1),
        ),
      );

      await workTypeDao.insertWorkTypeWithAudit(
        WorkType(
          id: 'wt1',
          householdId: 'h1',
          nameEn: 'Daily Labor',
          nameNe: 'दैनिक ज्याला',
          defaultRate: Money.fromRupees(600),
          unitLabelEn: 'day',
          unitLabelNe: 'दिन',
          clientId: 'client_wt1',
        ),
        AuditEvent(
          id: 'aud_wt1',
          householdId: 'h1',
          entityType: 'WorkType',
          entityId: 'wt1',
          action: AuditAction.create,
          performedBy: 'user_1',
          timestamp: DateTime.utc(2026, 4, 1),
        ),
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('Computes settled balance (zero)', () async {
      await workerDao.insertWorkerWithAudit(
        Worker(
          id: 'w_settled',
          householdId: 'h1',
          name: 'Settled Worker',
          openingBalance: Money.zero,
          createdAt: DateTime.utc(2026, 4, 1),
          clientId: 'client_w_settled',
        ),
        AuditEvent(
          id: 'aud_ws',
          householdId: 'h1',
          entityType: 'Worker',
          entityId: 'w_settled',
          action: AuditAction.create,
          performedBy: 'user_1',
          timestamp: DateTime.utc(2026, 4, 1),
        ),
      );

      await workEntryDao.insertWorkEntryWithAudit(
        WorkEntry(
          id: 'we_s1',
          householdId: 'h1',
          workerId: 'w_settled',
          workTypeId: 'wt1',
          workDate: DateTime.utc(2026, 4, 1),
          applicableRate: Money.fromRupees(600),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(600),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: DateTime.utc(2026, 4, 1),
          createdBy: 'user_1',
          clientId: 'client_we_s1',
        ),
        AuditEvent(
          id: 'aud_we_s1',
          householdId: 'h1',
          entityType: 'WorkEntry',
          entityId: 'we_s1',
          action: AuditAction.create,
          performedBy: 'user_1',
          timestamp: DateTime.utc(2026, 4, 1),
        ),
      );

      await paymentEntryDao.insertPaymentEntryWithAudit(
        PaymentEntry(
          id: 'pe_s1',
          householdId: 'h1',
          workerId: 'w_settled',
          paymentDate: DateTime.utc(2026, 4, 1),
          amount: Money.fromRupees(600),
          paymentType: PaymentType.payment,
          createdAt: DateTime.utc(2026, 4, 1),
          createdBy: 'user_1',
          clientId: 'client_pe_s1',
        ),
        AuditEvent(
          id: 'aud_pe_s1',
          householdId: 'h1',
          entityType: 'PaymentEntry',
          entityId: 'pe_s1',
          action: AuditAction.create,
          performedBy: 'user_1',
          timestamp: DateTime.utc(2026, 4, 1),
        ),
      );

      final balance = await ledgerRepo.getWorkerBalance('w_settled');
      expect(balance.netBalance.inPaisa, 0);
      expect(balance.status, BalanceStatus.settled);
      expect(balance.statusDescription, 'Account settled');
    });

    test('Computes negative balance (advance paid)', () async {
      await workerDao.insertWorkerWithAudit(
        Worker(
          id: 'w_adv',
          householdId: 'h1',
          name: 'Advance Worker',
          openingBalance: Money.zero,
          createdAt: DateTime.utc(2026, 4, 1),
          clientId: 'client_w_adv',
        ),
        AuditEvent(
          id: 'aud_wa',
          householdId: 'h1',
          entityType: 'Worker',
          entityId: 'w_adv',
          action: AuditAction.create,
          performedBy: 'user_1',
          timestamp: DateTime.utc(2026, 4, 1),
        ),
      );

      // Advance payment of 1,500 rupees before work
      await paymentEntryDao.insertPaymentEntryWithAudit(
        PaymentEntry(
          id: 'pe_a1',
          householdId: 'h1',
          workerId: 'w_adv',
          paymentDate: DateTime.utc(2026, 4, 1),
          amount: Money.fromRupees(1500),
          paymentType: PaymentType.advance,
          createdAt: DateTime.utc(2026, 4, 1),
          createdBy: 'user_1',
          clientId: 'client_pe_a1',
        ),
        AuditEvent(
          id: 'aud_pe_a1',
          householdId: 'h1',
          entityType: 'PaymentEntry',
          entityId: 'pe_a1',
          action: AuditAction.create,
          performedBy: 'user_1',
          timestamp: DateTime.utc(2026, 4, 1),
        ),
      );

      final balance = await ledgerRepo.getWorkerBalance('w_adv');
      expect(balance.netBalance.inPaisa, -150000);
      expect(balance.status, BalanceStatus.advancePaid);
      expect(balance.advanceAmount.inRupees, 1500);
      expect(balance.statusDescription, 'रू 1,500.00 advance paid');
    });

    test('Excludes voided entries from balance calculations', () async {
      await workerDao.insertWorkerWithAudit(
        Worker(
          id: 'w_void',
          householdId: 'h1',
          name: 'Void Worker',
          openingBalance: Money.zero,
          createdAt: DateTime.utc(2026, 4, 1),
          clientId: 'client_w_void',
        ),
        AuditEvent(
          id: 'aud_wv',
          householdId: 'h1',
          entityType: 'Worker',
          entityId: 'w_void',
          action: AuditAction.create,
          performedBy: 'user_1',
          timestamp: DateTime.utc(2026, 4, 1),
        ),
      );

      final entry1 = WorkEntry(
        id: 'we_v1',
        householdId: 'h1',
        workerId: 'w_void',
        workTypeId: 'wt1',
        workDate: DateTime.utc(2026, 4, 1),
        applicableRate: Money.fromRupees(600),
        workAmount: DecimalQuantity.parse('1.0'),
        earnings: Money.fromRupees(600),
        earningsSource: EarningsSource.calculated,
        attendanceType: AttendanceType.fullDay,
        createdAt: DateTime.utc(2026, 4, 1),
        createdBy: 'user_1',
        clientId: 'client_we_v1',
      );
      await workEntryDao.insertWorkEntryWithAudit(
        entry1,
        AuditEvent(
          id: 'aud_we_v1',
          householdId: 'h1',
          entityType: 'WorkEntry',
          entityId: 'we_v1',
          action: AuditAction.create,
          performedBy: 'user_1',
          timestamp: DateTime.utc(2026, 4, 1),
        ),
      );

      // Void entry1
      final voidedEntry = entry1.voidWithReason('Cancelled shift');
      await workEntryDao.voidWorkEntryWithAudit(
        voidedEntry,
        AuditEvent(
          id: 'aud_we_v1_void',
          householdId: 'h1',
          entityType: 'WorkEntry',
          entityId: 'we_v1',
          action: AuditAction.voidAction,
          performedBy: 'user_1',
          timestamp: DateTime.utc(2026, 4, 2),
        ),
      );

      // Insert active entry2
      await workEntryDao.insertWorkEntryWithAudit(
        WorkEntry(
          id: 'we_v2',
          householdId: 'h1',
          workerId: 'w_void',
          workTypeId: 'wt1',
          workDate: DateTime.utc(2026, 4, 2),
          applicableRate: Money.fromRupees(600),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(600),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: DateTime.utc(2026, 4, 2),
          createdBy: 'user_1',
          clientId: 'client_we_v2',
        ),
        AuditEvent(
          id: 'aud_we_v2',
          householdId: 'h1',
          entityType: 'WorkEntry',
          entityId: 'we_v2',
          action: AuditAction.create,
          performedBy: 'user_1',
          timestamp: DateTime.utc(2026, 4, 2),
        ),
      );

      final balance = await ledgerRepo.getWorkerBalance('w_void');
      // Only entry2 should be counted (600 rupees)
      expect(balance.totalActiveEarnings.inRupees, 600);
      expect(balance.netBalance.inRupees, 600);
      expect(balance.activeWorkEntriesCount, 1);
      expect(balance.voidedWorkEntriesCount, 1);
    });

    test(
      'Excludes sync-conflicted entries and flags hasPendingConflicts',
      () async {
        await workerDao.insertWorkerWithAudit(
          Worker(
            id: 'w_conflict',
            householdId: 'h1',
            name: 'Conflict Worker',
            openingBalance: Money.zero,
            createdAt: DateTime.utc(2026, 4, 1),
            clientId: 'client_w_conflict',
          ),
          AuditEvent(
            id: 'aud_wc',
            householdId: 'h1',
            entityType: 'Worker',
            entityId: 'w_conflict',
            action: AuditAction.create,
            performedBy: 'user_1',
            timestamp: DateTime.utc(2026, 4, 1),
          ),
        );

        // Normal entry
        await workEntryDao.insertWorkEntryWithAudit(
          WorkEntry(
            id: 'we_c1',
            householdId: 'h1',
            workerId: 'w_conflict',
            workTypeId: 'wt1',
            workDate: DateTime.utc(2026, 4, 1),
            applicableRate: Money.fromRupees(600),
            workAmount: DecimalQuantity.parse('1.0'),
            earnings: Money.fromRupees(600),
            earningsSource: EarningsSource.calculated,
            attendanceType: AttendanceType.fullDay,
            createdAt: DateTime.utc(2026, 4, 1),
            createdBy: 'user_1',
            syncStatus: SyncStatus.synced,
            clientId: 'client_we_c1',
          ),
          AuditEvent(
            id: 'aud_we_c1',
            householdId: 'h1',
            entityType: 'WorkEntry',
            entityId: 'we_c1',
            action: AuditAction.create,
            performedBy: 'user_1',
            timestamp: DateTime.utc(2026, 4, 1),
          ),
        );

        // Conflicted entry
        await workEntryDao.insertWorkEntryWithAudit(
          WorkEntry(
            id: 'we_c2',
            householdId: 'h1',
            workerId: 'w_conflict',
            workTypeId: 'wt1',
            workDate: DateTime.utc(2026, 4, 2),
            applicableRate: Money.fromRupees(600),
            workAmount: DecimalQuantity.parse('1.0'),
            earnings: Money.fromRupees(600),
            earningsSource: EarningsSource.calculated,
            attendanceType: AttendanceType.fullDay,
            createdAt: DateTime.utc(2026, 4, 2),
            createdBy: 'user_1',
            syncStatus: SyncStatus.conflict, // CONFLICT!
            clientId: 'client_we_c2',
          ),
          AuditEvent(
            id: 'aud_we_c2',
            householdId: 'h1',
            entityType: 'WorkEntry',
            entityId: 'we_c2',
            action: AuditAction.create,
            performedBy: 'user_1',
            timestamp: DateTime.utc(2026, 4, 2),
          ),
        );

        final balance = await ledgerRepo.getWorkerBalance('w_conflict');
        // Balance only includes we_c1 (600 rupees)
        expect(balance.totalActiveEarnings.inRupees, 600);
        expect(balance.netBalance.inRupees, 600);
        expect(balance.hasPendingConflicts, isTrue);
      },
    );
  });
}
