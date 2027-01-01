import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/date_formatters.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/decimal_quantity.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/earnings_source.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/calculate_earnings.dart';
import 'package:digital_khetala_hisab_kitab/domain/usecases/resolve_applicable_rate.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/nepali_date_picker.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Screen for recording daily labor/work records.
class RecordWorkScreen extends ConsumerStatefulWidget {
  final String? initialWorkerId;

  const RecordWorkScreen({super.key, this.initialWorkerId});

  @override
  ConsumerState<RecordWorkScreen> createState() => _RecordWorkScreenState();
}

class _RecordWorkScreenState extends ConsumerState<RecordWorkScreen> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController(text: '1');
  final _manualEarningsController = TextEditingController();
  final _notesController = TextEditingController();

  String? _selectedWorkerId;
  String? _selectedWorkTypeId;
  DateTime _workDate = DateTime.now();
  AttendanceType _attendanceType = AttendanceType.fullDay;
  bool _useManualEarnings = false;
  bool _isSaving = false;

  final _resolveRateUseCase = const ResolveApplicableRate();
  final _calculateEarningsUseCase = const CalculateEarnings();

  @override
  void initState() {
    super.initState();
    _selectedWorkerId = widget.initialWorkerId;
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _manualEarningsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  /// Resolves the applicable rate given the selected worker, work type, and date.
  Future<Money?> _resolveCurrentRate() async {
    if (_selectedWorkTypeId == null) return null;

    final workTypeDao = ref.read(workTypeDaoProvider);
    final workType = await workTypeDao.getWorkTypeById(_selectedWorkTypeId!);
    if (workType == null) return null;

    if (_selectedWorkerId == null) {
      return workType.defaultRate;
    }

    final rateOverrideDao = ref.read(rateOverrideDaoProvider);
    final overrides = await rateOverrideDao.getOverridesForWorker(
      _selectedWorkerId!,
    );

    return _resolveRateUseCase.execute(
      workType: workType,
      overrides: overrides,
      workerId: _selectedWorkerId!,
      workDate: _workDate,
    );
  }

  /// Computes the earnings preview based on current form inputs.
  Future<Money?> _previewEarnings() async {
    if (_useManualEarnings) {
      final parsed = int.tryParse(_manualEarningsController.text.trim());
      if (parsed != null && parsed >= 0) {
        return _calculateEarningsUseCase.manualOverride(parsed);
      }
      return null;
    }

    final rate = await _resolveCurrentRate();
    if (rate == null) return null;

    final rawQty = _quantityController.text.trim();
    if (rawQty.isEmpty) return null;

    try {
      final quantity = DecimalQuantity.parse(rawQty, mustBePositive: true);
      return _calculateEarningsUseCase.execute(
        workAmount: quantity,
        applicableRate: rate,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() ||
        _selectedWorkerId == null ||
        _selectedWorkTypeId == null ||
        _isSaving) {
      return;
    }

    setState(() => _isSaving = true);
    final l10n = AppLocalizations.of(context);
    final householdId = ref.read(activeHouseholdIdProvider);
    final workEntryDao = ref.read(workEntryDaoProvider);

    try {
      final applicableRate = await _resolveCurrentRate();
      if (applicableRate == null) {
        throw StateError('Could not resolve applicable rate');
      }

      final rawQty = _quantityController.text.trim();
      final quantity = DecimalQuantity.parse(rawQty, mustBePositive: true);

      final Money finalEarnings;
      final EarningsSource earningsSource;

      if (_useManualEarnings) {
        final parsed = int.parse(_manualEarningsController.text.trim());
        finalEarnings = _calculateEarningsUseCase.manualOverride(parsed);
        earningsSource = EarningsSource.manualOverride;
      } else {
        finalEarnings = _calculateEarningsUseCase.execute(
          workAmount: quantity,
          applicableRate: applicableRate,
        );
        earningsSource = EarningsSource.calculated;
      }

      const uuid = Uuid();
      final now = DateTime.now().toUtc();

      final entry = WorkEntry(
        id: uuid.v4(),
        householdId: householdId,
        workerId: _selectedWorkerId!,
        workTypeId: _selectedWorkTypeId!,
        workDate: _workDate,
        applicableRate: applicableRate,
        workAmount: quantity,
        earnings: finalEarnings,
        earningsSource: earningsSource,
        attendanceType: _attendanceType,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        status: WorkEntryStatus.active,
        createdAt: now,
        createdBy: 'device-owner',
        clientId: uuid.v4(),
      );

      final audit = AuditEvent(
        id: uuid.v4(),
        householdId: householdId,
        entityType: 'WorkEntry',
        entityId: entry.id,
        action: AuditAction.create,
        performedBy: 'device-owner',
        timestamp: now,
        afterSnapshot:
            'Worker: $_selectedWorkerId, Rate: ${applicableRate.inPaisa}, Earnings: ${finalEarnings.inPaisa}',
      );

      await workEntryDao.insertWorkEntryWithAudit(entry, audit);
      ref.invalidate(workerBalanceProvider(_selectedWorkerId!));
      ref.invalidate(workerTransactionHistoryProvider(_selectedWorkerId!));
      ref.invalidate(dashboardStatsProvider(householdId));
      ref.read(syncCoordinatorProvider).triggerAutoSyncOnMutation(householdId);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.workEntrySaved)));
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

  Future<void> _openWorkTypePicker(
    List<WorkType> workTypes,
    FormFieldState<String> fieldState,
  ) async {
    FocusScope.of(context).unfocus();
    final result = await showModalBottomSheet<_WorkTypePickerResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => _WorkTypePickerSheet(
        workTypes: workTypes,
        selectedWorkTypeId: _selectedWorkTypeId,
      ),
    );
    if (!mounted || result == null) return;

    switch (result) {
      case _SelectedWorkType(:final workTypeId):
        setState(() => _selectedWorkTypeId = workTypeId);
        fieldState.didChange(workTypeId);
      case _AddNewWorkType():
        final newWorkTypeId = await context.push<String>('/work-types/add');
        if (newWorkTypeId != null && mounted) {
          setState(() => _selectedWorkTypeId = newWorkTypeId);
          fieldState.didChange(newWorkTypeId);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final householdId = ref.watch(activeHouseholdIdProvider);
    final workersAsync = ref.watch(workersStreamProvider(householdId));
    final workTypesAsync = ref.watch(workTypesStreamProvider(householdId));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        // Only warn if the user has made some selections or entries
        final isDirty =
            _selectedWorkerId != null ||
            _selectedWorkTypeId != null ||
            _notesController.text.isNotEmpty ||
            (_useManualEarnings && _manualEarningsController.text.isNotEmpty);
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
        appBar: AppBar(title: Text(l10n.recordWorkTitle)),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // 1. Worker Selector
              workersAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => ErrorView(message: e.toString()),
                data: (workers) => DropdownButtonFormField<String>(
                  initialValue: _selectedWorkerId,
                  decoration: InputDecoration(
                    labelText: l10n.selectWorker,
                    prefixIcon: const Icon(Icons.person_outline),
                  ),
                  items: workers
                      .where((w) => w.isActive || w.id == _selectedWorkerId)
                      .map(
                        (w) =>
                            DropdownMenuItem(value: w.id, child: Text(w.name)),
                      )
                      .toList(),
                  onChanged: (val) {
                    setState(() => _selectedWorkerId = val);
                  },
                  validator: (v) => v == null ? l10n.requiredField : null,
                ),
              ),
              const SizedBox(height: 16),

              // 2. Searchable Work Type Selector with inline "Add Work Type"
              workTypesAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => ErrorView(message: e.toString()),
                data: (workTypes) {
                  WorkType? selectedWorkType;
                  if (_selectedWorkTypeId != null) {
                    for (final wt in workTypes) {
                      if (wt.id == _selectedWorkTypeId) {
                        selectedWorkType = wt;
                        break;
                      }
                    }
                  }

                  return FormField<String>(
                    initialValue: _selectedWorkTypeId,
                    validator: (_) =>
                        _selectedWorkTypeId == null ? l10n.requiredField : null,
                    builder: (fieldState) => InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _openWorkTypePicker(workTypes, fieldState),
                      child: InputDecorator(
                        isEmpty: selectedWorkType == null,
                        decoration: InputDecoration(
                          labelText: l10n.selectWorkType,
                          prefixIcon: const Icon(Icons.grass_outlined),
                          suffixIcon: const Icon(Icons.arrow_drop_down),
                          errorText: fieldState.errorText,
                        ),
                        child: selectedWorkType == null
                            ? const SizedBox.shrink()
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _formatWorkTypeTitle(selectedWorkType),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${selectedWorkType.defaultRate.formatAdaptive()} / ${selectedWorkType.unitLabelEn}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // 3. Work Date Picker — displays Nepali BS calendar
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: Text(l10n.workDate),
                subtitle: Text(
                  AppDateFormatter.formatDual(_workDate),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () async {
                  // Use Nepali BS date picker; returns AD DateTime internally
                  final picked = await showNepaliDatePicker(
                    context: context,
                    initialDate: _workDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null) {
                    setState(() => _workDate = picked);
                  }
                },
              ),
              const Divider(),
              const SizedBox(height: 8),

              // 4. Attendance Type
              DropdownButtonFormField<AttendanceType>(
                initialValue: _attendanceType,
                decoration: InputDecoration(
                  labelText: l10n.attendanceType,
                  prefixIcon: const Icon(Icons.access_time_outlined),
                ),
                items: [
                  DropdownMenuItem(
                    value: AttendanceType.fullDay,
                    child: Text(l10n.fullDay),
                  ),
                  DropdownMenuItem(
                    value: AttendanceType.partialDay,
                    child: Text(l10n.partialDay),
                  ),
                  DropdownMenuItem(
                    value: AttendanceType.manual,
                    child: Text(l10n.manualAttendance),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _attendanceType = val);
                },
              ),
              const SizedBox(height: 16),

              // 5. Work Quantity
              TextFormField(
                controller: _quantityController,
                decoration: InputDecoration(
                  labelText: l10n.workAmount,
                  hintText: l10n.workAmountHint,
                  prefixIcon: const Icon(Icons.format_list_numbered),
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() {}),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return l10n.requiredField;
                  try {
                    DecimalQuantity.parse(v.trim(), mustBePositive: true);
                    return null;
                  } catch (_) {
                    return l10n.invalidNumber;
                  }
                },
              ),
              const SizedBox(height: 16),

              // 6. Manual Earnings Toggle & Field
              SwitchListTile(
                title: Text(l10n.manualEarningsToggle),
                value: _useManualEarnings,
                onChanged: (val) => setState(() => _useManualEarnings = val),
              ),
              if (_useManualEarnings) ...[
                const SizedBox(height: 8),
                TextFormField(
                  controller: _manualEarningsController,
                  decoration: InputDecoration(
                    labelText: l10n.manualEarningsAmount,
                    prefixText: 'रू ',
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  validator: (v) {
                    if (!_useManualEarnings) {
                      return null;
                    }
                    if (v == null || v.trim().isEmpty) {
                      return l10n.requiredField;
                    }
                    if (v.contains('.')) {
                      return l10n.invalidAmount;
                    }
                    final n = int.tryParse(v.trim());
                    if (n == null || n < 0) {
                      return l10n.invalidAmount;
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 16),

              // 7. Live Earnings Preview Card
              FutureBuilder<Money?>(
                future: _previewEarnings(),
                builder: (context, snapshot) {
                  final preview = snapshot.data;
                  return Card(
                    color: Theme.of(
                      context,
                    ).colorScheme.primaryContainer.withValues(alpha: 0.5),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.earningsPreview,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onPrimaryContainer,
                                  ),
                                ),
                                FutureBuilder<Money?>(
                                  future: _resolveCurrentRate(),
                                  builder: (ctx, rateSnap) {
                                    final rate = rateSnap.data;
                                    if (rate == null) {
                                      return const SizedBox.shrink();
                                    }
                                    return Text(
                                      '${l10n.applicableRate}: ${rate.formatAdaptive()}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onPrimaryContainer,
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            preview != null
                                ? preview.formatAdaptive()
                                : 'रू ०.००',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(
                                context,
                              ).colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              // 8. Notes
              TextFormField(
                controller: _notesController,
                decoration: InputDecoration(
                  labelText: l10n.notesOptional,
                  prefixIcon: const Icon(Icons.notes_outlined),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 24),

              // 9. Save Button
              FilledButton.icon(
                onPressed: _isSaving ? null : _submit,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save),
                label: Text(l10n.saveWorkEntry),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatWorkTypeTitle(WorkType wt) {
  final en = wt.nameEn.trim();
  final ne = wt.nameNe.trim();
  if (en.isEmpty) return ne;
  if (ne.isEmpty) return en;
  return '$en / $ne';
}

String _formatWorkTypeSubtitle(WorkType wt) {
  final unitEn = wt.unitLabelEn.trim();
  final unitNe = wt.unitLabelNe.trim();
  final rate = wt.defaultRate.formatAdaptive();
  if (unitNe.isEmpty || unitNe == unitEn) {
    return '$rate / $unitEn';
  }
  return '$rate / $unitEn ($unitNe)';
}

sealed class _WorkTypePickerResult {
  const _WorkTypePickerResult();
}

final class _SelectedWorkType extends _WorkTypePickerResult {
  final String workTypeId;
  const _SelectedWorkType(this.workTypeId);
}

final class _AddNewWorkType extends _WorkTypePickerResult {
  const _AddNewWorkType();
}

class _WorkTypePickerSheet extends StatefulWidget {
  final List<WorkType> workTypes;
  final String? selectedWorkTypeId;

  const _WorkTypePickerSheet({
    required this.workTypes,
    required this.selectedWorkTypeId,
  });

  @override
  State<_WorkTypePickerSheet> createState() => _WorkTypePickerSheetState();
}

class _WorkTypePickerSheetState extends State<_WorkTypePickerSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<WorkType> get _filteredWorkTypes {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.workTypes;
    return widget.workTypes.where((wt) {
      return wt.nameEn.toLowerCase().contains(q) ||
          wt.nameNe.toLowerCase().contains(q) ||
          wt.unitLabelEn.toLowerCase().contains(q) ||
          wt.unitLabelNe.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final filtered = _filteredWorkTypes;
    final maxHeight = MediaQuery.of(context).size.height * 0.75;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.selectWorkType,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: l10n.searchWorkTypes,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        ),
                  isDense: true,
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            widget.workTypes.isEmpty
                                ? Icons.grass_outlined
                                : Icons.search_off,
                            size: 40,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.workTypes.isEmpty
                                ? l10n.noWorkTypesYet
                                : l10n.noWorkTypesFound,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final wt = filtered[index];
                        final isSelected = wt.id == widget.selectedWorkTypeId;
                        return ListTile(
                          leading: Icon(
                            Icons.grass_outlined,
                            color: isSelected
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                          title: Text(
                            _formatWorkTypeTitle(wt),
                            style: TextStyle(
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                          subtitle: Text(_formatWorkTypeSubtitle(wt)),
                          trailing: isSelected
                              ? Icon(
                                  Icons.check_circle,
                                  color: theme.colorScheme.primary,
                                )
                              : null,
                          selected: isSelected,
                          onTap: () => Navigator.of(
                            context,
                          ).pop(_SelectedWorkType(wt.id)),
                        );
                      },
                    ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () =>
                      Navigator.of(context).pop(const _AddNewWorkType()),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.addWorkType),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
