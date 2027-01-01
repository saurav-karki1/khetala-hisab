import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_rate_override.dart';

/// Usecase to resolve the applicable rate for a worker and work type on a given date.
///
/// If an active [WorkerRateOverride] matches the worker and work type on [workDate],
/// the override rate is returned. Otherwise, the [WorkType.defaultRate] is returned.
class ResolveApplicableRate {
  const ResolveApplicableRate();

  Money execute({
    required WorkType workType,
    required Iterable<WorkerRateOverride> overrides,
    required String workerId,
    required DateTime workDate,
  }) {
    for (final override in overrides) {
      if (override.workerId == workerId &&
          override.workTypeId == workType.id &&
          override.isEffectiveOn(workDate)) {
        return override.rate;
      }
    }

    return workType.defaultRate;
  }
}
