import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/audit_event_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_type_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/repositories/worker_ledger_repository.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';

void main() {
  late AppDatabase db;
  late HouseholdDao householdDao;
  late WorkerDao workerDao;
  late WorkTypeDao workTypeDao;
  late WorkEntryDao workEntryDao;
  late PaymentEntryDao paymentEntryDao;
  late AuditEventDao auditEventDao;
  late WorkerLedgerRepository ledgerRepo;

  setUp(() async {
    db = AppDatabase.inMemory();
    householdDao = HouseholdDao(db);
    workerDao = WorkerDao(db);
    workTypeDao = WorkTypeDao(db);
    workEntryDao = WorkEntryDao(db);
    paymentEntryDao = PaymentEntryDao(db);
    auditEventDao = AuditEventDao(db);
    ledgerRepo = WorkerLedgerRepository(
      workerDao: workerDao,
      workEntryDao: workEntryDao,
      paymentEntryDao: paymentEntryDao,
    );

    // Seed basic household, worker, and work type
    await householdDao.createHousehold(
      Household(
        id: 'h1',
        name: 'Ilam Farm',
        createdAt: DateTime.utc(2026, 4, 1),
      ),
    );

    await workerDao.insertWorkerWithAudit(
      Worker(
        id: 'w1',
        householdId: 'h1',
        name: 'Gopal Rai',
        createdAt: DateTime.utc(2026, 4, 1),
        clientId: 'client_w1',
      ),
      AuditEvent(
        id: 'aud_w1',
        householdId: 'h1',
        entityType: 'Worker',
        entityId: 'w1',
        action: AuditAction.create,
        performedBy: 'user_1',
        timestamp: DateTime.utc(2026, 4, 1),
      ),
    );

    await workTypeDao.insertWorkTypeWithAudit(
      WorkType(
        id: 'wt1',
        householdId: 'h1',
        nameEn: 'Tea Picking',
        nameNe: 'चिया टिप्ने',
        defaultRate: const Money.fromPaisa(35),
        unitLabelEn: 'kg',
        unitLabelNe: 'किलो',
        clientId: 'client_wt1',
      ),
      AuditEvent(
        id: 'aud_wt1',
        householdId: 'h1',
        entityType: 'WorkType',
        entityId: 'wt1',
        action: AuditAction.create,
        performedBy: 'user_1',
        timestamp: DateTime.utc(2026, 4, 1),
      ),
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('Atomic Transactions & Rollback Guarantee', () {
    test(
      'Transaction rolls back both financial record and audit event on failure',
      () async {
        final workEntry = WorkEntry(
          id: 'we_fail',
          householdId: 'h1',
          workerId: 'w1',
          workTypeId: 'wt1',
          workDate: DateTime.utc(2026, 4, 2),
          applicableRate: const Money.fromPaisa(35),
          workAmount: DecimalQuantity.parse('5.0'),
          earnings: const Money.fromPaisa(175),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.manual,
          createdAt: DateTime.utc(2026, 4, 2),
          createdBy: 'user_1',
          clientId: 'client_we_fail',
        );

        // We attempt a multi-step transaction where step 2 deliberately throws
        expect(
          () => db.transaction(() async {
            await workEntryDao.insertWorkEntryWithAudit(
              workEntry,
              AuditEvent(
                id: 'aud_we_fail',
                householdId: 'h1',
                entityType: 'WorkEntry',
                entityId: workEntry.id,
                action: AuditAction.create,
                performedBy: 'user_1',
                timestamp: DateTime.utc(2026, 4, 2),
              ),
            );
            // Deliberate failure triggering rollback
            throw Exception('Simulated network/hardware failure during write');
          }),
          throwsA(isA<Exception>()),
        );

        // Verify that neither the work entry nor the audit event was committed
        final fetchedEntry = await workEntryDao.getWorkEntryById('we_fail');
        expect(fetchedEntry, isNull);

        final audits = await auditEventDao.getAuditEventsForEntity('we_fail');
        expect(audits, isEmpty);
      },
    );
  });

  group('Traceable Audited Voids and Corrections', () {
    test(
      'Voiding a work entry updates status, stores voidReason, and retains original row',
      () async {
        final workEntry = WorkEntry(
          id: 'we1',
          householdId: 'h1',
          workerId: 'w1',
          workTypeId: 'wt1',
          workDate: DateTime.utc(2026, 4, 2),
          applicableRate: Money.fromRupees(500),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(500),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: DateTime.utc(2026, 4, 2),
          createdBy: 'user_1',
          clientId: 'client_we1',
        );

        await workEntryDao.insertWorkEntryWithAudit(
          workEntry,
          AuditEvent(
            id: 'aud_we1_create',
            householdId: 'h1',
            entityType: 'WorkEntry',
            entityId: workEntry.id,
            action: AuditAction.create,
            performedBy: 'user_1',
            timestamp: DateTime.utc(2026, 4, 2),
          ),
        );

        // Void the record
        final voided = workEntry.voidWithReason(
          'Mistaken double entry by family member',
        );
        await workEntryDao.voidWorkEntryWithAudit(
          voided,
          AuditEvent(
            id: 'aud_we1_void',
            householdId: 'h1',
            entityType: 'WorkEntry',
            entityId: workEntry.id,
            action: AuditAction.voidAction,
            performedBy: 'user_1',
            timestamp: DateTime.utc(2026, 4, 3),
            beforeSnapshot: '{"status":"active"}',
            afterSnapshot: '{"status":"voided"}',
          ),
        );

        // The row still exists in SQLite
        final fetched = await workEntryDao.getWorkEntryById('we1');
        expect(fetched, isNotNull);
        expect(fetched!.isVoided, isTrue);
        expect(fetched.voidReason, 'Mistaken double entry by family member');

        // Audit history has both CREATE and VOID records
        final auditHistory = await auditEventDao.getAuditEventsForEntity('we1');
        expect(auditHistory.length, 2);
        expect(auditHistory.first.action, AuditAction.create);
        expect(auditHistory.last.action, AuditAction.voidAction);
      },
    );

    test(
      'Correcting a work entry links the replacement record atomically',
      () async {
        final original = WorkEntry(
          id: 'we_orig',
          householdId: 'h1',
          workerId: 'w1',
          workTypeId: 'wt1',
          workDate: DateTime.utc(2026, 4, 2),
          applicableRate: Money.fromRupees(500),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(500),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: DateTime.utc(2026, 4, 2),
          createdBy: 'user_1',
          clientId: 'client_orig',
        );

        await workEntryDao.insertWorkEntryWithAudit(
          original,
          AuditEvent(
            id: 'aud_orig_create',
            householdId: 'h1',
            entityType: 'WorkEntry',
            entityId: original.id,
            action: AuditAction.create,
            performedBy: 'user_1',
            timestamp: DateTime.utc(2026, 4, 2),
          ),
        );

        final replacement = WorkEntry(
          id: 'we_replace',
          householdId: 'h1',
          workerId: 'w1',
          workTypeId: 'wt1',
          workDate: DateTime.utc(2026, 4, 2),
          applicableRate: Money.fromRupees(500),
          workAmount: DecimalQuantity.parse('1.5'),
          earnings: Money.fromRupees(750),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: DateTime.utc(2026, 4, 3),
          createdBy: 'user_1',
          clientId: 'client_replace',
        );

        final correctedOriginal = original.markCorrected(replacement.id);

        await workEntryDao.correctWorkEntryWithAudit(
          correctedOriginal: correctedOriginal,
          replacement: replacement,
          audit: AuditEvent(
            id: 'aud_correct_action',
            householdId: 'h1',
            entityType: 'WorkEntry',
            entityId: original.id,
            action: AuditAction.correct,
            performedBy: 'user_1',
            timestamp: DateTime.utc(2026, 4, 3),
            afterSnapshot: '{"correctedById":"${replacement.id}"}',
          ),
        );

        // Verify both entries exist in database and are linked
        final fetchedOriginal = await workEntryDao.getWorkEntryById('we_orig');
        expect(fetchedOriginal!.isCorrected, isTrue);
        expect(fetchedOriginal.correctedById, 'we_replace');

        final fetchedReplacement = await workEntryDao.getWorkEntryById(
          'we_replace',
        );
        expect(fetchedReplacement!.isActive, isTrue);
        expect(fetchedReplacement.earnings.inRupees, 750);
      },
    );
  });

  group('Historical Rate Immutability & Chronological History', () {
    test(
      'Updating WorkType default rate does not modify stored historical rate or earnings',
      () async {
        final workEntry = WorkEntry(
          id: 'we_hist',
          householdId: 'h1',
          workerId: 'w1',
          workTypeId: 'wt1',
          workDate: DateTime.utc(2026, 4, 2),
          applicableRate: const Money.fromPaisa(35),
          workAmount: DecimalQuantity.parse('10.0'),
          earnings: const Money.fromPaisa(350),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.manual,
          createdAt: DateTime.utc(2026, 4, 2),
          createdBy: 'user_1',
          clientId: 'client_hist',
        );

        await workEntryDao.insertWorkEntryWithAudit(
          workEntry,
          AuditEvent(
            id: 'aud_hist_create',
            householdId: 'h1',
            entityType: 'WorkEntry',
            entityId: workEntry.id,
            action: AuditAction.create,
            performedBy: 'user_1',
            timestamp: DateTime.utc(2026, 4, 2),
          ),
        );

        // Later, the work type rate changes to 50 paisa
        final currentWorkType = (await workTypeDao.getWorkTypeById('wt1'))!;
        final updatedWorkType = currentWorkType.copyWith(
          defaultRate: const Money.fromPaisa(50),
        );
        await workTypeDao.updateWorkTypeWithAudit(
          updatedWorkType,
          AuditEvent(
            id: 'aud_wt_rate_change',
            householdId: 'h1',
            entityType: 'WorkType',
            entityId: 'wt1',
            action: AuditAction.create,
            performedBy: 'user_1',
            timestamp: DateTime.utc(2026, 6, 1),
          ),
        );

        // WorkEntry in database must still reflect 35 paisa rate and 350 paisa earnings
        final fetchedEntry = await workEntryDao.getWorkEntryById('we_hist');
        expect(fetchedEntry!.applicableRate.inPaisa, 35);
        expect(fetchedEntry.earnings.inPaisa, 350);
      },
    );

    test(
      'getWorkerTransactionHistory returns combined chronological history',
      () async {
        // April 1: Work entry
        await workEntryDao.insertWorkEntryWithAudit(
          WorkEntry(
            id: 'w_apr1',
            householdId: 'h1',
            workerId: 'w1',
            workTypeId: 'wt1',
            workDate: DateTime.utc(2026, 4, 1),
            applicableRate: Money.fromRupees(600),
            workAmount: DecimalQuantity.parse('1.0'),
            earnings: Money.fromRupees(600),
            earningsSource: EarningsSource.calculated,
            attendanceType: AttendanceType.fullDay,
            createdAt: DateTime.utc(2026, 4, 1),
            createdBy: 'user_1',
            clientId: 'client_apr1',
          ),
          AuditEvent(
            id: 'aud_apr1',
            householdId: 'h1',
            entityType: 'WorkEntry',
            entityId: 'w_apr1',
            action: AuditAction.create,
            performedBy: 'user_1',
            timestamp: DateTime.utc(2026, 4, 1),
          ),
        );

        // April 3: Payment
        await paymentEntryDao.insertPaymentEntryWithAudit(
          PaymentEntry(
            id: 'p_apr3',
            householdId: 'h1',
            workerId: 'w1',
            paymentDate: DateTime.utc(2026, 4, 3),
            amount: Money.fromRupees(500),
            paymentType: PaymentType.payment,
            createdAt: DateTime.utc(2026, 4, 3),
            createdBy: 'user_1',
            clientId: 'client_apr3',
          ),
          AuditEvent(
            id: 'aud_p_apr3',
            householdId: 'h1',
            entityType: 'PaymentEntry',
            entityId: 'p_apr3',
            action: AuditAction.create,
            performedBy: 'user_1',
            timestamp: DateTime.utc(2026, 4, 3),
          ),
        );

        // April 5: Another work entry
        await workEntryDao.insertWorkEntryWithAudit(
          WorkEntry(
            id: 'w_apr5',
            householdId: 'h1',
            workerId: 'w1',
            workTypeId: 'wt1',
            workDate: DateTime.utc(2026, 4, 5),
            applicableRate: Money.fromRupees(650),
            workAmount: DecimalQuantity.parse('1.0'),
            earnings: Money.fromRupees(650),
            earningsSource: EarningsSource.calculated,
            attendanceType: AttendanceType.fullDay,
            createdAt: DateTime.utc(2026, 4, 5),
            createdBy: 'user_1',
            clientId: 'client_apr5',
          ),
          AuditEvent(
            id: 'aud_apr5',
            householdId: 'h1',
            entityType: 'WorkEntry',
            entityId: 'w_apr5',
            action: AuditAction.create,
            performedBy: 'user_1',
            timestamp: DateTime.utc(2026, 4, 5),
          ),
        );

        final history = await ledgerRepo.getWorkerTransactionHistory(
          'w1',
          ascending: true,
        );

        expect(history.length, 3);
        expect(history[0], isA<WorkLedgerItem>());
        expect(history[0].id, 'w_apr1');
        expect(history[1], isA<PaymentLedgerItem>());
        expect(history[1].id, 'p_apr3');
        expect(history[2], isA<WorkLedgerItem>());
        expect(history[2].id, 'w_apr5');
      },
    );
  });
}
