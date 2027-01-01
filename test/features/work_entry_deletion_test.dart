import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/audit_event_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_type_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/calculate_worker_balance.dart';

void main() {
  late AppDatabase db;
  late HouseholdDao householdDao;
  late WorkerDao workerDao;
  late WorkTypeDao workTypeDao;
  late WorkEntryDao workEntryDao;
  late AuditEventDao auditEventDao;
  const calculateBalance = CalculateWorkerBalance();

  const householdId = 'hh-we-del-01';
  final now = DateTime.utc(2026, 11, 4, 12, 0, 0);

  setUp(() async {
    db = AppDatabase.inMemory();
    householdDao = HouseholdDao(db);
    workerDao = WorkerDao(db);
    workTypeDao = WorkTypeDao(db);
    workEntryDao = WorkEntryDao(db);
    auditEventDao = AuditEventDao(db);

    await householdDao.createHousehold(
      Household(
        id: householdId,
        name: 'Test Household',
        createdAt: now,
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('work entry deletion updates balance, earnings, and records audit trail', () async {
    // 1. Create worker with initial opening balance of Rs 1,000
    final worker = Worker(
      id: 'worker-we-1',
      householdId: householdId,
      name: 'Shyam Sundar',
      openingBalance: Money.fromRupees(1000),
      createdAt: now,
      updatedAt: now,
      clientId: 'worker-we-1',
    );
    await workerDao.insertWorkerWithAudit(
      worker,
      AuditEvent(
        id: 'aud-w1',
        householdId: householdId,
        entityType: 'Worker',
        entityId: worker.id,
        action: AuditAction.create,
        performedBy: 'owner',
        timestamp: now,
      ),
    );

    // 2. Create work type
    final workType = WorkType(
      id: 'wt-01',
      householdId: householdId,
      nameNe: 'हलो जोत्ने',
      nameEn: 'Ploughing',
      unitLabelNe: 'दिन',
      unitLabelEn: 'day',
      defaultRate: Money.fromRupees(800),
      clientId: 'wt-01',
    );
    await workTypeDao.insertWorkTypeWithAudit(
      workType,
      AuditEvent(
        id: 'aud-wt1',
        householdId: householdId,
        entityType: 'WorkType',
        entityId: workType.id,
        action: AuditAction.create,
        performedBy: 'owner',
        timestamp: now,
      ),
    );

    // 3. Insert Work Entry 1 (Rs 800)
    final entry1 = WorkEntry(
      id: 'we-entry-1',
      householdId: householdId,
      workerId: worker.id,
      workTypeId: workType.id,
      workDate: now,
      workAmount: DecimalQuantity.parse('1.0'),
      applicableRate: Money.fromRupees(800),
      earnings: Money.fromRupees(800),
      earningsSource: EarningsSource.calculated,
      attendanceType: AttendanceType.fullDay,
      status: WorkEntryStatus.active,
      createdAt: now,
      createdBy: 'user_owner',
      clientId: 'we-entry-1',
    );
    await workEntryDao.insertWorkEntryWithAudit(
      entry1,
      AuditEvent(
        id: 'aud-we1',
        householdId: householdId,
        entityType: 'WorkEntry',
        entityId: entry1.id,
        action: AuditAction.create,
        performedBy: 'owner',
        timestamp: now,
      ),
    );

    // 4. Insert Work Entry 2 (Rs 1,200)
    final entry2 = WorkEntry(
      id: 'we-entry-2',
      householdId: householdId,
      workerId: worker.id,
      workTypeId: workType.id,
      workDate: now.add(const Duration(days: 1)),
      workAmount: DecimalQuantity.parse('1.5'),
      applicableRate: Money.fromRupees(800),
      earnings: Money.fromRupees(1200),
      earningsSource: EarningsSource.calculated,
      attendanceType: AttendanceType.fullDay,
      status: WorkEntryStatus.active,
      createdAt: now.add(const Duration(days: 1)),
      createdBy: 'user_owner',
      clientId: 'we-entry-2',
    );
    await workEntryDao.insertWorkEntryWithAudit(
      entry2,
      AuditEvent(
        id: 'aud-we2',
        householdId: householdId,
        entityType: 'WorkEntry',
        entityId: entry2.id,
        action: AuditAction.create,
        performedBy: 'owner',
        timestamp: now.add(const Duration(days: 1)),
      ),
    );

    // Initial check: balance should be 1000 + 800 + 1200 = 3000
    var entries = await workEntryDao.getWorkEntriesForWorker(worker.id);
    var balance = calculateBalance.execute(
      workerId: worker.id,
      openingBalance: worker.openingBalance,
      workEntries: entries,
      paymentEntries: const [],
    );
    expect(balance.totalActiveEarnings, Money.fromRupees(2000));
    expect(balance.netBalance, Money.fromRupees(3000));

    // 5. Delete Work Entry 1 (audited void)
    final voidedEntry1 = entry1.voidWithReason('Deleted by user');
    final deleteAudit = AuditEvent(
      id: 'aud-del-we1',
      householdId: householdId,
      entityType: 'WorkEntry',
      entityId: voidedEntry1.id,
      action: AuditAction.voidAction,
      performedBy: 'owner',
      timestamp: now.add(const Duration(days: 2)),
      beforeSnapshot: 'Status: active, Earnings: ${entry1.earnings.inPaisa}',
      afterSnapshot: 'Status: voided, Reason: Deleted by user',
    );

    await workEntryDao.voidWorkEntryWithAudit(voidedEntry1, deleteAudit);

    // 6. Verify Work Entry 1 is now VOIDED and has voidReason
    final entryInDb = await workEntryDao.getWorkEntryById(entry1.id);
    expect(entryInDb, isNotNull);
    expect(entryInDb!.status, WorkEntryStatus.voided);
    expect(entryInDb.voidReason, 'Deleted by user');
    expect(entryInDb.syncStatus, SyncStatus.pending);

    // 7. Verify balance is recalculated excluding the deleted entry
    entries = await workEntryDao.getWorkEntriesForWorker(worker.id);
    balance = calculateBalance.execute(
      workerId: worker.id,
      openingBalance: worker.openingBalance,
      workEntries: entries,
      paymentEntries: const [],
    );

    // Total earnings now only has entry2 (1200)
    expect(balance.totalActiveEarnings, Money.fromRupees(1200));
    // Net balance is opening (1000) + 1200 = 2200
    expect(balance.netBalance, Money.fromRupees(2200));

    // 8. Verify audit trail has the event
    final audits = await auditEventDao.getAuditEventsForEntity(entry1.id);
    expect(audits.length, 2); // create + void
    final voidAudit = audits.firstWhere((a) => a.action == AuditAction.voidAction);
    expect(voidAudit.beforeSnapshot, contains('Earnings: 80000'));
    expect(voidAudit.afterSnapshot, contains('Reason: Deleted by user'));
  });

  test('offline work entry deletion marks syncStatus as pending for subsequent sync', () async {
    final worker = Worker(
      id: 'worker-we-offline',
      householdId: householdId,
      name: 'Offline Worker',
      createdAt: now,
      updatedAt: now,
      clientId: 'worker-we-offline',
    );
    await workerDao.insertWorkerWithAudit(
      worker,
      AuditEvent(
        id: 'aud-wof',
        householdId: householdId,
        entityType: 'Worker',
        entityId: worker.id,
        action: AuditAction.create,
        performedBy: 'owner',
        timestamp: now,
      ),
    );

    final workType = WorkType(
      id: 'wt-of',
      householdId: householdId,
      nameNe: 'गोडमेल',
      nameEn: 'Weeding',
      unitLabelNe: 'दिन',
      unitLabelEn: 'day',
      defaultRate: Money.fromRupees(400),
      clientId: 'wt-of',
    );
    await workTypeDao.insertWorkTypeWithAudit(
      workType,
      AuditEvent(
        id: 'aud-wtof',
        householdId: householdId,
        entityType: 'WorkType',
        entityId: workType.id,
        action: AuditAction.create,
        performedBy: 'owner',
        timestamp: now,
      ),
    );

    final entry = WorkEntry(
      id: 'we-offline-1',
      householdId: householdId,
      workerId: worker.id,
      workTypeId: workType.id,
      workDate: now,
      workAmount: DecimalQuantity.parse('1.0'),
      applicableRate: Money.fromRupees(400),
      earnings: Money.fromRupees(400),
      earningsSource: EarningsSource.calculated,
      attendanceType: AttendanceType.fullDay,
      status: WorkEntryStatus.active,
      createdAt: now,
      createdBy: 'user_owner',
      syncStatus: SyncStatus.synced, // was previously synced
      clientId: 'we-offline-1',
    );
    await workEntryDao.insertWorkEntryWithAudit(
      entry,
      AuditEvent(
        id: 'aud-weof',
        householdId: householdId,
        entityType: 'WorkEntry',
        entityId: entry.id,
        action: AuditAction.create,
        performedBy: 'owner',
        timestamp: now,
      ),
    );

    // Delete while offline
    final voided = entry.voidWithReason('Offline delete test');
    final deleteAudit = AuditEvent(
      id: 'aud-del-offline',
      householdId: householdId,
      entityType: 'WorkEntry',
      entityId: voided.id,
      action: AuditAction.voidAction,
      performedBy: 'owner',
      timestamp: now.add(const Duration(hours: 1)),
      beforeSnapshot: 'Status: active, Earnings: 40000',
      afterSnapshot: 'Status: voided, Reason: Offline delete test',
      syncStatus: SyncStatus.pending,
    );
    await workEntryDao.voidWorkEntryWithAudit(voided, deleteAudit);

    // Verify it is pending sync in local DB
    final inDb = await workEntryDao.getWorkEntryById(entry.id);
    expect(inDb!.status, WorkEntryStatus.voided);
    expect(inDb.syncStatus, SyncStatus.pending);

    // Verify audit event is pending sync
    final audits = await auditEventDao.getAuditEventsForEntity(entry.id);
    final auditInDb = audits.firstWhere((a) => a.action == AuditAction.voidAction);
    expect(auditInDb.syncStatus, SyncStatus.pending);
  });
}
