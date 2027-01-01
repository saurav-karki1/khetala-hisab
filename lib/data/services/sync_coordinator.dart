import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:digital_khetala_hisab_kitab/core/services/device_id_service.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/household_dao.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_pull_service.dart';
import 'package:digital_khetala_hisab_kitab/data/remote/firestore_sync_service.dart';
import 'package:digital_khetala_hisab_kitab/data/services/cloud_household_recovery_service.dart';
import 'package:digital_khetala_hisab_kitab/data/services/household_binding_service.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_metadata.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/sync_status.dart';

/// Coordinates background synchronization triggers:
/// 1. App startup
/// 2. Connectivity restoration (offline -> online)
/// 3. Manual user trigger ("Sync Now")
///
/// INVARIANTS:
/// - Never triggers sync if offline, unauthenticated, or unlinked.
/// - Never runs concurrent sync cycles (mutex guard).
/// - Orchestrates bidirectional sync: pushes pending local records, then pulls remote updates.
class SyncCoordinator {
  final FirestoreSyncService syncService;
  final FirestorePullService pullService;
  final Connectivity connectivity;
  final AuthUser? Function() getCurrentUser;
  final Future<Household?> Function(String) getHousehold;
  final CloudHouseholdRecoveryService? recoveryService;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isSyncing = false;
  Future<PushSyncResult?>? _ongoingResolution;
  String? _resolvingUserId;

  SyncCoordinator({
    required this.syncService,
    required this.pullService,
    required this.connectivity,
    required this.getCurrentUser,
    required this.getHousehold,
    this.recoveryService,
  });

  /// Initializes connectivity listener.
  void initialize(String Function() getActiveHouseholdId) {
    _connectivitySubscription?.cancel();
    _connectivitySubscription = connectivity.onConnectivityChanged.listen((
      results,
    ) {
      final isOnline =
          !results.contains(ConnectivityResult.none) &&
          results.any(
            (r) =>
                r == ConnectivityResult.wifi ||
                r == ConnectivityResult.mobile ||
                r == ConnectivityResult.ethernet,
          );

      if (isOnline) {
        triggerSyncIfEligible(getActiveHouseholdId());
      }
    });
  }

  /// Asynchronously triggers automatic cloud push synchronization after a local record
  /// is created, modified, or voided.
  ///
  /// Safe to call fire-and-forget: does not block the UI or throw when offline.
  void triggerAutoSyncOnMutation(String householdId) {
    if (householdId.trim().isEmpty) return;
    unawaited(
      triggerSyncIfEligible(householdId).catchError((_) => null),
    );
  }

  /// Triggers a push sync if the user is authenticated and the household is linked.
  Future<PushSyncResult?> triggerSyncIfEligible(
    String householdId, {
    bool forceFullPull = false,
  }) async {
    if (_isSyncing) return null;

    final user = getCurrentUser();
    if (user == null) return null;

    final household = await getHousehold(householdId);
    if (household == null ||
        household.ownerUserId == null ||
        household.ownerUserId == 'local-owner-01') {
      return null;
    }

    _isSyncing = true;
    try {
      final pushResult = await syncService.pushPendingRecords(householdId);
      if (pushResult.isSuccess || !pushResult.isQuotaExceeded) {
        await pullService.pullRemoteRecords(
          householdId,
          forceFullPull: forceFullPull,
        );
      }
      return pushResult;
    } finally {
      _isSyncing = false;
    }
  }

  /// Resolves the correct household for an authenticated user, guaranteeing
  /// tenant isolation and multi-account safety:
  /// 1. If user already owns or belongs to a local household in SQLite, activates it.
  /// 2. If user has an existing cloud household in Firestore, recovers it and activates it.
  /// 3. If no user household exists yet and an unlinked offline household is present,
  ///    binds that offline household to this user and activates it.
  /// 4. If all local households belong to other users, creates a brand-new, isolated
  ///    household for this user with a unique UUID.
  /// 5. Triggers push & pull sync for the resolved active household.
  Future<PushSyncResult?> resolveAndSyncForUser({
    required AuthUser user,
    required HouseholdDao householdDao,
    required HouseholdBindingService bindingService,
    required DeviceIdService deviceIdService,
    void Function(String resolvedHouseholdId)? onHouseholdResolved,
  }) async {
    // If a resolution is already in-flight for this user, wait for the ongoing future
    if (_ongoingResolution != null && _resolvingUserId == user.uid) {
      return _ongoingResolution!;
    }

    _resolvingUserId = user.uid;
    _ongoingResolution = _resolveAndSyncForUserInternal(
      user: user,
      householdDao: householdDao,
      bindingService: bindingService,
      deviceIdService: deviceIdService,
      onHouseholdResolved: onHouseholdResolved,
    );

    try {
      return await _ongoingResolution!;
    } finally {
      _ongoingResolution = null;
      _resolvingUserId = null;
    }
  }

