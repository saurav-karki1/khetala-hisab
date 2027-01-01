/// Serialisation model for a complete Digital Khetala Hisab-Kitab backup.
///
/// Monetary amounts are stored as integer paisa strings to guarantee exact
/// round-trip precision. [DecimalQuantity] work amounts are stored as their
/// canonical string form (e.g. "1.5"). DateTime values use ISO 8601 UTC.
///
/// BACKUP FORMAT VERSION HISTORY
/// ┌─────────┬───────────────────────────────────────────────────┐
/// │ Version │ Changes                                           │
/// ├─────────┼───────────────────────────────────────────────────┤
/// │    1    │ Initial schema — all Phase 2 entities included    │
/// └─────────┴───────────────────────────────────────────────────┘
library;

/// The single supported format version for this backup envelope.
const int kBackupFormatVersion = 1;

/// Top-level backup payload.
///
/// The [checksum] is a SHA-256 hex digest of the canonical UTF-8 JSON string
/// of the [BackupPayload.records] object alone (not the entire file — see
/// [BackupSerializer.computePayloadChecksum]).
class BackupPayload {
  final int formatVersion;
  final int schemaVersion;
  final String exportedAt; // ISO 8601 UTC
  final String householdId;
  final String checksum; // "sha256:<hex>"
  final BackupRecords records;

  const BackupPayload({
    required this.formatVersion,
    required this.schemaVersion,
    required this.exportedAt,
    required this.householdId,
    required this.checksum,
    required this.records,
  });

  Map<String, dynamic> toJson() => {
    'format_version': formatVersion,
    'schema_version': schemaVersion,
    'exported_at': exportedAt,
    'household_id': householdId,
    'checksum': checksum,
    'records': records.toJson(),
  };

  factory BackupPayload.fromJson(Map<String, dynamic> json) {
    return BackupPayload(
      formatVersion: json['format_version'] as int,
      schemaVersion: json['schema_version'] as int,
      exportedAt: json['exported_at'] as String,
      householdId: json['household_id'] as String,
      checksum: json['checksum'] as String,
      records: BackupRecords.fromJson(json['records'] as Map<String, dynamic>),
    );
  }
}

/// The data payload whose canonical JSON is used to compute the checksum.
class BackupRecords {
  final List<HouseholdBackup> households;
  final List<WorkerBackup> workers;
  final List<WorkTypeBackup> workTypes;
  final List<WorkerRateOverrideBackup> workerRateOverrides;
  final List<WorkEntryBackup> workEntries;
  final List<PaymentEntryBackup> paymentEntries;
  final List<AuditEventBackup> auditEvents;

  const BackupRecords({
    required this.households,
    required this.workers,
    required this.workTypes,
    required this.workerRateOverrides,
    required this.workEntries,
    required this.paymentEntries,
    required this.auditEvents,
  });

  int get totalRecordCount =>
      households.length +
      workers.length +
      workTypes.length +
      workerRateOverrides.length +
      workEntries.length +
      paymentEntries.length +
      auditEvents.length;

  Map<String, dynamic> toJson() => {
    'households': households.map((e) => e.toJson()).toList(),
    'workers': workers.map((e) => e.toJson()).toList(),
    'work_types': workTypes.map((e) => e.toJson()).toList(),
    'worker_rate_overrides': workerRateOverrides
        .map((e) => e.toJson())
        .toList(),
    'work_entries': workEntries.map((e) => e.toJson()).toList(),
    'payment_entries': paymentEntries.map((e) => e.toJson()).toList(),
    'audit_events': auditEvents.map((e) => e.toJson()).toList(),
  };

