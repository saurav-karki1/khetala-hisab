import 'package:drift/drift.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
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

/// Pure mappers converting between database rows and domain entities.
abstract class EntityMappers {
  // --- Household ---
  static Household householdToDomain(HouseholdRow row) {
    return Household(
      id: row.id,
      name: row.name,
      ownerUserId: row.ownerUserId,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      syncStatus: SyncStatus.values.byName(row.syncStatus),
    );
  }

  static HouseholdsCompanion householdToCompanion(Household domain) {
    return HouseholdsCompanion(
      id: Value(domain.id),
      name: Value(domain.name),
      ownerUserId: Value(domain.ownerUserId),
      createdAt: Value(domain.createdAt),
      updatedAt: Value(domain.updatedAt),
      syncStatus: Value(domain.syncStatus.name),
    );
  }

  // --- HouseholdUser ---
  static HouseholdUser householdUserToDomain(HouseholdUserRow row) {
    return HouseholdUser(
      id: row.id,
      householdId: row.householdId,
      authUid: row.authUid,
      email: row.email,
      displayName: row.displayName,
      role: UserRole.values.byName(row.role),
      isActive: row.isActive,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      syncStatus: SyncStatus.values.byName(row.syncStatus),
    );
  }

  static HouseholdUsersCompanion householdUserToCompanion(
    HouseholdUser domain,
  ) {
    return HouseholdUsersCompanion(
      id: Value(domain.id),
      householdId: Value(domain.householdId),
      authUid: Value(domain.authUid),
      email: Value(domain.email),
      displayName: Value(domain.displayName),
      role: Value(domain.role.name),
      isActive: Value(domain.isActive),
      createdAt: Value(domain.createdAt),
      updatedAt: Value(domain.updatedAt),
      syncStatus: Value(domain.syncStatus.name),
    );
  }

  // --- Worker ---
  static Worker workerToDomain(WorkerRow row) {
    return Worker(
      id: row.id,
      householdId: row.householdId,
      name: row.name,
      phone: row.phone,
      address: row.address,
      openingBalance: Money.fromPaisa(row.openingBalancePaisa),
      isActive: row.isActive,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      syncStatus: SyncStatus.values.byName(row.syncStatus),
      clientId: row.clientId,
    );
  }

  static WorkersCompanion workerToCompanion(Worker domain) {
    return WorkersCompanion(
      id: Value(domain.id),
      householdId: Value(domain.householdId),
      name: Value(domain.name),
      phone: Value(domain.phone),
      address: Value(domain.address),
      openingBalancePaisa: Value(domain.openingBalance.inPaisa),
      isActive: Value(domain.isActive),
      createdAt: Value(domain.createdAt),
      updatedAt: Value(domain.updatedAt),
      syncStatus: Value(domain.syncStatus.name),
      clientId: Value(domain.clientId),
    );
  }

  // --- WorkType ---
  static WorkType workTypeToDomain(WorkTypeRow row) {
    return WorkType(
      id: row.id,
      householdId: row.householdId,
      nameEn: row.nameEn,
      nameNe: row.nameNe,
      defaultRate: Money.fromPaisa(row.defaultRatePaisa),
      unitLabelEn: row.unitLabelEn,
      unitLabelNe: row.unitLabelNe,
      isActive: row.isActive,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      syncStatus: SyncStatus.values.byName(row.syncStatus),
      clientId: row.clientId,
    );
  }

  static WorkTypesCompanion workTypeToCompanion(WorkType domain) {
    return WorkTypesCompanion(
      id: Value(domain.id),
      householdId: Value(domain.householdId),
      nameEn: Value(domain.nameEn),
      nameNe: Value(domain.nameNe),
      defaultRatePaisa: Value(domain.defaultRate.inPaisa),
      unitLabelEn: Value(domain.unitLabelEn),
      unitLabelNe: Value(domain.unitLabelNe),
      isActive: Value(domain.isActive),
      createdAt: Value(domain.createdAt),
      updatedAt: Value(domain.updatedAt),
      syncStatus: Value(domain.syncStatus.name),
      clientId: Value(domain.clientId),
    );
  }

