import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/date_formatters.dart';
import 'package:digital_khetala_hisab_kitab/data/repositories/worker_ledger_repository.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/branded_loading_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/empty_state_view.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/stat_card.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Main Dashboard screen.
///
/// Displays:
///  - Active workers count
///  - Total outstanding earnings owed to workers (sum of positive balances)
///  - Total advances or excess payments outstanding (sum of negative balances)
///  - Quick action buttons (Add Worker, Record Work, Record Payment)
///  - Recent work and payment activity
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final householdAsync = ref.watch(activeHouseholdProvider);

    return householdAsync.when(
      loading: () => const BrandedLoadingScreen(),
      error: (err, _) => Scaffold(
        body: ErrorView(
          message: l10n.error(err.toString()),
          onRetry: () => ref.invalidate(activeHouseholdProvider),
        ),
      ),
      data: (household) {
        final statsAsync = ref.watch(dashboardStatsProvider(household.id));
        final recentAsync = ref.watch(recentActivityProvider(household.id));

        return Scaffold(
          appBar: AppBar(
            title: const Text('Digital Khetala Hisab Kitab'),
            actions: [
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: l10n.settings,
                onPressed: () => context.push('/settings'),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () async {
              await ref
                  .read(syncCoordinatorProvider)
                  .syncNow(household.id, forceFullPull: true);
              ref.invalidate(dashboardStatsProvider(household.id));
              ref.invalidate(recentActivityProvider(household.id));
            },
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              children: [
                // 1. Metric Cards
                statsAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (err, _) => Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Text(
                      l10n.error(err.toString()),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                  data: (stats) => Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: StatCard(
                              title: l10n.activeWorkers,
                              value: '${stats.totalActiveWorkers}',
                              icon: Icons.people_alt_outlined,
                              color: Theme.of(context).colorScheme.primary,
                              onTap: () => context.go('/workers'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: StatCard(
                              title: l10n.totalOwed,
                              value: stats.totalOwedToWorkers.formatAdaptive(),
                              icon: Icons.arrow_outward,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: StatCard(
                              title: l10n.totalAdvances,
                              value: stats.totalAdvancesPaid.formatAdaptive(),
                              icon: Icons.call_received,
                              color: Colors.amber.shade800,
                            ),
                          ),
                        ],
                      ),
                      if (stats.pendingConflictsCount > 0) ...[
                        const SizedBox(height: 8),
                        Card(
                          color: Colors.red.shade50,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  color: Colors.red.shade800,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    l10n.syncConflicts,
                                    style: TextStyle(
                                      color: Colors.red.shade900,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 2. Quick Actions
                Text(
                  l10n.quickActions,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _QuickActionButton(
                        icon: Icons.person_add_alt_1_outlined,
                        label: l10n.addWorker,
                        onTap: () => context.push('/workers/add'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _QuickActionButton(
                        icon: Icons.edit_calendar_outlined,
                        label: l10n.recordWork,
                        onTap: () => context.push('/work-entries/record'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _QuickActionButton(
                        icon: Icons.payments_outlined,
                        label: l10n.recordPayment,
                        onTap: () => context.push('/payments/record'),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // 3. Recent Activity Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        l10n.recentActivity,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/transactions'),
                      child: Text(l10n.viewAll),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // 4. Recent Activity Items
                recentAsync.when(
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16.0),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (err, _) => ErrorView(message: err.toString()),
                  data: (items) {
                    if (items.isEmpty) {
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: EmptyStateView(
                            icon: Icons.history,
                            title: l10n.recentActivity,
                            message: l10n.noRecentActivity,
                          ),
                        ),
                      );
                    }

                    return Card(
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: items.length,
                        separatorBuilder: (context, index) =>
                            const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final langCode = Localizations.localeOf(
                            context,
                          ).languageCode;
                          final dateStr = AppDateFormatter.formatLocalized(
                            item.date,
                            languageCode: langCode,
                          );

                          if (item is WorkLedgerItem) {
                            final w = item.workEntry;
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Theme.of(
                                  context,
                                ).colorScheme.primaryContainer,
                                child: Icon(
                                  Icons.work_outline,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onPrimaryContainer,
                                  size: 18,
                                ),
                              ),
                              title: Text(
                                '${l10n.workEntries}: ${w.earnings.formatAdaptive()}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                '$dateStr • ${w.workAmount} ${w.attendanceType.name}',
                              ),
                              trailing: Chip(
                                label: Text(
                                  w.status.name,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                              ),
                              onTap: () =>
                                  context.push('/workers/${w.workerId}'),
                            );
                          } else if (item is PaymentLedgerItem) {
                            final p = item.paymentEntry;
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.amber.shade100,
                                child: Icon(
                                  Icons.payments_outlined,
                                  color: Colors.brown.shade900,
                                  size: 18,
                                ),
                              ),
                              title: Text(
                                '${l10n.payments}: ${p.amount.formatAdaptive()}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                '$dateStr • ${p.paymentType.name}',
                              ),
                              trailing: Chip(
                                label: Text(
                                  p.status.name,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                              ),
                              onTap: () =>
                                  context.push('/workers/${p.workerId}'),
                            );
                          }
                          return const SizedBox.shrink();
                        },
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: theme.colorScheme.primary, size: 24),
              const SizedBox(height: 6),
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
