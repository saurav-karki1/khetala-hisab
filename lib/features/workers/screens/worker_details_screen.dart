import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/date_formatters.dart';
import 'package:digital_khetala_hisab_kitab/data/repositories/worker_ledger_repository.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/balance_badge.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/empty_state_view.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/features/workers/widgets/delete_worker_dialog.dart';
import 'package:digital_khetala_hisab_kitab/features/workers/widgets/worker_work_ledger_view.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Worker Details screen displaying profile, current balance, ledger history,
/// work type names, and a complete account summary.
class WorkerDetailsScreen extends ConsumerWidget {
  final String workerId;

  const WorkerDetailsScreen({super.key, required this.workerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final householdId = ref.watch(activeHouseholdIdProvider);
    final workersAsync = ref.watch(workersStreamProvider(householdId));

    // Load all work types for this household so we can display names.
    final workTypesAsync = ref.watch(allWorkTypesStreamProvider(householdId));

    return workersAsync.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (err, _) => Scaffold(body: ErrorView(message: err.toString())),
      data: (workers) {
        final worker = workers.cast<Worker?>().firstWhere(
          (w) => w?.id == workerId,
          orElse: () => null,
        );

        if (worker == null) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.workerDetails)),
            body: EmptyStateView(
              icon: Icons.person_off_outlined,
              title: l10n.noWorkersFound,
              message: 'Worker not found.',
            ),
          );
        }

        final balanceAsync = ref.watch(workerBalanceProvider(worker.id));
        final workEntriesAsync = ref.watch(
          workEntriesStreamProvider(worker.id),
        );
        final paymentEntriesAsync = ref.watch(
          paymentEntriesStreamProvider(worker.id),
        );

        final workEntries = workEntriesAsync.valueOrNull ?? const [];
        final paymentEntries = paymentEntriesAsync.valueOrNull ?? const [];
        final runningBalances = calculateLedgerRunningBalances(
          openingBalance: worker.openingBalance,
          workEntries: workEntries,
          paymentEntries: paymentEntries,
        );

        // Build a lookup map from workTypeId → WorkType
        final Map<String, WorkType> workTypeMap = {};
        workTypesAsync.whenData((wts) {
          for (final wt in wts) {
            workTypeMap[wt.id] = wt;
          }
        });

        final langCode = Localizations.localeOf(context).languageCode;

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                worker.isActive
                    ? worker.name
                    : '${worker.name} (${l10n.archivedBadge})',
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.receipt_long_outlined),
                  tooltip: l10n.transactionHistory,
                  onPressed: () =>
                      context.push('/transactions?workerId=${worker.id}'),
                ),
                IconButton(
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  tooltip: l10n.generateStatement,
                  onPressed: () =>
                      context.push('/workers/${worker.id}/statement'),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: l10n.editWorker,
                  onPressed: () => context.push('/workers/${worker.id}/edit'),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  onSelected: (val) {
                    if (val == 'archive') {
                      showArchiveWorkerDialog(context, ref, worker);
                    } else if (val == 'restore') {
                      showRestoreWorkerDialog(context, ref, worker);
                    } else if (val == 'delete') {
                      showPermanentDeleteWorkerFlow(context, ref, worker);
                    }
                  },
                  itemBuilder: (ctx) => [
                    if (worker.isActive)
                      PopupMenuItem(
                        value: 'archive',
                        child: Row(
                          children: [
                            const Icon(Icons.archive_outlined, size: 20),
                            const SizedBox(width: 8),
                            Text(l10n.archiveWorker),
                          ],
                        ),
                      )
                    else
                      PopupMenuItem(
                        value: 'restore',
                        child: Row(
                          children: [
                            const Icon(Icons.unarchive_outlined, size: 20),
                            const SizedBox(width: 8),
                            Text(l10n.restoreWorker),
                          ],
                        ),
                      ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_forever_outlined,
                            size: 20,
                            color: Theme.of(context).colorScheme.error,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            l10n.deleteWorker,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
              bottom: TabBar(
                tabs: [
                  Tab(
                    icon: const Icon(Icons.work_outline),
                    text: l10n.workHistory,
                  ),
                  Tab(
                    icon: const Icon(Icons.payments_outlined),
                    text: l10n.paymentHistory,
                  ),
                ],
              ),
            ),
            body: NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        if (!worker.isActive) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .errorContainer
                                  .withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Theme.of(context)
                                    .colorScheme
                                    .error
                                    .withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.archive_outlined,
                                  color: Theme.of(context).colorScheme.error,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    l10n.archivedWorkerBanner,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onErrorContainer,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => showRestoreWorkerDialog(
                                    context,
                                    ref,
                                    worker,
                                  ),
                                  child: Text(l10n.restoreWorker),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Balance Hero Card
                        Card(
                          color: Theme.of(context).colorScheme.surfaceContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(20.0),
                            child: Column(
                              children: [
                                Text(
                                  l10n.balance,
                                  style: Theme.of(context).textTheme.labelLarge
                                      ?.copyWith(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                balanceAsync.when(
                                  loading: () =>
                                      const CircularProgressIndicator(),
                                  error: (err, _) =>
                                      Text(l10n.error(err.toString())),
                                  data: (balance) => Column(
                                    children: [
                                      // Current net balance (large)
                                      Text(
                                        balance.netBalance.formatAdaptive(),
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                      const SizedBox(height: 8),
                                      BalanceBadge(balance: balance),
                                      if (balance.hasPendingConflicts) ...[
                                        const SizedBox(height: 12),
                                        Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .errorContainer
                                                .withValues(alpha: 0.5),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            border: Border.all(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .error
                                                  .withValues(alpha: 0.3),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.warning_amber_rounded,
                                                color: Theme.of(
                                                  context,
                                                ).colorScheme.error,
                                                size: 20,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      l10n.balanceConflictWarning,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Theme.of(context)
                                                            .colorScheme
                                                            .onErrorContainer,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    GestureDetector(
                                                      onTap: () => context.push(
                                                        '/conflicts',
                                                      ),
                                                      child: Text(
                                                        l10n.resolveConflict,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: Theme.of(
                                                            context,
                                                          ).colorScheme.error,
                                                          decoration:
                                                              TextDecoration
                                                                  .underline,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],

                                      // Ledger breakdown
                                      const SizedBox(height: 16),
                                      const Divider(),
                                      const SizedBox(height: 8),
                                      _LedgerSummaryRow(
                                        label: 'खाता शुरुवात (Opening Balance)',
                                        amount: balance.openingBalance
                                            .formatAdaptive(),
                                        icon: Icons.account_balance_outlined,
                                      ),
                                      _LedgerSummaryRow(
                                        label: 'जम्मा कमाई (Total Earnings)',
                                        amount: balance.totalActiveEarnings
                                            .formatAdaptive(),
                                        icon: Icons.add_circle_outline,
                                        amountColor: Colors.green.shade700,
                                      ),
                                      _LedgerSummaryRow(
                                        label:
                                            'जम्मा भुक्तानी (Total Payments)',
                                        amount: balance.totalActivePayments
                                            .formatAdaptive(),
                                        icon: Icons.remove_circle_outline,
                                        amountColor: Colors.red.shade700,
                                      ),
                                    ],
                                  ),
                                ),

                                // Worker phone (if set)
                                if (worker.phone != null &&
                                    worker.phone!.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.phone, size: 16),
                                      const SizedBox(width: 6),
                                      Text(worker.phone!),
                                    ],
                                  ),
                                ],

                                // Worker address (if set)
                                if (worker.address != null &&
                                    worker.address!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.location_on_outlined,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(worker.address!),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Action Buttons
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () => context.push(
                                  '/work-entries/record?workerId=${worker.id}',
                                ),
                                icon: const Icon(Icons.add_task),
                                label: Text(l10n.recordWork),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: () => context.push(
                                  '/payments/record?workerId=${worker.id}',
                                ),
                                icon: const Icon(Icons.payment),
                                label: Text(l10n.recordPayment),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => context
                                    .push('/workers/${worker.id}/statement'),
                                icon: const Icon(Icons.picture_as_pdf_outlined),
                                label: Text(l10n.generateStatement),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => context.push(
                                  '/transactions?workerId=${worker.id}',
                                ),
                                icon: const Icon(Icons.receipt_long_outlined),
                                label: Text(l10n.transactionHistory),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              body: TabBarView(
                children: [
                  // Tab 1: Work Entries — compact date-wise accounting ledger grouped by BS month
                  workEntriesAsync.when(
                    loading: () => const LoadingView(),
                    error: (err, _) => ErrorView(message: err.toString()),
                    data: (entries) => WorkerWorkLedgerView(
                      entries: entries,
                      workTypeMap: workTypeMap,
                      workerName: worker.name,
                      runningBalances: runningBalances,
                      onRecordWork: () => context.push(
                        '/work-entries/record?workerId=${worker.id}',
                      ),
                    ),
                  ),

                  // Tab 2: Payment History — shows date, amount, running balance, notes
                  paymentEntriesAsync.when(
                    loading: () => const LoadingView(),
                    error: (err, _) => ErrorView(message: err.toString()),
                    data: (payments) {
                      if (payments.isEmpty) {
                        return EmptyStateView(
                          icon: Icons.payments_outlined,
                          title: l10n.noPaymentRecords,
                          message: l10n.recordPayment,
                          actionLabel: l10n.recordPayment,
                          onAction: () => context.push(
                            '/payments/record?workerId=${worker.id}',
                          ),
                        );
                      }

                      return ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: payments.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final p = payments[index];
                          final dateStr = AppDateFormatter.formatLocalized(
                            p.paymentDate,
                            languageCode: langCode,
                          );
                          final runningBal = runningBalances[p.id];

                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        dateStr,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            p.amount.formatAdaptive(),
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: Colors.amber.shade900,
                                              fontSize: 16,
                                            ),
                                          ),
                                          if (runningBal != null)
                                            Text(
                                              langCode == 'ne'
                                                  ? 'बाँकी: ${runningBal.formatAdaptive()}'
                                                  : 'Bal: ${runningBal.formatAdaptive()}',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w500,
                                                color: Theme.of(
                                                  context,
                                                ).colorScheme.onSurfaceVariant,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  if (p.notes != null &&
                                      p.notes!.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      p.notes!,
                                      style: TextStyle(
                                        fontStyle: FontStyle.italic,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                  if (p.status.name != 'active') ...[
                                    const SizedBox(height: 4),
                                    Chip(
                                      label: Text(
                                        p.status.name.toUpperCase(),
                                        style: const TextStyle(fontSize: 10),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A compact ledger summary row for the balance card.
class _LedgerSummaryRow extends StatelessWidget {
  final String label;
  final String amount;
  final IconData icon;
  final Color? amountColor;

  const _LedgerSummaryRow({
    required this.label,
    required this.amount,
    required this.icon,
    this.amountColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Text(
            amount,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: amountColor,
            ),
          ),
        ],
      ),
    );
  }
}
