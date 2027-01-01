import 'dart:io';

import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/produce_dao.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery_item.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_merchant.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_settlement.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart';

void _createV3Schema(Database db) {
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
      address TEXT,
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
      updated_at INTEGER NOT NULL,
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
      updated_at INTEGER NOT NULL,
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
  db.execute('''
    CREATE TABLE export_metadata_entries (
      id TEXT NOT NULL PRIMARY KEY,
      household_id TEXT NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
      exported_at INTEGER NOT NULL,
      export_type TEXT NOT NULL,
      record_count INTEGER NOT NULL,
      checksum TEXT NOT NULL,
      file_name TEXT NOT NULL,
      notes TEXT
    );
  ''');
  db.execute('''
    CREATE TABLE sync_metadata_entries (
      id TEXT NOT NULL PRIMARY KEY,
      household_id TEXT NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
      device_id TEXT NOT NULL,
      last_sync_at INTEGER,
      last_sync_status TEXT NOT NULL,
      pending_count INTEGER NOT NULL DEFAULT 0,
      last_error TEXT,
      updated_at INTEGER NOT NULL,
      UNIQUE (household_id, device_id)
    );
  ''');
  db.execute('''
    CREATE TABLE household_users (
      id TEXT NOT NULL PRIMARY KEY,
      household_id TEXT NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
      auth_uid TEXT NOT NULL,
      email TEXT,
      display_name TEXT,
      role TEXT NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      sync_status TEXT NOT NULL,
      UNIQUE (household_id, auth_uid)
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
      sync_status TEXT NOT NULL,
      client_id TEXT NOT NULL,
      UNIQUE (worker_id, client_id)
    );
  ''');

  db.execute('PRAGMA user_version = 3;');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late String dbPath;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('drift_mig_v3_v4_');
    dbPath = '${tempDir.path}/test_v3_to_v4.sqlite';
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('Fresh in-memory AppDatabase is initialized at Schema v4', () async {
    final db = AppDatabase.inMemory();
    expect(db.schemaVersion, equals(4));

    final row = await db.customSelect('PRAGMA user_version;').getSingle();
    expect(row.read<int>('user_version'), equals(4));

    await db.close();
  });

  test('Migration from populated v3 to v4 preserves worker records and creates produce tables', () async {
    // 1. Setup raw v3 database and populate with worker accounting data
    final rawDb = sqlite3.open(dbPath);
    _createV3Schema(rawDb);

    rawDb.execute('''
      INSERT INTO households (id, name, created_at, updated_at, sync_status)
      VALUES ('hh-1', 'Gorkha Farm', 1700000000000, 1700000000000, 'synced');
    ''');

    rawDb.execute('''
      INSERT INTO workers (id, household_id, name, phone, address, opening_balance_paisa, is_active, created_at, updated_at, sync_status, client_id)
      VALUES ('w-1', 'hh-1', 'Ram Bahadur', '9841000000', 'Ilam', 50000, 1, 1700000000000, 1700000000000, 'synced', 'client-w-1');
    ''');

    rawDb.execute('''
      INSERT INTO work_types (id, household_id, name_en, name_ne, default_rate_paisa, unit_label_en, unit_label_ne, is_active, created_at, updated_at, sync_status, client_id)
      VALUES ('wt-1', 'hh-1', 'Tea Picking', 'चिया टिप्ने', 3500, 'kg', 'किलो', 1, 1700000000000, 1700000000000, 'synced', 'client-wt-1');
    ''');

    rawDb.execute('''
      INSERT INTO work_entries (id, household_id, worker_id, work_type_id, work_date, applicable_rate_paisa, work_amount, earnings_paisa, earnings_source, attendance_type, status, created_at, updated_at, created_by, sync_status, client_id)
      VALUES ('we-1', 'hh-1', 'w-1', 'wt-1', 1700050000000, 3500, '10', 35000, 'CALCULATED', 'FULL_DAY', 'active', 1700050000000, 1700050000000, 'user-1', 'synced', 'client-we-1');
    ''');

    rawDb.execute('''
      INSERT INTO payment_entries (id, household_id, worker_id, payment_date, amount_paisa, payment_type, status, created_at, updated_at, created_by, sync_status, client_id)
      VALUES ('pe-1', 'hh-1', 'w-1', 1700060000000, 20000, 'PAYMENT', 'active', 1700060000000, 1700060000000, 'user-1', 'synced', 'client-pe-1');
    ''');

    rawDb.dispose();

    // 2. Open via AppDatabase, triggering onUpgrade from v3 to v4
    final db = AppDatabase(NativeDatabase(File(dbPath)));
    final userVerRow = await db.customSelect('PRAGMA user_version;').getSingle();
    expect(userVerRow.read<int>('user_version'), equals(4));

    // 3. Verify existing worker data is intact
    final workerRows = await db.select(db.workers).get();
    expect(workerRows.length, equals(1));
    expect(workerRows.first.name, equals('Ram Bahadur'));
    expect(workerRows.first.address, equals('Ilam'));
    expect(workerRows.first.openingBalancePaisa, equals(50000));

    final workEntryRows = await db.select(db.workEntries).get();
    expect(workEntryRows.length, equals(1));
    expect(workEntryRows.first.earningsPaisa, equals(35000));

    final paymentRows = await db.select(db.paymentEntries).get();
    expect(paymentRows.length, equals(1));
    expect(paymentRows.first.amountPaisa, equals(20000));

    // 4. Verify produce tables exist and accept operations
    final produceDao = ProduceDao(db);
    final now = DateTime.now().toUtc();

    final merchant = ProduceMerchant(
      id: 'm-1',
      householdId: 'hh-1',
      name: 'Kalimati Traders',
      notes: 'Wholesale buyer',
      createdAt: now,
      clientId: 'c-m-1',
    );
    await produceDao.insertMerchant(merchant);

    final delivery = ProduceDelivery(
      id: 'd-1',
      householdId: 'hh-1',
      merchantId: 'm-1',
      deliveryDate: now,
      createdAt: now,
      clientId: 'c-d-1',
    );
    await produceDao.insertDelivery(delivery);

    final item1 = ProduceDeliveryItem(
      id: 'item-1',
      householdId: 'hh-1',
      deliveryId: 'd-1',
      productName: 'Tomatoes',
      quantity: '25.5',
      unit: 'KG',
      createdAt: now,
      clientId: 'c-i-1',
    );
    await produceDao.insertDeliveryItem(item1);

    final item2 = ProduceDeliveryItem(
      id: 'item-2',
      householdId: 'hh-1',
      deliveryId: 'd-1',
      productName: 'Cabbage',
      quantity: '10',
      unit: 'Bora',
      createdAt: now,
      clientId: 'c-i-2',
    );
    await produceDao.insertDeliveryItem(item2);

    // Unsettled items query
    final unsettled = await produceDao.getUnsettledItemsForMerchant('m-1');
    expect(unsettled.length, equals(2));

    // Create settlement linking item-1 only
    final settlement = ProduceSettlement(
      id: 's-1',
      householdId: 'hh-1',
      merchantId: 'm-1',
      settlementDate: now,
      reconciledPeriodLabel: 'Kartik 2081',
      agreedAmountPaisa: 500000, // NPR 5,000
      createdAt: now,
      clientId: 'c-s-1',
    );
    await produceDao.createSettlementWithItems(
      settlement: settlement,
      deliveryItemIds: ['item-1'],
    );

    // Verify item-1 is now settled, item-2 is still unsettled
    final unsettledAfter = await produceDao.getUnsettledItemsForMerchant('m-1');
    expect(unsettledAfter.length, equals(1));
    expect(unsettledAfter.first.productName, equals('Cabbage'));

    final settledItems = await produceDao.getItemsForSettlement('s-1');
    expect(settledItems.length, equals(1));
    expect(settledItems.first.productName, equals('Tomatoes'));

    await db.close();
  });
}
