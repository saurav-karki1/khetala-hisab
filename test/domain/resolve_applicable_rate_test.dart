import 'package:flutter_test/flutter_test.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_rate_override.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/resolve_applicable_rate.dart';

void main() {
  const resolveRate = ResolveApplicableRate();

  final teaPickingType = WorkType(
    id: 'work_type_tea_picking',
    householdId: 'household_1',
    nameEn: 'Tea Picking',
    nameNe: 'चिया टिप्ने',
    defaultRate: const Money.fromPaisa(30), // 30 paisa per kg
    unitLabelEn: 'kg',
    unitLabelNe: 'किलो',
    clientId: 'client_1',
  );

  final potatoPlantingType = WorkType(
    id: 'work_type_potato',
    householdId: 'household_1',
    nameEn: 'Potato Planting',
    nameNe: 'आलु रोप्ने',
    defaultRate: Money.fromRupees(600), // 600 rupees per day
    unitLabelEn: 'day',
    unitLabelNe: 'दिन',
    clientId: 'client_2',
  );

  final overrides = [
    // Worker 1 has bounded override for tea picking (35 paisa/kg during Spring)
    WorkerRateOverride(
      id: 'override_1',
      workerId: 'worker_1',
      workTypeId: 'work_type_tea_picking',
      rate: const Money.fromPaisa(35),
      effectiveFrom: DateTime.utc(2026, 3, 1),
      effectiveTo: DateTime.utc(2026, 5, 31),
      clientId: 'client_3',
    ),
    // Worker 2 has open-ended override for potato planting (650 rupees/day)
    WorkerRateOverride(
      id: 'override_2',
      workerId: 'worker_2',
      workTypeId: 'work_type_potato',
      rate: Money.fromRupees(650),
      effectiveFrom: DateTime.utc(2026, 4, 1),
      effectiveTo: null,
      clientId: 'client_4',
    ),
  ];

  group('ResolveApplicableRate', () {
    test('Returns default rate when worker has no override', () {
      final rate = resolveRate.execute(
        workType: teaPickingType,
        overrides: overrides,
        workerId: 'worker_unregistered',
        workDate: DateTime.utc(2026, 3, 15),
      );

      expect(rate.inPaisa, 30);
    });

    test('Returns override rate when within effective date range', () {
      final rate = resolveRate.execute(
        workType: teaPickingType,
        overrides: overrides,
        workerId: 'worker_1',
        workDate: DateTime.utc(2026, 3, 15),
      );

      expect(rate.inPaisa, 35);
    });

    test('Falls back to default rate before effectiveFrom date', () {
      final rate = resolveRate.execute(
        workType: teaPickingType,
        overrides: overrides,
        workerId: 'worker_1',
        workDate: DateTime.utc(2026, 2, 28),
      );

      expect(rate.inPaisa, 30);
    });

    test('Falls back to default rate after effectiveTo date', () {
      final rate = resolveRate.execute(
        workType: teaPickingType,
        overrides: overrides,
        workerId: 'worker_1',
        workDate: DateTime.utc(2026, 6, 1),
      );

      expect(rate.inPaisa, 30);
    });

    test('Applies open-ended override on or after effectiveFrom date', () {
      final rate = resolveRate.execute(
        workType: potatoPlantingType,
        overrides: overrides,
        workerId: 'worker_2',
        workDate: DateTime.utc(2026, 10, 1),
      );

      expect(rate.inPaisa, 65000);
      expect(rate.inRupees, 650);
    });

    test('Does not cross-apply override of a different work type', () {
      final rate = resolveRate.execute(
        workType: potatoPlantingType,
        overrides: overrides,
        workerId: 'worker_1', // Worker 1 has override for tea, NOT potato
        workDate: DateTime.utc(2026, 3, 15),
      );

      expect(rate.inPaisa, 60000); // Potato default rate
    });
  });
}
