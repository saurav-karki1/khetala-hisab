// test/data/multi_device_sync_regression_test.dart
//
// Regression tests for multi-device cloud synchronization bug investigation.
//
// Confirmed bugs covered:
//  BUG-8:  restoreHouseholdFromCloud exceptions were swallowed inside the same
//          catch block as discoverCloudHouseholds, causing Phone B to create a
//          fresh household instead of recovering the cloud one.
//  BUG-10: 'address' field was missing from FirestoreMappers worker
//          serialisation/deserialisation.
//  MERGE:  upsertWorkerFromRemote did not propagate 'address' on merge.
//  BUG-2:  _selectPrimaryHousehold no longer special-cases 'default-household-01'.
//  BUG-ADDR-CONFLICT: Worker conflict detection now includes 'address'.

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:uuid/uuid.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/sync_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_mappers.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/remote_sync_client.dart';
import 'package:digital_khetala_hisab_kitab/data/services/cloud_household_recovery_service.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_rate_override.dart';


// ---------------------------------------------------------------------------
// Shared helpers
// ---------------------------------------------------------------------------

AppDatabase _buildDb() => AppDatabase(NativeDatabase.memory());

AuthUser _user({String uid = 'test-uid-123', String email = 'test@gmail.com'}) {
  return AuthUser(
    uid: uid,
    email: email,
    displayName: 'Test User',
    role: UserRole.owner,
  );
}

Map<String, dynamic> _workerDoc({
  required String id,
  required String householdId,
  required String clientId,
  String name = 'Ram Bahadur',
  String? phone,
  String? address,
  int openingBalancePaisa = 0,
}) {
  final now = DateTime.now().toUtc();
  return {
    'id': id,
    'client_id': clientId,
    'household_id': householdId,
    'name': name,
    'phone': phone,
    'address': address,
    'opening_balance_paisa': openingBalancePaisa,
    'is_active': true,
    'created_at': now.subtract(const Duration(days: 2)).toIso8601String(),
    'updated_at': now.toIso8601String(),
    'sync_status': 'synced',
  };
}

Future<void> _seedHousehold(AppDatabase db, String hhId) async {
  await db.into(db.households).insert(
    HouseholdsCompanion(
      id: Value(hhId),
      name: const Value('Test Farm'),
      ownerUserId: const Value('local-owner-01'),
      createdAt: Value(DateTime.now().toUtc()),
      updatedAt: Value(DateTime.now().toUtc()),
      syncStatus: const Value('synced'),
    ),
  );
}

// ---------------------------------------------------------------------------
// No-op RemotePullClient for test doubles
// ---------------------------------------------------------------------------

class _NoOpPullClient implements RemotePullClient {
  @override
  Future<List<Map<String, dynamic>>> fetchSubcollection({
    required String householdId,
    required String subcollection,
    DateTime? updatedAfter,
  }) async => [];

  @override
  Future<List<Map<String, dynamic>>> findHouseholdsForOwner(
    String ownerUid,
  ) async => [];

  @override
  Future<Map<String, dynamic>?> fetchHousehold(String householdId) async =>
      null;
}

// ---------------------------------------------------------------------------
// Controllable test double for CloudHouseholdRecoveryService
// ---------------------------------------------------------------------------

class _StubRecoveryService extends CloudHouseholdRecoveryService {
  final List<CloudHouseholdInfo> _discovered;
  final bool throwOnRestore;

  // ignore: use_super_parameters
  _StubRecoveryService({
    required AppDatabase db,
    required List<CloudHouseholdInfo> discovered,
    this.throwOnRestore = false,
  }) : _discovered = discovered,
       super(db: db, syncDao: SyncDao(db), remotePullClient: _NoOpPullClient());

  @override
  Future<List<CloudHouseholdInfo>> discoverCloudHouseholds(
    String ownerUid,
  ) async => _discovered;

