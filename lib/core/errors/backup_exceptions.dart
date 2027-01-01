/// Errors specific to the backup and restore subsystem.
library;

import 'package:digital_khetala_hisab_kitab/core/errors/failures.dart';

/// Thrown when a backup file fails integrity or schema validation.
class BackupValidationException extends DomainException {
  const BackupValidationException(super.message);
}

/// Thrown when an import is rejected to protect existing financial records.
class ImportProtectionException extends DomainException {
  const ImportProtectionException(super.message);
}
