import 'package:drift/drift.dart';
import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery_item.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_merchant.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_installment.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_settlement.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// Data Access Object for Produce Management (Merchants, Deliveries, Items, Settlements, Payments).
class ProduceDao {
  final AppDatabase db;

  const ProduceDao(this.db);

  // ===========================================================================
  // Merchants
  // ===========================================================================

  /// Inserts a new produce merchant.
  Future<void> insertMerchant(ProduceMerchant merchant) async {
    await db.into(db.produceMerchants).insert(
          EntityMappers.produceMerchantToCompanion(merchant),
          mode: InsertMode.insertOrAbort,
        );
  }

  /// Updates an existing produce merchant.
  Future<void> updateMerchant(ProduceMerchant merchant) async {
    final toWrite = merchant.copyWith(
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );
    await (db.update(db.produceMerchants)
          ..where((tbl) => tbl.id.equals(toWrite.id)))
        .write(EntityMappers.produceMerchantToCompanion(toWrite));
  }

  /// Archives (soft-retires) a merchant.
  Future<void> archiveMerchant(String merchantId) async {
    await (db.update(db.produceMerchants)
          ..where((tbl) => tbl.id.equals(merchantId)))
        .write(
      ProduceMerchantsCompanion(
        isActive: const Value(false),
        updatedAt: Value(DateTime.now().toUtc()),
        syncStatus: const Value('pending'),
      ),
    );
  }

  /// Retrieves a merchant by ID.
  Future<ProduceMerchant?> getMerchantById(String id) async {
    final query = db.select(db.produceMerchants)..where((tbl) => tbl.id.equals(id));
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.produceMerchantToDomain(row) : null;
  }

  /// Retrieves all merchants for a household.
  Future<List<ProduceMerchant>> getMerchantsForHousehold(
    String householdId, {
    bool activeOnly = false,
  }) async {
    final query = db.select(db.produceMerchants)
      ..where((tbl) => tbl.householdId.equals(householdId));
    if (activeOnly) {
      query.where((tbl) => tbl.isActive.equals(true));
    }
    query.orderBy([(tbl) => OrderingTerm.asc(tbl.name)]);
    final rows = await query.get();
    return rows.map(EntityMappers.produceMerchantToDomain).toList();
  }

  /// Watches all active merchants for a household.
  Stream<List<ProduceMerchant>> watchActiveMerchantsForHousehold(
    String householdId,
  ) {
    final query = db.select(db.produceMerchants)
      ..where((tbl) => tbl.householdId.equals(householdId) & tbl.isActive.equals(true))
      ..orderBy([(tbl) => OrderingTerm.asc(tbl.name)]);
    return query.watch().map(
          (rows) => rows.map(EntityMappers.produceMerchantToDomain).toList(),
        );
  }

  // ===========================================================================
  // Deliveries
  // ===========================================================================

  /// Inserts a new produce delivery.
  Future<void> insertDelivery(ProduceDelivery delivery) async {
    await db.into(db.produceDeliveries).insert(
          EntityMappers.produceDeliveryToCompanion(delivery),
          mode: InsertMode.insertOrAbort,
        );
  }

  /// Updates an existing produce delivery.
  Future<void> updateDelivery(ProduceDelivery delivery) async {
    final toWrite = delivery.copyWith(
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );
    await (db.update(db.produceDeliveries)
          ..where((tbl) => tbl.id.equals(toWrite.id)))
        .write(EntityMappers.produceDeliveryToCompanion(toWrite));
  }

  /// Deletes a delivery and any associated items.
  Future<void> deleteDelivery(String deliveryId) async {
    await db.transaction(() async {
      await (db.delete(db.produceDeliveryItems)
            ..where((tbl) => tbl.deliveryId.equals(deliveryId)))
          .go();
      await (db.delete(db.produceDeliveries)
            ..where((tbl) => tbl.id.equals(deliveryId)))
          .go();
    });
  }

  /// Retrieves a delivery by ID.
  Future<ProduceDelivery?> getDeliveryById(String id) async {
    final query = db.select(db.produceDeliveries)..where((tbl) => tbl.id.equals(id));
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.produceDeliveryToDomain(row) : null;
  }

  /// Retrieves all deliveries for a merchant ordered chronologically.
  Future<List<ProduceDelivery>> getDeliveriesForMerchant(
    String merchantId, {
    bool ascending = false,
  }) async {
    final query = db.select(db.produceDeliveries)
      ..where((tbl) => tbl.merchantId.equals(merchantId))
      ..orderBy([
        (tbl) => ascending
            ? OrderingTerm.asc(tbl.deliveryDate)
            : OrderingTerm.desc(tbl.deliveryDate),
      ]);
    final rows = await query.get();
    return rows.map(EntityMappers.produceDeliveryToDomain).toList();
  }

