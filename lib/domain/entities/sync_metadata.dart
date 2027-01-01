import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';

/// Status of the local synchronization engine.
enum SyncEngineStatus { idle, success, partial, failed, quotaExceeded }

/// Represents per-device synchronization metadata and watermark.
class SyncMetadata {
  final String id;
  final String householdId;
  final String deviceId;
  final DateTime? lastSyncAt;
  final SyncEngineStatus lastSyncStatus;
  final int pendingCount;
  final String? lastError;
  final DateTime updatedAt;

  SyncMetadata({
    required this.id,
    required this.householdId,
    required this.deviceId,
    this.lastSyncAt,
    this.lastSyncStatus = SyncEngineStatus.idle,
    this.pendingCount = 0,
    this.lastError,
    required this.updatedAt,
  }) {
    if (id.trim().isEmpty) {
      throw const ValidationException('SyncMetadata ID cannot be empty');
    }
    if (householdId.trim().isEmpty) {
      throw const ValidationException('Household ID cannot be empty');
    }
    if (deviceId.trim().isEmpty) {
      throw const ValidationException('Device ID cannot be empty');
    }
    if (pendingCount < 0) {
      throw const ValidationException('Pending count cannot be negative');
    }
    if (updatedAt.millisecondsSinceEpoch <= 0) {
      throw const ValidationException(
        'updatedAt must be a valid positive timestamp',
      );
    }
  }

  SyncMetadata copyWith({
    String? id,
    String? householdId,
    String? deviceId,
    DateTime? lastSyncAt,
    SyncEngineStatus? lastSyncStatus,
    int? pendingCount,
    String? lastError,
    DateTime? updatedAt,
  }) {
    return SyncMetadata(
      id: id ?? this.id,
      householdId: householdId ?? this.householdId,
      deviceId: deviceId ?? this.deviceId,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      lastSyncStatus: lastSyncStatus ?? this.lastSyncStatus,
      pendingCount: pendingCount ?? this.pendingCount,
      lastError: lastError ?? this.lastError,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is SyncMetadata && other.id == id);

  @override
  int get hashCode => id.hashCode;
}
