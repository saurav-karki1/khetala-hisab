import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/repositories/auth_repository.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Shows dialog for archiving a worker, keeping all financial records safe.
Future<void> showArchiveWorkerDialog(
  BuildContext context,
  WidgetRef ref,
  Worker worker,
) async {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          Icon(Icons.archive_outlined, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(l10n.archiveWorker)),
        ],
      ),
      content: Text(l10n.archiveWorkerPrompt(worker.name)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton.tonal(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(l10n.archiveWorker),
        ),
      ],
    ),
  );

  if (confirmed != true) return;

  final householdId = ref.read(activeHouseholdIdProvider);
  const uuid = Uuid();
  final now = DateTime.now().toUtc();
  final audit = AuditEvent(
    id: uuid.v4(),
    householdId: householdId,
    entityType: 'Worker',
    entityId: worker.id,
    action: AuditAction.archiveAction,
    performedBy: 'device-owner',
    timestamp: now,
    beforeSnapshot: 'isActive: true',
    afterSnapshot: 'isActive: false',
  );

  final workerDao = ref.read(workerDaoProvider);
  await workerDao.archiveWorkerWithAudit(worker, audit, archive: true);
  ref.invalidate(workersStreamProvider(householdId));
  ref.read(syncCoordinatorProvider).triggerAutoSyncOnMutation(householdId);

  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.workerArchivedSuccess)),
    );
  }
}

/// Shows dialog for restoring an archived worker back to active status.
Future<void> showRestoreWorkerDialog(
  BuildContext context,
  WidgetRef ref,
  Worker worker,
) async {
  final l10n = AppLocalizations.of(context);
  final householdId = ref.read(activeHouseholdIdProvider);
  const uuid = Uuid();
  final now = DateTime.now().toUtc();
  final audit = AuditEvent(
    id: uuid.v4(),
    householdId: householdId,
    entityType: 'Worker',
    entityId: worker.id,
    action: AuditAction.restoreAction,
    performedBy: 'device-owner',
    timestamp: now,
    beforeSnapshot: 'isActive: false',
    afterSnapshot: 'isActive: true',
  );

  final workerDao = ref.read(workerDaoProvider);
  await workerDao.archiveWorkerWithAudit(worker, audit, archive: false);
  ref.invalidate(workersStreamProvider(householdId));
  ref.read(syncCoordinatorProvider).triggerAutoSyncOnMutation(householdId);

  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.restoreWorkerSuccess)),
    );
  }
}

/// Initiates the secure, multi-step permanent deletion flow for a worker.
///
/// Steps:
/// 1. Verifies that the worker has ZERO financial records (work entries, payments,
///    rate overrides, non-zero opening balance). If any exist, blocks permanent deletion.
/// 2. If zero records exist, displays confirmation dialog explaining consequences.
/// 3. Requires explicit account-owner re-authentication (Google Sign-In or Password).
/// 4. Permanently deletes the worker and syncs tombstone.
Future<void> showPermanentDeleteWorkerFlow(
  BuildContext context,
  WidgetRef ref,
  Worker worker,
) async {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);
  final workerDao = ref.read(workerDaoProvider);
  final householdId = ref.read(activeHouseholdIdProvider);

  // Step 1: Check financial summary
  final summary = await workerDao.getWorkerFinancialSummary(worker.id);

  if (summary.hasFinancialRecords) {
    if (!context.mounted) return;
    // Blocked: Show explanation and offer Archival instead
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.shield_outlined, color: theme.colorScheme.error),
            const SizedBox(width: 8),
            Expanded(child: Text(l10n.deleteWorkerPermanentBlocked)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.deleteWorkerBlockedReason(
                summary.workEntriesCount,
                summary.paymentEntriesCount,
                summary.currentBalance.formatAdaptive(),
              ),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Card(
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.5,
              ),
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    _SummaryRow(
                      label: l10n.workHistory,
                      value: '${summary.workEntriesCount} records',
                    ),
                    const Divider(height: 10),
                    _SummaryRow(
                      label: l10n.paymentHistory,
                      value: '${summary.paymentEntriesCount} records',
                    ),
                    const Divider(height: 10),
                    _SummaryRow(
                      label: l10n.balance,
                      value: summary.currentBalance.formatAdaptive(),
                      valueColor: theme.colorScheme.primary,
                      isBold: true,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              showArchiveWorkerDialog(context, ref, worker);
            },
            icon: const Icon(Icons.archive_outlined),
            label: Text(l10n.archiveWorkerInstead),
          ),
        ],
      ),
    );
    return;
  }

  // Step 2: Worker has 0 records. Show initial confirmation dialog.
  if (!context.mounted) return;
  final proceedToAuth = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error),
          const SizedBox(width: 8),
          Expanded(child: Text(l10n.deleteWorkerConfirmTitle)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.deleteWorkerConfirmWarning(worker.name)),
          const SizedBox(height: 12),
          Card(
            color: theme.colorScheme.surfaceContainerHighest.withValues(
              alpha: 0.5,
            ),
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  _SummaryRow(label: l10n.workers, value: worker.name, isBold: true),
                  if (worker.phone != null && worker.phone!.isNotEmpty) ...[
                    const Divider(height: 10),
                    _SummaryRow(label: 'Phone', value: worker.phone!),
                  ],
                  const Divider(height: 10),
                  _SummaryRow(
                    label: l10n.balance,
                    value: summary.currentBalance.formatAdaptive(),
                  ),
                ],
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
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(l10n.deleteWorker),
        ),
      ],
    ),
  );

  if (proceedToAuth != true) return;

  // Step 3: Account Owner Verification
  if (!context.mounted) return;
  final verified = await _promptOwnerReauthentication(context, ref);
  if (verified != true) return;

  // Step 4: Verification succeeded — perform permanent deletion
  const uuid = Uuid();
  final now = DateTime.now().toUtc();
  final audit = AuditEvent(
    id: uuid.v4(),
    householdId: householdId,
    entityType: 'Worker',
    entityId: worker.clientId,
    action: AuditAction.deleteAction,
    performedBy: 'device-owner',
    timestamp: now,
    beforeSnapshot: 'name: ${worker.name}, clientId: ${worker.clientId}',
    afterSnapshot: 'DELETED',
  );

  await workerDao.deleteWorkerWithAudit(worker, audit);
  ref.invalidate(workersStreamProvider(householdId));
  ref.read(syncCoordinatorProvider).triggerAutoSyncOnMutation(householdId);

  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.workerDeletedSuccess)),
    );
    // Pop back to worker list
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/workers');
    }
  }
}

