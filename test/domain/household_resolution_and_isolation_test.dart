import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart' as drift;
import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/services/device_id_service.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/sync_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_pull_service.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_sync_service.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/remote_sync_client.dart';
import 'package:digital_khetala_hisab_kitab/data/repositories/worker_ledger_repository.dart';
import 'package:digital_khetala_hisab_kitab/data/services/cloud_household_recovery_service.dart';
import 'package:digital_khetala_hisab_kitab/data/services/household_binding_service.dart';
import 'package:digital_khetala_hisab_kitab/data/services/sync_coordinator.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/calculate_worker_balance.dart';

class FakeTestRemoteSyncClient implements RemoteSyncClient {
  final List<RemoteWriteOperation> operations = [];

  @override
  Future<void> commitBatch(List<RemoteWriteOperation> ops) async {
    operations.addAll(ops);
  }
}

class FakeTestRemotePullClient implements RemotePullClient {
  final List<Map<String, dynamic>> households = [];
  final Map<String, List<Map<String, dynamic>>> subcollections = {};

  @override
  Future<List<Map<String, dynamic>>> fetchSubcollection({
    required String householdId,
    required String subcollection,
    DateTime? updatedAfter,
  }) async {
    return subcollections['$householdId/$subcollection'] ?? [];
  }

  @override
  Future<List<Map<String, dynamic>>> findHouseholdsForOwner(
    String ownerUid,
  ) async {
    return households.where((h) => h['owner_uid'] == ownerUid).toList();
  }

  @override
  Future<Map<String, dynamic>?> fetchHousehold(String householdId) async {
    return households.firstWhere(
      (h) => h['id'] == householdId,
      orElse: () => {},
    );
  }
}