  // --- WorkerRateOverride ---
  static WorkerRateOverride rateOverrideToDomain(WorkerRateOverrideRow row) {
    return WorkerRateOverride(
      id: row.id,
      householdId: row.householdId,
      workerId: row.workerId,
      workTypeId: row.workTypeId,
      rate: Money.fromPaisa(row.ratePaisa),
      effectiveFrom: row.effectiveFrom,
      effectiveTo: row.effectiveTo,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      syncStatus: SyncStatus.values.byName(row.syncStatus),
      clientId: row.clientId,
    );
  }

  static WorkerRateOverridesCompanion rateOverrideToCompanion(
    WorkerRateOverride domain,
  ) {
    return WorkerRateOverridesCompanion(
      id: Value(domain.id),
      householdId: Value(domain.householdId),
      workerId: Value(domain.workerId),
      workTypeId: Value(domain.workTypeId),
      ratePaisa: Value(domain.rate.inPaisa),
      effectiveFrom: Value(domain.effectiveFrom),
      effectiveTo: Value(domain.effectiveTo),
      createdAt: Value(domain.createdAt),
      updatedAt: Value(domain.updatedAt),
      syncStatus: Value(domain.syncStatus.name),
      clientId: Value(domain.clientId),
    );
  }

  // --- WorkEntry ---
  static WorkEntry workEntryToDomain(WorkEntryRow row) {
    return WorkEntry(
      id: row.id,
      householdId: row.householdId,
      workerId: row.workerId,
      workTypeId: row.workTypeId,
      workDate: row.workDate,
      applicableRate: Money.fromPaisa(row.applicableRatePaisa),
      workAmount: DecimalQuantity.parse(row.workAmount, mustBePositive: true),
      earnings: Money.fromPaisa(row.earningsPaisa),
      earningsSource: EarningsSource.values.byName(row.earningsSource),
      attendanceType: AttendanceType.values.byName(row.attendanceType),
      notes: row.notes,
      status: WorkEntryStatus.values.byName(row.status),
      voidReason: row.voidReason,
      correctedById: row.correctedById,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      createdBy: row.createdBy,
      syncStatus: SyncStatus.values.byName(row.syncStatus),
      clientId: row.clientId,
    );
  }

  static WorkEntriesCompanion workEntryToCompanion(WorkEntry domain) {
    return WorkEntriesCompanion(
      id: Value(domain.id),
      householdId: Value(domain.householdId),
      workerId: Value(domain.workerId),
      workTypeId: Value(domain.workTypeId),
      workDate: Value(domain.workDate),
      applicableRatePaisa: Value(domain.applicableRate.inPaisa),
      workAmount: Value(domain.workAmount.toString()),
      earningsPaisa: Value(domain.earnings.inPaisa),
      earningsSource: Value(domain.earningsSource.name),
      attendanceType: Value(domain.attendanceType.name),
      notes: Value(domain.notes),
      status: Value(domain.status.name),
      voidReason: Value(domain.voidReason),
      correctedById: Value(domain.correctedById),
      createdAt: Value(domain.createdAt),
      updatedAt: Value(domain.updatedAt),
      createdBy: Value(domain.createdBy),
      syncStatus: Value(domain.syncStatus.name),
      clientId: Value(domain.clientId),
    );
  }

  // --- PaymentEntry ---
  static PaymentEntry paymentEntryToDomain(PaymentEntryRow row) {
    return PaymentEntry(
      id: row.id,
      householdId: row.householdId,
      workerId: row.workerId,
      paymentDate: row.paymentDate,
      amount: Money.fromPaisa(row.amountPaisa),
      paymentType: PaymentType.values.byName(row.paymentType),
      notes: row.notes,
      status: PaymentEntryStatus.values.byName(row.status),
      voidReason: row.voidReason,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      createdBy: row.createdBy,
      syncStatus: SyncStatus.values.byName(row.syncStatus),
      clientId: row.clientId,
    );
  }

  static PaymentEntriesCompanion paymentEntryToCompanion(PaymentEntry domain) {
    return PaymentEntriesCompanion(
      id: Value(domain.id),
      householdId: Value(domain.householdId),
      workerId: Value(domain.workerId),
      paymentDate: Value(domain.paymentDate),
      amountPaisa: Value(domain.amount.inPaisa),
      paymentType: Value(domain.paymentType.name),
      notes: Value(domain.notes),
      status: Value(domain.status.name),
      voidReason: Value(domain.voidReason),
      createdAt: Value(domain.createdAt),
      updatedAt: Value(domain.updatedAt),
      createdBy: Value(domain.createdBy),
      syncStatus: Value(domain.syncStatus.name),
      clientId: Value(domain.clientId),
    );
  }