  factory BackupRecords.fromJson(Map<String, dynamic> json) {
    return BackupRecords(
      households: (json['households'] as List<dynamic>? ?? [])
          .map((e) => HouseholdBackup.fromJson(e as Map<String, dynamic>))
          .toList(),
      workers: (json['workers'] as List<dynamic>? ?? [])
          .map((e) => WorkerBackup.fromJson(e as Map<String, dynamic>))
          .toList(),
      workTypes: (json['work_types'] as List<dynamic>? ?? [])
          .map((e) => WorkTypeBackup.fromJson(e as Map<String, dynamic>))
          .toList(),
      workerRateOverrides:
          (json['worker_rate_overrides'] as List<dynamic>? ?? [])
              .map(
                (e) => WorkerRateOverrideBackup.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList(),
      workEntries: (json['work_entries'] as List<dynamic>? ?? [])
          .map((e) => WorkEntryBackup.fromJson(e as Map<String, dynamic>))
          .toList(),
      paymentEntries: (json['payment_entries'] as List<dynamic>? ?? [])
          .map((e) => PaymentEntryBackup.fromJson(e as Map<String, dynamic>))
          .toList(),
      auditEvents: (json['audit_events'] as List<dynamic>? ?? [])
          .map((e) => AuditEventBackup.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class HouseholdBackup {
  final String id;
  final String name;
  final String? ownerUserId;
  final String createdAt;
  final String? updatedAt;
  final String? syncStatus;

  const HouseholdBackup({
    required this.id,
    required this.name,
    this.ownerUserId,
    required this.createdAt,
    this.updatedAt,
    this.syncStatus,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'owner_user_id': ownerUserId,
    'created_at': createdAt,
    if (updatedAt != null) 'updated_at': updatedAt,
    if (syncStatus != null) 'sync_status': syncStatus,
  };

  factory HouseholdBackup.fromJson(Map<String, dynamic> json) =>
      HouseholdBackup(
        id: json['id'] as String,
        name: json['name'] as String,
        ownerUserId: json['owner_user_id'] as String?,
        createdAt: json['created_at'] as String,
        updatedAt: json['updated_at'] as String?,
        syncStatus: json['sync_status'] as String?,
      );
}

class WorkerBackup {
  final String id;
  final String householdId;
  final String name;
  final String? phone;
  final String? address;

  /// Opening balance stored as integer paisa string (no floating-point loss).
  final String openingBalancePaisa;

  final bool isActive;
  final String createdAt;
  final String? updatedAt;
  final String syncStatus;
  final String clientId;

  const WorkerBackup({
    required this.id,
    required this.householdId,
    required this.name,
    this.phone,
    this.address,
    required this.openingBalancePaisa,
    required this.isActive,
    required this.createdAt,
    this.updatedAt,
    required this.syncStatus,
    required this.clientId,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'household_id': householdId,
    'name': name,
    'phone': phone,
    if (address != null) 'address': address,
    'opening_balance_paisa': openingBalancePaisa,
    'is_active': isActive,
    'created_at': createdAt,
    if (updatedAt != null) 'updated_at': updatedAt,
    'sync_status': syncStatus,
    'client_id': clientId,
  };

  factory WorkerBackup.fromJson(Map<String, dynamic> json) => WorkerBackup(
    id: json['id'] as String,
    householdId: json['household_id'] as String,
    name: json['name'] as String,
    phone: json['phone'] as String?,
    address: json['address'] as String?,
    openingBalancePaisa: (json['opening_balance_paisa'] as Object).toString(),
    isActive: json['is_active'] as bool,
    createdAt: json['created_at'] as String,
    updatedAt: json['updated_at'] as String?,
    syncStatus: json['sync_status'] as String,
    clientId: json['client_id'] as String,
  );
}

class WorkTypeBackup {
  final String id;
  final String householdId;
  final String nameEn;
  final String nameNe;

  /// Default rate stored as integer paisa string.
  final String defaultRatePaisa;

  final String unitLabelEn;
  final String unitLabelNe;
  final bool isActive;
  final String? createdAt;
  final String? updatedAt;
  final String syncStatus;
  final String clientId;

  const WorkTypeBackup({
    required this.id,
    required this.householdId,
    required this.nameEn,
    required this.nameNe,
    required this.defaultRatePaisa,
    required this.unitLabelEn,
    required this.unitLabelNe,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
    required this.syncStatus,
    required this.clientId,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'household_id': householdId,
    'name_en': nameEn,
    'name_ne': nameNe,
    'default_rate_paisa': defaultRatePaisa,
    'unit_label_en': unitLabelEn,
    'unit_label_ne': unitLabelNe,
    'is_active': isActive,
    if (createdAt != null) 'created_at': createdAt,
    if (updatedAt != null) 'updated_at': updatedAt,
    'sync_status': syncStatus,
    'client_id': clientId,
  };

  factory WorkTypeBackup.fromJson(Map<String, dynamic> json) => WorkTypeBackup(
    id: json['id'] as String,
    householdId: json['household_id'] as String,
    nameEn: json['name_en'] as String,
    nameNe: json['name_ne'] as String,
    defaultRatePaisa: (json['default_rate_paisa'] as Object).toString(),
    unitLabelEn: json['unit_label_en'] as String,
    unitLabelNe: json['unit_label_ne'] as String,
    isActive: json['is_active'] as bool,
    createdAt: json['created_at'] as String?,
    updatedAt: json['updated_at'] as String?,
    syncStatus: json['sync_status'] as String,
    clientId: json['client_id'] as String,
  );
}

class WorkerRateOverrideBackup {
  final String id;
  final String? householdId;
  final String workerId;
  final String workTypeId;

  /// Override rate stored as integer paisa string.
  final String ratePaisa;

  final String effectiveFrom;
  final String? effectiveTo;
  final String? createdAt;
  final String? updatedAt;
  final String syncStatus;
  final String clientId;

  const WorkerRateOverrideBackup({
    required this.id,
    this.householdId,
    required this.workerId,
    required this.workTypeId,
    required this.ratePaisa,
    required this.effectiveFrom,
    this.effectiveTo,
    this.createdAt,
    this.updatedAt,
    required this.syncStatus,
    required this.clientId,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    if (householdId != null) 'household_id': householdId,
    'worker_id': workerId,
    'work_type_id': workTypeId,
    'rate_paisa': ratePaisa,
    'effective_from': effectiveFrom,
    'effective_to': effectiveTo,
    if (createdAt != null) 'created_at': createdAt,
    if (updatedAt != null) 'updated_at': updatedAt,
    'sync_status': syncStatus,
    'client_id': clientId,
  };

  factory WorkerRateOverrideBackup.fromJson(Map<String, dynamic> json) =>
      WorkerRateOverrideBackup(
        id: json['id'] as String,
        householdId: json['household_id'] as String?,
        workerId: json['worker_id'] as String,
        workTypeId: json['work_type_id'] as String,
        ratePaisa: (json['rate_paisa'] as Object).toString(),
        effectiveFrom: json['effective_from'] as String,
        effectiveTo: json['effective_to'] as String?,
        createdAt: json['created_at'] as String?,
        updatedAt: json['updated_at'] as String?,
        syncStatus: json['sync_status'] as String,
        clientId: json['client_id'] as String,
      );
}

class WorkEntryBackup {
  final String id;
  final String householdId;
  final String workerId;
  final String workTypeId;
  final String workDate;

  /// Applicable rate at time of entry — immutable historical field, paisa string.
  final String applicableRatePaisa;

  /// Raw work amount as decimal string (e.g. "1.5").
  final String workAmount;

  /// Earnings at time of entry — immutable historical field, paisa string.
  final String earningsPaisa;

  final String earningsSource;
  final String attendanceType;
  final String? notes;
  final String status;
  final String? voidReason;
  final String? correctedById;
  final String createdAt;
  final String? updatedAt;
  final String createdBy;
  final String syncStatus;
  final String clientId;

  const WorkEntryBackup({
    required this.id,
    required this.householdId,
    required this.workerId,
    required this.workTypeId,
    required this.workDate,
    required this.applicableRatePaisa,
    required this.workAmount,
    required this.earningsPaisa,
    required this.earningsSource,
    required this.attendanceType,
    this.notes,
    required this.status,
    this.voidReason,
    this.correctedById,
    required this.createdAt,
    this.updatedAt,
    required this.createdBy,
    required this.syncStatus,
    required this.clientId,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'household_id': householdId,
    'worker_id': workerId,
    'work_type_id': workTypeId,
    'work_date': workDate,
    'applicable_rate_paisa': applicableRatePaisa,
    'work_amount': workAmount,
    'earnings_paisa': earningsPaisa,
    'earnings_source': earningsSource,
    'attendance_type': attendanceType,
    'notes': notes,
    'status': status,
    'void_reason': voidReason,
    'corrected_by_id': correctedById,
    'created_at': createdAt,
    if (updatedAt != null) 'updated_at': updatedAt,
    'created_by': createdBy,
    'sync_status': syncStatus,
    'client_id': clientId,
  };

  factory WorkEntryBackup.fromJson(Map<String, dynamic> json) =>
      WorkEntryBackup(
        id: json['id'] as String,
        householdId: json['household_id'] as String,
        workerId: json['worker_id'] as String,
        workTypeId: json['work_type_id'] as String,
        workDate: json['work_date'] as String,
        applicableRatePaisa: (json['applicable_rate_paisa'] as Object)
            .toString(),
        workAmount: json['work_amount'] as String,
        earningsPaisa: (json['earnings_paisa'] as Object).toString(),
        earningsSource: json['earnings_source'] as String,
        attendanceType: json['attendance_type'] as String,
        notes: json['notes'] as String?,
        status: json['status'] as String,
        voidReason: json['void_reason'] as String?,
        correctedById: json['corrected_by_id'] as String?,
        createdAt: json['created_at'] as String,
        updatedAt: json['updated_at'] as String?,
        createdBy: json['created_by'] as String,
        syncStatus: json['sync_status'] as String,
        clientId: json['client_id'] as String,
      );
}

class PaymentEntryBackup {
  final String id;
  final String householdId;
  final String workerId;
  final String paymentDate;

  /// Amount stored as integer paisa string.
  final String amountPaisa;

  final String paymentType;
  final String? notes;
  final String status;
  final String? voidReason;
  final String createdAt;
  final String? updatedAt;
  final String createdBy;
  final String syncStatus;
  final String clientId;

  const PaymentEntryBackup({
    required this.id,
    required this.householdId,
    required this.workerId,
    required this.paymentDate,
    required this.amountPaisa,
    required this.paymentType,
    this.notes,
    required this.status,
    this.voidReason,
    required this.createdAt,
    this.updatedAt,
    required this.createdBy,
    required this.syncStatus,
    required this.clientId,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'household_id': householdId,
    'worker_id': workerId,
    'payment_date': paymentDate,
    'amount_paisa': amountPaisa,
    'payment_type': paymentType,
    'notes': notes,
    'status': status,
    'void_reason': voidReason,
    'created_at': createdAt,
    if (updatedAt != null) 'updated_at': updatedAt,
    'created_by': createdBy,
    'sync_status': syncStatus,
    'client_id': clientId,
  };

  factory PaymentEntryBackup.fromJson(Map<String, dynamic> json) =>
      PaymentEntryBackup(
        id: json['id'] as String,
        householdId: json['household_id'] as String,
        workerId: json['worker_id'] as String,
        paymentDate: json['payment_date'] as String,
        amountPaisa: (json['amount_paisa'] as Object).toString(),
        paymentType: json['payment_type'] as String,
        notes: json['notes'] as String?,
        status: json['status'] as String,
        voidReason: json['void_reason'] as String?,
        createdAt: json['created_at'] as String,
        updatedAt: json['updated_at'] as String?,
        createdBy: json['created_by'] as String,
        syncStatus: json['sync_status'] as String,
        clientId: json['client_id'] as String,
      );
}

class AuditEventBackup {
  final String id;
  final String householdId;
  final String entityType;
  final String entityId;
  final String action;
  final String performedBy;
  final String timestamp;
  final String? beforeSnapshot;
  final String? afterSnapshot;
  final String syncStatus;

  const AuditEventBackup({
    required this.id,
    required this.householdId,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.performedBy,
    required this.timestamp,
    this.beforeSnapshot,
    this.afterSnapshot,
    required this.syncStatus,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'household_id': householdId,
    'entity_type': entityType,
    'entity_id': entityId,
    'action': action,
    'performed_by': performedBy,
    'timestamp': timestamp,
    'before_snapshot': beforeSnapshot,
    'after_snapshot': afterSnapshot,
    'sync_status': syncStatus,
  };

  factory AuditEventBackup.fromJson(Map<String, dynamic> json) =>
      AuditEventBackup(
        id: json['id'] as String,
        householdId: json['household_id'] as String,
        entityType: json['entity_type'] as String,
        entityId: json['entity_id'] as String,
        action: json['action'] as String,
        performedBy: json['performed_by'] as String,
        timestamp: json['timestamp'] as String,
        beforeSnapshot: json['before_snapshot'] as String?,
        afterSnapshot: json['after_snapshot'] as String?,
        syncStatus: json['sync_status'] as String,
      );
}
