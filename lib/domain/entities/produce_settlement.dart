import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// Produce Settlement event reconciling delivered quantities and recording agreed financial terms.
class ProduceSettlement {
  final String id;
  final String householdId;
  final String merchantId;
  final DateTime settlementDate;
  final String reconciledPeriodLabel;
  final int agreedAmountPaisa;
  final ProducePaymentStatus paymentStatus;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncStatus syncStatus;
  final String clientId;

  ProduceSettlement({
    required this.id,
    required this.householdId,
    required this.merchantId,
    required this.settlementDate,
    required this.reconciledPeriodLabel,
    this.agreedAmountPaisa = 0,
    this.paymentStatus = ProducePaymentStatus.unpaid,
    this.notes,
    required this.createdAt,
    DateTime? updatedAt,
    this.syncStatus = SyncStatus.pending,
    required this.clientId,
  }) : updatedAt = updatedAt ?? createdAt {
    if (id.trim().isEmpty) {
      throw const ValidationException('Settlement ID cannot be empty');
    }
    if (householdId.trim().isEmpty) {
      throw const ValidationException('Household ID cannot be empty');
    }
    if (merchantId.trim().isEmpty) {
      throw const ValidationException('Merchant ID cannot be empty');
    }
    if (reconciledPeriodLabel.trim().isEmpty) {
      throw const ValidationException('Reconciled period label cannot be empty');
    }
    if (agreedAmountPaisa < 0) {
      throw const ValidationException('Agreed amount cannot be negative');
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

  ProduceSettlement copyWith({
    String? id,
    String? householdId,
    String? merchantId,
    DateTime? settlementDate,
    String? reconciledPeriodLabel,
    int? agreedAmountPaisa,
    ProducePaymentStatus? paymentStatus,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    SyncStatus? syncStatus,
    String? clientId,
  }) {
    return ProduceSettlement(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      merchantId: merchantId ?? this.merchantId,
      settlementDate: settlementDate ?? this.settlementDate,
      reconciledPeriodLabel:
          reconciledPeriodLabel ?? this.reconciledPeriodLabel,
      agreedAmountPaisa: agreedAmountPaisa ?? this.agreedAmountPaisa,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      clientId: clientId ?? this.clientId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is ProduceSettlement && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
