import 'package:drift/drift.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';

/// Data Access Object for append-only Audit Events.
class AuditEventDao {
  final AppDatabase db;

  const AuditEventDao(this.db);

  /// Appends an audit event to the ledger.
  Future<void> insertAuditEvent(AuditEvent audit) async {
    await db
        .into(db.auditEvents)
        .insert(
          EntityMappers.auditEventToCompanion(audit),
          mode: InsertMode.insertOrAbort,
        );
  }

  /// Retrieves the complete audit history for a specific entity ID.
  Future<List<AuditEvent>> getAuditEventsForEntity(String entityId) async {
    final query = db.select(db.auditEvents)
      ..where((tbl) => tbl.entityId.equals(entityId))
      ..orderBy([(tbl) => OrderingTerm.asc(tbl.timestamp)]);

    final rows = await query.get();
    return rows.map(EntityMappers.auditEventToDomain).toList();
  }

  /// Retrieves audit events for a household, ordered most recent first.
  Future<List<AuditEvent>> getAuditEventsForHousehold(
    String householdId, {
    int? limit,
  }) async {
    final query = db.select(db.auditEvents)
      ..where((tbl) => tbl.householdId.equals(householdId))
      ..orderBy([(tbl) => OrderingTerm.desc(tbl.timestamp)]);

    if (limit != null) {
      query.limit(limit);
    }

    final rows = await query.get();
    return rows.map(EntityMappers.auditEventToDomain).toList();
  }
}