  /// Watches deliveries for a merchant.
  Stream<List<ProduceDelivery>> watchDeliveriesForMerchant(
    String merchantId, {
    bool ascending = false,
  }) {
    final query = db.select(db.produceDeliveries)
      ..where((tbl) => tbl.merchantId.equals(merchantId))
      ..orderBy([
        (tbl) => ascending
            ? OrderingTerm.asc(tbl.deliveryDate)
            : OrderingTerm.desc(tbl.deliveryDate),
      ]);
    return query.watch().map(
          (rows) => rows.map(EntityMappers.produceDeliveryToDomain).toList(),
        );
  }

  // ===========================================================================
  // Delivery Items
  // ===========================================================================

  /// Inserts a delivery item.
  Future<void> insertDeliveryItem(ProduceDeliveryItem item) async {
    await db.into(db.produceDeliveryItems).insert(
          EntityMappers.produceDeliveryItemToCompanion(item),
          mode: InsertMode.insertOrAbort,
        );
  }

  /// Updates a delivery item.
  Future<void> updateDeliveryItem(ProduceDeliveryItem item) async {
    final toWrite = item.copyWith(
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );
    await (db.update(db.produceDeliveryItems)
          ..where((tbl) => tbl.id.equals(toWrite.id)))
        .write(EntityMappers.produceDeliveryItemToCompanion(toWrite));
  }

  /// Deletes a delivery item.
  Future<void> deleteDeliveryItem(String itemId) async {
    await (db.delete(db.produceDeliveryItems)
          ..where((tbl) => tbl.id.equals(itemId)))
        .go();
  }

  /// Retrieves items for a specific delivery.
  Future<List<ProduceDeliveryItem>> getItemsForDelivery(String deliveryId) async {
    final query = db.select(db.produceDeliveryItems)
      ..where((tbl) => tbl.deliveryId.equals(deliveryId))
      ..orderBy([(tbl) => OrderingTerm.asc(tbl.productName)]);
    final rows = await query.get();
    return rows.map(EntityMappers.produceDeliveryItemToDomain).toList();
  }

  /// Watches items for a specific delivery.
  Stream<List<ProduceDeliveryItem>> watchItemsForDelivery(String deliveryId) {
    final query = db.select(db.produceDeliveryItems)
      ..where((tbl) => tbl.deliveryId.equals(deliveryId))
      ..orderBy([(tbl) => OrderingTerm.asc(tbl.productName)]);
    return query.watch().map(
          (rows) => rows.map(EntityMappers.produceDeliveryItemToDomain).toList(),
        );
  }

  /// Retrieves unsettled items (settlement_id IS NULL) for a merchant.
  Future<List<ProduceDeliveryItem>> getUnsettledItemsForMerchant(
    String merchantId,
  ) async {
    final query = db.select(db.produceDeliveryItems).join([
      innerJoin(
        db.produceDeliveries,
        db.produceDeliveries.id.equalsExp(db.produceDeliveryItems.deliveryId),
      ),
    ])
      ..where(
        db.produceDeliveries.merchantId.equals(merchantId) &
            db.produceDeliveryItems.settlementId.isNull(),
      )
      ..orderBy([
        OrderingTerm.asc(db.produceDeliveries.deliveryDate),
        OrderingTerm.asc(db.produceDeliveryItems.productName),
      ]);

    final rows = await query.get();
    return rows.map((r) => EntityMappers.produceDeliveryItemToDomain(r.readTable(db.produceDeliveryItems))).toList();
  }

  /// Watches unsettled items for a merchant.
  Stream<List<ProduceDeliveryItem>> watchUnsettledItemsForMerchant(
    String merchantId,
  ) {
    final query = db.select(db.produceDeliveryItems).join([
      innerJoin(
        db.produceDeliveries,
        db.produceDeliveries.id.equalsExp(db.produceDeliveryItems.deliveryId),
      ),
    ])
      ..where(
        db.produceDeliveries.merchantId.equals(merchantId) &
            db.produceDeliveryItems.settlementId.isNull(),
      )
      ..orderBy([
        OrderingTerm.asc(db.produceDeliveries.deliveryDate),
        OrderingTerm.asc(db.produceDeliveryItems.productName),
      ]);

    return query.watch().map(
          (rows) => rows
              .map((r) => EntityMappers.produceDeliveryItemToDomain(
                  r.readTable(db.produceDeliveryItems)))
              .toList(),
        );
  }

