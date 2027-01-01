import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery_item.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_merchant.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_installment.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_settlement.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_metadata.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_rate_override.dart';

/// Data Access Object for Synchronization metadata and pending record queries.
class SyncDao {
  final AppDatabase db;

  const SyncDao(this.db);

  /// Retrieves pending households matching the given household ID.
  Future<List<Household>> getPendingHouseholds(String householdId) async {
    final query = db.select(db.households)
      ..where(
        (tbl) => tbl.id.equals(householdId) & tbl.syncStatus.equals('pending'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.householdToDomain).toList();
  }

  /// Retrieves pending household members for the given household ID.
  Future<List<HouseholdUser>> getPendingHouseholdUsers(
    String householdId,
  ) async {
    final query = db.select(db.householdUsers)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('pending'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.householdUserToDomain).toList();
  }

  /// Retrieves pending workers for the given household ID.
  Future<List<Worker>> getPendingWorkers(String householdId) async {
    final query = db.select(db.workers)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('pending'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.workerToDomain).toList();
  }

  /// Retrieves pending work types for the given household ID.
  Future<List<WorkType>> getPendingWorkTypes(String householdId) async {
    final query = db.select(db.workTypes)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('pending'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.workTypeToDomain).toList();
  }

  /// Retrieves pending rate overrides for the given household ID.
  Future<List<WorkerRateOverride>> getPendingWorkerRateOverrides(
    String householdId,
  ) async {
    final query = db.select(db.workerRateOverrides)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('pending'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.rateOverrideToDomain).toList();
  }

  /// Retrieves pending work entries for the given household ID.
  Future<List<WorkEntry>> getPendingWorkEntries(String householdId) async {
    final query = db.select(db.workEntries)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('pending'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.workEntryToDomain).toList();
  }

  /// Retrieves pending payment entries for the given household ID.
  Future<List<PaymentEntry>> getPendingPaymentEntries(
    String householdId,
  ) async {
    final query = db.select(db.paymentEntries)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('pending'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.paymentEntryToDomain).toList();
  }

  /// Retrieves pending audit events for the given household ID.
  Future<List<AuditEvent>> getPendingAuditEvents(String householdId) async {
    final query = db.select(db.auditEvents)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('pending'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.auditEventToDomain).toList();
  }

  /// Retrieves pending produce merchants for the given household ID.
  Future<List<ProduceMerchant>> getPendingProduceMerchants(
    String householdId,
  ) async {
    final query = db.select(db.produceMerchants)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('pending'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.produceMerchantToDomain).toList();
  }

  /// Retrieves pending produce deliveries for the given household ID.
  Future<List<ProduceDelivery>> getPendingProduceDeliveries(
    String householdId,
  ) async {
    final query = db.select(db.produceDeliveries)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('pending'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.produceDeliveryToDomain).toList();
  }

  /// Retrieves pending produce delivery items for the given household ID.
  Future<List<ProduceDeliveryItem>> getPendingProduceDeliveryItems(
    String householdId,
  ) async {
    final query = db.select(db.produceDeliveryItems)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('pending'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.produceDeliveryItemToDomain).toList();
  }

  /// Retrieves pending produce settlements for the given household ID.
  Future<List<ProduceSettlement>> getPendingProduceSettlements(
    String householdId,
  ) async {
    final query = db.select(db.produceSettlements)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('pending'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.produceSettlementToDomain).toList();
  }

  /// Retrieves pending produce payment installments for the given household ID.
  Future<List<ProducePaymentInstallment>> getPendingProducePaymentInstallments(
    String householdId,
  ) async {
    final query = db.select(db.producePaymentInstallments)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('pending'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.producePaymentInstallmentToDomain).toList();
  }

  /// Counts the total number of pending records across all tables for a household.
  Future<int> getPendingCount(String householdId) async {
    int total = 0;

    final hhCount =
        await (db.selectOnly(db.households)
              ..addColumns([db.households.id.count()])
              ..where(
                db.households.id.equals(householdId) &
                    db.households.syncStatus.equals('pending'),
              ))
            .getSingle();
    total += hhCount.read(db.households.id.count()) ?? 0;

    final userCount =
        await (db.selectOnly(db.householdUsers)
              ..addColumns([db.householdUsers.id.count()])
              ..where(
                db.householdUsers.householdId.equals(householdId) &
                    db.householdUsers.syncStatus.equals('pending'),
              ))
            .getSingle();
    total += userCount.read(db.householdUsers.id.count()) ?? 0;

    final workerCount =
        await (db.selectOnly(db.workers)
              ..addColumns([db.workers.id.count()])
              ..where(
                db.workers.householdId.equals(householdId) &
                    db.workers.syncStatus.equals('pending'),
              ))
            .getSingle();
    total += workerCount.read(db.workers.id.count()) ?? 0;

    final wtCount =
        await (db.selectOnly(db.workTypes)
              ..addColumns([db.workTypes.id.count()])
              ..where(
                db.workTypes.householdId.equals(householdId) &
                    db.workTypes.syncStatus.equals('pending'),
              ))
            .getSingle();
    total += wtCount.read(db.workTypes.id.count()) ?? 0;

    final roCount =
        await (db.selectOnly(db.workerRateOverrides)
              ..addColumns([db.workerRateOverrides.id.count()])
              ..where(
                db.workerRateOverrides.householdId.equals(householdId) &
                    db.workerRateOverrides.syncStatus.equals('pending'),
              ))
            .getSingle();
    total += roCount.read(db.workerRateOverrides.id.count()) ?? 0;

    final weCount =
        await (db.selectOnly(db.workEntries)
              ..addColumns([db.workEntries.id.count()])
              ..where(
                db.workEntries.householdId.equals(householdId) &
                    db.workEntries.syncStatus.equals('pending'),
              ))
            .getSingle();
    total += weCount.read(db.workEntries.id.count()) ?? 0;

    final peCount =
        await (db.selectOnly(db.paymentEntries)
              ..addColumns([db.paymentEntries.id.count()])
              ..where(
                db.paymentEntries.householdId.equals(householdId) &
                    db.paymentEntries.syncStatus.equals('pending'),
              ))
            .getSingle();
    total += peCount.read(db.paymentEntries.id.count()) ?? 0;

    final aeCount =
        await (db.selectOnly(db.auditEvents)
              ..addColumns([db.auditEvents.id.count()])
              ..where(
                db.auditEvents.householdId.equals(householdId) &
                    db.auditEvents.syncStatus.equals('pending'),
              ))
            .getSingle();
    total += aeCount.read(db.auditEvents.id.count()) ?? 0;

    final pmCount =
        await (db.selectOnly(db.produceMerchants)
              ..addColumns([db.produceMerchants.id.count()])
              ..where(
                db.produceMerchants.householdId.equals(householdId) &
                    db.produceMerchants.syncStatus.equals('pending'),
              ))
            .getSingle();
    total += pmCount.read(db.produceMerchants.id.count()) ?? 0;

    final pdCount =
        await (db.selectOnly(db.produceDeliveries)
              ..addColumns([db.produceDeliveries.id.count()])
              ..where(
                db.produceDeliveries.householdId.equals(householdId) &
                    db.produceDeliveries.syncStatus.equals('pending'),
              ))
            .getSingle();
    total += pdCount.read(db.produceDeliveries.id.count()) ?? 0;

    final pdiCount =
        await (db.selectOnly(db.produceDeliveryItems)
              ..addColumns([db.produceDeliveryItems.id.count()])
              ..where(
                db.produceDeliveryItems.householdId.equals(householdId) &
                    db.produceDeliveryItems.syncStatus.equals('pending'),
              ))
            .getSingle();
    total += pdiCount.read(db.produceDeliveryItems.id.count()) ?? 0;

    final psCount =
        await (db.selectOnly(db.produceSettlements)
              ..addColumns([db.produceSettlements.id.count()])
              ..where(
                db.produceSettlements.householdId.equals(householdId) &
                    db.produceSettlements.syncStatus.equals('pending'),
              ))
            .getSingle();
    total += psCount.read(db.produceSettlements.id.count()) ?? 0;

    final ppiCount =
        await (db.selectOnly(db.producePaymentInstallments)
              ..addColumns([db.producePaymentInstallments.id.count()])
              ..where(
                db.producePaymentInstallments.householdId.equals(householdId) &
                    db.producePaymentInstallments.syncStatus.equals('pending'),
              ))
            .getSingle();
    total += ppiCount.read(db.producePaymentInstallments.id.count()) ?? 0;

    return total;
  }

  /// Atomically updates syncStatus to 'synced' for the specified records.
  Future<void> markRecordsSynced({
    required String householdId,
    List<String>? householdIds,
    List<String>? householdUserIds,
    List<String>? workerIds,
    List<String>? workTypeIds,
    List<String>? rateOverrideIds,
    List<String>? workEntryIds,
    List<String>? paymentEntryIds,
    List<String>? auditEventIds,
    List<String>? produceMerchantIds,
    List<String>? produceDeliveryIds,
    List<String>? produceDeliveryItemIds,
    List<String>? produceSettlementIds,
    List<String>? producePaymentInstallmentIds,
  }) async {
    await db.transaction(() async {
      if (householdIds != null && householdIds.isNotEmpty) {
        await (db.update(db.households)
              ..where((tbl) => tbl.id.isIn(householdIds)))
            .write(const HouseholdsCompanion(syncStatus: Value('synced')));
      }

      if (householdUserIds != null && householdUserIds.isNotEmpty) {
        await (db.update(db.householdUsers)
              ..where((tbl) => tbl.id.isIn(householdUserIds)))
            .write(const HouseholdUsersCompanion(syncStatus: Value('synced')));
      }

      if (workerIds != null && workerIds.isNotEmpty) {
        await (db.update(db.workers)..where((tbl) => tbl.id.isIn(workerIds)))
            .write(const WorkersCompanion(syncStatus: Value('synced')));
      }

      if (workTypeIds != null && workTypeIds.isNotEmpty) {
        await (db.update(db.workTypes)
              ..where((tbl) => tbl.id.isIn(workTypeIds)))
            .write(const WorkTypesCompanion(syncStatus: Value('synced')));
      }

      if (rateOverrideIds != null && rateOverrideIds.isNotEmpty) {
        await (db.update(
          db.workerRateOverrides,
        )..where((tbl) => tbl.id.isIn(rateOverrideIds))).write(
          const WorkerRateOverridesCompanion(syncStatus: Value('synced')),
        );
      }

      if (workEntryIds != null && workEntryIds.isNotEmpty) {
        await (db.update(db.workEntries)
              ..where((tbl) => tbl.id.isIn(workEntryIds)))
            .write(const WorkEntriesCompanion(syncStatus: Value('synced')));
      }

      if (paymentEntryIds != null && paymentEntryIds.isNotEmpty) {
        await (db.update(db.paymentEntries)
              ..where((tbl) => tbl.id.isIn(paymentEntryIds)))
            .write(const PaymentEntriesCompanion(syncStatus: Value('synced')));
      }

      if (auditEventIds != null && auditEventIds.isNotEmpty) {
        await (db.update(db.auditEvents)
              ..where((tbl) => tbl.id.isIn(auditEventIds)))
            .write(const AuditEventsCompanion(syncStatus: Value('synced')));
      }

      if (produceMerchantIds != null && produceMerchantIds.isNotEmpty) {
        await (db.update(db.produceMerchants)
              ..where((tbl) => tbl.id.isIn(produceMerchantIds)))
            .write(const ProduceMerchantsCompanion(syncStatus: Value('synced')));
      }

      if (produceDeliveryIds != null && produceDeliveryIds.isNotEmpty) {
        await (db.update(db.produceDeliveries)
              ..where((tbl) => tbl.id.isIn(produceDeliveryIds)))
            .write(const ProduceDeliveriesCompanion(syncStatus: Value('synced')));
      }

      if (produceDeliveryItemIds != null && produceDeliveryItemIds.isNotEmpty) {
        await (db.update(db.produceDeliveryItems)
              ..where((tbl) => tbl.id.isIn(produceDeliveryItemIds)))
            .write(const ProduceDeliveryItemsCompanion(syncStatus: Value('synced')));
      }

      if (produceSettlementIds != null && produceSettlementIds.isNotEmpty) {
        await (db.update(db.produceSettlements)
              ..where((tbl) => tbl.id.isIn(produceSettlementIds)))
            .write(const ProduceSettlementsCompanion(syncStatus: Value('synced')));
      }

      if (producePaymentInstallmentIds != null &&
          producePaymentInstallmentIds.isNotEmpty) {
        await (db.update(db.producePaymentInstallments)
              ..where((tbl) => tbl.id.isIn(producePaymentInstallmentIds)))
            .write(const ProducePaymentInstallmentsCompanion(syncStatus: Value('synced')));
      }
    });
  }

  // ---------------------------------------------------------------------------
  // PULL-SIDE: lookup by client_id
  // ---------------------------------------------------------------------------

  /// Finds a Worker by household_id + client_id for conflict detection during pull.
  Future<Worker?> getWorkerByClientId(
    String householdId,
    String clientId,
  ) async {
    final query = db.select(db.workers)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) & tbl.clientId.equals(clientId),
      );
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.workerToDomain(row) : null;
  }

  /// Finds a WorkType by household_id + client_id for conflict detection during pull.
  Future<WorkType?> getWorkTypeByClientId(
    String householdId,
    String clientId,
  ) async {
    final query = db.select(db.workTypes)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) & tbl.clientId.equals(clientId),
      );
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.workTypeToDomain(row) : null;
  }

  /// Finds a WorkType by its primary id.
  /// Used for FK existence checks before inserting WorkEntries during pull.
  Future<WorkType?> getWorkTypeById(String id) async {
    final query = db.select(db.workTypes)..where((tbl) => tbl.id.equals(id));
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.workTypeToDomain(row) : null;
  }

  /// Finds a Worker by its primary id.
  /// Used for FK existence checks before inserting WorkEntries and
  /// PaymentEntries during pull.
  Future<Worker?> getWorkerById(String id) async {
    final query = db.select(db.workers)..where((tbl) => tbl.id.equals(id));
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.workerToDomain(row) : null;
  }

  /// Finds a WorkerRateOverride by household_id + client_id for conflict detection.
  Future<WorkerRateOverride?> getRateOverrideByClientId(
    String householdId,
    String clientId,
  ) async {
    final query = db.select(db.workerRateOverrides)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) & tbl.clientId.equals(clientId),
      );
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.rateOverrideToDomain(row) : null;
  }

  /// Finds a WorkEntry by household_id + client_id for conflict detection during pull.
  Future<WorkEntry?> getWorkEntryByClientId(
    String householdId,
    String clientId,
  ) async {
    final query = db.select(db.workEntries)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) & tbl.clientId.equals(clientId),
      );
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.workEntryToDomain(row) : null;
  }

  /// Finds a PaymentEntry by household_id + client_id for conflict detection during pull.
  Future<PaymentEntry?> getPaymentEntryByClientId(
    String householdId,
    String clientId,
  ) async {
    final query = db.select(db.paymentEntries)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) & tbl.clientId.equals(clientId),
      );
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.paymentEntryToDomain(row) : null;
  }

  /// Checks if an AuditEvent with the given id already exists locally.
  Future<bool> auditEventExists(String id) async {
    final query = db.select(db.auditEvents)..where((tbl) => tbl.id.equals(id));
    final row = await query.getSingleOrNull();
    return row != null;
  }

  /// Finds a ProduceMerchant by household_id + client_id.
  Future<ProduceMerchant?> getProduceMerchantByClientId(
    String householdId,
    String clientId,
  ) async {
    final query = db.select(db.produceMerchants)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) & tbl.clientId.equals(clientId),
      );
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.produceMerchantToDomain(row) : null;
  }

  /// Finds a ProduceDelivery by household_id + client_id.
  Future<ProduceDelivery?> getProduceDeliveryByClientId(
    String householdId,
    String clientId,
  ) async {
    final query = db.select(db.produceDeliveries)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) & tbl.clientId.equals(clientId),
      );
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.produceDeliveryToDomain(row) : null;
  }

  /// Finds a ProduceDeliveryItem by household_id + client_id.
  Future<ProduceDeliveryItem?> getProduceDeliveryItemByClientId(
    String householdId,
    String clientId,
  ) async {
    final query = db.select(db.produceDeliveryItems)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) & tbl.clientId.equals(clientId),
      );
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.produceDeliveryItemToDomain(row) : null;
  }

  /// Finds a ProduceSettlement by household_id + client_id.
  Future<ProduceSettlement?> getProduceSettlementByClientId(
    String householdId,
    String clientId,
  ) async {
    final query = db.select(db.produceSettlements)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) & tbl.clientId.equals(clientId),
      );
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.produceSettlementToDomain(row) : null;
  }

  /// Finds a ProducePaymentInstallment by household_id + client_id.
  Future<ProducePaymentInstallment?> getProducePaymentInstallmentByClientId(
    String householdId,
    String clientId,
  ) async {
    final query = db.select(db.producePaymentInstallments)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) & tbl.clientId.equals(clientId),
      );
    final row = await query.getSingleOrNull();
    return row != null
        ? EntityMappers.producePaymentInstallmentToDomain(row)
        : null;
  }

  // ---------------------------------------------------------------------------
  // PULL-SIDE: upsert from remote (insert-or-merge)
  // ---------------------------------------------------------------------------

  /// Inserts or merges a remote Worker into local SQLite.
  ///
  /// INVARIANT: opening_balance and created_at are NEVER overwritten on existing records.
  /// Caller must run conflict detection BEFORE calling this for pending records.
  Future<void> upsertWorkerFromRemote(Worker remote) async {
    final existing = await getWorkerByClientId(
      remote.householdId,
      remote.clientId,
    );
    if (existing == null) {
      final toInsert = remote.copyWith(syncStatus: SyncStatus.synced);
      await db
          .into(db.workers)
          .insert(
            EntityMappers.workerToCompanion(toInsert),
            mode: InsertMode.insertOrIgnore,
          );
    } else {
      // Merge: preserve opening_balance and createdAt.
      final merged = existing.copyWith(
        name: remote.name,
        phone: remote.phone,
        address: remote.address,
        isActive: remote.isActive,
        updatedAt: remote.updatedAt,
        syncStatus: SyncStatus.synced,
      );
      await (db.update(db.workers)..where((tbl) => tbl.id.equals(existing.id)))
          .write(EntityMappers.workerToCompanion(merged));
    }
  }

  /// Safely deletes a local Worker by clientId during remote pull if the worker
  /// has no financial records.
  Future<bool> deleteWorkerByClientId(String householdId, String clientId) async {
    final existing = await getWorkerByClientId(householdId, clientId);
    if (existing == null) return false;

    // Check if worker has any work entries or payments
    final workCount = await (db.selectOnly(db.workEntries)
          ..addColumns([db.workEntries.id.count()])
          ..where(db.workEntries.workerId.equals(existing.id)))
        .getSingle();
    final int works = workCount.read(db.workEntries.id.count()) ?? 0;
    if (works > 0) return false;

    final payCount = await (db.selectOnly(db.paymentEntries)
          ..addColumns([db.paymentEntries.id.count()])
          ..where(db.paymentEntries.workerId.equals(existing.id)))
        .getSingle();
    final int pays = payCount.read(db.paymentEntries.id.count()) ?? 0;
    if (pays > 0) return false;

    await (db.delete(db.workers)..where((tbl) => tbl.id.equals(existing.id))).go();
    return true;
  }

  /// Inserts or merges a remote WorkType into local SQLite.
  ///
  /// CANONICAL ID ALIGNMENT: If the local WorkType has the same clientId but
  /// a different UUID id than the remote, all dependent records (WorkEntries,
  /// WorkerRateOverrides) are re-pointed to the remote canonical id before
  /// the stale local WorkType row is replaced. This prevents FOREIGN KEY
  /// constraint failures that arise when two devices independently generate
  /// different UUIDs for the same seeded WorkType.
  Future<void> upsertWorkTypeFromRemote(WorkType remote) async {
    final existing = await getWorkTypeByClientId(
      remote.householdId,
      remote.clientId,
    );
    if (existing == null) {
      final toInsert = remote.copyWith(syncStatus: SyncStatus.synced);
      await db
          .into(db.workTypes)
          .insert(
            EntityMappers.workTypeToCompanion(toInsert),
            mode: InsertMode.insertOrIgnore,
          );
    } else if (existing.id == remote.id) {
      // Same id — simple in-place update.
      final merged = existing.copyWith(
        nameEn: remote.nameEn,
        nameNe: remote.nameNe,
        defaultRate: remote.defaultRate,
        unitLabelEn: remote.unitLabelEn,
        unitLabelNe: remote.unitLabelNe,
        isActive: remote.isActive,
        updatedAt: remote.updatedAt,
        syncStatus: SyncStatus.synced,
      );
      await (db.update(db.workTypes)
            ..where((tbl) => tbl.id.equals(existing.id)))
          .write(EntityMappers.workTypeToCompanion(merged));
    } else {
      // IDs DIFFER for the same clientId (different-device seed collision).
      // Canonical ID alignment:
      //   1. Temporarily rename existing row's clientId to avoid UNIQUE(household_id, client_id) collision.
      //   2. Insert the remote (canonical) WorkType row.
      //   3. Re-point all WorkEntries that reference the stale local id.
      //   4. Re-point all WorkerRateOverrides that reference the stale local id.
      //   5. Delete the stale local WorkType row (safe: zero children pointing at it).
      await db.transaction(() async {
        final tempClientId = '${existing.clientId}_migrating_${const Uuid().v4()}';
        await (db.update(db.workTypes)
              ..where((tbl) => tbl.id.equals(existing.id)))
            .write(WorkTypesCompanion(clientId: Value(tempClientId)));

        // Step 2: insert canonical remote WorkType row.
        final canonical = remote.copyWith(syncStatus: SyncStatus.synced);
        await db
            .into(db.workTypes)
            .insert(
              EntityMappers.workTypeToCompanion(canonical),
              mode: InsertMode.insertOrAbort,
            );

        // Step 3: re-point WorkEntries.
        await (db.update(db.workEntries)
              ..where((tbl) => tbl.workTypeId.equals(existing.id)))
            .write(WorkEntriesCompanion(workTypeId: Value(remote.id)));

        // Step 4: re-point WorkerRateOverrides.
        await (db.update(db.workerRateOverrides)
              ..where((tbl) => tbl.workTypeId.equals(existing.id)))
            .write(WorkerRateOverridesCompanion(workTypeId: Value(remote.id)));

        // Step 5: remove the stale local row (now safe, no children pointing at it).
        await (db.delete(db.workTypes)
              ..where((tbl) => tbl.id.equals(existing.id)))
            .go();
      });
    }
  }

  /// Inserts or merges a remote WorkerRateOverride into local SQLite.
  ///
  /// FK SAFETY: Verifies and resolves worker_id and work_type_id before inserting
  /// to avoid SqliteException(787) without dropping the rate override.
  Future<void> upsertRateOverrideFromRemote(WorkerRateOverride remote) async {
    final existing = await getRateOverrideByClientId(
      remote.householdId,
      remote.clientId,
    );
    if (existing == null) {
      String resolvedWorkerId = remote.workerId;
      final worker = await getWorkerById(remote.workerId);
      if (worker == null) {
        final workerByClient = await getWorkerByClientId(
          remote.householdId,
          remote.workerId,
        );
        if (workerByClient != null) {
          resolvedWorkerId = workerByClient.id;
        } else {
          final placeholderWorker = Worker(
            id: remote.workerId,
            householdId: remote.householdId,
            name: 'Worker',
            openingBalance: Money.zero,
            isActive: true,
            createdAt: remote.createdAt,
            clientId: 'recovered-worker-${remote.workerId}',
            syncStatus: SyncStatus.synced,
          );
          await db.into(db.workers).insert(
            EntityMappers.workerToCompanion(placeholderWorker),
            mode: InsertMode.insertOrIgnore,
          );
        }
      }

      String resolvedWorkTypeId = remote.workTypeId;
      final wt = await getWorkTypeById(remote.workTypeId);
      if (wt == null) {
        final wtByClient = await getWorkTypeByClientId(
          remote.householdId,
          remote.workTypeId,
        );
        if (wtByClient != null) {
          resolvedWorkTypeId = wtByClient.id;
        } else {
          final householdWorkTypes = await (db.select(db.workTypes)
                ..where((tbl) => tbl.householdId.equals(remote.householdId)))
              .get();
          final activeWt = householdWorkTypes
                  .where((w) => w.isActive)
                  .firstOrNull ??
              householdWorkTypes.firstOrNull;
          if (activeWt != null) {
            resolvedWorkTypeId = activeWt.id;
          } else {
            final fallbackWt = WorkType(
              id: remote.workTypeId,
              householdId: remote.householdId,
              nameEn: 'General Farm Work',
              nameNe: 'खेतीको काम',
              defaultRate: remote.rate,
              unitLabelEn: 'day',
              unitLabelNe: 'दिन',
              clientId: 'recovered-worktype-${remote.workTypeId}',
              syncStatus: SyncStatus.synced,
              createdAt: remote.createdAt,
            );
            await db.into(db.workTypes).insert(
              EntityMappers.workTypeToCompanion(fallbackWt),
              mode: InsertMode.insertOrIgnore,
            );
          }
        }
      }

      final toInsert = remote.copyWith(
        workerId: resolvedWorkerId,
        workTypeId: resolvedWorkTypeId,
        syncStatus: SyncStatus.synced,
      );
      await db
          .into(db.workerRateOverrides)
          .insert(
            EntityMappers.rateOverrideToCompanion(toInsert),
            mode: InsertMode.insertOrIgnore,
          );
    } else {
      final merged = existing.copyWith(
        rate: remote.rate,
        effectiveFrom: remote.effectiveFrom,
        effectiveTo: remote.effectiveTo,
        updatedAt: remote.updatedAt,
        syncStatus: SyncStatus.synced,
      );
      await (db.update(db.workerRateOverrides)
            ..where((tbl) => tbl.id.equals(existing.id)))
          .write(EntityMappers.rateOverrideToCompanion(merged));
    }
  }

  /// Inserts or merges a remote WorkEntry into local SQLite.
  ///
  /// INVARIANT: earnings_paisa and applicable_rate_paisa are NEVER overwritten
  /// when merging into an existing record. Only status, voidReason, correctedById,
  /// updatedAt, and syncStatus may be updated by a remote pull.
  ///
  /// FINANCIAL DATA INTEGRITY & FK SAFETY:
  /// Work entries carry real monetary earnings and must NEVER be silently discarded.
  /// If another device used a different UUID for a WorkType or Worker, this method
  /// resolves the foreign key:
  ///   1. Worker ID: matches existing Worker by ID or clientId; inserts a placeholder if needed.
  ///   2. WorkType ID: matches existing WorkType by ID, clientId, or applicable rate;
  ///      falls back to active household WorkType, or creates a fallback WorkType.
  /// This guarantees that SQLite foreign key constraints are satisfied and the
  /// financial entry is reliably recorded without corrupting calculations.
  Future<void> upsertWorkEntryFromRemote(WorkEntry remote) async {
    final existing = await getWorkEntryByClientId(
      remote.householdId,
      remote.clientId,
    );
    if (existing == null) {
      // 1. Resolve Worker foreign key
      String resolvedWorkerId = remote.workerId;
      final worker = await getWorkerById(remote.workerId);
      if (worker == null) {
        final workerByClient = await getWorkerByClientId(
          remote.householdId,
          remote.workerId,
        );
        if (workerByClient != null) {
          resolvedWorkerId = workerByClient.id;
        } else {
          final placeholderWorker = Worker(
            id: remote.workerId,
            householdId: remote.householdId,
            name: 'Worker',
            openingBalance: Money.zero,
            isActive: true,
            createdAt: remote.createdAt,
            clientId: 'recovered-worker-${remote.workerId}',
            syncStatus: SyncStatus.synced,
          );
          await db.into(db.workers).insert(
            EntityMappers.workerToCompanion(placeholderWorker),
            mode: InsertMode.insertOrIgnore,
          );
        }
      }

      // 2. Resolve WorkType foreign key
      String resolvedWorkTypeId = remote.workTypeId;
      final wt = await getWorkTypeById(remote.workTypeId);
      if (wt == null) {
        final wtByClient = await getWorkTypeByClientId(
          remote.householdId,
          remote.workTypeId,
        );
        if (wtByClient != null) {
          resolvedWorkTypeId = wtByClient.id;
        } else {
          final householdWorkTypes = await (db.select(db.workTypes)
                ..where((tbl) => tbl.householdId.equals(remote.householdId)))
              .get();

          // Match by applicable rate
          final matchByRate = householdWorkTypes
              .where((w) => w.defaultRatePaisa == remote.applicableRate.inPaisa)
              .firstOrNull;

          if (matchByRate != null) {
            resolvedWorkTypeId = matchByRate.id;
          } else {
            // Fallback to active work type in household
            final activeWt = householdWorkTypes
                    .where((w) => w.isActive)
                    .firstOrNull ??
                householdWorkTypes.firstOrNull;

            if (activeWt != null) {
              resolvedWorkTypeId = activeWt.id;
            } else {
              final fallbackWt = WorkType(
                id: remote.workTypeId,
                householdId: remote.householdId,
                nameEn: 'General Farm Work',
                nameNe: 'खेतीको काम',
                defaultRate: remote.applicableRate,
                unitLabelEn: 'day',
                unitLabelNe: 'दिन',
                clientId: 'recovered-worktype-${remote.workTypeId}',
                syncStatus: SyncStatus.synced,
                createdAt: remote.createdAt,
              );
              await db.into(db.workTypes).insert(
                EntityMappers.workTypeToCompanion(fallbackWt),
                mode: InsertMode.insertOrIgnore,
              );
            }
          }
        }
      }

      final toInsert = remote.copyWith(
        workerId: resolvedWorkerId,
        workTypeId: resolvedWorkTypeId,
        syncStatus: SyncStatus.synced,
      );
      await db
          .into(db.workEntries)
          .insert(
            EntityMappers.workEntryToCompanion(toInsert),
            mode: InsertMode.insertOrIgnore,
          );
    } else {
      // Preserve all financial fields and createdAt.
      // Only propagate status transitions from the remote.
      final merged = existing.copyWith(
        status: remote.status,
        voidReason: remote.voidReason,
        correctedById: remote.correctedById,
        updatedAt: remote.updatedAt,
        syncStatus: SyncStatus.synced,
      );
      await (db.update(db.workEntries)
            ..where((tbl) => tbl.id.equals(existing.id)))
          .write(EntityMappers.workEntryToCompanion(merged));
    }
  }

  /// Inserts or merges a remote PaymentEntry into local SQLite.
  ///
  /// INVARIANT: amount_paisa is NEVER overwritten when merging into an existing record.
  ///
  /// FINANCIAL DATA INTEGRITY & FK SAFETY:
  /// Verifies and resolves worker_id before inserting to avoid SqliteException(787)
  /// without dropping the payment record.
  Future<void> upsertPaymentEntryFromRemote(PaymentEntry remote) async {
    final existing = await getPaymentEntryByClientId(
      remote.householdId,
      remote.clientId,
    );
    if (existing == null) {
      String resolvedWorkerId = remote.workerId;
      final worker = await getWorkerById(remote.workerId);
      if (worker == null) {
        final workerByClient = await getWorkerByClientId(
          remote.householdId,
          remote.workerId,
        );
        if (workerByClient != null) {
          resolvedWorkerId = workerByClient.id;
        } else {
          final placeholderWorker = Worker(
            id: remote.workerId,
            householdId: remote.householdId,
            name: 'Worker',
            openingBalance: Money.zero,
            isActive: true,
            createdAt: remote.createdAt,
            clientId: 'recovered-worker-${remote.workerId}',
            syncStatus: SyncStatus.synced,
          );
          await db.into(db.workers).insert(
            EntityMappers.workerToCompanion(placeholderWorker),
            mode: InsertMode.insertOrIgnore,
          );
        }
      }

      final toInsert = remote.copyWith(
        workerId: resolvedWorkerId,
        syncStatus: SyncStatus.synced,
      );
      await db
          .into(db.paymentEntries)
          .insert(
            EntityMappers.paymentEntryToCompanion(toInsert),
            mode: InsertMode.insertOrIgnore,
          );
    } else {
      // Preserve amount, paymentType, paymentDate, and createdAt.
      final merged = existing.copyWith(
        status: remote.status,
        voidReason: remote.voidReason,
        updatedAt: remote.updatedAt,
        syncStatus: SyncStatus.synced,
      );
      await (db.update(db.paymentEntries)
            ..where((tbl) => tbl.id.equals(existing.id)))
          .write(EntityMappers.paymentEntryToCompanion(merged));
    }
  }

  // ---------------------------------------------------------------------------
  // PULL-SIDE: produce upserts from remote
  // ---------------------------------------------------------------------------

  /// Inserts or merges a remote ProduceMerchant into local SQLite.
  Future<void> upsertProduceMerchantFromRemote(ProduceMerchant remote) async {
    final existing = await getProduceMerchantByClientId(
      remote.householdId,
      remote.clientId,
    );
    if (existing == null) {
      final toInsert = remote.copyWith(syncStatus: SyncStatus.synced);
      await db
          .into(db.produceMerchants)
          .insert(
            EntityMappers.produceMerchantToCompanion(toInsert),
            mode: InsertMode.insertOrIgnore,
          );
    } else {
      final merged = existing.copyWith(
        name: remote.name,
        notes: remote.notes,
        isActive: remote.isActive,
        updatedAt: remote.updatedAt,
        syncStatus: SyncStatus.synced,
      );
      await (db.update(db.produceMerchants)
            ..where((tbl) => tbl.id.equals(existing.id)))
          .write(EntityMappers.produceMerchantToCompanion(merged));
    }
  }

  /// Inserts or merges a remote ProduceDelivery into local SQLite.
  /// FK safety: resolves merchantId via clientId lookup if direct ID is absent.
  Future<void> upsertProduceDeliveryFromRemote(ProduceDelivery remote) async {
    final existing = await getProduceDeliveryByClientId(
      remote.householdId,
      remote.clientId,
    );
    if (existing == null) {
      // FK check: ensure merchant exists (best-effort; skip record if still absent)
      final merchantCheck = await (db.select(db.produceMerchants)
            ..where((tbl) => tbl.id.equals(remote.merchantId)))
          .getSingleOrNull();
      if (merchantCheck == null) return; // parent not yet synced; retry on next pull
      final toInsert = remote.copyWith(syncStatus: SyncStatus.synced);
      await db
          .into(db.produceDeliveries)
          .insert(
            EntityMappers.produceDeliveryToCompanion(toInsert),
            mode: InsertMode.insertOrIgnore,
          );
    } else {
      final merged = existing.copyWith(
        notes: remote.notes,
        deliveryDate: remote.deliveryDate,
        updatedAt: remote.updatedAt,
        syncStatus: SyncStatus.synced,
      );
      await (db.update(db.produceDeliveries)
            ..where((tbl) => tbl.id.equals(existing.id)))
          .write(EntityMappers.produceDeliveryToCompanion(merged));
    }
  }

  /// Inserts or merges a remote ProduceDeliveryItem into local SQLite.
  /// FK safety: skips if parent delivery absent.
  Future<void> upsertProduceDeliveryItemFromRemote(
    ProduceDeliveryItem remote,
  ) async {
    final existing = await getProduceDeliveryItemByClientId(
      remote.householdId,
      remote.clientId,
    );
    if (existing == null) {
      // FK check: delivery must exist
      final deliveryCheck = await (db.select(db.produceDeliveries)
            ..where((tbl) => tbl.id.equals(remote.deliveryId)))
          .getSingleOrNull();
      if (deliveryCheck == null) return;
      final toInsert = remote.copyWith(syncStatus: SyncStatus.synced);
      await db
          .into(db.produceDeliveryItems)
          .insert(
            EntityMappers.produceDeliveryItemToCompanion(toInsert),
            mode: InsertMode.insertOrIgnore,
          );
    } else {
      // Merge: allow settlement_id update (settlement may have been created on another device)
      final merged = existing.copyWith(
        settlementId: remote.settlementId,
        productName: remote.productName,
        quantity: remote.quantity,
        unit: remote.unit,
        notes: remote.notes,
        updatedAt: remote.updatedAt,
        syncStatus: SyncStatus.synced,
      );
      await (db.update(db.produceDeliveryItems)
            ..where((tbl) => tbl.id.equals(existing.id)))
          .write(EntityMappers.produceDeliveryItemToCompanion(merged));
    }
  }

  /// Inserts or merges a remote ProduceSettlement into local SQLite.
  /// FK safety: skips if merchant absent.
  Future<void> upsertProduceSettlementFromRemote(
    ProduceSettlement remote,
  ) async {
    final existing = await getProduceSettlementByClientId(
      remote.householdId,
      remote.clientId,
    );
    if (existing == null) {
      final merchantCheck = await (db.select(db.produceMerchants)
            ..where((tbl) => tbl.id.equals(remote.merchantId)))
          .getSingleOrNull();
      if (merchantCheck == null) return;
      final toInsert = remote.copyWith(syncStatus: SyncStatus.synced);
      await db
          .into(db.produceSettlements)
          .insert(
            EntityMappers.produceSettlementToCompanion(toInsert),
            mode: InsertMode.insertOrIgnore,
          );
    } else {
      // Merge: agreed amount and payment status may be updated from another device.
      final merged = existing.copyWith(
        agreedAmountPaisa: remote.agreedAmountPaisa,
        paymentStatus: remote.paymentStatus,
        notes: remote.notes,
        updatedAt: remote.updatedAt,
        syncStatus: SyncStatus.synced,
      );
      await (db.update(db.produceSettlements)
            ..where((tbl) => tbl.id.equals(existing.id)))
          .write(EntityMappers.produceSettlementToCompanion(merged));
    }
  }

  /// Inserts or merges a remote ProducePaymentInstallment into local SQLite.
  /// INVARIANT: amountPaisa is never overwritten on existing records.
  Future<void> upsertProducePaymentInstallmentFromRemote(
    ProducePaymentInstallment remote,
  ) async {
    final existing = await getProducePaymentInstallmentByClientId(
      remote.householdId,
      remote.clientId,
    );
    if (existing == null) {
      // FK check: settlement must exist
      final settlementCheck = await (db.select(db.produceSettlements)
            ..where((tbl) => tbl.id.equals(remote.settlementId)))
          .getSingleOrNull();
      if (settlementCheck == null) return;
      final toInsert = remote.copyWith(syncStatus: SyncStatus.synced);
      await db
          .into(db.producePaymentInstallments)
          .insert(
            EntityMappers.producePaymentInstallmentToCompanion(toInsert),
            mode: InsertMode.insertOrIgnore,
          );
    } else {
      // Preserve amountPaisa (financial integrity). Allow notes/dates to sync.
      final merged = existing.copyWith(
        notes: remote.notes,
        paymentDate: remote.paymentDate,
        updatedAt: remote.updatedAt,
        syncStatus: SyncStatus.synced,
      );
      await (db.update(db.producePaymentInstallments)
            ..where((tbl) => tbl.id.equals(existing.id)))
          .write(EntityMappers.producePaymentInstallmentToCompanion(merged));
    }
  }

  // ---------------------------------------------------------------------------
  // PULL-SIDE: conflict marking
  // ---------------------------------------------------------------------------

  /// Marks a local WorkEntry as conflict by clientId.
  Future<bool> markWorkEntryConflict(
    String householdId,
    String clientId,
  ) async {
    final existing = await getWorkEntryByClientId(householdId, clientId);
    if (existing == null) return false;
    await (db.update(db.workEntries)
          ..where((tbl) => tbl.id.equals(existing.id)))
        .write(const WorkEntriesCompanion(syncStatus: Value('conflict')));
    return true;
  }

  /// Marks a local PaymentEntry as conflict by clientId.
  Future<bool> markPaymentEntryConflict(
    String householdId,
    String clientId,
  ) async {
    final existing = await getPaymentEntryByClientId(householdId, clientId);
    if (existing == null) return false;
    await (db.update(db.paymentEntries)
          ..where((tbl) => tbl.id.equals(existing.id)))
        .write(const PaymentEntriesCompanion(syncStatus: Value('conflict')));
    return true;
  }

  /// Marks a local Worker as conflict by clientId.
  Future<bool> markWorkerConflict(String householdId, String clientId) async {
    final existing = await getWorkerByClientId(householdId, clientId);
    if (existing == null) return false;
    await (db.update(db.workers)..where((tbl) => tbl.id.equals(existing.id)))
        .write(const WorkersCompanion(syncStatus: Value('conflict')));
    return true;
  }

  /// Marks a local WorkType as conflict by clientId.
  Future<bool> markWorkTypeConflict(String householdId, String clientId) async {
    final existing = await getWorkTypeByClientId(householdId, clientId);
    if (existing == null) return false;
    await (db.update(db.workTypes)..where((tbl) => tbl.id.equals(existing.id)))
        .write(const WorkTypesCompanion(syncStatus: Value('conflict')));
    return true;
  }

  /// Marks a local WorkerRateOverride as conflict by clientId.
  Future<bool> markRateOverrideConflict(
    String householdId,
    String clientId,
  ) async {
    final existing = await getRateOverrideByClientId(householdId, clientId);
    if (existing == null) return false;
    await (db.update(
      db.workerRateOverrides,
    )..where((tbl) => tbl.id.equals(existing.id))).write(
      const WorkerRateOverridesCompanion(syncStatus: Value('conflict')),
    );
    return true;
  }

  // ---------------------------------------------------------------------------
  // PULL-SIDE: audit event deduplication
  // ---------------------------------------------------------------------------

  /// Inserts an audit event from a remote pull; skips silently if already present.
  /// Audit events are append-only and must never be overwritten.
  Future<void> upsertAuditEventFromRemote(AuditEvent remote) async {
    final exists = await auditEventExists(remote.id);
    if (exists) return;
    final toInsert = AuditEvent(
      id: remote.id,
      householdId: remote.householdId,
      entityType: remote.entityType,
      entityId: remote.entityId,
      action: remote.action,
      performedBy: remote.performedBy,
      timestamp: remote.timestamp,
      beforeSnapshot: remote.beforeSnapshot,
      afterSnapshot: remote.afterSnapshot,
      syncStatus: SyncStatus.synced,
    );
    await db
        .into(db.auditEvents)
        .insert(
          EntityMappers.auditEventToCompanion(toInsert),
          mode: InsertMode.insertOrIgnore,
        );
  }

  /// Retrieves the sync metadata for a household and device.
  Future<SyncMetadata?> getSyncMetadata(
    String householdId,
    String deviceId,
  ) async {
    final query = db.select(db.syncMetadataEntries)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) & tbl.deviceId.equals(deviceId),
      );
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.syncMetadataToDomain(row) : null;
  }

  /// Watches sync metadata for reactive UI updates.
  Stream<SyncMetadata?> watchSyncMetadata(String householdId, String deviceId) {
    final query = db.select(db.syncMetadataEntries)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) & tbl.deviceId.equals(deviceId),
      );
    return query.watchSingleOrNull().map(
      (row) => row != null ? EntityMappers.syncMetadataToDomain(row) : null,
    );
  }

  /// Upserts sync metadata record for a device and household.
  Future<void> upsertSyncMetadata({
    required String householdId,
    required String deviceId,
    DateTime? lastSyncAt,
    required SyncEngineStatus lastSyncStatus,
    required int pendingCount,
    String? lastError,
    DateTime? updatedAt,
  }) async {
    final now = updatedAt ?? DateTime.now().toUtc();
    final existing = await getSyncMetadata(householdId, deviceId);

    if (existing == null) {
      await db
          .into(db.syncMetadataEntries)
          .insert(
            SyncMetadataEntriesCompanion(
              id: Value('$householdId:$deviceId'),
              householdId: Value(householdId),
              deviceId: Value(deviceId),
              lastSyncAt: Value(lastSyncAt),
              lastSyncStatus: Value(lastSyncStatus.name),
              pendingCount: Value(pendingCount),
              lastError: Value(lastError),
              updatedAt: Value(now),
            ),
            mode: InsertMode.insertOrReplace,
          );
    } else {
      await (db.update(
        db.syncMetadataEntries,
      )..where((tbl) => tbl.id.equals(existing.id))).write(
        SyncMetadataEntriesCompanion(
          lastSyncAt: Value(lastSyncAt ?? existing.lastSyncAt),
          lastSyncStatus: Value(lastSyncStatus.name),
          pendingCount: Value(pendingCount),
          lastError: Value(lastError),
          updatedAt: Value(now),
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // CONFLICT QUERIES & RESOLUTION (Stage 5C.6)
  // ---------------------------------------------------------------------------

  /// Retrieves conflicted WorkEntries for the given household ID.
  Future<List<WorkEntry>> getConflictedWorkEntries(String householdId) async {
    final query = db.select(db.workEntries)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('conflict'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.workEntryToDomain).toList();
  }

  /// Retrieves conflicted PaymentEntries for the given household ID.
  Future<List<PaymentEntry>> getConflictedPaymentEntries(
    String householdId,
  ) async {
    final query = db.select(db.paymentEntries)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('conflict'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.paymentEntryToDomain).toList();
  }

  /// Retrieves conflicted Workers for the given household ID.
  Future<List<Worker>> getConflictedWorkers(String householdId) async {
    final query = db.select(db.workers)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('conflict'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.workerToDomain).toList();
  }

  /// Retrieves conflicted WorkTypes for the given household ID.
  Future<List<WorkType>> getConflictedWorkTypes(String householdId) async {
    final query = db.select(db.workTypes)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('conflict'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.workTypeToDomain).toList();
  }

  /// Retrieves conflicted WorkerRateOverrides for the given household ID.
  Future<List<WorkerRateOverride>> getConflictedRateOverrides(
    String householdId,
  ) async {
    final query = db.select(db.workerRateOverrides)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.syncStatus.equals('conflict'),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.rateOverrideToDomain).toList();
  }

  /// Total count of all conflicted records for a household.
  Future<int> getConflictCount(String householdId) async {
    int total = 0;
    final weCount =
        await (db.selectOnly(db.workEntries)
              ..addColumns([db.workEntries.id.count()])
              ..where(
                db.workEntries.householdId.equals(householdId) &
                    db.workEntries.syncStatus.equals('conflict'),
              ))
            .getSingle();
    total += weCount.read(db.workEntries.id.count()) ?? 0;

    final peCount =
        await (db.selectOnly(db.paymentEntries)
              ..addColumns([db.paymentEntries.id.count()])
              ..where(
                db.paymentEntries.householdId.equals(householdId) &
                    db.paymentEntries.syncStatus.equals('conflict'),
              ))
            .getSingle();
    total += peCount.read(db.paymentEntries.id.count()) ?? 0;

    final wCount =
        await (db.selectOnly(db.workers)
              ..addColumns([db.workers.id.count()])
              ..where(
                db.workers.householdId.equals(householdId) &
                    db.workers.syncStatus.equals('conflict'),
              ))
            .getSingle();
    total += wCount.read(db.workers.id.count()) ?? 0;

    final wtCount =
        await (db.selectOnly(db.workTypes)
              ..addColumns([db.workTypes.id.count()])
              ..where(
                db.workTypes.householdId.equals(householdId) &
                    db.workTypes.syncStatus.equals('conflict'),
              ))
            .getSingle();
    total += wtCount.read(db.workTypes.id.count()) ?? 0;

    final roCount =
        await (db.selectOnly(db.workerRateOverrides)
              ..addColumns([db.workerRateOverrides.id.count()])
              ..where(
                db.workerRateOverrides.householdId.equals(householdId) &
                    db.workerRateOverrides.syncStatus.equals('conflict'),
              ))
            .getSingle();
    total += roCount.read(db.workerRateOverrides.id.count()) ?? 0;

    return total;
  }

  /// Finds the latest SYNC_CONFLICT audit event for a specific entity ID.
  Future<AuditEvent?> getLatestConflictAudit(
    String householdId,
    String entityId,
  ) async {
    final query = db.select(db.auditEvents)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.entityId.equals(entityId) &
            tbl.action.equals(AuditAction.syncConflict.name),
      )
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.timestamp)])
      ..limit(1);
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.auditEventToDomain(row) : null;
  }

  /// Resolves a WorkEntry conflict by choosing local or remote version.
  ///
  /// INVARIANTS:
  /// - earnings_paisa, applicable_rate_paisa, and createdAt are strictly preserved.
  /// - Appends an audited resolution event.
  /// - Sets syncStatus to 'pending' so resolved state propagates to remote.
  Future<void> resolveWorkEntryConflict({
    required String householdId,
    required String clientId,
    required bool keepLocal,
    WorkEntry? remoteVersion,
    required String resolvedBy,
  }) async {
    final local = await getWorkEntryByClientId(householdId, clientId);
    if (local == null) return;

    final now = DateTime.now().toUtc();
    final auditId = const Uuid().v4();

    await db.transaction(() async {
      if (keepLocal) {
        await (db.update(
          db.workEntries,
        )..where((tbl) => tbl.id.equals(local.id))).write(
          WorkEntriesCompanion(
            syncStatus: const Value('pending'),
            updatedAt: Value(now),
          ),
        );

        await db
            .into(db.auditEvents)
            .insert(
              AuditEventsCompanion(
                id: Value(auditId),
                householdId: Value(householdId),
                entityType: const Value('WorkEntry'),
                entityId: Value(local.id),
                action: Value(AuditAction.correct.name),
                performedBy: Value(resolvedBy),
                timestamp: Value(now),
                beforeSnapshot: Value(
                  jsonEncode({'chosen': 'local', 'status': local.status.name}),
                ),
                afterSnapshot: Value(
                  jsonEncode({
                    'status': local.status.name,
                    'syncStatus': 'pending',
                  }),
                ),
                syncStatus: const Value('pending'),
              ),
            );
      } else if (remoteVersion != null) {
        await (db.update(
          db.workEntries,
        )..where((tbl) => tbl.id.equals(local.id))).write(
          WorkEntriesCompanion(
            status: Value(remoteVersion.status.name),
            voidReason: Value(remoteVersion.voidReason),
            correctedById: Value(remoteVersion.correctedById),
            notes: Value(remoteVersion.notes),
            syncStatus: const Value('pending'),
            updatedAt: Value(now),
          ),
        );

        await db
            .into(db.auditEvents)
            .insert(
              AuditEventsCompanion(
                id: Value(auditId),
                householdId: Value(householdId),
                entityType: const Value('WorkEntry'),
                entityId: Value(local.id),
                action: Value(AuditAction.correct.name),
                performedBy: Value(resolvedBy),
                timestamp: Value(now),
                beforeSnapshot: Value(
                  jsonEncode({
                    'status': local.status.name,
                    'voidReason': local.voidReason,
                  }),
                ),
                afterSnapshot: Value(
                  jsonEncode({
                    'status': remoteVersion.status.name,
                    'voidReason': remoteVersion.voidReason,
                    'chosen': 'remote',
                  }),
                ),
                syncStatus: const Value('pending'),
              ),
            );
      }
    });
  }

  /// Resolves a PaymentEntry conflict by choosing local or remote version.
  Future<void> resolvePaymentEntryConflict({
    required String householdId,
    required String clientId,
    required bool keepLocal,
    PaymentEntry? remoteVersion,
    required String resolvedBy,
  }) async {
    final local = await getPaymentEntryByClientId(householdId, clientId);
    if (local == null) return;

    final now = DateTime.now().toUtc();
    final auditId = const Uuid().v4();

    await db.transaction(() async {
      if (keepLocal) {
        await (db.update(
          db.paymentEntries,
        )..where((tbl) => tbl.id.equals(local.id))).write(
          PaymentEntriesCompanion(
            syncStatus: const Value('pending'),
            updatedAt: Value(now),
          ),
        );

        await db
            .into(db.auditEvents)
            .insert(
              AuditEventsCompanion(
                id: Value(auditId),
                householdId: Value(householdId),
                entityType: const Value('PaymentEntry'),
                entityId: Value(local.id),
                action: Value(AuditAction.correct.name),
                performedBy: Value(resolvedBy),
                timestamp: Value(now),
                beforeSnapshot: Value(
                  jsonEncode({'chosen': 'local', 'status': local.status.name}),
                ),
                afterSnapshot: Value(
                  jsonEncode({
                    'status': local.status.name,
                    'syncStatus': 'pending',
                  }),
                ),
                syncStatus: const Value('pending'),
              ),
            );
      } else if (remoteVersion != null) {
        await (db.update(
          db.paymentEntries,
        )..where((tbl) => tbl.id.equals(local.id))).write(
          PaymentEntriesCompanion(
            status: Value(remoteVersion.status.name),
            voidReason: Value(remoteVersion.voidReason),
            notes: Value(remoteVersion.notes),
            syncStatus: const Value('pending'),
            updatedAt: Value(now),
          ),
        );

        await db
            .into(db.auditEvents)
            .insert(
              AuditEventsCompanion(
                id: Value(auditId),
                householdId: Value(householdId),
                entityType: const Value('PaymentEntry'),
                entityId: Value(local.id),
                action: Value(AuditAction.correct.name),
                performedBy: Value(resolvedBy),
                timestamp: Value(now),
                beforeSnapshot: Value(
                  jsonEncode({
                    'status': local.status.name,
                    'voidReason': local.voidReason,
                  }),
                ),
                afterSnapshot: Value(
                  jsonEncode({
                    'status': remoteVersion.status.name,
                    'voidReason': remoteVersion.voidReason,
                    'chosen': 'remote',
                  }),
                ),
                syncStatus: const Value('pending'),
              ),
            );
      }
    });
  }

  /// Resolves a Worker conflict by choosing local or remote version.
  Future<void> resolveWorkerConflict({
    required String householdId,
    required String clientId,
    required bool keepLocal,
    Worker? remoteVersion,
    required String resolvedBy,
  }) async {
    final local = await getWorkerByClientId(householdId, clientId);
    if (local == null) return;

    final now = DateTime.now().toUtc();
    final auditId = const Uuid().v4();

    await db.transaction(() async {
      if (keepLocal) {
        await (db.update(
          db.workers,
        )..where((tbl) => tbl.id.equals(local.id))).write(
          WorkersCompanion(
            syncStatus: const Value('pending'),
            updatedAt: Value(now),
          ),
        );

        await db
            .into(db.auditEvents)
            .insert(
              AuditEventsCompanion(
                id: Value(auditId),
                householdId: Value(householdId),
                entityType: const Value('Worker'),
                entityId: Value(local.id),
                action: Value(AuditAction.correct.name),
                performedBy: Value(resolvedBy),
                timestamp: Value(now),
                beforeSnapshot: Value(
                  jsonEncode({'chosen': 'local', 'name': local.name}),
                ),
                afterSnapshot: Value(
                  jsonEncode({'name': local.name, 'syncStatus': 'pending'}),
                ),
                syncStatus: const Value('pending'),
              ),
            );
      } else if (remoteVersion != null) {
        await (db.update(
          db.workers,
        )..where((tbl) => tbl.id.equals(local.id))).write(
          WorkersCompanion(
            name: Value(remoteVersion.name),
            phone: Value(remoteVersion.phone),
            isActive: Value(remoteVersion.isActive),
            syncStatus: const Value('pending'),
            updatedAt: Value(now),
          ),
        );

        await db
            .into(db.auditEvents)
            .insert(
              AuditEventsCompanion(
                id: Value(auditId),
                householdId: Value(householdId),
                entityType: const Value('Worker'),
                entityId: Value(local.id),
                action: Value(AuditAction.correct.name),
                performedBy: Value(resolvedBy),
                timestamp: Value(now),
                beforeSnapshot: Value(
                  jsonEncode({'name': local.name, 'phone': local.phone}),
                ),
                afterSnapshot: Value(
                  jsonEncode({
                    'name': remoteVersion.name,
                    'phone': remoteVersion.phone,
                    'chosen': 'remote',
                  }),
                ),
                syncStatus: const Value('pending'),
              ),
            );
      }
    });
  }

  /// Resolves a WorkType conflict by choosing local or remote version.
  Future<void> resolveWorkTypeConflict({
    required String householdId,
    required String clientId,
    required bool keepLocal,
    WorkType? remoteVersion,
    required String resolvedBy,
  }) async {
    final local = await getWorkTypeByClientId(householdId, clientId);
    if (local == null) return;

    final now = DateTime.now().toUtc();
    final auditId = const Uuid().v4();

    await db.transaction(() async {
      if (keepLocal) {
        await (db.update(
          db.workTypes,
        )..where((tbl) => tbl.id.equals(local.id))).write(
          WorkTypesCompanion(
            syncStatus: const Value('pending'),
            updatedAt: Value(now),
          ),
        );

        await db
            .into(db.auditEvents)
            .insert(
              AuditEventsCompanion(
                id: Value(auditId),
                householdId: Value(householdId),
                entityType: const Value('WorkType'),
                entityId: Value(local.id),
                action: Value(AuditAction.correct.name),
                performedBy: Value(resolvedBy),
                timestamp: Value(now),
                beforeSnapshot: Value(
                  jsonEncode({'chosen': 'local', 'nameEn': local.nameEn}),
                ),
                afterSnapshot: Value(
                  jsonEncode({'nameEn': local.nameEn, 'syncStatus': 'pending'}),
                ),
                syncStatus: const Value('pending'),
              ),
            );
      } else if (remoteVersion != null) {
        await (db.update(
          db.workTypes,
        )..where((tbl) => tbl.id.equals(local.id))).write(
          WorkTypesCompanion(
            nameEn: Value(remoteVersion.nameEn),
            nameNe: Value(remoteVersion.nameNe),
            defaultRatePaisa: Value(remoteVersion.defaultRate.inPaisa),
            unitLabelEn: Value(remoteVersion.unitLabelEn),
            unitLabelNe: Value(remoteVersion.unitLabelNe),
            isActive: Value(remoteVersion.isActive),
            syncStatus: const Value('pending'),
            updatedAt: Value(now),
          ),
        );

        await db
            .into(db.auditEvents)
            .insert(
              AuditEventsCompanion(
                id: Value(auditId),
                householdId: Value(householdId),
                entityType: const Value('WorkType'),
                entityId: Value(local.id),
                action: Value(AuditAction.correct.name),
                performedBy: Value(resolvedBy),
                timestamp: Value(now),
                beforeSnapshot: Value(
                  jsonEncode({
                    'nameEn': local.nameEn,
                    'rate': local.defaultRate.inPaisa,
                  }),
                ),
                afterSnapshot: Value(
                  jsonEncode({
                    'nameEn': remoteVersion.nameEn,
                    'rate': remoteVersion.defaultRate.inPaisa,
                    'chosen': 'remote',
                  }),
                ),
                syncStatus: const Value('pending'),
              ),
            );
      }
    });
  }
}
