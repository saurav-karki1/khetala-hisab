import 'package:drift/drift.dart';
import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/calculate_worker_balance.dart';

/// Summary of a worker's financial and transactional records.
class WorkerFinancialSummary {
  final int workEntriesCount;
  final int activeWorkEntriesCount;
  final int paymentEntriesCount;
  final int activePaymentEntriesCount;
  final int rateOverridesCount;
  final Money openingBalance;
  final Money currentBalance;

  const WorkerFinancialSummary({
    required this.workEntriesCount,
    required this.activeWorkEntriesCount,
    required this.paymentEntriesCount,
    required this.activePaymentEntriesCount,
    required this.rateOverridesCount,
    required this.openingBalance,
    required this.currentBalance,
  });

  /// True if the worker has any financial records (work entries, payments,
  /// rate overrides, non-zero opening balance, or non-zero net balance).
  bool get hasFinancialRecords =>
      workEntriesCount > 0 ||
      paymentEntriesCount > 0 ||
      rateOverridesCount > 0 ||
      !openingBalance.isZero ||
      !currentBalance.isZero;
}

/// Data Access Object for Worker profiles with transaction-safe audit logging.
class WorkerDao {
  final AppDatabase db;

  const WorkerDao(this.db);

  /// Atomically inserts a worker profile and its corresponding audit event.
  Future<void> insertWorkerWithAudit(Worker worker, AuditEvent audit) async {
    await db.transaction(() async {
      await db
          .into(db.workers)
          .insert(
            EntityMappers.workerToCompanion(worker),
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

  /// Atomically updates a worker profile and writes an audit event.
  Future<void> updateWorkerWithAudit(Worker worker, AuditEvent audit) async {
    final workerToWrite = worker.copyWith(
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );

    await db.transaction(() async {
      await (db.update(db.workers)
            ..where((tbl) => tbl.id.equals(workerToWrite.id)))
          .write(EntityMappers.workerToCompanion(workerToWrite));
      await db
          .into(db.auditEvents)
          .insert(
            EntityMappers.auditEventToCompanion(audit),
            mode: InsertMode.insertOrAbort,
          );
    });
  }

  /// Computes the complete financial history and transaction summary for a worker.
  Future<WorkerFinancialSummary> getWorkerFinancialSummary(String workerId) async {
    final worker = await getWorkerById(workerId);
    if (worker == null) {
      throw const ValidationException('Worker not found');
    }

    // Work entries
    final workQuery = db.select(db.workEntries)
      ..where((tbl) => tbl.workerId.equals(workerId));
    final workRows = await workQuery.get();
    final workEntries = workRows.map(EntityMappers.workEntryToDomain).toList();

    // Payment entries
    final paymentQuery = db.select(db.paymentEntries)
      ..where((tbl) => tbl.workerId.equals(workerId));
    final paymentRows = await paymentQuery.get();
    final paymentEntries =
        paymentRows.map(EntityMappers.paymentEntryToDomain).toList();

    // Rate overrides
    final overrideQuery = db.select(db.workerRateOverrides)
      ..where((tbl) => tbl.workerId.equals(workerId));
    final overrideRows = await overrideQuery.get();

    // Calculate current balance
    const calculateBalance = CalculateWorkerBalance();
    final balance = calculateBalance.execute(
      workerId: worker.id,
      openingBalance: worker.openingBalance,
      workEntries: workEntries,
      paymentEntries: paymentEntries,
    );

    int activeWorkCount = 0;
    for (final w in workEntries) {
      if (w.status == WorkEntryStatus.active) activeWorkCount++;
    }

    int activePaymentCount = 0;
    for (final p in paymentEntries) {
      if (p.status == PaymentEntryStatus.active) activePaymentCount++;
    }

    return WorkerFinancialSummary(
      workEntriesCount: workEntries.length,
      activeWorkEntriesCount: activeWorkCount,
      paymentEntriesCount: paymentEntries.length,
      activePaymentEntriesCount: activePaymentCount,
      rateOverridesCount: overrideRows.length,
      openingBalance: worker.openingBalance,
      currentBalance: balance.netBalance,
    );
  }

  /// Atomically archives or unarchives a worker profile and logs an audit event.
  ///
  /// INVARIANT: Archiving sets `isActive = false`, keeping all financial history
  /// completely intact. Unarchiving restores `isActive = true`.
  Future<void> archiveWorkerWithAudit(
    Worker worker,
    AuditEvent audit, {
    required bool archive,
  }) async {
    if (worker.householdId != audit.householdId) {
      throw const ValidationException('Household ID mismatch in worker archival');
    }

    final workerToWrite = worker.copyWith(
      isActive: !archive,
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );

    await db.transaction(() async {
      await (db.update(db.workers)
            ..where((tbl) => tbl.id.equals(workerToWrite.id)))
          .write(EntityMappers.workerToCompanion(workerToWrite));
      await db
          .into(db.auditEvents)
          .insert(
            EntityMappers.auditEventToCompanion(audit),
            mode: InsertMode.insertOrAbort,
          );
    });
  }

  /// Atomically deletes a worker profile with NO financial records and logs an audit event.
  ///
  /// INVARIANT: Only workers with ZERO work entries, ZERO payment entries,
  /// ZERO rate overrides, and zero opening and current balance may be permanently deleted.
  /// Any worker with financial records MUST be archived instead.
  Future<void> deleteWorkerWithAudit(
    Worker worker,
    AuditEvent audit,
  ) async {
    if (worker.householdId != audit.householdId) {
      throw const ValidationException(
        'Worker does not belong to the active household',
      );
    }

    final summary = await getWorkerFinancialSummary(worker.id);
    if (summary.hasFinancialRecords) {
      throw const ValidationException(
        'Cannot permanently delete worker with existing financial records. Use Archive instead.',
      );
    }

    await db.transaction(() async {
      // 1. Delete worker record from SQLite
      await (db.delete(db.workers)..where((tbl) => tbl.id.equals(worker.id)))
          .go();

      // 2. Insert deletion audit event (with clientId so remote sync can tombstone)
      await db
          .into(db.auditEvents)
          .insert(
            EntityMappers.auditEventToCompanion(audit),
            mode: InsertMode.insertOrAbort,
          );
    });
  }

  /// Retrieves a worker by ID.
  Future<Worker?> getWorkerById(String id) async {
    final query = db.select(db.workers)..where((tbl) => tbl.id.equals(id));
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.workerToDomain(row) : null;
  }

  /// Retrieves workers belonging to a household, optionally filtering only active ones.
  Future<List<Worker>> getWorkersForHousehold(
    String householdId, {
    bool onlyActive = false,
  }) async {
    final query = db.select(db.workers)
      ..where((tbl) => tbl.householdId.equals(householdId));
    if (onlyActive) {
      query.where((tbl) => tbl.isActive.equals(true));
    }
    query.orderBy([(tbl) => OrderingTerm.asc(tbl.name)]);

    final rows = await query.get();
    return rows.map(EntityMappers.workerToDomain).toList();
  }

  /// Watches workers belonging to a household for reactive UI streaming.
  Stream<List<Worker>> watchWorkersForHousehold(
    String householdId, {
    bool onlyActive = false,
  }) {
    final query = db.select(db.workers)
      ..where((tbl) => tbl.householdId.equals(householdId));
    if (onlyActive) {
      query.where((tbl) => tbl.isActive.equals(true));
    }
    query.orderBy([(tbl) => OrderingTerm.asc(tbl.name)]);

    return query.watch().map(
      (rows) => rows.map(EntityMappers.workerToDomain).toList(),
    );
  }
}
