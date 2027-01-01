import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/date_formatters.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Confirmation dialog for safely deleting an individual work entry.
///
/// In accordance with financial accounting standards:
/// - Displays worker name, date, work type, quantity, rate, and total earnings.
/// - Warns clearly about the balance impact before user confirms.
/// - Voids the record with an audited reason and triggers cloud synchronization.
class DeleteWorkEntryDialog extends ConsumerStatefulWidget {
  final WorkEntry entry;
  final String workerName;
  final String workTypeName;
  final String unitLabel;

  const DeleteWorkEntryDialog({
    super.key,
    required this.entry,
    required this.workerName,
    required this.workTypeName,
    required this.unitLabel,
  });

  @override
  ConsumerState<DeleteWorkEntryDialog> createState() =>
      _DeleteWorkEntryDialogState();
}

class _DeleteWorkEntryDialogState extends ConsumerState<DeleteWorkEntryDialog> {
  bool _isDeleting = false;

  Future<void> _confirmDelete() async {
    if (_isDeleting) return;
    setState(() => _isDeleting = true);

    final l10n = AppLocalizations.of(context);
    final householdId = ref.read(activeHouseholdIdProvider);
    const uuid = Uuid();
    final now = DateTime.now().toUtc();

    try {
      final dao = ref.read(workEntryDaoProvider);
      final voided = widget.entry.voidWithReason('Deleted by user');
      final audit = AuditEvent(
        id: uuid.v4(),
        householdId: householdId,
        entityType: 'WorkEntry',
        entityId: voided.id,
        action: AuditAction.voidAction,
        performedBy: 'device-owner',
        timestamp: now,
        beforeSnapshot:
            'Status: active, Task: ${widget.workTypeName}, Earnings: ${widget.entry.earnings.inPaisa}',
        afterSnapshot: 'Status: voided, Reason: Deleted by user',
      );

      await dao.voidWorkEntryWithAudit(voided, audit);

      // Invalidate relevant providers to force fresh balance calculations
      ref.invalidate(workerBalanceProvider(voided.workerId));
      ref.invalidate(workerTransactionHistoryProvider(voided.workerId));
      ref.invalidate(dashboardStatsProvider(householdId));
      ref.invalidate(workEntriesStreamProvider(voided.workerId));

      ref.read(syncCoordinatorProvider).triggerAutoSyncOnMutation(householdId);

      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.deleteWorkEntrySuccess)),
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
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final entry = widget.entry;
    final dateDual = AppDateFormatter.formatDual(entry.workDate);

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.delete_outline, color: theme.colorScheme.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.deleteWorkEntry,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Details summary card
            Card(
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.5,
              ),
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    _InfoRow(
                      label: l10n.workers,
                      value: widget.workerName,
                      isBold: true,
                    ),
                    const Divider(height: 12),
                    _InfoRow(
                      label: l10n.workDate,
                      value: dateDual,
                    ),
                    const Divider(height: 12),
                    _InfoRow(
                      label: l10n.task,
                      value: widget.workTypeName,
                    ),
                    const Divider(height: 12),
                    _InfoRow(
                      label: '${entry.workAmount} ${widget.unitLabel}',
                      value:
                          '${entry.applicableRate.formatAdaptive()} / ${widget.unitLabel}',
                    ),
                    const Divider(height: 12),
                    _InfoRow(
                      label: l10n.totalEarnings,
                      value: entry.earnings.formatAdaptive(),
                      valueColor: theme.colorScheme.error,
                      isBold: true,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Warning Container
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: theme.colorScheme.error.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: theme.colorScheme.error,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.deleteWorkEntryWarning(
                        entry.earnings.formatAdaptive(),
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isDeleting ? null : () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: _isDeleting ? null : _confirmDelete,
          icon: _isDeleting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.delete_outline, size: 18),
          label: Text(l10n.deleteWorkEntry),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool isBold;

  const _InfoRow({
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
