import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nepali_utils/nepali_utils.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/data/local/daos/produce_dao.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_delivery_item.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_merchant.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_installment.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_payment_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_settlement.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/empty_state_view.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Merchant details screen displaying monthly grouped produce deliveries and settlements.
class MerchantDetailScreen extends ConsumerWidget {
  final String merchantId;

  const MerchantDetailScreen({super.key, required this.merchantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final householdId = ref.watch(activeHouseholdIdProvider);
    final merchantsAsync = ref.watch(produceMerchantsStreamProvider(householdId));

    return merchantsAsync.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (err, _) => Scaffold(body: ErrorView(message: err.toString())),
      data: (merchants) {
        final merchant = merchants.cast<ProduceMerchant?>().firstWhere(
              (m) => m?.id == merchantId,
              orElse: () => null,
            );

        if (merchant == null) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.merchants)),
            body: EmptyStateView(
              icon: Icons.storefront_outlined,
              title: l10n.noMerchantsFound,
              message: 'Merchant not found.',
            ),
          );
        }

        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              title: Text(merchant.name),
              actions: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: l10n.editMerchant,
                  onPressed: () =>
                      context.push('/produce/merchants/${merchant.id}/edit'),
                ),
                IconButton(
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  tooltip: l10n.reports,
                  onPressed: () => context.push('/produce/reports?merchantId=${merchant.id}'),
                ),
              ],
              bottom: TabBar(
                tabs: [
                  Tab(text: l10n.monthlyRecords),
                  Tab(text: l10n.settlement),
                  Tab(text: l10n.unsettledProduce),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                _MerchantMonthlyDeliveriesTab(merchant: merchant),
                _MerchantSettlementsTab(merchant: merchant),
                _MerchantUnsettledItemsTab(merchant: merchant),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => context.push(
                '/produce/deliveries/add?merchantId=${merchant.id}',
              ),
              icon: const Icon(Icons.add),
              label: Text(l10n.recordDelivery),
            ),
          ),
        );
      },
    );
  }
}

// =============================================================================
// Tab 1: Monthly Deliveries Tab
// =============================================================================

class _MerchantMonthlyDeliveriesTab extends ConsumerWidget {
  final ProduceMerchant merchant;

  const _MerchantMonthlyDeliveriesTab({required this.merchant});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final deliveriesAsync =
        ref.watch(produceDeliveriesStreamProvider(merchant.id));

