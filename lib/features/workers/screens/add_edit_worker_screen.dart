import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Form screen for creating or editing a worker profile.
///
/// Opening balance: enter as a signed whole-rupee integer.
///   Positive = money owed TO the worker (from previous notebook).
///   Negative = advance already paid to the worker.
///   Zero    = fresh start.
class AddEditWorkerScreen extends ConsumerStatefulWidget {
  final String? workerId;

  const AddEditWorkerScreen({super.key, this.workerId});

  @override
  ConsumerState<AddEditWorkerScreen> createState() =>
      _AddEditWorkerScreenState();
}

class _AddEditWorkerScreenState extends ConsumerState<AddEditWorkerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  /// Opening balance in whole rupees. Positive = owed to worker. Negative = advance paid.
  /// Stored as signed integer: stored as `rupees × 100` paisa in the database.
  final _openingBalanceController = TextEditingController(text: '0');

  bool _isActive = true;
  bool _isLoadingWorker = false;
  bool _isSaving = false;
  Worker? _existingWorker;

  /// True when the user has modified any field.
  bool get _isDirty {
    if (_existingWorker == null) {
      return _nameController.text.isNotEmpty ||
          _phoneController.text.isNotEmpty ||
          _addressController.text.isNotEmpty ||
          _openingBalanceController.text != '0';
    }
    return true; // Editing mode — always warn on back
  }

  @override
  void initState() {
    super.initState();
    if (widget.workerId != null) {
      _loadExistingWorker();
    }
  }

  Future<void> _loadExistingWorker() async {
    setState(() => _isLoadingWorker = true);
    final workerDao = ref.read(workerDaoProvider);
    final worker = await workerDao.getWorkerById(widget.workerId!);
    if (worker != null && mounted) {
      setState(() {
        _existingWorker = worker;
        _nameController.text = worker.name;
        _phoneController.text = worker.phone ?? '';
        _addressController.text = worker.address ?? '';

        // Display signed rupee opening balance
        final balancePaisa = worker.openingBalance.inPaisa;
        final balanceRupees =
            balancePaisa ~/ 100; // integer division, preserves sign
        _openingBalanceController.text = balanceRupees.toString();

        _isActive = worker.isActive;
        _isLoadingWorker = false;
      });
    } else if (mounted) {
      setState(() => _isLoadingWorker = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _openingBalanceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;

    setState(() => _isSaving = true);
    final l10n = AppLocalizations.of(context);
    final householdId = ref.read(activeHouseholdIdProvider);
    final workerDao = ref.read(workerDaoProvider);

    try {
      final name = _nameController.text.trim();
      final phone = _phoneController.text.trim().isEmpty
          ? null
          : _phoneController.text.trim();
      final address = _addressController.text.trim().isEmpty
          ? null
          : _addressController.text.trim();

      // Opening balance stored as signed paisa.
      // Positive = owed to worker. Negative = advance paid.
      final parsedRupees =
          int.tryParse(_openingBalanceController.text.trim()) ?? 0;
      final openingBalancePaisa = parsedRupees * 100;
      final openingBalance = Money.fromPaisa(openingBalancePaisa);

      const uuid = Uuid();
      final now = DateTime.now().toUtc();

      if (_existingWorker == null) {
        // Create new worker
        final newWorker = Worker(
          id: uuid.v4(),
          householdId: householdId,
          name: name,
          phone: phone,
          address: address,
          openingBalance: openingBalance,
          isActive: _isActive,
          createdAt: now,
          clientId: uuid.v4(),
        );

        final audit = AuditEvent(
          id: uuid.v4(),
          householdId: householdId,
          entityType: 'Worker',
          entityId: newWorker.id,
          action: AuditAction.create,
          performedBy: 'device-owner',
          timestamp: now,
          afterSnapshot: 'Name: $name, Opening: ${openingBalance.inPaisa}',
        );

        await workerDao.insertWorkerWithAudit(newWorker, audit);
      } else {
        // Update existing worker
        final updatedWorker = _existingWorker!.copyWith(
          name: name,
          phone: phone,
          address: address,
          isActive: _isActive,
          openingBalance: openingBalance,
        );

        final audit = AuditEvent(
          id: uuid.v4(),
          householdId: householdId,
          entityType: 'Worker',
          entityId: updatedWorker.id,
          action: AuditAction.correct,
          performedBy: 'device-owner',
          timestamp: now,
          beforeSnapshot: 'Name: ${_existingWorker!.name}',
          afterSnapshot: 'Name: $name, Active: $_isActive',
        );

        await workerDao.updateWorkerWithAudit(updatedWorker, audit);
      }

      ref.read(syncCoordinatorProvider).triggerAutoSyncOnMutation(householdId);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.workerSaved)));
        context.pop();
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

  /// Shows an "unsaved changes" confirmation dialog on back press.
  Future<bool> _onWillPop() async {
    if (!_isDirty) return true;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('परिवर्तनहरू त्याग्नुहुन्छ?'),
        content: const Text('तपाईंले प्रविष्ट गरेका तथ्याङ्क हराउनेछन्।'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('छोड्नुस्'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isEditing = widget.workerId != null;

    if (_isLoadingWorker) {
      return Scaffold(
        appBar: AppBar(
          title: Text(isEditing ? l10n.editWorker : l10n.addWorker),
        ),
        body: const LoadingView(),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) {
          context.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(isEditing ? l10n.editWorker : l10n.addWorker),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Name Field (required)
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: l10n.workerName,
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                textCapitalization: TextCapitalization.words,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return l10n.requiredField;
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Phone Field (optional)
              TextFormField(
                controller: _phoneController,
                decoration: InputDecoration(
                  labelText: l10n.phoneOptional,
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 16),

              // Address Field (optional — new)
              TextFormField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'ठेगाना (वैकल्पिक)',
                  hintText: 'जस्तै: गाउँ, जिल्ला',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
                textCapitalization: TextCapitalization.sentences,
                maxLines: 2,
              ),
              const SizedBox(height: 16),

              // Opening Balance Section
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.openingBalance,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Clear signed-balance explanation
                      Text(
                        'अघिल्लो हिसाबको शेष। सकारात्मक = कामदारलाई तिर्नु बाँकी। नकारात्मक = अग्रिम भुक्तानी भएको। ०  = नयाँ खाता।',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _openingBalanceController,
                        decoration: InputDecoration(
                          hintText: l10n.openingBalanceHint,
                          prefixText: 'रू ',
                          helperText: 'उदाहरण: 5000 वा -2000',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          signed: true,
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return l10n.requiredField;
                          }
                          if (val.contains('.')) {
                            return l10n.invalidAmount;
                          }
                          final parsed = int.tryParse(val.trim());
                          if (parsed == null) {
                            return l10n.invalidAmount;
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Active Switch (if editing)
              if (isEditing)
                SwitchListTile(
                  title: Text(l10n.isActive),
                  value: _isActive,
                  onChanged: (val) => setState(() => _isActive = val),
                ),

              const SizedBox(height: 24),

              // Save Button
              FilledButton.icon(
                onPressed: _isSaving ? null : _save,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save),
                label: Text(l10n.saveWorker),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
