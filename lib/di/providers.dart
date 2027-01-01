/// Riverpod dependency injection providers for Digital Khetala Hisab-Kitab.
///
/// Provides the singleton [AppDatabase], all DAOs, repositories, and reactive
/// streams. Widgets must never import Drift or DAO classes directly — they use
/// these providers to access data.
///
/// Architecture:
///  - [appDatabaseProvider] — singleton in-memory OR on-disk DB, disposed on
///    widget-tree teardown.
///  - Low-level DAO providers — each provider returns the DAO backed by the
///    singleton database.
///  - [workerLedgerRepositoryProvider] — wires DAOs to the repository layer.
///  - Reactive stream providers — expose live streams for UI consumption via
///    Drift's `watch()` methods.
///  - One-shot `FutureProvider`s — for balance and history, driven by IDs.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter/material.dart' show Locale, ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:go_router/go_router.dart';
import 'package:digital_khetala_hisab_kitab/core/navigation/app_router.dart';
import 'package:digital_khetala_hisab_kitab/core/services/app_settings_service.dart';
import 'package:digital_khetala_hisab_kitab/core/services/device_id_service.dart';
import 'package:digital_khetala_hisab_kitab/core/services/notification_service.dart';
import 'package:digital_khetala_hisab_kitab/data/auth/firebase_auth_repository.dart';
import 'package:digital_khetala_hisab_kitab/data/auth/stub_auth_repository.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/sync_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_pull_service.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_sync_service.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/remote_sync_client.dart';
import 'package:digital_khetala_hisab_kitab/data/services/cloud_household_recovery_service.dart';
import 'package:digital_khetala_hisab_kitab/data/services/conflict_resolution_service.dart';
import 'package:digital_khetala_hisab_kitab/data/services/household_binding_service.dart';
import 'package:digital_khetala_hisab_kitab/data/services/sync_coordinator.dart';
import 'package:digital_khetala_hisab_kitab/features/reports/services/worker_statement_pdf_service.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_metadata.dart';
import 'package:digital_khetala_hisab_kitab/domain/repositories/auth_repository.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/audit_event_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/payment_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/produce_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/rate_override_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_entry_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/work_type_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/worker_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/repositories/worker_ledger_repository.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery_item.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_merchant.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_installment.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_settlement.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_balance.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_rate_override.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/calculate_worker_balance.dart';

// ---------------------------------------------------------------------------
// DATABASE — singleton, lifecycle managed by Riverpod
// ---------------------------------------------------------------------------

/// Asynchronously constructs the on-disk [AppDatabase] using the application's
/// document directory. The database is created once and kept alive as long as
/// there is at least one listener.
///
/// Override with [AppDatabase.inMemory()] in tests:
/// ```dart
/// final container = ProviderContainer(overrides: [
///   appDatabaseProvider.overrideWith((ref) async => AppDatabase.inMemory()),
/// ]);
/// ```
final appDatabaseProvider = FutureProvider<AppDatabase>((ref) async {
  final dir = await getApplicationDocumentsDirectory();
  final dbFile = File(p.join(dir.path, 'khetala.sqlite'));
  final db = AppDatabase.onDisk(dbFile);

  // Dispose the database connection when the provider is unmounted.
  ref.onDispose(db.close);

  return db;
});

// ---------------------------------------------------------------------------
// DAO PROVIDERS — thin wrappers; each depends on [appDatabaseProvider]
// ---------------------------------------------------------------------------

/// Provides [HouseholdDao] backed by the singleton database.
final householdDaoProvider = Provider<HouseholdDao>((ref) {
  final dbAsync = ref.watch(appDatabaseProvider);
  return dbAsync.when(
    data: HouseholdDao.new,
    loading: () => throw StateError('Database not yet ready'),
    error: (e, _) => throw StateError('Database failed: $e'),
  );
});

/// Provides [WorkerDao] backed by the singleton database.
final workerDaoProvider = Provider<WorkerDao>((ref) {
  final dbAsync = ref.watch(appDatabaseProvider);
  return dbAsync.when(
    data: WorkerDao.new,
    loading: () => throw StateError('Database not yet ready'),
    error: (e, _) => throw StateError('Database failed: $e'),
  );
});

