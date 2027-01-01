import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/date_formatters.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_rate_override.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/empty_state_view.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Screen for viewing and adding worker-specific rate overrides for a work type.
class ManageRateOverridesScreen extends ConsumerStatefulWidget {
  final String workTypeId;
  final String workTypeName;

  const ManageRateOverridesScreen({
    super.key,
    required this.workTypeId,
    required this.workTypeName,
  });

  @override
  ConsumerState<ManageRateOverridesScreen> createState() =>
      _ManageRateOverridesScreenState();
}

class _ManageRateOverridesScreenState
    extends ConsumerState<ManageRateOverridesScreen> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dao = ref.watch(rateOverrideDaoProvider);
    final householdId = ref.watch(activeHouseholdIdProvider);
    final workersAsync = ref.watch(workersStreamProvider(householdId));

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.workTypeName}: ${l10n.rateOverrides}'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddOverrideDialog(context),
        icon: const Icon(Icons.add),
        label: Text(l10n.addRateOverride),
      ),
      body: StreamBuilder<List<WorkerRateOverride>>(
        stream: dao.watchOverridesForWorkType(widget.workTypeId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingView();
          }
          if (snapshot.hasError) {
            return ErrorView(message: snapshot.error.toString());
          }

          final overrides = snapshot.data ?? [];
          if (overrides.isEmpty) {
            return EmptyStateView(
              icon: Icons.tune,
              title: l10n.noOverrides,
              message:
                  'No custom rate overrides configured for this work type.',
              actionLabel: l10n.addRateOverride,
              onAction: () => _showAddOverrideDialog(context),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
            itemCount: overrides.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final ro = overrides[index];
              final worker = workersAsync.value?.cast<Worker?>().firstWhere(
                (w) => w?.id == ro.workerId,
                orElse: () => null,
              );

              final workerName = worker?.name ?? 'Worker ID: ${ro.workerId}';
              final fromStr = AppDateFormatter.formatDisplay(ro.effectiveFrom);
              final toStr = ro.effectiveTo != null
                  ? AppDateFormatter.formatDisplay(ro.effectiveTo!)
                  : 'Active';

              return Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(
                    workerName,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('$fromStr → $toStr'),
                  trailing: Text(
                    ro.rate.formatAdaptive(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showAddOverrideDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => _AddOverrideDialog(workTypeId: widget.workTypeId),
    );
  }
}

class _AddOverrideDialog extends ConsumerStatefulWidget {
  final String workTypeId;

  const _AddOverrideDialog({required this.workTypeId});

  @override
  ConsumerState<_AddOverrideDialog> createState() => _AddOverrideDialogState();
}

class _AddOverrideDialogState extends ConsumerState<_AddOverrideDialog> {
  final _formKey = GlobalKey<FormState>();
  final _rateController = TextEditingController();
  String? _selectedWorkerId;
  DateTime _effectiveFrom = DateTime.now();
  DateTime? _effectiveTo;
  bool _isSaving = false;

  @override
  void dispose() {
    _rateController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() ||
        _selectedWorkerId == null ||
        _isSaving) {
      return;
    }

    setState(() => _isSaving = true);
    final l10n = AppLocalizations.of(context);
    final householdId = ref.read(activeHouseholdIdProvider);
    final dao = ref.read(rateOverrideDaoProvider);

    try {
      final rateRupees = int.parse(_rateController.text.trim());
      const uuid = Uuid();
      final now = DateTime.now().toUtc();

      final override = WorkerRateOverride(
        id: uuid.v4(),
        workerId: _selectedWorkerId!,
        workTypeId: widget.workTypeId,
        rate: Money.fromRupees(rateRupees),
        effectiveFrom: _effectiveFrom,
        effectiveTo: _effectiveTo,
        clientId: uuid.v4(),
      );

      final audit = AuditEvent(
        id: uuid.v4(),
        householdId: householdId,
        entityType: 'WorkerRateOverride',
        entityId: override.id,
        action: AuditAction.create,
        performedBy: 'device-owner',
        timestamp: now,
        afterSnapshot:
            'Worker: $_selectedWorkerId, Rate: ${override.rate.inPaisa}',
      );

      await dao.insertOverrideWithAudit(override, audit);
      ref.read(syncCoordinatorProvider).triggerAutoSyncOnMutation(householdId);

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.rateOverrideSaved)));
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
    final householdId = ref.watch(activeHouseholdIdProvider);
    final workersAsync = ref.watch(workersStreamProvider(householdId));

    return AlertDialog(
      title: Text(l10n.addRateOverride),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Worker Dropdown
              workersAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text(e.toString()),
                data: (workers) => DropdownButtonFormField<String>(
                  initialValue: _selectedWorkerId,
                  decoration: InputDecoration(labelText: l10n.selectWorker),
                  items: workers
                      .map(
                        (w) =>
                            DropdownMenuItem(value: w.id, child: Text(w.name)),
                      )
                      .toList(),
                  onChanged: (val) => setState(() => _selectedWorkerId = val),
                  validator: (v) => v == null ? l10n.requiredField : null,
                ),
              ),
              const SizedBox(height: 12),

              // Rate in Rupees
              TextFormField(
                controller: _rateController,
                decoration: InputDecoration(
                  labelText: l10n.overrideRate,
                  prefixText: 'रू ',
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return l10n.requiredField;
                  if (v.contains('.')) return l10n.invalidAmount;
                  final n = int.tryParse(v.trim());
                  if (n == null || n < 0) return l10n.invalidAmount;
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // Effective From Date
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.effectiveFrom),
                subtitle: Text(AppDateFormatter.formatDisplay(_effectiveFrom)),
                trailing: const Icon(Icons.calendar_today, size: 20),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _effectiveFrom,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null) {
                    setState(() => _effectiveFrom = picked);
                  }
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _submit,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
