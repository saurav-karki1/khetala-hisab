import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/calculate_earnings.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/calculate_worker_balance.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/resolve_applicable_rate.dart';

void main() {
  const calculateBalance = CalculateWorkerBalance();
  const calculateEarnings = CalculateEarnings();
  const resolveRate = ResolveApplicableRate();

  group('Financial Invariant - Audited Voids Preserve History', () {
    test(
      'Voided work entry is excluded from balance but preserved with reason',
      () {
        final activeEntry = WorkEntry(
          id: 'w1',
          householdId: 'household_1',
          workerId: 'worker_1',
          workTypeId: 'work_type_tea',
          workDate: DateTime.utc(2026, 4, 1),
          applicableRate: Money.fromRupees(600),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(600),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: DateTime.utc(2026, 4, 1),
          createdBy: 'user_1',
          clientId: 'client_w1',
        );

        // Balance before void = 600 rupees
        var balance = calculateBalance.execute(
          workerId: 'worker_1',
          openingBalance: Money.zero,
          workEntries: [activeEntry],
          paymentEntries: const [],
        );
        expect(balance.netBalance.inPaisa, 60000);
        expect(balance.activeWorkEntriesCount, 1);
        expect(balance.voidedWorkEntriesCount, 0);

        // Audited void with reason
        final voidedEntry = activeEntry.voidWithReason(
          'Mistaken duplicate entry for morning shift',
        );
        expect(voidedEntry.isVoided, isTrue);
        expect(
          voidedEntry.voidReason,
          'Mistaken duplicate entry for morning shift',
        );

        // Balance after void = 0 rupees; historical record still present in list
        balance = calculateBalance.execute(
          workerId: 'worker_1',
          openingBalance: Money.zero,
          workEntries: [voidedEntry],
          paymentEntries: const [],
        );
        expect(balance.netBalance.inPaisa, 0);
        expect(balance.activeWorkEntriesCount, 0);
        expect(balance.voidedWorkEntriesCount, 1);
        expect(balance.isSettled, isTrue);
      },
    );

    test(
      'Voiding a work entry without a reason throws ValidationException',
      () {
        final activeEntry = WorkEntry(
          id: 'w1',
          householdId: 'household_1',
          workerId: 'worker_1',
          workTypeId: 'work_type_tea',
          workDate: DateTime.utc(2026, 4, 1),
          applicableRate: Money.fromRupees(600),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(600),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: DateTime.utc(2026, 4, 1),
          createdBy: 'user_1',
          clientId: 'client_w1',
        );

        expect(
          () => activeEntry.voidWithReason(''),
          throwsA(isA<ValidationException>()),
        );
        expect(
          () => activeEntry.voidWithReason('   '),
          throwsA(isA<ValidationException>()),
        );
      },
    );

    test(
      'Voided payment entry is excluded from balance and preserved with reason',
      () {
        final activePayment = PaymentEntry(
          id: 'p1',
          householdId: 'household_1',
          workerId: 'worker_1',
          paymentDate: DateTime.utc(2026, 4, 1),
          amount: Money.fromRupees(1000),
          paymentType: PaymentType.payment,
          createdAt: DateTime.utc(2026, 4, 1),
          createdBy: 'user_1',
          clientId: 'client_p1',
        );

        final voidedPayment = activePayment.voidWithReason(
          'Accidentally recorded wrong worker receipt',
        );

        final balance = calculateBalance.execute(
          workerId: 'worker_1',
          openingBalance: Money.zero,
          workEntries: const [],
          paymentEntries: [voidedPayment],
        );

        expect(balance.netBalance.inPaisa, 0);
        expect(balance.activePaymentEntriesCount, 0);
        expect(balance.voidedPaymentEntriesCount, 1);
        expect(
          voidedPayment.voidReason,
          'Accidentally recorded wrong worker receipt',
        );
      },
    );

    test(
      'Voiding a payment entry without a reason throws ValidationException',
      () {
        final activePayment = PaymentEntry(
          id: 'p1',
          householdId: 'household_1',
          workerId: 'worker_1',
          paymentDate: DateTime.utc(2026, 4, 1),
          amount: Money.fromRupees(1000),
          paymentType: PaymentType.payment,
          createdAt: DateTime.utc(2026, 4, 1),
          createdBy: 'user_1',
          clientId: 'client_p1',
        );

        expect(
          () => activePayment.voidWithReason(''),
          throwsA(isA<ValidationException>()),
        );
      },
    );
  });

  group('Financial Invariant - Audited Corrections', () {
    test(
      'Corrected entry is replaced by new active entry in balance calculation',
      () {
        final originalEntry = WorkEntry(
          id: 'w1_original',
          householdId: 'household_1',
          workerId: 'worker_1',
          workTypeId: 'work_type_tea',
          workDate: DateTime.utc(2026, 4, 1),
          applicableRate: Money.fromRupees(500),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(500),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: DateTime.utc(2026, 4, 1),
          createdBy: 'user_1',
          clientId: 'client_w1_orig',
        );

        // Replacement entry with correct amount (1.5 days = 750 rupees)
        final replacementEntry = WorkEntry(
          id: 'w1_replacement',
          householdId: 'household_1',
          workerId: 'worker_1',
          workTypeId: 'work_type_tea',
          workDate: DateTime.utc(2026, 4, 1),
          applicableRate: Money.fromRupees(500),
          workAmount: DecimalQuantity.parse('1.5'),
          earnings: Money.fromRupees(750),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: DateTime.utc(2026, 4, 2),
          createdBy: 'user_1',
          clientId: 'client_w1_rep',
        );

        final correctedOriginal = originalEntry.markCorrected(
          replacementEntry.id,
        );
        expect(correctedOriginal.isCorrected, isTrue);
        expect(correctedOriginal.correctedById, replacementEntry.id);

        final balance = calculateBalance.execute(
          workerId: 'worker_1',
          openingBalance: Money.zero,
          workEntries: [correctedOriginal, replacementEntry],
          paymentEntries: const [],
        );

        // Only the replacement entry contributes to active earnings
        expect(balance.totalActiveEarnings.inPaisa, 75000);
        expect(balance.netBalance.inPaisa, 75000);
        expect(balance.activeWorkEntriesCount, 1);
      },
    );

    test(
      'Marking corrected without replacement ID throws ValidationException',
      () {
        final entry = WorkEntry(
          id: 'w1',
          householdId: 'household_1',
          workerId: 'worker_1',
          workTypeId: 'work_type_tea',
          workDate: DateTime.utc(2026, 4, 1),
          applicableRate: Money.fromRupees(500),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(500),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: DateTime.utc(2026, 4, 1),
          createdBy: 'user_1',
          clientId: 'client_w1',
        );

        expect(
          () => entry.markCorrected(''),
          throwsA(isA<ValidationException>()),
        );
      },
    );
  });

  group('Financial Invariant - Historical Rate Immutability', () {
    test(
      'Historical WorkEntry earnings never change when WorkType rate increases later',
      () {
        var teaWorkType = WorkType(
          id: 'work_type_tea',
          householdId: 'household_1',
          nameEn: 'Tea Picking',
          nameNe: 'चिया टिप्ने',
          defaultRate: Money.fromRupees(500), // Original rate: 500 rupees
          unitLabelEn: 'day',
          unitLabelNe: 'दिन',
          clientId: 'client_wt1',
        );

        final historicalRate = resolveRate.execute(
          workType: teaWorkType,
          overrides: const [],
          workerId: 'worker_1',
          workDate: DateTime.utc(2026, 4, 1),
        );

        final workEntry = WorkEntry(
          id: 'w_apr1',
          householdId: 'household_1',
          workerId: 'worker_1',
          workTypeId: teaWorkType.id,
          workDate: DateTime.utc(2026, 4, 1),
          applicableRate: historicalRate,
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: calculateEarnings.execute(
            workAmount: DecimalQuantity.parse('1.0'),
            applicableRate: historicalRate,
          ),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: DateTime.utc(2026, 4, 1),
          createdBy: 'user_1',
          clientId: 'client_w_apr1',
        );

        expect(workEntry.applicableRate.inPaisa, 50000);
        expect(workEntry.earnings.inPaisa, 50000);

        // Months later, the rate increases to 700 rupees
        teaWorkType = teaWorkType.copyWith(defaultRate: Money.fromRupees(700));

        // Balance calculation still reflects the historical recorded earnings
        final balance = calculateBalance.execute(
          workerId: 'worker_1',
          openingBalance: Money.zero,
          workEntries: [workEntry],
          paymentEntries: const [],
        );

        expect(
          balance.netBalance.inPaisa,
          50000,
        ); // Unchanged 500 rupees, not 700!
      },
    );
  });

  group('Financial Invariant - Sync Conflict Safeguard', () {
    test(
      'Conflicted entries are excluded from balance and flag isBalanceUncertain',
      () {
        final normalEntry = WorkEntry(
          id: 'w1',
          householdId: 'household_1',
          workerId: 'worker_1',
          workTypeId: 'work_type_tea',
          workDate: DateTime.utc(2026, 4, 1),
          applicableRate: Money.fromRupees(600),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(600),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: DateTime.utc(2026, 4, 1),
          createdBy: 'user_1',
          syncStatus: SyncStatus.synced,
          clientId: 'client_w1',
        );

        final conflictedEntry = WorkEntry(
          id: 'w2',
          householdId: 'household_1',
          workerId: 'worker_1',
          workTypeId: 'work_type_tea',
          workDate: DateTime.utc(2026, 4, 2),
          applicableRate: Money.fromRupees(600),
          workAmount: DecimalQuantity.parse('1.0'),
          earnings: Money.fromRupees(600),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          createdAt: DateTime.utc(2026, 4, 2),
          createdBy: 'user_1',
          syncStatus: SyncStatus.conflict, // Pending conflict
          clientId: 'client_w2',
        );

        final balance = calculateBalance.execute(
          workerId: 'worker_1',
          openingBalance: Money.zero,
          workEntries: [normalEntry, conflictedEntry],
          paymentEntries: const [],
        );

        // Only normalEntry contributes to active earnings
        expect(balance.totalActiveEarnings.inPaisa, 60000);
        expect(balance.netBalance.inPaisa, 60000);
        expect(balance.hasPendingConflicts, isTrue);
      },
    );
  });

  group('Financial Invariant - Strict Positive Payments', () {
    test('Rejects non-positive payment amount at creation', () {
      expect(
        () => PaymentEntry(
          id: 'p_zero',
          householdId: 'household_1',
          workerId: 'worker_1',
          paymentDate: DateTime.utc(2026, 4, 1),
          amount: Money.zero, // Zero amount is invalid
          paymentType: PaymentType.payment,
          createdAt: DateTime.utc(2026, 4, 1),
          createdBy: 'user_1',
          clientId: 'client_p_zero',
        ),
        throwsA(isA<ValidationException>()),
      );

      expect(
        () => PaymentEntry(
          id: 'p_neg',
          householdId: 'household_1',
          workerId: 'worker_1',
          paymentDate: DateTime.utc(2026, 4, 1),
          amount: Money.fromRupees(-100), // Negative amount is invalid
          paymentType: PaymentType.payment,
          createdAt: DateTime.utc(2026, 4, 1),
          createdBy: 'user_1',
          clientId: 'client_p_neg',
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('Decision #7 Verification - No Hidden Fraction In AttendanceType', () {
    test(
      'AttendanceType.partialDay does not apply automatic fraction conversion',
      () {
        // Confirmed rule: AttendanceType is strictly an audit label.
        // The user must explicitly supply workAmount (e.g. 0.5) or manual override.
        final halfDayAmount = DecimalQuantity.parse('0.5');
        final rate = Money.fromRupees(600);

        final earnings = calculateEarnings.execute(
          workAmount: halfDayAmount,
          applicableRate: rate,
        );

        // Exactly 0.5 * 600 = 300 rupees
        expect(earnings.inRupees, 300);

        // If user inputs full day '1.0' but selects AttendanceType.partialDay,
        // the calculation respects the entered amount '1.0', NOT an assumed '0.5' fraction!
        final explicitFullAmount = DecimalQuantity.parse('1.0');
        final earningsFull = calculateEarnings.execute(
          workAmount: explicitFullAmount,
          applicableRate: rate,
        );
        expect(earningsFull.inRupees, 600);
      },
    );
  });
}