  /// Retrieves all unsettled items across a household (for Outstanding Produce reports).
  Future<List<ProduceDeliveryItem>> getUnsettledItemsForHousehold(
    String householdId,
  ) async {
    final query = db.select(db.produceDeliveryItems)
      ..where(
        (tbl) => tbl.householdId.equals(householdId) & tbl.settlementId.isNull(),
      );
    final rows = await query.get();
    return rows.map(EntityMappers.produceDeliveryItemToDomain).toList();
  }

  /// Watches all unsettled items across a household.
  Stream<List<ProduceDeliveryItem>> watchUnsettledItemsForHousehold(
    String householdId,
  ) {
    final query = db.select(db.produceDeliveryItems)
      ..where(
        (tbl) => tbl.householdId.equals(householdId) & tbl.settlementId.isNull(),
      );
    return query.watch().map(
          (rows) => rows.map(EntityMappers.produceDeliveryItemToDomain).toList(),
        );
  }

  // ===========================================================================
  // Settlements
  // ===========================================================================

  /// Atomically creates a settlement and marks the selected delivery items as settled.
  /// Also optionally records an initial payment installment if received amount > 0.
  Future<void> createSettlementWithItems({
    required ProduceSettlement settlement,
    required List<String> deliveryItemIds,
    ProducePaymentInstallment? initialPayment,
  }) async {
    if (deliveryItemIds.isEmpty) {
      throw const ValidationException(
        'At least one delivery item must be selected for settlement',
      );
    }

    await db.transaction(() async {
      // 1. Insert settlement
      await db.into(db.produceSettlements).insert(
            EntityMappers.produceSettlementToCompanion(settlement),
            mode: InsertMode.insertOrAbort,
          );

      // 2. Mark each selected delivery item with settlementId
      for (final itemId in deliveryItemIds) {
        await (db.update(db.produceDeliveryItems)
              ..where((tbl) => tbl.id.equals(itemId)))
            .write(
          ProduceDeliveryItemsCompanion(
            settlementId: Value(settlement.id),
            updatedAt: Value(DateTime.now().toUtc()),
            syncStatus: const Value('pending'),
          ),
        );
      }

      // 3. Insert initial payment if provided
      if (initialPayment != null) {
        await db.into(db.producePaymentInstallments).insert(
              EntityMappers.producePaymentInstallmentToCompanion(initialPayment),
              mode: InsertMode.insertOrAbort,
            );
      }
    });
  }

  /// Retrieves a settlement by ID.
  Future<ProduceSettlement?> getSettlementById(String id) async {
    final query = db.select(db.produceSettlements)..where((tbl) => tbl.id.equals(id));
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.produceSettlementToDomain(row) : null;
  }

