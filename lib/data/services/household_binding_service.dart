import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';

/// Service orchestrating the explicit, user-confirmed linking ceremony
/// between an existing local household and an authenticated Firebase account.
///
/// INVARIANTS:
/// 1. Signing in alone NEVER invokes this service or binds a household.
/// 2. Executed inside a single atomic SQLite transaction. If any write fails,
///    all changes are rolled back, leaving `ownerUserId` and household data untouched.
/// 3. Does not modify or reassign existing Worker, WorkEntry, PaymentEntry, or
///    WorkerRateOverride records.
/// 4. Records a traceable [AuditAction.householdLinked] event.
class HouseholdBindingService {
  final AppDatabase db;
  final Uuid _uuid;

  const HouseholdBindingService({required this.db, Uuid uuid = const Uuid()})
    : _uuid = uuid;

  /// Binds the given local household to the authenticated user.
  Future<Household> bindLocalHousehold({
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

    return db.transaction(() async {
      // 1. Fetch current household
      final existingHouseholdRow = await (db.select(
        db.households,
      )..where((tbl) => tbl.id.equals(householdId))).getSingleOrNull();

      if (existingHouseholdRow == null) {
        throw ValidationException('Household with ID "$householdId" not found');
      }

      final beforeSnapshot = jsonEncode({
        'id': existingHouseholdRow.id,
        'name': existingHouseholdRow.name,
        'ownerUserId': existingHouseholdRow.ownerUserId,
        'syncStatus': existingHouseholdRow.syncStatus,
        'updatedAt': existingHouseholdRow.updatedAt.toIso8601String(),
      });

      // 2. Update Household ownerUserId, syncStatus = pending, updatedAt = now
      await (db.update(
        db.households,
      )..where((tbl) => tbl.id.equals(householdId))).write(
        HouseholdsCompanion(
          ownerUserId: Value(authUser.uid),
          syncStatus: const Value('pending'),
          updatedAt: Value(now),
        ),
      );

      // 3. Upsert HouseholdUsers row for the owner
      final existingUserRow =
          await (db.select(db.householdUsers)..where(
                (tbl) =>
                    tbl.householdId.equals(householdId) &
                    tbl.authUid.equals(authUser.uid),
              ))
              .getSingleOrNull();

      if (existingUserRow == null) {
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
                syncStatus: const Value('pending'),
              ),
            );
      } else {
        await (db.update(
          db.householdUsers,
        )..where((tbl) => tbl.id.equals(existingUserRow.id))).write(
          HouseholdUsersCompanion(
            email: Value(authUser.email),
            displayName: Value(authUser.displayName),
            role: const Value('owner'),
            isActive: const Value(true),
            updatedAt: Value(now),
            syncStatus: const Value('pending'),
          ),
        );
      }

      // 4. Ensure SyncMetadata entry exists for this device
      final existingSyncMeta =
          await (db.select(db.syncMetadataEntries)..where(
                (tbl) =>
                    tbl.householdId.equals(householdId) &
                    tbl.deviceId.equals(deviceId),
              ))
              .getSingleOrNull();

      if (existingSyncMeta == null) {
        await db
            .into(db.syncMetadataEntries)
            .insert(
              SyncMetadataEntriesCompanion(
                id: Value(_uuid.v4()),
                householdId: Value(householdId),
                deviceId: Value(deviceId),
                lastSyncStatus: const Value('pending'),
                pendingCount: const Value(0),
                updatedAt: Value(now),
              ),
            );
      } else {
        await (db.update(
          db.syncMetadataEntries,
        )..where((tbl) => tbl.id.equals(existingSyncMeta.id))).write(
          SyncMetadataEntriesCompanion(
            lastSyncStatus: const Value('pending'),
            updatedAt: Value(now),
          ),
        );
      }

      // 5. Append HOUSEHOLD_LINKED AuditEvent
      final auditId = _uuid.v4();
      final afterSnapshot = jsonEncode({
        'id': householdId,
        'ownerUserId': authUser.uid,
        'authUid': authUser.uid,
        'email': authUser.email,
        'displayName': authUser.displayName,
        'deviceId': deviceId,
        'syncStatus': 'pending',
        'updatedAt': now.toIso8601String(),
      });

      await db
          .into(db.auditEvents)
          .insert(
            AuditEventsCompanion(
              id: Value(auditId),
              householdId: Value(householdId),
              entityType: const Value('Household'),
              entityId: Value(householdId),
              action: Value(AuditAction.householdLinked.name),
              performedBy: Value(authUser.uid),
              timestamp: Value(now),
              beforeSnapshot: Value(beforeSnapshot),
              afterSnapshot: Value(afterSnapshot),
              syncStatus: const Value('pending'),
            ),
          );

      // 6. Return updated domain household
      final updatedRow = await (db.select(
        db.households,
      )..where((tbl) => tbl.id.equals(householdId))).getSingle();

      return EntityMappers.householdToDomain(updatedRow);
    });
  }
}
