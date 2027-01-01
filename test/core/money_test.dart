import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';

void main() {
  group('Money - Initialization and Conversions', () {
    test('Money.fromPaisa creates exact paisa amount', () {
      const money = Money.fromPaisa(1250);
      expect(money.inPaisa, 1250);
      expect(money.inRupees, 12);
      expect(money.paisaRemainder, 50);
      expect(money.isExactRupee, isFalse);
    });

    test('Money.fromRupees converts correctly to paisa', () {
      final money = Money.fromRupees(150);
      expect(money.inPaisa, 15000);
      expect(money.inRupees, 150);
      expect(money.paisaRemainder, 0);
      expect(money.isExactRupee, isTrue);
    });

    test('Money.zero represents zero', () {
      expect(Money.zero.inPaisa, 0);
      expect(Money.zero.isZero, isTrue);
      expect(Money.zero.isPositive, isFalse);
      expect(Money.zero.isNegative, isFalse);
      expect(Money.zero.isExactRupee, isTrue);
    });

    test('Negative amounts identify correctly', () {
      final money = Money.fromRupees(-50);
      expect(money.inPaisa, -5000);
      expect(money.inRupees, -50);
      expect(money.isNegative, isTrue);
      expect(money.isPositive, isFalse);
      expect(money.abs().inPaisa, 5000);
    });
  });

  group('Money - Whole Rupee Input Parsing', () {
    test('Parses valid positive whole rupees', () {
      final money = Money.parseWholeRupees('500');
      expect(money.inPaisa, 50000);
      expect(money.inRupees, 500);
    });

    test('Parses zero when allowed', () {
      final money = Money.parseWholeRupees('0');
      expect(money.inPaisa, 0);
    });

    test('Parses negative whole rupees when allowed for opening balance', () {
      final money = Money.parseWholeRupees('-300', allowNegative: true);
      expect(money.inPaisa, -30000);
      expect(money.inRupees, -300);
    });

    test('Rejects negative whole rupees when not allowed', () {
      expect(
        () => Money.parseWholeRupees('-300', allowNegative: false),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Rejects zero when mustBeStrictlyPositive is true', () {
      expect(
        () => Money.parseWholeRupees('0', mustBeStrictlyPositive: true),
        throwsA(isA<ValidationException>()),
      );
    });

    test(
      'Rejects fractional rupee strings (rule: manual entry uses whole rupees)',
      () {
        expect(
          () => Money.parseWholeRupees('150.50'),
          throwsA(
            isA<ValidationException>().having(
              (e) => e.message,
              'message',
              contains('whole rupees'),
            ),
          ),
        );
      },
    );

    test('Rejects empty or whitespace strings', () {
      expect(
        () => Money.parseWholeRupees(''),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => Money.parseWholeRupees('   '),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Rejects non-numeric strings', () {
      expect(
        () => Money.parseWholeRupees('abc'),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('Money - Arithmetic Operations', () {
    test('Addition preserves exact integer paisa', () {
      const a = Money.fromPaisa(1250);
      const b = Money.fromPaisa(750);
      final sum = a + b;
      expect(sum.inPaisa, 2000);
    });

    test('Subtraction preserves exact integer paisa', () {
      const a = Money.fromPaisa(1250);
      const b = Money.fromPaisa(750);
      final diff = a - b;
      expect(diff.inPaisa, 500);
    });

    test('Negation reverses sign', () {
      const a = Money.fromPaisa(1250);
      expect((-a).inPaisa, -1250);
    });

    test('Multiplication by integer factor', () {
      const a = Money.fromPaisa(1250);
      final mult = a * 3;
      expect(mult.inPaisa, 3750);
    });

    test('Comparisons work correctly', () {
      const a = Money.fromPaisa(100);
      const b = Money.fromPaisa(200);
      const c = Money.fromPaisa(100);

      expect(a < b, isTrue);
      expect(b > a, isTrue);
      expect(a <= c, isTrue);
      expect(a >= c, isTrue);
      expect(a == c, isTrue);
    });
  });

  group('Money - Display Formatting', () {
    test('formatWholeRupees formats without decimals and with symbol', () {
      final money = Money.fromRupees(150);
      expect(money.formatWholeRupees(), 'रू 150');
      expect(money.formatWholeRupees(includeSymbol: false), '150');
    });

    test('formatPaisaPrecision displays two decimal places and commas', () {
      const money = Money.fromPaisa(123475);
      expect(money.formatPaisaPrecision(), 'रू 1,234.75');

      const exact = Money.fromPaisa(15000);
      expect(exact.formatPaisaPrecision(), 'रू 150.00');

      const negative = Money.fromPaisa(-50000);
      expect(negative.formatPaisaPrecision(), 'रू -500.00');
    });

    test('formatAdaptive shows whole rupees when exact, paisa otherwise', () {
      const exact = Money.fromPaisa(15000);
      expect(exact.formatAdaptive(), 'रू 150');

      const fractional = Money.fromPaisa(14950);
      expect(fractional.formatAdaptive(), 'रू 149.50');
    });
  });
}
