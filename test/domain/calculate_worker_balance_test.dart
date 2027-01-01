import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_balance.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/calculate_worker_balance.dart';

void main() {
  const calculateBalance = CalculateWorkerBalance();

  WorkEntry createWorkEntry({
    required String id,
    required String workerId,
    required DateTime date,
    required Money earnings,
    WorkEntryStatus status = WorkEntryStatus.active,
    SyncStatus syncStatus = SyncStatus.synced,
  }) {
    return WorkEntry(
      id: id,
      householdId: 'household_1',
      workerId: workerId,
      workTypeId: 'work_type_tea',
      workDate: date,
      applicableRate: Money.fromRupees(600),
      workAmount: DecimalQuantity.parse('1.0'),
      earnings: earnings,
      earningsSource: EarningsSource.calculated,
      attendanceType: AttendanceType.fullDay,
      status: status,
      createdAt: date,
      createdBy: 'user_1',
      syncStatus: syncStatus,
      clientId: 'client_$id',
    );
  }

  PaymentEntry createPayment({
    required String id,
    required String workerId,
    required DateTime date,
    required Money amount,
    PaymentType type = PaymentType.payment,
    PaymentEntryStatus status = PaymentEntryStatus.active,
    SyncStatus syncStatus = SyncStatus.synced,
  }) {
    return PaymentEntry(
      id: id,
      householdId: 'household_1',
      workerId: workerId,
      paymentDate: date,
      amount: amount,
      paymentType: type,
      status: status,
      createdAt: date,
      createdBy: 'user_1',
      syncStatus: syncStatus,
      clientId: 'client_$id',
    );
  }

  group('CalculateWorkerBalance - Core Balance Invariant Formula', () {
    test('Positive balance: Money owed to worker (earnings > payments)', () {
      final workEntries = [
        createWorkEntry(
          id: 'w1',
          workerId: 'worker_1',
          date: DateTime.utc(2026, 4, 1),
          earnings: Money.fromRupees(600), // 60,000 paisa
        ),
        createWorkEntry(
          id: 'w2',
          workerId: 'worker_1',
          date: DateTime.utc(2026, 4, 2),
          earnings: Money.fromRupees(650), // 65,000 paisa
        ),
      ];

      final payments = [
        createPayment(
          id: 'p1',
          workerId: 'worker_1',
          date: DateTime.utc(2026, 4, 2),
          amount: Money.fromRupees(500), // 50,000 paisa
        ),
      ];

      final balance = calculateBalance.execute(
        workerId: 'worker_1',
        openingBalance: Money.zero,
        workEntries: workEntries,
        paymentEntries: payments,
      );

      // Total earnings = 1,250 rupees; Payments = 500 rupees; Net = 750 rupees
      expect(balance.totalActiveEarnings.inPaisa, 125000);
      expect(balance.totalActivePayments.inPaisa, 50000);
      expect(balance.netBalance.inPaisa, 75000);
      expect(balance.status, BalanceStatus.owedToWorker);
      expect(balance.isOwedToWorker, isTrue);
      expect(balance.owedAmount.inPaisa, 75000);
      expect(balance.statusDescription, 'रू 750.00 owed to worker');
    });

    test('Zero balance: Account fully settled (earnings == payments)', () {
      final workEntries = [
        createWorkEntry(
          id: 'w1',
          workerId: 'worker_1',
          date: DateTime.utc(2026, 4, 1),
          earnings: Money.fromRupees(600),
        ),
      ];

      final payments = [
        createPayment(
          id: 'p1',
          workerId: 'worker_1',
          date: DateTime.utc(2026, 4, 1),
          amount: Money.fromRupees(600),
        ),
      ];

      final balance = calculateBalance.execute(
        workerId: 'worker_1',
        openingBalance: Money.zero,
        workEntries: workEntries,
        paymentEntries: payments,
      );

      expect(balance.netBalance.inPaisa, 0);
      expect(balance.status, BalanceStatus.settled);
      expect(balance.isSettled, isTrue);
      expect(balance.statusDescription, 'Account settled');
    });

    test(
      'Negative balance: Worker received advance or excess payment (payments > earnings)',
      () {
        final workEntries = [
          createWorkEntry(
            id: 'w1',
            workerId: 'worker_1',
            date: DateTime.utc(2026, 4, 1),
            earnings: Money.fromRupees(500),
          ),
        ];

        // Worker received a 1,000 rupee advance
        final payments = [
          createPayment(
            id: 'p1',
            workerId: 'worker_1',
            date: DateTime.utc(2026, 4, 1),
            amount: Money.fromRupees(1000),
            type: PaymentType.advance,
          ),
        ];

        final balance = calculateBalance.execute(
          workerId: 'worker_1',
          openingBalance: Money.zero,
          workEntries: workEntries,
          paymentEntries: payments,
        );

        // Net = 500 - 1000 = -500 rupees
        expect(balance.netBalance.inPaisa, -50000);
        expect(balance.status, BalanceStatus.advancePaid);
        expect(balance.isAdvancePaid, isTrue);
        expect(balance.advanceAmount.inPaisa, 50000);
        expect(balance.statusDescription, 'रू 500.00 advance paid');
      },
    );

    test('Applies positive opening balance from migrated notebook records', () {
      // Worker was owed 1,500 rupees prior to app migration
      final openingBalance = Money.fromRupees(1500);

      final workEntries = [
        createWorkEntry(
          id: 'w1',
          workerId: 'worker_1',
          date: DateTime.utc(2026, 4, 1),
          earnings: Money.fromRupees(500),
        ),
      ];

      final balance = calculateBalance.execute(
        workerId: 'worker_1',
        openingBalance: openingBalance,
        workEntries: workEntries,
        paymentEntries: const [],
      );

      // Net = 1500 + 500 = 2,000 rupees
      expect(balance.netBalance.inPaisa, 200000);
      expect(balance.status, BalanceStatus.owedToWorker);
    });

    test(
      'Applies negative opening balance (unsettled advance prior to migration)',
      () {
        // Worker had received 800 rupees advance prior to migration
        final openingBalance = Money.fromRupees(-800);

        final workEntries = [
          createWorkEntry(
            id: 'w1',
            workerId: 'worker_1',
            date: DateTime.utc(2026, 4, 1),
            earnings: Money.fromRupees(500),
          ),
        ];

        final balance = calculateBalance.execute(
          workerId: 'worker_1',
          openingBalance: openingBalance,
          workEntries: workEntries,
          paymentEntries: const [],
        );

        // Net = -800 + 500 = -300 rupees
        expect(balance.netBalance.inPaisa, -30000);
        expect(balance.status, BalanceStatus.advancePaid);
        expect(balance.advanceAmount.inPaisa, 30000);
        expect(balance.statusDescription, 'रू 300.00 advance paid');
      },
    );

    test('Handles work entered without immediate payment', () {
      final workEntries = [
        createWorkEntry(
          id: 'w1',
          workerId: 'worker_1',
          date: DateTime.utc(2026, 4, 1),
          earnings: Money.fromRupees(700),
        ),
      ];

      final balance = calculateBalance.execute(
        workerId: 'worker_1',
        openingBalance: Money.zero,
        workEntries: workEntries,
        paymentEntries: const [],
      );

      expect(balance.netBalance.inPaisa, 70000);
      expect(balance.totalActivePayments.inPaisa, 0);
    });

    test('Handles payments made before work is recorded (advances)', () {
      final payments = [
        createPayment(
          id: 'p1',
          workerId: 'worker_1',
          date: DateTime.utc(2026, 4, 1),
          amount: Money.fromRupees(1500),
          type: PaymentType.advance,
        ),
      ];

      final balance = calculateBalance.execute(
        workerId: 'worker_1',
        openingBalance: Money.zero,
        workEntries: const [],
        paymentEntries: payments,
      );

      expect(balance.netBalance.inPaisa, -150000);
      expect(balance.status, BalanceStatus.advancePaid);
      expect(balance.advanceAmount.inPaisa, 150000);
    });

    test('Preserves fractional paisa throughout balance aggregation', () {
      // E.g. tea picking with fractional paisa earnings
      const work1 = Money.fromPaisa(512); // 512 paisa
      const work2 = Money.fromPaisa(489); // 489 paisa
      final workEntries = [
        createWorkEntry(
          id: 'w1',
          workerId: 'worker_1',
          date: DateTime.utc(2026, 4, 1),
          earnings: work1,
        ),
        createWorkEntry(
          id: 'w2',
          workerId: 'worker_1',
          date: DateTime.utc(2026, 4, 2),
          earnings: work2,
        ),
      ];

      // Total earnings = 1001 paisa (रू 10.01)
      final payments = [
        createPayment(
          id: 'p1',
          workerId: 'worker_1',
          date: DateTime.utc(2026, 4, 2),
          amount: Money.fromRupees(10),
        ),
      ]; // 1000 paisa

      final balance = calculateBalance.execute(
        workerId: 'worker_1',
        openingBalance: Money.zero,
        workEntries: workEntries,
        paymentEntries: payments,
      );

      expect(balance.totalActiveEarnings.inPaisa, 1001);
      expect(balance.totalActivePayments.inPaisa, 1000);
      expect(balance.netBalance.inPaisa, 1); // Exactly 1 paisa owed
      expect(balance.statusDescription, 'रू 0.01 owed to worker');
    });

    test('Excludes records belonging to other workers', () {
      final workEntries = [
        createWorkEntry(
          id: 'w1',
          workerId: 'worker_A',
          date: DateTime.utc(2026, 4, 1),
          earnings: Money.fromRupees(600),
        ),
        createWorkEntry(
          id: 'w2',
          workerId: 'worker_B',
          date: DateTime.utc(2026, 4, 1),
          earnings: Money.fromRupees(900),
        ),
      ];

      final balanceA = calculateBalance.execute(
        workerId: 'worker_A',
        openingBalance: Money.zero,
        workEntries: workEntries,
        paymentEntries: const [],
      );

      expect(balanceA.totalActiveEarnings.inPaisa, 60000);
      expect(balanceA.activeWorkEntriesCount, 1);
    });
  });
}
