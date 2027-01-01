import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/audit_event_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/sync_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_type_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/remote_sync_client.dart';
import 'package:digital_khetala_hisab_kitab/data/services/cloud_household_recovery_service.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_metadata.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/calculate_worker_balance.dart';
import 'package:flutter_test/flutter_test.dart';

class MockCloudPullClient implements RemotePullClient {
  final Map<String, Map<String, dynamic>> households = {};
  final Map<String, List<Map<String, dynamic>>> subcollections = {};
  bool throwErrorOnFind = false;

  void addHousehold(String householdId, Map<String, dynamic> data) {
    households[householdId] = data;
  }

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
    final key = '$householdId/$subcollection';
    return List.from(subcollections[key] ?? []);
  }

  @override
  Future<Map<String, dynamic>?> fetchHousehold(String householdId) async {
    return households[householdId];
  }

  @override
  Future<List<Map<String, dynamic>>> findHouseholdsForOwner(
    String ownerUid,
  ) async {
    if (throwErrorOnFind) {
      throw Exception('Network disconnected');
    }
    return households.values
        .where((h) => h['owner_uid'] == ownerUid)
        .map((h) => Map<String, dynamic>.from(h))
        .toList();
  }
}

void main() {
  late AppDatabase db;
  late SyncDao syncDao;
  late HouseholdDao householdDao;
  late WorkerDao workerDao;
  late WorkTypeDao workTypeDao;
  late WorkEntryDao workEntryDao;
  late PaymentEntryDao paymentEntryDao;
  late AuditEventDao auditEventDao;
  late MockCloudPullClient mockPullClient;
  late CloudHouseholdRecoveryService recoveryService;

  const testHouseholdId = 'cloud-household-alpha';
  const testOwnerUid = 'google-shared-uid-123';
  const testDeviceId = 'phone-secondary-02';

  const testAuthUser = AuthUser(
    uid: testOwnerUid,
    email: 'family@gmail.com',
    displayName: 'Family Shared Account',
    role: UserRole.owner,
  );

  setUp(() async {
    db = AppDatabase.inMemory();
    syncDao = SyncDao(db);
    householdDao = HouseholdDao(db);
    workerDao = WorkerDao(db);
    workTypeDao = WorkTypeDao(db);
    workEntryDao = WorkEntryDao(db);
    paymentEntryDao = PaymentEntryDao(db);
    auditEventDao = AuditEventDao(db);
    mockPullClient = MockCloudPullClient();

    recoveryService = CloudHouseholdRecoveryService(
      db: db,
      syncDao: syncDao,
      remotePullClient: mockPullClient,
    );

    // Setup Cloud Household mock data
    mockPullClient.addHousehold(testHouseholdId, {
      'id': testHouseholdId,
      'name': 'Gita Himalayan Agro',
      'owner_uid': testOwnerUid,
      'created_at': Timestamp.fromDate(DateTime.utc(2026, 1, 15)),
      'updated_at': Timestamp.fromDate(DateTime.utc(2026, 3, 20)),
    });

    // Subcollection: Workers
    mockPullClient.addDocument(testHouseholdId, 'workers', {
      'id': 'w-cloud-01',
      'client_id': 'client-w-01',
      'household_id': testHouseholdId,
      'name': 'Bikram Thapa',
      'phone': '9800000001',
      'is_active': true,
      'created_at': Timestamp.fromDate(DateTime.utc(2026, 1, 15)),
      'updated_at': Timestamp.fromDate(DateTime.utc(2026, 1, 15)),
    });

    // Subcollection: WorkTypes
    mockPullClient.addDocument(testHouseholdId, 'work_types', {
      'id': 'wt-cloud-01',
      'client_id': 'client-wt-01',
      'household_id': testHouseholdId,
      'name_en': 'Harvesting',
      'name_ne': 'धान काट्ने',
      'default_rate_paisa': 75000,
      'unit_label_en': 'Day',
      'unit_label_ne': 'दिन',
      'is_active': true,
      'created_at': Timestamp.fromDate(DateTime.utc(2026, 1, 15)),
      'updated_at': Timestamp.fromDate(DateTime.utc(2026, 1, 15)),
    });

    // Subcollection: WorkEntries (1 day of work: Rs 750)
    mockPullClient.addDocument(testHouseholdId, 'work_entries', {
      'id': 'we-cloud-01',
      'client_id': 'client-we-01',
      'household_id': testHouseholdId,
      'worker_id': 'w-cloud-01',
      'work_type_id': 'wt-cloud-01',
      'work_date': Timestamp.fromDate(DateTime.utc(2026, 2, 1)),
      'applicable_rate_paisa': 75000,
      'work_amount': '1.0',
      'earnings_paisa': 75000,
      'earnings_source': 'calculated',
      'attendance_type': 'fullDay',
      'status': 'active',
      'created_at': Timestamp.fromDate(DateTime.utc(2026, 2, 1, 8, 0)),
      'updated_at': Timestamp.fromDate(DateTime.utc(2026, 2, 1, 8, 0)),
      'created_by': testOwnerUid,
    });

    // Subcollection: PaymentEntries (Partial cash payment: Rs 300)
    mockPullClient.addDocument(testHouseholdId, 'payment_entries', {
      'id': 'pe-cloud-01',
      'client_id': 'client-pe-01',
      'household_id': testHouseholdId,
      'worker_id': 'w-cloud-01',
      'payment_date': Timestamp.fromDate(DateTime.utc(2026, 2, 2)),
      'amount_paisa': 30000,
      'payment_type': 'payment',
      'status': 'active',
      'created_at': Timestamp.fromDate(DateTime.utc(2026, 2, 2, 10, 0)),
      'updated_at': Timestamp.fromDate(DateTime.utc(2026, 2, 2, 10, 0)),
      'created_by': testOwnerUid,
    });
  });

  tearDown(() async {
    await db.close();
  });

  group('CloudHouseholdRecoveryService - Discovery', () {
    test(
      'discovers cloud households belonging to the signed-in Google account',
      () async {
        final results = await recoveryService.discoverCloudHouseholds(
          testOwnerUid,
        );
        expect(results.length, 1);
        expect(results.first.id, testHouseholdId);
        expect(results.first.name, 'Gita Himalayan Agro');
        expect(results.first.ownerUid, testOwnerUid);
      },
    );

    test('returns empty list when ownerUid is empty', () async {
      final results = await recoveryService.discoverCloudHouseholds('');
      expect(results, isEmpty);
    });

    test('gracefully returns empty list on network error', () async {
      mockPullClient.throwErrorOnFind = true;
      final results = await recoveryService.discoverCloudHouseholds(
        testOwnerUid,
      );
      expect(results, isEmpty);
    });
  });

  group('CloudHouseholdRecoveryService - Restore and Recovery', () {
    test(
      'successfully restores household and full data dependency graph to fresh local database',
      () async {
        final recoveryResult = await recoveryService.restoreHouseholdFromCloud(
          householdId: testHouseholdId,
          authUser: testAuthUser,
          deviceId: testDeviceId,
        );

        // Verify returned summary
        expect(recoveryResult.household.id, testHouseholdId);
        expect(recoveryResult.household.name, 'Gita Himalayan Agro');
        expect(recoveryResult.workerCount, 1);
        expect(recoveryResult.workTypeCount, 1);
        expect(recoveryResult.workEntryCount, 1);
        expect(recoveryResult.paymentEntryCount, 1);

        // 1. Verify Household row in SQLite
        final hh = await householdDao.getHouseholdById(testHouseholdId);
        expect(hh, isNotNull);
        expect(hh!.ownerUserId, testOwnerUid);
        expect(hh.syncStatus, SyncStatus.synced);

        // 2. Verify Member row created for this user
        final members = await (db.select(
          db.householdUsers,
        )..where((tbl) => tbl.householdId.equals(testHouseholdId))).get();
        expect(members.length, 1);
        expect(members.first.authUid, testOwnerUid);
        expect(members.first.role, 'owner');
        expect(members.first.syncStatus, 'synced');

        // 3. Verify SyncMetadata initialized for this device with clean status
        final syncMeta = await syncDao.getSyncMetadata(
          testHouseholdId,
          testDeviceId,
        );
        expect(syncMeta, isNotNull);
        expect(syncMeta!.lastSyncStatus, SyncEngineStatus.success);
        expect(syncMeta.pendingCount, 0);

        // 4. Verify Workers restored
        final worker = await workerDao.getWorkerById('w-cloud-01');
        expect(worker, isNotNull);
        expect(worker!.name, 'Bikram Thapa');
        expect(worker.syncStatus, SyncStatus.synced);

        // 5. Verify WorkTypes restored
        final workType = await workTypeDao.getWorkTypeById('wt-cloud-01');
        expect(workType, isNotNull);
        expect(workType!.nameEn, 'Harvesting');
        expect(workType.defaultRate, Money.fromPaisa(75000));
        expect(workType.syncStatus, SyncStatus.synced);

        // 6. Verify WorkEntries restored
        final workEntries = await workEntryDao.getWorkEntriesForWorker(
          'w-cloud-01',
        );
        expect(workEntries.length, 1);
        expect(workEntries.first.earnings, Money.fromPaisa(75000));
        expect(workEntries.first.syncStatus, SyncStatus.synced);

        // 7. Verify PaymentEntries restored
        final paymentEntries = await paymentEntryDao.getPaymentEntriesForWorker(
          'w-cloud-01',
        );
        expect(paymentEntries.length, 1);
        expect(paymentEntries.first.amount, Money.fromPaisa(30000));
        expect(paymentEntries.first.syncStatus, SyncStatus.synced);

        // 8. Verify AuditEvent logged for cloud recovery
        final audits = await auditEventDao.getAuditEventsForHousehold(
          testHouseholdId,
        );
        final recoveryAudit = audits.firstWhere(
          (a) => a.action == AuditAction.importRestore,
        );
        expect(recoveryAudit.performedBy, testOwnerUid);
        expect(recoveryAudit.afterSnapshot, contains('CLOUD_RECOVERY'));

        // 9. Verify Ledger balance calculation: Rs 750 earned - Rs 300 paid = Rs 450 net balance
        final calculate = CalculateWorkerBalance();
        final balance = calculate.execute(
          workerId: 'w-cloud-01',
          openingBalance: Money.zero,
          workEntries: workEntries,
          paymentEntries: paymentEntries,
        );
        expect(balance.hasPendingConflicts, isFalse);
        expect(balance.totalActiveEarnings, Money.fromPaisa(75000));
        expect(balance.totalActivePayments, Money.fromPaisa(30000));
        expect(balance.netBalance, Money.fromPaisa(45000)); // Rs 450
        expect(balance.isOwedToWorker, isTrue);
      },
    );

    test(
      'is idempotent: restoring an already-restored household does not duplicate records',
      () async {
        // First recovery
        await recoveryService.restoreHouseholdFromCloud(
          householdId: testHouseholdId,
          authUser: testAuthUser,
          deviceId: testDeviceId,
        );

        // Second recovery (e.g. user taps sync or connect again)
        final secondResult = await recoveryService.restoreHouseholdFromCloud(
          householdId: testHouseholdId,
          authUser: testAuthUser,
          deviceId: testDeviceId,
        );

        expect(secondResult.workerCount, 1);
        final workers = await workerDao.getWorkersForHousehold(testHouseholdId);
        expect(workers.length, 1);

        final workEntries = await workEntryDao.getWorkEntriesForWorker(
          'w-cloud-01',
        );
        expect(workEntries.length, 1);

        final paymentEntries = await paymentEntryDao.getPaymentEntriesForWorker(
          'w-cloud-01',
        );
        expect(paymentEntries.length, 1);
      },
    );

    test(
      'validates required inputs before attempting cloud download',
      () async {
        expect(
          () => recoveryService.restoreHouseholdFromCloud(
            householdId: '',
            authUser: testAuthUser,
            deviceId: testDeviceId,
          ),
          throwsA(isA<ValidationException>()),
        );

        expect(
          () => recoveryService.restoreHouseholdFromCloud(
            householdId: testHouseholdId,
            authUser: const AuthUser(
              uid: '',
              email: null,
              displayName: null,
              role: UserRole.owner,
            ),
            deviceId: testDeviceId,
          ),
          throwsA(isA<ValidationException>()),
        );

        expect(
          () => recoveryService.restoreHouseholdFromCloud(
            householdId: testHouseholdId,
            authUser: testAuthUser,
            deviceId: '   ',
          ),
          throwsA(isA<ValidationException>()),
        );
      },
    );

    test(
      'throws ValidationException if cloud household does not exist',
      () async {
        expect(
          () => recoveryService.restoreHouseholdFromCloud(
            householdId: 'non-existent-cloud-id',
            authUser: testAuthUser,
            deviceId: testDeviceId,
          ),
          throwsA(isA<ValidationException>()),
        );
      },
    );
  });
}
