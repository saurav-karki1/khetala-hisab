import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// Produce Delivery event linking a merchant to a specific delivery date.
class ProduceDelivery {
  final String id;
  final String householdId;
  final String merchantId;
  final DateTime deliveryDate;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncStatus syncStatus;
  final String clientId;

  ProduceDelivery({
    required this.id,
    required this.householdId,
    required this.merchantId,
    required this.deliveryDate,
    this.notes,
    required this.createdAt,
    DateTime? updatedAt,
    this.syncStatus = SyncStatus.pending,
    required this.clientId,
  }) : updatedAt = updatedAt ?? createdAt {
    if (id.trim().isEmpty) {
      throw const ValidationException('Delivery ID cannot be empty');
    }
    if (householdId.trim().isEmpty) {
      throw const ValidationException('Household ID cannot be empty');
    }
    if (merchantId.trim().isEmpty) {
      throw const ValidationException('Merchant ID cannot be empty');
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

  ProduceDelivery copyWith({
    String? id,
    String? householdId,
    String? merchantId,
    DateTime? deliveryDate,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    SyncStatus? syncStatus,
    String? clientId,
  }) {
    return ProduceDelivery(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      merchantId: merchantId ?? this.merchantId,
      deliveryDate: deliveryDate ?? this.deliveryDate,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      clientId: clientId ?? this.clientId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is ProduceDelivery && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
