/// Tests for Riverpod provider wiring: database lifecycle, DAO providers,
/// repository provider, stream providers, and one-shot future providers.
///
/// All tests use [AppDatabase.inMemory()] via provider overrides — no real
/// file I/O or platform-specific code is exercised here.
library;

import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/audit_event_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/rate_override_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_type_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/repositories/worker_ledger_repository.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

// ---------------------------------------------------------------------------
// Shared test fixture helpers
// ---------------------------------------------------------------------------

/// Override [appDatabaseProvider] with an in-memory DB for every test.
ProviderContainer makeContainer(AppDatabase db) {
  return ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWith((ref) async {
        ref.onDispose(db.close);
        return db;
      }),
    ],
  );
}

const _householdId = 'test-household-1';
const _userId = 'test-user-1';

Future<void> _seedHousehold(AppDatabase db) async {
  final dao = HouseholdDao(db);
  await dao.createHousehold(
    Household(
      id: _householdId,
      name: 'Test Farm',
      createdAt: DateTime(2026, 1, 1, 0, 0, 0, 0, 0),
    ),
  );
}

Worker _makeWorker(String id, {String clientId = 'cw-1'}) => Worker(
  id: id,
  householdId: _householdId,
  name: 'Ram Bahadur',
  createdAt: DateTime(2026, 1, 2),
  clientId: clientId,
);

WorkType _makeWorkType(String id, {String clientId = 'cwt-1'}) => WorkType(
  id: id,
  householdId: _householdId,
  nameEn: 'Ploughing',
  nameNe: 'जोताई',
  defaultRate: Money.fromPaisa(80000),
  unitLabelEn: 'day',
  unitLabelNe: 'दिन',
  clientId: clientId,
);

WorkEntry _makeWorkEntry(
  String id,
  String workerId,
  String workTypeId, {
  String clientId = 'cwe-1',
}) => WorkEntry(
  id: id,
  householdId: _householdId,
  workerId: workerId,
  workTypeId: workTypeId,
  workDate: DateTime(2026, 10, 1),
  applicableRate: Money.fromPaisa(80000),
  workAmount: DecimalQuantity.parse('1', mustBePositive: true),
  earnings: Money.fromPaisa(80000),
  earningsSource: EarningsSource.calculated,
  attendanceType: AttendanceType.fullDay,
  createdAt: DateTime(2026, 10, 1, 8),
  createdBy: _userId,
  clientId: clientId,
);

PaymentEntry _makePayment(
  String id,
  String workerId, {
  String clientId = 'cp-1',
}) => PaymentEntry(
  id: id,
  householdId: _householdId,
  workerId: workerId,
  paymentDate: DateTime(2026, 10, 5),
  amount: Money.fromPaisa(50000),
  paymentType: PaymentType.payment,
  createdAt: DateTime(2026, 10, 5, 10),
  createdBy: _userId,
  clientId: clientId,
);

