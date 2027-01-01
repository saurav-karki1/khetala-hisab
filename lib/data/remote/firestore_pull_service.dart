import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:digital_khetala_hisab_kitab/core/services/device_id_service.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/sync_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_mappers.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/remote_sync_client.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_metadata.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// Result of an incremental pull synchronization cycle.
class PullSyncResult {
  final SyncEngineStatus status;
  final int insertedCount;
  final int updatedCount;
  final int conflictCount;
  final String? error;

  const PullSyncResult({
    required this.status,
    required this.insertedCount,
    required this.updatedCount,
    required this.conflictCount,
    this.error,
  });

  bool get isSuccess => status == SyncEngineStatus.success;
  bool get hasConflicts => conflictCount > 0;
  bool get isQuotaExceeded => status == SyncEngineStatus.quotaExceeded;

  @override
  String toString() =>
      'PullSyncResult(status: $status, inserted: $insertedCount, '
      'updated: $updatedCount, conflicts: $conflictCount, error: $error)';
}

/// Helper for comparing WorkEntry content equality between local and remote versions.
String _workEntryContentKey(WorkEntry entry) {
  return jsonEncode({
    'earningsPaisa': entry.earningsPaisa,
    'applicableRatePaisa': entry.applicableRatePaisa,
    'status': entry.status.name,
    'workAmount': entry.workAmount.toString(),
  });
}

/// Helper for comparing PaymentEntry content equality between local and remote versions.
String _paymentEntryContentKey(PaymentEntry entry) {
  return jsonEncode({
    'amountPaisa': entry.amountPaisa,
    'status': entry.status.name,
  });
}

/// Service that pulls Firestore records into local SQLite using an incremental
/// watermark strategy and detects conflicts.
///
/// INVARIANTS:
/// - Uses [SyncMetadata.lastSyncAt] as watermark for incremental pull.
/// - If [lastSyncAt] is null → full pull (initial sync / app reinstall).
/// - For each incoming document:
///   - If local record absent → insert as `synced`.
///   - If local record `syncStatus == synced` → apply remote update safely.
///   - If local record `syncStatus == pending` AND content differs → CONFLICT.
///   - If local record `syncStatus == pending` AND content identical → safely mark synced.
/// - On CONFLICT: write SYNC_CONFLICT audit event; do NOT auto-resolve.
/// - Financial fields (earnings_paisa, applicable_rate_paisa, amount_paisa, createdAt)
///   are NEVER overwritten when merging into existing records.
/// - After successful pull: update [SyncMetadata.lastSyncAt] watermark.
class FirestorePullService {
  final SyncDao syncDao;
  final DeviceIdService deviceIdService;
  final RemotePullClient remoteClient;

  static const _uuid = Uuid();

  FirestorePullService({
    required this.syncDao,
    required this.deviceIdService,
    required this.remoteClient,
  });

