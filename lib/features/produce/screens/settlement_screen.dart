import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nepali_utils/nepali_utils.dart';
import 'package:uuid/uuid.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/date_formatters.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery_item.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_installment.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_settlement.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/nepali_date_picker.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Screen allowing users to select unsettled produce items, reconcile quantities,
/// and record agreed financial amount & initial payments.
class SettlementScreen extends ConsumerStatefulWidget {
  final String? initialMerchantId;

  const SettlementScreen({super.key, this.initialMerchantId});

  @override
  ConsumerState<SettlementScreen> createState() => _SettlementScreenState();
}

class _SettlementScreenState extends ConsumerState<SettlementScreen> {
  final _formKey = GlobalKey<FormState>();
  final _periodController = TextEditingController();
  final _agreedAmountController = TextEditingController();
  final _receivedAmountController = TextEditingController();
  final _notesController = TextEditingController();

  String? _selectedMerchantId;
  DateTime _settlementDate = DateTime.now();
  final Set<String> _selectedItemIds = {};
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _selectedMerchantId = widget.initialMerchantId;

    // Set default period label from current BS month & year
    final nowBs = DateTime.now().toNepaliDateTime();
    final monthName = NepaliDateFormat.MMMM().format(nowBs);
    final year = NepaliDateFormat.y().format(nowBs);
    _periodController.text = '$monthName $year';

    _agreedAmountController.addListener(() => setState(() {}));
    _receivedAmountController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _periodController.dispose();
    _agreedAmountController.dispose();
    _receivedAmountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  int get _agreedAmountRupees =>
      int.tryParse(_agreedAmountController.text.trim()) ?? 0;
  int get _receivedAmountRupees =>
      int.tryParse(_receivedAmountController.text.trim()) ?? 0;
  int get _remainingAmountRupees {
    final rem = _agreedAmountRupees - _receivedAmountRupees;
    return rem > 0 ? rem : 0;
  }

