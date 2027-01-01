import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/date_formatters.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/audit_event.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/nepali_date_picker.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Screen for recording payments.
///
/// The payment type selector has been removed from the UI. Payments are always
/// stored with [PaymentType.payment]. The balance formula handles advance/overpayment
/// automatically:
///   balance = opening_balance + SUM(ACTIVE earnings) − SUM(ACTIVE payments)
///
/// If a payment exceeds the outstanding balance, the surplus becomes an advance
/// credit (negative balance) visible on the worker's profile. Users do not
/// need to classify payments manually — the ledger math is self-consistent.
class RecordPaymentScreen extends ConsumerStatefulWidget {
  final String? initialWorkerId;

  const RecordPaymentScreen({super.key, this.initialWorkerId});

  @override
  ConsumerState<RecordPaymentScreen> createState() =>
      _RecordPaymentScreenState();
}

class _RecordPaymentScreenState extends ConsumerState<RecordPaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _notesController = TextEditingController();

  String? _selectedWorkerId;
  DateTime _paymentDate = DateTime.now();
  bool _isSaving = false;

  /// True when the form has been changed from its initial state.
  bool get _isDirty =>
      _amountController.text.isNotEmpty || _notesController.text.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _selectedWorkerId = widget.initialWorkerId;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  /// Returns the current balance for the selected worker, or null if not loaded.
  Future<Money?> _getCurrentBalance() async {
    if (_selectedWorkerId == null) return null;
    try {
      final repo = ref.read(workerLedgerRepositoryProvider);
      final balance = await repo.getWorkerBalance(_selectedWorkerId!);
      return balance.netBalance;
    } catch (_) {
      return null;
    }
  }

  /// Computes balance after applying the entered payment amount.
  Future<Money?> _getBalanceAfterPayment() async {
    final currentBalance = await _getCurrentBalance();
    if (currentBalance == null) return null;
    final parsed = int.tryParse(_amountController.text.trim());
    if (parsed == null || parsed <= 0) return null;
    final paymentAmount = Money.fromRupees(parsed);
    return currentBalance - paymentAmount;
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
    final paymentEntryDao = ref.read(paymentEntryDaoProvider);

    try {
      final amountRupees = int.parse(_amountController.text.trim());
      final paymentAmount = Money.fromRupees(amountRupees);

      const uuid = Uuid();
      final now = DateTime.now().toUtc();

      // Payment type is always PAYMENT. The balance formula (earnings - payments)
      // handles advances and overpayments automatically via negative balances.
      // This keeps the ledger simple and consistent.
      const paymentType = PaymentType.payment;

      final payment = PaymentEntry(
        id: uuid.v4(),
        householdId: householdId,
        workerId: _selectedWorkerId!,
        paymentDate: _paymentDate,
        amount: paymentAmount,
        paymentType: paymentType,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        status: PaymentEntryStatus.active,
        createdAt: now,
        createdBy: 'device-owner',
        clientId: uuid.v4(),
      );

      final audit = AuditEvent(
        id: uuid.v4(),
        householdId: householdId,
        entityType: 'PaymentEntry',
        entityId: payment.id,
        action: AuditAction.create,
        performedBy: 'device-owner',
        timestamp: now,
        afterSnapshot:
            'Worker: $_selectedWorkerId, Amount: ${paymentAmount.inPaisa}, Type: ${paymentType.name}',
      );

      await paymentEntryDao.insertPaymentEntryWithAudit(payment, audit);
      ref.invalidate(workerBalanceProvider(_selectedWorkerId!));
      ref.invalidate(workerTransactionHistoryProvider(_selectedWorkerId!));
      ref.invalidate(dashboardStatsProvider(householdId));
      ref.read(syncCoordinatorProvider).triggerAutoSyncOnMutation(householdId);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.paymentSaved)));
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

  /// Shows an "unsaved changes" confirmation dialog on back press when dirty.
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
    final householdId = ref.watch(activeHouseholdIdProvider);
    final workersAsync = ref.watch(workersStreamProvider(householdId));

    return PopScope(
      // Allow pop when clean; intercept when dirty to warn about unsaved data
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) {
          context.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.recordPaymentTitle)),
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
                  onChanged: (val) => setState(() => _selectedWorkerId = val),
                  validator: (v) => v == null ? l10n.requiredField : null,
                ),
              ),
              const SizedBox(height: 16),

              // 2. Payment Date Picker — Nepali BS calendar
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: Text(l10n.paymentDate),
                subtitle: Text(
                  AppDateFormatter.formatDual(_paymentDate),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () async {
                  final picked = await showNepaliDatePicker(
                    context: context,
                    initialDate: _paymentDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (picked != null) {
                    setState(() => _paymentDate = picked);
                  }
                },
              ),
              const Divider(),
              const SizedBox(height: 8),

              // 3. Current Balance Preview (before this payment)
              if (_selectedWorkerId != null)
                FutureBuilder<Money?>(
                  future: _getCurrentBalance(),
                  builder: (context, snapshot) {
                    final balance = snapshot.data;
                    if (balance == null) return const SizedBox.shrink();
                    final isPositive = balance.inPaisa > 0;
                    final isNegative = balance.inPaisa < 0;
                    return Card(
                      color: isNegative
                          ? Colors.amber.shade50
                          : Theme.of(context).colorScheme.surfaceContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'हालको शेष (यो भुक्तानी भन्दा पहिले)',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isPositive
                                  ? '${balance.formatAdaptive()} तिर्नु बाँकी'
                                  : isNegative
                                  ? '${balance.abs().formatAdaptive()} अग्रिम क्रेडिट'
                                  : 'खाता फिर्ता',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: isNegative
                                        ? Colors.amber.shade900
                                        : Theme.of(
                                            context,
                                          ).colorScheme.onSurface,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

              const SizedBox(height: 16),

              // 4. Payment Amount (Whole Rupees)
              TextFormField(
                controller: _amountController,
                decoration: InputDecoration(
                  labelText: l10n.paymentAmount,
                  hintText: l10n.paymentAmountHint,
                  prefixText: 'रू ',
                  prefixIcon: const Icon(Icons.attach_money),
                ),
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return l10n.requiredField;
                  if (v.contains('.')) return l10n.invalidAmount;
                  final n = int.tryParse(v.trim());
                  if (n == null || n <= 0) return l10n.invalidAmount;
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // 5. Balance After Payment Preview
              if (_selectedWorkerId != null &&
                  _amountController.text.isNotEmpty)
                FutureBuilder<Money?>(
                  future: _getBalanceAfterPayment(),
                  builder: (context, snapshot) {
                    final afterBalance = snapshot.data;
                    if (afterBalance == null) return const SizedBox.shrink();
                    final isAdvance = afterBalance.inPaisa < 0;
                    return Card(
                      color: isAdvance
                          ? Colors.orange.shade50
                          : Colors.green.shade50,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'यो भुक्तानी पछिको शेष',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isAdvance
                                  ? '${afterBalance.abs().formatAdaptive()} अग्रिम क्रेडिट'
                                  : afterBalance.inPaisa == 0
                                  ? 'खाता पूर्ण फिर्ता (NPR ०)'
                                  : '${afterBalance.formatAdaptive()} तिर्नु बाँकी',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: isAdvance
                                        ? Colors.orange.shade900
                                        : Colors.green.shade900,
                                  ),
                            ),
                            if (isAdvance) ...[
                              const SizedBox(height: 4),
                              Text(
                                'यो भुक्तानी बाँकी रकम भन्दा बढी छ। थप रकम अग्रिम क्रेडिटको रूपमा दर्ता हुनेछ।',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: Colors.orange.shade800),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),

              const SizedBox(height: 16),

              // 6. Notes (Optional)
              TextFormField(
                controller: _notesController,
                decoration: InputDecoration(
                  labelText: l10n.notesOptional,
                  hintText: 'जस्तै: पूर्ण भुक्तानी, आंशिक भुक्तानी, आदि',
                  prefixIcon: const Icon(Icons.notes_outlined),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 24),

              // 7. Save Button
              FilledButton.icon(
                onPressed: _isSaving ? null : _submit,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save),
                label: Text(l10n.savePayment),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
