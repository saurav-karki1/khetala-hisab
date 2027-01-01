/// Base exception class for business and financial domain errors.
abstract class DomainException implements Exception {
  final String message;

  const DomainException(this.message);

  @override
  String toString() => '$runtimeType: $message';
}

/// Thrown when input data fails financial or entity validation rules.
class ValidationException extends DomainException {
  const ValidationException(super.message);
}

/// Thrown when an illegal accounting or monetary operation is attempted.
class FinancialCalculationException extends DomainException {
  const FinancialCalculationException(super.message);
}