  // --- AuditEvent ---
  static AuditEvent auditEventToDomain(AuditEventRow row) {
    return AuditEvent(
      id: row.id,
      householdId: row.householdId,
      entityType: row.entityType,
      entityId: row.entityId,
      action: AuditAction.values.byName(row.action),
      performedBy: row.performedBy,
      timestamp: row.timestamp,
      beforeSnapshot: row.beforeSnapshot,
      afterSnapshot: row.afterSnapshot,
      syncStatus: SyncStatus.values.byName(row.syncStatus),
    );
  }

  static AuditEventsCompanion auditEventToCompanion(AuditEvent domain) {
    return AuditEventsCompanion(
      id: Value(domain.id),
      householdId: Value(domain.householdId),
      entityType: Value(domain.entityType),
      entityId: Value(domain.entityId),
      action: Value(domain.action.name),
      performedBy: Value(domain.performedBy),
      timestamp: Value(domain.timestamp),
      beforeSnapshot: Value(domain.beforeSnapshot),
      afterSnapshot: Value(domain.afterSnapshot),
      syncStatus: Value(domain.syncStatus.name),
    );
  }

  // --- SyncMetadata ---
  static SyncMetadata syncMetadataToDomain(SyncMetadataRow row) {
    return SyncMetadata(
      id: row.id,
      householdId: row.householdId,
      deviceId: row.deviceId,
      lastSyncAt: row.lastSyncAt,
      lastSyncStatus: _parseSyncEngineStatus(row.lastSyncStatus),
      pendingCount: row.pendingCount,
      lastError: row.lastError,
      updatedAt: row.updatedAt,
    );
  }

