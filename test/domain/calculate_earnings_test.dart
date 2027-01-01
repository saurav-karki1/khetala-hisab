import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/calculate_earnings.dart';

void main() {
  const calculateEarnings = CalculateEarnings();

  group('CalculateEarnings - Rate-Based Calculation', () {
    test('Calculates full-day agricultural work at daily rupee rate', () {
      final workAmount = DecimalQuantity.parse('1.0');
      final dailyRate = Money.fromRupees(650); // 65,000 paisa

      final earnings = calculateEarnings.execute(
        workAmount: workAmount,
        applicableRate: dailyRate,
      );

      expect(earnings.inPaisa, 65000);
      expect(earnings.inRupees, 650);
      expect(earnings.formatAdaptive(), 'रू 650');
    });

    test('Calculates partial-day agricultural work (half-day: 0.5)', () {
      final workAmount = DecimalQuantity.parse('0.5');
      final dailyRate = Money.fromRupees(600); // 60,000 paisa

      final earnings = calculateEarnings.execute(
        workAmount: workAmount,
        applicableRate: dailyRate,
      );

      expect(earnings.inPaisa, 30000);
      expect(earnings.inRupees, 300);
      expect(earnings.formatAdaptive(), 'रू 300');
    });

    test('Calculates partial-day quarter day (0.25)', () {
      final workAmount = DecimalQuantity.parse('0.25');
      final dailyRate = Money.fromRupees(700); // 70,000 paisa

      final earnings = calculateEarnings.execute(
        workAmount: workAmount,
        applicableRate: dailyRate,
      );

      expect(earnings.inPaisa, 17500);
      expect(earnings.inRupees, 175);
      expect(earnings.formatAdaptive(), 'रू 175');
    });

    test('Calculates tea picking by weight with half-up paisa rounding', () {
      // 15.5 kg at 33 paisa/kg = 511.5 -> rounds half-up to 512 paisa
      final workAmount = DecimalQuantity.parse('15.5');
      const ratePerKg = Money.fromPaisa(33);

      final earnings = calculateEarnings.execute(
        workAmount: workAmount,
        applicableRate: ratePerKg,
      );

      expect(earnings.inPaisa, 512);
      expect(earnings.inRupees, 5);
      expect(earnings.paisaRemainder, 12);
      expect(earnings.formatAdaptive(), 'रू 5.12');
    });

    test(
      'Calculates 1.5 kg at 33 paisa/kg = 50 paisa (documented specification)',
      () {
        final workAmount = DecimalQuantity.parse('1.5');
        const ratePerKg = Money.fromPaisa(33);

        final earnings = calculateEarnings.execute(
          workAmount: workAmount,
          applicableRate: ratePerKg,
        );

        expect(earnings.inPaisa, 50);
        expect(earnings.formatAdaptive(), 'रू 0.50');
      },
    );

    test('Rejects negative rate', () {
      final workAmount = DecimalQuantity.parse('1.0');
      const negativeRate = Money.fromPaisa(-100);

      expect(
        () => calculateEarnings.execute(
          workAmount: workAmount,
          applicableRate: negativeRate,
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('CalculateEarnings - Manual Override', () {
    test('Converts valid whole rupees to paisa', () {
      final earnings = calculateEarnings.manualOverride(450);
      expect(earnings.inPaisa, 45000);
      expect(earnings.inRupees, 450);
      expect(earnings.formatAdaptive(), 'रू 450');
    });

    test('Accepts zero for manual earnings', () {
      final earnings = calculateEarnings.manualOverride(0);
      expect(earnings.inPaisa, 0);
      expect(earnings.isZero, isTrue);
    });

    test('Rejects negative manual earnings', () {
      expect(
        () => calculateEarnings.manualOverride(-100),
        throwsA(isA<ValidationException>()),
      );
    });
  });
}
