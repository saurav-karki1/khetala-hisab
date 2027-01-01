import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/features/workers/widgets/worker_work_ledger_view.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

void main() {
  group('WorkerWorkLedgerView & MonthLedgerGroup Unit & Widget Tests', () {
    final now = DateTime.now().toUtc();

    final workTypePotato = WorkType(
      id: 'wt-potato',
      householdId: 'hh-01',
      nameEn: 'Potato Digging',
      nameNe: 'आलु खन्ने',
      defaultRate: Money.fromRupees(700),
      unitLabelEn: 'day',
      unitLabelNe: 'दिन',
      createdAt: now,
      updatedAt: now,
      syncStatus: SyncStatus.synced,
      clientId: 'c-wt-potato',
    );

    final workTypeRice = WorkType(
      id: 'wt-rice',
      householdId: 'hh-01',
      nameEn: 'Rice Planting',
      nameNe: 'धान रोप्ने',
      defaultRate: Money.fromRupees(800),
      unitLabelEn: 'day',
      unitLabelNe: 'दिन',
      createdAt: now,
      updatedAt: now,
      syncStatus: SyncStatus.synced,
      clientId: 'c-wt-rice',
    );

    final workTypeJungle = WorkType(
      id: 'wt-jungle',
      householdId: 'hh-01',
      nameEn: 'Jungle Clearance',
      nameNe: 'जङ्गल फडानी',
      defaultRate: Money.fromRupees(900),
      unitLabelEn: 'day',
      unitLabelNe: 'दिन',
      createdAt: now,
      updatedAt: now,
      syncStatus: SyncStatus.synced,
      clientId: 'c-wt-jungle',
    );

    final workTypeMap = {
      workTypePotato.id: workTypePotato,
      workTypeRice.id: workTypeRice,
      workTypeJungle.id: workTypeJungle,
    };

    // Construct test dates spanning across 2 Nepali BS months
    // Both 2026-10-20 AD and 2026-10-25 AD are in Kartik 2083 BS
    // 2026-11-20 AD is in Mangsir 2083 BS
    final dateKartik1 = DateTime.utc(2026, 10, 20);
    final dateKartik2 = DateTime.utc(2026, 10, 25);
    final dateMangsir1 = DateTime.utc(2026, 11, 20);

    test(
      'groupEntriesByBsMonth groups chronologically by BS month with monthly totals',
      () {
        final entries = [
          WorkEntry(
            id: 'we-01',
            householdId: 'hh-01',
            workerId: 'w-01',
            workTypeId: 'wt-potato',
            workDate: dateKartik1,
            applicableRate: Money.fromRupees(700),
            workAmount: DecimalQuantity.parse('1.0'),
            earnings: Money.fromRupees(700),
            earningsSource: EarningsSource.calculated,
            attendanceType: AttendanceType.fullDay,
            notes: 'Morning shift',
            status: WorkEntryStatus.active,
            createdAt: dateKartik1,
            createdBy: 'user',
            updatedAt: dateKartik1,
            syncStatus: SyncStatus.synced,
            clientId: 'c-we-01',
          ),
          WorkEntry(
            id: 'we-02',
            householdId: 'hh-01',
            workerId: 'w-01',
            workTypeId: 'wt-rice',
            workDate: dateKartik2,
            applicableRate: Money.fromRupees(800),
            workAmount: DecimalQuantity.parse('1.5'),
            earnings: Money.fromRupees(1200),
            earningsSource: EarningsSource.calculated,
            attendanceType: AttendanceType.fullDay,
            status: WorkEntryStatus.active,
            createdAt: dateKartik2,
            createdBy: 'user',
            updatedAt: dateKartik2,
            syncStatus: SyncStatus.synced,
            clientId: 'c-we-02',
          ),
          WorkEntry(
            id: 'we-03',
            householdId: 'hh-01',
            workerId: 'w-01',
            workTypeId: 'wt-jungle',
            workDate: dateMangsir1,
            applicableRate: Money.fromRupees(900),
            workAmount: DecimalQuantity.parse('2.0'),
            earnings: Money.fromRupees(1800),
            earningsSource: EarningsSource.calculated,
            attendanceType: AttendanceType.fullDay,
            status: WorkEntryStatus.active,
            createdAt: dateMangsir1,
            createdBy: 'user',
            updatedAt: dateMangsir1,
            syncStatus: SyncStatus.synced,
            clientId: 'c-we-03',
          ),
        ];

        final groups = WorkerWorkLedgerView.groupEntriesByBsMonth(
          entries,
          languageCode: 'ne',
        );

        // Expect 2 distinct month groups
        expect(groups, hasLength(2));

        // Newest month group first (Mangsir 2083)
        final mangsirGroup = groups.first;
        expect(mangsirGroup.entries, hasLength(1));
        expect(mangsirGroup.totalEarnings.inPaisa, equals(180000)); // 1800 NPR
        expect(mangsirGroup.totalQuantity, equals(2.0));
        expect(mangsirGroup.activeRecordsCount, equals(1));

        // Second month group (Kartik 2083)
        final kartikGroup = groups[1];
        expect(kartikGroup.entries, hasLength(2));
        // Entries inside group sorted newest first: we-02 (Oct 20) before we-01 (Oct 15)
        expect(kartikGroup.entries.first.id, equals('we-02'));
        expect(kartikGroup.entries[1].id, equals('we-01'));
        // Monthly total: 700 + 1200 = 1900 NPR
        expect(kartikGroup.totalEarnings.inPaisa, equals(190000));
        expect(kartikGroup.totalQuantity, equals(2.5));
        expect(kartikGroup.activeRecordsCount, equals(2));
      },
    );

    test(
      'groupEntriesByBsMonth excludes voided entries from monthly active totals',
      () {
        final entries = [
          WorkEntry(
            id: 'we-active',
            householdId: 'hh-01',
            workerId: 'w-01',
            workTypeId: 'wt-potato',
            workDate: dateKartik1,
            applicableRate: Money.fromRupees(700),
            workAmount: DecimalQuantity.parse('1.0'),
            earnings: Money.fromRupees(700),
            earningsSource: EarningsSource.calculated,
            attendanceType: AttendanceType.fullDay,
            status: WorkEntryStatus.active,
            createdAt: dateKartik1,
            createdBy: 'user',
            updatedAt: dateKartik1,
            syncStatus: SyncStatus.synced,
            clientId: 'c-we-act',
          ),
          WorkEntry(
            id: 'we-voided',
            householdId: 'hh-01',
            workerId: 'w-01',
            workTypeId: 'wt-rice',
            workDate: dateKartik2,
            applicableRate: Money.fromRupees(800),
            workAmount: DecimalQuantity.parse('1.0'),
            earnings: Money.fromRupees(800),
            earningsSource: EarningsSource.calculated,
            attendanceType: AttendanceType.fullDay,
            status: WorkEntryStatus.voided,
            voidReason: 'Mistake entry',
            createdAt: dateKartik2,
            createdBy: 'user',
            updatedAt: dateKartik2,
            syncStatus: SyncStatus.synced,
            clientId: 'c-we-void',
          ),
        ];

        final groups = WorkerWorkLedgerView.groupEntriesByBsMonth(
          entries,
          languageCode: 'ne',
        );

        expect(groups, hasLength(1));
        final group = groups.first;
        expect(group.entries, hasLength(2)); // both preserved in history
        // Total earnings only includes active entry (700 NPR)
        expect(group.totalEarnings.inPaisa, equals(70000));
        expect(group.totalQuantity, equals(1.0));
        expect(group.activeRecordsCount, equals(1));
      },
    );

    testWidgets(
      'WorkerWorkLedgerView displays task name, monthly totals, and details sheet',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final entry = WorkEntry(
          id: 'we-01',
          householdId: 'hh-01',
          workerId: 'w-01',
          workTypeId: 'wt-potato',
          workDate: dateKartik1,
          applicableRate: Money.fromRupees(700),
          workAmount: DecimalQuantity.parse('2.0'),
          earnings: Money.fromRupees(1400),
          earningsSource: EarningsSource.calculated,
          attendanceType: AttendanceType.fullDay,
          notes: 'Deep field plowing',
          status: WorkEntryStatus.active,
          createdAt: dateKartik1,
          createdBy: 'user',
          updatedAt: dateKartik1,
          syncStatus: SyncStatus.synced,
          clientId: 'c-we-01',
        );

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('ne'),
            home: Scaffold(
              body: WorkerWorkLedgerView(
                entries: [entry],
                workTypeMap: workTypeMap,
                workerName: 'Ram Bahadur',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Verify actual task description is clearly visible in the ledger row
        expect(find.text('आलु खन्ने'), findsOneWidget);

        // 2. Verify monthly total and quantity are displayed
        expect(find.textContaining('२ दिन काम'), findsOneWidget);
        expect(find.text('रू 1,400'), findsWidgets);

        // 3. Tap ledger row to open details bottom sheet
        await tester.tap(find.text('आलु खन्ने'));
        await tester.pumpAndSettle();

        // 4. Verify bottom sheet displays full auditable details
        expect(find.text('कामको विवरण'), findsWidgets);
        expect(find.text('Ram Bahadur'), findsOneWidget);
        expect(find.text('Deep field plowing'), findsOneWidget);
        expect(
          find.text('रद्द गर्नुहोस्'),
          findsOneWidget,
        ); // Void option available
      },
    );

    testWidgets(
      'WorkerWorkLedgerView renders clear empty state when no entries exist',
      (WidgetTester tester) async {
        bool recordWorkTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            home: Scaffold(
              body: WorkerWorkLedgerView(
                entries: const [],
                workTypeMap: workTypeMap,
                workerName: 'Hari Prasad',
                onRecordWork: () => recordWorkTapped = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('No work records recorded for this worker.'),
          findsOneWidget,
        );
        expect(find.text('Record Work'), findsOneWidget);

        await tester.tap(find.text('Record Work'));
        await tester.pumpAndSettle();
        expect(recordWorkTapped, isTrue);
      },
    );
  });
}
