import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// Worker-specific rate override for a specific work type.
class WorkerRateOverride {
  final String id;
  final String householdId;
  final String workerId;
  final String workTypeId;
  final Money rate;
  final DateTime effectiveFrom;
  final DateTime? effectiveTo;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncStatus syncStatus;
  final String clientId;

  WorkerRateOverride({
    required this.id,
    String? householdId,
    required this.workerId,
    required this.workTypeId,
    required this.rate,
    required this.effectiveFrom,
    this.effectiveTo,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.syncStatus = SyncStatus.pending,
    required this.clientId,
  }) : householdId = householdId ?? '',
       createdAt = createdAt ?? effectiveFrom,
       updatedAt = updatedAt ?? (createdAt ?? effectiveFrom) {
    if (id.trim().isEmpty) {
      throw const ValidationException('Override ID cannot be empty');
    }
    if (workerId.trim().isEmpty) {
      throw const ValidationException('Worker ID cannot be empty');
    }
    if (workTypeId.trim().isEmpty) {
      throw const ValidationException('WorkType ID cannot be empty');
    }
    if (rate.isNegative) {
      throw const ValidationException('Override rate cannot be negative');
    }
    if (effectiveTo != null && effectiveTo!.isBefore(effectiveFrom)) {
      throw const ValidationException(
        'effectiveTo cannot be before effectiveFrom',
      );
    }
    if (this.createdAt.millisecondsSinceEpoch <= 0) {
      throw const ValidationException(
        'createdAt must be a valid positive timestamp',
      );
    }
    if (this.updatedAt.millisecondsSinceEpoch <= 0) {
      throw const ValidationException(
        'updatedAt must be a valid positive timestamp',
      );
    }
  }

  int get ratePaisa => rate.inPaisa;

  WorkerRateOverride copyWith({
    String? id,
    String? householdId,
    String? workerId,
    String? workTypeId,
    Money? rate,
    DateTime? effectiveFrom,
    DateTime? effectiveTo,
    DateTime? createdAt,
    DateTime? updatedAt,
    SyncStatus? syncStatus,
    String? clientId,
  }) {
    return WorkerRateOverride(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      workerId: workerId ?? this.workerId,
      workTypeId: workTypeId ?? this.workTypeId,
      rate: rate ?? this.rate,
      effectiveFrom: effectiveFrom ?? this.effectiveFrom,
      effectiveTo: effectiveTo ?? this.effectiveTo,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      clientId: clientId ?? this.clientId,
    );
  }

  /// Determines whether this override is active on the given calendar [date].
  bool isEffectiveOn(DateTime date) {
    final targetDate = DateTime.utc(date.year, date.month, date.day);
    final fromDate = DateTime.utc(
      effectiveFrom.year,
      effectiveFrom.month,
      effectiveFrom.day,
    );
    if (targetDate.isBefore(fromDate)) return false;

    if (effectiveTo != null) {
      final toDate = DateTime.utc(
        effectiveTo!.year,
        effectiveTo!.month,
        effectiveTo!.day,
      );
      if (targetDate.isAfter(toDate)) return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is WorkerRateOverride && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