  /// Retrieves settlements for a merchant ordered chronologically descending.
  Future<List<ProduceSettlement>> getSettlementsForMerchant(
    String merchantId,
  ) async {
    final query = db.select(db.produceSettlements)
      ..where((tbl) => tbl.merchantId.equals(merchantId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.settlementDate)]);
    final rows = await query.get();
    return rows.map(EntityMappers.produceSettlementToDomain).toList();
  }

  /// Watches settlements for a merchant.
  Stream<List<ProduceSettlement>> watchSettlementsForMerchant(String merchantId) {
    final query = db.select(db.produceSettlements)
      ..where((tbl) => tbl.merchantId.equals(merchantId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.settlementDate)]);
    return query.watch().map(
          (rows) => rows.map(EntityMappers.produceSettlementToDomain).toList(),
        );
  }

  /// Retrieves all items belonging to a settlement.
  Future<List<ProduceDeliveryItem>> getItemsForSettlement(
    String settlementId,
  ) async {
    final query = db.select(db.produceDeliveryItems)
      ..where((tbl) => tbl.settlementId.equals(settlementId))
      ..orderBy([(tbl) => OrderingTerm.asc(tbl.productName)]);
    final rows = await query.get();
    return rows.map(EntityMappers.produceDeliveryItemToDomain).toList();
  }

  /// Updates settlement payment status.
  Future<void> updateSettlementPaymentStatus(
    String settlementId,
    ProducePaymentStatus status,
  ) async {
    await (db.update(db.produceSettlements)
          ..where((tbl) => tbl.id.equals(settlementId)))
        .write(
      ProduceSettlementsCompanion(
        paymentStatus: Value(status.name),
        updatedAt: Value(DateTime.now().toUtc()),
        syncStatus: const Value('pending'),
      ),
    );
  }

  /// Retrieves all outstanding (unpaid or partial) settlements for a household.
  Future<List<ProduceSettlement>> getOutstandingPaymentsForHousehold(
    String householdId,
  ) async {
    final query = db.select(db.produceSettlements)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.paymentStatus.isNotValue('paid'),
      )
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.settlementDate)]);
    final rows = await query.get();
    return rows.map(EntityMappers.produceSettlementToDomain).toList();
  }

  /// Watches all outstanding settlements for a household.
  Stream<List<ProduceSettlement>> watchOutstandingPaymentsForHousehold(
    String householdId,
  ) {
    final query = db.select(db.produceSettlements)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) &
            tbl.paymentStatus.isNotValue('paid'),
      )
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.settlementDate)]);
    return query.watch().map(
          (rows) => rows.map(EntityMappers.produceSettlementToDomain).toList(),
        );
  }

  // ===========================================================================
  // Payment Installments
  // ===========================================================================

  /// Inserts a payment installment and atomically recalculates & updates the settlement's payment status.
  Future<void> insertPaymentInstallment(
    ProducePaymentInstallment installment,
  ) async {
    await db.transaction(() async {
      await db.into(db.producePaymentInstallments).insert(
            EntityMappers.producePaymentInstallmentToCompanion(installment),
            mode: InsertMode.insertOrAbort,
          );

      // Fetch settlement to check agreed amount
      final settlement = await getSettlementById(installment.settlementId);
      if (settlement != null) {
        final totalReceived =
            await getTotalReceivedPaisaForSettlement(installment.settlementId);

        ProducePaymentStatus newStatus;
        if (settlement.agreedAmountPaisa > 0) {
          if (totalReceived >= settlement.agreedAmountPaisa) {
            newStatus = ProducePaymentStatus.paid;
          } else if (totalReceived > 0) {
            newStatus = ProducePaymentStatus.partial;
          } else {
            newStatus = ProducePaymentStatus.unpaid;
          }
        } else {
          newStatus =
              totalReceived > 0 ? ProducePaymentStatus.partial : ProducePaymentStatus.unpaid;
        }

        await (db.update(db.produceSettlements)
              ..where((tbl) => tbl.id.equals(settlement.id)))
            .write(
          ProduceSettlementsCompanion(
            paymentStatus: Value(newStatus.name),
            updatedAt: Value(DateTime.now().toUtc()),
            syncStatus: const Value('pending'),
          ),
        );
      }
    });
  }

  /// Retrieves payment installments for a settlement.
  Future<List<ProducePaymentInstallment>> getInstallmentsForSettlement(
    String settlementId,
  ) async {
    final query = db.select(db.producePaymentInstallments)
      ..where((tbl) => tbl.settlementId.equals(settlementId))
      ..orderBy([(tbl) => OrderingTerm.asc(tbl.paymentDate)]);
    final rows = await query.get();
    return rows.map(EntityMappers.producePaymentInstallmentToDomain).toList();
  }

  /// Watches payment installments for a settlement.
  Stream<List<ProducePaymentInstallment>> watchInstallmentsForSettlement(
    String settlementId,
  ) {
    final query = db.select(db.producePaymentInstallments)
      ..where((tbl) => tbl.settlementId.equals(settlementId))
      ..orderBy([(tbl) => OrderingTerm.asc(tbl.paymentDate)]);
    return query.watch().map(
          (rows) =>
              rows.map(EntityMappers.producePaymentInstallmentToDomain).toList(),
        );
  }

  /// Calculates total received paisa for a settlement.
  Future<int> getTotalReceivedPaisaForSettlement(String settlementId) async {
    final query = db.select(db.producePaymentInstallments)
      ..where((tbl) => tbl.settlementId.equals(settlementId));
    final rows = await query.get();
    return rows.fold<int>(0, (sum, row) => sum + row.amountPaisa);
  }

  /// Calculates remaining balance in paisa for a settlement.
  Future<int> getRemainingBalancePaisaForSettlement(String settlementId) async {
    final settlement = await getSettlementById(settlementId);
    if (settlement == null) return 0;
    final totalReceived = await getTotalReceivedPaisaForSettlement(settlementId);
    final remaining = settlement.agreedAmountPaisa - totalReceived;
    return remaining > 0 ? remaining : 0;
  }
}