/// Provides [WorkTypeDao] backed by the singleton database.
final workTypeDaoProvider = Provider<WorkTypeDao>((ref) {
  final dbAsync = ref.watch(appDatabaseProvider);
  return dbAsync.when(
    data: WorkTypeDao.new,
    loading: () => throw StateError('Database not yet ready'),
    error: (e, _) => throw StateError('Database failed: $e'),
  );
});

/// Provides [RateOverrideDao] backed by the singleton database.
final rateOverrideDaoProvider = Provider<RateOverrideDao>((ref) {
  final dbAsync = ref.watch(appDatabaseProvider);
  return dbAsync.when(
    data: RateOverrideDao.new,
    loading: () => throw StateError('Database not yet ready'),
    error: (e, _) => throw StateError('Database failed: $e'),
  );
});

/// Provides [WorkEntryDao] backed by the singleton database.
final workEntryDaoProvider = Provider<WorkEntryDao>((ref) {
  final dbAsync = ref.watch(appDatabaseProvider);
  return dbAsync.when(
    data: WorkEntryDao.new,
    loading: () => throw StateError('Database not yet ready'),
    error: (e, _) => throw StateError('Database failed: $e'),
  );
});

/// Provides [PaymentEntryDao] backed by the singleton database.
final paymentEntryDaoProvider = Provider<PaymentEntryDao>((ref) {
  final dbAsync = ref.watch(appDatabaseProvider);
  return dbAsync.when(
    data: PaymentEntryDao.new,
    loading: () => throw StateError('Database not yet ready'),
    error: (e, _) => throw StateError('Database failed: $e'),
  );
});

/// Provides [ProduceDao] backed by the singleton database.
final produceDaoProvider = Provider<ProduceDao>((ref) {
  final dbAsync = ref.watch(appDatabaseProvider);
  return dbAsync.when(
    data: ProduceDao.new,
    loading: () => throw StateError('Database not yet ready'),
    error: (e, _) => throw StateError('Database failed: $e'),
  );
});

/// Provides [AuditEventDao] backed by the singleton database.
final auditEventDaoProvider = Provider<AuditEventDao>((ref) {
  final dbAsync = ref.watch(appDatabaseProvider);
  return dbAsync.when(
    data: AuditEventDao.new,
    loading: () => throw StateError('Database not yet ready'),
    error: (e, _) => throw StateError('Database failed: $e'),
  );
});

/// Provides [HouseholdBindingService] backed by the singleton database.
final householdBindingServiceProvider = Provider<HouseholdBindingService>((
  ref,
) {
  final dbAsync = ref.watch(appDatabaseProvider);
  return dbAsync.when(
    data: (db) => HouseholdBindingService(db: db),
    loading: () => throw StateError('Database not yet ready'),
    error: (e, _) => throw StateError('Database failed: $e'),
  );
});

/// Provides [SyncDao] backed by the singleton database.
final syncDaoProvider = Provider<SyncDao>((ref) {
  final dbAsync = ref.watch(appDatabaseProvider);
  return dbAsync.when(
    data: SyncDao.new,
    loading: () => throw StateError('Database not yet ready'),
    error: (e, _) => throw StateError('Database failed: $e'),
  );
});

/// Provides the persistent [DeviceIdService].
final deviceIdServiceProvider = Provider<DeviceIdService>((ref) {
  return DeviceIdService();
});

/// Provides the remote sync client (backed by Firestore in production).
final remoteSyncClientProvider = Provider<RemoteSyncClient>((ref) {
  return FirestoreRemoteSyncClient();
});

/// Provides the remote pull client (backed by Firestore in production).
final remotePullClientProvider = Provider<RemotePullClient>((ref) {
  return FirestoreRemotePullClient();
});

/// Provides [FirestoreSyncService] backed by [SyncDao], [RemoteSyncClient], and [DeviceIdService].
final firestoreSyncServiceProvider = Provider<FirestoreSyncService>((ref) {
  final syncDao = ref.watch(syncDaoProvider);
  final remoteClient = ref.watch(remoteSyncClientProvider);
  final deviceIdService = ref.watch(deviceIdServiceProvider);
  return FirestoreSyncService(
    syncDao: syncDao,
    remoteClient: remoteClient,
    deviceIdService: deviceIdService,
  );
});

