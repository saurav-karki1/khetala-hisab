import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/features/reports/services/worker_statement_pdf_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final pdfService = WorkerStatementPdfService();

  final testHousehold = Household(
    id: 'hh-1',
    name: 'Gita Agro Himalayan Farm',
    ownerUserId: 'owner-1',
    createdAt: DateTime.utc(2026, 1, 1),
  );

  final testWorker = Worker(
    id: 'w-1',
    householdId: 'hh-1',
    clientId: 'client-w-1',
    name: 'Bikram Thapa',
    openingBalance: Money.fromPaisa(50000),
    createdAt: DateTime.utc(2026, 1, 1),
  );

  final testWorkType = WorkType(
    id: 'wt-1',
    householdId: 'hh-1',
    clientId: 'client-wt-1',
    nameEn: 'Tea Picking',
    nameNe: 'चिया टिप्ने',
    unitLabelEn: 'Day',
    unitLabelNe: 'दिन',
    defaultRate: Money.fromPaisa(60000),
    createdAt: DateTime.utc(2026, 1, 1),
  );

  test('generateStatementPdf handles 2 working days', () async {
    final workEntries = List.generate(2, (i) {
      return WorkEntry(
        id: 'we-$i',
        householdId: 'hh-1',
        clientId: 'client-we-$i',
        workerId: 'w-1',
        workTypeId: 'wt-1',
        workDate: DateTime.utc(2026, 1, 1).add(Duration(days: i)),
        attendanceType: AttendanceType.fullDay,
        workAmount: DecimalQuantity.parse('1.0'),
        applicableRate: Money.fromPaisa(60000),
        earnings: Money.fromPaisa(60000),
        earningsSource: EarningsSource.calculated,
        status: WorkEntryStatus.active,
        createdAt: DateTime.utc(2026, 1, 1, 8).add(Duration(days: i)),
        createdBy: 'user-1',
        syncStatus: SyncStatus.synced,
      );
    });

    final statementData = WorkerStatementData(
      household: testHousehold,
      worker: testWorker,
      fromDate: DateTime.utc(2026, 1, 1),
      toDate: DateTime.utc(2026, 1, 2),
      workEntries: workEntries,
      paymentEntries: const [],
      workTypes: {'wt-1': testWorkType},
      openingBalance: Money.fromPaisa(50000),
      totalActiveEarnings: Money.fromPaisa(2 * 60000),
      totalActivePayments: Money.zero,
      closingBalance: Money.fromPaisa(50000 + (2 * 60000)),
      hasPendingConflicts: false,
      generatedAt: DateTime.utc(2026, 1, 3),
    );

    final bytes = await pdfService.generateStatementPdf(statementData);
    expect(bytes, isNotEmpty);
  });

  test('generateStatementPdf handles 30 working days', () async {
    final workEntries = List.generate(30, (i) {
      return WorkEntry(
        id: 'we-$i',
        householdId: 'hh-1',
        clientId: 'client-we-$i',
        workerId: 'w-1',
        workTypeId: 'wt-1',
        workDate: DateTime.utc(2026, 1, 1).add(Duration(days: i)),
        attendanceType: AttendanceType.fullDay,
        workAmount: DecimalQuantity.parse('1.0'),
        applicableRate: Money.fromPaisa(60000),
        earnings: Money.fromPaisa(60000),
        earningsSource: EarningsSource.calculated,
        status: WorkEntryStatus.active,
        createdAt: DateTime.utc(2026, 1, 1, 8).add(Duration(days: i)),
        createdBy: 'user-1',
        syncStatus: SyncStatus.synced,
      );
    });

    final statementData = WorkerStatementData(
      household: testHousehold,
      worker: testWorker,
      fromDate: DateTime.utc(2026, 1, 1),
      toDate: DateTime.utc(2026, 1, 31),
      workEntries: workEntries,
      paymentEntries: const [],
      workTypes: {'wt-1': testWorkType},
      openingBalance: Money.fromPaisa(50000),
      totalActiveEarnings: Money.fromPaisa(30 * 60000),
      totalActivePayments: Money.zero,
      closingBalance: Money.fromPaisa(50000 + (30 * 60000)),
      hasPendingConflicts: false,
      generatedAt: DateTime.utc(2026, 2, 1),
    );

    final bytes = await pdfService.generateStatementPdf(statementData);
    expect(bytes, isNotEmpty);
  });

  test('generateStatementPdf handles 100 working days', () async {
    final workEntries = List.generate(100, (i) {
      return WorkEntry(
        id: 'we-$i',
        householdId: 'hh-1',
        clientId: 'client-we-$i',
        workerId: 'w-1',
        workTypeId: 'wt-1',
        workDate: DateTime.utc(2026, 1, 1).add(Duration(days: i)),
        attendanceType: AttendanceType.fullDay,
        workAmount: DecimalQuantity.parse('1.0'),
        applicableRate: Money.fromPaisa(60000),
        earnings: Money.fromPaisa(60000),
        earningsSource: EarningsSource.calculated,
        status: WorkEntryStatus.active,
        createdAt: DateTime.utc(2026, 1, 1, 8).add(Duration(days: i)),
        createdBy: 'user-1',
        syncStatus: SyncStatus.synced,
      );
    });

    final statementData = WorkerStatementData(
      household: testHousehold,
      worker: testWorker,
      fromDate: DateTime.utc(2026, 1, 1),
      toDate: DateTime.utc(2026, 4, 15),
      workEntries: workEntries,
      paymentEntries: const [],
      workTypes: {'wt-1': testWorkType},
      openingBalance: Money.fromPaisa(50000),
      totalActiveEarnings: Money.fromPaisa(100 * 60000),
      totalActivePayments: Money.zero,
      closingBalance: Money.fromPaisa(50000 + (100 * 60000)),
      hasPendingConflicts: false,
      generatedAt: DateTime.utc(2026, 4, 16),
    );

    final bytes = await pdfService.generateStatementPdf(statementData);
    expect(bytes, isNotEmpty);
  });

  test('generateStatementPdf handles 200+ working days and payments', () async {
    final workEntries = List.generate(250, (i) {
      return WorkEntry(
        id: 'we-$i',
        householdId: 'hh-1',
        clientId: 'client-we-$i',
        workerId: 'w-1',
        workTypeId: 'wt-1',
        workDate: DateTime.utc(2026, 1, 1).add(Duration(days: i)),
        attendanceType: AttendanceType.fullDay,
        workAmount: DecimalQuantity.parse('1.0'),
        applicableRate: Money.fromPaisa(60000),
        earnings: Money.fromPaisa(60000),
        earningsSource: EarningsSource.calculated,
        status: WorkEntryStatus.active,
        createdAt: DateTime.utc(2026, 1, 1, 8).add(Duration(days: i)),
        createdBy: 'user-1',
        syncStatus: SyncStatus.synced,
      );
    });

    final paymentEntries = List.generate(60, (i) {
      return PaymentEntry(
        id: 'pe-$i',
        householdId: 'hh-1',
        clientId: 'client-pe-$i',
        workerId: 'w-1',
        paymentDate: DateTime.utc(2026, 1, 1).add(Duration(days: i * 4)),
        paymentType: PaymentType.payment,
        amount: Money.fromPaisa(200000),
        status: PaymentEntryStatus.active,
        createdAt: DateTime.utc(2026, 1, 1, 18).add(Duration(days: i * 4)),
        createdBy: 'user-1',
        syncStatus: SyncStatus.synced,
      );
    });

    final statementData = WorkerStatementData(
      household: testHousehold,
      worker: testWorker,
      fromDate: DateTime.utc(2026, 1, 1),
      toDate: DateTime.utc(2026, 9, 1),
      workEntries: workEntries,
      paymentEntries: paymentEntries,
      workTypes: {'wt-1': testWorkType},
      openingBalance: Money.fromPaisa(50000),
      totalActiveEarnings: Money.fromPaisa(250 * 60000),
      totalActivePayments: Money.fromPaisa(60 * 200000),
      closingBalance: Money.fromPaisa(50000 + (250 * 60000) - (60 * 200000)),
      hasPendingConflicts: false,
      generatedAt: DateTime.utc(2026, 9, 15),
    );

    final bytes = await pdfService.generateStatementPdf(statementData);
    expect(bytes, isNotEmpty);
  });
}
