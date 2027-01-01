import 'package:drift/drift.dart';

/// Households table: partitions multi-device agricultural data by household.
@DataClassName('HouseholdRow')
class Households extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get ownerUserId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  TextColumn get syncStatus => text().clientDefault(() => 'synced')();

  @override
  Set<Column> get primaryKey => {id};
}

/// HouseholdUsers table: maps authenticated users to households with role permissions.
@DataClassName('HouseholdUserRow')
class HouseholdUsers extends Table {
  TextColumn get id => text()();
  TextColumn get householdId =>
      text().references(Households, #id, onDelete: KeyAction.restrict)();
  TextColumn get authUid => text()();
  TextColumn get email => text().nullable()();
  TextColumn get displayName => text().nullable()();
  TextColumn get role => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get syncStatus => text()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {householdId, authUid},
  ];
}

/// Workers table: worker profiles and their opening balances.
@DataClassName('WorkerRow')
class Workers extends Table {
  TextColumn get id => text()();
  TextColumn get householdId =>
      text().references(Households, #id, onDelete: KeyAction.restrict)();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get address => text().nullable()();
  IntColumn get openingBalancePaisa =>
      integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  TextColumn get syncStatus => text()();
  TextColumn get clientId => text()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {householdId, clientId},
  ];
}

/// WorkTypes table: configurable agricultural work categories and default rates.
@DataClassName('WorkTypeRow')
class WorkTypes extends Table {
  TextColumn get id => text()();
  TextColumn get householdId =>
      text().references(Households, #id, onDelete: KeyAction.restrict)();
  TextColumn get nameEn => text()();
  TextColumn get nameNe => text()();
  IntColumn get defaultRatePaisa => integer()();
  TextColumn get unitLabelEn => text()();
  TextColumn get unitLabelNe => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  TextColumn get syncStatus => text()();
  TextColumn get clientId => text()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {householdId, clientId},
  ];
}

