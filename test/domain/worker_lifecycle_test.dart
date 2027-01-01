import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/audit_event_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/rate_override_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_type_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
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
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_rate_override.dart';

void main() {
  late AppDatabase db;
  late HouseholdDao householdDao;
  late WorkerDao workerDao;
  late WorkTypeDao workTypeDao;
  late RateOverrideDao rateOverrideDao;
  late WorkEntryDao workEntryDao;
  late PaymentEntryDao paymentEntryDao;
  late AuditEventDao auditEventDao;

  const householdId = 'hh-test-lifecycle-1';
  const otherHouseholdId = 'hh-test-lifecycle-2';
  final now = DateTime.utc(2026, 11, 4, 10, 0, 0);

  setUp(() async {
    db = AppDatabase.inMemory();
    householdDao = HouseholdDao(db);
    workerDao = WorkerDao(db);
    workTypeDao = WorkTypeDao(db);
    rateOverrideDao = RateOverrideDao(db);
    workEntryDao = WorkEntryDao(db);
    paymentEntryDao = PaymentEntryDao(db);
    auditEventDao = AuditEventDao(db);

    // Setup households
    await householdDao.createHousehold(
      Household(
        id: householdId,
        name: 'Main Household',
        createdAt: now,
      ),
    );

    await householdDao.createHousehold(
      Household(
        id: otherHouseholdId,
        name: 'Other Household',
        createdAt: now,
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  Worker createSampleWorker({
    String id = 'worker-001',
    String name = 'Ram Bahadur',
    String hId = householdId,
    Money? openingBalance,
    bool isActive = true,
  }) {
    return Worker(
      id: id,
      householdId: hId,
      name: name,
      phone: '9841000000',
      address: 'Jhapa, Nepal',
      openingBalance: openingBalance ?? Money.zero,
      isActive: isActive,
      createdAt: now,
      updatedAt: now,
      syncStatus: SyncStatus.synced,
      clientId: id,
    );
  }

  group('Worker Archival and Restoration', () {
    test('archiving a worker sets isActive=false and logs archive audit event', () async {
      final worker = createSampleWorker();
      final createAudit = AuditEvent(
        id: 'aud-create-1',
        householdId: householdId,
        entityType: 'Worker',
        entityId: worker.id,
        action: AuditAction.create,
        performedBy: 'owner',
        timestamp: now,
      );
      await workerDao.insertWorkerWithAudit(worker, createAudit);

      // Verify initially active
      final activeWorkersBefore = await workerDao.getWorkersForHousehold(
        householdId,
        onlyActive: true,
      );
      expect(activeWorkersBefore.length, 1);
      expect(activeWorkersBefore.first.isActive, isTrue);

      // Archive worker
      final archiveAudit = AuditEvent(
        id: 'aud-archive-1',
        householdId: householdId,
        entityType: 'Worker',
        entityId: worker.id,
        action: AuditAction.archiveAction,
        performedBy: 'owner',
        timestamp: now.add(const Duration(minutes: 5)),
      );
      await workerDao.archiveWorkerWithAudit(worker, archiveAudit, archive: true);

      // Verify active list no longer includes archived worker
      final activeWorkersAfter = await workerDao.getWorkersForHousehold(
        householdId,
        onlyActive: true,
      );
      expect(activeWorkersAfter, isEmpty);

      // Verify full list still includes the worker with isActive = false
      final allWorkers = await workerDao.getWorkersForHousehold(
        householdId,
        onlyActive: false,
      );
      expect(allWorkers.length, 1);
      expect(allWorkers.first.isActive, isFalse);
      expect(allWorkers.first.syncStatus, SyncStatus.pending);

      // Verify audit event logged
      final audits = await auditEventDao.getAuditEventsForEntity(worker.id);
      expect(audits.any((a) => a.action == AuditAction.archiveAction), isTrue);
    });

    test('restoring an archived worker sets isActive=true and logs restore audit event', () async {
      final worker = createSampleWorker(isActive: false);
      final createAudit = AuditEvent(
        id: 'aud-create-2',
        householdId: householdId,
        entityType: 'Worker',
        entityId: worker.id,
        action: AuditAction.create,
        performedBy: 'owner',
        timestamp: now,
      );
      await workerDao.insertWorkerWithAudit(worker, createAudit);

      // Restore worker
      final restoreAudit = AuditEvent(
        id: 'aud-restore-1',
        householdId: householdId,
        entityType: 'Worker',
        entityId: worker.id,
        action: AuditAction.restoreAction,
        performedBy: 'owner',
        timestamp: now.add(const Duration(minutes: 10)),
      );
      await workerDao.archiveWorkerWithAudit(worker, restoreAudit, archive: false);

      // Verify active list includes restored worker
      final activeWorkers = await workerDao.getWorkersForHousehold(
        householdId,
        onlyActive: true,
      );
      expect(activeWorkers.length, 1);
      expect(activeWorkers.first.isActive, isTrue);

      // Verify audit event logged
      final audits = await auditEventDao.getAuditEventsForEntity(worker.id);
      expect(audits.any((a) => a.action == AuditAction.restoreAction), isTrue);
    });
  });

  group('Worker Permanent Deletion Protection & Rules', () {
    test('blocks permanent deletion when worker has work history', () async {
      final worker = createSampleWorker();
      await workerDao.insertWorkerWithAudit(
        worker,
        AuditEvent(
          id: 'aud-w-1',
          householdId: householdId,
          entityType: 'Worker',
          entityId: worker.id,
          action: AuditAction.create,
          performedBy: 'owner',
          timestamp: now,
        ),
      );

      // Create work type and work entry
      final workType = WorkType(
        id: 'wt-001',
        householdId: householdId,
        nameNe: 'रोपाई',
        nameEn: 'Planting',
        unitLabelNe: 'दिन',
        unitLabelEn: 'day',
        defaultRate: Money.fromRupees(600),
        clientId: 'wt-001',
      );
      await workTypeDao.insertWorkTypeWithAudit(
        workType,
        AuditEvent(
          id: 'aud-wt-1',
          householdId: householdId,
          entityType: 'WorkType',
          entityId: workType.id,
          action: AuditAction.create,
          performedBy: 'owner',
          timestamp: now,
        ),
      );

      final workEntry = WorkEntry(
        id: 'we-001',
        householdId: householdId,
        workerId: worker.id,
        workTypeId: workType.id,
        workDate: now,
        workAmount: DecimalQuantity.parse('1.0'),
        applicableRate: Money.fromRupees(600),
        earnings: Money.fromRupees(600),
        earningsSource: EarningsSource.calculated,
        attendanceType: AttendanceType.fullDay,
        status: WorkEntryStatus.active,
        createdAt: now,
        createdBy: 'user_owner',
        clientId: 'we-001',
      );
      await workEntryDao.insertWorkEntryWithAudit(
        workEntry,
        AuditEvent(
          id: 'aud-we-1',
          householdId: householdId,
          entityType: 'WorkEntry',
          entityId: workEntry.id,
          action: AuditAction.create,
          performedBy: 'owner',
          timestamp: now,
        ),
      );

      // Verify financial summary reports records
      final summary = await workerDao.getWorkerFinancialSummary(worker.id);
      expect(summary.hasFinancialRecords, isTrue);
      expect(summary.workEntriesCount, 1);

      // Attempt permanent deletion — MUST THROW ValidationException
      final deleteAudit = AuditEvent(
        id: 'aud-del-fail',
        householdId: householdId,
        entityType: 'Worker',
        entityId: worker.clientId,
        action: AuditAction.deleteAction,
        performedBy: 'owner',
        timestamp: now,
      );

      expect(
        () => workerDao.deleteWorkerWithAudit(worker, deleteAudit),
        throwsA(isA<ValidationException>()),
      );

      // Ensure worker still exists in DB
      final workerInDb = await workerDao.getWorkerById(worker.id);
      expect(workerInDb, isNotNull);
    });

    test('blocks permanent deletion when worker has payment history', () async {
      final worker = createSampleWorker();
      await workerDao.insertWorkerWithAudit(
        worker,
        AuditEvent(
          id: 'aud-w-2',
          householdId: householdId,
          entityType: 'Worker',
          entityId: worker.id,
          action: AuditAction.create,
          performedBy: 'owner',
          timestamp: now,
        ),
      );

      final payment = PaymentEntry(
        id: 'pay-001',
        householdId: householdId,
        workerId: worker.id,
        paymentDate: now,
        amount: Money.fromRupees(500),
        paymentType: PaymentType.payment,
        status: PaymentEntryStatus.active,
        createdAt: now,
        createdBy: 'user_owner',
        clientId: 'pay-001',
      );
      await paymentEntryDao.insertPaymentEntryWithAudit(
        payment,
        AuditEvent(
          id: 'aud-p-1',
          householdId: householdId,
          entityType: 'PaymentEntry',
          entityId: payment.id,
          action: AuditAction.create,
          performedBy: 'owner',
          timestamp: now,
        ),
      );

      final summary = await workerDao.getWorkerFinancialSummary(worker.id);
      expect(summary.hasFinancialRecords, isTrue);
      expect(summary.paymentEntriesCount, 1);

      final deleteAudit = AuditEvent(
        id: 'aud-del-fail-pay',
        householdId: householdId,
        entityType: 'Worker',
        entityId: worker.clientId,
        action: AuditAction.deleteAction,
        performedBy: 'owner',
        timestamp: now,
      );

      expect(
        () => workerDao.deleteWorkerWithAudit(worker, deleteAudit),
        throwsA(isA<ValidationException>()),
      );

      final workerInDb = await workerDao.getWorkerById(worker.id);
      expect(workerInDb, isNotNull);
    });

    test('blocks permanent deletion when worker has non-zero opening balance', () async {
      final workerWithBalance = createSampleWorker(
        id: 'worker-bal',
        openingBalance: Money.fromRupees(1500),
      );
      await workerDao.insertWorkerWithAudit(
        workerWithBalance,
        AuditEvent(
          id: 'aud-w-bal',
          householdId: householdId,
          entityType: 'Worker',
          entityId: workerWithBalance.id,
          action: AuditAction.create,
          performedBy: 'owner',
          timestamp: now,
        ),
      );

      final summary = await workerDao.getWorkerFinancialSummary(workerWithBalance.id);
      expect(summary.hasFinancialRecords, isTrue);
      expect(summary.openingBalance, Money.fromRupees(1500));

      final deleteAudit = AuditEvent(
        id: 'aud-del-fail-bal',
        householdId: householdId,
        entityType: 'Worker',
        entityId: workerWithBalance.clientId,
        action: AuditAction.deleteAction,
        performedBy: 'owner',
        timestamp: now,
      );

      expect(
        () => workerDao.deleteWorkerWithAudit(workerWithBalance, deleteAudit),
        throwsA(isA<ValidationException>()),
      );

      final workerInDb = await workerDao.getWorkerById(workerWithBalance.id);
      expect(workerInDb, isNotNull);
    });

    test('blocks permanent deletion when worker has rate overrides configured', () async {
      final worker = createSampleWorker(id: 'worker-ro');
      await workerDao.insertWorkerWithAudit(
        worker,
        AuditEvent(
          id: 'aud-w-ro',
          householdId: householdId,
          entityType: 'Worker',
          entityId: worker.id,
          action: AuditAction.create,
          performedBy: 'owner',
          timestamp: now,
        ),
      );

      final workType = WorkType(
        id: 'wt-002',
        householdId: householdId,
        nameNe: 'गोडमेल',
        nameEn: 'Weeding',
        unitLabelNe: 'दिन',
        unitLabelEn: 'day',
        defaultRate: Money.fromRupees(500),
        clientId: 'wt-002',
      );
      await workTypeDao.insertWorkTypeWithAudit(
        workType,
        AuditEvent(
          id: 'aud-wt-2',
          householdId: householdId,
          entityType: 'WorkType',
          entityId: workType.id,
          action: AuditAction.create,
          performedBy: 'owner',
          timestamp: now,
        ),
      );

      final override = WorkerRateOverride(
        id: 'ro-001',
        workerId: worker.id,
        workTypeId: workType.id,
        rate: Money.fromRupees(550),
        effectiveFrom: now,
        clientId: 'ro-001',
      );
      await rateOverrideDao.insertOverrideWithAudit(
        override,
        AuditEvent(
          id: 'aud-ro-1',
          householdId: householdId,
          entityType: 'WorkerRateOverride',
          entityId: override.id,
          action: AuditAction.create,
          performedBy: 'owner',
          timestamp: now,
        ),
      );

      final summary = await workerDao.getWorkerFinancialSummary(worker.id);
      expect(summary.hasFinancialRecords, isTrue);
      expect(summary.rateOverridesCount, 1);

      final deleteAudit = AuditEvent(
        id: 'aud-del-fail-ro',
        householdId: householdId,
        entityType: 'Worker',
        entityId: worker.clientId,
        action: AuditAction.deleteAction,
        performedBy: 'owner',
        timestamp: now,
      );

      expect(
        () => workerDao.deleteWorkerWithAudit(worker, deleteAudit),
        throwsA(isA<ValidationException>()),
      );
    });

    test('succeeds in permanent deletion when worker has zero financial records', () async {
      final cleanWorker = createSampleWorker(id: 'clean-worker-001');
      await workerDao.insertWorkerWithAudit(
        cleanWorker,
        AuditEvent(
          id: 'aud-clean-1',
          householdId: householdId,
          entityType: 'Worker',
          entityId: cleanWorker.id,
          action: AuditAction.create,
          performedBy: 'owner',
          timestamp: now,
        ),
      );

      final summary = await workerDao.getWorkerFinancialSummary(cleanWorker.id);
      expect(summary.hasFinancialRecords, isFalse);

      final deleteAudit = AuditEvent(
        id: 'aud-del-success',
        householdId: householdId,
        entityType: 'Worker',
        entityId: cleanWorker.clientId,
        action: AuditAction.deleteAction,
        performedBy: 'owner',
        timestamp: now.add(const Duration(minutes: 5)),
      );

      await workerDao.deleteWorkerWithAudit(cleanWorker, deleteAudit);

      // Verify worker is completely removed from SQLite
      final workerInDb = await workerDao.getWorkerById(cleanWorker.id);
      expect(workerInDb, isNull);

      // Verify audit trail recorded deletion
      final audits = await auditEventDao.getAuditEventsForHousehold(householdId);
      expect(audits.any((a) => a.action == AuditAction.deleteAction), isTrue);
    });

    test('protects against deleting or archiving another household\'s worker', () async {
      final workerInOtherHh = createSampleWorker(
        id: 'worker-hh2',
        hId: otherHouseholdId,
      );
      await workerDao.insertWorkerWithAudit(
        workerInOtherHh,
        AuditEvent(
          id: 'aud-other-hh',
          householdId: otherHouseholdId,
          entityType: 'Worker',
          entityId: workerInOtherHh.id,
          action: AuditAction.create,
          performedBy: 'other-owner',
          timestamp: now,
        ),
      );

      // Attempt to archive with household-1 audit
      final archiveMismatchedAudit = AuditEvent(
        id: 'aud-arch-mismatch',
        householdId: householdId,
        entityType: 'Worker',
        entityId: workerInOtherHh.id,
        action: AuditAction.archiveAction,
        performedBy: 'owner',
        timestamp: now,
      );

      expect(
        () => workerDao.archiveWorkerWithAudit(
          workerInOtherHh,
          archiveMismatchedAudit,
          archive: true,
        ),
        throwsA(isA<ValidationException>()),
      );

      // Attempt to delete with household-1 audit
      final deleteMismatchedAudit = AuditEvent(
        id: 'aud-del-mismatch',
        householdId: householdId,
        entityType: 'Worker',
        entityId: workerInOtherHh.clientId,
        action: AuditAction.deleteAction,
        performedBy: 'owner',
        timestamp: now,
      );

      expect(
        () => workerDao.deleteWorkerWithAudit(
          workerInOtherHh,
          deleteMismatchedAudit,
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });
}