/// Provides [FirestorePullService] backed by [SyncDao], [DeviceIdService], and [RemotePullClient].
final firestorePullServiceProvider = Provider<FirestorePullService>((ref) {
  final syncDao = ref.watch(syncDaoProvider);
  final deviceIdService = ref.watch(deviceIdServiceProvider);
  final remoteClient = ref.watch(remotePullClientProvider);
  return FirestorePullService(
    syncDao: syncDao,
    deviceIdService: deviceIdService,
    remoteClient: remoteClient,
  );
});

/// Provides [SyncCoordinator] for connectivity-based and manual sync coordination.
final syncCoordinatorProvider = Provider<SyncCoordinator>((ref) {
  final syncService = ref.watch(firestoreSyncServiceProvider);
  final pullService = ref.watch(firestorePullServiceProvider);
  final householdDao = ref.watch(householdDaoProvider);
  final coordinator = SyncCoordinator(
    syncService: syncService,
    pullService: pullService,
    connectivity: Connectivity(),
    getCurrentUser: () => ref.read(currentUserProvider),
    getHousehold: (id) => householdDao.getHouseholdById(id),
    recoveryService: ref.watch(cloudHouseholdRecoveryServiceProvider),
  );

  coordinator.initialize(() => ref.read(activeHouseholdIdProvider));
  ref.onDispose(coordinator.dispose);
  return coordinator;
});

/// Streams synchronization metadata for a household and device.
final syncMetadataStreamProvider = StreamProvider.autoDispose
    .family<SyncMetadata?, ({String householdId, String deviceId})>((
      ref,
      params,
    ) {
      final syncDao = ref.watch(syncDaoProvider);
      return syncDao.watchSyncMetadata(params.householdId, params.deviceId);
    });

/// Provides the [CloudHouseholdRecoveryService] for multi-device restore and cloud discovery.
final cloudHouseholdRecoveryServiceProvider =
    Provider<CloudHouseholdRecoveryService>((ref) {
      final syncDao = ref.watch(syncDaoProvider);
      final remotePullClient = ref.watch(remotePullClientProvider);
      return CloudHouseholdRecoveryService(
        db: syncDao.db,
        syncDao: syncDao,
        remotePullClient: remotePullClient,
      );
    });

/// Discovers cloud households for the currently signed-in user.
final cloudHouseholdsProvider =
    FutureProvider.autoDispose<List<CloudHouseholdInfo>>((ref) async {
      final user = ref.watch(currentUserProvider);
      if (user == null) return const [];
      final recoveryService = ref.watch(cloudHouseholdRecoveryServiceProvider);
      return recoveryService.discoverCloudHouseholds(user.uid);
    });

/// Provides the [ConflictResolutionService] for manual resolution workflows.
final conflictResolutionServiceProvider = Provider<ConflictResolutionService>((
  ref,
) {
  final syncDao = ref.watch(syncDaoProvider);
  return ConflictResolutionService(syncDao: syncDao);
});

/// Provides list of pending conflicts for the active household.
final pendingConflictsProvider = FutureProvider.autoDispose<List<ConflictItem>>(
  (ref) async {
    final householdId = ref.watch(activeHouseholdIdProvider);
    final service = ref.watch(conflictResolutionServiceProvider);
    return service.getPendingConflicts(householdId);
  },
);

/// Provides total count of pending conflicts across all records for the active household.
final pendingConflictsCountProvider = FutureProvider.autoDispose<int>((
  ref,
) async {
  final householdId = ref.watch(activeHouseholdIdProvider);
  final syncDao = ref.watch(syncDaoProvider);
  return syncDao.getConflictCount(householdId);
});

/// Provides the [WorkerStatementPdfService] for generating read-only PDF statements.
final workerStatementPdfServiceProvider = Provider<WorkerStatementPdfService>((
  ref,
) {
  return WorkerStatementPdfService();
});

// ---------------------------------------------------------------------------
// REPOSITORY PROVIDER
// ---------------------------------------------------------------------------