  Future<void> _saveSettlement(List<ProduceDeliveryItem> allItems) async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedMerchantId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a merchant')),
      );
      return;
    }
    if (_selectedItemIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one delivery item to settle'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final householdId = ref.read(activeHouseholdIdProvider);
      final dao = ref.read(produceDaoProvider);
      const uuid = Uuid();
      final now = DateTime.now().toUtc();
      final settlementId = uuid.v4();

      final agreedPaisa = _agreedAmountRupees * 100;
      final receivedPaisa = _receivedAmountRupees * 100;

      ProducePaymentStatus status;
      if (agreedPaisa > 0) {
        if (receivedPaisa >= agreedPaisa) {
          status = ProducePaymentStatus.paid;
        } else if (receivedPaisa > 0) {
          status = ProducePaymentStatus.partial;
        } else {
          status = ProducePaymentStatus.unpaid;
        }
      } else {
        status = receivedPaisa > 0
            ? ProducePaymentStatus.partial
            : ProducePaymentStatus.unpaid;
      }

      final settlement = ProduceSettlement(
        id: settlementId,
        householdId: householdId,
        merchantId: _selectedMerchantId!,
        settlementDate: _settlementDate,
        reconciledPeriodLabel: _periodController.text.trim(),
        agreedAmountPaisa: agreedPaisa,
        paymentStatus: status,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        createdAt: now,
        clientId: uuid.v4(),
      );

      ProducePaymentInstallment? initialPayment;
      if (receivedPaisa > 0) {
        initialPayment = ProducePaymentInstallment(
          id: uuid.v4(),
          householdId: householdId,
          settlementId: settlementId,
          paymentDate: _settlementDate,
          amountPaisa: receivedPaisa,
          notes: 'Received at settlement',
          createdAt: now,
          clientId: uuid.v4(),
        );
      }

      await dao.createSettlementWithItems(
        settlement: settlement,
        deliveryItemIds: _selectedItemIds.toList(),
        initialPayment: initialPayment,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Settlement completed successfully')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving settlement: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final householdId = ref.watch(activeHouseholdIdProvider);
    final merchantsAsync = ref.watch(produceMerchantsStreamProvider(householdId));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.reconcileQuantity),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            // 1. Merchant Selector
            merchantsAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (err, _) => ErrorView(message: err.toString()),
              data: (merchants) {
                return DropdownButtonFormField<String>(
                  initialValue: _selectedMerchantId,
                  decoration: InputDecoration(
                    labelText: l10n.merchants,
                    prefixIcon: const Icon(Icons.storefront_outlined),
                    border: const OutlineInputBorder(),
                  ),
                  items: merchants
                      .map(
                        (m) => DropdownMenuItem(
                          value: m.id,
                          child: Text(m.name),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedMerchantId = val;
                      _selectedItemIds.clear();
                    });
                  },
                  validator: (val) => val == null ? 'Please select a merchant' : null,
                );
              },
            ),
            const SizedBox(height: 16),

            // 2. Settlement Date (Nepali BS Calendar)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined),
              title: const Text('Settlement Date'),
              subtitle: Text(
                AppDateFormatter.formatDual(_settlementDate),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () async {
                final picked = await showNepaliDatePicker(
                  context: context,
                  initialDate: _settlementDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2035),
                );
                if (picked != null) {
                  setState(() => _settlementDate = picked);
                }
              },
            ),
            const Divider(),
            const SizedBox(height: 8),

            // 3. Reconciled Period Label
            TextFormField(
              controller: _periodController,
              decoration: InputDecoration(
                labelText: l10n.reconciledPeriod,
                hintText: 'e.g. Kartik 2081, Week 1',
                prefixIcon: const Icon(Icons.date_range_outlined),
                border: const OutlineInputBorder(),
              ),
              validator: (val) =>
                  val == null || val.trim().isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 16),

            // 4. Unsettled Items Section
            if (_selectedMerchantId != null) ...[
              _buildUnsettledItemsPicker(context, theme, l10n),
              const SizedBox(height: 16),
            ],

            // 5. Financial Inputs Card
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Payment Details',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Total Agreed Amount
                    TextFormField(
                      controller: _agreedAmountController,
                      decoration: InputDecoration(
                        labelText: l10n.agreedAmount,
                        prefixText: 'रू ',
                        hintText: '0',
                        border: const OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return null;
                        if (int.tryParse(val.trim()) == null) {
                          return 'Enter whole rupees';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    // Amount Received Today
                    TextFormField(
                      controller: _receivedAmountController,
                      decoration: InputDecoration(
                        labelText: l10n.amountReceivedToday,
                        prefixText: 'रू ',
                        hintText: '0',
                        border: const OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return null;
                        final rec = int.tryParse(val.trim());
                        if (rec == null) return 'Enter whole rupees';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Calculated Remaining Balance Preview
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.remainingAmount,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            'रू $_remainingAmountRupees',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: _remainingAmountRupees > 0
                                  ? Colors.red.shade700
                                  : Colors.green.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),
            TextFormField(
              controller: _notesController,
              decoration: InputDecoration(
                labelText: l10n.notes,
                prefixIcon: const Icon(Icons.notes),
                border: const OutlineInputBorder(),
              ),
              maxLines: 2,
            ),

            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _isSaving ? null : () => _saveSettlement(const []),
              icon: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.handshake),
              label: Text(l10n.settleSelected),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnsettledItemsPicker(
    BuildContext context,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    final unsettledAsync =
        ref.watch(produceUnsettledItemsStreamProvider(_selectedMerchantId!));

    return unsettledAsync.when(
      loading: () => const LinearProgressIndicator(),
      error: (e, _) => ErrorView(message: e.toString()),
      data: (items) {
        if (items.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'No unsettled items found for this merchant.',
                    style: TextStyle(color: Colors.green, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          );
        }

        final allSelected =
            items.isNotEmpty && _selectedItemIds.length == items.length;

        // Calculate summary of selected items
        final selectedItems =
            items.where((i) => _selectedItemIds.contains(i.id)).toList();
        final Map<String, Map<String, double>> aggregations = {};
        for (final item in selectedItems) {
          final qty = double.tryParse(item.quantity) ?? 0.0;
          aggregations.putIfAbsent(item.productName, () => {});
          aggregations[item.productName]![item.unit] =
              (aggregations[item.productName]![item.unit] ?? 0.0) + qty;
        }

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Select Items to Settle (${_selectedItemIds.length}/${items.length})',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          if (allSelected) {
                            _selectedItemIds.clear();
                          } else {
                            _selectedItemIds.addAll(items.map((i) => i.id));
                          }
                        });
                      },
                      child: Text(allSelected ? 'Deselect All' : 'Select All'),
                    ),
                  ],
                ),
                const Divider(height: 8),

                // Selected Quantities Summary
                if (selectedItems.isNotEmpty) ...[
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer
                          .withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Selected Reconciled Quantities:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ...aggregations.entries.map((entry) {
                          final unitStr = entry.value.entries
                              .map((u) =>
                                  '${u.value.toStringAsFixed(u.value.truncateToDouble() == u.value ? 0 : 2)} ${u.key}')
                              .join(', ');
                          return Text(
                            '• ${entry.key}: $unitStr',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],

                // Checkbox list
                ...items.map((item) {
                  final isChecked = _selectedItemIds.contains(item.id);
                  return CheckboxListTile(
                    value: isChecked,
                    dense: true,
                    title: Text(
                      item.productName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: item.notes != null ? Text(item.notes!) : null,
                    secondary: Text(
                      '${item.quantity} ${item.unit}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _selectedItemIds.add(item.id);
                        } else {
                          _selectedItemIds.remove(item.id);
                        }
                      });
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }
}
