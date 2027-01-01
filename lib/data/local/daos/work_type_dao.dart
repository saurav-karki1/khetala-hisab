import 'package:drift/drift.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// Data Access Object for agricultural work categories.
class WorkTypeDao {
  final AppDatabase db;

  const WorkTypeDao(this.db);

  /// Atomically inserts a work type and its corresponding audit event.
  Future<void> insertWorkTypeWithAudit(
    WorkType workType,
    AuditEvent audit,
  ) async {
    await db.transaction(() async {
      await db
          .into(db.workTypes)
          .insert(
            EntityMappers.workTypeToCompanion(workType),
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

  /// Atomically updates a work type and logs an audit event.
  Future<void> updateWorkTypeWithAudit(
    WorkType workType,
    AuditEvent audit,
  ) async {
    final workTypeToWrite = workType.copyWith(
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );

    await db.transaction(() async {
      await (db.update(db.workTypes)
            ..where((tbl) => tbl.id.equals(workTypeToWrite.id)))
          .write(EntityMappers.workTypeToCompanion(workTypeToWrite));
      await db
          .into(db.auditEvents)
          .insert(
            EntityMappers.auditEventToCompanion(audit),
            mode: InsertMode.insertOrAbort,
          );
    });
  }

  /// Retrieves a work type by ID.
  Future<WorkType?> getWorkTypeById(String id) async {
    final query = db.select(db.workTypes)..where((tbl) => tbl.id.equals(id));
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.workTypeToDomain(row) : null;
  }

  /// Retrieves all work types for a household.
  Future<List<WorkType>> getWorkTypesForHousehold(
    String householdId, {
    bool onlyActive = false,
  }) async {
    final query = db.select(db.workTypes)
      ..where((tbl) => tbl.householdId.equals(householdId));
    if (onlyActive) {
      query.where((tbl) => tbl.isActive.equals(true));
    }
    query.orderBy([(tbl) => OrderingTerm.asc(tbl.nameEn)]);

    final rows = await query.get();
    return rows.map(EntityMappers.workTypeToDomain).toList();
  }

  /// Watches work types for reactive UI updates.
  Stream<List<WorkType>> watchWorkTypesForHousehold(
    String householdId, {
    bool onlyActive = false,
  }) {
    final query = db.select(db.workTypes)
      ..where((tbl) => tbl.householdId.equals(householdId));
    if (onlyActive) {
      query.where((tbl) => tbl.isActive.equals(true));
    }
    query.orderBy([(tbl) => OrderingTerm.asc(tbl.nameEn)]);

    return query.watch().map(
      (rows) => rows.map(EntityMappers.workTypeToDomain).toList(),
    );
  }
}
