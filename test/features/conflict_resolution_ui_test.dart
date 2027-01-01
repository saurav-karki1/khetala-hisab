import 'package:digital_khetala_hisab_kitab/data/services/conflict_resolution_service.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/features/conflicts/screens/conflict_resolution_screen.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeConflictResolutionService implements ConflictResolutionService {
  final List<ConflictItem> items;
  bool resolveCalled = false;
  ConflictItem? lastResolvedItem;
  ConflictResolutionChoice? lastChoice;

  FakeConflictResolutionService(this.items);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<List<ConflictItem>> getPendingConflicts(String householdId) async {
    return items;
  }

  @override
  Future<void> resolveConflict({
    required ConflictItem item,
    required ConflictResolutionChoice choice,
    required String resolvedBy,
  }) async {
    resolveCalled = true;
    lastResolvedItem = item;
    lastChoice = choice;
  }
}

void main() {
  const testHouseholdId = 'test-household-conflicts';

  Widget createWidgetUnderTest({
    required FakeConflictResolutionService service,
    List<ConflictItem> initialConflicts = const [],
  }) {
    return ProviderScope(
      overrides: [
        activeHouseholdIdProvider.overrideWith((ref) => testHouseholdId),
        conflictResolutionServiceProvider.overrideWithValue(service),
        pendingConflictsProvider.overrideWith((ref) async => initialConflicts),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ConflictResolutionScreen(),
      ),
    );
  }

  group('ConflictResolutionScreen UI', () {
    testWidgets('displays empty state when no conflicts are pending', (
      tester,
    ) async {
      final fakeService = FakeConflictResolutionService([]);

      await tester.pumpWidget(
        createWidgetUnderTest(service: fakeService, initialConflicts: []),
      );
      await tester.pumpAndSettle();

      expect(find.text('Conflict Resolution'), findsOneWidget);
      expect(find.text('No Pending Conflicts'), findsOneWidget);
      expect(
        find.text(
          'All financial records and settings are fully reconciled across your devices.',
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    });

    testWidgets(
      'displays conflict card with side-by-side comparison and resolves on confirmation',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final testConflict = ConflictItem(
          id: 'we-conf-01',
          clientId: 'client-we-01',
          householdId: testHouseholdId,
          entityType: ConflictEntityType.workEntry,
          title: 'Work Record (we-conf-)',
          localSummary: 'Status: active',
          remoteSummary: 'Status: voided (Mistaken entry)',
          localData: const {'status': 'active'},
          remoteData: const {
            'status': 'voided',
            'voidReason': 'Mistaken entry',
          },
        );

        final fakeService = FakeConflictResolutionService([testConflict]);

        await tester.pumpWidget(
          createWidgetUnderTest(
            service: fakeService,
            initialConflicts: [testConflict],
          ),
        );
        await tester.pumpAndSettle();

        // Verify Header and comparison views
        expect(find.text('Work Record (we-conf-)'), findsOneWidget);
        expect(find.text('ID: client-we-01'), findsOneWidget);
        expect(find.text('This Phone'), findsOneWidget);
        expect(find.text('Status: active'), findsOneWidget);
        expect(find.text('Cloud / Other Phone'), findsOneWidget);
        expect(find.text('Status: voided (Mistaken entry)'), findsOneWidget);

        // Verify action buttons
        final keepLocalBtn = find.text("Keep This Phone's Version");
        final applyCloudBtn = find.text('Apply Cloud Version');
        expect(keepLocalBtn, findsOneWidget);
        expect(applyCloudBtn, findsOneWidget);

        // Tap Apply Cloud Version
        await tester.tap(applyCloudBtn);
        await tester.pumpAndSettle();

        // Verify confirmation dialog appears
        expect(find.text('Confirm Choice'), findsOneWidget);
        expect(
          find.text(
            'Are you sure? This choice will be logged in the audit trail and synced across devices.',
          ),
          findsOneWidget,
        );

        // Tap Confirm
        final confirmBtn = find.widgetWithText(FilledButton, 'Confirm');
        await tester.tap(confirmBtn);
        await tester.pumpAndSettle();

        // Verify service was called with applyRemote
        expect(fakeService.resolveCalled, isTrue);
        expect(fakeService.lastChoice, ConflictResolutionChoice.applyRemote);
        expect(fakeService.lastResolvedItem?.id, 'we-conf-01');

        // Verify SnackBar message appears
        expect(find.text('Conflict resolved successfully.'), findsOneWidget);
      },
    );
  });
}
