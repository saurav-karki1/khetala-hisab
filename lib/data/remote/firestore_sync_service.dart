import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:digital_khetala_hisab_kitab/core/services/device_id_service.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/sync_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_mappers.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/remote_sync_client.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_metadata.dart';
/// Result of a push synchronization cycle.
class PushSyncResult {
  final SyncEngineStatus status;
  final int pushedCount;
  final String? error;

  const PushSyncResult({
    required this.status,
    required this.pushedCount,
    this.error,
  });

  bool get isSuccess => status == SyncEngineStatus.success;
  bool get isQuotaExceeded => status == SyncEngineStatus.quotaExceeded;
}

class _PendingItem {
  final RemoteWriteOperation operation;
  final String table;
  final String id;

  const _PendingItem({
    required this.operation,
    required this.table,
    required this.id,
  });
}

/// Service orchestrating batched push synchronization from local SQLite to Firestore.
///
/// INVARIANTS:
/// - Pushes in strict dependency order:
///   1. Households
///   2. HouseholdUsers (Members)
///   3. Workers & WorkTypes
///   4. WorkerRateOverrides
///   5. WorkEntries & PaymentEntries
///   6. AuditEvents
/// - Commits in batches of at most 400 documents (under Firestore's 500 limit).
/// - Transitions local SQLite records to `sync_status = 'synced'` only after
///   successful batch confirmation.
/// - Uncommitted records remain `pending` for retry on network or quota errors.
/// - Document IDs use `client_id` (UUID), ensuring idempotent uploads.
class FirestoreSyncService {
  static const int maxBatchSize = 400;

  final SyncDao syncDao;
  final RemoteSyncClient remoteClient;
  final DeviceIdService deviceIdService;

  FirestoreSyncService({
    required this.syncDao,
    required this.remoteClient,
    required this.deviceIdService,
  });

