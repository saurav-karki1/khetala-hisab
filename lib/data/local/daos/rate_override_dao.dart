import 'package:drift/drift.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_rate_override.dart';

/// Data Access Object for worker rate overrides.
class RateOverrideDao {
  final AppDatabase db;

  const RateOverrideDao(this.db);

  /// Atomically inserts a rate override and writes an audit event.
  Future<void> insertOverrideWithAudit(
    WorkerRateOverride override,
    AuditEvent audit,
  ) async {
    var effectiveOverride = override;
    if (effectiveOverride.householdId.isEmpty) {
      final worker = await (db.select(
        db.workers,
      )..where((tbl) => tbl.id.equals(override.workerId))).getSingle();
      effectiveOverride = override.copyWith(householdId: worker.householdId);
    }

    await db.transaction(() async {
      await db
          .into(db.workerRateOverrides)
          .insert(
            EntityMappers.rateOverrideToCompanion(effectiveOverride),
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

  /// Retrieves all rate overrides configured for a worker.
  Future<List<WorkerRateOverride>> getOverridesForWorker(
    String workerId,
  ) async {
    final query = db.select(db.workerRateOverrides)
      ..where((tbl) => tbl.workerId.equals(workerId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.effectiveFrom)]);

    final rows = await query.get();
    return rows.map(EntityMappers.rateOverrideToDomain).toList();
  }

  /// Retrieves all rate overrides configured for a work type.
  Future<List<WorkerRateOverride>> getOverridesForWorkType(
    String workTypeId,
  ) async {
    final query = db.select(db.workerRateOverrides)
      ..where((tbl) => tbl.workTypeId.equals(workTypeId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.effectiveFrom)]);

    final rows = await query.get();
    return rows.map(EntityMappers.rateOverrideToDomain).toList();
  }

  /// Watches all rate overrides configured for a worker.
  Stream<List<WorkerRateOverride>> watchOverridesForWorker(String workerId) {
    final query = db.select(db.workerRateOverrides)
      ..where((tbl) => tbl.workerId.equals(workerId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.effectiveFrom)]);

    return query.watch().map(
      (rows) => rows.map(EntityMappers.rateOverrideToDomain).toList(),
    );
  }

  /// Watches all rate overrides configured for a work type.
  Stream<List<WorkerRateOverride>> watchOverridesForWorkType(
    String workTypeId,
  ) {
    final query = db.select(db.workerRateOverrides)
      ..where((tbl) => tbl.workTypeId.equals(workTypeId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.effectiveFrom)]);

    return query.watch().map(
      (rows) => rows.map(EntityMappers.rateOverrideToDomain).toList(),
    );
  }
}
