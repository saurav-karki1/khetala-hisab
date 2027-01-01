import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:digital_khetala_hisab_kitab/data/local/tables.dart';

part 'app_database.g.dart';

/// The primary local SQLite database for Digital Khetala Hisab-Kitab.
///
/// Fully supports offline read/write operations and schema migrations.
@DriftDatabase(
  tables: [
    Households,
    HouseholdUsers,
    Workers,
    WorkTypes,
    WorkerRateOverrides,
    WorkEntries,
    PaymentEntries,
    AuditEvents,
    ExportMetadataEntries,
    SyncMetadataEntries,
    ProduceMerchants,
    ProduceDeliveries,
    ProduceSettlements,
    ProduceDeliveryItems,
    ProducePaymentInstallments,
  ],
)
class AppDatabase extends _$AppDatabase {
  final bool injectMigrationFailure;

  AppDatabase(super.e, {this.injectMigrationFailure = false});

  /// In-memory constructor for unit and integration testing.
  factory AppDatabase.inMemory({bool injectMigrationFailure = false}) {
    return AppDatabase(
      NativeDatabase.memory(),
      injectMigrationFailure: injectMigrationFailure,
    );
  }

  /// On-disk constructor for production local persistence.
  factory AppDatabase.onDisk(File file, {bool injectMigrationFailure = false}) {
    return AppDatabase(
      LazyDatabase(() async => NativeDatabase.createInBackground(file)),
      injectMigrationFailure: injectMigrationFailure,
    );
  }

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await createCustomIndexes();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      await customStatement('PRAGMA foreign_keys = ON;');
      if (from < 2) {
        await transaction(() async {
          await migrateV1ToV2(m, injectFailure: injectMigrationFailure);
        });
      }
      if (from < 3) {
        await migrateV2ToV3();
      }
      if (from < 4) {
        await migrateV3ToV4(m);
      }
    },
    beforeOpen: (OpeningDetails details) async {
      // Strictly enforce SQLite foreign key constraints
      await customStatement('PRAGMA foreign_keys = ON;');
    },
  );

  /// Executes atomic migration from Schema v1 to Schema v2.
  ///
  /// Preserves all IDs, household associations, financial values, historical rates,
  /// void/correction statuses, and audit events.
  Future<void> migrateV1ToV2(Migrator m, {bool injectFailure = false}) async {
    // Step 1: In-place column additions with safe temporary defaults for populated parent tables
    await customStatement(
      'ALTER TABLE households ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0;',
    );
    await customStatement(
      "ALTER TABLE households ADD COLUMN sync_status TEXT NOT NULL DEFAULT 'synced';",
    );

    await customStatement(
      'ALTER TABLE workers ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0;',
    );

    await customStatement(
      'ALTER TABLE work_types ADD COLUMN created_at INTEGER NOT NULL DEFAULT 0;',
    );
    await customStatement(
      'ALTER TABLE work_types ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0;',
    );

    await customStatement(
      'ALTER TABLE work_entries ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0;',
    );

    await customStatement(
      'ALTER TABLE payment_entries ADD COLUMN updated_at INTEGER NOT NULL DEFAULT 0;',
    );

    // Step 2: Deterministic backfills from existing parent timestamps
    await customStatement(
      'UPDATE households SET updated_at = created_at WHERE updated_at = 0;',
    );
    await customStatement(
      'UPDATE workers SET updated_at = created_at WHERE updated_at = 0;',
    );

    await customStatement('''
      UPDATE work_types
      SET created_at = COALESCE(
        (SELECT timestamp FROM audit_events WHERE entity_type = 'WorkType' AND entity_id = work_types.id AND action = 'create' LIMIT 1),
        (SELECT created_at FROM households WHERE households.id = work_types.household_id LIMIT 1)
      )
      WHERE created_at = 0;
    ''');
    await customStatement(
      'UPDATE work_types SET updated_at = created_at WHERE updated_at = 0;',
    );

    await customStatement(
      'UPDATE work_entries SET updated_at = created_at WHERE updated_at = 0;',
    );
    await customStatement(
      'UPDATE payment_entries SET updated_at = created_at WHERE updated_at = 0;',
    );

    // If simulating an interrupted/failed migration in tests, abort before rebuilding tables
    if (injectFailure) {
      throw Exception('Simulated migration failure for rollback verification');
    }

    // Step 3: Atomic leaf-table rebuild for worker_rate_overrides
    // Preserves PK, both existing FKs, unique constraint, and populates household_id directly from workers
    await customStatement('''
      CREATE TABLE worker_rate_overrides_v2 (
        id TEXT NOT NULL PRIMARY KEY,
        household_id TEXT NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
        worker_id TEXT NOT NULL REFERENCES workers(id) ON DELETE RESTRICT,
        work_type_id TEXT NOT NULL REFERENCES work_types(id) ON DELETE RESTRICT,
        rate_paisa INTEGER NOT NULL,
        effective_from INTEGER NOT NULL,
        effective_to INTEGER,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        sync_status TEXT NOT NULL,
        client_id TEXT NOT NULL,
        UNIQUE (worker_id, client_id)
      );
    ''');

    await customStatement('''
      INSERT INTO worker_rate_overrides_v2 (
        id, household_id, worker_id, work_type_id, rate_paisa,
        effective_from, effective_to, created_at, updated_at, sync_status, client_id
      )
      SELECT 
        wro.id,
        w.household_id,
        wro.worker_id,
        wro.work_type_id,
        wro.rate_paisa,
        wro.effective_from,
        wro.effective_to,
        wro.effective_from,
        wro.effective_from,
        wro.sync_status,
        wro.client_id
      FROM worker_rate_overrides wro
      JOIN workers w ON w.id = wro.worker_id;
    ''');

    await customStatement('DROP TABLE worker_rate_overrides;');
    await customStatement(
      'ALTER TABLE worker_rate_overrides_v2 RENAME TO worker_rate_overrides;',
    );

    // Step 4: Create new tables
    await m.createTable(householdUsers);
    await m.createTable(syncMetadataEntries);

    // Step 5: Recreate and create lookup and sync indexes
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_rate_overrides_lookup ON worker_rate_overrides (worker_id, work_type_id, effective_from);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_rate_overrides_sync ON worker_rate_overrides (household_id, sync_status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_workers_sync ON workers (household_id, sync_status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_work_types_sync ON work_types (household_id, sync_status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_work_entries_sync ON work_entries (household_id, sync_status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_payment_entries_sync ON payment_entries (household_id, sync_status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_audit_events_sync ON audit_events (household_id, sync_status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_household_users_lookup ON household_users (household_id, auth_uid);',
    );

    // Step 6: In-transaction sentinel timestamp validation gate
    final countRow = await customSelect('''
      SELECT 
        (SELECT COUNT(*) FROM workers WHERE updated_at <= 0) +
        (SELECT COUNT(*) FROM work_types WHERE created_at <= 0 OR updated_at <= 0) +
        (SELECT COUNT(*) FROM work_entries WHERE updated_at <= 0) +
        (SELECT COUNT(*) FROM payment_entries WHERE updated_at <= 0) +
        (SELECT COUNT(*) FROM households WHERE updated_at <= 0) +
        (SELECT COUNT(*) FROM worker_rate_overrides WHERE created_at <= 0 OR updated_at <= 0) AS invalid_count;
    ''').getSingle();

    final invalidCount = countRow.read<int>('invalid_count');
    if (invalidCount > 0) {
      throw StateError(
        'Migration validation failed: $invalidCount sentinel timestamps detected',
      );
    }
  }

  /// Executes safe migration from Schema v2 to Schema v3.
  ///
  /// Adds the optional `address` column to the workers table.
  /// This is a backward-compatible, non-destructive migration — existing rows
  /// will have NULL for address, which is the correct default.
  Future<void> migrateV2ToV3() async {
    // ALTER TABLE ... ADD COLUMN with nullable TEXT is always safe in SQLite:
    // existing rows get NULL and no data is lost.
    await customStatement('ALTER TABLE workers ADD COLUMN address TEXT;');
  }

  /// Executes safe migration from Schema v3 to Schema v4.
  ///
  /// Creates 5 new produce management tables and performance indexes.
  /// No existing data is touched — this is a purely additive migration.
  Future<void> migrateV3ToV4(Migrator m) async {
    // Safe: creates entirely new tables. No existing data touched.
    await m.createTable(produceMerchants);
    await m.createTable(produceDeliveries);
    await m.createTable(produceSettlements);
    await m.createTable(produceDeliveryItems);
    await m.createTable(producePaymentInstallments);
    // Create indexes for fast queries
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_produce_merchants_hh ON produce_merchants (household_id, sync_status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_produce_deliveries_merchant ON produce_deliveries (merchant_id, delivery_date);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_produce_items_delivery ON produce_delivery_items (delivery_id);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_produce_items_settlement ON produce_delivery_items (settlement_id);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_produce_settlements_merchant ON produce_settlements (merchant_id, settlement_date);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_produce_payments_settlement ON produce_payment_installments (settlement_id);',
    );
  }

  /// Creates indexes for fast date queries, ledger aggregations, and rate lookups.
  Future<void> createCustomIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_work_entries_worker_date ON work_entries (worker_id, work_date);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_work_entries_worker_status ON work_entries (worker_id, status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_payment_entries_worker_date ON payment_entries (worker_id, payment_date);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_payment_entries_worker_status ON payment_entries (worker_id, status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_rate_overrides_lookup ON worker_rate_overrides (worker_id, work_type_id, effective_from);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_audit_events_lookup ON audit_events (household_id, entity_type, entity_id);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_rate_overrides_sync ON worker_rate_overrides (household_id, sync_status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_workers_sync ON workers (household_id, sync_status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_work_types_sync ON work_types (household_id, sync_status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_work_entries_sync ON work_entries (household_id, sync_status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_payment_entries_sync ON payment_entries (household_id, sync_status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_audit_events_sync ON audit_events (household_id, sync_status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_household_users_lookup ON household_users (household_id, auth_uid);',
    );
    // Produce management indexes
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_produce_merchants_hh ON produce_merchants (household_id, sync_status);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_produce_deliveries_merchant ON produce_deliveries (merchant_id, delivery_date);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_produce_items_delivery ON produce_delivery_items (delivery_id);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_produce_items_settlement ON produce_delivery_items (settlement_id);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_produce_settlements_merchant ON produce_settlements (merchant_id, settlement_date);',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_produce_payments_settlement ON produce_payment_installments (settlement_id);',
    );
  }
}
