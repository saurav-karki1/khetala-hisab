import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/sync_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_mappers.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/remote_sync_client.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_metadata.dart';

/// Lightweight DTO representing a household discovered in the cloud.
class CloudHouseholdInfo {
  final String id;
  final String name;
  final String ownerUid;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CloudHouseholdInfo({
    required this.id,
    required this.name,
    required this.ownerUid,
    required this.createdAt,
    required this.updatedAt,
  });

  factory CloudHouseholdInfo.fromFirestore(Map<String, dynamic> data) {
    return CloudHouseholdInfo(
      id: data['id'] as String,
      name: data['name'] as String? ?? 'Family Farm',
      ownerUid: data['owner_uid'] as String,
      createdAt: _parseDateTime(data['created_at']),
      updatedAt: _parseDateTime(data['updated_at']),
    );
  }

  static DateTime _parseDateTime(dynamic val) {
    if (val is DateTime) return val.toUtc();
    if (val != null) {
      try {
        if (val.runtimeType.toString() == 'Timestamp' ||
            val.toString().contains('Timestamp')) {
          return (val as dynamic).toDate().toUtc();
        }
        return DateTime.parse(val.toString()).toUtc();
      } catch (_) {}
    }
    return DateTime.now().toUtc();
  }
}

/// Result of restoring a household from Cloud Firestore.
class CloudRecoveryResult {
  final Household household;
  final int workerCount;
  final int workTypeCount;
  final int rateOverrideCount;
  final int workEntryCount;
  final int paymentEntryCount;
  final int auditEventCount;

  const CloudRecoveryResult({
    required this.household,
    required this.workerCount,
    required this.workTypeCount,
    required this.rateOverrideCount,
    required this.workEntryCount,
    required this.paymentEntryCount,
    required this.auditEventCount,
  });
}

/// Service that discovers and recovers existing cloud households for the same Google account.
///
/// INVARIANTS:
/// - Never automatically binds or overwrites local data on authentication.
/// - Requires explicit user confirmation to restore or switch to a cloud household.
/// - Preserves existing local records in SQLite without silent deletion.
/// - Reconstructs all entities in strict dependency order (Households -> Users -> WorkTypes/Workers -> Overrides -> Entries -> Audit).
/// - Establishes fresh sync metadata for this physical device.
class CloudHouseholdRecoveryService {
  final AppDatabase db;
  final SyncDao syncDao;
  final RemotePullClient remotePullClient;
  final Uuid _uuid;

  const CloudHouseholdRecoveryService({
    required this.db,
    required this.syncDao,
    required this.remotePullClient,
    Uuid uuid = const Uuid(),
  }) : _uuid = uuid;

  /// Discovers existing cloud households owned by the given Firebase Auth UID.
  Future<List<CloudHouseholdInfo>> discoverCloudHouseholds(
    String ownerUid,
  ) async {
    if (ownerUid.trim().isEmpty) return const [];
    try {
      final docs = await remotePullClient.findHouseholdsForOwner(ownerUid);
      return docs.map(CloudHouseholdInfo.fromFirestore).toList();
    } catch (_) {
      return const [];
    }
  }