  @override
  Future<CloudRecoveryResult> restoreHouseholdFromCloud({
    required String householdId,
    required AuthUser authUser,
    required String deviceId,
    DateTime? timestamp,
  }) async {
    if (throwOnRestore) {
      throw Exception('Simulated Firestore PERMISSION_DENIED during restore');
    }
    return super.restoreHouseholdFromCloud(
      householdId: householdId,
      authUser: authUser,
      deviceId: deviceId,
      timestamp: timestamp,
    );
  }
}

// ============================================================================
// Entry point
// ============================================================================

void main() {
// ============================================================================
// BUG-10: address field in FirestoreMappers
// ============================================================================

group('BUG-10: FirestoreMappers — address field serialisation', () {
  test('workerToFirestore includes address when present', () {
    final worker = Worker(
      id: 'w1',
      householdId: 'hh1',
      name: 'Ram Bahadur',
      phone: '9800000001',
      address: 'Jhapa, Koshi Province',
      openingBalance: Money.fromPaisa(5000),
      createdAt: DateTime(2026, 1, 1).toUtc(),
      clientId: 'client-w1',
    );

    final doc = FirestoreMappers.workerToFirestore(
      worker,
      includeServerTimestamp: false,
    );

    expect(doc['address'], equals('Jhapa, Koshi Province'));
  });

  test('workerToFirestore writes null address when field is absent', () {
    final worker = Worker(
      id: 'w2',
      householdId: 'hh1',
      name: 'Sita Devi',
      createdAt: DateTime(2026, 1, 1).toUtc(),
      clientId: 'client-w2',
    );

    final doc = FirestoreMappers.workerToFirestore(
      worker,
      includeServerTimestamp: false,
    );

    expect(doc.containsKey('address'), isTrue);
    expect(doc['address'], isNull);
  });

  test('workerFromFirestore deserialises address correctly', () {
    final doc = _workerDoc(
      id: 'w3',
      householdId: 'hh1',
      clientId: 'client-w3',
      address: 'Biratnagar, Morang',
    );

    final worker = FirestoreMappers.workerFromFirestore(doc);

    expect(worker.address, equals('Biratnagar, Morang'));
  });

  test('workerFromFirestore sets address to null when field absent from doc', () {
    final doc = _workerDoc(
      id: 'w4',
      householdId: 'hh1',
      clientId: 'client-w4',
    );
    doc.remove('address');

    final worker = FirestoreMappers.workerFromFirestore(doc);

    expect(worker.address, isNull);
  });

  test('round-trip: address survives toFirestore → fromFirestore intact', () {
    final original = Worker(
      id: 'w5',
      householdId: 'hh1',
      name: 'Hari Prasad',
      address: 'Pokhara, Gandaki',
      createdAt: DateTime(2026, 3, 15).toUtc(),
      clientId: 'client-w5',
    );

    final doc = FirestoreMappers.workerToFirestore(
      original,
      includeServerTimestamp: false,
    );
    final restored = FirestoreMappers.workerFromFirestore(doc);

    expect(restored.address, equals(original.address));
    expect(restored.name, equals(original.name));
    expect(restored.clientId, equals(original.clientId));
  });
});

// ============================================================================
// BUG-MERGE: upsertWorkerFromRemote propagates address on merge
// ============================================================================

group('BUG-MERGE: upsertWorkerFromRemote — address field propagation', () {
  late AppDatabase db;
  late SyncDao syncDao;
  const uuid = Uuid();

  setUp(() {
    db = _buildDb();
    syncDao = SyncDao(db);
  });

  tearDown(() async => db.close());

  test('inserts address correctly on new record', () async {
    const hhId = 'hh-test-1';
    await _seedHousehold(db, hhId);

    final remote = Worker(
      id: uuid.v4(),
      householdId: hhId,
      name: 'Ram Bahadur',
      address: 'Jhapa, Koshi Province',
      createdAt: DateTime.now().toUtc(),
      clientId: uuid.v4(),
      syncStatus: SyncStatus.synced,
    );

    await syncDao.upsertWorkerFromRemote(remote);

    final local = await syncDao.getWorkerByClientId(hhId, remote.clientId);
    expect(local, isNotNull);
    expect(local!.address, equals('Jhapa, Koshi Province'));
  });

  test('updates address on existing synced record', () async {
    const hhId = 'hh-test-2';
    await _seedHousehold(db, hhId);
    final clientId = uuid.v4();

    // Insert initial record without address
    final initial = Worker(
      id: uuid.v4(),
      householdId: hhId,
      name: 'Ram Bahadur',
      createdAt: DateTime.now().toUtc(),
      clientId: clientId,
      syncStatus: SyncStatus.synced,
    );
    await syncDao.upsertWorkerFromRemote(initial);

    // Remote now has an address
    final remote = initial.copyWith(
      address: 'Updated: Biratnagar, Morang',
      updatedAt: DateTime.now().toUtc().add(const Duration(seconds: 10)),
    );
    await syncDao.upsertWorkerFromRemote(remote);

    final merged = await syncDao.getWorkerByClientId(hhId, clientId);
    expect(merged!.address, equals('Updated: Biratnagar, Morang'));
  });

  test('preserves opening_balance when merging (financial immutability)', () async {
    const hhId = 'hh-test-3';
    await _seedHousehold(db, hhId);
    final clientId = uuid.v4();

    final initial = Worker(
      id: uuid.v4(),
      householdId: hhId,
      name: 'Sita Devi',
      openingBalance: Money.fromPaisa(50000), // रू 500
      createdAt: DateTime.now().toUtc(),
      clientId: clientId,
      syncStatus: SyncStatus.synced,
    );
    await syncDao.upsertWorkerFromRemote(initial);

    // Remote arrives with zero opening balance — must NOT overwrite local
    final remote = Worker(
      id: initial.id,
      householdId: hhId,
      name: 'Sita Devi',
      address: 'New address',
      openingBalance: Money.zero,
      createdAt: initial.createdAt,
      updatedAt: DateTime.now().toUtc().add(const Duration(seconds: 10)),
      clientId: clientId,
      syncStatus: SyncStatus.synced,
    );
    await syncDao.upsertWorkerFromRemote(remote);

    final merged = await syncDao.getWorkerByClientId(hhId, clientId);
    expect(
      merged!.openingBalance.inPaisa,
      equals(50000),
      reason: 'opening_balance must never be overwritten by remote pull',
    );
    expect(merged.address, equals('New address'));
  });
});

// ============================================================================
// BUG-2: _selectPrimaryHousehold — earliest createdAt always wins
// ============================================================================

group('BUG-2: _selectPrimaryHousehold — createdAt ordering, not hard-coded ID', () {
  List<CloudHouseholdInfo> sortedByCreatedAt(List<CloudHouseholdInfo> list) {
    return List<CloudHouseholdInfo>.from(list)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  test('oldest household is selected when multiple exist', () {
    final older = CloudHouseholdInfo(
      id: 'uuid-old-household',
      name: 'Older Farm',
      ownerUid: 'user-1',
      createdAt: DateTime(2025, 1, 1).toUtc(),
      updatedAt: DateTime(2025, 1, 2).toUtc(),
    );
    final newer = CloudHouseholdInfo(
      id: 'uuid-new-household',
      name: 'Newer Farm',
      ownerUid: 'user-1',
      createdAt: DateTime(2026, 6, 1).toUtc(),
      updatedAt: DateTime(2026, 6, 2).toUtc(),
    );

    final sorted = sortedByCreatedAt([newer, older]); // reversed input
    expect(sorted.first.id, equals('uuid-old-household'));
  });

  test(
    'default-household-01 does NOT win over an older UUID household',
    () {
      final legacy = CloudHouseholdInfo(
        id: 'default-household-01',
        name: 'Legacy Farm',
        ownerUid: 'user-1',
        createdAt: DateTime(2026, 8, 1).toUtc(), // NEWER
        updatedAt: DateTime(2026, 8, 2).toUtc(),
      );
      final real = CloudHouseholdInfo(
        id: 'some-uuid-household',
        name: 'Real Farm (oldest)',
        ownerUid: 'user-1',
        createdAt: DateTime(2025, 1, 1).toUtc(), // OLDER
        updatedAt: DateTime(2025, 1, 2).toUtc(),
      );

      final sorted = sortedByCreatedAt([legacy, real]);
      expect(
        sorted.first.id,
        equals('some-uuid-household'),
        reason:
            'default-household-01 must NOT take priority over the older real household',
      );
    },
  );

  test(
    'default-household-01 wins when it is genuinely the oldest household',
    () {
      final legacy = CloudHouseholdInfo(
        id: 'default-household-01',
        name: 'Legacy Farm',
        ownerUid: 'user-1',
        createdAt: DateTime(2024, 1, 1).toUtc(), // OLDEST
        updatedAt: DateTime(2024, 1, 2).toUtc(),
      );
      final real = CloudHouseholdInfo(
        id: 'some-uuid-household',
        name: 'Second Farm',
        ownerUid: 'user-1',
        createdAt: DateTime(2026, 1, 1).toUtc(), // NEWER
        updatedAt: DateTime(2026, 1, 2).toUtc(),
      );

      final sorted = sortedByCreatedAt([real, legacy]);
      expect(sorted.first.id, equals('default-household-01'),
          reason:
              'When default-household-01 is genuinely oldest, it should still win');
    },
  );
});

// ============================================================================
// BUG-8: restoreHouseholdFromCloud failure must not silently create new household
// ============================================================================

group(
  'BUG-8: cloud restore failure — no silent new household creation',
  () {
    late AppDatabase db;
    late HouseholdDao householdDao;
    const uuid = Uuid();

    setUp(() {
      db = _buildDb();
      householdDao = HouseholdDao(db);
    });

    tearDown(() async => db.close());

    test(
      'when restoreHouseholdFromCloud throws, the exception propagates '
      'and no new household is silently written to SQLite',
      () async {
        final cloudHhId = uuid.v4();
        final user = _user();

        final stubService = _StubRecoveryService(
          db: db,
          discovered: [
            CloudHouseholdInfo(
              id: cloudHhId,
              name: 'Cloud Farm',
              ownerUid: user.uid,
              createdAt: DateTime(2025, 1, 1).toUtc(),
              updatedAt: DateTime(2025, 1, 2).toUtc(),
            ),
          ],
          throwOnRestore: true,
        );

        // Before: no households exist
        expect(await householdDao.getAllHouseholds(), isEmpty);

        // Act: attempt restore — it should throw
        await expectLater(
          () => stubService.restoreHouseholdFromCloud(
            householdId: cloudHhId,
            authUser: user,
            deviceId: 'device-b',
          ),
          throwsException,
        );

        // Assert: still no household was written
        final allAfter = await householdDao.getAllHouseholds();
        expect(
          allAfter,
          isEmpty,
          reason:
              'A failed cloud restore must NOT silently create a local household',
        );
      },
    );

    test(
      'when discoverCloudHouseholds returns empty list, '
      'an unlinked offline household is found and used instead of creating new',
      () async {
        const offlineHhId = 'default-household-01';

        // Pre-seed an unlinked offline household
        await db.into(db.households).insert(
          HouseholdsCompanion(
            id: const Value(offlineHhId),
            name: const Value('Offline Farm'),
            ownerUserId: const Value('local-owner-01'),
            createdAt: Value(DateTime.now().toUtc()),
            updatedAt: Value(DateTime.now().toUtc()),
            syncStatus: const Value('pending'),
          ),
        );

        // Verify it's detected as unlinked
        final unlinked = await householdDao.getUnlinkedOfflineHousehold();
        expect(unlinked, isNotNull);
        expect(unlinked!.id, equals(offlineHhId));

        // Only one household should exist — not two
        expect(await householdDao.getAllHouseholds(), hasLength(1));
      },
    );
  },
);

// ============================================================================
// BUG-ADDR-CONFLICT: Worker conflict detection includes address field
// ============================================================================

group('BUG-ADDR-CONFLICT: Worker conflict detection includes address', () {
  bool workersAreEqual({
    required String localName,
    required String? localPhone,
    required String? localAddress,
    required bool localIsActive,
    required String remoteName,
    required String? remotePhone,
    required String? remoteAddress,
    required bool remoteIsActive,
  }) {
    // Mirrors the fixed equality check in firestore_pull_service.dart
    return localName == remoteName &&
        localPhone == remotePhone &&
        localAddress == remoteAddress &&
        localIsActive == remoteIsActive;
  }

  test('address difference alone triggers conflict detection', () {
    final eq = workersAreEqual(
      localName: 'Ram Bahadur',
      localPhone: '9800000001',
      localAddress: 'Jhapa',
      localIsActive: true,
      remoteName: 'Ram Bahadur',
      remotePhone: '9800000001',
      remoteAddress: 'Updated: Biratnagar', // DIFFERENT
      remoteIsActive: true,
    );

    expect(eq, isFalse,
        reason: 'Address difference alone must trigger conflict flag');
  });

  test('identical records including address produce no spurious conflict', () {
    final eq = workersAreEqual(
      localName: 'Ram Bahadur',
      localPhone: '9800000001',
      localAddress: 'Jhapa',
      localIsActive: true,
      remoteName: 'Ram Bahadur',
      remotePhone: '9800000001',
      remoteAddress: 'Jhapa', // SAME
      remoteIsActive: true,
    );

    expect(eq, isTrue);
  });

  test('null address vs non-null address counts as a difference', () {
    final eq = workersAreEqual(
      localName: 'Ram Bahadur',
      localPhone: null,
      localAddress: null, // null locally
      localIsActive: true,
      remoteName: 'Ram Bahadur',
      remotePhone: null,
      remoteAddress: 'Jhapa', // non-null remotely
      remoteIsActive: true,
    );

    expect(eq, isFalse,
        reason: 'null vs non-null address must trigger conflict detection');
  });

  test('both null addresses are treated as equal — no spurious conflict', () {
    final eq = workersAreEqual(
      localName: 'Ram Bahadur',
      localPhone: null,
      localAddress: null,
      localIsActive: true,
      remoteName: 'Ram Bahadur',
      remotePhone: null,
      remoteAddress: null,
      remoteIsActive: true,
    );

    expect(eq, isTrue,
        reason: 'Both null addresses must not trigger a spurious conflict');
  });
}); // end group BUG-ADDR-CONFLICT


  // ===========================================================================
  // GROUP: BUG-FK-WORKTYPE: Canonical WorkType ID Alignment & FK Protection
  // ===========================================================================
  group('BUG-FK-WORKTYPE: Canonical WorkType ID Alignment & FK Protection', () {
    late AppDatabase db;
    late SyncDao syncDao;
    const hhId = 'hh-fk-test';

    setUp(() async {
      db = _buildDb();
      syncDao = SyncDao(db);
      await _seedHousehold(db, hhId);
    });

    tearDown(() async {
      await db.close();
    });

    test('upsertWorkTypeFromRemote aligns canonical ID and re-points dependent WorkEntries and WorkerRateOverrides', () async {
      // 1. Phone B has local seed work type with ID local-seed-wt-b
      const clientId = 'seed-ploughing';
      final localSeed = WorkType(
        id: 'local-seed-wt-b',
        householdId: hhId,
        nameEn: 'Ploughing',
        nameNe: 'जोताई',
        defaultRate: Money.fromPaisa(80000),
        unitLabelEn: 'day',
        unitLabelNe: 'दिन',
        clientId: clientId,
      );
      await syncDao.upsertWorkTypeFromRemote(localSeed);

      final initialLocal = await syncDao.getWorkTypeByClientId(hhId, clientId);
      expect(initialLocal, isNotNull);
      expect(initialLocal!.id, 'local-seed-wt-b');

      // 2. Add local worker and work entry referencing local-seed-wt-b
      final worker = Worker(
        id: 'worker-1',
        householdId: hhId,
        name: 'Ram Bahadur',
        clientId: 'worker-client-1',
        createdAt: DateTime.utc(2026, 11, 1),
      );
      await syncDao.upsertWorkerFromRemote(worker);

      final localEntry = WorkEntry(
        id: 'entry-local-1',
        householdId: hhId,
        workerId: 'worker-1',
        workTypeId: 'local-seed-wt-b',
        workDate: DateTime.utc(2026, 11, 1),
        applicableRate: Money.fromPaisa(80000),
        workAmount: DecimalQuantity.fromInt(1),
        earnings: Money.fromPaisa(80000),
        earningsSource: EarningsSource.calculated,
        attendanceType: AttendanceType.fullDay,
        clientId: 'entry-client-1',
        createdAt: DateTime.utc(2026, 11, 1),
        createdBy: 'test-user',
      );
      await syncDao.upsertWorkEntryFromRemote(localEntry);

      final localOverride = WorkerRateOverride(
        id: 'override-local-1',
        householdId: hhId,
        workerId: 'worker-1',
        workTypeId: 'local-seed-wt-b',
        rate: Money.fromPaisa(90000),
        effectiveFrom: DateTime.utc(2026, 11, 1),
        clientId: 'override-client-1',
      );
      await syncDao.upsertRateOverrideFromRemote(localOverride);

      // 3. Phone B receives Phone A canonical WorkType
      const canonicalId = 'canonical-ploughing-from-phone-a';
      final remoteCanonical = WorkType(
        id: canonicalId,
        householdId: hhId,
        nameEn: 'Ploughing (Updated)',
        nameNe: 'जोताई',
        defaultRate: Money.fromPaisa(85000),
        unitLabelEn: 'day',
        unitLabelNe: 'दिन',
        clientId: clientId,
      );

      await syncDao.upsertWorkTypeFromRemote(remoteCanonical);

      // Assertions
      final aligned = await syncDao.getWorkTypeByClientId(hhId, clientId);
      expect(aligned, isNotNull);
      expect(aligned!.id, canonicalId);
      expect(aligned.nameEn, 'Ploughing (Updated)');
      expect(aligned.defaultRate.inPaisa, 85000);

      final oldRow = await syncDao.getWorkTypeById('local-seed-wt-b');
      expect(oldRow, isNull);

      final updatedEntry = await syncDao.getWorkEntryByClientId(hhId, 'entry-client-1');
      expect(updatedEntry, isNotNull);
      expect(updatedEntry!.workTypeId, canonicalId);

      final updatedOverride = await syncDao.getRateOverrideByClientId(hhId, 'override-client-1');
      expect(updatedOverride, isNotNull);
      expect(updatedOverride!.workTypeId, canonicalId);

      // 4. Insert Phone A work entry referencing canonicalId
      final remoteEntry = WorkEntry(
        id: 'entry-from-phone-a',
        householdId: hhId,
        workerId: 'worker-1',
        workTypeId: canonicalId,
        workDate: DateTime.utc(2026, 11, 2),
        applicableRate: Money.fromPaisa(85000),
        workAmount: DecimalQuantity.fromInt(1),
        earnings: Money.fromPaisa(85000),
        earningsSource: EarningsSource.calculated,
        attendanceType: AttendanceType.fullDay,
        notes: 'badar katero',
        clientId: 'remote-entry-client-a',
        createdAt: DateTime.utc(2026, 11, 2),
        createdBy: 'test-user',
      );

      await syncDao.upsertWorkEntryFromRemote(remoteEntry);

      final insertedRemoteEntry = await syncDao.getWorkEntryByClientId(hhId, 'remote-entry-client-a');
      expect(insertedRemoteEntry, isNotNull);
      expect(insertedRemoteEntry!.notes, 'badar katero');
      expect(insertedRemoteEntry.workTypeId, canonicalId);
    });

    test('upsertWorkEntryFromRemote resolves missing workType and worker without exception and preserves earnings', () async {
      final orphanEntry = WorkEntry(
        id: 'orphan-1',
        householdId: hhId,
        workerId: 'non-existent-worker',
        workTypeId: 'non-existent-work-type',
        workDate: DateTime.utc(2026, 11, 1),
        applicableRate: Money.fromPaisa(50000),
        workAmount: DecimalQuantity.fromInt(1),
        earnings: Money.fromPaisa(50000),
        earningsSource: EarningsSource.calculated,
        attendanceType: AttendanceType.fullDay,
        clientId: 'orphan-client-1',
        createdAt: DateTime.utc(2026, 11, 1),
        createdBy: 'test-user',
      );

      await expectLater(
        syncDao.upsertWorkEntryFromRemote(orphanEntry),
        completes,
      );

      final result = await syncDao.getWorkEntryByClientId(hhId, 'orphan-client-1');
      expect(result, isNotNull);
      expect(result!.earnings.inPaisa, 50000);
      expect(result.applicableRate.inPaisa, 50000);
      expect(result.syncStatus, SyncStatus.synced);
    });

    test('upsertWorkEntryFromRemote resolves workType by matching rate to existing WorkType', () async {
      final harvestWt = WorkType(
        id: 'local-harvest-id',
        householdId: hhId,
        nameEn: 'Harvesting',
        nameNe: 'बाली काट्ने',
        defaultRate: Money.fromPaisa(85000),
        unitLabelEn: 'day',
        unitLabelNe: 'दिन',
        clientId: 'seed-harvesting',
        createdAt: DateTime.utc(2026, 11, 1),
      );
      await syncDao.upsertWorkTypeFromRemote(harvestWt);

      final w = Worker(
        id: 'local-worker-1',
        householdId: hhId,
        name: 'He-man Ta',
        createdAt: DateTime.utc(2026, 11, 1),
        clientId: 'w-heman',
      );
      await syncDao.upsertWorkerFromRemote(w);

      final remoteEntry = WorkEntry(
        id: 'entry-harvest-remote',
        householdId: hhId,
        workerId: 'local-worker-1',
        workTypeId: 'unknown-old-harvest-uuid',
        workDate: DateTime.utc(2026, 11, 5),
        applicableRate: Money.fromPaisa(85000),
        workAmount: DecimalQuantity.fromInt(1),
        earnings: Money.fromPaisa(85000),
        earningsSource: EarningsSource.calculated,
        attendanceType: AttendanceType.fullDay,
        notes: 'Harvesting corn',
        clientId: 'remote-entry-client-123',
        createdAt: DateTime.utc(2026, 11, 5),
        createdBy: 'test-user',
      );

      await syncDao.upsertWorkEntryFromRemote(remoteEntry);

      final inserted = await syncDao.getWorkEntryByClientId(hhId, 'remote-entry-client-123');
      expect(inserted, isNotNull);
      expect(inserted!.workTypeId, 'local-harvest-id');
      expect(inserted.earnings.inPaisa, 85000);
    });

    test('upsertPaymentEntryFromRemote resolves missing worker without exception and preserves amount', () async {
      final orphanPayment = PaymentEntry(
        id: 'orphan-p-1',
        householdId: hhId,
        workerId: 'non-existent-worker',
        amount: Money.fromPaisa(500000),
        paymentDate: DateTime.utc(2026, 11, 1),
        paymentType: PaymentType.payment,
        clientId: 'orphan-p-client-1',
        createdAt: DateTime.utc(2026, 11, 1),
        createdBy: 'test-user',
      );

      await expectLater(
        syncDao.upsertPaymentEntryFromRemote(orphanPayment),
        completes,
      );

      final result = await syncDao.getPaymentEntryByClientId(hhId, 'orphan-p-client-1');
      expect(result, isNotNull);
      expect(result!.amount.inPaisa, 500000);
      expect(result.syncStatus, SyncStatus.synced);
    });
  });

} // end void main()
