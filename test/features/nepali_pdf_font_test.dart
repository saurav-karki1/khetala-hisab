import 'package:flutter_test/flutter_test.dart';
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

void main() {
  test('WorkerStatementPdfService automatically loads Noto Sans Devanagari and renders Nepali notes', () async {
    final pdfService = WorkerStatementPdfService();

    final testHousehold = Household(
      id: 'hh-np-1',
      name: 'गीता एग्रो फार्म (Gita Agro Farm)',
      ownerUserId: 'owner-np-1',
      createdAt: DateTime.utc(2026, 1, 1),
    );

    final testWorker = Worker(
      id: 'w-np-1',
      householdId: 'hh-np-1',
      clientId: 'client-w-np-1',
      name: 'राम बहादुर थापा (Ram Bahadur Thapa)',
      openingBalance: Money.zero,
      createdAt: DateTime.utc(2026, 1, 1),
    );

    final testWorkType = WorkType(
      id: 'wt-np-1',
      householdId: 'hh-np-1',
      clientId: 'client-wt-np-1',
      nameEn: 'Rice Planting',
      nameNe: 'रोपाईं',
      unitLabelEn: 'Day',
      unitLabelNe: 'दिन',
      defaultRate: Money.fromPaisa(60000),
      createdAt: DateTime.utc(2026, 1, 1),
    );

    final workEntries = <WorkEntry>[
      WorkEntry(
        id: 'we-np-1',
        householdId: 'hh-np-1',
        clientId: 'client-we-np-1',
        workerId: 'w-np-1',
        workTypeId: 'wt-np-1',
        workDate: DateTime.utc(2026, 8, 15),
        attendanceType: AttendanceType.fullDay,
        workAmount: DecimalQuantity.fromInt(1),
        applicableRate: Money.fromPaisa(60000),
        earnings: Money.fromPaisa(60000),
        earningsSource: EarningsSource.calculated,
        notes: '३ घण्टा काम, बिहान आएको',
        status: WorkEntryStatus.active,
        createdBy: 'owner-np-1',
        syncStatus: SyncStatus.synced,
        createdAt: DateTime.utc(2026, 8, 15),
        updatedAt: DateTime.utc(2026, 8, 15),
      ),
      WorkEntry(
        id: 'we-np-2',
        householdId: 'hh-np-1',
        clientId: 'client-we-np-2',
        workerId: 'w-np-1',
        workTypeId: 'wt-np-1',
        workDate: DateTime.utc(2026, 8, 16),
        attendanceType: AttendanceType.manual,
        workAmount: DecimalQuantity.fromInt(1),
        applicableRate: Money.fromPaisa(100000),
        earnings: Money.fromPaisa(150000),
        earningsSource: EarningsSource.manualOverride,
        notes: 'दिउँसो १ बजे आएर काम सकेको',
        status: WorkEntryStatus.active,
        createdBy: 'owner-np-1',
        syncStatus: SyncStatus.synced,
        createdAt: DateTime.utc(2026, 8, 16),
        updatedAt: DateTime.utc(2026, 8, 16),
      ),
      WorkEntry(
        id: 'we-np-3',
        householdId: 'hh-np-1',
        clientId: 'client-we-np-3',
        workerId: 'w-np-1',
        workTypeId: 'wt-np-1',
        workDate: DateTime.utc(2026, 8, 17),
        attendanceType: AttendanceType.fullDay,
        workAmount: DecimalQuantity.fromInt(1),
        applicableRate: Money.fromPaisa(60000),
        earnings: Money.fromPaisa(60000),
        earningsSource: EarningsSource.calculated,
        notes: null,
        status: WorkEntryStatus.voided,
        voidReason: 'भुलवश दोहोरो प्रविष्टि भएको',
        createdBy: 'owner-np-1',
        syncStatus: SyncStatus.synced,
        createdAt: DateTime.utc(2026, 8, 17),
        updatedAt: DateTime.utc(2026, 8, 17),
      ),
    ];

    final paymentEntries = <PaymentEntry>[
      PaymentEntry(
        id: 'pe-np-1',
        householdId: 'hh-np-1',
        clientId: 'client-pe-np-1',
        workerId: 'w-np-1',
        paymentDate: DateTime.utc(2026, 8, 16),
        amount: Money.fromPaisa(100000),
        paymentType: PaymentType.payment,
        notes: 'दसैं खर्च अग्रिम भुक्तानी',
        status: PaymentEntryStatus.active,
        createdBy: 'owner-np-1',
        syncStatus: SyncStatus.synced,
        createdAt: DateTime.utc(2026, 8, 16),
        updatedAt: DateTime.utc(2026, 8, 16),
      ),
    ];

    final data = WorkerStatementData(
      household: testHousehold,
      worker: testWorker,
      fromDate: DateTime.utc(2026, 8, 1),
      toDate: DateTime.utc(2026, 8, 30),
      workEntries: workEntries,
      paymentEntries: paymentEntries,
      workTypes: {'wt-np-1': testWorkType},
      openingBalance: Money.zero,
      totalActiveEarnings: Money.fromPaisa(210000),
      totalActivePayments: Money.fromPaisa(100000),
      closingBalance: Money.fromPaisa(110000),
      hasPendingConflicts: false,
      generatedAt: DateTime.utc(2026, 8, 31),
    );

    final pdfBytes = await pdfService.generateStatementPdf(data);
    expect(pdfBytes, isNotEmpty);
    expect(pdfBytes.length, greaterThan(15000));
  });
}
