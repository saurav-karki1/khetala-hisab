import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/audit_event_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/rate_override_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_type_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_rate_override.dart';

void main() {
  late AppDatabase db;
  late HouseholdDao householdDao;
  late WorkerDao workerDao;
  late WorkTypeDao workTypeDao;
  late RateOverrideDao rateOverrideDao;
  late WorkEntryDao workEntryDao;
  late PaymentEntryDao paymentEntryDao;
  late AuditEventDao auditEventDao;

  setUp(() {
    db = AppDatabase.inMemory();
    householdDao = HouseholdDao(db);
    workerDao = WorkerDao(db);
    workTypeDao = WorkTypeDao(db);
    rateOverrideDao = RateOverrideDao(db);
    workEntryDao = WorkEntryDao(db);
    paymentEntryDao = PaymentEntryDao(db);
    auditEventDao = AuditEventDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  AuditEvent makeAudit({
    required String id,
    required String householdId,
    required String entityType,
    required String entityId,
    AuditAction action = AuditAction.create,
  }) {
    return AuditEvent(
      id: id,
      householdId: householdId,
      entityType: entityType,
      entityId: entityId,
      action: action,
      performedBy: 'user_1',
      timestamp: DateTime.utc(2026, 4, 1),
    );
  }

  group('Database Initialization & Foreign Key Enforcement', () {
    test(
      'PRAGMA foreign_keys prevents inserting worker with non-existent household',
      () async {
        final invalidWorker = Worker(
          id: 'w_orphan',
          householdId: 'household_non_existent',
          name: 'Ram Bahadur',
          createdAt: DateTime.utc(2026, 4, 1),
          clientId: 'client_w_orphan',
        );
        final audit = makeAudit(
          id: 'aud_orphan',
          householdId: 'household_non_existent',
          entityType: 'Worker',
          entityId: invalidWorker.id,
        );

        expect(
          () => workerDao.insertWorkerWithAudit(invalidWorker, audit),
          throwsA(
            isA<SqliteException>().having(
              (e) => e.message,
              'message',
              contains('FOREIGN KEY constraint failed'),
            ),
          ),
        );
      },
    );

    test('Deleting household with active workers is RESTRICTED', () async {
      final household = Household(
        id: 'h1',
        name: 'Ilam Tea Farm',
        createdAt: DateTime.utc(2026, 4, 1),
      );
      await householdDao.createHousehold(household);

      final worker = Worker(
        id: 'w1',
        householdId: household.id,
        name: 'Sita Sharma',
        createdAt: DateTime.utc(2026, 4, 1),
        clientId: 'client_w1',
      );
      final audit = makeAudit(
        id: 'aud_w1',
        householdId: household.id,
        entityType: 'Worker',
        entityId: worker.id,
      );
      await workerDao.insertWorkerWithAudit(worker, audit);

      // Attempting to delete the parent household should fail because children exist
      expect(
        () => (db.delete(
          db.households,
        )..where((tbl) => tbl.id.equals(household.id))).go(),
        throwsA(
          isA<SqliteException>().having(
            (e) => e.message,
            'message',
            contains('FOREIGN KEY constraint failed'),
          ),
        ),
      );
    });

    test('Deleting worker with active work entries is RESTRICTED', () async {
      final household = Household(
        id: 'h1',
        name: 'Ilam Farm',
        createdAt: DateTime.utc(2026, 4, 1),
      );
      await householdDao.createHousehold(household);

      final worker = Worker(
        id: 'w1',
        householdId: household.id,
        name: 'Hari Thapa',
        createdAt: DateTime.utc(2026, 4, 1),
        clientId: 'client_w1',
      );
      await workerDao.insertWorkerWithAudit(
        worker,
        makeAudit(
          id: 'aud_w1',
          householdId: household.id,
          entityType: 'Worker',
          entityId: worker.id,
        ),
      );

      final workType = WorkType(
        id: 'wt1',
        householdId: household.id,
        nameEn: 'Tea Picking',
        nameNe: 'चिया टिप्ने',
        defaultRate: const Money.fromPaisa(35),
        unitLabelEn: 'kg',
        unitLabelNe: 'किलो',
        clientId: 'client_wt1',
      );
      await workTypeDao.insertWorkTypeWithAudit(
        workType,
        makeAudit(
          id: 'aud_wt1',
          householdId: household.id,
          entityType: 'WorkType',
          entityId: workType.id,
        ),
      );

      final workEntry = WorkEntry(
        id: 'we1',
        householdId: household.id,
        workerId: worker.id,
        workTypeId: workType.id,
        workDate: DateTime.utc(2026, 4, 1),
        applicableRate: const Money.fromPaisa(35),
        workAmount: DecimalQuantity.parse('10.0'),
        earnings: const Money.fromPaisa(350),
        earningsSource: EarningsSource.calculated,
        attendanceType: AttendanceType.manual,
        createdAt: DateTime.utc(2026, 4, 1),
        createdBy: 'user_1',
        clientId: 'client_we1',
      );
      await workEntryDao.insertWorkEntryWithAudit(
        workEntry,
        makeAudit(
          id: 'aud_we1',
          householdId: household.id,
          entityType: 'WorkEntry',
          entityId: workEntry.id,
        ),
      );

      // Attempting to delete worker must fail to protect financial history
      expect(
        () => (db.delete(
          db.workers,
        )..where((tbl) => tbl.id.equals(worker.id))).go(),
        throwsA(
          isA<SqliteException>().having(
            (e) => e.message,
            'message',
            contains('FOREIGN KEY constraint failed'),
          ),
        ),
      );
    });

    test(
      'Uniqueness constraint on {householdId, clientId} prevents duplicate sync entries',
      () async {
        final household = Household(
          id: 'h1',
          name: 'Ilam Farm',
          createdAt: DateTime.utc(2026, 4, 1),
        );
        await householdDao.createHousehold(household);

        final worker1 = Worker(
          id: 'w1',
          householdId: household.id,
          name: 'Gita Magar',
          createdAt: DateTime.utc(2026, 4, 1),
          clientId: 'same_client_uuid',
        );
        await workerDao.insertWorkerWithAudit(
          worker1,
          makeAudit(
            id: 'aud_1',
            householdId: household.id,
            entityType: 'Worker',
            entityId: worker1.id,
          ),
        );

        final duplicateWorker = Worker(
          id: 'w2',
          householdId: household.id,
          name: 'Gita Magar Duplicate',
          createdAt: DateTime.utc(2026, 4, 1),
          clientId: 'same_client_uuid', // Duplicate clientId in same household!
        );

        expect(
          () => workerDao.insertWorkerWithAudit(
            duplicateWorker,
            makeAudit(
              id: 'aud_2',
              householdId: household.id,
              entityType: 'Worker',
              entityId: duplicateWorker.id,
            ),
          ),
          throwsA(
            isA<SqliteException>().having(
              (e) => e.message,
              'message',
              contains('UNIQUE constraint failed'),
            ),
          ),
        );
      },
    );
  });

  group('Entity CRUD Operations', () {
    test(
      'Households, Workers, WorkTypes, Overrides, WorkEntries, Payments and AuditEvents persist correctly',
      () async {
        final household = Household(
          id: 'h1',
          name: 'Sunita Tea Estate',
          ownerUserId: 'user_owner_1',
          createdAt: DateTime.utc(2026, 4, 1),
        );
        await householdDao.createHousehold(household);
        final fetchedHousehold = await householdDao.getHouseholdById('h1');
        expect(fetchedHousehold, isNotNull);
        expect(fetchedHousehold!.name, 'Sunita Tea Estate');

        // Worker CRUD
        final worker = Worker(
          id: 'w1',
          householdId: 'h1',
          name: 'Manish Gurung',
          phone: '9801234567',
          openingBalance: Money.fromRupees(1200),
          createdAt: DateTime.utc(2026, 4, 1),
          syncStatus: SyncStatus.synced,
          clientId: 'client_w1',
        );
        await workerDao.insertWorkerWithAudit(
          worker,
          makeAudit(
            id: 'aud_w1',
            householdId: 'h1',
            entityType: 'Worker',
            entityId: 'w1',
          ),
        );
        final fetchedWorker = await workerDao.getWorkerById('w1');
        expect(fetchedWorker, isNotNull);
        expect(fetchedWorker!.name, 'Manish Gurung');
        expect(fetchedWorker.openingBalance.inRupees, 1200);

        // WorkType CRUD
        final workType = WorkType(
          id: 'wt1',
          householdId: 'h1',
          nameEn: 'Ploughing',
          nameNe: 'जोत्ने',
          defaultRate: Money.fromRupees(800),
          unitLabelEn: 'day',
          unitLabelNe: 'दिन',
          clientId: 'client_wt1',
        );
        await workTypeDao.insertWorkTypeWithAudit(
          workType,
          makeAudit(
            id: 'aud_wt1',
            householdId: 'h1',
            entityType: 'WorkType',
            entityId: 'wt1',
          ),
        );
        final fetchedWorkType = await workTypeDao.getWorkTypeById('wt1');
        expect(fetchedWorkType, isNotNull);
        expect(fetchedWorkType!.nameNe, 'जोत्ने');
        expect(fetchedWorkType.defaultRate.inRupees, 800);

        // Rate Override CRUD
        final override = WorkerRateOverride(
          id: 'ro1',
          workerId: 'w1',
          workTypeId: 'wt1',
          rate: Money.fromRupees(850),
          effectiveFrom: DateTime.utc(2026, 4, 1),
          clientId: 'client_ro1',
        );
        await rateOverrideDao.insertOverrideWithAudit(
          override,
          makeAudit(
            id: 'aud_ro1',
            householdId: 'h1',
            entityType: 'WorkerRateOverride',
            entityId: 'ro1',
          ),
        );
        final overrides = await rateOverrideDao.getOverridesForWorker('w1');
        expect(overrides.length, 1);
        expect(overrides.first.rate.inRupees, 850);

        // WorkEntry CRUD
        final workEntry = WorkEntry(
          id: 'we1',
          householdId: 'h1',
          workerId: 'w1',
          workTypeId: 'wt1',
          workDate: DateTime.utc(2026, 4, 2),
          applicableRate: Money.fromRupees(850),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(850),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: DateTime.utc(2026, 4, 2),
          createdBy: 'user_owner_1',
          clientId: 'client_we1',
        );
        await workEntryDao.insertWorkEntryWithAudit(
          workEntry,
          makeAudit(
            id: 'aud_we1',
            householdId: 'h1',
            entityType: 'WorkEntry',
            entityId: 'we1',
          ),
        );
        final fetchedWorkEntry = await workEntryDao.getWorkEntryById('we1');
        expect(fetchedWorkEntry, isNotNull);
        expect(fetchedWorkEntry!.earnings.inRupees, 850);
        expect(fetchedWorkEntry.applicableRate.inRupees, 850);

        // PaymentEntry CRUD
        final payment = PaymentEntry(
          id: 'pe1',
          householdId: 'h1',
          workerId: 'w1',
          paymentDate: DateTime.utc(2026, 4, 3),
          amount: Money.fromRupees(1000),
          paymentType: PaymentType.payment,
          createdAt: DateTime.utc(2026, 4, 3),
          createdBy: 'user_owner_1',
          clientId: 'client_pe1',
        );
        await paymentEntryDao.insertPaymentEntryWithAudit(
          payment,
          makeAudit(
            id: 'aud_pe1',
            householdId: 'h1',
            entityType: 'PaymentEntry',
            entityId: 'pe1',
          ),
        );
        final fetchedPayment = await paymentEntryDao.getPaymentEntryById('pe1');
        expect(fetchedPayment, isNotNull);
        expect(fetchedPayment!.amount.inRupees, 1000);

        // AuditEvents verification
        final audits = await auditEventDao.getAuditEventsForHousehold('h1');
        expect(
          audits.length,
          5,
        ); // 1 worker + 1 workType + 1 override + 1 workEntry + 1 payment
      },
    );
  });
}
