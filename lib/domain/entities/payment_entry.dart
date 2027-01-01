import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// An audited record in the worker's payment ledger.
class PaymentEntry {
  final String id;
  final String householdId;
  final String workerId;
  final DateTime paymentDate;

  /// The payment amount.
  ///
  /// INVARIANT: Payment amounts must always be strictly positive (> 0).
  /// Advances and negative balances are represented by payment type or balance sign.
  final Money amount;

  final PaymentType paymentType;
  final String? notes;
  final PaymentEntryStatus status;
  final String? voidReason;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;
  final SyncStatus syncStatus;
  final String clientId;

  PaymentEntry({
    required this.id,
    required this.householdId,
    required this.workerId,
    required this.paymentDate,
    required this.amount,
    required this.paymentType,
    this.notes,
    this.status = PaymentEntryStatus.active,
    this.voidReason,
    required this.createdAt,
    DateTime? updatedAt,
    required this.createdBy,
    this.syncStatus = SyncStatus.pending,
    required this.clientId,
  }) : updatedAt = updatedAt ?? createdAt {
    if (id.trim().isEmpty) {
      throw const ValidationException('PaymentEntry ID cannot be empty');
    }
    if (householdId.trim().isEmpty) {
      throw const ValidationException('Household ID cannot be empty');
    }
    if (workerId.trim().isEmpty) {
      throw const ValidationException('Worker ID cannot be empty');
    }
    if (clientId.trim().isEmpty) {
      throw const ValidationException('Client ID cannot be empty');
    }
    if (createdBy.trim().isEmpty) {
      throw const ValidationException('CreatedBy cannot be empty');
    }
    if (amount.inPaisa <= 0) {
      throw const ValidationException(
        'Payment amount must be strictly greater than zero',
      );
    }
    if (this.updatedAt.millisecondsSinceEpoch <= 0) {
      throw const ValidationException(
        'updatedAt must be a valid positive timestamp',
      );
    }
    if (status == PaymentEntryStatus.voided &&
        (voidReason == null || voidReason!.trim().isEmpty)) {
      throw const ValidationException(
        'Voided payment entry requires a valid voidReason',
      );
    }
  }

  int get amountPaisa => amount.inPaisa;
  bool get isActive => status == PaymentEntryStatus.active;
  bool get isVoided => status == PaymentEntryStatus.voided;

  /// Creates an audited voided copy of this payment record with a mandatory reason.
  PaymentEntry voidWithReason(String reason) {
    if (reason.trim().isEmpty) {
      throw const ValidationException('Void reason cannot be empty');
    }
    return copyWith(
      status: PaymentEntryStatus.voided,
      voidReason: reason.trim(),
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );
  }

  PaymentEntry copyWith({
    String? id,
    String? householdId,
    String? workerId,
    DateTime? paymentDate,
    Money? amount,
    PaymentType? paymentType,
    String? notes,
    PaymentEntryStatus? status,
    String? voidReason,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    SyncStatus? syncStatus,
    String? clientId,
  }) {
    return PaymentEntry(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      workerId: workerId ?? this.workerId,
      paymentDate: paymentDate ?? this.paymentDate,
      amount: amount ?? this.amount,
      paymentType: paymentType ?? this.paymentType,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      voidReason: voidReason ?? this.voidReason,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      syncStatus: syncStatus ?? this.syncStatus,
      clientId: clientId ?? this.clientId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is PaymentEntry && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
