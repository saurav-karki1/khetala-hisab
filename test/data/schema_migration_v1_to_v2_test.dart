/// Targeted test suite for Drift Schema Evolution (v1 -> v2) for Phase 5B.
///
/// Verifies:
/// 1. Full migration from populated Schema v1 to v2 preserving:
///    - exact paisa balances for positive/negative workers
///    - all record IDs, household associations, and audit history
///    - historical immutable rates and earnings snapshots
///    - backfilled timestamps without any sentinel 0 values
/// 2. Rollback verification: Injected failure in production transaction rolls back
///    all DDL and DML, leaving user_version = 1 and v1 tables/records intact.
/// 3. Updating/voiding migrated records changes updated_at and marks sync_status pending
///    while preserving original rates and earnings.
/// 4. Backward-compatible restoration of v1 JSON backups with checksum integrity
///    and order-independent WorkerRateOverride.householdId resolution.
library;

import 'dart:io';

import 'package:digital_khetala_hisab_kitab/data/backup/backup_payload.dart';
import 'package:digital_khetala_hisab_kitab/data/backup/backup_serializer.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart';

void _createV1Schema(Database db) {
  db.execute('PRAGMA foreign_keys = ON;');
  db.execute('''
    CREATE TABLE households (
      id TEXT NOT NULL PRIMARY KEY,
      name TEXT NOT NULL,
      owner_user_id TEXT,
      created_at INTEGER NOT NULL
    );
  ''');
  db.execute('''
    CREATE TABLE workers (
      id TEXT NOT NULL PRIMARY KEY,
      household_id TEXT NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
      name TEXT NOT NULL,
      phone TEXT,
      opening_balance_paisa INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at INTEGER NOT NULL,
      sync_status TEXT NOT NULL DEFAULT 'pending',
      client_id TEXT NOT NULL UNIQUE
    );
  ''');
  db.execute('''
    CREATE TABLE work_types (
      id TEXT NOT NULL PRIMARY KEY,
      household_id TEXT NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
      name_en TEXT NOT NULL,
      name_ne TEXT NOT NULL,
      default_rate_paisa INTEGER NOT NULL,
      unit_label_en TEXT NOT NULL,
      unit_label_ne TEXT NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1,
      sync_status TEXT NOT NULL DEFAULT 'pending',
      client_id TEXT NOT NULL UNIQUE
    );
  ''');
  db.execute('''
    CREATE TABLE worker_rate_overrides (
      id TEXT NOT NULL PRIMARY KEY,
      worker_id TEXT NOT NULL REFERENCES workers(id) ON DELETE RESTRICT,
      work_type_id TEXT NOT NULL REFERENCES work_types(id) ON DELETE RESTRICT,
      rate_paisa INTEGER NOT NULL,
      effective_from INTEGER NOT NULL,
      effective_to INTEGER,
      sync_status TEXT NOT NULL DEFAULT 'pending',
      client_id TEXT NOT NULL,
      UNIQUE (worker_id, client_id)
    );
  ''');
  db.execute('''
    CREATE TABLE work_entries (
      id TEXT NOT NULL PRIMARY KEY,
      household_id TEXT NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
      worker_id TEXT NOT NULL REFERENCES workers(id) ON DELETE RESTRICT,
      work_type_id TEXT NOT NULL REFERENCES work_types(id) ON DELETE RESTRICT,
      work_date INTEGER NOT NULL,
      applicable_rate_paisa INTEGER NOT NULL,
      work_amount TEXT NOT NULL,
      earnings_paisa INTEGER NOT NULL,
      earnings_source TEXT NOT NULL,
      attendance_type TEXT NOT NULL,
      notes TEXT,
      status TEXT NOT NULL DEFAULT 'active',
      void_reason TEXT,
      corrected_by_id TEXT,
      created_at INTEGER NOT NULL,
      created_by TEXT NOT NULL,
      sync_status TEXT NOT NULL DEFAULT 'pending',
      client_id TEXT NOT NULL UNIQUE
    );
  ''');
  db.execute('''
    CREATE TABLE payment_entries (
      id TEXT NOT NULL PRIMARY KEY,
      household_id TEXT NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
      worker_id TEXT NOT NULL REFERENCES workers(id) ON DELETE RESTRICT,
      payment_date INTEGER NOT NULL,
      amount_paisa INTEGER NOT NULL,
      payment_type TEXT NOT NULL,
      notes TEXT,
      status TEXT NOT NULL DEFAULT 'active',
      void_reason TEXT,
      created_at INTEGER NOT NULL,
      created_by TEXT NOT NULL,
      sync_status TEXT NOT NULL DEFAULT 'pending',
      client_id TEXT NOT NULL UNIQUE
    );
  ''');
  db.execute('''
    CREATE TABLE audit_events (
      id TEXT NOT NULL PRIMARY KEY,
      household_id TEXT NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
      entity_type TEXT NOT NULL,
      entity_id TEXT NOT NULL,
      action TEXT NOT NULL,
      performed_by TEXT NOT NULL,
      timestamp INTEGER NOT NULL,
      before_snapshot TEXT,
      after_snapshot TEXT,
      sync_status TEXT NOT NULL DEFAULT 'pending'
    );
  ''');

  db.execute(
    'CREATE INDEX idx_work_entries_worker_date ON work_entries (worker_id, work_date);',
  );
  db.execute(
    'CREATE INDEX idx_work_entries_worker_status ON work_entries (worker_id, status);',
  );
  db.execute(
    'CREATE INDEX idx_payment_entries_worker_date ON payment_entries (worker_id, payment_date);',
  );
  db.execute(
    'CREATE INDEX idx_payment_entries_worker_status ON payment_entries (worker_id, status);',
  );
  db.execute(
    'CREATE INDEX idx_rate_overrides_lookup ON worker_rate_overrides (worker_id, work_type_id, effective_from);',
  );
  db.execute(
    'CREATE INDEX idx_audit_events_lookup ON audit_events (household_id, entity_type, entity_id);',
  );

  db.execute('PRAGMA user_version = 1;');
}