/// Provides the [WorkerLedgerRepository] wired to the worker, work-entry,
/// and payment-entry DAOs. Uses [CalculateWorkerBalance] for the balance
/// formula — no duplicate accounting logic anywhere else.
final workerLedgerRepositoryProvider = Provider<WorkerLedgerRepository>((ref) {
  return WorkerLedgerRepository(
    workerDao: ref.watch(workerDaoProvider),
    workEntryDao: ref.watch(workEntryDaoProvider),
    paymentEntryDao: ref.watch(paymentEntryDaoProvider),
    calculateBalance: const CalculateWorkerBalance(),
  );
});

// ---------------------------------------------------------------------------
// HOUSEHOLD AND APP STATE PROVIDERS
// ---------------------------------------------------------------------------

/// The default household ID used for the local offline instance.
const String kDefaultHouseholdId = 'default-household-01';

/// Provider for the currently active household ID.
final activeHouseholdIdProvider = StateProvider<String>(
  (ref) => kDefaultHouseholdId,
);

/// Asynchronously provides the active [Household], creating the default
/// household and initial work types if the database is newly initialized.
final activeHouseholdProvider = FutureProvider<Household>((ref) async {
  final householdId = ref.watch(activeHouseholdIdProvider);
  final householdDao = ref.watch(householdDaoProvider);
  final workTypeDao = ref.watch(workTypeDaoProvider);

  final existing = await householdDao.getHouseholdById(householdId);
  if (existing != null) {
    return existing;
  }

  // Create default household
  final defaultHousehold = Household(
    id: householdId,
    name: 'Digital Khetala Hisab-Kitab',
    ownerUserId: 'local-owner-01',
    createdAt: DateTime.now().toUtc(),
  );
  await householdDao.createHousehold(defaultHousehold);

  // Seed default work types if none exist
  final existingWorkTypes = await workTypeDao.getWorkTypesForHousehold(
    householdId,
  );
  if (existingWorkTypes.isEmpty) {
    // IMPORTANT: These IDs are DETERMINISTIC (not random) so that all devices
    // that install fresh always create the same seed WorkType IDs. This prevents
    // FOREIGN KEY constraint failures when syncing WorkEntries from another
    // device that referenced these seeded work types.
    final now = DateTime.now().toUtc();
    final seeds = [
      WorkType(
        id: 'seed-work-type-ploughing-v1',
        householdId: householdId,
        nameEn: 'Ploughing',
        nameNe: 'जोताई',
        defaultRate: Money.fromPaisa(80000), // 800 NPR/day
        unitLabelEn: 'day',
        unitLabelNe: 'दिन',
        clientId: 'seed-ploughing',
        createdAt: now,
        updatedAt: now,
      ),
      WorkType(
        id: 'seed-work-type-weeding-v1',
        householdId: householdId,
        nameEn: 'Weeding / Cultivation',
        nameNe: 'गोडमेल',
        defaultRate: Money.fromPaisa(70000), // 700 NPR/day
        unitLabelEn: 'day',
        unitLabelNe: 'दिन',
        clientId: 'seed-weeding',
        createdAt: now,
        updatedAt: now,
      ),
      WorkType(
        id: 'seed-work-type-harvesting-v1',
        householdId: householdId,
        nameEn: 'Harvesting',
        nameNe: 'बाली काट्ने',
        defaultRate: Money.fromPaisa(85000), // 850 NPR/day
        unitLabelEn: 'day',
        unitLabelNe: 'दिन',
        clientId: 'seed-harvesting',
        createdAt: now,
        updatedAt: now,
      ),
      WorkType(
        id: 'seed-work-type-picking-v1',
        householdId: householdId,
        nameEn: 'Tea / Crop Picking',
        nameNe: 'चिया टिप्ने',
        defaultRate: Money.fromPaisa(3500), // 35 NPR/kg
        unitLabelEn: 'kg',
        unitLabelNe: 'किलो',
        clientId: 'seed-picking',
        createdAt: now,
        updatedAt: now,
      ),
    ];

    const auditUuid = Uuid();
    for (final wt in seeds) {
      final audit = AuditEvent(
        id: auditUuid.v4(),
        householdId: householdId,
        entityType: 'WorkType',
        entityId: wt.id,
        action: AuditAction.create,
        performedBy: 'system-init',
        timestamp: DateTime.now().toUtc(),
      );
      await workTypeDao.insertWorkTypeWithAudit(wt, audit);
    }
  }

  return defaultHousehold;
});