  /// Pushes all local records marked `pending` for the given household to Firestore.
  Future<PushSyncResult> pushPendingRecords(String householdId) async {
    if (householdId.trim().isEmpty) {
      return const PushSyncResult(
        status: SyncEngineStatus.failed,
        pushedCount: 0,
        error: 'Household ID must not be empty',
      );
    }

    final deviceId = await deviceIdService.getDeviceId();

    // 1. Fetch pending records in dependency order
    final households = await syncDao.getPendingHouseholds(householdId);
    final users = await syncDao.getPendingHouseholdUsers(householdId);
    final workers = await syncDao.getPendingWorkers(householdId);
    final workTypes = await syncDao.getPendingWorkTypes(householdId);
    final rateOverrides = await syncDao.getPendingWorkerRateOverrides(
      householdId,
    );
    final workEntries = await syncDao.getPendingWorkEntries(householdId);
    final payments = await syncDao.getPendingPaymentEntries(householdId);
    final auditEvents = await syncDao.getPendingAuditEvents(householdId);
    // Produce records — in FK dependency order
    final merchants = await syncDao.getPendingProduceMerchants(householdId);
    final deliveries = await syncDao.getPendingProduceDeliveries(householdId);
    final deliveryItems =
        await syncDao.getPendingProduceDeliveryItems(householdId);
    final settlements = await syncDao.getPendingProduceSettlements(householdId);
    final paymentInstallments =
        await syncDao.getPendingProducePaymentInstallments(householdId);

    final List<_PendingItem> pendingItems = [];

    for (final h in households) {
      pendingItems.add(
        _PendingItem(
          operation: RemoteWriteOperation(
            path: 'households/${h.id}',
            data: FirestoreMappers.householdToFirestore(h),
          ),
          table: 'households',
          id: h.id,
        ),
      );
    }

    for (final u in users) {
      pendingItems.add(
        _PendingItem(
          operation: RemoteWriteOperation(
            path: 'households/$householdId/members/${u.authUid}',
            data: FirestoreMappers.householdUserToFirestore(u),
          ),
          table: 'householdUsers',
          id: u.id,
        ),
      );
    }

    for (final w in workers) {
      pendingItems.add(
        _PendingItem(
          operation: RemoteWriteOperation(
            path: 'households/$householdId/workers/${w.clientId}',
            data: FirestoreMappers.workerToFirestore(w),
          ),
          table: 'workers',
          id: w.id,
        ),
      );
    }

    for (final wt in workTypes) {
      pendingItems.add(
        _PendingItem(
          operation: RemoteWriteOperation(
            path: 'households/$householdId/work_types/${wt.clientId}',
            data: FirestoreMappers.workTypeToFirestore(wt),
          ),
          table: 'workTypes',
          id: wt.id,
        ),
      );
    }

    for (final ro in rateOverrides) {
      pendingItems.add(
        _PendingItem(
          operation: RemoteWriteOperation(
            path:
                'households/$householdId/worker_rate_overrides/${ro.clientId}',
            data: FirestoreMappers.rateOverrideToFirestore(ro),
          ),
          table: 'rateOverrides',
          id: ro.id,
        ),
      );
    }

    for (final we in workEntries) {
      pendingItems.add(
        _PendingItem(
          operation: RemoteWriteOperation(
            path: 'households/$householdId/work_entries/${we.clientId}',
            data: FirestoreMappers.workEntryToFirestore(we),
          ),
          table: 'workEntries',
          id: we.id,
        ),
      );
    }

    for (final pe in payments) {
      pendingItems.add(
        _PendingItem(
          operation: RemoteWriteOperation(
            path: 'households/$householdId/payment_entries/${pe.clientId}',
            data: FirestoreMappers.paymentEntryToFirestore(pe),
          ),
          table: 'paymentEntries',
          id: pe.id,
        ),
      );
    }

    for (final ae in auditEvents) {
      if (ae.action == AuditAction.deleteAction && ae.entityType == 'Worker') {
        pendingItems.add(
          _PendingItem(
            operation: RemoteWriteOperation(
              path: 'households/$householdId/workers/${ae.entityId}',
              data: {
                'id': ae.entityId,
                'client_id': ae.entityId,
                'household_id': householdId,
                'is_deleted': true,
                'is_active': false,
                'updated_at': Timestamp.fromDate(ae.timestamp),
                '_synced_at': FieldValue.serverTimestamp(),
              },
            ),
            table: 'worker_tombstone',
            id: ae.id,
          ),
        );
      }

      pendingItems.add(
        _PendingItem(
          operation: RemoteWriteOperation(
            path: 'households/$householdId/audit_events/${ae.id}',
            data: FirestoreMappers.auditEventToFirestore(ae),
          ),
          table: 'auditEvents',
          id: ae.id,
        ),
      );
    }

    for (final m in merchants) {
      pendingItems.add(
        _PendingItem(
          operation: RemoteWriteOperation(
            path: 'households/$householdId/produce_merchants/${m.clientId}',
            data: FirestoreMappers.produceMerchantToFirestore(m),
          ),
          table: 'produceMerchants',
          id: m.id,
        ),
      );
    }

    for (final d in deliveries) {
      pendingItems.add(
        _PendingItem(
          operation: RemoteWriteOperation(
            path: 'households/$householdId/produce_deliveries/${d.clientId}',
            data: FirestoreMappers.produceDeliveryToFirestore(d),
          ),
          table: 'produceDeliveries',
          id: d.id,
        ),
      );
    }

    for (final di in deliveryItems) {
      pendingItems.add(
        _PendingItem(
          operation: RemoteWriteOperation(
            path:
                'households/$householdId/produce_delivery_items/${di.clientId}',
            data: FirestoreMappers.produceDeliveryItemToFirestore(di),
          ),
          table: 'produceDeliveryItems',
          id: di.id,
        ),
      );
    }

    for (final s in settlements) {
      pendingItems.add(
        _PendingItem(
          operation: RemoteWriteOperation(
            path: 'households/$householdId/produce_settlements/${s.clientId}',
            data: FirestoreMappers.produceSettlementToFirestore(s),
          ),
          table: 'produceSettlements',
          id: s.id,
        ),
      );
    }

    for (final pi in paymentInstallments) {
      pendingItems.add(
        _PendingItem(
          operation: RemoteWriteOperation(
            path:
                'households/$householdId/produce_payment_installments/${pi.clientId}',
            data: FirestoreMappers.producePaymentInstallmentToFirestore(pi),
          ),
          table: 'producePaymentInstallments',
          id: pi.id,
        ),
      );
    }

    if (pendingItems.isEmpty) {
      await syncDao.upsertSyncMetadata(
        householdId: householdId,
        deviceId: deviceId,
        lastSyncStatus: SyncEngineStatus.success,
        pendingCount: 0,
        lastError: null,
      );
      return const PushSyncResult(
        status: SyncEngineStatus.success,
        pushedCount: 0,
      );
    }

    int totalPushed = 0;

    // 2. Commit in chunks of at most maxBatchSize (400)
    for (int i = 0; i < pendingItems.length; i += maxBatchSize) {
      final end = (i + maxBatchSize < pendingItems.length)
          ? i + maxBatchSize
          : pendingItems.length;
      final chunk = pendingItems.sublist(i, end);

      try {
        final operations = chunk.map((item) => item.operation).toList();
        await remoteClient.commitBatch(operations);

        // Batch committed successfully -> mark local SQLite records synced
        final hhIds = chunk
            .where((item) => item.table == 'households')
            .map((item) => item.id)
            .toList();
        final huIds = chunk
            .where((item) => item.table == 'householdUsers')
            .map((item) => item.id)
            .toList();
        final workerIds = chunk
            .where((item) => item.table == 'workers')
            .map((item) => item.id)
            .toList();
        final wtIds = chunk
            .where((item) => item.table == 'workTypes')
            .map((item) => item.id)
            .toList();
        final roIds = chunk
            .where((item) => item.table == 'rateOverrides')
            .map((item) => item.id)
            .toList();
        final weIds = chunk
            .where((item) => item.table == 'workEntries')
            .map((item) => item.id)
            .toList();
        final peIds = chunk
            .where((item) => item.table == 'paymentEntries')
            .map((item) => item.id)
            .toList();
        final aeIds = chunk
            .where((item) => item.table == 'auditEvents')
            .map((item) => item.id)
            .toList();
        final pmIds = chunk
            .where((item) => item.table == 'produceMerchants')
            .map((item) => item.id)
            .toList();
        final pdIds = chunk
            .where((item) => item.table == 'produceDeliveries')
            .map((item) => item.id)
            .toList();
        final pdiIds = chunk
            .where((item) => item.table == 'produceDeliveryItems')
            .map((item) => item.id)
            .toList();
        final psIds = chunk
            .where((item) => item.table == 'produceSettlements')
            .map((item) => item.id)
            .toList();
        final ppiIds = chunk
            .where((item) => item.table == 'producePaymentInstallments')
            .map((item) => item.id)
            .toList();

        await syncDao.markRecordsSynced(
          householdId: householdId,
          householdIds: hhIds,
          householdUserIds: huIds,
          workerIds: workerIds,
          workTypeIds: wtIds,
          rateOverrideIds: roIds,
          workEntryIds: weIds,
          paymentEntryIds: peIds,
          auditEventIds: aeIds,
          produceMerchantIds: pmIds,
          produceDeliveryIds: pdIds,
          produceDeliveryItemIds: pdiIds,
          produceSettlementIds: psIds,
          producePaymentInstallmentIds: ppiIds,
        );

        totalPushed += chunk.length;
      } catch (e) {
        SyncEngineStatus errorStatus = SyncEngineStatus.failed;
        String errorMessage = e.toString();

        if (e is FirebaseException) {
          if (e.code == 'resource-exhausted') {
            errorStatus = SyncEngineStatus.quotaExceeded;
            errorMessage =
                'Daily Firestore quota exceeded. Sync will resume tomorrow.';
          } else if (e.code == 'permission-denied') {
            errorStatus = SyncEngineStatus.failed;
            errorMessage = 'Sync access denied. Contact household owner.';
          }
        }

        final remainingPending = await syncDao.getPendingCount(householdId);

        await syncDao.upsertSyncMetadata(
          householdId: householdId,
          deviceId: deviceId,
          lastSyncStatus: errorStatus,
          pendingCount: remainingPending,
          lastError: errorMessage,
        );

        return PushSyncResult(
          status: errorStatus,
          pushedCount: totalPushed,
          error: errorMessage,
        );
      }
    }

    // 3. All chunks pushed successfully
    final now = DateTime.now().toUtc();
    final remainingPending = await syncDao.getPendingCount(householdId);

    await syncDao.upsertSyncMetadata(
      householdId: householdId,
      deviceId: deviceId,
      lastSyncAt: now,
      lastSyncStatus: SyncEngineStatus.success,
      pendingCount: remainingPending,
      lastError: null,
    );

    // Also persist remote sync metadata record
    try {
      final syncMeta = await syncDao.getSyncMetadata(householdId, deviceId);
      if (syncMeta != null) {
        await remoteClient.commitBatch([
          RemoteWriteOperation(
            path: 'households/$householdId/sync_metadata/$deviceId',
            data: FirestoreMappers.syncMetadataToFirestore(syncMeta),
          ),
        ]);
      }
    } catch (_) {
      // Remote metadata write is non-fatal if core records succeeded
    }

    return PushSyncResult(
      status: SyncEngineStatus.success,
      pushedCount: totalPushed,
    );
  }
}