void _seedV1Data(Database db) {
  // Household
  db.execute(
    "INSERT INTO households (id, name, owner_user_id, created_at) VALUES ('hh-01', 'Green Hills Farm', NULL, 1760000000);",
  );

  // Worker 1: Positive opening balance (Rs 500)
  db.execute(
    "INSERT INTO workers (id, household_id, name, phone, opening_balance_paisa, is_active, created_at, sync_status, client_id) "
    "VALUES ('w-pos', 'hh-01', 'Ram Bahadur', '9800000001', 50000, 1, 1760000000, 'pending', 'cw-pos-01');",
  );

  // Worker 2: Negative opening balance (-Rs 200)
  db.execute(
    "INSERT INTO workers (id, household_id, name, phone, opening_balance_paisa, is_active, created_at, sync_status, client_id) "
    "VALUES ('w-neg', 'hh-01', 'Hari Prasad', '9800000002', -20000, 1, 1760000000, 'pending', 'cw-neg-01');",
  );

  // WorkType 1: With a creation audit event
  db.execute(
    "INSERT INTO work_types (id, household_id, name_en, name_ne, default_rate_paisa, unit_label_en, unit_label_ne, is_active, sync_status, client_id) "
    "VALUES ('wt-01', 'hh-01', 'Tea Picking', 'चिया टिप्ने', 5000, 'kg', 'किलो', 1, 'pending', 'cwt-01');",
  );
  db.execute(
    "INSERT INTO audit_events (id, household_id, entity_type, entity_id, action, performed_by, timestamp, sync_status) "
    "VALUES ('ae-wt-01', 'hh-01', 'WorkType', 'wt-01', 'create', 'user-01', 1760000100, 'pending');",
  );

  // WorkType 2: Without audit event (tests household fallback)
  db.execute(
    "INSERT INTO work_types (id, household_id, name_en, name_ne, default_rate_paisa, unit_label_en, unit_label_ne, is_active, sync_status, client_id) "
    "VALUES ('wt-02', 'hh-01', 'Plowing', 'जोत्ने', 3000, 'day', 'दिन', 1, 'pending', 'cwt-02');",
  );

  // WorkerRateOverride for w-pos on wt-01
  db.execute(
    "INSERT INTO worker_rate_overrides (id, worker_id, work_type_id, rate_paisa, effective_from, effective_to, sync_status, client_id) "
    "VALUES ('ro-01', 'w-pos', 'wt-01', 6000, 1760000200, NULL, 'pending', 'cro-01');",
  );

  // Work Entries for w-pos:
  // Active entry 1: 2.5 * 6000 paisa = 15000 paisa
  db.execute(
    "INSERT INTO work_entries (id, household_id, worker_id, work_type_id, work_date, applicable_rate_paisa, work_amount, earnings_paisa, earnings_source, attendance_type, notes, status, void_reason, corrected_by_id, created_at, created_by, sync_status, client_id) "
    "VALUES ('we-01', 'hh-01', 'w-pos', 'wt-01', 1760000300, 6000, '2.5', 15000, 'calculated', 'fullDay', 'Morning shift', 'active', NULL, NULL, 1760000300, 'user-01', 'pending', 'cwe-01');",
  );
  // Voided entry 2: 1.0 * 6000 paisa = 6000 paisa (must NOT affect balance)
  db.execute(
    "INSERT INTO work_entries (id, household_id, worker_id, work_type_id, work_date, applicable_rate_paisa, work_amount, earnings_paisa, earnings_source, attendance_type, notes, status, void_reason, corrected_by_id, created_at, created_by, sync_status, client_id) "
    "VALUES ('we-02', 'hh-01', 'w-pos', 'wt-01', 1760000400, 6000, '1.0', 6000, 'calculated', 'fullDay', NULL, 'voided', 'Mistake entry', NULL, 1760000400, 'user-01', 'pending', 'cwe-02');",
  );

  // Payment Entries for w-pos:
  // Active payment: 10000 paisa
  db.execute(
    "INSERT INTO payment_entries (id, household_id, worker_id, payment_date, amount_paisa, payment_type, notes, status, void_reason, created_at, created_by, sync_status, client_id) "
    "VALUES ('pe-01', 'hh-01', 'w-pos', 1760000500, 10000, 'payment', 'Partial payout', 'active', NULL, 1760000500, 'user-01', 'pending', 'cpe-01');",
  );
  // Voided payment: 5000 paisa (must NOT affect balance)
  db.execute(
    "INSERT INTO payment_entries (id, household_id, worker_id, payment_date, amount_paisa, payment_type, notes, status, void_reason, created_at, created_by, sync_status, client_id) "
    "VALUES ('pe-02', 'hh-01', 'w-pos', 1760000600, 5000, 'advance', NULL, 'voided', 'Entered twice', 1760000600, 'user-01', 'pending', 'cpe-02');",
  );

  // Entries for w-neg:
  // Active work entry: 1.0 * 3000 paisa = 3000 paisa
  db.execute(
    "INSERT INTO work_entries (id, household_id, worker_id, work_type_id, work_date, applicable_rate_paisa, work_amount, earnings_paisa, earnings_source, attendance_type, notes, status, void_reason, corrected_by_id, created_at, created_by, sync_status, client_id) "
    "VALUES ('we-03', 'hh-01', 'w-neg', 'wt-02', 1760000700, 3000, '1.0', 3000, 'calculated', 'fullDay', NULL, 'active', NULL, NULL, 1760000700, 'user-01', 'pending', 'cwe-03');",
  );
  // Active payment: 4000 paisa
  db.execute(
    "INSERT INTO payment_entries (id, household_id, worker_id, payment_date, amount_paisa, payment_type, notes, status, void_reason, created_at, created_by, sync_status, client_id) "
    "VALUES ('pe-03', 'hh-01', 'w-neg', 1760000800, 4000, 'payment', NULL, 'active', NULL, 1760000800, 'user-01', 'pending', 'cpe-03');",
  );
}

