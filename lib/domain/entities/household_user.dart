import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// Represents an authorized member or owner of a household.
class HouseholdUser {
  final String id;
  final String householdId;
  final String authUid;
  final String? email;
  final String? displayName;
  final UserRole role;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SyncStatus syncStatus;

  HouseholdUser({
    required this.id,
    required this.householdId,
    required this.authUid,
    this.email,
    this.displayName,
    this.role = UserRole.member,
    this.isActive = true,
    required this.createdAt,
    DateTime? updatedAt,
    this.syncStatus = SyncStatus.pending,
  }) : updatedAt = updatedAt ?? createdAt {
    if (id.trim().isEmpty) {
      throw const ValidationException('HouseholdUser ID cannot be empty');
    }
    if (householdId.trim().isEmpty) {
      throw const ValidationException('Household ID cannot be empty');
    }
    if (authUid.trim().isEmpty) {
      throw const ValidationException('Auth UID cannot be empty');
    }
    if (this.updatedAt.millisecondsSinceEpoch <= 0) {
      throw const ValidationException(
        'updatedAt must be a valid positive timestamp',
      );
    }
  }

  HouseholdUser copyWith({
    String? id,
    String? householdId,
    String? authUid,
    String? email,
    String? displayName,
    UserRole? role,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    SyncStatus? syncStatus,
  }) {
    return HouseholdUser(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      authUid: authUid ?? this.authUid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is HouseholdUser && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