  Future<PushSyncResult?> _resolveAndSyncForUserInternal({
    required AuthUser user,
    required HouseholdDao householdDao,
    required HouseholdBindingService bindingService,
    required DeviceIdService deviceIdService,
    void Function(String resolvedHouseholdId)? onHouseholdResolved,
  }) async {
    final deviceId = await deviceIdService.getDeviceId();

    // 1. Check if user already owns or belongs to a local household
    final userLocalHouseholds =
        await householdDao.getHouseholdsForUser(user.uid);
    if (userLocalHouseholds.isNotEmpty) {
      final activeHh = userLocalHouseholds.first;
      onHouseholdResolved?.call(activeHh.id);
      // Always trigger a full bidirectional sync to pick up any records
      // created on other devices since the last sync.
      return triggerSyncIfEligible(activeHh.id, forceFullPull: true);
    }

    // 2. Not found locally -> Check Cloud Firestore
    if (recoveryService != null) {
      List<CloudHouseholdInfo>? cloudHouseholds;
      try {
        cloudHouseholds = await recoveryService!.discoverCloudHouseholds(
          user.uid,
        );
      } catch (_) {
        // Network unavailable: fall back to offline path
        cloudHouseholds = null;
      }

      if (cloudHouseholds != null && cloudHouseholds.isNotEmpty) {
        final targetCloudHh = _selectPrimaryHousehold(cloudHouseholds);
        // Restore throws on Firestore permission/network errors — let it propagate
        // so the caller knows recovery failed rather than silently creating a new household.
        await recoveryService!.restoreHouseholdFromCloud(
          householdId: targetCloudHh.id,
          authUser: user,
          deviceId: deviceId,
        );
        onHouseholdResolved?.call(targetCloudHh.id);
        return triggerSyncIfEligible(targetCloudHh.id, forceFullPull: true);
      }
    }

    // 3. Neither local nor cloud household exists for this user.
    // Check if there is an unlinked offline household on this device.
    final unlinkedHh = await householdDao.getUnlinkedOfflineHousehold();
    if (unlinkedHh != null) {
      await bindingService.bindLocalHousehold(
        householdId: unlinkedHh.id,
        authUser: user,
        deviceId: deviceId,
      );
      onHouseholdResolved?.call(unlinkedHh.id);
      return triggerSyncIfEligible(unlinkedHh.id, forceFullPull: true);
    }

    // 4. All existing local households belong to other users!
    // Create a brand new, isolated household for this user.
    final newHouseholdId = const Uuid().v4();
    final newHousehold = Household(
      id: newHouseholdId,
      name:
          'Hisab Kitab (${user.displayName ?? user.email?.split('@')[0] ?? 'Farm'})',
      ownerUserId: user.uid,
      createdAt: DateTime.now().toUtc(),
      updatedAt: DateTime.now().toUtc(),
      syncStatus: SyncStatus.pending,
    );
    await householdDao.createHousehold(newHousehold);

    // Create owner member entry
    await bindingService.db.into(bindingService.db.householdUsers).insert(
      HouseholdUsersCompanion(
        id: Value(const Uuid().v4()),
        householdId: Value(newHouseholdId),
        authUid: Value(user.uid),
        email: Value(user.email),
        displayName: Value(user.displayName),
        role: const Value('owner'),
        isActive: const Value(true),
        createdAt: Value(DateTime.now().toUtc()),
        updatedAt: Value(DateTime.now().toUtc()),
        syncStatus: const Value('pending'),
      ),
    );

    // Ensure SyncMetadata exists
    await bindingService.db.into(bindingService.db.syncMetadataEntries).insert(
      SyncMetadataEntriesCompanion(
        id: Value(const Uuid().v4()),
        householdId: Value(newHouseholdId),
        deviceId: Value(deviceId),
        lastSyncStatus: const Value('pending'),
        pendingCount: const Value(0),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );

    onHouseholdResolved?.call(newHouseholdId);
    return triggerSyncIfEligible(newHouseholdId, forceFullPull: true);
  }

  /// Selects the primary household for a user among discovered cloud households.
  ///
  /// Always picks the earliest created household (the original, canonical
  /// household for this account). Does NOT prioritize any specific ID string
  /// because the offline placeholder `default-household-01` may have been
  /// uploaded to Firestore from the first device, and should NOT take
  /// precedence over a later UUID-based household that was created on sign-in.
  CloudHouseholdInfo _selectPrimaryHousehold(List<CloudHouseholdInfo> list) {
    final sorted = List<CloudHouseholdInfo>.from(list)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return sorted.first;
  }

  /// Automatically binds the household to the authenticated user if unlinked,
  /// restores from cloud if this account already owns a cloud household,
  /// and immediately synchronizes pending local records to Firestore.
  Future<PushSyncResult?> autoBindAndSync({
    required String householdId,
    required AuthUser user,
    required HouseholdBindingService bindingService,
    required DeviceIdService deviceIdService,
    HouseholdDao? householdDao,
    void Function(String newHouseholdId)? onHouseholdRestored,
  }) async {
    final dao = householdDao ?? HouseholdDao(bindingService.db);
    return resolveAndSyncForUser(
      user: user,
      householdDao: dao,
      bindingService: bindingService,
      deviceIdService: deviceIdService,
      onHouseholdResolved: onHouseholdRestored,
    );
  }

  /// Manual user-initiated sync. Pushes pending local records and pulls remote updates.
  Future<PushSyncResult> syncNow(
    String householdId, {
    bool forceFullPull = true,
  }) async {
    if (_isSyncing) {
      return const PushSyncResult(
        status: SyncEngineStatus.partial,
        pushedCount: 0,
        error: 'Sync already in progress',
      );
    }

    _isSyncing = true;
    try {
      final pushResult = await syncService.pushPendingRecords(householdId);
      if (pushResult.isSuccess || !pushResult.isQuotaExceeded) {
        await pullService.pullRemoteRecords(
          householdId,
          forceFullPull: forceFullPull,
        );
      }
      return pushResult;
    } finally {
      _isSyncing = false;
    }
  }

  void dispose() {
    _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
  }
}
