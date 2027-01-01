import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// Produce Merchant entity representing a buyer/merchant for farm produce.
class ProduceMerchant {
  final String id;
  final String householdId;
  final String name;
  final String? notes;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncStatus syncStatus;
  final String clientId;

  ProduceMerchant({
    required this.id,
    required this.householdId,
    required this.name,
    this.notes,
    this.isActive = true,
    required this.createdAt,
    DateTime? updatedAt,
    this.syncStatus = SyncStatus.pending,
    required this.clientId,
  }) : updatedAt = updatedAt ?? createdAt {
    if (id.trim().isEmpty) {
      throw const ValidationException('Merchant ID cannot be empty');
    }
    if (householdId.trim().isEmpty) {
      throw const ValidationException('Household ID cannot be empty');
    }
    if (name.trim().isEmpty) {
      throw const ValidationException('Merchant name cannot be empty');
    }
    if (clientId.trim().isEmpty) {
      throw const ValidationException('Client ID cannot be empty');
    }
    if (this.updatedAt.millisecondsSinceEpoch <= 0) {
      throw const ValidationException(
        'updatedAt must be a valid positive timestamp',
      );
    }
  }

  ProduceMerchant copyWith({
    String? id,
    String? householdId,
    String? name,
    String? notes,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    SyncStatus? syncStatus,
    String? clientId,
  }) {
    return ProduceMerchant(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      name: name ?? this.name,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      clientId: clientId ?? this.clientId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is ProduceMerchant && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
