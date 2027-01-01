import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// Represents a household or business accounting partition.
///
/// Records belong to a household to enforce household-level access scoping.
class Household {
  final String id;
  final String name;
  final String? ownerUserId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncStatus syncStatus;

  Household({
    required this.id,
    required this.name,
    this.ownerUserId,
    required this.createdAt,
    DateTime? updatedAt,
    this.syncStatus = SyncStatus.synced,
  }) : updatedAt = updatedAt ?? createdAt {
    if (id.trim().isEmpty) {
      throw const ValidationException('Household ID cannot be empty');
    }
    if (name.trim().isEmpty) {
      throw const ValidationException('Household name cannot be empty');
    }
    if (this.updatedAt.millisecondsSinceEpoch <= 0) {
      throw const ValidationException(
        'updatedAt must be a valid positive timestamp',
      );
    }
  }

  Household copyWith({
    String? id,
    String? name,
    String? ownerUserId,
    DateTime? createdAt,
    DateTime? updatedAt,
    SyncStatus? syncStatus,
  }) {
    return Household(
      id: id ?? this.id,
      name: name ?? this.name,
      ownerUserId: ownerUserId ?? this.ownerUserId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Household && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