/// Provides the [AppSettingsService] for persisting onboarding and user preferences.
final appSettingsServiceProvider = Provider<AppSettingsService>((ref) {
  return AppSettingsService();
});

/// Configured [GoRouter] that respects onboarding completion status.
final appRouterProvider = Provider<GoRouter>((ref) {
  return createAppRouter(
    checkHasCompletedOnboarding: () =>
        ref.read(hasCompletedOnboardingProvider),
  );
});

/// Indicates whether the user has completed the first-time welcome/onboarding flow.
final hasCompletedOnboardingProvider = StateProvider<bool>((ref) => false);

/// Selected calendar system (BS or AD). Defaults to Bikram Sambat (BS).
final calendarSystemProvider = StateProvider<CalendarSystem>(
  (ref) => CalendarSystem.bs,
);

/// Indicates whether daily reminders (5 PM and 8 PM) are enabled.
final remindersEnabledProvider = StateProvider<bool>((ref) => true);

/// Provides the [NotificationService] for scheduling local notifications.
final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

/// Selected user interface language / locale (en or ne).
final localeProvider = StateProvider<Locale>((ref) => const Locale('ne'));

/// Selected app theme mode (system, light, dark).
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);

// ---------------------------------------------------------------------------
// REACTIVE STREAM PROVIDERS (watch-based, push updates automatically)
// ---------------------------------------------------------------------------

/// Watches the live list of workers for a household.
///
/// Usage: `ref.watch(workersStreamProvider('household-id'))`
final workersStreamProvider = StreamProvider.family<List<Worker>, String>((
  ref,
  householdId,
) {
  final dao = ref.watch(workerDaoProvider);
  return dao.watchWorkersForHousehold(householdId);
});

/// Watches the live list of active work types for a household.
final workTypesStreamProvider = StreamProvider.family<List<WorkType>, String>((
  ref,
  householdId,
) {
  final dao = ref.watch(workTypeDaoProvider);
  return dao.watchWorkTypesForHousehold(householdId, onlyActive: true);
});

/// Watches all work types for a household (including inactive ones).
final allWorkTypesStreamProvider =
    StreamProvider.family<List<WorkType>, String>((ref, householdId) {
      final dao = ref.watch(workTypeDaoProvider);
      return dao.watchWorkTypesForHousehold(householdId, onlyActive: false);
    });

/// Watches the live list of work entries for a specific worker.
final workEntriesStreamProvider =
    StreamProvider.family<List<WorkEntry>, String>((ref, workerId) {
      final dao = ref.watch(workEntryDaoProvider);
      return dao.watchWorkEntriesForWorker(workerId);
    });

/// Watches the live list of payment entries for a specific worker.
final paymentEntriesStreamProvider =
    StreamProvider.family<List<PaymentEntry>, String>((ref, workerId) {
      final dao = ref.watch(paymentEntryDaoProvider);
      return dao.watchPaymentEntriesForWorker(workerId);
    });

/// Watches all rate overrides configured for a worker.
final workerRateOverridesStreamProvider =
    StreamProvider.family<List<WorkerRateOverride>, String>((ref, workerId) {
      final dao = ref.watch(rateOverrideDaoProvider);
      return dao.watchOverridesForWorker(workerId);
    });

/// Watches active produce merchants for a household.
final produceMerchantsStreamProvider =
    StreamProvider.family<List<ProduceMerchant>, String>((ref, householdId) {
      final dao = ref.watch(produceDaoProvider);
      return dao.watchActiveMerchantsForHousehold(householdId);
    });

/// Watches deliveries for a produce merchant.
final produceDeliveriesStreamProvider =
    StreamProvider.family<List<ProduceDelivery>, String>((ref, merchantId) {
      final dao = ref.watch(produceDaoProvider);
      return dao.watchDeliveriesForMerchant(merchantId);
    });

/// Watches unsettled produce delivery items for a merchant.
final produceUnsettledItemsStreamProvider =
    StreamProvider.family<List<ProduceDeliveryItem>, String>((ref, merchantId) {
      final dao = ref.watch(produceDaoProvider);
      return dao.watchUnsettledItemsForMerchant(merchantId);
    });

