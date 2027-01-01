import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/date_formatters.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery_item.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/nepali_date_picker.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

class _ProductRowData {
  final TextEditingController nameController;
  final TextEditingController qtyController;
  final TextEditingController customUnitController;
  String unit;

  _ProductRowData({
    String initialName = '',
    String initialQty = '',
    String initialCustomUnit = '',
  })  : unit = 'KG',
        nameController = TextEditingController(text: initialName),
        qtyController = TextEditingController(text: initialQty),
        customUnitController = TextEditingController(text: initialCustomUnit);

  void dispose() {
    nameController.dispose();
    qtyController.dispose();
    customUnitController.dispose();
  }

  String get finalUnit {
    if (unit == 'Custom') {
      final custom = customUnitController.text.trim();
      return custom.isNotEmpty ? custom : 'Unit';
    }
    return unit;
  }
}

/// Screen to record a produce delivery with multiple products.
class AddEditDeliveryScreen extends ConsumerStatefulWidget {
  final String? initialMerchantId;

  const AddEditDeliveryScreen({super.key, this.initialMerchantId});

  @override
  ConsumerState<AddEditDeliveryScreen> createState() =>
      _AddEditDeliveryScreenState();
}

class _AddEditDeliveryScreenState extends ConsumerState<AddEditDeliveryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();

  String? _selectedMerchantId;
  DateTime _deliveryDate = DateTime.now();
  bool _isSaving = false;

  final List<_ProductRowData> _products = [];

  static const List<String> _defaultUnits = [
    'KG',
    'Gram',
    'Piece',
    'Bundle',
    'Bora',
    'Dozen',
    'Custom',
  ];

  @override
  void initState() {
    super.initState();
    _selectedMerchantId = widget.initialMerchantId;
    // Start with 1 product row
    _products.add(_ProductRowData());
  }

  @override
  void dispose() {
    _notesController.dispose();
    for (final p in _products) {
      p.dispose();
    }
    super.dispose();
  }

  void _addProductRow() {
    setState(() {
      _products.add(_ProductRowData());
    });
  }

  void _removeProductRow(int index) {
    if (_products.length <= 1) return;
    setState(() {
      final removed = _products.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedMerchantId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a merchant')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final householdId = ref.read(activeHouseholdIdProvider);
      final dao = ref.read(produceDaoProvider);
      const uuid = Uuid();
      final now = DateTime.now().toUtc();
      final deliveryId = uuid.v4();

      final delivery = ProduceDelivery(
        id: deliveryId,
        householdId: householdId,
        merchantId: _selectedMerchantId!,
        deliveryDate: _deliveryDate,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        createdAt: now,
        clientId: uuid.v4(),
      );

      // Save delivery
      await dao.insertDelivery(delivery);

      // Save each product item
      for (final p in _products) {
        final item = ProduceDeliveryItem(
          id: uuid.v4(),
          householdId: householdId,
          deliveryId: deliveryId,
          productName: p.nameController.text.trim(),
          quantity: p.qtyController.text.trim(),
          unit: p.finalUnit,
          createdAt: now,
          clientId: uuid.v4(),
        );
        await dao.insertDeliveryItem(item);
      }

      if (mounted) {
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving delivery: $e')),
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
        title: Text(l10n.recordDelivery),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            // Merchant Selector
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
                  onChanged: (val) => setState(() => _selectedMerchantId = val),
                  validator: (val) => val == null ? 'Please select a merchant' : null,
                );
              },
            ),
            const SizedBox(height: 16),

            // Delivery Date (Nepali BS Date Picker)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined),
              title: Text(l10n.deliveryDate),
              subtitle: Text(
                AppDateFormatter.formatDual(_deliveryDate),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () async {
                final picked = await showNepaliDatePicker(
                  context: context,
                  initialDate: _deliveryDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2035),
                );
                if (picked != null) {
                  setState(() => _deliveryDate = picked);
                }
              },
            ),
            const Divider(),
            const SizedBox(height: 8),

            // Products Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Delivered Products',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextButton.icon(
                  onPressed: _addProductRow,
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(l10n.addProduct),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Product rows
            ...List.generate(_products.length, (index) {
              final p = _products[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: p.nameController,
                              decoration: InputDecoration(
                                labelText: l10n.productName,
                                hintText: 'e.g. Tomatoes, Potato',
                                isDense: true,
                              ),
                              validator: (val) =>
                                  val == null || val.trim().isEmpty
                                      ? 'Required'
                                      : null,
                            ),
                          ),
                          if (_products.length > 1)
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              tooltip: 'Remove',
                              onPressed: () => _removeProductRow(index),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: p.qtyController,
                              decoration: InputDecoration(
                                labelText: l10n.quantity,
                                hintText: 'e.g. 25 or 2.5',
                                isDense: true,
                              ),
                              keyboardType: const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              validator: (val) {
                                if (val == null || val.trim().isEmpty) {
                                  return 'Required';
                                }
                                if (double.tryParse(val.trim()) == null) {
                                  return 'Invalid';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<String>(
                              initialValue: p.unit,
                              decoration: InputDecoration(
                                labelText: l10n.unit,
                                isDense: true,
                              ),
                              items: _defaultUnits
                                  .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => p.unit = val);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      if (p.unit == 'Custom') ...[
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: p.customUnitController,
                          decoration: InputDecoration(
                            labelText: l10n.customUnit,
                            hintText: 'Enter unit name',
                            isDense: true,
                          ),
                          validator: (val) {
                            if (p.unit == 'Custom' &&
                                (val == null || val.trim().isEmpty)) {
                              return 'Enter custom unit';
                            }
                            return null;
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),

            const SizedBox(height: 12),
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
              onPressed: _isSaving ? null : _save,
              icon: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(l10n.save),
            ),
          ],
        ),
      ),
    );
  }
}
