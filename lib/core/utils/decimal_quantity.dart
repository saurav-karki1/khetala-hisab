import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';

/// Represents an exact, decimal-safe quantity for work entries (e.g. days or kilograms).
///
/// Avoids IEEE-754 binary floating-point representation errors by storing
/// the quantity as an unscaled integer and a decimal scale power of 10.
class DecimalQuantity implements Comparable<DecimalQuantity> {
  final BigInt unscaledValue;
  final int scale;
  final String _rawString;

  const DecimalQuantity._({
    required this.unscaledValue,
    required this.scale,
    required String rawString,
  }) : _rawString = rawString;

  /// Creates a [DecimalQuantity] from an exact integer.
  factory DecimalQuantity.fromInt(int value, {bool mustBePositive = true}) {
    if (mustBePositive && value <= 0) {
      throw const ValidationException('Work amount must be strictly positive');
    }
    return DecimalQuantity._(
      unscaledValue: BigInt.from(value),
      scale: 0,
      rawString: value.toString(),
    );
  }

  /// Parses a decimal string representation (e.g. "1.5", "0.25", "10").
  ///
  /// Throws [ValidationException] if the input is not a valid, non-negative decimal,
  /// or if [mustBePositive] is true and the value is zero or negative.
  factory DecimalQuantity.parse(String input, {bool mustBePositive = true}) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      throw const ValidationException('Work amount cannot be empty');
    }

    if (trimmed.startsWith('-')) {
      throw const ValidationException('Work amount cannot be negative');
    }

    // Match valid decimal number format (e.g. "12", "0.5", "12.345")
    final regex = RegExp(r'^\d+(\.\d+)?$');
    if (!regex.hasMatch(trimmed)) {
      throw ValidationException('Invalid decimal quantity format: "$input"');
    }

    final parts = trimmed.split('.');
    final wholePart = parts[0];
    final fractionalPart = parts.length > 1 ? parts[1] : '';

    final combinedDigits = '$wholePart$fractionalPart';
    final unscaled = BigInt.parse(combinedDigits);
    final scale = fractionalPart.length;

    if (mustBePositive && unscaled == BigInt.zero) {
      throw const ValidationException(
        'Work amount must be strictly greater than zero',
      );
    }

    return DecimalQuantity._(
      unscaledValue: unscaled,
      scale: scale,
      rawString: trimmed,
    );
  }

  /// Parses a [num] (int or double) into a [DecimalQuantity].
  factory DecimalQuantity.fromNum(num value, {bool mustBePositive = true}) {
    return DecimalQuantity.parse(
      value.toString(),
      mustBePositive: mustBePositive,
    );
  }

  /// Multiplies this quantity by an integer rate in paisa and applies
  /// half-up rounding to produce an integer paisa result.
  ///
  /// Formula: `earnings_paisa = round_half_up(work_amount × rate_paisa)`
  /// Half-up: if remainder is >= 0.5 paisa, rounds up to the next integer paisa.
  int multiplyByPaisaRate(int ratePaisa) {
    if (ratePaisa < 0) {
      throw const ValidationException('Rate cannot be negative');
    }
    if (ratePaisa == 0 || unscaledValue == BigInt.zero) {
      return 0;
    }

    final rateBigInt = BigInt.from(ratePaisa);
    final product = unscaledValue * rateBigInt;

    if (scale == 0) {
      return product.toInt();
    }

    // Divisor is 10^scale
    var divisor = BigInt.one;
    for (var i = 0; i < scale; i++) {
      divisor *= BigInt.from(10);
    }

    final quotient = product ~/ divisor;
    final remainder = product % divisor;

    // Half-up condition: remainder * 2 >= divisor
    final roundUp = (remainder * BigInt.from(2)) >= divisor;
    final finalResult = roundUp ? quotient + BigInt.one : quotient;

    return finalResult.toInt();
  }

  /// Converts to standard `double` for display or external consumption.
  double toDouble() {
    if (scale == 0) return unscaledValue.toDouble();
    var divisor = 1.0;
    for (var i = 0; i < scale; i++) {
      divisor *= 10.0;
    }
    return unscaledValue.toDouble() / divisor;
  }

  @override
  String toString() => _rawString;

  @override
  int compareTo(DecimalQuantity other) {
    // Normalize both to same scale for comparison
    var a = unscaledValue;
    var b = other.unscaledValue;
    if (scale < other.scale) {
      for (var i = 0; i < other.scale - scale; i++) {
        a *= BigInt.from(10);
      }
    } else if (scale > other.scale) {
      for (var i = 0; i < scale - other.scale; i++) {
        b *= BigInt.from(10);
      }
    }
    return a.compareTo(b);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! DecimalQuantity) return false;
    return compareTo(other) == 0;
  }

  @override
  int get hashCode => toDouble().hashCode;
}