class FakeConnectivity extends Fake implements Connectivity {
  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

void main() {
  group('Multi-Account Household Resolution & Isolation Tests', () {
    late AppDatabase db;
    late HouseholdDao householdDao;
    late WorkerDao workerDao;
    late WorkEntryDao workEntryDao;
    late PaymentEntryDao paymentEntryDao;
    late WorkerLedgerRepository ledgerRepo;
    late HouseholdBindingService bindingService;
    late SyncDao syncDao;
    late DeviceIdService deviceIdService;
    late FakeTestRemoteSyncClient remoteSyncClient;
    late FakeTestRemotePullClient remotePullClient;
    late CloudHouseholdRecoveryService recoveryService;
    late FirestoreSyncService syncService;
    late FirestorePullService pullService;
    late SyncCoordinator syncCoordinator;

    const userA = AuthUser(
      uid: 'user-a-uid',
      email: 'usera@example.com',
      displayName: 'User A',
      role: UserRole.owner,
    );

    const userB = AuthUser(
      uid: 'user-b-uid',
      email: 'userb@example.com',
      displayName: 'User B',
      role: UserRole.owner,
    );

    setUp(() async {
      db = AppDatabase.inMemory();
      householdDao = HouseholdDao(db);
      workerDao = WorkerDao(db);
      workEntryDao = WorkEntryDao(db);
      paymentEntryDao = PaymentEntryDao(db);
      ledgerRepo = WorkerLedgerRepository(
        workerDao: workerDao,
        workEntryDao: workEntryDao,
        paymentEntryDao: paymentEntryDao,
        calculateBalance: const CalculateWorkerBalance(),
      );
      bindingService = HouseholdBindingService(db: db);
      syncDao = SyncDao(db);
      deviceIdService = DeviceIdService(initialDeviceId: 'test-device-uuid-1');
      remoteSyncClient = FakeTestRemoteSyncClient();
      remotePullClient = FakeTestRemotePullClient();
      recoveryService = CloudHouseholdRecoveryService(
        db: db,
        syncDao: syncDao,
        remotePullClient: remotePullClient,
      );
      syncService = FirestoreSyncService(
        syncDao: syncDao,
        remoteClient: remoteSyncClient,
        deviceIdService: deviceIdService,
      );
      pullService = FirestorePullService(
        syncDao: syncDao,
        deviceIdService: deviceIdService,
        remoteClient: remotePullClient,
      );
      syncCoordinator = SyncCoordinator(
        syncService: syncService,
        pullService: pullService,
        connectivity: FakeConnectivity(),
        getCurrentUser: () => userA,
        getHousehold: (id) => householdDao.getHouseholdById(id),
        recoveryService: recoveryService,
      );

      // Create initial unlinked offline household with demo worker
      await db.into(db.households).insert(
        HouseholdsCompanion(
          id: const drift.Value('default-household-01'),
          name: const drift.Value('Offline Farm'),
          ownerUserId: const drift.Value('local-owner-01'),
          createdAt: drift.Value(DateTime.utc(2026, 1, 1)),
          updatedAt: drift.Value(DateTime.utc(2026, 1, 1)),
          syncStatus: const drift.Value('synced'),
        ),
      );

      await db.into(db.workers).insert(
        WorkersCompanion(
          id: const drift.Value('worker-offline-1'),
          householdId: const drift.Value('default-household-01'),
          name: const drift.Value('Offline Worker Ram'),
          openingBalancePaisa: const drift.Value(0),
          isActive: const drift.Value(true),
          createdAt: drift.Value(DateTime.utc(2026, 1, 1)),
          updatedAt: drift.Value(DateTime.utc(2026, 1, 1)),
          syncStatus: const drift.Value('synced'),
          clientId: const drift.Value('client-offline-w1'),
        ),
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('Scenario 1: User A binds unlinked offline household safely', () async {
      String? resolvedId;
      await syncCoordinator.resolveAndSyncForUser(
        user: userA,
        householdDao: householdDao,
        bindingService: bindingService,
        deviceIdService: deviceIdService,
        onHouseholdResolved: (id) => resolvedId = id,
      );

      expect(resolvedId, equals('default-household-01'));
      final updatedHh = await householdDao.getHouseholdById(
        'default-household-01',
      );
      expect(updatedHh?.ownerUserId, equals(userA.uid));

      // Worker is preserved
      final workers = await workerDao.getWorkersForHousehold(
        'default-household-01',
      );
      expect(workers.length, equals(1));
      expect(workers.first.name, equals('Offline Worker Ram'));
    });

    test(
      'Scenario 2: User A on Device 2 recovers cloud household instead of local unlinked data',
      () async {
        // Setup cloud household owned by userA
        remotePullClient.households.add({
          'id': 'cloud-hh-user-a',
          'name': 'Cloud Farm User A',
          'owner_uid': userA.uid,
          'created_at': DateTime.utc(2026, 2, 1).toIso8601String(),
          'updated_at': DateTime.utc(2026, 2, 1).toIso8601String(),
        });
        remotePullClient.subcollections['cloud-hh-user-a/workers'] = [
          {
            'id': 'worker-cloud-1',
            'household_id': 'cloud-hh-user-a',
            'client_id': 'c-w-1',
            'name': 'Cloud Worker Sita',
            'phone': '9800000000',
            'opening_balance_paisa': 50000,
            'is_active': true,
            'created_at': DateTime.utc(2026, 2, 1).toIso8601String(),
            'updated_at': DateTime.utc(2026, 2, 1).toIso8601String(),
          },
        ];

        String? resolvedId;
        await syncCoordinator.resolveAndSyncForUser(
          user: userA,
          householdDao: householdDao,
          bindingService: bindingService,
          deviceIdService: deviceIdService,
          onHouseholdResolved: (id) => resolvedId = id,
        );

        // Should resolve to the cloud household ID
        expect(resolvedId, equals('cloud-hh-user-a'));

        // Check recovered workers
        final workers = await workerDao.getWorkersForHousehold(
          'cloud-hh-user-a',
        );
        expect(workers.length, equals(1));
        expect(workers.first.name, equals('Cloud Worker Sita'));

        // Unlinked household on this device was NOT touched or bound to userA
        final localHh = await householdDao.getHouseholdById(
          'default-household-01',
        );
        expect(localHh?.ownerUserId, equals('local-owner-01'));
      },
    );

    test('Scenario 3: Multi-account switching maintains strict data isolation', () async {
      // 1. User A logs in and binds unlinked household
      String? userAId;
      await syncCoordinator.resolveAndSyncForUser(
        user: userA,
        householdDao: householdDao,
        bindingService: bindingService,
        deviceIdService: deviceIdService,
        onHouseholdResolved: (id) => userAId = id,
      );
      expect(userAId, equals('default-household-01'));

      // Add a work type required by the work entry (FK constraint)
      await db.into(db.workTypes).insert(
        WorkTypesCompanion(
          id: const drift.Value('wt-1'),
          householdId: const drift.Value('default-household-01'),
          nameEn: const drift.Value('General Labour'),
          nameNe: const drift.Value('सामान्य काम'),
          unitLabelEn: const drift.Value('day'),
          unitLabelNe: const drift.Value('दिन'),
          defaultRatePaisa: const drift.Value(80000),
          isActive: const drift.Value(true),
          createdAt: drift.Value(DateTime.utc(2026, 1, 1)),
          updatedAt: drift.Value(DateTime.utc(2026, 1, 1)),
          syncStatus: const drift.Value('synced'),
          clientId: const drift.Value('c-wt-1'),
        ),
      );

      // Add a work entry for User A
      await db.into(db.workEntries).insert(
        WorkEntriesCompanion(
          id: const drift.Value('we-user-a-1'),
          householdId: const drift.Value('default-household-01'),
          workerId: const drift.Value('worker-offline-1'),
          workTypeId: const drift.Value('wt-1'),
          workDate: drift.Value(DateTime.utc(2026, 1, 2)),
          applicableRatePaisa: const drift.Value(80000),
          workAmount: const drift.Value('1.0'),
          earningsPaisa: const drift.Value(80000), // 800 NPR
          earningsSource: const drift.Value('calculated'),
          attendanceType: const drift.Value('fullDay'),
          status: const drift.Value('active'),
          createdAt: drift.Value(DateTime.utc(2026, 1, 2)),
          updatedAt: drift.Value(DateTime.utc(2026, 1, 2)),
          createdBy: const drift.Value('user-a-uid'),
          syncStatus: const drift.Value('synced'),
          clientId: const drift.Value('c-we-a1'),
        ),
      );

      final balanceA = await ledgerRepo.getWorkerBalance(
        'worker-offline-1',
      );
      expect(balanceA.netBalance.inPaisa, equals(80000));

      // 2. User B logs in on the SAME device
      String? userBId;
      await syncCoordinator.resolveAndSyncForUser(
        user: userB,
        householdDao: householdDao,
        bindingService: bindingService,
        deviceIdService: deviceIdService,
        onHouseholdResolved: (id) => userBId = id,
      );

      // User B must get their own distinct household ID (never default-household-01)
      expect(userBId, isNotNull);
      expect(userBId, isNot(equals('default-household-01')));

      // In User B's household, User A's workers and entries MUST NOT be visible
      final userBWorkers = await workerDao.getWorkersForHousehold(userBId!);
      expect(userBWorkers, isEmpty);

      // Add a worker to User B's household
      await db.into(db.workers).insert(
        WorkersCompanion(
          id: const drift.Value('worker-user-b-1'),
          householdId: drift.Value(userBId!),
          name: const drift.Value('Gopal Bahadur (User B worker)'),
          openingBalancePaisa: const drift.Value(20000), // 200 NPR opening
          isActive: const drift.Value(true),
          createdAt: drift.Value(DateTime.utc(2026, 1, 5)),
          updatedAt: drift.Value(DateTime.utc(2026, 1, 5)),
          syncStatus: const drift.Value('pending'),
          clientId: const drift.Value('c-wb-1'),
        ),
      );

      final balanceB = await ledgerRepo.getWorkerBalance(
        'worker-user-b-1',
      );
      expect(balanceB.netBalance.inPaisa, equals(20000));

      // 3. Verify User A's data was NEVER modified or deleted
      final userAWorkers = await workerDao.getWorkersForHousehold(
        'default-household-01',
      );
      expect(userAWorkers.length, equals(1));
      expect(userAWorkers.first.name, equals('Offline Worker Ram'));

      final verifiedBalanceA = await ledgerRepo.getWorkerBalance(
        'worker-offline-1',
      );
      expect(verifiedBalanceA.netBalance.inPaisa, equals(80000));

      // 4. User A logs back in -> immediately resolves back to User A's household
      String? userAResolvedAgain;
      await syncCoordinator.resolveAndSyncForUser(
        user: userA,
        householdDao: householdDao,
        bindingService: bindingService,
        deviceIdService: deviceIdService,
        onHouseholdResolved: (id) => userAResolvedAgain = id,
      );
      expect(userAResolvedAgain, equals('default-household-01'));
    });

    test('Scenario 4: Concurrent resolution calls share the same future and prevent duplicates', () async {
      // Trigger 3 concurrent resolutions simultaneously for userB
      final results = await Future.wait([
        syncCoordinator.resolveAndSyncForUser(
          user: userB,
          householdDao: householdDao,
          bindingService: bindingService,
          deviceIdService: deviceIdService,
        ),
        syncCoordinator.resolveAndSyncForUser(
          user: userB,
          householdDao: householdDao,
          bindingService: bindingService,
          deviceIdService: deviceIdService,
        ),
        syncCoordinator.resolveAndSyncForUser(
          user: userB,
          householdDao: householdDao,
          bindingService: bindingService,
          deviceIdService: deviceIdService,
        ),
      ]);

      // All 3 completed
      expect(results.length, equals(3));

      // User B must have EXACTLY ONE household created in SQLite, never 3
      final userBHouseholds = await householdDao.getHouseholdsForUser(userB.uid);
      expect(userBHouseholds.length, equals(1));
    });

    test('Scenario 5: When multiple cloud households exist, primary default-household-01 is prioritized', () async {
      // Add multiple households owned by userA to remote pull client
      remotePullClient.households.addAll([
        {
          'id': 'ghost-hh-2',
          'name': 'Hisab Kitab (User A)',
          'owner_uid': userA.uid,
          'created_at': DateTime.utc(2026, 3, 1).toIso8601String(),
          'updated_at': DateTime.utc(2026, 3, 1).toIso8601String(),
        },
        {
          'id': 'default-household-01',
          'name': 'Digital Khetala Hisab-Kitab',
          'owner_uid': userA.uid,
          'created_at': DateTime.utc(2026, 1, 1).toIso8601String(),
          'updated_at': DateTime.utc(2026, 1, 1).toIso8601String(),
        },
        {
          'id': 'ghost-hh-1',
          'name': 'Hisab Kitab (User A)',
          'owner_uid': userA.uid,
          'created_at': DateTime.utc(2026, 2, 1).toIso8601String(),
          'updated_at': DateTime.utc(2026, 2, 1).toIso8601String(),
        },
      ]);

      String? resolvedId;
      await syncCoordinator.resolveAndSyncForUser(
        user: userA,
        householdDao: householdDao,
        bindingService: bindingService,
        deviceIdService: deviceIdService,
        onHouseholdResolved: (id) => resolvedId = id,
      );

      // Must select default-household-01, NOT ghost-hh-1 or ghost-hh-2
      expect(resolvedId, equals('default-household-01'));
    });
  });
}