  /// Restores a cloud household and all its subcollections into local SQLite.
  ///
  /// Safe to call on a secondary phone or after reinstall.
  Future<CloudRecoveryResult> restoreHouseholdFromCloud({
    required String householdId,
    required AuthUser authUser,
    required String deviceId,
    DateTime? timestamp,
  }) async {
    if (householdId.trim().isEmpty) {
      throw const ValidationException('Household ID must not be empty');
    }
    if (authUser.uid.trim().isEmpty) {
      throw const ValidationException('AuthUser UID must not be empty');
    }
    if (deviceId.trim().isEmpty) {
      throw const ValidationException('Device ID must not be empty');
    }

    final now = timestamp ?? DateTime.now().toUtc();

    // 1. Fetch cloud household document
    final householdData = await remotePullClient.fetchHousehold(householdId);
    if (householdData == null) {
      throw ValidationException(
        'Cloud household with ID "$householdId" not found',
      );
    }
    final remoteHousehold = FirestoreMappers.householdFromFirestore(
      householdData,
    );

    // 2. Ensure Household, HouseholdUser, and SyncMetadata exist locally in a transaction
    await db.transaction(() async {
      // 2a. Upsert Household
      final existingHh = await (db.select(
        db.households,
      )..where((tbl) => tbl.id.equals(householdId))).getSingleOrNull();
      if (existingHh == null) {
        await db
            .into(db.households)
            .insert(
              HouseholdsCompanion(
                id: Value(householdId),
                name: Value(remoteHousehold.name),
                ownerUserId: Value(authUser.uid),
                createdAt: Value(remoteHousehold.createdAt),
                updatedAt: Value(now),
                syncStatus: const Value('synced'),
              ),
              mode: InsertMode.insertOrReplace,
            );
      } else {
        await (db.update(
          db.households,
        )..where((tbl) => tbl.id.equals(householdId))).write(
          HouseholdsCompanion(
            name: Value(remoteHousehold.name),
            ownerUserId: Value(authUser.uid),
            updatedAt: Value(now),
            syncStatus: const Value('synced'),
          ),
        );
      }

      // 2b. Upsert HouseholdUser for this authenticated owner
      final existingUser =
          await (db.select(db.householdUsers)..where(
                (tbl) =>
                    tbl.householdId.equals(householdId) &
                    tbl.authUid.equals(authUser.uid),
              ))
              .getSingleOrNull();
      if (existingUser == null) {
        await db
            .into(db.householdUsers)
            .insert(
              HouseholdUsersCompanion(
                id: Value(_uuid.v4()),
                householdId: Value(householdId),
                authUid: Value(authUser.uid),
                email: Value(authUser.email),
                displayName: Value(authUser.displayName),
                role: const Value('owner'),
                isActive: const Value(true),
                createdAt: Value(now),
                updatedAt: Value(now),
                syncStatus: const Value('synced'),
              ),
            );
      } else {
        await (db.update(
          db.householdUsers,
        )..where((tbl) => tbl.id.equals(existingUser.id))).write(
          HouseholdUsersCompanion(
            email: Value(authUser.email),
            displayName: Value(authUser.displayName),
            role: const Value('owner'),
            isActive: const Value(true),
            updatedAt: Value(now),
            syncStatus: const Value('synced'),
          ),
        );
      }

      // 2c. Upsert SyncMetadata for this device
      await syncDao.upsertSyncMetadata(
        householdId: householdId,
        deviceId: deviceId,
        lastSyncStatus: SyncEngineStatus.idle,
        pendingCount: 0,
        updatedAt: now,
      );
    });

    // 3. Parallel subcollection download for ultra-fast recovery
    final subcollectionResults = await Future.wait([
      remotePullClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'workers',
      ),
      remotePullClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'work_types',
      ),
      remotePullClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'worker_rate_overrides',
      ),
      remotePullClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'work_entries',
      ),
      remotePullClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'payment_entries',
      ),
      remotePullClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'audit_events',
      ),
    ]);

    final workerDocs = subcollectionResults[0];
    final wtDocs = subcollectionResults[1];
    final roDocs = subcollectionResults[2];
    final weDocs = subcollectionResults[3];
    final peDocs = subcollectionResults[4];
    final aeDocs = subcollectionResults[5];

    // Insert into SQLite in strict dependency order within a single transaction
    await db.transaction(() async {
      // 3a. WorkTypes
      for (final doc in wtDocs) {
        final remote = FirestoreMappers.workTypeFromFirestore(doc);
        await syncDao.upsertWorkTypeFromRemote(remote);
      }

      // 3b. Workers
      for (final doc in workerDocs) {
        final remote = FirestoreMappers.workerFromFirestore(doc);
        await syncDao.upsertWorkerFromRemote(remote);
      }

      // 3c. WorkerRateOverrides
      for (final doc in roDocs) {
        final remote = FirestoreMappers.rateOverrideFromFirestore(doc);
        await syncDao.upsertRateOverrideFromRemote(remote);
      }

      // 3d. WorkEntries
      for (final doc in weDocs) {
        final remote = FirestoreMappers.workEntryFromFirestore(doc);
        await syncDao.upsertWorkEntryFromRemote(remote);
      }

      // 3e. PaymentEntries
      for (final doc in peDocs) {
        final remote = FirestoreMappers.paymentEntryFromFirestore(doc);
        await syncDao.upsertPaymentEntryFromRemote(remote);
      }

      // 3f. AuditEvents
      for (final doc in aeDocs) {
        final remote = FirestoreMappers.auditEventFromFirestore(doc);
        await syncDao.upsertAuditEventFromRemote(remote);
      }
    });

    // 4. Record IMPORT_RESTORE AuditEvent
    final auditId = _uuid.v4();
    final afterSnapshot = jsonEncode({
      'action': 'CLOUD_RECOVERY',
      'householdId': householdId,
      'authUid': authUser.uid,
      'deviceId': deviceId,
      'workers': workerDocs.length,
      'workTypes': wtDocs.length,
      'rateOverrides': roDocs.length,
      'workEntries': weDocs.length,
      'paymentEntries': peDocs.length,
      'auditEvents': aeDocs.length,
      'timestamp': now.toIso8601String(),
    });

    await db
        .into(db.auditEvents)
        .insert(
          AuditEventsCompanion(
            id: Value(auditId),
            householdId: Value(householdId),
            entityType: const Value('Household'),
            entityId: Value(householdId),
            action: Value(AuditAction.importRestore.name),
            performedBy: Value(authUser.uid),
            timestamp: Value(now),
            beforeSnapshot: const Value(null),
            afterSnapshot: Value(afterSnapshot),
            syncStatus: const Value('synced'),
          ),
          mode: InsertMode.insertOrIgnore,
        );

    // 5. Update watermark
    await syncDao.upsertSyncMetadata(
      householdId: householdId,
      deviceId: deviceId,
      lastSyncAt: now,
      lastSyncStatus: SyncEngineStatus.success,
      pendingCount: 0,
      updatedAt: now,
    );

    // 6. Return domain household
    final row = await (db.select(
      db.households,
    )..where((tbl) => tbl.id.equals(householdId))).getSingle();
    final domainHh = EntityMappers.householdToDomain(row);

    return CloudRecoveryResult(
      household: domainHh,
      workerCount: workerDocs.length,
      workTypeCount: wtDocs.length,
      rateOverrideCount: roDocs.length,
      workEntryCount: weDocs.length,
      paymentEntryCount: peDocs.length,
      auditEventCount: aeDocs.length,
    );
  }
}
