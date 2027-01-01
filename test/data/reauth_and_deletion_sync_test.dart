import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/services/device_id_service.dart';
import 'package:digital_khetala_hisab_kitab/data/auth/stub_auth_repository.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/sync_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_pull_service.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_sync_service.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/remote_sync_client.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/repositories/auth_repository.dart';

class FakeRemoteSyncClient implements RemoteSyncClient {
  final Map<String, Map<String, dynamic>> documents = {};
  final List<List<RemoteWriteOperation>> committedBatches = [];

  @override
  Future<void> commitBatch(List<RemoteWriteOperation> operations) async {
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

class FakeRemotePullClient implements RemotePullClient {
  final Map<String, List<Map<String, dynamic>>> subcollections = {};

  void addDocument(String householdId, String subcollection, Map<String, dynamic> data) {
    final key = '$householdId/$subcollection';
    subcollections.putIfAbsent(key, () => []).add(data);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchSubcollection({
    required String householdId,
    required String subcollection,
    DateTime? updatedAfter,
  }) async {
    return subcollections['$householdId/$subcollection'] ?? [];
  }

  @override
  Future<List<Map<String, dynamic>>> findHouseholdsForOwner(String ownerUid) async {
    return [];
  }

  @override
  Future<Map<String, dynamic>?> fetchHousehold(String householdId) async {
    return null;
  }
}

void main() {
  group('Account Owner Re-authentication Tests', () {
    late StubAuthRepository authRepo;

    setUp(() {
      authRepo = StubAuthRepository();
    });

    tearDown(() {
      authRepo.dispose();
    });

    test('reauthenticates successfully with valid password', () async {
      await authRepo.signInWithEmailPassword('owner@example.com', 'secret123');
      expect(authRepo.currentUser, isNotNull);

      await expectLater(
        authRepo.reauthenticateWithPassword('secret123'),
        completes,
      );
    });

    test('fails re-authentication with incorrect or empty password', () async {
      await authRepo.signInWithEmailPassword('owner@example.com', 'secret123');

      expect(
        () => authRepo.reauthenticateWithPassword('wrong-password'),
        throwsA(isA<AuthException>()),
      );

      expect(
        () => authRepo.reauthenticateWithPassword(''),
        throwsA(isA<AuthException>()),
      );
    });

    test('fails re-authentication when throwOnReauth is set (e.g. cancelled Google auth)', () async {
      await authRepo.signInWithGoogle();
      authRepo.throwOnReauth = true;
      authRepo.mockReauthError = 'Google re-authentication was cancelled';

      expect(
        () => authRepo.reauthenticateWithGoogle(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            contains('cancelled'),
          ),
        ),
      );
    });
  });

  group('Worker Deletion Cloud Synchronization & Prevention of Reappearance', () {
    late AppDatabase dbDeviceA;
    late SyncDao syncDaoDeviceA;
    late WorkerDao workerDaoDeviceA;
    late FakeRemoteSyncClient remoteSyncClient;

    late AppDatabase dbDeviceB;
    late SyncDao syncDaoDeviceB;
    late WorkerDao workerDaoDeviceB;
    late FakeRemotePullClient remotePullClient;

    const householdId = 'hh-sync-del-01';
    final now = DateTime.utc(2026, 11, 4, 14, 0, 0);

    setUp(() async {
      // Setup Device A
      dbDeviceA = AppDatabase.inMemory();
      syncDaoDeviceA = SyncDao(dbDeviceA);
      workerDaoDeviceA = WorkerDao(dbDeviceA);
      remoteSyncClient = FakeRemoteSyncClient();

      await HouseholdDao(dbDeviceA).createHousehold(
        Household(
          id: householdId,
          name: 'Sync HH',
          createdAt: now,
        ),
      );

      // Setup Device B
      dbDeviceB = AppDatabase.inMemory();
      syncDaoDeviceB = SyncDao(dbDeviceB);
      workerDaoDeviceB = WorkerDao(dbDeviceB);
      remotePullClient = FakeRemotePullClient();

      await HouseholdDao(dbDeviceB).createHousehold(
        Household(
          id: householdId,
          name: 'Sync HH',
          createdAt: now,
        ),
      );
    });

    tearDown(() async {
      await dbDeviceA.close();
      await dbDeviceB.close();
    });

    test('device A deletes worker, sync pushes tombstone, device B applies tombstone and record never reappears', () async {
      // 1. Both devices start with Worker A (0 financial records)
      final workerA = Worker(
        id: 'worker-del-sync-1',
        householdId: householdId,
        name: 'Gopal Prasad',
        createdAt: now,
        updatedAt: now,
        syncStatus: SyncStatus.synced,
        clientId: 'worker-del-sync-1',
      );

      await workerDaoDeviceA.insertWorkerWithAudit(
        workerA,
        AuditEvent(
          id: 'aud-w-a',
          householdId: householdId,
          entityType: 'Worker',
          entityId: workerA.id,
          action: AuditAction.create,
          performedBy: 'user',
          timestamp: now,
          syncStatus: SyncStatus.synced,
        ),
      );

      await workerDaoDeviceB.insertWorkerWithAudit(
        workerA,
        AuditEvent(
          id: 'aud-w-b',
          householdId: householdId,
          entityType: 'Worker',
          entityId: workerA.id,
          action: AuditAction.create,
          performedBy: 'user',
          timestamp: now,
          syncStatus: SyncStatus.synced,
        ),
      );

      expect(await workerDaoDeviceA.getWorkerById(workerA.id), isNotNull);
      expect(await workerDaoDeviceB.getWorkerById(workerA.id), isNotNull);

      // 2. Device A permanently deletes Worker A
      final deleteAudit = AuditEvent(
        id: 'aud-del-a',
        householdId: householdId,
        entityType: 'Worker',
        entityId: workerA.clientId,
        action: AuditAction.deleteAction,
        performedBy: 'user',
        timestamp: now.add(const Duration(minutes: 5)),
        beforeSnapshot: 'name: ${workerA.name}',
        afterSnapshot: 'DELETED',
        syncStatus: SyncStatus.pending,
      );
      await workerDaoDeviceA.deleteWorkerWithAudit(workerA, deleteAudit);

      // Device A: Worker is deleted from SQLite
      expect(await workerDaoDeviceA.getWorkerById(workerA.id), isNull);

      // 3. Device A runs FirestoreSyncService
      final syncServiceDeviceA = FirestoreSyncService(
        syncDao: syncDaoDeviceA,
        remoteClient: remoteSyncClient,
        deviceIdService: DeviceIdService(initialDeviceId: 'device-a'),
      );
      final pushResult = await syncServiceDeviceA.pushPendingRecords(householdId);
      expect(pushResult.isSuccess, isTrue);

      // Verify that remoteSyncClient has tombstone written
      final tombstonePath = 'households/$householdId/workers/${workerA.clientId}';
      expect(remoteSyncClient.documents.containsKey(tombstonePath), isTrue);
      final remoteDoc = remoteSyncClient.documents[tombstonePath]!;
      expect(remoteDoc['is_deleted'], isTrue);
      expect(remoteDoc['is_active'], isFalse);

      // 4. Device B pulls from Firestore
      // Add the remote tombstone document to Device B's remote client
      remotePullClient.addDocument(householdId, 'workers', remoteDoc);

      final pullServiceDeviceB = FirestorePullService(
        syncDao: syncDaoDeviceB,
        remoteClient: remotePullClient,
        deviceIdService: DeviceIdService(initialDeviceId: 'device-b'),
      );
      final pullResult = await pullServiceDeviceB.pullRemoteRecords(householdId);
      expect(pullResult.isSuccess, isTrue);

      // 5. Verify Device B has deleted Worker A from local SQLite
      final workerInDeviceB = await workerDaoDeviceB.getWorkerById(workerA.id);
      expect(workerInDeviceB, isNull);

      // 6. Device A pulls from Firestore again (ensuring record NEVER reappears)
      final pullServiceDeviceA = FirestorePullService(
        syncDao: syncDaoDeviceA,
        remoteClient: remotePullClient,
        deviceIdService: DeviceIdService(initialDeviceId: 'device-a'),
      );
      final pullResultA = await pullServiceDeviceA.pullRemoteRecords(householdId);
      expect(pullResultA.isSuccess, isTrue);

      final workerInDeviceAAfterPull = await workerDaoDeviceA.getWorkerById(workerA.id);
      expect(workerInDeviceAAfterPull, isNull); // Still null! Did not reappear!
    });
  });
}