  /// Pulls all records from Firestore updated since [lastSyncAt] into local SQLite.
  ///
  /// If [lastSyncAt] is null or [forceFullPull] is true, performs a full pull (no watermark filter).
  /// Returns a [PullSyncResult] summarising the operation.
  Future<PullSyncResult> pullRemoteRecords(
    String householdId, {
    bool forceFullPull = false,
  }) async {
    if (householdId.trim().isEmpty) {
      return const PullSyncResult(
        status: SyncEngineStatus.failed,
        insertedCount: 0,
        updatedCount: 0,
        conflictCount: 0,
        error: 'Household ID must not be empty',
      );
    }

    final deviceId = await deviceIdService.getDeviceId();
    final syncMeta = await syncDao.getSyncMetadata(householdId, deviceId);
    final lastSyncAt = forceFullPull ? null : syncMeta?.lastSyncAt;

    int inserted = 0;
    int updated = 0;
    int conflicts = 0;

    try {
      // -----------------------------------------------------------------------
      // 1. Workers — always full pull (no watermark) so FK parents are always
      //    present and canonically aligned before WorkEntries are processed.
      // -----------------------------------------------------------------------
      final workerDocs = await remoteClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'workers',
        updatedAfter: null, // Always full pull for FK parents
      );
      for (final doc in workerDocs) {
        if (doc['is_deleted'] == true) {
          final clientId = doc['client_id'] as String? ?? doc['id'] as String?;
          if (clientId != null) {
            await syncDao.deleteWorkerByClientId(householdId, clientId);
          }
          continue;
        }

        final remote = FirestoreMappers.workerFromFirestore(doc);
        final local = await syncDao.getWorkerByClientId(
          householdId,
          remote.clientId,
        );

        if (local == null) {
          await syncDao.upsertWorkerFromRemote(remote);
          inserted++;
        } else if (local.syncStatus == SyncStatus.synced) {
          await syncDao.upsertWorkerFromRemote(remote);
          updated++;
        } else if (local.syncStatus == SyncStatus.pending) {
          final localEq =
              local.name == remote.name &&
              local.phone == remote.phone &&
              local.address == remote.address &&
              local.isActive == remote.isActive;
          if (localEq) {
            await syncDao.upsertWorkerFromRemote(remote);
            updated++;
          } else {
            await syncDao.markWorkerConflict(householdId, remote.clientId);
            await _writeSyncConflictAudit(
              householdId: householdId,
              entityType: 'Worker',
              entityId: local.id,
              localSnapshot: jsonEncode({
                'name': local.name,
                'phone': local.phone,
                'address': local.address,
                'isActive': local.isActive,
              }),
              remoteSnapshot: jsonEncode({
                'name': remote.name,
                'phone': remote.phone,
                'address': remote.address,
                'isActive': remote.isActive,
              }),
            );
            conflicts++;
          }
        }
      }

      // -----------------------------------------------------------------------
      // 2. WorkTypes — always full pull (no watermark) so FK parents are always
      //    present and canonically aligned before WorkEntries are processed.
      // -----------------------------------------------------------------------
      final workTypeDocs = await remoteClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'work_types',
        updatedAfter: null, // Always full pull for FK parents
      );
      for (final doc in workTypeDocs) {
        final remote = FirestoreMappers.workTypeFromFirestore(doc);
        final local = await syncDao.getWorkTypeByClientId(
          householdId,
          remote.clientId,
        );

        if (local == null) {
          await syncDao.upsertWorkTypeFromRemote(remote);
          inserted++;
        } else if (local.syncStatus == SyncStatus.synced) {
          await syncDao.upsertWorkTypeFromRemote(remote);
          updated++;
        } else if (local.syncStatus == SyncStatus.pending) {
          final contentEq =
              local.nameEn == remote.nameEn &&
              local.nameNe == remote.nameNe &&
              local.defaultRate.inPaisa == remote.defaultRate.inPaisa &&
              local.isActive == remote.isActive;
          if (contentEq) {
            await syncDao.upsertWorkTypeFromRemote(remote);
            updated++;
          } else {
            await syncDao.markWorkTypeConflict(householdId, remote.clientId);
            await _writeSyncConflictAudit(
              householdId: householdId,
              entityType: 'WorkType',
              entityId: local.id,
              localSnapshot: jsonEncode({
                'nameEn': local.nameEn,
                'defaultRatePaisa': local.defaultRate.inPaisa,
              }),
              remoteSnapshot: jsonEncode({
                'nameEn': remote.nameEn,
                'defaultRatePaisa': remote.defaultRate.inPaisa,
              }),
            );
            conflicts++;
          }
        }
      }