/// WorkerRateOverrides table: worker-specific rates and date effectiveness windows.
@DataClassName('WorkerRateOverrideRow')
class WorkerRateOverrides extends Table {
  TextColumn get id => text()();
  TextColumn get householdId =>
      text().references(Households, #id, onDelete: KeyAction.restrict)();
  TextColumn get workerId =>
      text().references(Workers, #id, onDelete: KeyAction.restrict)();
  TextColumn get workTypeId =>
      text().references(WorkTypes, #id, onDelete: KeyAction.restrict)();
  IntColumn get ratePaisa => integer()();
  DateTimeColumn get effectiveFrom => dateTime()();
  DateTimeColumn get effectiveTo => dateTime().nullable()();
  DateTimeColumn get createdAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  TextColumn get syncStatus => text()();
  TextColumn get clientId => text()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {workerId, clientId},
  ];
}

/// WorkEntries table: work performed, applicable rate, and earnings.
@DataClassName('WorkEntryRow')
class WorkEntries extends Table {
  TextColumn get id => text()();
  TextColumn get householdId =>
      text().references(Households, #id, onDelete: KeyAction.restrict)();
  TextColumn get workerId =>
      text().references(Workers, #id, onDelete: KeyAction.restrict)();
  TextColumn get workTypeId =>
      text().references(WorkTypes, #id, onDelete: KeyAction.restrict)();
  DateTimeColumn get workDate => dateTime()();

  /// INVARIANT: Stored at creation time. Immutable historical rate in paisa.
  IntColumn get applicableRatePaisa => integer()();

  /// Decimal string representing work amount (e.g. "1.5" kg or days).
  TextColumn get workAmount => text()();

  /// INVARIANT: Stored at creation time. Immutable historical earnings in paisa.
  IntColumn get earningsPaisa => integer()();

  TextColumn get earningsSource => text()();
  TextColumn get attendanceType => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get status => text()();
  TextColumn get voidReason => text().nullable()();
  TextColumn get correctedById => text().nullable().references(
    WorkEntries,
    #id,
    onDelete: KeyAction.restrict,
  )();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  TextColumn get createdBy => text()();
  TextColumn get syncStatus => text()();
  TextColumn get clientId => text()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {householdId, clientId},
  ];
}

/// PaymentEntries table: recorded worker payments, advances, and excess recoveries.
@DataClassName('PaymentEntryRow')
class PaymentEntries extends Table {
  TextColumn get id => text()();
  TextColumn get householdId =>
      text().references(Households, #id, onDelete: KeyAction.restrict)();
  TextColumn get workerId =>
      text().references(Workers, #id, onDelete: KeyAction.restrict)();
  DateTimeColumn get paymentDate => dateTime()();

  /// INVARIANT: Must be strictly positive integer paisa (> 0).
  IntColumn get amountPaisa => integer()();

  TextColumn get paymentType => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get status => text()();
  TextColumn get voidReason => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  TextColumn get createdBy => text()();
  TextColumn get syncStatus => text()();
  TextColumn get clientId => text()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {householdId, clientId},
  ];
}

/// AuditEvents table: append-only traceable audit ledger.
@DataClassName('AuditEventRow')
class AuditEvents extends Table {
  TextColumn get id => text()();
  TextColumn get householdId =>
      text().references(Households, #id, onDelete: KeyAction.restrict)();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get action => text()();
  TextColumn get performedBy => text()();
  DateTimeColumn get timestamp => dateTime()();
  TextColumn get beforeSnapshot => text().nullable()();
  TextColumn get afterSnapshot => text().nullable()();
  TextColumn get syncStatus => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// ExportMetadataEntries table: record of manual backup exports.
@DataClassName('ExportMetadataRow')
class ExportMetadataEntries extends Table {
  TextColumn get id => text()();
  TextColumn get householdId =>
      text().references(Households, #id, onDelete: KeyAction.restrict)();
  DateTimeColumn get exportedAt => dateTime()();
  TextColumn get exportType => text()();
  IntColumn get recordCount => integer()();
  TextColumn get checksum => text()();
  TextColumn get fileName => text()();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// SyncMetadataEntries table: record of device-level sync watermarks and status.
@DataClassName('SyncMetadataRow')
class SyncMetadataEntries extends Table {
  TextColumn get id => text()();
  TextColumn get householdId =>
      text().references(Households, #id, onDelete: KeyAction.restrict)();
  TextColumn get deviceId => text()();
  DateTimeColumn get lastSyncAt => dateTime().nullable()();
  TextColumn get lastSyncStatus => text()();
  IntColumn get pendingCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {householdId, deviceId},
  ];
}

// ─────────────────────────────────────────────────────────────────
// Produce Management Tables (Schema v4)
// ─────────────────────────────────────────────────────────────────

/// ProduceMerchants table: merchant profiles for produce trading.
@DataClassName('ProduceMerchantRow')
class ProduceMerchants extends Table {
  TextColumn get id => text()();
  TextColumn get householdId =>
      text().references(Households, #id, onDelete: KeyAction.restrict)();
  TextColumn get name => text()();
  TextColumn get notes => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  TextColumn get syncStatus => text().clientDefault(() => 'pending')();
  TextColumn get clientId => text()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {householdId, clientId},
  ];
}

/// ProduceDeliveries table: delivery events linking merchant and date.
@DataClassName('ProduceDeliveryRow')
class ProduceDeliveries extends Table {
  TextColumn get id => text()();
  TextColumn get householdId =>
      text().references(Households, #id, onDelete: KeyAction.restrict)();
  TextColumn get merchantId =>
      text().references(ProduceMerchants, #id, onDelete: KeyAction.restrict)();
  DateTimeColumn get deliveryDate => dateTime()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  TextColumn get syncStatus => text().clientDefault(() => 'pending')();
  TextColumn get clientId => text()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {householdId, clientId},
  ];
}

/// ProduceSettlements table: quantity reconciliation events for produce items.
/// Declared BEFORE ProduceDeliveryItems because delivery items hold a FK to it.
@DataClassName('ProduceSettlementRow')
class ProduceSettlements extends Table {
  TextColumn get id => text()();
  TextColumn get householdId =>
      text().references(Households, #id, onDelete: KeyAction.restrict)();
  TextColumn get merchantId =>
      text().references(ProduceMerchants, #id, onDelete: KeyAction.restrict)();
  DateTimeColumn get settlementDate => dateTime()();

  /// Human-readable label for the reconciled period, e.g. "Ashwin 2081".
  TextColumn get reconciledPeriodLabel => text()();

  /// Agreed total amount for all settled items in this settlement (in paisa).
  IntColumn get agreedAmountPaisa =>
      integer().withDefault(const Constant(0))();

  /// Payment status: 'unpaid' | 'partial' | 'paid'
  TextColumn get paymentStatus => text()();

  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  TextColumn get syncStatus => text().clientDefault(() => 'pending')();
  TextColumn get clientId => text()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {householdId, clientId},
  ];
}

/// ProduceDeliveryItems table: individual product rows within a delivery.
/// Has a nullable FK to ProduceSettlements (null = unsettled).
@DataClassName('ProduceDeliveryItemRow')
class ProduceDeliveryItems extends Table {
  TextColumn get id => text()();
  TextColumn get householdId =>
      text().references(Households, #id, onDelete: KeyAction.restrict)();
  TextColumn get deliveryId =>
      text().references(ProduceDeliveries, #id, onDelete: KeyAction.restrict)();

  /// Nullable FK to ProduceSettlements. NULL = unsettled; non-null = settled.
  TextColumn get settlementId => text()
      .nullable()
      .references(ProduceSettlements, #id, onDelete: KeyAction.setNull)();

  TextColumn get productName => text()();

  /// Decimal string representing quantity, e.g. "2.5" kg or "10" pieces.
  TextColumn get quantity => text()();

  /// Unit label: KG / Gram / Piece / Bundle / Bora / Dozen / custom text.
  TextColumn get unit => text()();

  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  TextColumn get syncStatus => text().clientDefault(() => 'pending')();
  TextColumn get clientId => text()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {householdId, clientId},
  ];
}

/// ProducePaymentInstallments table: individual payment installments against a settlement.
@DataClassName('ProducePaymentInstallmentRow')
class ProducePaymentInstallments extends Table {
  TextColumn get id => text()();
  TextColumn get householdId =>
      text().references(Households, #id, onDelete: KeyAction.restrict)();
  TextColumn get settlementId =>
      text().references(ProduceSettlements, #id, onDelete: KeyAction.restrict)();
  DateTimeColumn get paymentDate => dateTime()();

  /// Payment amount in paisa. Must be strictly positive (> 0).
  IntColumn get amountPaisa => integer()();

  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  DateTimeColumn get updatedAt =>
      dateTime().clientDefault(() => DateTime.now().toUtc())();
  TextColumn get syncStatus => text().clientDefault(() => 'pending')();
  TextColumn get clientId => text()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {householdId, clientId},
  ];
}
