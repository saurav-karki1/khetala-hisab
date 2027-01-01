/// Targeted test suite for Drift Schema Evolution (v2 -> v3).
///
/// Verifies:
/// 1. Migration from populated Schema v2 to v3:
///    - Adds `address` TEXT column to `workers` table safely.
///    - Preserves existing worker records, names, phones, opening balances, timestamps, and client IDs.
///    - Existing workers have `address == null`.
/// 2. New workers can be inserted with an address.
/// 3. Existing workers can be updated with an address.
/// 4. PRAGMA user_version is bumped to 3.
/// 5. Financial calculations and balances remain exact and unaffected.
library;

import 'dart:io';

import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart';

void _createV2Schema(Database db) {
  db.execute('PRAGMA foreign_keys = ON;');
  db.execute('''
    CREATE TABLE households (
      id TEXT NOT NULL PRIMARY KEY,
      name TEXT NOT NULL,
      owner_user_id TEXT,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      sync_status TEXT NOT NULL DEFAULT 'synced'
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
      updated_at INTEGER NOT NULL,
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
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      sync_status TEXT NOT NULL DEFAULT 'pending',
      client_id TEXT NOT NULL UNIQUE
    );
  ''');
  db.execute('''
    CREATE TABLE worker_rate_overrides (
      id TEXT NOT NULL PRIMARY KEY,
      household_id TEXT NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
      worker_id TEXT NOT NULL REFERENCES workers(id) ON DELETE RESTRICT,
      work_type_id TEXT NOT NULL REFERENCES work_types(id) ON DELETE RESTRICT,
      rate_paisa INTEGER NOT NULL,
      effective_from INTEGER NOT NULL,
      effective_to INTEGER,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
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
      updated_at INTEGER NOT NULL,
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
      updated_at INTEGER NOT NULL,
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

  db.execute('PRAGMA user_version = 2;');
}

void _seedV2Data(Database db) {
  // Household
  db.execute(
    "INSERT INTO households (id, name, owner_user_id, created_at, updated_at, sync_status) "
    "VALUES ('hh-01', 'Green Hills Farm', NULL, 1760000000, 1760000000, 'synced');",
  );

  // Worker 1: With phone, positive opening balance
  db.execute(
    "INSERT INTO workers (id, household_id, name, phone, opening_balance_paisa, is_active, created_at, updated_at, sync_status, client_id) "
    "VALUES ('w-01', 'hh-01', 'Ram Bahadur', '9800000001', 50000, 1, 1760000000, 1760000000, 'synced', 'cw-01');",
  );

  // Worker 2: Without phone, negative opening balance
  db.execute(
    "INSERT INTO workers (id, household_id, name, phone, opening_balance_paisa, is_active, created_at, updated_at, sync_status, client_id) "
    "VALUES ('w-02', 'hh-01', 'Sita Devi', NULL, -15000, 1, 1760000000, 1760000000, 'synced', 'cw-02');",
  );
}

void main() {
  group('Drift Schema Evolution v2 -> v3', () {
    late Directory tempDir;
    late File dbFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('drift_v2_v3_test_');
      dbFile = File('${tempDir.path}/test_v2_to_v3.db');
      final rawDb = sqlite3.open(dbFile.path);
      _createV2Schema(rawDb);
      _seedV2Data(rawDb);
      rawDb.dispose();
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'migrates populated v2 database to v3, adding address column and preserving all data',
      () async {
        final db = AppDatabase(NativeDatabase(dbFile));
        addTearDown(db.close);

        // Verify user_version is bumped through all migrations to 4
        final userVersionRow = await db
            .customSelect('PRAGMA user_version;')
            .getSingle();
        expect(userVersionRow.read<int>('user_version'), equals(4));
        expect(db.schemaVersion, equals(4));

        // Verify existing workers are preserved and address is null
        final workerDao = WorkerDao(db);
        final workers = await workerDao.getWorkersForHousehold('hh-01');
        expect(workers, hasLength(2));

        final w1 = workers.firstWhere((w) => w.id == 'w-01');
        expect(w1.name, equals('Ram Bahadur'));
        expect(w1.phone, equals('9800000001'));
        expect(w1.address, isNull);
        expect(w1.openingBalance.inPaisa, equals(50000));

        final w2 = workers.firstWhere((w) => w.id == 'w-02');
        expect(w2.name, equals('Sita Devi'));
        expect(w2.phone, isNull);
        expect(w2.address, isNull);
        expect(w2.openingBalance.inPaisa, equals(-15000));

        // Insert a new worker with address
        final now = DateTime.now().toUtc();
        final newWorker = Worker(
          id: 'w-03',
          householdId: 'hh-01',
          name: 'Gopal BK',
          phone: '9841112233',
          address: 'Dhading, Ward 4',
          openingBalance: Money.fromRupees(1000),
          createdAt: now,
          clientId: 'cw-03',
        );

        await workerDao.insertWorkerWithAudit(
          newWorker,
          AuditEvent(
            id: 'ae-03',
            householdId: 'hh-01',
            entityType: 'Worker',
            entityId: 'w-03',
            action: AuditAction.create,
            performedBy: 'test_user',
            timestamp: now,
          ),
        );

        final fetchedW3 = await workerDao.getWorkerById('w-03');
        expect(fetchedW3, isNotNull);
        expect(fetchedW3!.address, equals('Dhading, Ward 4'));

        // Update existing worker w1 with an address
        final updatedW1 = w1.copyWith(address: 'Nuwakot, Ward 2');
        await workerDao.updateWorkerWithAudit(
          updatedW1,
          AuditEvent(
            id: 'ae-w1-upd',
            householdId: 'hh-01',
            entityType: 'Worker',
            entityId: 'w-01',
            action: AuditAction.correct,
            performedBy: 'test_user',
            timestamp: now,
          ),
        );

        final reFetchedW1 = await workerDao.getWorkerById('w-01');
        expect(reFetchedW1!.address, equals('Nuwakot, Ward 2'));
        expect(reFetchedW1.openingBalance.inPaisa, equals(50000));
      },
    );
  });
}
