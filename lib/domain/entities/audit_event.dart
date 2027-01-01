import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// The specific accounting or administrative action being audited.
enum AuditAction {
  create,
  voidAction,
  correct,
  importRestore,
  syncConflict,
  householdLinked,
  archiveAction,
  restoreAction,
  deleteAction,
}

/// An immutable, append-only record of an important change in the financial ledger.
class AuditEvent {
  final String id;
  final String householdId;
  final String entityType;
  final String entityId;
  final AuditAction action;
  final String performedBy;
  final DateTime timestamp;
  final String? beforeSnapshot;
  final String? afterSnapshot;
  final SyncStatus syncStatus;

  AuditEvent({
    required this.id,
    required this.householdId,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.performedBy,
    required this.timestamp,
    this.beforeSnapshot,
    this.afterSnapshot,
    this.syncStatus = SyncStatus.pending,
  }) {
    if (id.trim().isEmpty) {
      throw const ValidationException('AuditEvent ID cannot be empty');
    }
    if (householdId.trim().isEmpty) {
      throw const ValidationException('Household ID cannot be empty');
    }
    if (entityType.trim().isEmpty) {
      throw const ValidationException('Entity type cannot be empty');
    }
    if (entityId.trim().isEmpty) {
      throw const ValidationException('Entity ID cannot be empty');
    }
    if (performedBy.trim().isEmpty) {
      throw const ValidationException('Performed by user ID cannot be empty');
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is AuditEvent && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