/// Watches all unsettled produce delivery items for a household.
final produceHouseholdUnsettledItemsStreamProvider =
    StreamProvider.family<List<ProduceDeliveryItem>, String>((ref, householdId) {
      final dao = ref.watch(produceDaoProvider);
      return dao.watchUnsettledItemsForHousehold(householdId);
    });

/// Watches settlements for a produce merchant.
final produceSettlementsStreamProvider =
    StreamProvider.family<List<ProduceSettlement>, String>((ref, merchantId) {
      final dao = ref.watch(produceDaoProvider);
      return dao.watchSettlementsForMerchant(merchantId);
    });

/// Watches outstanding (unpaid or partial) settlements for a household.
final produceOutstandingSettlementsStreamProvider =
    StreamProvider.family<List<ProduceSettlement>, String>((ref, householdId) {
      final dao = ref.watch(produceDaoProvider);
      return dao.watchOutstandingPaymentsForHousehold(householdId);
    });

/// Watches payment installments for a produce settlement.
final produceInstallmentsStreamProvider =
    StreamProvider.family<List<ProducePaymentInstallment>, String>((
      ref,
      settlementId,
    ) {
      final dao = ref.watch(produceDaoProvider);
      return dao.watchInstallmentsForSettlement(settlementId);
    });

/// Watches recent activity across the household.
final recentActivityProvider =
    StreamProvider.family<List<LedgerTransactionItem>, String>((
      ref,
      householdId,
    ) {
      final workDao = ref.watch(workEntryDaoProvider);
      final paymentDao = ref.watch(paymentEntryDaoProvider);

      final controller = StreamController<List<LedgerTransactionItem>>();

      Future<void> emitLatest() async {
        final workEntries = await workDao.getRecentWorkEntriesForHousehold(
          householdId,
          limit: 10,
        );
        final payments = await paymentDao.getRecentPaymentEntriesForHousehold(
          householdId,
          limit: 10,
        );
        final List<LedgerTransactionItem> items = [
          ...workEntries.map((w) => WorkLedgerItem(w)),
          ...payments.map((p) => PaymentLedgerItem(p)),
        ];
        items.sort((a, b) => b.date.compareTo(a.date));
        if (!controller.isClosed) {
          controller.add(items.take(10).toList());
        }
      }

      final sub1 = workDao
          .watchRecentWorkEntriesForHousehold(householdId, limit: 10)
          .listen((_) => emitLatest());
      final sub2 = paymentDao
          .watchRecentPaymentEntriesForHousehold(householdId, limit: 10)
          .listen((_) => emitLatest());

      ref.onDispose(() {
        sub1.cancel();
        sub2.cancel();
        controller.close();
      });

      emitLatest();
      return controller.stream;
    });

/// Watches all transactions across the household in reverse chronological order.
final allHouseholdTransactionsProvider =
    StreamProvider.family<List<LedgerTransactionItem>, String>((
      ref,
      householdId,
    ) {
      final workDao = ref.watch(workEntryDaoProvider);
      final paymentDao = ref.watch(paymentEntryDaoProvider);
      final workerDao = ref.watch(workerDaoProvider);

      final controller = StreamController<List<LedgerTransactionItem>>();

      Future<void> emitLatest() async {
        final workEntries = await workDao.getAllWorkEntriesForHousehold(
          householdId,
        );
        final payments = await paymentDao.getAllPaymentEntriesForHousehold(
          householdId,
        );
        final workers = await workerDao.getWorkersForHousehold(householdId);
        final Map<String, Money> workerOpeningBalances = {
          for (final w in workers) w.id: w.openingBalance,
        };

        final Map<String, List<WorkEntry>> workByWorker = {};
        for (final w in workEntries) {
          workByWorker.putIfAbsent(w.workerId, () => []).add(w);
        }
        final Map<String, List<PaymentEntry>> paymentsByWorker = {};
        for (final p in payments) {
          paymentsByWorker.putIfAbsent(p.workerId, () => []).add(p);
        }

        final Map<String, Money> allRunningBalances = {};
        final allWorkerIds = {...workByWorker.keys, ...paymentsByWorker.keys};
        for (final wId in allWorkerIds) {
          final opening = workerOpeningBalances[wId] ?? Money.zero;
          final running = calculateLedgerRunningBalances(
            openingBalance: opening,
            workEntries: workByWorker[wId] ?? const [],
            paymentEntries: paymentsByWorker[wId] ?? const [],
          );
          allRunningBalances.addAll(running);
        }

        final List<LedgerTransactionItem> items = [
          ...workEntries.map(
            (w) => WorkLedgerItem(
              w,
              runningBalance: allRunningBalances[w.id] ?? Money.zero,
            ),
          ),
          ...payments.map(
            (p) => PaymentLedgerItem(
              p,
              runningBalance: allRunningBalances[p.id] ?? Money.zero,
            ),
          ),
        ];
        items.sort((a, b) => b.date.compareTo(a.date));
        if (!controller.isClosed) {
          controller.add(items);
        }
      }

      final sub1 = workDao
          .watchAllWorkEntriesForHousehold(householdId)
          .listen((_) => emitLatest());
      final sub2 = paymentDao
          .watchAllPaymentEntriesForHousehold(householdId)
          .listen((_) => emitLatest());

      ref.onDispose(() {
        sub1.cancel();
        sub2.cancel();
        controller.close();
      });

      emitLatest();
      return controller.stream;
    });

