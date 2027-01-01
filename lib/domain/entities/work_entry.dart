import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// An immutable record of labor performed by a worker on a given date.
class WorkEntry {
  final String id;
  final String householdId;
  final String workerId;
  final String workTypeId;
  final DateTime workDate;

  /// The rate applicable at the time of entry.
  ///
  /// INVARIANT: Once recorded on a WorkEntry, this rate must NEVER be mutated
  /// or re-calculated from current or future rates.
  final Money applicableRate;

  /// Quantity or duration of work performed (in the work type's unit).
  final DecimalQuantity workAmount;

  /// Total earnings in paisa for this work record.
  ///
  /// INVARIANT: Stored at creation time and never recomputed from live rate changes.
  final Money earnings;

  /// Whether the earnings were calculated via rate or manually overridden.
  final EarningsSource earningsSource;

  /// Audit label indicating whether the work was full-day, partial-day, or manual.
  ///
  /// INVARIANT: This is strictly a label and does NOT apply automatic conversion.
  final AttendanceType attendanceType;

  final String? notes;
  final WorkEntryStatus status;
  final String? voidReason;
  final String? correctedById;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;
  final SyncStatus syncStatus;
  final String clientId;

  WorkEntry({
    required this.id,
    required this.householdId,
    required this.workerId,
    required this.workTypeId,
    required this.workDate,
    required this.applicableRate,
    required this.workAmount,
    required this.earnings,
    required this.earningsSource,
    required this.attendanceType,
    this.notes,
    this.status = WorkEntryStatus.active,
    this.voidReason,
    this.correctedById,
    required this.createdAt,
    DateTime? updatedAt,
    required this.createdBy,
    this.syncStatus = SyncStatus.pending,
    required this.clientId,
  }) : updatedAt = updatedAt ?? createdAt {
    if (id.trim().isEmpty) {
      throw const ValidationException('WorkEntry ID cannot be empty');
    }
    if (householdId.trim().isEmpty) {
      throw const ValidationException('Household ID cannot be empty');
    }
    if (workerId.trim().isEmpty) {
      throw const ValidationException('Worker ID cannot be empty');
    }
    if (workTypeId.trim().isEmpty) {
      throw const ValidationException('WorkType ID cannot be empty');
    }
    if (clientId.trim().isEmpty) {
      throw const ValidationException('Client ID cannot be empty');
    }
    if (createdBy.trim().isEmpty) {
      throw const ValidationException('CreatedBy cannot be empty');
    }
    if (applicableRate.isNegative) {
      throw const ValidationException('Applicable rate cannot be negative');
    }
    if (earnings.isNegative) {
      throw const ValidationException('Earnings cannot be negative');
    }
    if (this.updatedAt.millisecondsSinceEpoch <= 0) {
      throw const ValidationException(
        'updatedAt must be a valid positive timestamp',
      );
    }
    if (status == WorkEntryStatus.voided &&
        (voidReason == null || voidReason!.trim().isEmpty)) {
      throw const ValidationException(
        'Voided work entry requires a valid voidReason',
      );
    }
    if (status == WorkEntryStatus.corrected &&
        (correctedById == null || correctedById!.trim().isEmpty)) {
      throw const ValidationException(
        'Corrected work entry requires a correctedById reference',
      );
    }
  }

  int get applicableRatePaisa => applicableRate.inPaisa;
  int get earningsPaisa => earnings.inPaisa;
  bool get isActive => status == WorkEntryStatus.active;
  bool get isVoided => status == WorkEntryStatus.voided;
  bool get isCorrected => status == WorkEntryStatus.corrected;

  /// Creates an audited voided copy of this record with a mandatory reason.
  WorkEntry voidWithReason(String reason) {
    if (reason.trim().isEmpty) {
      throw const ValidationException('Void reason cannot be empty');
    }
    return copyWith(
      status: WorkEntryStatus.voided,
      voidReason: reason.trim(),
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );
  }

  /// Creates an audited corrected copy of this record pointing to the replacement entry.
  WorkEntry markCorrected(String replacementEntryId) {
    if (replacementEntryId.trim().isEmpty) {
      throw const ValidationException('Replacement entry ID cannot be empty');
    }
    return copyWith(
      status: WorkEntryStatus.corrected,
      correctedById: replacementEntryId.trim(),
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );
  }

  WorkEntry copyWith({
    String? id,
    String? householdId,
    String? workerId,
    String? workTypeId,
    DateTime? workDate,
    Money? applicableRate,
    DecimalQuantity? workAmount,
    Money? earnings,
    EarningsSource? earningsSource,
    AttendanceType? attendanceType,
    String? notes,
    WorkEntryStatus? status,
    String? voidReason,
    String? correctedById,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    SyncStatus? syncStatus,
    String? clientId,
  }) {
    return WorkEntry(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      workerId: workerId ?? this.workerId,
      workTypeId: workTypeId ?? this.workTypeId,
      workDate: workDate ?? this.workDate,
      applicableRate: applicableRate ?? this.applicableRate,
      workAmount: workAmount ?? this.workAmount,
      earnings: earnings ?? this.earnings,
      earningsSource: earningsSource ?? this.earningsSource,
      attendanceType: attendanceType ?? this.attendanceType,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      voidReason: voidReason ?? this.voidReason,
      correctedById: correctedById ?? this.correctedById,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      syncStatus: syncStatus ?? this.syncStatus,
      clientId: clientId ?? this.clientId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is WorkEntry && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
