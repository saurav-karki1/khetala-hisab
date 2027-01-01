import 'package:drift/drift.dart';
import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// Data Access Object for Payment Entries.
class PaymentEntryDao {
  final AppDatabase db;

  const PaymentEntryDao(this.db);

  /// Atomically inserts a payment entry and logs an audit event.
  Future<void> insertPaymentEntryWithAudit(
    PaymentEntry payment,
    AuditEvent audit,
  ) async {
    if (payment.amountPaisa <= 0) {
      throw const ValidationException(
        'Payment amount must be strictly greater than zero',
      );
    }

    await db.transaction(() async {
      await db
          .into(db.paymentEntries)
          .insert(
            EntityMappers.paymentEntryToCompanion(payment),
            mode: InsertMode.insertOrAbort,
          );
      await db
          .into(db.auditEvents)
          .insert(
            EntityMappers.auditEventToCompanion(audit),
            mode: InsertMode.insertOrAbort,
          );
    });
  }

  /// Atomically voids a payment record with an audited reason.
  ///
  /// INVARIANT: The record is NEVER deleted. Status changes to VOIDED and
  /// the voidReason is recorded.
  Future<void> voidPaymentEntryWithAudit(
    PaymentEntry voidedPayment,
    AuditEvent audit,
  ) async {
    if (voidedPayment.status != PaymentEntryStatus.voided) {
      throw const ValidationException('PaymentEntry must have status VOIDED');
    }
    if (voidedPayment.voidReason == null ||
        voidedPayment.voidReason!.trim().isEmpty) {
      throw const ValidationException('Voided payment entry requires a reason');
    }

    final entryToWrite = voidedPayment.copyWith(
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );

    await db.transaction(() async {
      await (db.update(db.paymentEntries)
            ..where((tbl) => tbl.id.equals(entryToWrite.id)))
          .write(EntityMappers.paymentEntryToCompanion(entryToWrite));
      await db
          .into(db.auditEvents)
          .insert(
            EntityMappers.auditEventToCompanion(audit),
            mode: InsertMode.insertOrAbort,
          );
    });
  }

  /// Retrieves a payment entry by ID.
  Future<PaymentEntry?> getPaymentEntryById(String id) async {
    final query = db.select(db.paymentEntries)
      ..where((tbl) => tbl.id.equals(id));
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.paymentEntryToDomain(row) : null;
  }

  /// Retrieves payment entries for a worker, ordered chronologically.
  Future<List<PaymentEntry>> getPaymentEntriesForWorker(
    String workerId, {
    DateTime? startDate,
    DateTime? endDate,
    bool ascending = false,
  }) async {
    final query = db.select(db.paymentEntries)
      ..where((tbl) => tbl.workerId.equals(workerId));

    if (startDate != null) {
      query.where((tbl) => tbl.paymentDate.isBiggerOrEqualValue(startDate));
    }
    if (endDate != null) {
      query.where((tbl) => tbl.paymentDate.isSmallerOrEqualValue(endDate));
    }

    query.orderBy([
      (tbl) => ascending
          ? OrderingTerm.asc(tbl.paymentDate)
          : OrderingTerm.desc(tbl.paymentDate),
    ]);

    final rows = await query.get();
    return rows.map(EntityMappers.paymentEntryToDomain).toList();
  }

  /// Retrieves active payments for a worker (used for live balance calculation).
  Future<List<PaymentEntry>> getActivePaymentEntriesForWorker(
    String workerId,
  ) async {
    final query = db.select(db.paymentEntries)
      ..where(
        (tbl) =>
            tbl.workerId.equals(workerId) &
            tbl.status.equals(PaymentEntryStatus.active.name),
      );

    final rows = await query.get();
    return rows.map(EntityMappers.paymentEntryToDomain).toList();
  }

  /// Watches all payments for a worker.
  Stream<List<PaymentEntry>> watchPaymentEntriesForWorker(String workerId) {
    final query = db.select(db.paymentEntries)
      ..where((tbl) => tbl.workerId.equals(workerId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.paymentDate)]);

    return query.watch().map(
      (rows) => rows.map(EntityMappers.paymentEntryToDomain).toList(),
    );
  }

  /// Retrieves recent payments for a household.
  Future<List<PaymentEntry>> getRecentPaymentEntriesForHousehold(
    String householdId, {
    int limit = 10,
  }) async {
    final query = db.select(db.paymentEntries)
      ..where((tbl) => tbl.householdId.equals(householdId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.paymentDate)])
      ..limit(limit);

    final rows = await query.get();
    return rows.map(EntityMappers.paymentEntryToDomain).toList();
  }

  /// Watches recent payments for a household.
  Stream<List<PaymentEntry>> watchRecentPaymentEntriesForHousehold(
    String householdId, {
    int limit = 10,
  }) {
    final query = db.select(db.paymentEntries)
      ..where((tbl) => tbl.householdId.equals(householdId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.paymentDate)])
      ..limit(limit);

    return query.watch().map(
      (rows) => rows.map(EntityMappers.paymentEntryToDomain).toList(),
    );
  }

  /// Watches all payments for a household.
  Stream<List<PaymentEntry>> watchAllPaymentEntriesForHousehold(
    String householdId,
  ) {
    final query = db.select(db.paymentEntries)
      ..where((tbl) => tbl.householdId.equals(householdId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.paymentDate)]);

    return query.watch().map(
      (rows) => rows.map(EntityMappers.paymentEntryToDomain).toList(),
    );
  }

  /// Retrieves all payments for a household.
  Future<List<PaymentEntry>> getAllPaymentEntriesForHousehold(
    String householdId,
  ) async {
    final query = db.select(db.paymentEntries)
      ..where((tbl) => tbl.householdId.equals(householdId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.paymentDate)]);

    final rows = await query.get();
    return rows.map(EntityMappers.paymentEntryToDomain).toList();
  }
}
