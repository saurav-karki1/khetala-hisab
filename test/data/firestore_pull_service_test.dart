import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart' as drift;
import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/services/device_id_service.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/sync_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_pull_service.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/remote_sync_client.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_metadata.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/calculate_worker_balance.dart';

class FakeRemotePullClient implements RemotePullClient {
  final Map<String, List<Map<String, dynamic>>> subcollections = {};
  DateTime? lastCapturedUpdatedAfter;
  Exception? throwOnFetch;

  void addDocument(
    String householdId,
    String subcollection,
    Map<String, dynamic> data,
  ) {
    final key = '$householdId/$subcollection';
    subcollections.putIfAbsent(key, () => []).add(data);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchSubcollection({
    required String householdId,
    required String subcollection,
    DateTime? updatedAfter,
  }) async {
    if (throwOnFetch != null) throw throwOnFetch!;
    lastCapturedUpdatedAfter = updatedAfter;
    final key = '$householdId/$subcollection';
    final docs = subcollections[key] ?? [];
    if (updatedAfter == null) return List.from(docs);

    return docs.where((doc) {
      final ts = doc['updated_at'] ?? doc['timestamp'];
      if (ts is Timestamp) {
        return ts.toDate().toUtc().isAfter(updatedAfter.toUtc());
      }
      return true;
    }).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> findHouseholdsForOwner(
    String ownerUid,
  ) async {
    return [];
  }

  @override
  Future<Map<String, dynamic>?> fetchHousehold(String householdId) async {
    return null;
  }
}

void main() {
  group('FirestorePullService & Conflict Detection Integration Tests', () {
    late AppDatabase db;
    late SyncDao syncDao;
    late FakeRemotePullClient fakePullClient;
    late DeviceIdService deviceIdService;
    late FirestorePullService pullService;

    const testHouseholdId = 'test-household-01';
    const testDeviceId = 'test-device-uuid-555';
    final baseDate = DateTime.utc(2026, 10, 15, 10, 0, 0);

    setUp(() async {
      db = AppDatabase.inMemory();
      syncDao = SyncDao(db);
      fakePullClient = FakeRemotePullClient();
      deviceIdService = DeviceIdService(initialDeviceId: testDeviceId);
      pullService = FirestorePullService(
        syncDao: syncDao,
        deviceIdService: deviceIdService,
        remoteClient: fakePullClient,
      );

      // Seed household
      await db
          .into(db.households)
          .insert(
            HouseholdsCompanion(
              id: const drift.Value(testHouseholdId),
              name: const drift.Value('Khetala Farm'),
              ownerUserId: const drift.Value('owner-uid-1'),
              createdAt: drift.Value(baseDate),
              updatedAt: drift.Value(baseDate),
              syncStatus: const drift.Value('synced'),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'pulls new worker from remote and inserts as synced in SQLite',
      () async {
        final remoteWorker = {
          'id': 'w-remote-1',
          'client_id': 'client-w-remote-1',
          'household_id': testHouseholdId,
          'name': 'Shyam Kumar',
          'phone': '9841000000',
          'opening_balance_paisa': 50000,
          'is_active': true,
          'created_at': Timestamp.fromDate(baseDate),
          'updated_at': Timestamp.fromDate(baseDate),
          'sync_status': 'synced',
        };
        fakePullClient.addDocument(testHouseholdId, 'workers', remoteWorker);

        final result = await pullService.pullRemoteRecords(testHouseholdId);

        expect(result.isSuccess, isTrue);
        expect(result.insertedCount, equals(1));
        expect(result.conflictCount, equals(0));

        final localWorker = await syncDao.getWorkerByClientId(
          testHouseholdId,
          'client-w-remote-1',
        );
        expect(localWorker, isNotNull);
        expect(localWorker!.name, equals('Shyam Kumar'));
        expect(localWorker.openingBalance.inPaisa, equals(50000));
        expect(localWorker.syncStatus, equals(SyncStatus.synced));
      },
    );

    test(
      'deduplication: pulling record already in SQLite updates without duplicate',
      () async {
        // 1. Seed worker locally as synced
        await db
            .into(db.workers)
            .insert(
              WorkersCompanion(
                id: const drift.Value('w-existing-1'),
                householdId: const drift.Value(testHouseholdId),
                name: const drift.Value('Hari Prasad'),
                phone: const drift.Value('9800000000'),
                openingBalancePaisa: const drift.Value(10000),
                isActive: const drift.Value(true),
                createdAt: drift.Value(baseDate),
                updatedAt: drift.Value(baseDate),
                syncStatus: const drift.Value('synced'),
                clientId: const drift.Value('client-w-existing-1'),
              ),
            );

        // 2. Remote document has updated phone
        final remoteWorker = {
          'id': 'w-existing-1',
          'client_id': 'client-w-existing-1',
          'household_id': testHouseholdId,
          'name': 'Hari Prasad',
          'phone': '9811111111', // updated
          'opening_balance_paisa': 10000,
          'is_active': true,
          'created_at': Timestamp.fromDate(baseDate),
          'updated_at': Timestamp.fromDate(
            baseDate.add(const Duration(hours: 1)),
          ),
          'sync_status': 'synced',
        };
        fakePullClient.addDocument(testHouseholdId, 'workers', remoteWorker);

        final result = await pullService.pullRemoteRecords(testHouseholdId);

        expect(result.isSuccess, isTrue);
        expect(result.insertedCount, equals(0));
        expect(result.updatedCount, equals(1));
        expect(result.conflictCount, equals(0));

        // Worker count must still be 1 (no duplicate)
        final allWorkers = await (db.select(db.workers)).get();
        expect(allWorkers.length, equals(1));
        expect(allWorkers.first.phone, equals('9811111111'));
        expect(allWorkers.first.syncStatus, equals('synced'));
      },
    );

    test(
      'financial immutability during pull: opening_balance and createdAt NEVER overwritten',
      () async {
        // Seed worker with opening balance 25000 paisa
        await db
            .into(db.workers)
            .insert(
              WorkersCompanion(
                id: const drift.Value('w-immutable-1'),
                householdId: const drift.Value(testHouseholdId),
                name: const drift.Value('Laxman'),
                openingBalancePaisa: const drift.Value(25000),
                isActive: const drift.Value(true),
                createdAt: drift.Value(baseDate),
                updatedAt: drift.Value(baseDate),
                syncStatus: const drift.Value('synced'),
                clientId: const drift.Value('client-w-immut-1'),
              ),
            );

        // Remote attempts to push opening_balance_paisa = 999999 and altered createdAt
        final evilRemote = {
          'id': 'w-immutable-1',
          'client_id': 'client-w-immut-1',
          'household_id': testHouseholdId,
          'name': 'Laxman Bahadur',
          'opening_balance_paisa': 999999, // MUST BE IGNORED
          'is_active': true,
          'created_at': Timestamp.fromDate(
            baseDate.add(const Duration(days: 30)),
          ),
          'updated_at': Timestamp.fromDate(
            baseDate.add(const Duration(hours: 2)),
          ),
          'sync_status': 'synced',
        };
        fakePullClient.addDocument(testHouseholdId, 'workers', evilRemote);

        await pullService.pullRemoteRecords(testHouseholdId);

        final local = await syncDao.getWorkerByClientId(
          testHouseholdId,
          'client-w-immut-1',
        );
        expect(local!.name, equals('Laxman Bahadur'));
        // Financial opening balance MUST REMAIN 25000 paisa!
        expect(local.openingBalance.inPaisa, equals(25000));
        // createdAt MUST REMAIN baseDate!
        expect(local.createdAt.toUtc(), equals(baseDate.toUtc()));
      },
    );

    test(
      'conflict detection: local pending WorkEntry with different remote earnings triggers conflict & audit event',
      () async {
        // 1. Seed worker & work type
        await db
            .into(db.workers)
            .insert(
              WorkersCompanion(
                id: const drift.Value('w-1'),
                householdId: const drift.Value(testHouseholdId),
                name: const drift.Value('Worker 1'),
                openingBalancePaisa: const drift.Value(0),
                isActive: const drift.Value(true),
                createdAt: drift.Value(baseDate),
                updatedAt: drift.Value(baseDate),
                syncStatus: const drift.Value('synced'),
                clientId: const drift.Value('client-w-1'),
              ),
            );

        await db
            .into(db.workTypes)
            .insert(
              WorkTypesCompanion(
                id: const drift.Value('wt-1'),
                householdId: const drift.Value(testHouseholdId),
                nameEn: const drift.Value('Harvesting'),
                nameNe: const drift.Value('काट्ने'),
                defaultRatePaisa: const drift.Value(80000),
                unitLabelEn: const drift.Value('day'),
                unitLabelNe: const drift.Value('दिन'),
                isActive: const drift.Value(true),
                createdAt: drift.Value(baseDate),
                updatedAt: drift.Value(baseDate),
                syncStatus: const drift.Value('synced'),
                clientId: const drift.Value('client-wt-1'),
              ),
            );

        // 2. Local WorkEntry is PENDING with earnings 80000 paisa (1 day)
        await db
            .into(db.workEntries)
            .insert(
              WorkEntriesCompanion(
                id: const drift.Value('we-conflict-1'),
                householdId: const drift.Value(testHouseholdId),
                workerId: const drift.Value('w-1'),
                workTypeId: const drift.Value('wt-1'),
                workDate: drift.Value(baseDate),
                applicableRatePaisa: const drift.Value(80000),
                workAmount: const drift.Value('1.0'),
                earningsPaisa: const drift.Value(80000),
                earningsSource: const drift.Value('calculated'),
                attendanceType: const drift.Value('fullDay'),
                status: const drift.Value('active'),
                createdAt: drift.Value(baseDate),
                updatedAt: drift.Value(baseDate),
                createdBy: const drift.Value('local-user'),
                syncStatus: const drift.Value('pending'), // LOCAL PENDING
                clientId: const drift.Value('client-we-conflict-1'),
              ),
            );

        // 3. Remote version arrives with DIFFERENT amount/earnings (2.0 days -> 160000 paisa)
        final remoteEntry = {
          'id': 'we-conflict-1',
          'client_id': 'client-we-conflict-1',
          'household_id': testHouseholdId,
          'worker_id': 'w-1',
          'work_type_id': 'wt-1',
          'work_date': Timestamp.fromDate(baseDate),
          'applicable_rate_paisa': 80000,
          'work_amount': '2.0', // DIFFERENT
          'earnings_paisa': 160000, // DIFFERENT
          'earnings_source': 'calculated',
          'attendance_type': 'fullDay',
          'status': 'active',
          'created_at': Timestamp.fromDate(baseDate),
          'updated_at': Timestamp.fromDate(
            baseDate.add(const Duration(minutes: 30)),
          ),
          'created_by': 'remote-user',
          'sync_status': 'synced',
        };
        fakePullClient.addDocument(
          testHouseholdId,
          'work_entries',
          remoteEntry,
        );

        final result = await pullService.pullRemoteRecords(testHouseholdId);

        // Must detect conflict!
        expect(result.conflictCount, equals(1));
        expect(result.hasConflicts, isTrue);

        // Local record must now be flagged as 'conflict'
        final localEntry = await syncDao.getWorkEntryByClientId(
          testHouseholdId,
          'client-we-conflict-1',
        );
        expect(localEntry!.syncStatus, equals(SyncStatus.conflict));

        // Local earnings must remain untouched (80000 paisa, NOT overwritten to 160000)
        expect(localEntry.earningsPaisa, equals(80000));

        // A SYNC_CONFLICT AuditEvent must be recorded
        final auditEvents = await (db.select(
          db.auditEvents,
        )..where((tbl) => tbl.action.equals('syncConflict'))).get();
        expect(auditEvents.length, equals(1));
        expect(auditEvents.first.entityType, equals('WorkEntry'));
        expect(auditEvents.first.entityId, equals('we-conflict-1'));
        expect(auditEvents.first.beforeSnapshot, contains('80000'));
        expect(auditEvents.first.afterSnapshot, contains('160000'));
      },
    );

    test(
      'conflict detection: local pending PaymentEntry with different amount triggers conflict',
      () async {
        await db
            .into(db.workers)
            .insert(
              WorkersCompanion(
                id: const drift.Value('w-1'),
                householdId: const drift.Value(testHouseholdId),
                name: const drift.Value('Worker 1'),
                openingBalancePaisa: const drift.Value(0),
                isActive: const drift.Value(true),
                createdAt: drift.Value(baseDate),
                updatedAt: drift.Value(baseDate),
                syncStatus: const drift.Value('synced'),
                clientId: const drift.Value('client-w-1'),
              ),
            );

        await db
            .into(db.paymentEntries)
            .insert(
              PaymentEntriesCompanion(
                id: const drift.Value('pe-conflict-1'),
                householdId: const drift.Value(testHouseholdId),
                workerId: const drift.Value('w-1'),
                paymentDate: drift.Value(baseDate),
                amountPaisa: const drift.Value(50000), // 500 NPR
                paymentType: const drift.Value('payment'),
                status: const drift.Value('active'),
                createdAt: drift.Value(baseDate),
                updatedAt: drift.Value(baseDate),
                createdBy: const drift.Value('local-user'),
                syncStatus: const drift.Value('pending'),
                clientId: const drift.Value('client-pe-conflict-1'),
              ),
            );

        final remotePayment = {
          'id': 'pe-conflict-1',
          'client_id': 'client-pe-conflict-1',
          'household_id': testHouseholdId,
          'worker_id': 'w-1',
          'payment_date': Timestamp.fromDate(baseDate),
          'amount_paisa': 100000, // 1000 NPR (DIFFERENT)
          'payment_type': 'payment',
          'status': 'active',
          'created_at': Timestamp.fromDate(baseDate),
          'updated_at': Timestamp.fromDate(
            baseDate.add(const Duration(minutes: 10)),
          ),
          'created_by': 'remote-user',
          'sync_status': 'synced',
        };
        fakePullClient.addDocument(
          testHouseholdId,
          'payment_entries',
          remotePayment,
        );

        final result = await pullService.pullRemoteRecords(testHouseholdId);

        expect(result.conflictCount, equals(1));

        final localPayment = await syncDao.getPaymentEntryByClientId(
          testHouseholdId,
          'client-pe-conflict-1',
        );
        expect(localPayment!.syncStatus, equals(SyncStatus.conflict));
        expect(localPayment.amountPaisa, equals(50000)); // original preserved
      },
    );

    test(
      'idempotent pending: identical content on both sides safely marks synced',
      () async {
        await db
            .into(db.workers)
            .insert(
              WorkersCompanion(
                id: const drift.Value('w-1'),
                householdId: const drift.Value(testHouseholdId),
                name: const drift.Value('Worker 1'),
                openingBalancePaisa: const drift.Value(0),
                isActive: const drift.Value(true),
                createdAt: drift.Value(baseDate),
                updatedAt: drift.Value(baseDate),
                syncStatus: const drift.Value('synced'),
                clientId: const drift.Value('client-w-1'),
              ),
            );

        await db
            .into(db.workTypes)
            .insert(
              WorkTypesCompanion(
                id: const drift.Value('wt-1'),
                householdId: const drift.Value(testHouseholdId),
                nameEn: const drift.Value('Harvesting'),
                nameNe: const drift.Value('काट्ने'),
                defaultRatePaisa: const drift.Value(70000),
                unitLabelEn: const drift.Value('day'),
                unitLabelNe: const drift.Value('दिन'),
                isActive: const drift.Value(true),
                createdAt: drift.Value(baseDate),
                updatedAt: drift.Value(baseDate),
                syncStatus: const drift.Value('synced'),
                clientId: const drift.Value('client-wt-1'),
              ),
            );

        // Local pending with exact same content as remote
        await db
            .into(db.workEntries)
            .insert(
              WorkEntriesCompanion(
                id: const drift.Value('we-same-1'),
                householdId: const drift.Value(testHouseholdId),
                workerId: const drift.Value('w-1'),
                workTypeId: const drift.Value('wt-1'),
                workDate: drift.Value(baseDate),
                applicableRatePaisa: const drift.Value(70000),
                workAmount: const drift.Value('1.0'),
                earningsPaisa: const drift.Value(70000),
                earningsSource: const drift.Value('calculated'),
                attendanceType: const drift.Value('fullDay'),
                status: const drift.Value('active'),
                createdAt: drift.Value(baseDate),
                updatedAt: drift.Value(baseDate),
                createdBy: const drift.Value('same-user'),
                syncStatus: const drift.Value('pending'),
                clientId: const drift.Value('client-we-same-1'),
              ),
            );

        final remoteEntry = {
          'id': 'we-same-1',
          'client_id': 'client-we-same-1',
          'household_id': testHouseholdId,
          'worker_id': 'w-1',
          'work_type_id': 'wt-1',
          'work_date': Timestamp.fromDate(baseDate),
          'applicable_rate_paisa': 70000,
          'work_amount': '1.0',
          'earnings_paisa': 70000, // IDENTICAL
          'earnings_source': 'calculated',
          'attendance_type': 'fullDay',
          'status': 'active', // IDENTICAL
          'created_at': Timestamp.fromDate(baseDate),
          'updated_at': Timestamp.fromDate(baseDate),
          'created_by': 'same-user',
          'sync_status': 'synced',
        };
        fakePullClient.addDocument(
          testHouseholdId,
          'work_entries',
          remoteEntry,
        );

        final result = await pullService.pullRemoteRecords(testHouseholdId);

        expect(result.conflictCount, equals(0));
        expect(result.updatedCount, equals(1));

        final localEntry = await syncDao.getWorkEntryByClientId(
          testHouseholdId,
          'client-we-same-1',
        );
        expect(localEntry!.syncStatus, equals(SyncStatus.synced));
      },
    );

    test(
      'conflict excluded from balance calculation and flags uncertainty',
      () async {
        const calculateBalance = CalculateWorkerBalance();

        final activeWork = WorkEntry(
          id: 'we-active-1',
          householdId: testHouseholdId,
          workerId: 'w-1',
          workTypeId: 'wt-1',
          workDate: baseDate,
          applicableRate: Money.fromPaisa(70000),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromPaisa(70000),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          status: WorkEntryStatus.active,
          createdAt: baseDate,
          createdBy: 'u-1',
          clientId: 'client-we-act-1',
          syncStatus: SyncStatus.synced,
        );

        final conflictedWork = WorkEntry(
          id: 'we-conflict-2',
          householdId: testHouseholdId,
          workerId: 'w-1',
          workTypeId: 'wt-1',
          workDate: baseDate,
          applicableRate: Money.fromPaisa(70000),
          workAmount: DecimalQuantity.parse('2.0'),
          earnings: Money.fromPaisa(140000), // MUST BE EXCLUDED
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          status: WorkEntryStatus.active,
          createdAt: baseDate,
          createdBy: 'u-1',
          clientId: 'client-we-conf-2',
          syncStatus: SyncStatus.conflict, // CONFLICT!
        );

        final activePayment = PaymentEntry(
          id: 'pe-active-1',
          householdId: testHouseholdId,
          workerId: 'w-1',
          paymentDate: baseDate,
          amount: Money.fromPaisa(20000),
          paymentType: PaymentType.payment,
          status: PaymentEntryStatus.active,
          createdAt: baseDate,
          createdBy: 'u-1',
          clientId: 'client-pe-act-1',
          syncStatus: SyncStatus.synced,
        );

        final balance = calculateBalance.execute(
          workerId: 'w-1',
          openingBalance: Money.zero,
          workEntries: [activeWork, conflictedWork],
          paymentEntries: [activePayment],
        );

        // Invariant checks:
        // Earnings must ONLY be 70000 (conflicted 140000 excluded!)
        expect(balance.totalActiveEarnings.inPaisa, equals(70000));
        // Net balance = 0 + 70000 - 20000 = 50000
        expect(balance.netBalance.inPaisa, equals(50000));
        // Flag must indicate pending conflicts
        expect(balance.hasPendingConflicts, isTrue);
      },
    );

    test(
      'audit events append-only: pulls remote audit events and deduplicates',
      () async {
        // 1. Existing local audit event
        await db
            .into(db.auditEvents)
            .insert(
              AuditEventsCompanion(
                id: const drift.Value('ae-existing-1'),
                householdId: const drift.Value(testHouseholdId),
                entityType: const drift.Value('Worker'),
                entityId: const drift.Value('w-1'),
                action: const drift.Value('create'),
                performedBy: const drift.Value('user-1'),
                timestamp: drift.Value(baseDate),
                syncStatus: const drift.Value('synced'),
              ),
            );

        // 2. Remote audit events: 1 duplicate (ae-existing-1) + 1 new (ae-remote-new)
        final dupAudit = {
          'id': 'ae-existing-1',
          'household_id': testHouseholdId,
          'entity_type': 'Worker',
          'entity_id': 'w-1',
          'action': 'create',
          'performed_by': 'user-1',
          'timestamp': Timestamp.fromDate(baseDate),
          'sync_status': 'synced',
        };
        final newAudit = {
          'id': 'ae-remote-new',
          'household_id': testHouseholdId,
          'entity_type': 'WorkEntry',
          'entity_id': 'we-1',
          'action': 'create',
          'performed_by': 'user-2',
          'timestamp': Timestamp.fromDate(
            baseDate.add(const Duration(minutes: 5)),
          ),
          'sync_status': 'synced',
        };

        fakePullClient.addDocument(testHouseholdId, 'audit_events', dupAudit);
        fakePullClient.addDocument(testHouseholdId, 'audit_events', newAudit);

        final result = await pullService.pullRemoteRecords(testHouseholdId);
        expect(result.isSuccess, isTrue);

        final allAudit = await (db.select(db.auditEvents)).get();
        // Total count must be exactly 2 (ae-existing-1 not duplicated + ae-remote-new inserted)
        expect(allAudit.length, equals(2));
        expect(allAudit.any((a) => a.id == 'ae-remote-new'), isTrue);
      },
    );

    test(
      'updates SyncMetadata.lastSyncAt watermark on successful pull',
      () async {
        final beforeSync = DateTime.now().toUtc();
        final result = await pullService.pullRemoteRecords(testHouseholdId);

        expect(result.isSuccess, isTrue);

        final meta = await syncDao.getSyncMetadata(
          testHouseholdId,
          testDeviceId,
        );
        expect(meta, isNotNull);
        expect(meta!.lastSyncStatus, equals(SyncEngineStatus.success));
        expect(meta.lastSyncAt, isNotNull);
        expect(
          meta.lastSyncAt!.isAfter(
            beforeSync.subtract(const Duration(seconds: 1)),
          ),
          isTrue,
        );
        expect(meta.lastError, isNull);
      },
    );

    test(
      'handles quota exceeded gracefully without failing silently',
      () async {
        fakePullClient.throwOnFetch = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'resource-exhausted',
          message: 'Daily quota reached',
        );

        final result = await pullService.pullRemoteRecords(testHouseholdId);

        expect(result.isSuccess, isFalse);
        expect(result.isQuotaExceeded, isTrue);
        expect(result.error, contains('Daily Firestore quota exceeded'));

        final meta = await syncDao.getSyncMetadata(
          testHouseholdId,
          testDeviceId,
        );
        expect(meta?.lastSyncStatus, equals(SyncEngineStatus.quotaExceeded));
        expect(meta?.lastError, contains('Daily Firestore quota exceeded'));
      },
    );
  });
}