/// Prompts the user for account-owner re-authentication based on their auth provider.
Future<bool> _promptOwnerReauthentication(
  BuildContext context,
  WidgetRef ref,
) async {
  final authRepo = ref.read(authRepositoryProvider);
  final providers = authRepo.currentAuthProviders;
  final currentUser = authRepo.currentUser;

  if (currentUser != null && providers.contains('google.com')) {
    return _promptGoogleReauth(context, authRepo);
  } else if (currentUser != null &&
      (providers.contains('password') || currentUser.email != null)) {
    return _promptPasswordReauth(context, authRepo);
  } else {
    // Offline / guest / stub account: require explicit phrase confirmation
    return _promptTextConfirmation(context);
  }
}

Future<bool> _promptGoogleReauth(
  BuildContext context,
  AuthRepository authRepo,
) async {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);

  final proceed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          Icon(Icons.security, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(l10n.reauthOwnerTitle)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.reauthOwnerPrompt),
          const SizedBox(height: 16),
          Text(
            'Signed in as: ${authRepo.currentUser?.email ?? authRepo.currentUser?.displayName ?? 'Google User'}',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(ctx).pop(true),
          icon: const Icon(Icons.login),
          label: Text(l10n.reauthWithGoogle),
        ),
      ],
    ),
  );

  if (proceed != true) return false;

  try {
    await authRepo.reauthenticateWithGoogle();
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Verification failed: $e'),
          backgroundColor: theme.colorScheme.error,
        ),
      );
    }
    return false;
  }
}

Future<bool> _promptPasswordReauth(
  BuildContext context,
  AuthRepository authRepo,
) async {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);
  final passwordController = TextEditingController();
  final formKey = GlobalKey<FormState>();
  bool obscure = true;

  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setDialogState) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.security, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(l10n.reauthOwnerTitle)),
            ],
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.enterPasswordPrompt),
                const SizedBox(height: 12),
                TextFormField(
                  controller: passwordController,
                  obscureText: obscure,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.password,
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscure ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () => setDialogState(() => obscure = !obscure),
                    ),
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Password required' : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.error,
                foregroundColor: theme.colorScheme.onError,
              ),
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.of(ctx).pop(true);
                }
              },
              child: Text(l10n.reauthWithPassword),
            ),
          ],
        );
      },
    ),
  );

  final password = passwordController.text.trim();
  passwordController.dispose();

  if (result != true || password.isEmpty) return false;

  try {
    await authRepo.reauthenticateWithPassword(password);
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Verification failed: $e'),
          backgroundColor: theme.colorScheme.error,
        ),
      );
    }
    return false;
  }
}

Future<bool> _promptTextConfirmation(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);
  final textController = TextEditingController();
  final formKey = GlobalKey<FormState>();

  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error),
          const SizedBox(width: 8),
          Expanded(child: Text(l10n.deleteWorkerConfirmTitle)),
        ],
      ),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.typeDeleteToConfirm),
            const SizedBox(height: 12),
            TextFormField(
              controller: textController,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'DELETE',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v?.trim().toUpperCase() != 'DELETE')
                      ? 'Type DELETE to confirm'
                      : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: () {
            if (formKey.currentState!.validate()) {
              Navigator.of(ctx).pop(true);
            }
          },
          child: Text(l10n.deleteWorker),
        ),
      ],
    ),
  );

  textController.dispose();
  return result == true;
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool isBold;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.isBold = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
