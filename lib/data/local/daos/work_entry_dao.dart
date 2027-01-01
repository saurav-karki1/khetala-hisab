import 'package:drift/drift.dart';
import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// Data Access Object for Work Entries.
class WorkEntryDao {
  final AppDatabase db;

  const WorkEntryDao(this.db);

  /// Atomically inserts a new work record and logs an audit event.
  Future<void> insertWorkEntryWithAudit(
    WorkEntry entry,
    AuditEvent audit,
  ) async {
    await db.transaction(() async {
      await db
          .into(db.workEntries)
          .insert(
            EntityMappers.workEntryToCompanion(entry),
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

  /// Atomically voids an active work record with an audited reason.
  ///
  /// INVARIANT: The record is NEVER deleted. Status changes to VOIDED and
  /// the voidReason is recorded.
  Future<void> voidWorkEntryWithAudit(
    WorkEntry voidedEntry,
    AuditEvent audit,
  ) async {
    if (voidedEntry.status != WorkEntryStatus.voided) {
      throw const ValidationException('WorkEntry must have status VOIDED');
    }
    if (voidedEntry.voidReason == null ||
        voidedEntry.voidReason!.trim().isEmpty) {
      throw const ValidationException('Voided work entry requires a reason');
    }

    final entryToWrite = voidedEntry.copyWith(
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );

    await db.transaction(() async {
      await (db.update(db.workEntries)
            ..where((tbl) => tbl.id.equals(entryToWrite.id)))
          .write(EntityMappers.workEntryToCompanion(entryToWrite));
      await db
          .into(db.auditEvents)
          .insert(
            EntityMappers.auditEventToCompanion(audit),
            mode: InsertMode.insertOrAbort,
          );
    });
  }

  /// Atomically corrects a work record by creating a replacement entry and
  /// marking the original record as CORRECTED.
  Future<void> correctWorkEntryWithAudit({
    required WorkEntry correctedOriginal,
    required WorkEntry replacement,
    required AuditEvent audit,
  }) async {
    if (correctedOriginal.status != WorkEntryStatus.corrected) {
      throw const ValidationException(
        'Original entry must have status CORRECTED',
      );
    }
    if (correctedOriginal.correctedById != replacement.id) {
      throw const ValidationException('Original must point to replacement ID');
    }

    final originalToWrite = correctedOriginal.copyWith(
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );
    final replacementToWrite = replacement.copyWith(
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );

    await db.transaction(() async {
      // 1. Insert the new replacement record
      await db
          .into(db.workEntries)
          .insert(
            EntityMappers.workEntryToCompanion(replacementToWrite),
            mode: InsertMode.insertOrAbort,
          );

      // 2. Update the original record as CORRECTED
      await (db.update(db.workEntries)
            ..where((tbl) => tbl.id.equals(originalToWrite.id)))
          .write(EntityMappers.workEntryToCompanion(originalToWrite));

      // 3. Write the audit event
      await db
          .into(db.auditEvents)
          .insert(
            EntityMappers.auditEventToCompanion(audit),
            mode: InsertMode.insertOrAbort,
          );
    });
  }

  /// Retrieves a work entry by ID.
  Future<WorkEntry?> getWorkEntryById(String id) async {
    final query = db.select(db.workEntries)..where((tbl) => tbl.id.equals(id));
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.workEntryToDomain(row) : null;
  }

  /// Retrieves work entries for a worker, ordered chronologically.
  Future<List<WorkEntry>> getWorkEntriesForWorker(
    String workerId, {
    DateTime? startDate,
    DateTime? endDate,
    bool ascending = false,
  }) async {
    final query = db.select(db.workEntries)
      ..where((tbl) => tbl.workerId.equals(workerId));

    if (startDate != null) {
      query.where((tbl) => tbl.workDate.isBiggerOrEqualValue(startDate));
    }
    if (endDate != null) {
      query.where((tbl) => tbl.workDate.isSmallerOrEqualValue(endDate));
    }

    query.orderBy([
      (tbl) => ascending
          ? OrderingTerm.asc(tbl.workDate)
          : OrderingTerm.desc(tbl.workDate),
    ]);

    final rows = await query.get();
    return rows.map(EntityMappers.workEntryToDomain).toList();
  }

  /// Retrieves active work entries for a worker (used for live balance calculation).
  Future<List<WorkEntry>> getActiveWorkEntriesForWorker(String workerId) async {
    final query = db.select(db.workEntries)
      ..where(
        (tbl) =>
            tbl.workerId.equals(workerId) &
            tbl.status.equals(WorkEntryStatus.active.name),
      );

    final rows = await query.get();
    return rows.map(EntityMappers.workEntryToDomain).toList();
  }

  /// Watches all work entries for a worker.
  Stream<List<WorkEntry>> watchWorkEntriesForWorker(String workerId) {
    final query = db.select(db.workEntries)
      ..where((tbl) => tbl.workerId.equals(workerId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.workDate)]);

    return query.watch().map(
      (rows) => rows.map(EntityMappers.workEntryToDomain).toList(),
    );
  }

  /// Retrieves recent work entries for a household.
  Future<List<WorkEntry>> getRecentWorkEntriesForHousehold(
    String householdId, {
    int limit = 10,
  }) async {
    final query = db.select(db.workEntries)
      ..where((tbl) => tbl.householdId.equals(householdId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.workDate)])
      ..limit(limit);

    final rows = await query.get();
    return rows.map(EntityMappers.workEntryToDomain).toList();
  }

  /// Watches recent work entries for a household.
  Stream<List<WorkEntry>> watchRecentWorkEntriesForHousehold(
    String householdId, {
    int limit = 10,
  }) {
    final query = db.select(db.workEntries)
      ..where((tbl) => tbl.householdId.equals(householdId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.workDate)])
      ..limit(limit);

    return query.watch().map(
      (rows) => rows.map(EntityMappers.workEntryToDomain).toList(),
    );
  }

  /// Watches all work entries for a household.
  Stream<List<WorkEntry>> watchAllWorkEntriesForHousehold(String householdId) {
    final query = db.select(db.workEntries)
      ..where((tbl) => tbl.householdId.equals(householdId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.workDate)]);

    return query.watch().map(
      (rows) => rows.map(EntityMappers.workEntryToDomain).toList(),
    );
  }

  /// Retrieves all work entries for a household.
  Future<List<WorkEntry>> getAllWorkEntriesForHousehold(
    String householdId,
  ) async {
    final query = db.select(db.workEntries)
      ..where((tbl) => tbl.householdId.equals(householdId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.workDate)]);

    final rows = await query.get();
    return rows.map(EntityMappers.workEntryToDomain).toList();
  }
}