  /// Safe parse for [SyncEngineStatus]. Legacy DB rows may contain values
  /// (e.g. `"pending"`) that no longer exist in the enum. Fall back to [idle].
  static SyncEngineStatus _parseSyncEngineStatus(String raw) {
    return SyncEngineStatus.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => SyncEngineStatus.idle,
    );
  }

  static SyncMetadataEntriesCompanion syncMetadataToCompanion(
    SyncMetadata domain,
  ) {
    return SyncMetadataEntriesCompanion(
      id: Value(domain.id),
      householdId: Value(domain.householdId),
      deviceId: Value(domain.deviceId),
      lastSyncAt: Value(domain.lastSyncAt),
      lastSyncStatus: Value(domain.lastSyncStatus.name),
      pendingCount: Value(domain.pendingCount),
      lastError: Value(domain.lastError),
      updatedAt: Value(domain.updatedAt),
    );
  }

  // --- ProduceMerchant ---
  static ProduceMerchant produceMerchantToDomain(ProduceMerchantRow row) {
    return ProduceMerchant(
      id: row.id,
      householdId: row.householdId,
      name: row.name,
      notes: row.notes,
      isActive: row.isActive,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      syncStatus: SyncStatus.values.byName(row.syncStatus),
      clientId: row.clientId,
    );
  }

  static ProduceMerchantsCompanion produceMerchantToCompanion(
    ProduceMerchant domain,
  ) {
    return ProduceMerchantsCompanion(
      id: Value(domain.id),
      householdId: Value(domain.householdId),
      name: Value(domain.name),
      notes: Value(domain.notes),
      isActive: Value(domain.isActive),
      createdAt: Value(domain.createdAt),
      updatedAt: Value(domain.updatedAt),
      syncStatus: Value(domain.syncStatus.name),
      clientId: Value(domain.clientId),
    );
  }

  // --- ProduceDelivery ---
  static ProduceDelivery produceDeliveryToDomain(ProduceDeliveryRow row) {
    return ProduceDelivery(
      id: row.id,
      householdId: row.householdId,
      merchantId: row.merchantId,
      deliveryDate: row.deliveryDate,
      notes: row.notes,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      syncStatus: SyncStatus.values.byName(row.syncStatus),
      clientId: row.clientId,
    );
  }

  static ProduceDeliveriesCompanion produceDeliveryToCompanion(
    ProduceDelivery domain,
  ) {
    return ProduceDeliveriesCompanion(
      id: Value(domain.id),
      householdId: Value(domain.householdId),
      merchantId: Value(domain.merchantId),
      deliveryDate: Value(domain.deliveryDate),
      notes: Value(domain.notes),
      createdAt: Value(domain.createdAt),
      updatedAt: Value(domain.updatedAt),
      syncStatus: Value(domain.syncStatus.name),
      clientId: Value(domain.clientId),
    );
  }

  // --- ProduceSettlement ---
  static ProduceSettlement produceSettlementToDomain(ProduceSettlementRow row) {
    return ProduceSettlement(
      id: row.id,
      householdId: row.householdId,
      merchantId: row.merchantId,
      settlementDate: row.settlementDate,
      reconciledPeriodLabel: row.reconciledPeriodLabel,
      agreedAmountPaisa: row.agreedAmountPaisa,
      paymentStatus: ProducePaymentStatus.values.byName(row.paymentStatus),
      notes: row.notes,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      syncStatus: SyncStatus.values.byName(row.syncStatus),
      clientId: row.clientId,
    );
  }

  static ProduceSettlementsCompanion produceSettlementToCompanion(
    ProduceSettlement domain,
  ) {
    return ProduceSettlementsCompanion(
      id: Value(domain.id),
      householdId: Value(domain.householdId),
      merchantId: Value(domain.merchantId),
      settlementDate: Value(domain.settlementDate),
      reconciledPeriodLabel: Value(domain.reconciledPeriodLabel),
      agreedAmountPaisa: Value(domain.agreedAmountPaisa),
      paymentStatus: Value(domain.paymentStatus.name),
      notes: Value(domain.notes),
      createdAt: Value(domain.createdAt),
      updatedAt: Value(domain.updatedAt),
      syncStatus: Value(domain.syncStatus.name),
      clientId: Value(domain.clientId),
    );
  }

  // --- ProduceDeliveryItem ---
  static ProduceDeliveryItem produceDeliveryItemToDomain(
    ProduceDeliveryItemRow row,
  ) {
    return ProduceDeliveryItem(
      id: row.id,
      householdId: row.householdId,
      deliveryId: row.deliveryId,
      settlementId: row.settlementId,
      productName: row.productName,
      quantity: row.quantity,
      unit: row.unit,
      notes: row.notes,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      syncStatus: SyncStatus.values.byName(row.syncStatus),
      clientId: row.clientId,
    );
  }

  static ProduceDeliveryItemsCompanion produceDeliveryItemToCompanion(
    ProduceDeliveryItem domain,
  ) {
    return ProduceDeliveryItemsCompanion(
      id: Value(domain.id),
      householdId: Value(domain.householdId),
      deliveryId: Value(domain.deliveryId),
      settlementId: Value(domain.settlementId),
      productName: Value(domain.productName),
      quantity: Value(domain.quantity),
      unit: Value(domain.unit),
      notes: Value(domain.notes),
      createdAt: Value(domain.createdAt),
      updatedAt: Value(domain.updatedAt),
      syncStatus: Value(domain.syncStatus.name),
      clientId: Value(domain.clientId),
    );
  }

  // --- ProducePaymentInstallment ---
  static ProducePaymentInstallment producePaymentInstallmentToDomain(
    ProducePaymentInstallmentRow row,
  ) {
    return ProducePaymentInstallment(
      id: row.id,
      householdId: row.householdId,
      settlementId: row.settlementId,
      paymentDate: row.paymentDate,
      amountPaisa: row.amountPaisa,
      notes: row.notes,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      syncStatus: SyncStatus.values.byName(row.syncStatus),
      clientId: row.clientId,
    );
  }

  static ProducePaymentInstallmentsCompanion producePaymentInstallmentToCompanion(
    ProducePaymentInstallment domain,
  ) {
    return ProducePaymentInstallmentsCompanion(
      id: Value(domain.id),
      householdId: Value(domain.householdId),
      settlementId: Value(domain.settlementId),
      paymentDate: Value(domain.paymentDate),
      amountPaisa: Value(domain.amountPaisa),
      notes: Value(domain.notes),
      createdAt: Value(domain.createdAt),
      updatedAt: Value(domain.updatedAt),
      syncStatus: Value(domain.syncStatus.name),
      clientId: Value(domain.clientId),
    );
  }
}