AuditEvent _makeAudit(String id, String entityId) => AuditEvent(
  id: id,
  householdId: _householdId,
  entityType: 'Worker',
  entityId: entityId,
  action: AuditAction.create,
  performedBy: _userId,
  timestamp: DateTime(2026, 10, 1),
);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('appDatabaseProvider — database lifecycle', () {
    test('resolves to an AppDatabase instance', () async {
      final db = AppDatabase.inMemory();
      final container = makeContainer(db);
      addTearDown(container.dispose);

      final result = await container.read(appDatabaseProvider.future);
      expect(result, isA<AppDatabase>());
    });

    test('onDispose closes the database without error', () async {
      final db = AppDatabase.inMemory();
      final container = makeContainer(db);

      await container.read(appDatabaseProvider.future);
      expect(() => container.dispose(), returnsNormally);
    });

    test('two reads of the same container return the same instance', () async {
      final db = AppDatabase.inMemory();
      final container = makeContainer(db);
      addTearDown(container.dispose);

      final a = await container.read(appDatabaseProvider.future);
      final b = await container.read(appDatabaseProvider.future);
      expect(
        identical(a, b),
        isTrue,
        reason: 'appDatabaseProvider must be a singleton within a container',
      );
    });
  });

  group('DAO providers — construction and typing', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      db = AppDatabase.inMemory();
      container = makeContainer(db);
      await container.read(appDatabaseProvider.future);
    });

    tearDown(() => container.dispose());

    test('householdDaoProvider returns HouseholdDao', () {
      expect(container.read(householdDaoProvider), isA<HouseholdDao>());
    });

    test('workerDaoProvider returns WorkerDao', () {
      expect(container.read(workerDaoProvider), isA<WorkerDao>());
    });

    test('workTypeDaoProvider returns WorkTypeDao', () {
      expect(container.read(workTypeDaoProvider), isA<WorkTypeDao>());
    });

    test('rateOverrideDaoProvider returns RateOverrideDao', () {
      expect(container.read(rateOverrideDaoProvider), isA<RateOverrideDao>());
    });

    test('workEntryDaoProvider returns WorkEntryDao', () {
      expect(container.read(workEntryDaoProvider), isA<WorkEntryDao>());
    });

    test('paymentEntryDaoProvider returns PaymentEntryDao', () {
      expect(container.read(paymentEntryDaoProvider), isA<PaymentEntryDao>());
    });

    test('auditEventDaoProvider returns AuditEventDao', () {
      expect(container.read(auditEventDaoProvider), isA<AuditEventDao>());
    });
  });

  group('workerLedgerRepositoryProvider', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      db = AppDatabase.inMemory();
      container = makeContainer(db);
      await container.read(appDatabaseProvider.future);
    });

    tearDown(() => container.dispose());

    test('returns a WorkerLedgerRepository', () {
      expect(
        container.read(workerLedgerRepositoryProvider),
        isA<WorkerLedgerRepository>(),
      );
    });

    test('repository and DAO providers are both non-null', () {
      final repo = container.read(workerLedgerRepositoryProvider);
      final workerDao = container.read(workerDaoProvider);
      expect(repo, isNotNull);
      expect(workerDao, isNotNull);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // Reactive stream providers — tested via the underlying Drift watch()
  // streams, which are the source of truth for these providers.
  // (The provider .stream getter is deprecated in Riverpod 2.6; tests use
  //  the DAO watch() methods directly, which is what the providers delegate to.)
  // ─────────────────────────────────────────────────────────────────────────

  group('workersStreamProvider — reactive stream (via DAO watch)', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      db = AppDatabase.inMemory();
      container = makeContainer(db);
      await container.read(appDatabaseProvider.future);
      await _seedHousehold(db);
    });

    tearDown(() => container.dispose());

    test('emits empty list when no workers exist', () async {
      final dao = container.read(workerDaoProvider);
      final first = await dao.watchWorkersForHousehold(_householdId).first;
      expect(first, isEmpty);
    });

    test('emits updated list after a worker is inserted', () async {
      final dao = container.read(workerDaoProvider);
      final stream = dao.watchWorkersForHousehold(_householdId);

      final worker = _makeWorker('w-1');
      final audit = _makeAudit('a-1', 'w-1');
      await dao.insertWorkerWithAudit(worker, audit);

      final results = await stream
          .where((list) => list.any((w) => w.id == 'w-1'))
          .first
          .timeout(const Duration(seconds: 5));

      expect(results, hasLength(1));
      expect(results.first.name, equals('Ram Bahadur'));
    });
  });

  group('workTypesStreamProvider — reactive stream (via DAO watch)', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      db = AppDatabase.inMemory();
      container = makeContainer(db);
      await container.read(appDatabaseProvider.future);
      await _seedHousehold(db);
    });

    tearDown(() => container.dispose());

    test('emits empty list when no work types exist', () async {
      final dao = container.read(workTypeDaoProvider);
      final first = await dao.watchWorkTypesForHousehold(_householdId).first;
      expect(first, isEmpty);
    });

    test('emits updated list after a work type is inserted', () async {
      final dao = container.read(workTypeDaoProvider);
      final stream = dao.watchWorkTypesForHousehold(_householdId);

      final workType = _makeWorkType('wt-1');
      final audit = _makeAudit('a-1', 'wt-1');
      await dao.insertWorkTypeWithAudit(workType, audit);

      final results = await stream
          .where((list) => list.any((wt) => wt.id == 'wt-1'))
          .first
          .timeout(const Duration(seconds: 5));

      expect(results, hasLength(1));
      expect(results.first.nameEn, equals('Ploughing'));
    });
  });

  group('workEntriesStreamProvider — reactive stream (via DAO watch)', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      db = AppDatabase.inMemory();
      container = makeContainer(db);
      await container.read(appDatabaseProvider.future);
      await _seedHousehold(db);
    });

    tearDown(() => container.dispose());

    test('emits work entries for specific worker after insertion', () async {
      final workerDao = container.read(workerDaoProvider);
      final workTypeDao = container.read(workTypeDaoProvider);
      final workEntryDao = container.read(workEntryDaoProvider);

      await workerDao.insertWorkerWithAudit(
        _makeWorker('w-1'),
        _makeAudit('a-1', 'w-1'),
      );
      await workTypeDao.insertWorkTypeWithAudit(
        _makeWorkType('wt-1'),
        _makeAudit('a-2', 'wt-1'),
      );

      final stream = workEntryDao.watchWorkEntriesForWorker('w-1');

      final entry = _makeWorkEntry('we-1', 'w-1', 'wt-1');
      await workEntryDao.insertWorkEntryWithAudit(
        entry,
        _makeAudit('a-3', 'we-1'),
      );

      final results = await stream
          .where((list) => list.any((e) => e.id == 'we-1'))
          .first
          .timeout(const Duration(seconds: 5));

      expect(results, hasLength(1));
      expect(results.first.earningsPaisa, equals(80000));
    });
  });

  group('paymentEntriesStreamProvider — reactive stream (via DAO watch)', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      db = AppDatabase.inMemory();
      container = makeContainer(db);
      await container.read(appDatabaseProvider.future);
      await _seedHousehold(db);
    });

    tearDown(() => container.dispose());

    test('emits payment entries for a worker after insertion', () async {
      final workerDao = container.read(workerDaoProvider);
      final paymentDao = container.read(paymentEntryDaoProvider);

      await workerDao.insertWorkerWithAudit(
        _makeWorker('w-1'),
        _makeAudit('a-1', 'w-1'),
      );

      final stream = paymentDao.watchPaymentEntriesForWorker('w-1');
      final payment = _makePayment('p-1', 'w-1');
      await paymentDao.insertPaymentEntryWithAudit(
        payment,
        _makeAudit('a-2', 'p-1'),
      );

      final results = await stream
          .where((list) => list.any((p) => p.id == 'p-1'))
          .first
          .timeout(const Duration(seconds: 5));

      expect(results, hasLength(1));
      expect(results.first.amount.inPaisa, equals(50000));
    });
  });

  group('workerBalanceProvider — one-shot future', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      db = AppDatabase.inMemory();
      container = makeContainer(db);
      await container.read(appDatabaseProvider.future);
      await _seedHousehold(db);
    });

    tearDown(() => container.dispose());

    test('computes correct balance via repository use case', () async {
      final workerDao = container.read(workerDaoProvider);
      final workTypeDao = container.read(workTypeDaoProvider);
      final workEntryDao = container.read(workEntryDaoProvider);
      final paymentDao = container.read(paymentEntryDaoProvider);

      await workerDao.insertWorkerWithAudit(
        _makeWorker('w-1'),
        _makeAudit('a-1', 'w-1'),
      );
      await workTypeDao.insertWorkTypeWithAudit(
        _makeWorkType('wt-1'),
        _makeAudit('a-2', 'wt-1'),
      );
      await workEntryDao.insertWorkEntryWithAudit(
        _makeWorkEntry('we-1', 'w-1', 'wt-1'),
        _makeAudit('a-3', 'we-1'),
      );
      await paymentDao.insertPaymentEntryWithAudit(
        _makePayment('p-1', 'w-1'),
        _makeAudit('a-4', 'p-1'),
      );

      // earnings = 80000 paisa, payment = 50000 paisa → net = 30000 paisa
      final balance = await container.read(workerBalanceProvider('w-1').future);
      expect(balance.netBalance.inPaisa, equals(30000));
      expect(balance.isOwedToWorker, isTrue);
    });
  });

  group('workerTransactionHistoryProvider', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      db = AppDatabase.inMemory();
      container = makeContainer(db);
      await container.read(appDatabaseProvider.future);
      await _seedHousehold(db);
    });

    tearDown(() => container.dispose());

    test('returns combined chronological history', () async {
      final workerDao = container.read(workerDaoProvider);
      final workTypeDao = container.read(workTypeDaoProvider);
      final workEntryDao = container.read(workEntryDaoProvider);
      final paymentDao = container.read(paymentEntryDaoProvider);

      await workerDao.insertWorkerWithAudit(
        _makeWorker('w-1'),
        _makeAudit('a-1', 'w-1'),
      );
      await workTypeDao.insertWorkTypeWithAudit(
        _makeWorkType('wt-1'),
        _makeAudit('a-2', 'wt-1'),
      );
      await workEntryDao.insertWorkEntryWithAudit(
        _makeWorkEntry('we-1', 'w-1', 'wt-1'),
        _makeAudit('a-3', 'we-1'),
      );
      await paymentDao.insertPaymentEntryWithAudit(
        _makePayment('p-1', 'w-1'),
        _makeAudit('a-4', 'p-1'),
      );

      final history = await container.read(
        workerTransactionHistoryProvider('w-1').future,
      );

      expect(history, hasLength(2));
      expect(history.whereType<WorkLedgerItem>(), hasLength(1));
      expect(history.whereType<PaymentLedgerItem>(), hasLength(1));
    });
  });

  group('entityAuditHistoryProvider', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      db = AppDatabase.inMemory();
      container = makeContainer(db);
      await container.read(appDatabaseProvider.future);
      await _seedHousehold(db);
    });

    tearDown(() => container.dispose());

    test('returns audit events for a specific entity', () async {
      final workerDao = container.read(workerDaoProvider);
      final audit = _makeAudit('a-1', 'w-1');
      await workerDao.insertWorkerWithAudit(_makeWorker('w-1'), audit);

      final events = await container.read(
        entityAuditHistoryProvider('w-1').future,
      );
      expect(events, hasLength(1));
      expect(events.first.action, equals(AuditAction.create));
    });
  });

  group('Provider isolation — multiple containers are independent', () {
    test('two containers do not share database state', () async {
      final db1 = AppDatabase.inMemory();
      final db2 = AppDatabase.inMemory();
      final c1 = makeContainer(db1);
      final c2 = makeContainer(db2);

      await c1.read(appDatabaseProvider.future);
      await c2.read(appDatabaseProvider.future);

      await HouseholdDao(db1).createHousehold(
        Household(
          id: 'h-isolation-1',
          name: 'Farm A',
          createdAt: DateTime(2026),
        ),
      );

      final householdsInDb2 = await HouseholdDao(db2).getAllHouseholds();
      expect(
        householdsInDb2,
        isEmpty,
        reason: 'db2 must not contain data from db1',
      );

      c1.dispose();
      c2.dispose();
    });
  });

  group('WorkEntryStatus transitions reflected via providers', () {
    late AppDatabase db;
    late ProviderContainer container;

    setUp(() async {
      db = AppDatabase.inMemory();
      container = makeContainer(db);
      await container.read(appDatabaseProvider.future);
      await _seedHousehold(db);
    });

    tearDown(() => container.dispose());

    test('voided entry is excluded from balance', () async {
      final workerDao = container.read(workerDaoProvider);
      final workTypeDao = container.read(workTypeDaoProvider);
      final workEntryDao = container.read(workEntryDaoProvider);

      await workerDao.insertWorkerWithAudit(
        _makeWorker('w-1'),
        _makeAudit('a-1', 'w-1'),
      );
      await workTypeDao.insertWorkTypeWithAudit(
        _makeWorkType('wt-1'),
        _makeAudit('a-2', 'wt-1'),
      );
      await workEntryDao.insertWorkEntryWithAudit(
        _makeWorkEntry('we-1', 'w-1', 'wt-1'),
        _makeAudit('a-3', 'we-1'),
      );

      final entry = (await workEntryDao.getWorkEntryById('we-1'))!;
      final voided = entry.voidWithReason('Entry was a mistake');
      final voidAudit = AuditEvent(
        id: 'a-void',
        householdId: _householdId,
        entityType: 'WorkEntry',
        entityId: 'we-1',
        action: AuditAction.voidAction,
        performedBy: _userId,
        timestamp: DateTime(2026, 10, 2),
        beforeSnapshot: '{}',
      );
      await workEntryDao.voidWorkEntryWithAudit(voided, voidAudit);

      final balance = await container.read(workerBalanceProvider('w-1').future);
      expect(balance.netBalance.inPaisa, equals(0));
      expect(balance.voidedWorkEntriesCount, equals(1));
    });
  });
}
