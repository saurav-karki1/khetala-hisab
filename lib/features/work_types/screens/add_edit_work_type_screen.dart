import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Screen for adding or editing a work type.
class AddEditWorkTypeScreen extends ConsumerStatefulWidget {
  final String? workTypeId;

  const AddEditWorkTypeScreen({super.key, this.workTypeId});

  @override
  ConsumerState<AddEditWorkTypeScreen> createState() =>
      _AddEditWorkTypeScreenState();
}

class _AddEditWorkTypeScreenState extends ConsumerState<AddEditWorkTypeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameEnController = TextEditingController();
  final _nameNeController = TextEditingController();
  final _rateController = TextEditingController();
  final _unitEnController = TextEditingController(text: 'day');
  final _unitNeController = TextEditingController(text: 'दिन');

  bool _isActive = true;
  bool _isLoading = false;
  bool _isSaving = false;
  WorkType? _existing;

  @override
  void initState() {
    super.initState();
    if (widget.workTypeId != null) {
      _loadExisting();
    }
  }

  Future<void> _loadExisting() async {
    setState(() => _isLoading = true);
    final dao = ref.read(workTypeDaoProvider);
    final wt = await dao.getWorkTypeById(widget.workTypeId!);
    if (wt != null && mounted) {
      setState(() {
        _existing = wt;
        _nameEnController.text = wt.nameEn;
        _nameNeController.text = wt.nameNe;
        _rateController.text = (wt.defaultRate.inPaisa ~/ 100).toString();
        _unitEnController.text = wt.unitLabelEn;
        _unitNeController.text = wt.unitLabelNe;
        _isActive = wt.isActive;
        _isLoading = false;
      });
    } else if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameEnController.dispose();
    _nameNeController.dispose();
    _rateController.dispose();
    _unitEnController.dispose();
    _unitNeController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;

    setState(() => _isSaving = true);
    final l10n = AppLocalizations.of(context);
    final householdId = ref.read(activeHouseholdIdProvider);
    final dao = ref.read(workTypeDaoProvider);

    try {
      final rateRupees = int.parse(_rateController.text.trim());
      final defaultRate = Money.fromRupees(rateRupees);
      const uuid = Uuid();
      final now = DateTime.now().toUtc();

      String savedWorkTypeId;
      if (_existing == null) {
        final newWt = WorkType(
          id: uuid.v4(),
          householdId: householdId,
          nameEn: _nameEnController.text.trim(),
          nameNe: _nameNeController.text.trim(),
          defaultRate: defaultRate,
          unitLabelEn: _unitEnController.text.trim(),
          unitLabelNe: _unitNeController.text.trim(),
          isActive: _isActive,
          clientId: uuid.v4(),
        );

        final audit = AuditEvent(
          id: uuid.v4(),
          householdId: householdId,
          entityType: 'WorkType',
          entityId: newWt.id,
          action: AuditAction.create,
          performedBy: 'device-owner',
          timestamp: now,
          afterSnapshot: '${newWt.nameEn} rate: ${defaultRate.inPaisa}',
        );

        await dao.insertWorkTypeWithAudit(newWt, audit);
        savedWorkTypeId = newWt.id;
      } else {
        final updated = WorkType(
          id: _existing!.id,
          householdId: _existing!.householdId,
          nameEn: _nameEnController.text.trim(),
          nameNe: _nameNeController.text.trim(),
          defaultRate: defaultRate,
          unitLabelEn: _unitEnController.text.trim(),
          unitLabelNe: _unitNeController.text.trim(),
          isActive: _isActive,
          syncStatus: _existing!.syncStatus,
          clientId: _existing!.clientId,
        );

        final audit = AuditEvent(
          id: uuid.v4(),
          householdId: householdId,
          entityType: 'WorkType',
          entityId: updated.id,
          action: AuditAction.correct,
          performedBy: 'device-owner',
          timestamp: now,
          beforeSnapshot: 'Rate: ${_existing!.defaultRate.inPaisa}',
          afterSnapshot: 'Rate: ${defaultRate.inPaisa}',
        );

        await dao.updateWorkTypeWithAudit(updated, audit);
        savedWorkTypeId = updated.id;
      }

      ref.read(syncCoordinatorProvider).triggerAutoSyncOnMutation(householdId);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.workTypeSaved)));
        context.pop(savedWorkTypeId);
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
    final isEditing = widget.workTypeId != null;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: Text(isEditing ? l10n.editWorkType : l10n.addWorkType),
        ),
        body: const LoadingView(),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final isDirty =
            _nameEnController.text.isNotEmpty ||
            _nameNeController.text.isNotEmpty ||
            _rateController.text.isNotEmpty;
        if (!isDirty) {
          context.pop();
          return;
        }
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
        if ((confirmed ?? false) && context.mounted) {
          context.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(isEditing ? l10n.editWorkType : l10n.addWorkType),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _nameEnController,
                decoration: InputDecoration(
                  labelText: l10n.nameEnglish,
                  prefixIcon: const Icon(Icons.title),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? l10n.requiredField : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameNeController,
                decoration: InputDecoration(
                  labelText: l10n.nameNepali,
                  prefixIcon: const Icon(Icons.translate),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? l10n.requiredField : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _rateController,
                decoration: InputDecoration(
                  labelText: l10n.defaultRate,
                  prefixText: 'रू ',
                  prefixIcon: const Icon(Icons.attach_money),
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
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _unitEnController,
                      decoration: InputDecoration(labelText: l10n.unitEnglish),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? l10n.requiredField
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _unitNeController,
                      decoration: InputDecoration(labelText: l10n.unitNepali),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? l10n.requiredField
                          : null,
                    ),
                  ),
                ],
              ),
              if (isEditing) ...[
                const SizedBox(height: 16),
                SwitchListTile(
                  title: Text(l10n.isActive),
                  value: _isActive,
                  onChanged: (val) => setState(() => _isActive = val),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _isSaving ? null : _save,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save),
                label: Text(l10n.saveWorkType),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
