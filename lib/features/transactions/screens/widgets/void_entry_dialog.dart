import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Dialog for performing audited voids on work entries or payments.
class VoidEntryDialog extends ConsumerStatefulWidget {
  final WorkEntry? workEntry;
  final PaymentEntry? paymentEntry;

  const VoidEntryDialog.work({super.key, required WorkEntry entry})
    : workEntry = entry,
      paymentEntry = null;

  const VoidEntryDialog.payment({super.key, required PaymentEntry entry})
    : paymentEntry = entry,
      workEntry = null;

  @override
  ConsumerState<VoidEntryDialog> createState() => _VoidEntryDialogState();
}

class _VoidEntryDialogState extends ConsumerState<VoidEntryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;

    setState(() => _isSaving = true);
    final l10n = AppLocalizations.of(context);
    final householdId = ref.read(activeHouseholdIdProvider);
    final reason = _reasonController.text.trim();
    const uuid = Uuid();
    final now = DateTime.now().toUtc();

    try {
      if (widget.workEntry != null) {
        final dao = ref.read(workEntryDaoProvider);
        final voided = widget.workEntry!.voidWithReason(reason);
        final audit = AuditEvent(
          id: uuid.v4(),
          householdId: householdId,
          entityType: 'WorkEntry',
          entityId: voided.id,
          action: AuditAction.voidAction,
          performedBy: 'device-owner',
          timestamp: now,
          beforeSnapshot:
              'Status: active, Earnings: ${voided.earnings.inPaisa}',
          afterSnapshot: 'Status: voided, Reason: $reason',
        );
        await dao.voidWorkEntryWithAudit(voided, audit);
        ref.invalidate(workerBalanceProvider(voided.workerId));
        ref.invalidate(workerTransactionHistoryProvider(voided.workerId));
        ref.invalidate(dashboardStatsProvider(householdId));
      } else if (widget.paymentEntry != null) {
        final dao = ref.read(paymentEntryDaoProvider);
        final voided = widget.paymentEntry!.voidWithReason(reason);
        final audit = AuditEvent(
          id: uuid.v4(),
          householdId: householdId,
          entityType: 'PaymentEntry',
          entityId: voided.id,
          action: AuditAction.voidAction,
          performedBy: 'device-owner',
          timestamp: now,
          beforeSnapshot: 'Status: active, Amount: ${voided.amount.inPaisa}',
          afterSnapshot: 'Status: voided, Reason: $reason',
        );
        await dao.voidPaymentEntryWithAudit(voided, audit);
        ref.invalidate(workerBalanceProvider(voided.workerId));
        ref.invalidate(workerTransactionHistoryProvider(voided.workerId));
        ref.invalidate(dashboardStatsProvider(householdId));
      }

      ref.read(syncCoordinatorProvider).triggerAutoSyncOnMutation(householdId);

      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.entryVoided)));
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
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error),
          const SizedBox(width: 8),
          Text(l10n.voidEntry),
        ],
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Voiding removes this entry from the worker balance while preserving the audit history.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _reasonController,
              decoration: InputDecoration(
                labelText: l10n.voidReason,
                hintText: l10n.voidReasonHint,
              ),
              maxLines: 2,
              autofocus: true,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return l10n.requiredField;
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: _isSaving ? null : _submit,
          child: Text(l10n.confirmVoid),
        ),
      ],
    );
  }
}
