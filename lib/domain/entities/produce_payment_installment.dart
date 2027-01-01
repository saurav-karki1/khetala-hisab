import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// Individual payment installment received against a produce settlement.
class ProducePaymentInstallment {
  final String id;
  final String householdId;
  final String settlementId;
  final DateTime paymentDate;
  final int amountPaisa;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncStatus syncStatus;
  final String clientId;

  ProducePaymentInstallment({
    required this.id,
    required this.householdId,
    required this.settlementId,
    required this.paymentDate,
    required this.amountPaisa,
    this.notes,
    required this.createdAt,
    DateTime? updatedAt,
    this.syncStatus = SyncStatus.pending,
    required this.clientId,
  }) : updatedAt = updatedAt ?? createdAt {
    if (id.trim().isEmpty) {
      throw const ValidationException('Installment ID cannot be empty');
    }
    if (householdId.trim().isEmpty) {
      throw const ValidationException('Household ID cannot be empty');
    }
    if (settlementId.trim().isEmpty) {
      throw const ValidationException('Settlement ID cannot be empty');
    }
    if (amountPaisa <= 0) {
      throw const ValidationException(
        'Installment amount must be strictly positive (> 0)',
      );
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

  ProducePaymentInstallment copyWith({
    String? id,
    String? householdId,
    String? settlementId,
    DateTime? paymentDate,
    int? amountPaisa,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    SyncStatus? syncStatus,
    String? clientId,
  }) {
    return ProducePaymentInstallment(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      settlementId: settlementId ?? this.settlementId,
      paymentDate: paymentDate ?? this.paymentDate,
      amountPaisa: amountPaisa ?? this.amountPaisa,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      clientId: clientId ?? this.clientId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProducePaymentInstallment && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
