import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';

void main() {
  group('DecimalQuantity - Parsing & Creation', () {
    test('Parses integer string', () {
      final qty = DecimalQuantity.parse('5');
      expect(qty.unscaledValue, BigInt.from(5));
      expect(qty.scale, 0);
      expect(qty.toDouble(), 5.0);
      expect(qty.toString(), '5');
    });

    test('Parses decimal string with fractional part', () {
      final qty = DecimalQuantity.parse('1.5');
      expect(qty.unscaledValue, BigInt.from(15));
      expect(qty.scale, 1);
      expect(qty.toDouble(), 1.5);
      expect(qty.toString(), '1.5');
    });

    test('Creates fromInt', () {
      final qty = DecimalQuantity.fromInt(10);
      expect(qty.unscaledValue, BigInt.from(10));
      expect(qty.scale, 0);
    });

    test('Creates fromNum', () {
      final qty = DecimalQuantity.fromNum(2.75);
      expect(qty.toDouble(), 2.75);
    });

    test('Normalizes equality across trailing zeroes', () {
      final a = DecimalQuantity.parse('1.5');
      final b = DecimalQuantity.parse('1.50');
      expect(a == b, isTrue);
      expect(a.compareTo(b), 0);
    });

    test('Compares quantities correctly', () {
      final a = DecimalQuantity.parse('1.5');
      final b = DecimalQuantity.parse('1.51');
      expect(a.compareTo(b), isNegative);
      expect(b.compareTo(a), isPositive);
    });

    test('Rejects negative strings', () {
      expect(
        () => DecimalQuantity.parse('-1.5'),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Rejects zero when mustBePositive is true', () {
      expect(
        () => DecimalQuantity.parse('0', mustBePositive: true),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => DecimalQuantity.parse('0.00', mustBePositive: true),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Rejects empty or invalid strings', () {
      expect(
        () => DecimalQuantity.parse(''),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => DecimalQuantity.parse('   '),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => DecimalQuantity.parse('abc'),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => DecimalQuantity.parse('1.2.3'),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => DecimalQuantity.parse('1kg'),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('DecimalQuantity - Half-Up Paisa Multiplication', () {
    test(
      'Calculates documented example: 1.5 kg at 33 paisa/kg rounds half-up to 50 paisa',
      () {
        // 1.5 * 33 = 49.5 -> rounds half-up to 50
        final qty = DecimalQuantity.parse('1.5');
        final resultPaisa = qty.multiplyByPaisaRate(33);
        expect(resultPaisa, 50);
      },
    );

    test('Rounds down when fractional remainder is below 0.5 paisa', () {
      // 1.49 * 33 = 49.17 -> rounds down to 49
      final qty = DecimalQuantity.parse('1.49');
      final resultPaisa = qty.multiplyByPaisaRate(33);
      expect(resultPaisa, 49);
    });

    test('Rounds up when fractional remainder is above 0.5 paisa', () {
      // 1.51 * 33 = 49.83 -> rounds up to 50
      final qty = DecimalQuantity.parse('1.51');
      final resultPaisa = qty.multiplyByPaisaRate(33);
      expect(resultPaisa, 50);
    });

    test('Rounds exact half (0.5) up to next integer', () {
      // 0.5 * 1 paisa = 0.5 -> 1 paisa
      final qty = DecimalQuantity.parse('0.5');
      expect(qty.multiplyByPaisaRate(1), 1);
    });

    test('Rounds below half (0.49) down', () {
      // 0.49 * 1 paisa = 0.49 -> 0 paisa
      final qty = DecimalQuantity.parse('0.49');
      expect(qty.multiplyByPaisaRate(1), 0);
    });

    test('Returns exact amount when scale is 0 (integer quantity)', () {
      final qty = DecimalQuantity.parse('3');
      expect(qty.multiplyByPaisaRate(500), 1500);
    });

    test('Returns 0 when rate is 0', () {
      final qty = DecimalQuantity.parse('5.5');
      expect(qty.multiplyByPaisaRate(0), 0);
    });

    test('Rejects negative rate', () {
      final qty = DecimalQuantity.parse('2.5');
      expect(
        () => qty.multiplyByPaisaRate(-100),
        throwsA(isA<ValidationException>()),
      );
    });
  });
}