// ---------------------------------------------------------------------------
// ONE-SHOT AND COMPUTED STATS PROVIDERS
// ---------------------------------------------------------------------------

/// Summary metrics calculated strictly from the ledger.
class DashboardStats {
  final int totalActiveWorkers;
  final Money totalOwedToWorkers;
  final Money totalAdvancesPaid;
  final int pendingConflictsCount;

  const DashboardStats({
    required this.totalActiveWorkers,
    required this.totalOwedToWorkers,
    required this.totalAdvancesPaid,
    this.pendingConflictsCount = 0,
  });
}

/// Computes the aggregate dashboard summary for a household.
///
/// Invariant: Positive worker balances are summed into [totalOwedToWorkers].
/// Negative balances (advances) are summed separately into [totalAdvancesPaid].
/// They are NEVER subtracted from each other or combined.
final dashboardStatsProvider = FutureProvider.family<DashboardStats, String>((
  ref,
  householdId,
) async {
  // Actively watch household transactions so the dashboard stats recalculate whenever
  // work or payments are added, edited, or voided.
  ref.watch(allHouseholdTransactionsProvider(householdId));
  final workers = await ref.watch(workersStreamProvider(householdId).future);
  final repo = ref.watch(workerLedgerRepositoryProvider);

  Money owed = Money.zero;
  Money advances = Money.zero;
  int activeCount = 0;
  int conflictCount = 0;

  for (final w in workers) {
    if (!w.isActive) continue;
    activeCount++;

    final balance = await repo.getWorkerBalance(w.id);
    if (balance.isOwedToWorker) {
      owed += balance.netBalance;
    } else if (balance.isAdvancePaid) {
      advances += balance.advanceAmount;
    }
    if (balance.hasPendingConflicts) {
      conflictCount++;
    }
  }

  return DashboardStats(
    totalActiveWorkers: activeCount,
    totalOwedToWorkers: owed,
    totalAdvancesPaid: advances,
    pendingConflictsCount: conflictCount,
  );
});

/// Computes the live balance for a worker by reading from the repository.
///
/// The balance is calculated directly from ledger records using
/// [CalculateWorkerBalance] — the invariant formula is never bypassed.
final workerBalanceProvider = FutureProvider.family<WorkerBalance, String>((
  ref,
  workerId,
) async {
  final repo = ref.watch(workerLedgerRepositoryProvider);
  return repo.getWorkerBalance(workerId);
});

/// Retrieves the chronological transaction history for a worker.
final workerTransactionHistoryProvider =
    FutureProvider.family<List<LedgerTransactionItem>, String>((
      ref,
      workerId,
    ) async {
      final repo = ref.watch(workerLedgerRepositoryProvider);
      return repo.getWorkerTransactionHistory(workerId);
    });

/// Configurable duration for the branded launch screen.
/// In automated widget tests, defaults to Duration.zero to prevent test timeouts.
final splashDurationProvider = Provider<Duration>((ref) {
  final isTestEnvironment = WidgetsBinding.instance.runtimeType
      .toString()
      .contains('Test');
  return isTestEnvironment ? Duration.zero : const Duration(milliseconds: 1500);
});

