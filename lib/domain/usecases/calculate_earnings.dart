import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';

/// Usecase responsible for computing earnings from work amount and rate,
/// or validating manually entered earnings amounts.
class CalculateEarnings {
  const CalculateEarnings();

  /// Calculates earnings from [workAmount] and [applicableRate] using half-up rounding.
  ///
  /// FORMULA:
  /// `earnings_paisa = round_half_up(work_amount × applicable_rate_paisa)`
  ///
  /// Half-up rule: If the fractional paisa remainder is >= 0.5 paisa,
  /// it rounds up to the next integer paisa.
  Money execute({
    required DecimalQuantity workAmount,
    required Money applicableRate,
  }) {
    if (applicableRate.isNegative) {
      throw const ValidationException('Applicable rate cannot be negative');
    }

    final calculatedPaisa = workAmount.multiplyByPaisaRate(
      applicableRate.inPaisa,
    );
    return Money.fromPaisa(calculatedPaisa);
  }

  /// Validates and converts a manual earnings entry in whole rupees to [Money].
  ///
  /// INVARIANT: Manually entered earnings must be whole rupees and non-negative.
  Money manualOverride(int wholeRupees) {
    if (wholeRupees < 0) {
      throw const ValidationException(
        'Manual earnings amount cannot be negative',
      );
    }
    return Money.fromRupees(wholeRupees);
  }
}
