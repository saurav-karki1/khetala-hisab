import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// Individual product item row within a delivery.
/// Contains quantity, unit, and an optional link to a settlement when reconciled.
class ProduceDeliveryItem {
  final String id;
  final String householdId;
  final String deliveryId;
  final String? settlementId;
  final String productName;
  final String quantity;
  final String unit;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncStatus syncStatus;
  final String clientId;

  ProduceDeliveryItem({
    required this.id,
    required this.householdId,
    required this.deliveryId,
    this.settlementId,
    required this.productName,
    required this.quantity,
    required this.unit,
    this.notes,
    required this.createdAt,
    DateTime? updatedAt,
    this.syncStatus = SyncStatus.pending,
    required this.clientId,
  }) : updatedAt = updatedAt ?? createdAt {
    if (id.trim().isEmpty) {
      throw const ValidationException('Delivery item ID cannot be empty');
    }
    if (householdId.trim().isEmpty) {
      throw const ValidationException('Household ID cannot be empty');
    }
    if (deliveryId.trim().isEmpty) {
      throw const ValidationException('Delivery ID cannot be empty');
    }
    if (productName.trim().isEmpty) {
      throw const ValidationException('Product name cannot be empty');
    }
    if (quantity.trim().isEmpty) {
      throw const ValidationException('Quantity cannot be empty');
    }
    if (unit.trim().isEmpty) {
      throw const ValidationException('Unit cannot be empty');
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

  bool get isSettled => settlementId != null && settlementId!.isNotEmpty;

  ProduceDeliveryItem copyWith({
    String? id,
    String? householdId,
    String? deliveryId,
    String? settlementId,
    bool clearSettlementId = false,
    String? productName,
    String? quantity,
    String? unit,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    SyncStatus? syncStatus,
    String? clientId,
  }) {
    return ProduceDeliveryItem(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      deliveryId: deliveryId ?? this.deliveryId,
      settlementId:
          clearSettlementId ? null : (settlementId ?? this.settlementId),
      productName: productName ?? this.productName,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      clientId: clientId ?? this.clientId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is ProduceDeliveryItem && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