/// Ensures that the database and settings are initialized AND the branded launch screen
/// is displayed for at least [splashDurationProvider] on app launch.
final appStartupProvider = FutureProvider<void>((ref) async {
  final minDuration = ref.watch(splashDurationProvider);
  final stopwatch = Stopwatch()..start();

  final isTestEnvironment = WidgetsBinding.instance.runtimeType
      .toString()
      .contains('Test');

  if (!isTestEnvironment) {
    // Load persistent settings (onboarding, language, calendar system)
    final settingsService = ref.watch(appSettingsServiceProvider);
    final settings = await settingsService.loadSettings();
    ref.read(hasCompletedOnboardingProvider.notifier).state =
        settings.hasCompletedOnboarding;
    ref.read(localeProvider.notifier).state = Locale(settings.languageCode);
    ref.read(calendarSystemProvider.notifier).state = settings.calendarSystem;
    ref.read(remindersEnabledProvider.notifier).state = settings.remindersEnabled;

    if (settings.remindersEnabled) {
      final notifService = ref.read(notificationServiceProvider);
      unawaited(notifService.scheduleDailyReminders().catchError((_) {}));
    }
  }

  await ref.watch(appDatabaseProvider.future);

  // Pre-warm the active household so that the default offline household is
  // created in SQLite BEFORE the auth-state listener fires. This prevents a
  // race condition where sign-in resolves before the default household exists
  // and accidentally creates a duplicate UUID-based household.
  // Non-fatal: if the default household creation fails it will be retried on
  // first widget render. The important thing is that SQLite is ready.
  if (!isTestEnvironment) {
    unawaited(ref.read(activeHouseholdProvider.future).then((_) {}).catchError((_) {}));
  }

  if (minDuration > Duration.zero) {
    final remaining =
        minDuration.inMilliseconds - stopwatch.elapsedMilliseconds;
    if (remaining > 0) {
      await Future.delayed(Duration(milliseconds: remaining));
    }
  }
});

/// Retrieves the audit history for a specific entity by entity ID.
final entityAuditHistoryProvider =
    FutureProvider.family<List<AuditEvent>, String>((ref, entityId) async {
      final dao = ref.watch(auditEventDaoProvider);
      return dao.getAuditEventsForEntity(entityId);
    });

/// Retrieves recent household-level audit events.
/// Family parameter is the householdId.
final householdAuditEventsProvider =
    FutureProvider.family<List<AuditEvent>, String>((ref, householdId) async {
      final dao = ref.watch(auditEventDaoProvider);
      return dao.getAuditEventsForHousehold(householdId, limit: 100);
    });

// ---------------------------------------------------------------------------
// AUTHENTICATION PROVIDERS
//
// Authentication is a pure overlay. These providers carry session state only.
// Signing in or out NEVER modifies [activeHouseholdIdProvider], [AppDatabase],
// or any SQLite record. The local household and financial data remain fully
// accessible while offline (currentUser == null).
// ---------------------------------------------------------------------------

/// Provides the [AuthRepository] implementation.
///
/// Wired to [FirebaseAuthRepository] for production. Tests override this
/// provider with [StubAuthRepository] — all existing auth tests remain valid.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return FirebaseAuthRepository();
});

/// Streams authentication state changes as [AuthUser?].
///
/// Emits `null` when the user is offline/guest or has signed out.
/// Emits an [AuthUser] after a successful sign-in.
///
/// The stream emits the current state synchronously on first subscription so
/// that UI can determine the initial authentication state without an
/// additional round-trip.
final authStateProvider = StreamProvider<AuthUser?>((ref) {
  return ref.watch(authRepositoryProvider).authStateStream;
});

/// Provides the currently signed-in [AuthUser], or `null` if offline/guest.
///
/// This is a derived provider — widgets should watch this instead of
/// [authStateProvider] when they only need to read the current user and do
/// not care about the loading/error state of the stream.
final currentUserProvider = Provider<AuthUser?>((ref) {
  return ref.watch(authStateProvider).valueOrNull;
});

/// Convenience provider: `true` when a user is signed in, `false` when
/// offline/guest. Does not distinguish between loading and signed-out states.
final isAuthenticatedProvider = Provider<bool>((ref) {
  return ref.watch(currentUserProvider) != null;
});

