import 'dart:convert';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/audit_event_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/sync_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_type_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/data/services/conflict_resolution_service.dart';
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
import 'package:drift/drift.dart' as drift;
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late SyncDao syncDao;
  late HouseholdDao householdDao;
  late WorkerDao workerDao;
  late WorkTypeDao workTypeDao;
  late WorkEntryDao workEntryDao;
  late PaymentEntryDao paymentEntryDao;
  late AuditEventDao auditEventDao;
  late ConflictResolutionService conflictService;
  late CalculateWorkerBalance calculateBalance;

  const testHouseholdId = 'hh-conflict-01';
  const testWorkerId = 'worker-c-01';
  const testWorkTypeId = 'wt-c-01';

  setUp(() async {
    db = AppDatabase.inMemory();
    syncDao = SyncDao(db);
    householdDao = HouseholdDao(db);
    workerDao = WorkerDao(db);
    workTypeDao = WorkTypeDao(db);
    workEntryDao = WorkEntryDao(db);
    paymentEntryDao = PaymentEntryDao(db);
    auditEventDao = AuditEventDao(db);
    conflictService = ConflictResolutionService(syncDao: syncDao);
    calculateBalance = CalculateWorkerBalance();

    // Seed base household, worker, work type
    await householdDao.createHousehold(
      Household(
        id: testHouseholdId,
        name: 'Conflict Test Farm',
        ownerUserId: 'owner-01',
        createdAt: DateTime.utc(2026, 1, 1),
        syncStatus: SyncStatus.synced,
      ),
    );

    final worker = Worker(
      id: testWorkerId,
      householdId: testHouseholdId,
      clientId: 'client-w-01',
      name: 'Ram Bahadur',
      createdAt: DateTime.utc(2026, 1, 1),
      syncStatus: SyncStatus.synced,
    );
    await db.into(db.workers).insert(EntityMappers.workerToCompanion(worker));

    final workType = WorkType(
      id: testWorkTypeId,
      householdId: testHouseholdId,
      clientId: 'client-wt-01',
      nameEn: 'Plowing',
      nameNe: 'जोत्ने',
      unitLabelEn: 'Day',
      unitLabelNe: 'दिन',
      defaultRate: Money.fromPaisa(80000), // Rs 800
      createdAt: DateTime.utc(2026, 1, 1),
      syncStatus: SyncStatus.synced,
    );
    await db
        .into(db.workTypes)
        .insert(EntityMappers.workTypeToCompanion(workType));
  });

  tearDown(() async {
    await db.close();
  });

  group('ConflictResolutionService & SyncDao - WorkEntry Conflicts', () {
    test(
      'resolves WorkEntry conflict with keepLocal: marks pending, audits, updates balance',
      () async {
        // 1. Insert a conflicted WorkEntry
        final entry = WorkEntry(
          id: 'we-conflict-01',
          householdId: testHouseholdId,
          clientId: 'client-we-01',
          workerId: testWorkerId,
          workTypeId: testWorkTypeId,
          workDate: DateTime.utc(2026, 3, 10),
          attendanceType: AttendanceType.fullDay,
          workAmount: DecimalQuantity.parse('1.0'),
          earningsSource: EarningsSource.calculated,
          applicableRate: Money.fromPaisa(80000),
          earnings: Money.fromPaisa(80000),
          status: WorkEntryStatus.active,
          createdAt: DateTime.utc(2026, 3, 10, 8, 0),
          createdBy: 'user_1',
          syncStatus: SyncStatus.conflict,
        );
        await db
            .into(db.workEntries)
            .insert(EntityMappers.workEntryToCompanion(entry));

        // Record a conflict audit event simulating remote state
        await db
            .into(db.auditEvents)
            .insert(
              AuditEventsCompanion(
                id: const drift.Value('audit-conflict-we-1'),
                householdId: const drift.Value(testHouseholdId),
                entityType: const drift.Value('WorkEntry'),
                entityId: const drift.Value('we-conflict-01'),
                action: drift.Value(AuditAction.syncConflict.name),
                performedBy: const drift.Value('system_sync'),
                timestamp: drift.Value(DateTime.utc(2026, 3, 11)),
                afterSnapshot: drift.Value(
                  jsonEncode({
                    'status': 'voided',
                    'voidReason': 'Remote void by second phone',
                  }),
                ),
                syncStatus: const drift.Value('synced'),
              ),
            );

        // 2. Before resolution, balance calculation flags uncertainty
        final initialEntries = await workEntryDao.getWorkEntriesForWorker(
          testWorkerId,
        );
        final initialBalance = calculateBalance.execute(
          workerId: testWorkerId,
          openingBalance: Money.zero,
          workEntries: initialEntries,
          paymentEntries: const [],
        );
        expect(initialBalance.hasPendingConflicts, isTrue);
        expect(initialBalance.totalActiveEarnings, Money.zero);

        // 3. Service returns conflict item
        final conflicts = await conflictService.getPendingConflicts(
          testHouseholdId,
        );
        expect(conflicts.length, 1);
        final conflict = conflicts.first;
        expect(conflict.entityType, ConflictEntityType.workEntry);
        expect(conflict.clientId, 'client-we-01');
        expect(conflict.localData['status'], 'active');
        expect(conflict.remoteData['status'], 'voided');

        // 4. Resolve by choosing keepLocal
        await conflictService.resolveConflict(
          item: conflict,
          choice: ConflictResolutionChoice.keepLocal,
          resolvedBy: 'test-user-ramesh',
        );

        // 5. Verify local state
        final resolvedEntry = await workEntryDao.getWorkEntryById(
          'we-conflict-01',
        );
        expect(resolvedEntry!.status, WorkEntryStatus.active);
        expect(resolvedEntry.syncStatus, SyncStatus.pending);

        // 6. Verify audit event was logged with action 'correct'
        final audits = await auditEventDao.getAuditEventsForHousehold(
          testHouseholdId,
        );
        final correctionAudit = audits.firstWhere(
          (a) => a.action == AuditAction.correct,
        );
        expect(correctionAudit.entityType, 'WorkEntry');
        expect(correctionAudit.performedBy, 'test-user-ramesh');

        // 7. Balance is no longer uncertain and includes the active Rs 800
        final updatedEntries = await workEntryDao.getWorkEntriesForWorker(
          testWorkerId,
        );
        final updatedBalance = calculateBalance.execute(
          workerId: testWorkerId,
          openingBalance: Money.zero,
          workEntries: updatedEntries,
          paymentEntries: const [],
        );
        expect(updatedBalance.hasPendingConflicts, isFalse);
        expect(updatedBalance.totalActiveEarnings, Money.fromPaisa(80000));
        expect(updatedBalance.netBalance, Money.fromPaisa(80000));
      },
    );

    test(
      'resolves WorkEntry conflict with applyRemote: updates status, preserves immutable financial fields',
      () async {
        // 1. Local WorkEntry is active
        final entry = WorkEntry(
          id: 'we-conflict-02',
          householdId: testHouseholdId,
          clientId: 'client-we-02',
          workerId: testWorkerId,
          workTypeId: testWorkTypeId,
          workDate: DateTime.utc(2026, 3, 10),
          attendanceType: AttendanceType.fullDay,
          workAmount: DecimalQuantity.parse('1.0'),
          earningsSource: EarningsSource.calculated,
          applicableRate: Money.fromPaisa(80000),
          earnings: Money.fromPaisa(80000),
          status: WorkEntryStatus.active,
          createdAt: DateTime.utc(2026, 3, 10, 8, 0),
          createdBy: 'user_1',
          syncStatus: SyncStatus.conflict,
        );
        await db
            .into(db.workEntries)
            .insert(EntityMappers.workEntryToCompanion(entry));

        // Conflict audit holds remote voided status
        await db
            .into(db.auditEvents)
            .insert(
              AuditEventsCompanion(
                id: const drift.Value('audit-conflict-we-2'),
                householdId: const drift.Value(testHouseholdId),
                entityType: const drift.Value('WorkEntry'),
                entityId: const drift.Value('we-conflict-02'),
                action: drift.Value(AuditAction.syncConflict.name),
                performedBy: const drift.Value('system_sync'),
                timestamp: drift.Value(DateTime.utc(2026, 3, 11)),
                afterSnapshot: drift.Value(
                  jsonEncode({
                    'status': 'voided',
                    'voidReason': 'Double entered accidentally',
                    'notes': 'Resolved remote override',
                  }),
                ),
                syncStatus: const drift.Value('synced'),
              ),
            );

        final conflicts = await conflictService.getPendingConflicts(
          testHouseholdId,
        );
        expect(conflicts.length, 1);

        // 2. Resolve by applying remote
        await conflictService.resolveConflict(
          item: conflicts.first,
          choice: ConflictResolutionChoice.applyRemote,
          resolvedBy: 'test-user-ramesh',
        );

        // 3. Local record has remote voided status and voidReason
        final resolvedEntry = await workEntryDao.getWorkEntryById(
          'we-conflict-02',
        );
        expect(resolvedEntry!.status, WorkEntryStatus.voided);
        expect(resolvedEntry.voidReason, 'Double entered accidentally');
        expect(resolvedEntry.syncStatus, SyncStatus.pending);

        // INVARIANT: Financial snapshot is strictly preserved
        expect(resolvedEntry.earnings, Money.fromPaisa(80000));
        expect(resolvedEntry.applicableRate, Money.fromPaisa(80000));
        expect(
          resolvedEntry.createdAt.toUtc(),
          DateTime.utc(2026, 3, 10, 8, 0),
        );

        // 4. Worker balance does NOT count voided earnings, and uncertainty is cleared
        final updatedEntries = await workEntryDao.getWorkEntriesForWorker(
          testWorkerId,
        );
        final updatedBalance = calculateBalance.execute(
          workerId: testWorkerId,
          openingBalance: Money.zero,
          workEntries: updatedEntries,
          paymentEntries: const [],
        );
        expect(updatedBalance.hasPendingConflicts, isFalse);
        expect(updatedBalance.totalActiveEarnings, Money.zero);
        expect(updatedBalance.netBalance, Money.zero);
      },
    );
  });

  group('ConflictResolutionService & SyncDao - PaymentEntry Conflicts', () {
    test(
      'resolves PaymentEntry conflict with applyRemote: preserves immutable amount and marks pending',
      () async {
        final payment = PaymentEntry(
          id: 'pe-conflict-01',
          householdId: testHouseholdId,
          clientId: 'client-pe-01',
          workerId: testWorkerId,
          paymentDate: DateTime.utc(2026, 3, 12),
          paymentType: PaymentType.payment,
          amount: Money.fromPaisa(50000), // Rs 500
          status: PaymentEntryStatus.active,
          createdAt: DateTime.utc(2026, 3, 12, 10, 0),
          createdBy: 'user_1',
          syncStatus: SyncStatus.conflict,
        );
        await db
            .into(db.paymentEntries)
            .insert(EntityMappers.paymentEntryToCompanion(payment));

        await db
            .into(db.auditEvents)
            .insert(
              AuditEventsCompanion(
                id: const drift.Value('audit-conflict-pe-1'),
                householdId: const drift.Value(testHouseholdId),
                entityType: const drift.Value('PaymentEntry'),
                entityId: const drift.Value('pe-conflict-01'),
                action: drift.Value(AuditAction.syncConflict.name),
                performedBy: const drift.Value('system_sync'),
                timestamp: drift.Value(DateTime.utc(2026, 3, 13)),
                afterSnapshot: drift.Value(
                  jsonEncode({
                    'status': 'voided',
                    'voidReason': 'Payment was canceled and reissued in cash',
                  }),
                ),
                syncStatus: const drift.Value('synced'),
              ),
            );

        final conflicts = await conflictService.getPendingConflicts(
          testHouseholdId,
        );
        expect(conflicts.length, 1);
        final conflict = conflicts.first;
        expect(conflict.entityType, ConflictEntityType.paymentEntry);

        await conflictService.resolveConflict(
          item: conflict,
          choice: ConflictResolutionChoice.applyRemote,
          resolvedBy: 'test-user-ramesh',
        );

        final resolvedPayment = await paymentEntryDao.getPaymentEntryById(
          'pe-conflict-01',
        );
        expect(resolvedPayment!.status, PaymentEntryStatus.voided);
        expect(
          resolvedPayment.voidReason,
          'Payment was canceled and reissued in cash',
        );
        expect(resolvedPayment.syncStatus, SyncStatus.pending);
        // INVARIANT: Financial amount is immutable
        expect(resolvedPayment.amount, Money.fromPaisa(50000));
      },
    );
  });

  group(
    'ConflictResolutionService & SyncDao - Worker and WorkType Conflicts',
    () {
      test(
        'resolves Worker conflict with applyRemote: updates mutable fields',
        () async {
          // Mark worker conflicted
          await (db.update(
            db.workers,
          )..where((tbl) => tbl.id.equals(testWorkerId))).write(
            const WorkersCompanion(syncStatus: drift.Value('conflict')),
          );

          await db
              .into(db.auditEvents)
              .insert(
                AuditEventsCompanion(
                  id: const drift.Value('audit-conflict-w-1'),
                  householdId: const drift.Value(testHouseholdId),
                  entityType: const drift.Value('Worker'),
                  entityId: const drift.Value(testWorkerId),
                  action: drift.Value(AuditAction.syncConflict.name),
                  performedBy: const drift.Value('system_sync'),
                  timestamp: drift.Value(DateTime.utc(2026, 3, 13)),
                  afterSnapshot: drift.Value(
                    jsonEncode({
                      'name': 'Ram Bahadur Thapa',
                      'phone': '9841234567',
                    }),
                  ),
                  syncStatus: const drift.Value('synced'),
                ),
              );

          final conflicts = await conflictService.getPendingConflicts(
            testHouseholdId,
          );
          expect(conflicts.length, 1);
          expect(conflicts.first.entityType, ConflictEntityType.worker);

          await conflictService.resolveConflict(
            item: conflicts.first,
            choice: ConflictResolutionChoice.applyRemote,
            resolvedBy: 'test-user-ramesh',
          );

          final updatedWorker = await workerDao.getWorkerById(testWorkerId);
          expect(updatedWorker!.name, 'Ram Bahadur Thapa');
          expect(updatedWorker.phone, '9841234567');
          expect(updatedWorker.syncStatus, SyncStatus.pending);
        },
      );

      test(
        'resolves WorkType conflict with applyRemote: updates default rate and marks pending',
        () async {
          await (db.update(
            db.workTypes,
          )..where((tbl) => tbl.id.equals(testWorkTypeId))).write(
            const WorkTypesCompanion(syncStatus: drift.Value('conflict')),
          );

          await db
              .into(db.auditEvents)
              .insert(
                AuditEventsCompanion(
                  id: const drift.Value('audit-conflict-wt-1'),
                  householdId: const drift.Value(testHouseholdId),
                  entityType: const drift.Value('WorkType'),
                  entityId: const drift.Value(testWorkTypeId),
                  action: drift.Value(AuditAction.syncConflict.name),
                  performedBy: const drift.Value('system_sync'),
                  timestamp: drift.Value(DateTime.utc(2026, 3, 13)),
                  afterSnapshot: drift.Value(
                    jsonEncode({
                      'nameEn': 'Heavy Plowing',
                      'defaultRatePaisa': 90000,
                    }),
                  ),
                  syncStatus: const drift.Value('synced'),
                ),
              );

          final conflicts = await conflictService.getPendingConflicts(
            testHouseholdId,
          );
          expect(conflicts.length, 1);
          expect(conflicts.first.entityType, ConflictEntityType.workType);

          await conflictService.resolveConflict(
            item: conflicts.first,
            choice: ConflictResolutionChoice.applyRemote,
            resolvedBy: 'test-user-ramesh',
          );

          final updatedWorkType = await workTypeDao.getWorkTypeById(
            testWorkTypeId,
          );
          expect(updatedWorkType!.nameEn, 'Heavy Plowing');
          expect(updatedWorkType.defaultRate, Money.fromPaisa(90000));
          expect(updatedWorkType.syncStatus, SyncStatus.pending);
        },
      );

      test('returns empty list when there are no conflicts', () async {
        final conflicts = await conflictService.getPendingConflicts(
          testHouseholdId,
        );
        expect(conflicts, isEmpty);
      });
    },
  );
}
