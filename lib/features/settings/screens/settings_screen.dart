import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:digital_khetala_hisab_kitab/core/services/app_settings_service.dart';
import 'package:digital_khetala_hisab_kitab/data/backup/backup_serializer.dart';
import 'package:digital_khetala_hisab_kitab/data/services/cloud_household_recovery_service.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Settings screen for managing language, theme, backup export, and restore.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isExporting = false;
  bool _isRestoring = false;
  bool _isSyncing = false;

  final _serializer = BackupSerializer();

  Future<void> _handleSyncNow(String householdId) async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    final l10n = AppLocalizations.of(context);
    try {
      final coordinator = ref.read(syncCoordinatorProvider);
      final result = await coordinator.syncNow(householdId);
      if (mounted) {
        if (result.isSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.syncSuccess(result.pushedCount))),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result.error ?? l10n.error('Sync failed')),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.error(e.toString())),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  Future<void> _handleConnectCloud(CloudHouseholdInfo cloudHh) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.connectHouseholdConfirmTitle(cloudHh.name)),
        content: Text(l10n.connectHouseholdConfirmMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isSyncing = true);
    try {
      final user = ref.read(currentUserProvider)!;
      final deviceIdService = ref.read(deviceIdServiceProvider);
      final deviceId = await deviceIdService.getDeviceId();
      final recoveryService = ref.read(cloudHouseholdRecoveryServiceProvider);

      await recoveryService.restoreHouseholdFromCloud(
        householdId: cloudHh.id,
        authUser: user,
        deviceId: deviceId,
      );

      // Switch active household to the restored cloud household
      ref.read(activeHouseholdIdProvider.notifier).state = cloudHh.id;

      // Invalidate stream providers for instant UI update
      ref.invalidate(activeHouseholdProvider);
      ref.invalidate(workersStreamProvider);
      ref.invalidate(workTypesStreamProvider);
      ref.invalidate(workEntriesStreamProvider);
      ref.invalidate(paymentEntriesStreamProvider);
      ref.invalidate(allHouseholdTransactionsProvider);
      ref.invalidate(dashboardStatsProvider);
      ref.invalidate(recentActivityProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.cloudConnectedSuccess(cloudHh.name))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.error(e.toString())),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _handleLinkHousehold(Household localHh) async {
    final l10n = AppLocalizations.of(context);
    final user = ref.read(currentUserProvider);
    if (user == null || _isSyncing) return;

    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.linkHouseholdConfirmTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.linkHouseholdConfirmMessage(user.email ?? user.uid)),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: l10n.typeLinkToConfirm,
                border: const OutlineInputBorder(),
              ),
              autofocus: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().toUpperCase() == 'LINK') {
                Navigator.of(ctx).pop(true);
              }
            },
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isSyncing = true);
    try {
      final bindingService = ref.read(householdBindingServiceProvider);
      final deviceIdService = ref.read(deviceIdServiceProvider);
      final deviceId = await deviceIdService.getDeviceId();

      await bindingService.bindLocalHousehold(
        householdId: localHh.id,
        authUser: user,
        deviceId: deviceId,
      );

      ref.invalidate(activeHouseholdProvider);

      // Trigger initial push sync
      final coordinator = ref.read(syncCoordinatorProvider);
      await coordinator.triggerSyncIfEligible(localHh.id);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.linkHouseholdSuccess)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.error(e.toString())),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _exportBackup() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);

    final l10n = AppLocalizations.of(context);
    final householdId = ref.read(activeHouseholdIdProvider);

    try {
      final db = await ref.read(appDatabaseProvider.future);
      final payload = await _serializer.exportHousehold(db, householdId);
      final bytes = _serializer.toJsonBytes(payload);

      final tempDir = await getTemporaryDirectory();
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final filename = 'khetala_backup_$timestamp.json';
      final file = File('${tempDir.path}/$filename');
      await file.writeAsBytes(bytes);

      if (mounted) {
        // Share via platform share sheet
        await Share.shareXFiles(
          [XFile(file.path, mimeType: 'application/json')],
          subject: 'Digital Khetala Hisab-Kitab Backup',
          text: 'Offline backup exported on ${DateTime.now()}',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.backupExportSuccess(filename))),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.error(e.toString())),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _restoreBackup() async {
    if (_isRestoring) return;
    setState(() => _isRestoring = true);

    final l10n = AppLocalizations.of(context);

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) {
        setState(() => _isRestoring = false);
        return;
      }

      final fileBytes =
          result.files.first.bytes ??
          (result.files.first.path != null
              ? await File(result.files.first.path!).readAsBytes()
              : null);

      if (fileBytes == null) {
        throw const FormatException('Could not read file data');
      }

      final db = await ref.read(appDatabaseProvider.future);

      // 1. Validate complete backup before touching DB
      final payload = _serializer.parseAndValidate(
        fileBytes,
        dbSchemaVersion: db.schemaVersion,
      );

      // 2. Generate preview
      final preview = await _serializer.previewImport(db, payload);

      if (!mounted) return;

      // 3. Prompt user with clear confirmation
      final shouldProceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.restorePreviewTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.restorePreviewText(
                  preview.newRecordCount,
                  preview.duplicateCount,
                ),
              ),
              const SizedBox(height: 12),
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    l10n.restoreMergeNotice,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.confirm),
            ),
          ],
        ),
      );

      if (shouldProceed != true) {
        setState(() => _isRestoring = false);
        return;
      }

      // 4. Atomic import
      final summary = await _serializer.importPayload(
        db,
        payload,
        performedBy: 'device-owner',
      );

      // 5. Invalidate relevant providers to refresh UI
      ref.invalidate(workersStreamProvider);
      ref.invalidate(workTypesStreamProvider);
      ref.invalidate(dashboardStatsProvider);
      ref.invalidate(recentActivityProvider);
      ref.invalidate(allHouseholdTransactionsProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.restoreSuccess(
                summary.insertedCount,
                summary.skippedDuplicateCount,
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.error(e.toString())),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isRestoring = false);
    }
  }

  Future<void> _signOut() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.signOutConfirmTitle),
        content: Text(l10n.signOutConfirmMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.signOut),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final authRepo = ref.read(authRepositoryProvider);
      await authRepo.signOut();

      final householdDao = ref.read(householdDaoProvider);
      final unlinked = await householdDao.getUnlinkedOfflineHousehold();
      ref.read(activeHouseholdIdProvider.notifier).state =
          unlinked?.id ?? kDefaultHouseholdId;

      ref.invalidate(activeHouseholdProvider);
      ref.invalidate(workersStreamProvider);
      ref.invalidate(workTypesStreamProvider);
      ref.invalidate(workEntriesStreamProvider);
      ref.invalidate(paymentEntriesStreamProvider);
      ref.invalidate(allHouseholdTransactionsProvider);
      ref.invalidate(dashboardStatsProvider);
      ref.invalidate(recentActivityProvider);
      ref.invalidate(cloudHouseholdsProvider);
      ref.invalidate(pendingConflictsProvider);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.signOutSuccess)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = ref.watch(localeProvider);
    final calendarSystem = ref.watch(calendarSystemProvider);
    final isNepali = locale.languageCode == 'ne';
    final themeMode = ref.watch(themeModeProvider);
    final householdAsync = ref.watch(activeHouseholdProvider);
    final currentUser = ref.watch(currentUserProvider);
    final conflictsCountAsync = ref.watch(pendingConflictsCountProvider);
    final cloudHouseholdsAsync = ref.watch(cloudHouseholdsProvider);
    final remindersEnabled = ref.watch(remindersEnabledProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Account & Sync Session
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.accountSection,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (currentUser != null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: theme.colorScheme.primaryContainer,
                        child: Icon(
                          Icons.person,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                      title: Text(
                        currentUser.displayName ?? currentUser.email ?? 'User',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        l10n.signedInAs(currentUser.email ?? currentUser.uid),
                      ),
                      trailing: OutlinedButton(
                        onPressed: _signOut,
                        child: Text(l10n.signOut),
                      ),
                    )
                  else
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                        child: Icon(
                          Icons.person_outline,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      title: Text(
                        l10n.guestMode,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(l10n.guestModeSubtitle),
                      trailing: FilledButton(
                        onPressed: () => context.push('/login'),
                        child: Text(l10n.signIn),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // 1. Language Setting
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.language,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'en', label: Text('English')),
                      ButtonSegment(value: 'ne', label: Text('नेपाली')),
                    ],
                    selected: {locale.languageCode},
                    onSelectionChanged: (selected) {
                      final newLang = selected.first;
                      ref.read(localeProvider.notifier).state = Locale(newLang);
                      final s = ref.read(appSettingsServiceProvider);
                      s.saveSettings(s.currentSettings.copyWith(languageCode: newLang));
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Date / Calendar System Setting
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isNepali ? 'मिति प्रणाली (Date System)' : 'Calendar System',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<CalendarSystem>(
                    segments: [
                      ButtonSegment(
                        value: CalendarSystem.bs,
                        label: Text(
                          isNepali
                              ? 'वि.सं. (नेपाली)'
                              : 'Bikram Sambat (BS)',
                        ),
                      ),
                      ButtonSegment(
                        value: CalendarSystem.ad,
                        label: Text(
                          isNepali ? 'ई.सं. (अंग्रेजी)' : 'Gregorian (AD)',
                        ),
                      ),
                    ],
                    selected: {calendarSystem},
                    onSelectionChanged: (selected) {
                      final newCal = selected.first;
                      ref.read(calendarSystemProvider.notifier).state = newCal;
                      final s = ref.read(appSettingsServiceProvider);
                      s.saveSettings(s.currentSettings.copyWith(calendarSystem: newCal));
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 2. Theme Setting
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.theme,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<ThemeMode>(
                    segments: [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text(l10n.themeSystem),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text(l10n.themeLight),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text(l10n.themeDark),
                      ),
                    ],
                    selected: {themeMode},
                    onSelectionChanged: (selected) {
                      ref.read(themeModeProvider.notifier).state =
                          selected.first;
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Daily Work-Entry Reminders Setting
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor:
                            theme.colorScheme.primaryContainer,
                        child: Icon(
                          Icons.notifications_active_outlined,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.dailyReminders,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.dailyRemindersSubtitle,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: remindersEnabled,
                        onChanged: (enabled) async {
                          final notifService = ref.read(notificationServiceProvider);
                          final settingsService = ref.read(appSettingsServiceProvider);

                          if (enabled) {
                            await notifService.requestPermission();
                            await notifService.scheduleDailyReminders();
                          } else {
                            await notifService.cancelAllReminders();
                          }

                          ref.read(remindersEnabledProvider.notifier).state = enabled;
                          await settingsService.saveSettings(
                            settingsService.currentSettings.copyWith(
                              remindersEnabled: enabled,
                            ),
                          );

                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  enabled
                                      ? l10n.remindersEnabledNotice
                                      : l10n.remindersDisabledNotice,
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: (remindersEnabled
                              ? theme.colorScheme.primaryContainer
                              : theme.colorScheme.surfaceContainerHighest)
                          .withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          remindersEnabled
                              ? Icons.alarm_on
                              : Icons.alarm_off,
                          size: 16,
                          color: remindersEnabled
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            remindersEnabled
                                ? l10n.remindersEnabledNotice
                                : l10n.remindersDisabledNotice,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: remindersEnabled
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 3. Household Info & Cloud Linking
          householdAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (e, stack) => const SizedBox.shrink(),
            data: (h) {
              final isOwnerLinked =
                  currentUser != null && h.ownerUserId == currentUser.uid;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor:
                                    theme.colorScheme.primaryContainer,
                                child: Icon(
                                  Icons.home_work_outlined,
                                  color: theme.colorScheme.onPrimaryContainer,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      h.name,
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                    Text(
                                      'Household ID: ${h.id}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (isOwnerLinked) ...[
                            const SizedBox(height: 10),
                            Chip(
                              avatar: const Icon(
                                Icons.cloud_done,
                                size: 16,
                                color: Colors.green,
                              ),
                              label: Text(
                                l10n.householdLinkedBadge,
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (isOwnerLinked) ...[
                    // Conflict warning banner if conflicts exist
                    if ((conflictsCountAsync.valueOrNull ?? 0) > 0) ...[
                      const SizedBox(height: 12),
                      Card(
                        color: theme.colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    color: theme.colorScheme.error,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      l10n.conflictsPending(
                                        conflictsCountAsync.valueOrNull ?? 0,
                                      ),
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onErrorContainer,
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                l10n.conflictsRequireAttention,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: theme.colorScheme.onErrorContainer,
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: theme.colorScheme.error,
                                  foregroundColor: theme.colorScheme.onError,
                                ),
                                onPressed: () => context.push('/conflicts'),
                                icon: const Icon(Icons.rule_folder_outlined),
                                label: Text(l10n.reviewConflicts),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.cloud_sync,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    l10n.cloudSyncSection,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                if (_isSyncing)
                                  const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer
                                    .withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.auto_mode,
                                    size: 16,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      isNepali
                                          ? 'स्वतः सिङ्क्रोनाइजेसन सक्रिय छ (नयाँ काम वा भुक्तानी थप्दा सिधै क्लाउडमा सेभ हुन्छ)'
                                          : 'Automatic sync is active (records are saved to cloud as you enter them)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              l10n.syncAllUpToDate,
                              style: TextStyle(
                                fontSize: 13,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: _isSyncing
                                  ? null
                                  : () => _handleSyncNow(h.id),
                              icon: const Icon(Icons.sync),
                              label: Text(l10n.syncNow),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else if (currentUser != null) ...[
                    // User is signed in but local household is not linked
                    const SizedBox(height: 12),
                    cloudHouseholdsAsync.when(
                      loading: () => const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16.0),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                      error: (err, stack) => const SizedBox.shrink(),
                      data: (cloudList) {
                        if (cloudList.isNotEmpty) {
                          final cloudHh = cloudList.first;
                          return Card(
                            color: theme.colorScheme.primaryContainer
                                .withValues(alpha: 0.5),
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.cloud_download_outlined,
                                        color: theme.colorScheme.primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          l10n.cloudHouseholdFoundTitle,
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    l10n.cloudHouseholdFoundSubtitle(
                                      cloudHh.name,
                                    ),
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  FilledButton.icon(
                                    onPressed: _isSyncing
                                        ? null
                                        : () => _handleConnectCloud(cloudHh),
                                    icon: _isSyncing
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(Icons.download),
                                    label: Text(
                                      _isSyncing
                                          ? l10n.loading
                                          : l10n.connectAndSync,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextButton(
                                    onPressed: _isSyncing
                                        ? null
                                        : () => _handleLinkHousehold(h),
                                    child: Text(
                                      l10n.linkHouseholdAction,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        } else {
                          // When no cloud household was found, automatic sync is already established.
                          return const SizedBox.shrink();
                        }
                      },
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 12),

          // 4. Offline Backup & Recovery Section
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.backupSection,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Icon(
                        Icons.upload_file_outlined,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    title: Text(l10n.exportBackup),
                    subtitle: Text(l10n.exportSubtitle),
                    trailing: _isExporting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: _isExporting ? null : _exportBackup,
                  ),
                  const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: theme.colorScheme.secondaryContainer,
                      child: Icon(
                        Icons.download_for_offline_outlined,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                    title: Text(l10n.restoreBackup),
                    subtitle: Text(l10n.restoreSubtitle),
                    trailing: _isRestoring
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: _isRestoring ? null : _restoreBackup,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
