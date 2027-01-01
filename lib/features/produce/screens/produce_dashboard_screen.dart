import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/stat_card.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Produce Dashboard providing overview of merchants, deliveries, settlements, and reports.
class ProduceDashboardScreen extends ConsumerWidget {
  const ProduceDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final householdId = ref.watch(activeHouseholdIdProvider);

    final merchantsAsync = ref.watch(produceMerchantsStreamProvider(householdId));
    final unsettledItemsAsync =
        ref.watch(produceHouseholdUnsettledItemsStreamProvider(householdId));
    final outstandingSettlementsAsync =
        ref.watch(produceOutstandingSettlementsStreamProvider(householdId));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.produceDashboard),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: l10n.reports,
            onPressed: () => context.push('/produce/reports'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(produceMerchantsStreamProvider(householdId));
          ref.invalidate(produceHouseholdUnsettledItemsStreamProvider(householdId));
          ref.invalidate(produceOutstandingSettlementsStreamProvider(householdId));
        },
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            // Top Summary Cards
            Row(
              children: [
                Expanded(
                  child: StatCard(
                    title: l10n.merchants,
                    value: merchantsAsync.when(
                      data: (m) => '${m.length}',
                      loading: () => '...',
                      error: (_, _) => '0',
                    ),
                    icon: Icons.storefront_outlined,
                    color: theme.colorScheme.primary,
                    onTap: () => context.push('/produce/merchants'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StatCard(
                    title: l10n.unsettledProduce,
                    value: unsettledItemsAsync.when(
                      data: (items) => '${items.length}',
                      loading: () => '...',
                      error: (_, _) => '0',
                    ),
                    icon: Icons.inventory_2_outlined,
                    color: Colors.orange.shade700,
                    onTap: () => context.push('/produce/settlement'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            StatCard(
              title: l10n.outstandingPaymentReport,
              value: outstandingSettlementsAsync.when(
                data: (s) => '${s.length}',
                loading: () => '...',
                error: (_, _) => '0',
              ),
              subtitle: l10n.statusUnpaid,
              icon: Icons.pending_actions_outlined,
              color: Colors.red.shade700,
              onTap: () => context.push('/produce/reports'),
            ),

            const SizedBox(height: 24),
            Text(
              l10n.produce,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            // 4 Primary Menu Cards
            _ProduceMenuCard(
              title: l10n.merchants,
              subtitle: 'Manage buyers and view merchant profiles',
              icon: Icons.storefront,
              color: theme.colorScheme.primary,
              onTap: () => context.push('/produce/merchants'),
            ),
            const SizedBox(height: 10),
            _ProduceMenuCard(
              title: l10n.monthlyRecords,
              subtitle: 'Deliveries grouped by Nepali calendar month',
              icon: Icons.calendar_month_outlined,
              color: Colors.teal.shade700,
              onTap: () => context.push('/produce/merchants'),
            ),
            const SizedBox(height: 10),
            _ProduceMenuCard(
              title: l10n.settlement,
              subtitle: 'Reconcile delivered quantities and record payments',
              icon: Icons.handshake_outlined,
              color: Colors.green.shade800,
              onTap: () => context.push('/produce/settlement'),
            ),
            const SizedBox(height: 10),
            _ProduceMenuCard(
              title: l10n.reports,
              subtitle: 'Generate and share professional PDF statements',
              icon: Icons.description_outlined,
              color: Colors.indigo.shade700,
              onTap: () => context.push('/produce/reports'),
            ),

            const SizedBox(height: 80),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/produce/deliveries/add'),
        icon: const Icon(Icons.add),
        label: Text(l10n.recordDelivery),
      ),
    );
  }
}

class _ProduceMenuCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ProduceMenuCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        title: Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      ),
    );
  }
}
