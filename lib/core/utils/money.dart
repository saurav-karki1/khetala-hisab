import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';

/// Represents a monetary amount in Nepalese Rupees (NPR).
///
/// Internally stored as an integer number of [paisa] (1 NPR = 100 paisa)
/// to ensure precision and eliminate binary floating-point rounding errors.
class Money implements Comparable<Money> {
  /// The monetary amount in paisa (1/100th of a Rupee).
  final int paisa;

  const Money._(this.paisa);

  /// Zero amount.
  static const Money zero = Money._(0);

  /// Creates a [Money] instance from an exact integer amount of paisa.
  const factory Money.fromPaisa(int paisa) = Money._;

  /// Creates a [Money] instance from whole rupees (multiplied by 100).
  factory Money.fromRupees(int rupees) {
    return Money._(rupees * 100);
  }

  /// Parses a user-entered whole-rupee string into a [Money] instance.
  ///
  /// Throws [ValidationException] if the input is empty, not a valid integer,
  /// or contains decimal points (since manual entries require whole rupees).
  /// If [allowNegative] is false (default) and the value is negative, throws [ValidationException].
  factory Money.parseWholeRupees(
    String input, {
    bool allowNegative = false,
    bool mustBeStrictlyPositive = false,
  }) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      throw const ValidationException('Amount cannot be empty');
    }

    if (trimmed.contains('.')) {
      throw const ValidationException(
        'Manual amount entry requires whole rupees; fractional rupees (paisa) are not permitted',
      );
    }

    final parsedRupees = int.tryParse(trimmed);
    if (parsedRupees == null) {
      throw ValidationException('Invalid monetary format: "$input"');
    }

    if (!allowNegative && parsedRupees < 0) {
      throw const ValidationException('Amount cannot be negative');
    }

    if (mustBeStrictlyPositive && parsedRupees <= 0) {
      throw const ValidationException(
        'Amount must be strictly greater than zero',
      );
    }

    return Money.fromRupees(parsedRupees);
  }

  /// Total amount in paisa.
  int get inPaisa => paisa;

  /// Whole rupees component (truncated towards zero).
  int get inRupees => paisa ~/ 100;

  /// Sub-rupee paisa remainder (always positive, 0 to 99).
  int get paisaRemainder => (paisa % 100).abs();

  /// Whether the amount has no fractional paisa (i.e. is an exact whole rupee).
  bool get isExactRupee => paisaRemainder == 0;

  /// Whether the amount is zero.
  bool get isZero => paisa == 0;

  /// Whether the amount is strictly positive (> 0).
  bool get isPositive => paisa > 0;

  /// Whether the amount is strictly negative (< 0).
  bool get isNegative => paisa < 0;

  /// Returns the absolute value of this monetary amount.
  Money abs() => Money._(paisa.abs());

  // --- Arithmetic operations ---

  Money operator +(Money other) => Money._(paisa + other.paisa);

  Money operator -(Money other) => Money._(paisa - other.paisa);

  Money operator -() => Money._(-paisa);

  Money operator *(int factor) => Money._(paisa * factor);

  // --- Comparison operators ---

  @override
  int compareTo(Money other) => paisa.compareTo(other.paisa);

  bool operator <(Money other) => paisa < other.paisa;

  bool operator <=(Money other) => paisa <= other.paisa;

  bool operator >(Money other) => paisa > other.paisa;

  bool operator >=(Money other) => paisa >= other.paisa;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Money && other.paisa == paisa;
  }

  @override
  int get hashCode => paisa.hashCode;

  @override
  String toString() => formatPaisaPrecision();

  // --- Display formatting ---

  /// Formats as whole rupees (e.g. "रू 150" or "रू -500").
  ///
  /// Used for user-entered payments, opening balances, and manual earnings.
  String formatWholeRupees({bool includeSymbol = true}) {
    final formattedNumber = _formatWithGrouping(inRupees);
    return includeSymbol ? 'रू $formattedNumber' : formattedNumber;
  }

  /// Formats with two decimal places of paisa precision (e.g. "रू 1,234.75").
  ///
  /// Balances must always show paisa precision.
  String formatPaisaPrecision({bool includeSymbol = true}) {
    final isNeg = paisa < 0;
    final absRupees = inRupees.abs();
    final formattedRupees = _formatWithGrouping(absRupees);
    final formattedPaisa = paisaRemainder.toString().padLeft(2, '0');
    final sign = isNeg ? '-' : '';
    final result = '$sign$formattedRupees.$formattedPaisa';
    return includeSymbol ? 'रू $result' : result;
  }

  /// Formats adaptively: whole rupees if [isExactRupee], otherwise with paisa precision.
  ///
  /// Used for earnings display (e.g. "रू 150" if whole, "रू 149.50" if fractional paisa).
  String formatAdaptive({bool includeSymbol = true}) {
    return isExactRupee
        ? formatWholeRupees(includeSymbol: includeSymbol)
        : formatPaisaPrecision(includeSymbol: includeSymbol);
  }

  /// Formats an integer with standard digit grouping commas (e.g. 1234567 -> "1,234,567").
  static String _formatWithGrouping(int number) {
    final isNegative = number < 0;
    final s = number.abs().toString();
    final result = StringBuffer();
    final len = s.length;

    for (var i = 0; i < len; i++) {
      if (i > 0 && (len - i) % 3 == 0) {
        result.write(',');
      }
      result.write(s[i]);
    }

    return isNegative ? '-$result' : result.toString();
  }
}
