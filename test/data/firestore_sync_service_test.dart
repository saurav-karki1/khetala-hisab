import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart' as drift;
import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/services/device_id_service.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/sync_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_sync_service.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/remote_sync_client.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_metadata.dart';

class FakeRemoteSyncClient implements RemoteSyncClient {
  final Map<String, Map<String, dynamic>> documents = {};
  final List<List<RemoteWriteOperation>> committedBatches = [];
  Exception? throwOnCommit;

  @override
  Future<void> commitBatch(List<RemoteWriteOperation> operations) async {
    if (throwOnCommit != null) {
      throw throwOnCommit!;
    }
    committedBatches.add(List.from(operations));
    for (final op in operations) {
      if (op.merge && documents.containsKey(op.path)) {
        documents[op.path] = {...documents[op.path]!, ...op.data};
      } else {
        documents[op.path] = Map<String, dynamic>.from(op.data);
      }
    }
  }
}

void main() {
  group('FirestoreSyncService Integration Tests', () {
    late AppDatabase db;
    late SyncDao syncDao;
    late FakeRemoteSyncClient fakeRemoteClient;
    late DeviceIdService deviceIdService;
    late FirestoreSyncService syncService;

    const testHouseholdId = 'test-household-01';
    const testDeviceId = 'test-device-uuid-999';
    final testDate = DateTime.utc(2026, 10, 15, 10, 0, 0);

    setUp(() async {
      db = AppDatabase.inMemory();
      syncDao = SyncDao(db);
      fakeRemoteClient = FakeRemoteSyncClient();
      deviceIdService = DeviceIdService(initialDeviceId: testDeviceId);
      syncService = FirestoreSyncService(
        syncDao: syncDao,
        remoteClient: fakeRemoteClient,
        deviceIdService: deviceIdService,
      );

      // Seed household
      await db
          .into(db.households)
          .insert(
            HouseholdsCompanion(
              id: const drift.Value(testHouseholdId),
              name: const drift.Value('Gita Farm'),
              ownerUserId: const drift.Value('owner-uid-1'),
              createdAt: drift.Value(testDate),
              updatedAt: drift.Value(testDate),
              syncStatus: const drift.Value('pending'),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'returns pushedCount = 0 and success when no records are pending',
      () async {
        // Mark household synced so nothing is pending
        await syncDao.markRecordsSynced(
          householdId: testHouseholdId,
          householdIds: [testHouseholdId],
        );

        final result = await syncService.pushPendingRecords(testHouseholdId);
        expect(result.isSuccess, isTrue);
        expect(result.pushedCount, equals(0));
        expect(fakeRemoteClient.committedBatches, isEmpty);

        final meta = await syncDao.getSyncMetadata(
          testHouseholdId,
          testDeviceId,
        );
        expect(meta?.lastSyncStatus, equals(SyncEngineStatus.success));
        expect(meta?.pendingCount, equals(0));
      },
    );

    test(
      'pushes records in strict dependency order and marks them synced',
      () async {
        // 1. Insert records across all tables with sync_status = 'pending'
        await db
            .into(db.householdUsers)
            .insert(
              HouseholdUsersCompanion(
                id: const drift.Value('hu-1'),
                householdId: const drift.Value(testHouseholdId),
                authUid: const drift.Value('owner-uid-1'),
                email: const drift.Value('gita@khetala.np'),
                role: const drift.Value('owner'),
                isActive: const drift.Value(true),
                createdAt: drift.Value(testDate),
                updatedAt: drift.Value(testDate),
                syncStatus: const drift.Value('pending'),
              ),
            );

        await db
            .into(db.workers)
            .insert(
              WorkersCompanion(
                id: const drift.Value('w-1'),
                householdId: const drift.Value(testHouseholdId),
                name: const drift.Value('Ram Bahadur'),
                openingBalancePaisa: const drift.Value(0),
                isActive: const drift.Value(true),
                createdAt: drift.Value(testDate),
                updatedAt: drift.Value(testDate),
                syncStatus: const drift.Value('pending'),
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
                defaultRatePaisa: const drift.Value(75000),
                unitLabelEn: const drift.Value('day'),
                unitLabelNe: const drift.Value('दिन'),
                isActive: const drift.Value(true),
                createdAt: drift.Value(testDate),
                updatedAt: drift.Value(testDate),
                syncStatus: const drift.Value('pending'),
                clientId: const drift.Value('client-wt-1'),
              ),
            );

        await db
            .into(db.workerRateOverrides)
            .insert(
              WorkerRateOverridesCompanion(
                id: const drift.Value('ro-1'),
                householdId: const drift.Value(testHouseholdId),
                workerId: const drift.Value('w-1'),
                workTypeId: const drift.Value('wt-1'),
                ratePaisa: const drift.Value(85000),
                effectiveFrom: drift.Value(testDate),
                createdAt: drift.Value(testDate),
                updatedAt: drift.Value(testDate),
                syncStatus: const drift.Value('pending'),
                clientId: const drift.Value('client-ro-1'),
              ),
            );

        await db
            .into(db.workEntries)
            .insert(
              WorkEntriesCompanion(
                id: const drift.Value('we-1'),
                householdId: const drift.Value(testHouseholdId),
                workerId: const drift.Value('w-1'),
                workTypeId: const drift.Value('wt-1'),
                workDate: drift.Value(testDate),
                applicableRatePaisa: const drift.Value(85000),
                workAmount: const drift.Value('2.0'),
                earningsPaisa: const drift.Value(170000),
                earningsSource: const drift.Value('calculated'),
                attendanceType: const drift.Value('fullDay'),
                status: const drift.Value('active'),
                createdAt: drift.Value(testDate),
                updatedAt: drift.Value(testDate),
                createdBy: const drift.Value('owner-uid-1'),
                syncStatus: const drift.Value('pending'),
                clientId: const drift.Value('client-we-1'),
              ),
            );

        await db
            .into(db.paymentEntries)
            .insert(
              PaymentEntriesCompanion(
                id: const drift.Value('pe-1'),
                householdId: const drift.Value(testHouseholdId),
                workerId: const drift.Value('w-1'),
                paymentDate: drift.Value(testDate),
                amountPaisa: const drift.Value(100000),
                paymentType: const drift.Value('payment'),
                status: const drift.Value('active'),
                createdAt: drift.Value(testDate),
                updatedAt: drift.Value(testDate),
                createdBy: const drift.Value('owner-uid-1'),
                syncStatus: const drift.Value('pending'),
                clientId: const drift.Value('client-pe-1'),
              ),
            );

        await db
            .into(db.auditEvents)
            .insert(
              AuditEventsCompanion(
                id: const drift.Value('ae-1'),
                householdId: const drift.Value(testHouseholdId),
                entityType: const drift.Value('WorkEntry'),
                entityId: const drift.Value('we-1'),
                action: const drift.Value('create'),
                performedBy: const drift.Value('owner-uid-1'),
                timestamp: drift.Value(testDate),
                syncStatus: const drift.Value('pending'),
              ),
            );

        // Verify pending count before sync
        final pendingBefore = await syncDao.getPendingCount(testHouseholdId);
        expect(pendingBefore, equals(8)); // 1 household + 7 records

        // 2. Run sync
        final result = await syncService.pushPendingRecords(testHouseholdId);
        expect(result.isSuccess, isTrue);
        expect(result.pushedCount, equals(8));

        // 3. Verify dependency ordering in committed operations
        final batch = fakeRemoteClient.committedBatches.first;
        expect(batch.length, equals(8));

        expect(batch[0].path, equals('households/$testHouseholdId'));
        expect(
          batch[1].path,
          equals('households/$testHouseholdId/members/owner-uid-1'),
        );
        expect(
          batch[2].path,
          equals('households/$testHouseholdId/workers/client-w-1'),
        );
        expect(
          batch[3].path,
          equals('households/$testHouseholdId/work_types/client-wt-1'),
        );
        expect(
          batch[4].path,
          equals(
            'households/$testHouseholdId/worker_rate_overrides/client-ro-1',
          ),
        );
        expect(
          batch[5].path,
          equals('households/$testHouseholdId/work_entries/client-we-1'),
        );
        expect(
          batch[6].path,
          equals('households/$testHouseholdId/payment_entries/client-pe-1'),
        );
        expect(
          batch[7].path,
          equals('households/$testHouseholdId/audit_events/ae-1'),
        );

        // 4. Verify financial accuracy in uploaded documents
        final workEntryDoc = fakeRemoteClient
            .documents['households/$testHouseholdId/work_entries/client-we-1']!;
        expect(workEntryDoc['earnings_paisa'], equals(170000));
        expect(workEntryDoc['applicable_rate_paisa'], equals(85000));
        expect(workEntryDoc['work_amount'], equals('2.0'));

        final paymentDoc = fakeRemoteClient
            .documents['households/$testHouseholdId/payment_entries/client-pe-1']!;
        expect(paymentDoc['amount_paisa'], equals(100000));

        // 5. Verify local SQLite sync_status updated to 'synced'
        final pendingAfter = await syncDao.getPendingCount(testHouseholdId);
        expect(pendingAfter, equals(0));

        final updatedHousehold = await (db.select(
          db.households,
        )..where((tbl) => tbl.id.equals(testHouseholdId))).getSingle();
        expect(updatedHousehold.syncStatus, equals('synced'));

        final updatedWorker = await (db.select(
          db.workers,
        )..where((tbl) => tbl.id.equals('w-1'))).getSingle();
        expect(updatedWorker.syncStatus, equals('synced'));

        // 6. Verify SyncMetadata was updated
        final meta = await syncDao.getSyncMetadata(
          testHouseholdId,
          testDeviceId,
        );
        expect(meta?.lastSyncStatus, equals(SyncEngineStatus.success));
        expect(meta?.pendingCount, equals(0));
        expect(meta?.lastSyncAt, isNotNull);
      },
    );

    test(
      'is idempotent: re-pushing pushes 0 records and preserves remote docs',
      () async {
        // First push
        final result1 = await syncService.pushPendingRecords(testHouseholdId);
        expect(result1.pushedCount, equals(1)); // household was pending

        // Second push immediately after
        final result2 = await syncService.pushPendingRecords(testHouseholdId);
        expect(result2.pushedCount, equals(0));
        expect(result2.isSuccess, isTrue);

        // Remote documents count remains 2 (1 household + 1 sync metadata)
        expect(
          fakeRemoteClient.documents.containsKey('households/$testHouseholdId'),
          isTrue,
        );
      },
    );

    test(
      'handles quota exceeded error and preserves pending status in SQLite',
      () async {
        // Configure remote client to throw quota exceeded
        fakeRemoteClient.throwOnCommit = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'resource-exhausted',
          message: 'Quota exceeded',
        );

        final result = await syncService.pushPendingRecords(testHouseholdId);

        expect(result.isSuccess, isFalse);
        expect(result.isQuotaExceeded, isTrue);
        expect(result.pushedCount, equals(0));
        expect(result.error, contains('Daily Firestore quota exceeded'));

        // Local records MUST stay pending
        final pendingCount = await syncDao.getPendingCount(testHouseholdId);
        expect(pendingCount, equals(1));

        final hh = await (db.select(
          db.households,
        )..where((tbl) => tbl.id.equals(testHouseholdId))).getSingle();
        expect(hh.syncStatus, equals('pending'));

        // Sync metadata must record quotaExceeded
        final meta = await syncDao.getSyncMetadata(
          testHouseholdId,
          testDeviceId,
        );
        expect(meta?.lastSyncStatus, equals(SyncEngineStatus.quotaExceeded));
        expect(meta?.pendingCount, equals(1));
        expect(meta?.lastError, contains('Daily Firestore quota exceeded'));
      },
    );

    test(
      'handles permission-denied error gracefully without altering SQLite records',
      () async {
        fakeRemoteClient.throwOnCommit = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'Permission denied',
        );

        final result = await syncService.pushPendingRecords(testHouseholdId);

        expect(result.isSuccess, isFalse);
        expect(result.status, equals(SyncEngineStatus.failed));
        expect(result.error, contains('Sync access denied'));

        // Local record remains pending
        final pendingCount = await syncDao.getPendingCount(testHouseholdId);
        expect(pendingCount, equals(1));

        final meta = await syncDao.getSyncMetadata(
          testHouseholdId,
          testDeviceId,
        );
        expect(meta?.lastSyncStatus, equals(SyncEngineStatus.failed));
        expect(meta?.lastError, contains('Sync access denied'));
      },
    );

    test(
      'isolates households: does not push records from other households',
      () async {
        // Seed another household and a pending worker for that other household
        await db
            .into(db.households)
            .insert(
              HouseholdsCompanion(
                id: const drift.Value('other-household-99'),
                name: const drift.Value('Other Farm'),
                createdAt: drift.Value(testDate),
                updatedAt: drift.Value(testDate),
                syncStatus: const drift.Value('pending'),
              ),
            );

        await db
            .into(db.workers)
            .insert(
              WorkersCompanion(
                id: const drift.Value('w-other'),
                householdId: const drift.Value('other-household-99'),
                name: const drift.Value('Other Worker'),
                openingBalancePaisa: const drift.Value(0),
                isActive: const drift.Value(true),
                createdAt: drift.Value(testDate),
                updatedAt: drift.Value(testDate),
                syncStatus: const drift.Value('pending'),
                clientId: const drift.Value('client-w-other'),
              ),
            );

        // Push only testHouseholdId
        final result = await syncService.pushPendingRecords(testHouseholdId);
        expect(result.isSuccess, isTrue);

        // Verify remote documents ONLY contain testHouseholdId
        for (final path in fakeRemoteClient.documents.keys) {
          expect(path.contains('other-household-99'), isFalse);
        }

        // Verify the other household's records remain pending
        final otherPending = await syncDao.getPendingCount(
          'other-household-99',
        );
        expect(otherPending, equals(2));
      },
    );

    test(
      'splits upload into multiple batches when pending records exceed maxBatchSize (400)',
      () async {
        // Mark initial household synced
        await syncDao.markRecordsSynced(
          householdId: testHouseholdId,
          householdIds: [testHouseholdId],
        );

        // Seed worker and work type
        await db
            .into(db.workers)
            .insert(
              WorkersCompanion(
                id: const drift.Value('w-batch'),
                householdId: const drift.Value(testHouseholdId),
                name: const drift.Value('Batch Worker'),
                openingBalancePaisa: const drift.Value(0),
                isActive: const drift.Value(true),
                createdAt: drift.Value(testDate),
                updatedAt: drift.Value(testDate),
                syncStatus: const drift.Value('synced'),
                clientId: const drift.Value('client-w-batch'),
              ),
            );

        await db
            .into(db.workTypes)
            .insert(
              WorkTypesCompanion(
                id: const drift.Value('wt-batch'),
                householdId: const drift.Value(testHouseholdId),
                nameEn: const drift.Value('Work'),
                nameNe: const drift.Value('काम'),
                defaultRatePaisa: const drift.Value(50000),
                unitLabelEn: const drift.Value('day'),
                unitLabelNe: const drift.Value('दिन'),
                isActive: const drift.Value(true),
                createdAt: drift.Value(testDate),
                updatedAt: drift.Value(testDate),
                syncStatus: const drift.Value('synced'),
                clientId: const drift.Value('client-wt-batch'),
              ),
            );

        // Insert 450 work entries
        await db.batch((batch) {
          for (int i = 0; i < 450; i++) {
            batch.insert(
              db.workEntries,
              WorkEntriesCompanion(
                id: drift.Value('we-$i'),
                householdId: const drift.Value(testHouseholdId),
                workerId: const drift.Value('w-batch'),
                workTypeId: const drift.Value('wt-batch'),
                workDate: drift.Value(testDate),
                applicableRatePaisa: const drift.Value(50000),
                workAmount: const drift.Value('1.0'),
                earningsPaisa: const drift.Value(50000),
                earningsSource: const drift.Value('calculated'),
                attendanceType: const drift.Value('fullDay'),
                status: const drift.Value('active'),
                createdAt: drift.Value(testDate),
                updatedAt: drift.Value(testDate),
                createdBy: const drift.Value('owner-uid-1'),
                syncStatus: const drift.Value('pending'),
                clientId: drift.Value('client-we-$i'),
              ),
            );
          }
        });

        final pendingCount = await syncDao.getPendingCount(testHouseholdId);
        expect(pendingCount, equals(450));

        final result = await syncService.pushPendingRecords(testHouseholdId);
        expect(result.isSuccess, isTrue);
        expect(result.pushedCount, equals(450));

        // Should have been split into 2 batches: 400 + 50
        expect(
          fakeRemoteClient.committedBatches.length,
          equals(3),
        ); // 2 data batches + 1 sync metadata batch
        expect(fakeRemoteClient.committedBatches[0].length, equals(400));
        expect(fakeRemoteClient.committedBatches[1].length, equals(50));

        // Local database should have 0 pending records
        final remaining = await syncDao.getPendingCount(testHouseholdId);
        expect(remaining, equals(0));
      },
    );
  });
}