void main() {
  group('Schema v1 -> v2 Migration', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('drift_migration_test_');
      dbFile = File('${tempDir.path}/test_v1.db');
      final rawDb = sqlite3.open(dbFile.path);
      _createV1Schema(rawDb);
      _seedV1Data(rawDb);
      rawDb.dispose();
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'migrates populated v1 database preserving records, IDs, associations, audit history, and exact financial balances',
      () async {
        final db = AppDatabase(NativeDatabase(dbFile));
        addTearDown(db.close);

        // Trigger migration by executing a query on the database
        final households = await db.select(db.households).get();
        expect(households, hasLength(1));
        // db.schemaVersion is the Dart code constant (current = 4).
        // The DB file user_version was bumped through all migrations up to 4.
        expect(db.schemaVersion, equals(4));

        // 1. Verify PRAGMA user_version is 4 after all migrations applied
        final userVersionRow = await db
            .customSelect('PRAGMA user_version;')
            .getSingle();
        expect(userVersionRow.read<int>('user_version'), equals(4));

        // 2. Verify Households columns and backfill
        final hh = households.first;
        expect(hh.id, equals('hh-01'));
        expect(hh.name, equals('Green Hills Farm'));
        expect(hh.createdAt.millisecondsSinceEpoch, equals(1760000000 * 1000));
        expect(hh.updatedAt.millisecondsSinceEpoch, equals(1760000000 * 1000));
        expect(hh.syncStatus, equals('synced'));

        // 3. Verify Workers columns and backfill
        final workers = await db.select(db.workers).get();
        expect(workers, hasLength(2));
        final wPos = workers.firstWhere((w) => w.id == 'w-pos');
        expect(wPos.openingBalancePaisa, equals(50000));
        expect(
          wPos.createdAt.millisecondsSinceEpoch,
          equals(1760000000 * 1000),
        );
        expect(
          wPos.updatedAt.millisecondsSinceEpoch,
          equals(1760000000 * 1000),
        );

        final wNeg = workers.firstWhere((w) => w.id == 'w-neg');
        expect(wNeg.openingBalancePaisa, equals(-20000));
        expect(
          wNeg.createdAt.millisecondsSinceEpoch,
          equals(1760000000 * 1000),
        );
        expect(
          wNeg.updatedAt.millisecondsSinceEpoch,
          equals(1760000000 * 1000),
        );

        // 4. Verify WorkTypes backfill (from audit event vs from household)
        final workTypes = await db.select(db.workTypes).get();
        expect(workTypes, hasLength(2));
        final wt1 = workTypes.firstWhere((w) => w.id == 'wt-01');
        expect(
          wt1.createdAt.millisecondsSinceEpoch,
          equals(1760000100 * 1000),
        ); // audit event timestamp
        expect(wt1.updatedAt.millisecondsSinceEpoch, equals(1760000100 * 1000));

        final wt2 = workTypes.firstWhere((w) => w.id == 'wt-02');
        expect(
          wt2.createdAt.millisecondsSinceEpoch,
          equals(1760000000 * 1000),
        ); // household created_at fallback
        expect(wt2.updatedAt.millisecondsSinceEpoch, equals(1760000000 * 1000));

        // 5. Verify WorkerRateOverrides leaf rebuild and household_id population
        final overrides = await db.select(db.workerRateOverrides).get();
        expect(overrides, hasLength(1));
        final ro = overrides.first;
        expect(ro.id, equals('ro-01'));
        expect(
          ro.householdId,
          equals('hh-01'),
        ); // Populated from parent worker!
        expect(ro.workerId, equals('w-pos'));
        expect(ro.workTypeId, equals('wt-01'));
        expect(ro.ratePaisa, equals(6000));
        expect(ro.createdAt.millisecondsSinceEpoch, equals(1760000200 * 1000));
        expect(ro.updatedAt.millisecondsSinceEpoch, equals(1760000200 * 1000));

        // 6. Verify WorkEntries and PaymentEntries
        final workEntries = await db.select(db.workEntries).get();
        expect(workEntries, hasLength(3));
        for (final we in workEntries) {
          expect(we.updatedAt, equals(we.createdAt));
        }

        final paymentEntries = await db.select(db.paymentEntries).get();
        expect(paymentEntries, hasLength(3));
        for (final pe in paymentEntries) {
          expect(pe.updatedAt, equals(pe.createdAt));
        }

        // 7. Verify zero sentinel timestamps (updated_at <= 0)
        final sentinelCheck = await db.customSelect('''
          SELECT 
            (SELECT COUNT(*) FROM workers WHERE updated_at <= 0) +
            (SELECT COUNT(*) FROM work_types WHERE created_at <= 0 OR updated_at <= 0) +
            (SELECT COUNT(*) FROM work_entries WHERE updated_at <= 0) +
            (SELECT COUNT(*) FROM payment_entries WHERE updated_at <= 0) +
            (SELECT COUNT(*) FROM households WHERE updated_at <= 0) +
            (SELECT COUNT(*) FROM worker_rate_overrides WHERE created_at <= 0 OR updated_at <= 0) AS invalid_count;
        ''').getSingle();
        expect(sentinelCheck.read<int>('invalid_count'), equals(0));

        // 8. Verify Financial Balances:
        // Worker w-pos:
        // Opening: 50000 paisa (Rs 500.00)
        // Active work earnings: 15000 paisa (we-01: 2.5 * 6000), voided we-02 excluded
        // Active payments: 10000 paisa (pe-01: 10000), voided pe-02 excluded
        // Net balance: 50000 + 15000 - 10000 = 55000 paisa (Rs 550.00)
        final wPosEarnings = workEntries
            .where((e) => e.workerId == 'w-pos' && e.status == 'active')
            .fold<int>(0, (sum, e) => sum + e.earningsPaisa);
        final wPosPayments = paymentEntries
            .where((e) => e.workerId == 'w-pos' && e.status == 'active')
            .fold<int>(0, (sum, e) => sum + e.amountPaisa);
        final wPosNet = wPos.openingBalancePaisa + wPosEarnings - wPosPayments;
        expect(wPosEarnings, equals(15000));
        expect(wPosPayments, equals(10000));
        expect(wPosNet, equals(55000));

        // Worker w-neg:
        // Opening: -20000 paisa (-Rs 200.00)
        // Active work earnings: 3000 paisa (we-03: 1.0 * 3000)
        // Active payments: 4000 paisa (pe-03: 4000)
        // Net balance: -20000 + 3000 - 4000 = -21000 paisa (-Rs 210.00)
        final wNegEarnings = workEntries
            .where((e) => e.workerId == 'w-neg' && e.status == 'active')
            .fold<int>(0, (sum, e) => sum + e.earningsPaisa);
        final wNegPayments = paymentEntries
            .where((e) => e.workerId == 'w-neg' && e.status == 'active')
            .fold<int>(0, (sum, e) => sum + e.amountPaisa);
        final wNegNet = wNeg.openingBalancePaisa + wNegEarnings - wNegPayments;
        expect(wNegEarnings, equals(3000));
        expect(wNegPayments, equals(4000));
        expect(wNegNet, equals(-21000));

        // 9. Verify new v2 tables exist and are operable
        final users = await db.select(db.householdUsers).get();
        expect(users, isEmpty);
        final syncMeta = await db.select(db.syncMetadataEntries).get();
        expect(syncMeta, isEmpty);
      },
    );

    test(
      'migration failure in transaction rolls back cleanly, leaving v1 database and records intact',
      () async {
        // Attempt migration with failure injection
        final failingDb = AppDatabase(
          NativeDatabase(dbFile),
          injectMigrationFailure: true,
        );

        expect(
          () async => await failingDb.select(failingDb.households).get(),
          throwsA(isA<Exception>()),
        );

        await failingDb.close();

        // Verify underlying database state using raw sqlite3
        final inspectDb = sqlite3.open(dbFile.path);
        addTearDown(inspectDb.dispose);

        // PRAGMA user_version MUST remain 1
        final versionRes = inspectDb.select('PRAGMA user_version;');
        expect(versionRes.first['user_version'], equals(1));

        // New tables MUST NOT exist
        final huTable = inspectDb.select(
          "SELECT count(*) AS cnt FROM sqlite_master WHERE type = 'table' AND name = 'household_users';",
        );
        expect(huTable.first['cnt'], equals(0));

        final smTable = inspectDb.select(
          "SELECT count(*) AS cnt FROM sqlite_master WHERE type = 'table' AND name = 'sync_metadata_entries';",
        );
        expect(smTable.first['cnt'], equals(0));

        final wroV2Table = inspectDb.select(
          "SELECT count(*) AS cnt FROM sqlite_master WHERE type = 'table' AND name = 'worker_rate_overrides_v2';",
        );
        expect(wroV2Table.first['cnt'], equals(0));

        // Added columns MUST NOT exist in households (rolled back)
        final cols = inspectDb.select('PRAGMA table_info(households);');
        final colNames = cols.map((row) => row['name'] as String).toList();
        expect(colNames.contains('updated_at'), isFalse);
        expect(colNames.contains('sync_status'), isFalse);

        // Verify all v1 data rows are intact
        final workersCount = inspectDb.select(
          'SELECT count(*) AS cnt FROM workers;',
        );
        expect(workersCount.first['cnt'], equals(2));

        final workEntriesCount = inspectDb.select(
          'SELECT count(*) AS cnt FROM work_entries;',
        );
        expect(workEntriesCount.first['cnt'], equals(3));

        final paymentsCount = inspectDb.select(
          'SELECT count(*) AS cnt FROM payment_entries;',
        );
        expect(paymentsCount.first['cnt'], equals(3));

        // Now re-open with injectMigrationFailure: false to verify it can subsequently migrate cleanly
        inspectDb.dispose();

        final cleanDb = AppDatabase(NativeDatabase(dbFile));
        addTearDown(cleanDb.close);

        final households = await cleanDb.select(cleanDb.households).get();
        expect(households, hasLength(1));
        expect(cleanDb.schemaVersion, equals(4));
      },
    );

    test(
      'voiding a migrated work entry updates updated_at and marks sync_status pending while preserving immutable financial snapshot',
      () async {
        final db = AppDatabase(NativeDatabase(dbFile));
        addTearDown(db.close);

        // Trigger migration
        await db.select(db.households).get();

        final workEntryDao = WorkEntryDao(db);
        final entryBefore = await (db.select(
          db.workEntries,
        )..where((e) => e.id.equals('we-01'))).getSingle();
        expect(entryBefore.status, equals('active'));
        final originalCreatedAt = entryBefore.createdAt;
        final originalRate = entryBefore.applicableRatePaisa;
        final originalAmount = entryBefore.workAmount;
        final originalEarnings = entryBefore.earningsPaisa;

        // Void the entry
        final audit = AuditEvent(
          id: 'ae-void-01',
          householdId: 'hh-01',
          entityType: 'WorkEntry',
          entityId: 'we-01',
          action: AuditAction.voidAction,
          performedBy: 'user-01',
          timestamp: DateTime.utc(2026, 10, 15, 12, 0, 0),
          syncStatus: SyncStatus.pending,
        );

        final domainEntry = await workEntryDao.getWorkEntryById('we-01');
        final voided = domainEntry!.voidWithReason('Rain cancellation');
        await workEntryDao.voidWorkEntryWithAudit(voided, audit);

        final entryAfter = await (db.select(
          db.workEntries,
        )..where((e) => e.id.equals('we-01'))).getSingle();
        expect(entryAfter.status, equals('voided'));
        expect(entryAfter.voidReason, equals('Rain cancellation'));
        expect(entryAfter.syncStatus, equals('pending'));
        expect(entryAfter.updatedAt.isAfter(originalCreatedAt), isTrue);

        // Invariant: Historical financial snapshots remain strictly immutable
        expect(entryAfter.applicableRatePaisa, equals(originalRate));
        expect(entryAfter.workAmount, equals(originalAmount));
        expect(entryAfter.earningsPaisa, equals(originalEarnings));

        // Verify balance re-calculation excludes the voided entry
        final activeWork = await workEntryDao.getActiveWorkEntriesForWorker(
          'w-pos',
        );
        final activeEarningsPaisa = activeWork.fold<int>(
          0,
          (sum, e) => sum + e.earnings.inPaisa,
        );
        expect(
          activeEarningsPaisa,
          equals(0),
        ); // we-01 was the only active entry
      },
    );

    test(
      'restores v1 JSON backup cleanly into a v2 database with correct checksum and resolves rate override household_id',
      () async {
        final serializer = BackupSerializer();

        // Construct a genuine Schema v1 backup payload (no updated_at, no work_type created_at, no rate_override household_id)
        final v1Records = BackupRecords(
          households: [
            const HouseholdBackup(
              id: 'hh-v1-01',
              name: 'V1 Backup Farm',
              createdAt: '2026-09-01T08:00:00.000Z',
            ),
          ],
          workers: [
            const WorkerBackup(
              id: 'w-v1-01',
              householdId: 'hh-v1-01',
              name: 'Gita Maya',
              phone: '9841234567',
              openingBalancePaisa: '25000',
              isActive: true,
              createdAt: '2026-09-01T08:30:00.000Z',
              syncStatus: 'synced',
              clientId: 'cw-v1-01',
            ),
          ],
          workTypes: [
            const WorkTypeBackup(
              id: 'wt-v1-01',
              householdId: 'hh-v1-01',
              nameEn: 'Corn Harvesting',
              nameNe: 'मकै भाँच्ने',
              defaultRatePaisa: '4000',
              unitLabelEn: 'day',
              unitLabelNe: 'दिन',
              isActive: true,
              syncStatus: 'synced',
              clientId: 'cwt-v1-01',
            ),
          ],
          workerRateOverrides: [
            // Notice: householdId is null (as in v1 backups)
            const WorkerRateOverrideBackup(
              id: 'ro-v1-01',
              householdId: null,
              workerId: 'w-v1-01',
              workTypeId: 'wt-v1-01',
              ratePaisa: '4500',
              effectiveFrom: '2026-09-02T00:00:00.000Z',
              syncStatus: 'synced',
              clientId: 'cro-v1-01',
            ),
          ],
          workEntries: [
            const WorkEntryBackup(
              id: 'we-v1-01',
              householdId: 'hh-v1-01',
              workerId: 'w-v1-01',
              workTypeId: 'wt-v1-01',
              workDate: '2026-09-02T08:00:00.000Z',
              applicableRatePaisa: '4500',
              workAmount: '1.5',
              earningsPaisa: '6750', // 1.5 * 4500 = 6750
              earningsSource: 'calculated',
              attendanceType: 'fullDay',
              status: 'active',
              createdAt: '2026-09-02T09:00:00.000Z',
              createdBy: 'user-v1',
              syncStatus: 'synced',
              clientId: 'cwe-v1-01',
            ),
          ],
          paymentEntries: [
            const PaymentEntryBackup(
              id: 'pe-v1-01',
              householdId: 'hh-v1-01',
              workerId: 'w-v1-01',
              paymentDate: '2026-09-05T10:00:00.000Z',
              amountPaisa: '5000',
              paymentType: 'payment',
              status: 'active',
              createdAt: '2026-09-05T10:00:00.000Z',
              createdBy: 'user-v1',
              syncStatus: 'synced',
              clientId: 'cpe-v1-01',
            ),
          ],
          auditEvents: [
            const AuditEventBackup(
              id: 'ae-v1-01',
              householdId: 'hh-v1-01',
              entityType: 'Worker',
              entityId: 'w-v1-01',
              action: 'create',
              performedBy: 'user-v1',
              timestamp: '2026-09-01T08:30:00.000Z',
              syncStatus: 'synced',
            ),
          ],
        );

        final checksum = serializer.computePayloadChecksum(v1Records);
        final v1Payload = BackupPayload(
          formatVersion: 1,
          schemaVersion: 1,
          exportedAt: '2026-09-10T12:00:00.000Z',
          householdId: 'hh-v1-01',
          checksum: checksum,
          records: v1Records,
        );

        final jsonBytes = serializer.toJsonBytes(v1Payload);

        // Verify parseAndValidate accepts this v1 backup
        final validatedPayload = serializer.parseAndValidate(
          jsonBytes,
          dbSchemaVersion: 2,
        );
        expect(validatedPayload.schemaVersion, equals(1));
        expect(serializer.verifyChecksum(validatedPayload), isTrue);

        // Import into fresh empty Schema v2 database
        final freshV2Db = AppDatabase.inMemory();
        addTearDown(freshV2Db.close);

        final summary = await serializer.importPayload(
          freshV2Db,
          validatedPayload,
          performedBy: 'user-test',
        );

        expect(summary.insertedCount, equals(7));
        expect(summary.skippedDuplicateCount, equals(0));

        // Verify WorkerRateOverride.householdId was correctly resolved from parent worker
        final importedOverrides = await freshV2Db
            .select(freshV2Db.workerRateOverrides)
            .get();
        expect(importedOverrides, hasLength(1));
        expect(importedOverrides.first.householdId, equals('hh-v1-01'));
        expect(importedOverrides.first.ratePaisa, equals(4500));

        // Verify balance:
        // Opening: 25000 paisa
        // Earnings: 6750 paisa
        // Payments: 5000 paisa
        // Net balance: 25000 + 6750 - 5000 = 26750 paisa (Rs 267.50)
        final paymentDao = PaymentEntryDao(freshV2Db);
        final workEntryDao = WorkEntryDao(freshV2Db);
        final activeWork = await workEntryDao.getActiveWorkEntriesForWorker(
          'w-v1-01',
        );
        final totalEarningsPaisa = activeWork.fold<int>(
          0,
          (sum, e) => sum + e.earnings.inPaisa,
        );
        final activePayments = await paymentDao
            .getActivePaymentEntriesForWorker('w-v1-01');
        final totalPaymentsPaisa = activePayments.fold<int>(
          0,
          (sum, e) => sum + e.amount.inPaisa,
        );
        final worker = await (freshV2Db.select(
          freshV2Db.workers,
        )..where((w) => w.id.equals('w-v1-01'))).getSingle();

        final netBalancePaisa =
            worker.openingBalancePaisa +
            totalEarningsPaisa -
            totalPaymentsPaisa;
        expect(netBalancePaisa, equals(26750));
      },
    );
  });
}