      // -----------------------------------------------------------------------
      // 3. WorkerRateOverrides
      // -----------------------------------------------------------------------
      final roDocs = await remoteClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'worker_rate_overrides',
        updatedAfter: lastSyncAt,
      );
      for (final doc in roDocs) {
        final remote = FirestoreMappers.rateOverrideFromFirestore(doc);
        final local = await syncDao.getRateOverrideByClientId(
          householdId,
          remote.clientId,
        );

        if (local == null) {
          await syncDao.upsertRateOverrideFromRemote(remote);
          inserted++;
        } else if (local.syncStatus == SyncStatus.synced) {
          await syncDao.upsertRateOverrideFromRemote(remote);
          updated++;
        } else if (local.syncStatus == SyncStatus.pending) {
          final contentEq =
              local.rate.inPaisa == remote.rate.inPaisa &&
              local.effectiveFrom == remote.effectiveFrom &&
              local.effectiveTo == remote.effectiveTo;
          if (contentEq) {
            await syncDao.upsertRateOverrideFromRemote(remote);
            updated++;
          } else {
            await syncDao.markRateOverrideConflict(
              householdId,
              remote.clientId,
            );
            await _writeSyncConflictAudit(
              householdId: householdId,
              entityType: 'WorkerRateOverride',
              entityId: local.id,
              localSnapshot: jsonEncode({'ratePaisa': local.rate.inPaisa}),
              remoteSnapshot: jsonEncode({'ratePaisa': remote.rate.inPaisa}),
            );
            conflicts++;
          }
        }
      }

      // -----------------------------------------------------------------------
      // 4. WorkEntries — highest financial sensitivity
      // -----------------------------------------------------------------------
      final workEntryDocs = await remoteClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'work_entries',
        updatedAfter: lastSyncAt,
      );
      for (final doc in workEntryDocs) {
        final remote = FirestoreMappers.workEntryFromFirestore(doc);
        final local = await syncDao.getWorkEntryByClientId(
          householdId,
          remote.clientId,
        );

        if (local == null) {
          await syncDao.upsertWorkEntryFromRemote(remote);
          inserted++;
        } else if (local.syncStatus == SyncStatus.synced) {
          // Safe to apply remote status updates (void/correct propagation)
          await syncDao.upsertWorkEntryFromRemote(remote);
          updated++;
        } else if (local.syncStatus == SyncStatus.pending) {
          final localKey = _workEntryContentKey(local);
          final remoteKey = _workEntryContentKey(remote);
          if (localKey == remoteKey) {
            // Same content → mark synced
            await syncDao.upsertWorkEntryFromRemote(remote);
            updated++;
          } else {
            // TRUE CONFLICT — flag local; write audit; DO NOT auto-resolve.
            await syncDao.markWorkEntryConflict(householdId, remote.clientId);
            await _writeSyncConflictAudit(
              householdId: householdId,
              entityType: 'WorkEntry',
              entityId: local.id,
              localSnapshot: localKey,
              remoteSnapshot: remoteKey,
            );
            conflicts++;
          }
        }
      }

      // -----------------------------------------------------------------------
      // 5. PaymentEntries
      // -----------------------------------------------------------------------
      final paymentDocs = await remoteClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'payment_entries',
        updatedAfter: lastSyncAt,
      );
      for (final doc in paymentDocs) {
        final remote = FirestoreMappers.paymentEntryFromFirestore(doc);
        final local = await syncDao.getPaymentEntryByClientId(
          householdId,
          remote.clientId,
        );

        if (local == null) {
          await syncDao.upsertPaymentEntryFromRemote(remote);
          inserted++;
        } else if (local.syncStatus == SyncStatus.synced) {
          await syncDao.upsertPaymentEntryFromRemote(remote);
          updated++;
        } else if (local.syncStatus == SyncStatus.pending) {
          final localKey = _paymentEntryContentKey(local);
          final remoteKey = _paymentEntryContentKey(remote);
          if (localKey == remoteKey) {
            await syncDao.upsertPaymentEntryFromRemote(remote);
            updated++;
          } else {
            await syncDao.markPaymentEntryConflict(
              householdId,
              remote.clientId,
            );
            await _writeSyncConflictAudit(
              householdId: householdId,
              entityType: 'PaymentEntry',
              entityId: local.id,
              localSnapshot: localKey,
              remoteSnapshot: remoteKey,
            );
            conflicts++;
          }
        }
      }

      // -----------------------------------------------------------------------
      // 6. AuditEvents (append-only; deduplicated by id)
      // -----------------------------------------------------------------------
      final auditDocs = await remoteClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'audit_events',
        updatedAfter: lastSyncAt,
      );
      for (final doc in auditDocs) {
        final remote = FirestoreMappers.auditEventFromFirestore(doc);
        await syncDao.upsertAuditEventFromRemote(remote);
      }

      // -----------------------------------------------------------------------
      // 7. Produce: Merchants (always full pull — FK parent for deliveries)
      // -----------------------------------------------------------------------
      final merchantDocs = await remoteClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'produce_merchants',
        updatedAfter: null, // Always full pull for FK parents
      );
      for (final doc in merchantDocs) {
        final remote = FirestoreMappers.produceMerchantFromFirestore(doc);
        final local = await syncDao.getProduceMerchantByClientId(
          householdId,
          remote.clientId,
        );
        if (local == null) {
          await syncDao.upsertProduceMerchantFromRemote(remote);
          inserted++;
        } else {
          await syncDao.upsertProduceMerchantFromRemote(remote);
          updated++;
        }
      }

      // -----------------------------------------------------------------------
      // 8. Produce: Deliveries
      // -----------------------------------------------------------------------
      final deliveryDocs = await remoteClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'produce_deliveries',
        updatedAfter: lastSyncAt,
      );
      for (final doc in deliveryDocs) {
        final remote = FirestoreMappers.produceDeliveryFromFirestore(doc);
        final local = await syncDao.getProduceDeliveryByClientId(
          householdId,
          remote.clientId,
        );
        if (local == null) {
          await syncDao.upsertProduceDeliveryFromRemote(remote);
          inserted++;
        } else {
          await syncDao.upsertProduceDeliveryFromRemote(remote);
          updated++;
        }
      }

      // -----------------------------------------------------------------------
      // 9. Produce: DeliveryItems
      // -----------------------------------------------------------------------
      final deliveryItemDocs = await remoteClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'produce_delivery_items',
        updatedAfter: lastSyncAt,
      );
      for (final doc in deliveryItemDocs) {
        final remote = FirestoreMappers.produceDeliveryItemFromFirestore(doc);
        final local = await syncDao.getProduceDeliveryItemByClientId(
          householdId,
          remote.clientId,
        );
        if (local == null) {
          await syncDao.upsertProduceDeliveryItemFromRemote(remote);
          inserted++;
        } else {
          await syncDao.upsertProduceDeliveryItemFromRemote(remote);
          updated++;
        }
      }

      // -----------------------------------------------------------------------
      // 10. Produce: Settlements
      // -----------------------------------------------------------------------
      final settlementDocs = await remoteClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'produce_settlements',
        updatedAfter: lastSyncAt,
      );
      for (final doc in settlementDocs) {
        final remote = FirestoreMappers.produceSettlementFromFirestore(doc);
        final local = await syncDao.getProduceSettlementByClientId(
          householdId,
          remote.clientId,
        );
        if (local == null) {
          await syncDao.upsertProduceSettlementFromRemote(remote);
          inserted++;
        } else {
          await syncDao.upsertProduceSettlementFromRemote(remote);
          updated++;
        }
      }

      // -----------------------------------------------------------------------
      // 11. Produce: PaymentInstallments
      // -----------------------------------------------------------------------
      final installmentDocs = await remoteClient.fetchSubcollection(
        householdId: householdId,
        subcollection: 'produce_payment_installments',
        updatedAfter: lastSyncAt,
      );
      for (final doc in installmentDocs) {
        final remote =
            FirestoreMappers.producePaymentInstallmentFromFirestore(doc);
        final local = await syncDao.getProducePaymentInstallmentByClientId(
          householdId,
          remote.clientId,
        );
        if (local == null) {
          await syncDao.upsertProducePaymentInstallmentFromRemote(remote);
          inserted++;
        } else {
          await syncDao.upsertProducePaymentInstallmentFromRemote(remote);
          updated++;
        }
      }

      // -----------------------------------------------------------------------
      // Update watermark on success
      // -----------------------------------------------------------------------
      final now = DateTime.now().toUtc();
      final pendingCount = await syncDao.getPendingCount(householdId);
      await syncDao.upsertSyncMetadata(
        householdId: householdId,
        deviceId: deviceId,
        lastSyncAt: now,
        lastSyncStatus: SyncEngineStatus.success,
        pendingCount: pendingCount,
        lastError: null,
      );

      return PullSyncResult(
        status: SyncEngineStatus.success,
        insertedCount: inserted,
        updatedCount: updated,
        conflictCount: conflicts,
      );
    } on FirebaseException catch (e) {
      SyncEngineStatus errorStatus = SyncEngineStatus.failed;
      String errorMessage = e.toString();

      if (e.code == 'resource-exhausted') {
        errorStatus = SyncEngineStatus.quotaExceeded;
        errorMessage =
            'Daily Firestore quota exceeded. Sync will resume tomorrow.';
      } else if (e.code == 'permission-denied') {
        errorStatus = SyncEngineStatus.failed;
        errorMessage = 'Pull access denied. Contact household owner.';
      }

      final pendingCount = await syncDao.getPendingCount(householdId);
      await syncDao.upsertSyncMetadata(
        householdId: householdId,
        deviceId: deviceId,
        lastSyncStatus: errorStatus,
        pendingCount: pendingCount,
        lastError: errorMessage,
      );

      return PullSyncResult(
        status: errorStatus,
        insertedCount: inserted,
        updatedCount: updated,
        conflictCount: conflicts,
        error: errorMessage,
      );
    } catch (e) {
      final pendingCount = await syncDao.getPendingCount(householdId);
      await syncDao.upsertSyncMetadata(
        householdId: householdId,
        deviceId: deviceId,
        lastSyncStatus: SyncEngineStatus.failed,
        pendingCount: pendingCount,
        lastError: e.toString(),
      );

      return PullSyncResult(
        status: SyncEngineStatus.failed,
        insertedCount: inserted,
        updatedCount: updated,
        conflictCount: conflicts,
        error: e.toString(),
      );
    }
  }

  /// Writes a SYNC_CONFLICT audit event to local SQLite.
  ///
  /// The event is appended; never auto-resolved. Owner must review.
  Future<void> _writeSyncConflictAudit({
    required String householdId,
    required String entityType,
    required String entityId,
    required String localSnapshot,
    required String remoteSnapshot,
  }) async {
    final audit = AuditEvent(
      id: _uuid.v4(),
      householdId: householdId,
      entityType: entityType,
      entityId: entityId,
      action: AuditAction.syncConflict,
      performedBy: 'sync-system',
      timestamp: DateTime.now().toUtc(),
      beforeSnapshot: localSnapshot,
      afterSnapshot: remoteSnapshot,
      syncStatus:
          SyncStatus.pending, // Will be pushed to Firestore on next push
    );
    await syncDao.db
        .into(syncDao.db.auditEvents)
        .insert(
          EntityMappers.auditEventToCompanion(audit),
          mode: InsertMode.insertOrIgnore,
        );
  }
}
