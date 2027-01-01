import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// Configurable type of agricultural work (e.g. tea picking, potato planting).
class WorkType {
  final String id;
  final String householdId;
  final String nameEn;
  final String nameNe;
  final Money defaultRate;
  final String unitLabelEn;
  final String unitLabelNe;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncStatus syncStatus;
  final String clientId;

  WorkType({
    required this.id,
    required this.householdId,
    required this.nameEn,
    required this.nameNe,
    required this.defaultRate,
    required this.unitLabelEn,
    required this.unitLabelNe,
    this.isActive = true,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.syncStatus = SyncStatus.pending,
    required this.clientId,
  }) : createdAt = createdAt ?? DateTime.utc(2026, 4, 1),
       updatedAt = updatedAt ?? (createdAt ?? DateTime.utc(2026, 4, 1)) {
    if (id.trim().isEmpty) {
      throw const ValidationException('WorkType ID cannot be empty');
    }
    if (householdId.trim().isEmpty) {
      throw const ValidationException('Household ID cannot be empty');
    }
    if (nameEn.trim().isEmpty && nameNe.trim().isEmpty) {
      throw const ValidationException('WorkType must have a name');
    }
    if (defaultRate.isNegative) {
      throw const ValidationException('Default rate cannot be negative');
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

  int get defaultRatePaisa => defaultRate.inPaisa;

  WorkType copyWith({
    String? id,
    String? householdId,
    String? nameEn,
    String? nameNe,
    Money? defaultRate,
    String? unitLabelEn,
    String? unitLabelNe,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    SyncStatus? syncStatus,
    String? clientId,
  }) {
    return WorkType(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      nameEn: nameEn ?? this.nameEn,
      nameNe: nameNe ?? this.nameNe,
      defaultRate: defaultRate ?? this.defaultRate,
      unitLabelEn: unitLabelEn ?? this.unitLabelEn,
      unitLabelNe: unitLabelNe ?? this.unitLabelNe,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      clientId: clientId ?? this.clientId,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is WorkType && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
