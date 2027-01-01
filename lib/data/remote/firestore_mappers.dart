import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery_item.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_merchant.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_installment.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_settlement.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_metadata.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_rate_override.dart';

/// Bidirectional serialization between local domain entities and Firestore DTOs.
///
/// INVARIANTS:
/// - Every document contains `household_id` matching its Firestore collection path.
/// - Financial records (`earnings_paisa`, `applicable_rate_paisa`, `amount_paisa`)
///   are serialized accurately as exact integer paisa.
/// - Includes `_synced_at: FieldValue.serverTimestamp()` for clock-drift-safe pull.
class FirestoreMappers {
  FirestoreMappers._();

  static DateTime _parseDateTime(dynamic value) {
    if (value is Timestamp) {
      return value.toDate().toUtc();
    } else if (value is String) {
      return DateTime.parse(value).toUtc();
    } else if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
    }
    throw ArgumentError(
      'Cannot parse DateTime from $value (${value.runtimeType})',
    );
  }

  // ---------------------------------------------------------------------------
  // Household
  // ---------------------------------------------------------------------------
  static Map<String, dynamic> householdToFirestore(
    Household household, {
    bool includeServerTimestamp = true,
  }) {
    return {
      'id': household.id,
      'household_id': household.id,
      'name': household.name,
      'owner_uid': household.ownerUserId,
      'created_at': Timestamp.fromDate(household.createdAt.toUtc()),
      'updated_at': Timestamp.fromDate(household.updatedAt.toUtc()),
      'schema_version': 2,
      if (includeServerTimestamp) '_synced_at': FieldValue.serverTimestamp(),
    };
  }

  static Household householdFromFirestore(Map<String, dynamic> data) {
    return Household(
      id: data['id'] as String,
      name: data['name'] as String,
      ownerUserId: data['owner_uid'] as String?,
      createdAt: _parseDateTime(data['created_at']),
      updatedAt: _parseDateTime(data['updated_at']),
      syncStatus: SyncStatus.synced,
    );
  }

  // ---------------------------------------------------------------------------
  // HouseholdUser (Member)
  // ---------------------------------------------------------------------------
  static Map<String, dynamic> householdUserToFirestore(
    HouseholdUser user, {
    bool includeServerTimestamp = true,
  }) {
    return {
      'id': user.id,
      'household_id': user.householdId,
      'auth_uid': user.authUid,
      'email': user.email,
      'display_name': user.displayName,
      'role': user.role.name,
      'is_active': user.isActive,
      'created_at': Timestamp.fromDate(user.createdAt.toUtc()),
      'updated_at': Timestamp.fromDate(user.updatedAt.toUtc()),
      if (includeServerTimestamp) '_synced_at': FieldValue.serverTimestamp(),
    };
  }

  static HouseholdUser householdUserFromFirestore(Map<String, dynamic> data) {
    return HouseholdUser(
      id: data['id'] as String,
      householdId: data['household_id'] as String,
      authUid: data['auth_uid'] as String,
      email: data['email'] as String?,
      displayName: data['display_name'] as String?,
      role: UserRole.values.byName(data['role'] as String),
      isActive: data['is_active'] as bool? ?? true,
      createdAt: _parseDateTime(data['created_at']),
      updatedAt: _parseDateTime(data['updated_at']),
      syncStatus: SyncStatus.synced,
    );
  }

  // ---------------------------------------------------------------------------
  // Worker
  // ---------------------------------------------------------------------------
  static Map<String, dynamic> workerToFirestore(
    Worker worker, {
    bool includeServerTimestamp = true,
  }) {
    return {
      'id': worker.id,
      'client_id': worker.clientId,
      'household_id': worker.householdId,
      'name': worker.name,
      'phone': worker.phone,
      'address': worker.address,
      'opening_balance_paisa': worker.openingBalance.inPaisa,
      'is_active': worker.isActive,
      'created_at': Timestamp.fromDate(worker.createdAt.toUtc()),
      'updated_at': Timestamp.fromDate(worker.updatedAt.toUtc()),
      'sync_status': 'synced',
      if (includeServerTimestamp) '_synced_at': FieldValue.serverTimestamp(),
    };
  }

  static Worker workerFromFirestore(Map<String, dynamic> data) {
    return Worker(
      id: data['id'] as String,
      householdId: data['household_id'] as String,
      name: data['name'] as String,
      phone: data['phone'] as String?,
      address: data['address'] as String?,
      openingBalance: Money.fromPaisa(
        (data['opening_balance_paisa'] as int?) ?? 0,
      ),
      isActive: data['is_active'] as bool? ?? true,
      createdAt: _parseDateTime(data['created_at']),
      updatedAt: _parseDateTime(data['updated_at']),
      syncStatus: SyncStatus.synced,
      clientId: data['client_id'] as String,
    );
  }

  // ---------------------------------------------------------------------------
  // WorkType
  // ---------------------------------------------------------------------------
  static Map<String, dynamic> workTypeToFirestore(
    WorkType workType, {
    bool includeServerTimestamp = true,
  }) {
    return {
      'id': workType.id,
      'client_id': workType.clientId,
      'household_id': workType.householdId,
      'name_en': workType.nameEn,
      'name_ne': workType.nameNe,
      'default_rate_paisa': workType.defaultRate.inPaisa,
      'unit_label_en': workType.unitLabelEn,
      'unit_label_ne': workType.unitLabelNe,
      'is_active': workType.isActive,
      'created_at': Timestamp.fromDate(workType.createdAt.toUtc()),
      'updated_at': Timestamp.fromDate(workType.updatedAt.toUtc()),
      'sync_status': 'synced',
      if (includeServerTimestamp) '_synced_at': FieldValue.serverTimestamp(),
    };
  }

  static WorkType workTypeFromFirestore(Map<String, dynamic> data) {
    return WorkType(
      id: data['id'] as String,
      householdId: data['household_id'] as String,
      nameEn: data['name_en'] as String,
      nameNe: data['name_ne'] as String,
      defaultRate: Money.fromPaisa(data['default_rate_paisa'] as int),
      unitLabelEn: data['unit_label_en'] as String,
      unitLabelNe: data['unit_label_ne'] as String,
      isActive: data['is_active'] as bool? ?? true,
      createdAt: _parseDateTime(data['created_at']),
      updatedAt: _parseDateTime(data['updated_at']),
      syncStatus: SyncStatus.synced,
      clientId: data['client_id'] as String,
    );
  }

  // ---------------------------------------------------------------------------
  // WorkerRateOverride
  // ---------------------------------------------------------------------------
  static Map<String, dynamic> rateOverrideToFirestore(
    WorkerRateOverride override, {
    bool includeServerTimestamp = true,
  }) {
    return {
      'id': override.id,
      'client_id': override.clientId,
      'household_id': override.householdId,
      'worker_id': override.workerId,
      'work_type_id': override.workTypeId,
      'rate_paisa': override.rate.inPaisa,
      'effective_from': Timestamp.fromDate(override.effectiveFrom.toUtc()),
      'effective_to': override.effectiveTo != null
          ? Timestamp.fromDate(override.effectiveTo!.toUtc())
          : null,
      'created_at': Timestamp.fromDate(override.createdAt.toUtc()),
      'updated_at': Timestamp.fromDate(override.updatedAt.toUtc()),
      'sync_status': 'synced',
      if (includeServerTimestamp) '_synced_at': FieldValue.serverTimestamp(),
    };
  }

  static WorkerRateOverride rateOverrideFromFirestore(
    Map<String, dynamic> data,
  ) {
    return WorkerRateOverride(
      id: data['id'] as String,
      householdId: data['household_id'] as String,
      workerId: data['worker_id'] as String,
      workTypeId: data['work_type_id'] as String,
      rate: Money.fromPaisa(data['rate_paisa'] as int),
      effectiveFrom: _parseDateTime(data['effective_from']),
      effectiveTo: data['effective_to'] != null
          ? _parseDateTime(data['effective_to'])
          : null,
      createdAt: _parseDateTime(data['created_at']),
      updatedAt: _parseDateTime(data['updated_at']),
      syncStatus: SyncStatus.synced,
      clientId: data['client_id'] as String,
    );
  }

  // ---------------------------------------------------------------------------
  // WorkEntry
  // ---------------------------------------------------------------------------
  static Map<String, dynamic> workEntryToFirestore(
    WorkEntry entry, {
    bool includeServerTimestamp = true,
  }) {
    return {
      'id': entry.id,
      'client_id': entry.clientId,
      'household_id': entry.householdId,
      'worker_id': entry.workerId,
      'work_type_id': entry.workTypeId,
      'work_date': Timestamp.fromDate(entry.workDate.toUtc()),
      'applicable_rate_paisa': entry.applicableRate.inPaisa,
      'work_amount': entry.workAmount.toString(),
      'earnings_paisa': entry.earnings.inPaisa,
      'earnings_source': entry.earningsSource.name,
      'attendance_type': entry.attendanceType.name,
      'notes': entry.notes,
      'status': entry.status.name,
      'void_reason': entry.voidReason,
      'corrected_by_id': entry.correctedById,
      'created_at': Timestamp.fromDate(entry.createdAt.toUtc()),
      'updated_at': Timestamp.fromDate(entry.updatedAt.toUtc()),
      'created_by': entry.createdBy,
      'sync_status': 'synced',
      if (includeServerTimestamp) '_synced_at': FieldValue.serverTimestamp(),
    };
  }

  static WorkEntry workEntryFromFirestore(Map<String, dynamic> data) {
    return WorkEntry(
      id: data['id'] as String,
      householdId: data['household_id'] as String,
      workerId: data['worker_id'] as String,
      workTypeId: data['work_type_id'] as String,
      workDate: _parseDateTime(data['work_date']),
      applicableRate: Money.fromPaisa(data['applicable_rate_paisa'] as int),
      workAmount: DecimalQuantity.parse(
        data['work_amount'] as String,
        mustBePositive: true,
      ),
      earnings: Money.fromPaisa(data['earnings_paisa'] as int),
      earningsSource: EarningsSource.values.byName(
        data['earnings_source'] as String,
      ),
      attendanceType: AttendanceType.values.byName(
        data['attendance_type'] as String,
      ),
      notes: data['notes'] as String?,
      status: WorkEntryStatus.values.byName(data['status'] as String),
      voidReason: data['void_reason'] as String?,
      correctedById: data['corrected_by_id'] as String?,
      createdAt: _parseDateTime(data['created_at']),
      updatedAt: _parseDateTime(data['updated_at']),
      createdBy: data['created_by'] as String,
      syncStatus: SyncStatus.synced,
      clientId: data['client_id'] as String,
    );
  }

  // ---------------------------------------------------------------------------
  // PaymentEntry
  // ---------------------------------------------------------------------------
  static Map<String, dynamic> paymentEntryToFirestore(
    PaymentEntry entry, {
    bool includeServerTimestamp = true,
  }) {
    return {
      'id': entry.id,
      'client_id': entry.clientId,
      'household_id': entry.householdId,
      'worker_id': entry.workerId,
      'payment_date': Timestamp.fromDate(entry.paymentDate.toUtc()),
      'amount_paisa': entry.amount.inPaisa,
      'payment_type': entry.paymentType.name,
      'notes': entry.notes,
      'status': entry.status.name,
      'void_reason': entry.voidReason,
      'created_at': Timestamp.fromDate(entry.createdAt.toUtc()),
      'updated_at': Timestamp.fromDate(entry.updatedAt.toUtc()),
      'created_by': entry.createdBy,
      'sync_status': 'synced',
      if (includeServerTimestamp) '_synced_at': FieldValue.serverTimestamp(),
    };
  }

  static PaymentEntry paymentEntryFromFirestore(Map<String, dynamic> data) {
    return PaymentEntry(
      id: data['id'] as String,
      householdId: data['household_id'] as String,
      workerId: data['worker_id'] as String,
      paymentDate: _parseDateTime(data['payment_date']),
      amount: Money.fromPaisa(data['amount_paisa'] as int),
      paymentType: PaymentType.values.byName(data['payment_type'] as String),
      notes: data['notes'] as String?,
      status: PaymentEntryStatus.values.byName(data['status'] as String),
      voidReason: data['void_reason'] as String?,
      createdAt: _parseDateTime(data['created_at']),
      updatedAt: _parseDateTime(data['updated_at']),
      createdBy: data['created_by'] as String,
      syncStatus: SyncStatus.synced,
      clientId: data['client_id'] as String,
    );
  }

  // ---------------------------------------------------------------------------
  // AuditEvent
  // ---------------------------------------------------------------------------
  static Map<String, dynamic> auditEventToFirestore(
    AuditEvent event, {
    bool includeServerTimestamp = true,
  }) {
    return {
      'id': event.id,
      'household_id': event.householdId,
      'entity_type': event.entityType,
      'entity_id': event.entityId,
      'action': event.action.name,
      'performed_by': event.performedBy,
      'timestamp': Timestamp.fromDate(event.timestamp.toUtc()),
      'before_snapshot': event.beforeSnapshot,
      'after_snapshot': event.afterSnapshot,
      'sync_status': 'synced',
      if (includeServerTimestamp) '_synced_at': FieldValue.serverTimestamp(),
    };
  }

  static AuditEvent auditEventFromFirestore(Map<String, dynamic> data) {
    return AuditEvent(
      id: data['id'] as String,
      householdId: data['household_id'] as String,
      entityType: data['entity_type'] as String,
      entityId: data['entity_id'] as String,
      action: AuditAction.values.byName(data['action'] as String),
      performedBy: data['performed_by'] as String,
      timestamp: _parseDateTime(data['timestamp']),
      beforeSnapshot: data['before_snapshot'] as String?,
      afterSnapshot: data['after_snapshot'] as String?,
      syncStatus: SyncStatus.synced,
    );
  }

  // ---------------------------------------------------------------------------
  // SyncMetadata
  // ---------------------------------------------------------------------------
  static Map<String, dynamic> syncMetadataToFirestore(
    SyncMetadata metadata, {
    bool includeServerTimestamp = true,
  }) {
    return {
      'device_id': metadata.deviceId,
      'household_id': metadata.householdId,
      'last_sync_at': metadata.lastSyncAt != null
          ? Timestamp.fromDate(metadata.lastSyncAt!.toUtc())
          : null,
      'last_sync_status': metadata.lastSyncStatus.name,
      'pending_count': metadata.pendingCount,
      'last_error': metadata.lastError,
      'updated_at': Timestamp.fromDate(metadata.updatedAt.toUtc()),
      if (includeServerTimestamp) '_synced_at': FieldValue.serverTimestamp(),
    };
  }

  // ---------------------------------------------------------------------------
  // ProduceMerchant
  // ---------------------------------------------------------------------------
  static Map<String, dynamic> produceMerchantToFirestore(
    ProduceMerchant merchant, {
    bool includeServerTimestamp = true,
  }) {
    return {
      'id': merchant.id,
      'client_id': merchant.clientId,
      'household_id': merchant.householdId,
      'name': merchant.name,
      'notes': merchant.notes,
      'is_active': merchant.isActive,
      'created_at': Timestamp.fromDate(merchant.createdAt.toUtc()),
      'updated_at': Timestamp.fromDate(merchant.updatedAt.toUtc()),
      if (includeServerTimestamp) '_synced_at': FieldValue.serverTimestamp(),
    };
  }

  static ProduceMerchant produceMerchantFromFirestore(
    Map<String, dynamic> data,
  ) {
    return ProduceMerchant(
      id: data['id'] as String,
      householdId: data['household_id'] as String,
      name: data['name'] as String,
      notes: data['notes'] as String?,
      isActive: data['is_active'] as bool? ?? true,
      createdAt: _parseDateTime(data['created_at']),
      updatedAt: _parseDateTime(data['updated_at']),
      syncStatus: SyncStatus.synced,
      clientId: data['client_id'] as String,
    );
  }

  // ---------------------------------------------------------------------------
  // ProduceDelivery
  // ---------------------------------------------------------------------------
  static Map<String, dynamic> produceDeliveryToFirestore(
    ProduceDelivery delivery, {
    bool includeServerTimestamp = true,
  }) {
    return {
      'id': delivery.id,
      'client_id': delivery.clientId,
      'household_id': delivery.householdId,
      'merchant_id': delivery.merchantId,
      'delivery_date': Timestamp.fromDate(delivery.deliveryDate.toUtc()),
      'notes': delivery.notes,
      'created_at': Timestamp.fromDate(delivery.createdAt.toUtc()),
      'updated_at': Timestamp.fromDate(delivery.updatedAt.toUtc()),
      if (includeServerTimestamp) '_synced_at': FieldValue.serverTimestamp(),
    };
  }

  static ProduceDelivery produceDeliveryFromFirestore(
    Map<String, dynamic> data,
  ) {
    return ProduceDelivery(
      id: data['id'] as String,
      householdId: data['household_id'] as String,
      merchantId: data['merchant_id'] as String,
      deliveryDate: _parseDateTime(data['delivery_date']),
      notes: data['notes'] as String?,
      createdAt: _parseDateTime(data['created_at']),
      updatedAt: _parseDateTime(data['updated_at']),
      syncStatus: SyncStatus.synced,
      clientId: data['client_id'] as String,
    );
  }

  // ---------------------------------------------------------------------------
  // ProduceSettlement
  // ---------------------------------------------------------------------------
  static Map<String, dynamic> produceSettlementToFirestore(
    ProduceSettlement settlement, {
    bool includeServerTimestamp = true,
  }) {
    return {
      'id': settlement.id,
      'client_id': settlement.clientId,
      'household_id': settlement.householdId,
      'merchant_id': settlement.merchantId,
      'settlement_date': Timestamp.fromDate(settlement.settlementDate.toUtc()),
      'reconciled_period_label': settlement.reconciledPeriodLabel,
      'agreed_amount_paisa': settlement.agreedAmountPaisa,
      'payment_status': settlement.paymentStatus.name,
      'notes': settlement.notes,
      'created_at': Timestamp.fromDate(settlement.createdAt.toUtc()),
      'updated_at': Timestamp.fromDate(settlement.updatedAt.toUtc()),
      if (includeServerTimestamp) '_synced_at': FieldValue.serverTimestamp(),
    };
  }

  static ProduceSettlement produceSettlementFromFirestore(
    Map<String, dynamic> data,
  ) {
    return ProduceSettlement(
      id: data['id'] as String,
      householdId: data['household_id'] as String,
      merchantId: data['merchant_id'] as String,
      settlementDate: _parseDateTime(data['settlement_date']),
      reconciledPeriodLabel: data['reconciled_period_label'] as String,
      agreedAmountPaisa: (data['agreed_amount_paisa'] as num?)?.toInt() ?? 0,
      paymentStatus: ProducePaymentStatus.values.byName(
        data['payment_status'] as String? ?? 'unpaid',
      ),
      notes: data['notes'] as String?,
      createdAt: _parseDateTime(data['created_at']),
      updatedAt: _parseDateTime(data['updated_at']),
      syncStatus: SyncStatus.synced,
      clientId: data['client_id'] as String,
    );
  }

  // ---------------------------------------------------------------------------
  // ProduceDeliveryItem
  // ---------------------------------------------------------------------------
  static Map<String, dynamic> produceDeliveryItemToFirestore(
    ProduceDeliveryItem item, {
    bool includeServerTimestamp = true,
  }) {
    return {
      'id': item.id,
      'client_id': item.clientId,
      'household_id': item.householdId,
      'delivery_id': item.deliveryId,
      'settlement_id': item.settlementId,
      'product_name': item.productName,
      'quantity': item.quantity,
      'unit': item.unit,
      'notes': item.notes,
      'created_at': Timestamp.fromDate(item.createdAt.toUtc()),
      'updated_at': Timestamp.fromDate(item.updatedAt.toUtc()),
      if (includeServerTimestamp) '_synced_at': FieldValue.serverTimestamp(),
    };
  }

  static ProduceDeliveryItem produceDeliveryItemFromFirestore(
    Map<String, dynamic> data,
  ) {
    return ProduceDeliveryItem(
      id: data['id'] as String,
      householdId: data['household_id'] as String,
      deliveryId: data['delivery_id'] as String,
      settlementId: data['settlement_id'] as String?,
      productName: data['product_name'] as String,
      quantity: data['quantity'] as String,
      unit: data['unit'] as String,
      notes: data['notes'] as String?,
      createdAt: _parseDateTime(data['created_at']),
      updatedAt: _parseDateTime(data['updated_at']),
      syncStatus: SyncStatus.synced,
      clientId: data['client_id'] as String,
    );
  }

  // ---------------------------------------------------------------------------
  // ProducePaymentInstallment
  // ---------------------------------------------------------------------------
  static Map<String, dynamic> producePaymentInstallmentToFirestore(
    ProducePaymentInstallment installment, {
    bool includeServerTimestamp = true,
  }) {
    return {
      'id': installment.id,
      'client_id': installment.clientId,
      'household_id': installment.householdId,
      'settlement_id': installment.settlementId,
      'payment_date': Timestamp.fromDate(installment.paymentDate.toUtc()),
      'amount_paisa': installment.amountPaisa,
      'notes': installment.notes,
      'created_at': Timestamp.fromDate(installment.createdAt.toUtc()),
      'updated_at': Timestamp.fromDate(installment.updatedAt.toUtc()),
      if (includeServerTimestamp) '_synced_at': FieldValue.serverTimestamp(),
    };
  }

  static ProducePaymentInstallment producePaymentInstallmentFromFirestore(
    Map<String, dynamic> data,
  ) {
    return ProducePaymentInstallment(
      id: data['id'] as String,
      householdId: data['household_id'] as String,
      settlementId: data['settlement_id'] as String,
      paymentDate: _parseDateTime(data['payment_date']),
      amountPaisa: (data['amount_paisa'] as num).toInt(),
      notes: data['notes'] as String?,
      createdAt: _parseDateTime(data['created_at']),
      updatedAt: _parseDateTime(data['updated_at']),
      syncStatus: SyncStatus.synced,
      clientId: data['client_id'] as String,
    );
  }
}