    return deliveriesAsync.when(
      loading: () => const LoadingView(),
      error: (err, _) => ErrorView(message: err.toString()),
      data: (deliveries) {
        if (deliveries.isEmpty) {
          return EmptyStateView(
            icon: Icons.local_shipping_outlined,
            title: l10n.noDeliveriesFound,
            message: 'No deliveries recorded yet for this merchant.',
            actionLabel: l10n.recordDelivery,
            onAction: () => context.push(
              '/produce/deliveries/add?merchantId=${merchant.id}',
            ),
          );
        }

        // Group deliveries by BS month
        final Map<int, List<ProduceDelivery>> groups = {};
        for (final d in deliveries) {
          final bs = d.deliveryDate.toNepaliDateTime();
          final key = bs.year * 100 + bs.month;
          groups.putIfAbsent(key, () => []).add(d);
        }

        final sortedKeys = groups.keys.toList()..sort((a, b) => b.compareTo(a));

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          itemCount: sortedKeys.length,
          itemBuilder: (context, index) {
            final key = sortedKeys[index];
            final groupDeliveries = groups[key]!;
            final sampleBs = groupDeliveries.first.deliveryDate.toNepaliDateTime();
            final monthName = NepaliDateFormat.MMMM().format(sampleBs);
            final year = NepaliDateFormat.y().format(sampleBs);
            final groupTitle = '$monthName $year';

            return Card(
              margin: const EdgeInsets.only(bottom: 16),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: Theme.of(context)
                      .colorScheme
                      .outlineVariant
                      .withValues(alpha: 0.6),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Month Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          groupTitle,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .primaryContainer
                                .withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${groupDeliveries.length} ${l10n.deliveries}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),

                    // Deliveries within this BS month
                    ...groupDeliveries.map(
                      (delivery) => _DeliveryDetailCard(delivery: delivery),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _DeliveryDetailCard extends ConsumerWidget {
  final ProduceDelivery delivery;

  const _DeliveryDetailCard({required this.delivery});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final dao = ref.watch(produceDaoProvider);

    return FutureBuilder<List<ProduceDeliveryItem>>(
      future: dao.getItemsForDelivery(delivery.id),
      builder: (context, snapshot) {
        final items = snapshot.data ?? const [];
        final bsDate = delivery.deliveryDate.toNepaliDateTime();
        final formattedDate =
            NepaliDateFormat('yyyy MMMM d, EEEE').format(bsDate);

        final allSettled =
            items.isNotEmpty && items.every((i) => i.isSettled);

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today,
                        size: 15,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        formattedDate,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  if (items.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: allSettled
                            ? Colors.green.withValues(alpha: 0.12)
                            : Colors.orange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        allSettled ? 'Settled' : 'Unsettled',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: allSettled
                              ? Colors.green.shade800
                              : Colors.orange.shade900,
                        ),
                      ),
                    ),
                ],
              ),
              if (delivery.notes != null && delivery.notes!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  delivery.notes!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
              const SizedBox(height: 8),

              // Items table
              if (items.isEmpty)
                const Text(
                  'No products recorded',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: items.map((item) {
                    return Chip(
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      label: Text(
                        '${item.productName}: ${item.quantity} ${item.unit}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      backgroundColor: item.isSettled
                          ? theme.colorScheme.surfaceContainerLow
                          : Colors.amber.shade50,
                      avatar: Icon(
                        item.isSettled
                            ? Icons.check_circle_outline
                            : Icons.schedule,
                        size: 14,
                        color: item.isSettled ? Colors.green : Colors.orange,
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        );
      },
    );
  }
}

// =============================================================================
// Tab 2: Settlements Tab
// =============================================================================

class _MerchantSettlementsTab extends ConsumerWidget {
  final ProduceMerchant merchant;

  const _MerchantSettlementsTab({required this.merchant});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settlementsAsync =
        ref.watch(produceSettlementsStreamProvider(merchant.id));
    final dao = ref.watch(produceDaoProvider);

    return settlementsAsync.when(
      loading: () => const LoadingView(),
      error: (err, _) => ErrorView(message: err.toString()),
      data: (settlements) {
        if (settlements.isEmpty) {
          return EmptyStateView(
            icon: Icons.handshake_outlined,
            title: l10n.noSettlementsFound,
            message: 'No quantity reconciliations recorded yet.',
            actionLabel: l10n.reconcileQuantity,
            onAction: () => context.push(
              '/produce/settlement?merchantId=${merchant.id}',
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: settlements.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final settlement = settlements[index];
            return _SettlementCard(settlement: settlement, dao: dao);
          },
        );
      },
    );
  }
}

class _SettlementCard extends StatelessWidget {
  final ProduceSettlement settlement;
  final ProduceDao dao;

  const _SettlementCard({required this.settlement, required this.dao});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bsDate = settlement.settlementDate.toNepaliDateTime();
    final formattedDate = NepaliDateFormat('yyyy MMMM d').format(bsDate);

    Color statusColor;
    String statusLabel;
    switch (settlement.paymentStatus) {
      case ProducePaymentStatus.paid:
        statusColor = Colors.green;
        statusLabel = 'Fully Paid';
        break;
      case ProducePaymentStatus.partial:
        statusColor = Colors.orange;
        statusLabel = 'Partially Paid';
        break;
      case ProducePaymentStatus.unpaid:
        statusColor = Colors.red;
        statusLabel = 'Unpaid';
        break;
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
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    settlement.reconciledPeriodLabel,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Settled on: $formattedDate',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const Divider(height: 20),

            // Financial Summary Row
            FutureBuilder<int>(
              future: dao.getTotalReceivedPaisaForSettlement(settlement.id),
              builder: (context, snapshot) {
                final receivedPaisa = snapshot.data ?? 0;
                final remainingPaisa =
                    settlement.agreedAmountPaisa - receivedPaisa;

                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _AmountColumn(
                      label: 'Agreed',
                      paisa: settlement.agreedAmountPaisa,
                    ),
                    _AmountColumn(
                      label: 'Received',
                      paisa: receivedPaisa,
                      color: Colors.green.shade700,
                    ),
                    _AmountColumn(
                      label: 'Remaining',
                      paisa: remainingPaisa > 0 ? remainingPaisa : 0,
                      color: remainingPaisa > 0 ? Colors.red.shade700 : Colors.grey,
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 12),
            // Reconciled Items count
            FutureBuilder<List<ProduceDeliveryItem>>(
              future: dao.getItemsForSettlement(settlement.id),
              builder: (context, snapshot) {
                final items = snapshot.data ?? const [];
                return Text(
                  'Reconciled items: ${items.length}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                );
              },
            ),

            if (settlement.paymentStatus != ProducePaymentStatus.paid) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonalIcon(
                  onPressed: () => _showAddPaymentDialog(context, settlement, dao),
                  icon: const Icon(Icons.payment, size: 16),
                  label: const Text('Record Payment'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showAddPaymentDialog(
    BuildContext context,
    ProduceSettlement settlement,
    ProduceDao dao,
  ) {
    final amountController = TextEditingController();
    final notesController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Record Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountController,
              decoration: const InputDecoration(
                labelText: 'Amount (NPR)',
                prefixText: 'रू ',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              autofocus: true,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesController,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final rupees = int.tryParse(amountController.text.trim());
              if (rupees == null || rupees <= 0) return;

              final installment = ProducePaymentInstallment(
                id: DateTime.now().millisecondsSinceEpoch.toString(),
                householdId: settlement.householdId,
                settlementId: settlement.id,
                paymentDate: DateTime.now().toUtc(),
                amountPaisa: rupees * 100,
                notes: notesController.text.trim().isEmpty
                    ? null
                    : notesController.text.trim(),
                createdAt: DateTime.now().toUtc(),
                clientId: DateTime.now().millisecondsSinceEpoch.toString(),
              );

              await dao.insertPaymentInstallment(installment);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _AmountColumn extends StatelessWidget {
  final String label;
  final int paisa;
  final Color? color;

  const _AmountColumn({
    required this.label,
    required this.paisa,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Colors.grey),
        ),
        const SizedBox(height: 2),
        Text(
          Money.fromPaisa(paisa).formatAdaptive(),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// Tab 3: Unsettled Items Tab
// =============================================================================

class _MerchantUnsettledItemsTab extends ConsumerWidget {
  final ProduceMerchant merchant;

  const _MerchantUnsettledItemsTab({required this.merchant});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final unsettledItemsAsync =
        ref.watch(produceUnsettledItemsStreamProvider(merchant.id));

    return unsettledItemsAsync.when(
      loading: () => const LoadingView(),
      error: (err, _) => ErrorView(message: err.toString()),
      data: (items) {
        if (items.isEmpty) {
          return EmptyStateView(
            icon: Icons.check_circle_outline,
            title: 'All Produce Settled',
            message: 'All recorded produce items have been reconciled.',
          );
        }

        // Aggregate quantities by product name and unit
        final Map<String, Map<String, double>> aggregations = {};
        for (final item in items) {
          final qty = double.tryParse(item.quantity) ?? 0.0;
          aggregations.putIfAbsent(item.productName, () => {});
          aggregations[item.productName]![item.unit] =
              (aggregations[item.productName]![item.unit] ?? 0.0) + qty;
        }

        return Column(
          children: [
            // Top Summary Card
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Unreconciled Quantities',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.orange.shade900,
                        ),
                      ),
                      Text(
                        '${items.length} items',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  ...aggregations.entries.map((entry) {
                    final product = entry.key;
                    final unitSummaries = entry.value.entries
                        .map((u) => '${u.value.toStringAsFixed(u.value.truncateToDouble() == u.value ? 0 : 2)} ${u.key}')
                        .join(', ');
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(product, style: const TextStyle(fontWeight: FontWeight.w500)),
                          Text(unitSummaries, style: const TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => context.push(
                        '/produce/settlement?merchantId=${merchant.id}',
                      ),
                      icon: const Icon(Icons.handshake_outlined),
                      label: Text(l10n.reconcileQuantity),
                    ),
                  ),
                ],
              ),
            ),

            // Itemized list
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final item = items[index];
                  return ListTile(
                    tileColor: Theme.of(context).colorScheme.surfaceContainerLow,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    title: Text(
                      item.productName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: item.notes != null ? Text(item.notes!) : null,
                    trailing: Text(
                      '${item.quantity} ${item.unit}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
