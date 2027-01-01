import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/date_formatters.dart';
import 'package:digital_khetala_hisab_kitab/data/repositories/worker_ledger_repository.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/empty_state_view.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/features/transactions/screens/widgets/delete_work_entry_dialog.dart';
import 'package:digital_khetala_hisab_kitab/features/transactions/screens/widgets/void_entry_dialog.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

enum _TransactionFilter { all, work, payment }

/// Unified Transaction History screen.
///
/// Displays chronological work records and payments with filtering,
/// status badges, and audited void actions.
class TransactionHistoryScreen extends ConsumerStatefulWidget {
  final String? initialWorkerId;

  const TransactionHistoryScreen({super.key, this.initialWorkerId});

  @override
  ConsumerState<TransactionHistoryScreen> createState() =>
      _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState
    extends ConsumerState<TransactionHistoryScreen> {
  _TransactionFilter _filter = _TransactionFilter.all;
  String? _selectedWorkerId;

  @override
  void initState() {
    super.initState();
    _selectedWorkerId = widget.initialWorkerId;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final householdId = ref.watch(activeHouseholdIdProvider);
    final workersAsync = ref.watch(workersStreamProvider(householdId));
    final transactionsAsync = ref.watch(
      allHouseholdTransactionsProvider(householdId),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.transactionHistory)),
      body: Column(
        children: [
          // Filter Chips
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(
              children: [
                SegmentedButton<_TransactionFilter>(
                  segments: [
                    ButtonSegment(
                      value: _TransactionFilter.all,
                      label: Text(l10n.filterAll),
                    ),
                    ButtonSegment(
                      value: _TransactionFilter.work,
                      label: Text(l10n.filterWork),
                    ),
                    ButtonSegment(
                      value: _TransactionFilter.payment,
                      label: Text(l10n.filterPayments),
                    ),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (selected) {
                    setState(() => _filter = selected.first);
                  },
                ),
              ],
            ),
          ),

          // Worker Filter Dropdown (Optional)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: workersAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (e, stack) => const SizedBox.shrink(),
              data: (workers) => DropdownButtonFormField<String?>(
                initialValue: _selectedWorkerId,
                decoration: InputDecoration(
                  labelText: l10n.selectWorker,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All Workers (${l10n.filterAll})'),
                  ),
                  ...workers.map(
                    (w) => DropdownMenuItem<String?>(
                      value: w.id,
                      child: Text(w.name),
                    ),
                  ),
                ],
                onChanged: (val) => setState(() => _selectedWorkerId = val),
              ),
            ),
          ),

          const Divider(),

          // Transactions List
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                await ref
                    .read(syncCoordinatorProvider)
                    .syncNow(householdId, forceFullPull: true);
                ref.invalidate(allHouseholdTransactionsProvider(householdId));
              },
              child: transactionsAsync.when(
                loading: () => const LoadingView(),
                error: (err, _) => ErrorView(message: err.toString()),
                data: (items) {
                  // Apply filters
                  final filtered = items.where((item) {
                    if (_filter == _TransactionFilter.work &&
                        item is! WorkLedgerItem) {
                      return false;
                    }
                    if (_filter == _TransactionFilter.payment &&
                        item is! PaymentLedgerItem) {
                      return false;
                    }

                    if (_selectedWorkerId != null) {
                      if (item is WorkLedgerItem &&
                          item.workEntry.workerId != _selectedWorkerId) {
                        return false;
                      }
                      if (item is PaymentLedgerItem &&
                          item.paymentEntry.workerId != _selectedWorkerId) {
                        return false;
                      }
                    }

                    return true;
                  }).toList();

                  if (filtered.isEmpty) {
                    return EmptyStateView(
                      icon: Icons.receipt_long_outlined,
                      title: l10n.noTransactions,
                      message: 'No ledger transactions recorded.',
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return _TransactionTile(item: item);
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransactionTile extends ConsumerWidget {
  final LedgerTransactionItem item;

  const _TransactionTile({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final householdId = ref.watch(activeHouseholdIdProvider);
    final workersAsync = ref.watch(workersStreamProvider(householdId));

    final langCode = Localizations.localeOf(context).languageCode;
    final dateStr = AppDateFormatter.formatLocalized(
      item.date,
      languageCode: langCode,
    );

    if (item is WorkLedgerItem) {
      final w = (item as WorkLedgerItem).workEntry;
      final worker = workersAsync.value?.cast<Worker?>().firstWhere(
        (wk) => wk?.id == w.workerId,
        orElse: () => null,
      );
      final workerName = worker?.name ?? 'Worker ID: ${w.workerId}';
      final isVoided = w.status == WorkEntryStatus.voided;

      final workTypesAsync = ref.watch(allWorkTypesStreamProvider(householdId));
      final workTypes = workTypesAsync.value ?? const [];
      final wt = workTypes.cast<WorkType?>().firstWhere(
        (t) => t?.id == w.workTypeId,
        orElse: () => null,
      );
      final workTypeName = wt != null
          ? (langCode == 'ne' ? wt.nameNe : wt.nameEn)
          : 'Task';
      final unitLabel = wt != null
          ? (langCode == 'ne' ? wt.unitLabelNe : wt.unitLabelEn)
          : 'unit';

      return Card(
        color: isVoided
            ? theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
            : null,
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: isVoided
                ? Colors.grey.shade300
                : theme.colorScheme.primaryContainer,
            child: Icon(
              Icons.work_outline,
              color: isVoided
                  ? Colors.grey.shade700
                  : theme.colorScheme.onPrimaryContainer,
            ),
          ),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  workerName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    decoration: isVoided ? TextDecoration.lineThrough : null,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    w.earnings.formatAdaptive(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: isVoided ? Colors.grey : theme.colorScheme.primary,
                      decoration: isVoided ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  Text(
                    langCode == 'ne'
                        ? 'बाँकी: ${item.runningBalance.formatAdaptive()}'
                        : 'Bal: ${item.runningBalance.formatAdaptive()}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(
                '$dateStr • ${w.workAmount} units @ ${w.applicableRate.formatAdaptive()}',
              ),
              if (w.notes != null && w.notes!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  w.notes!,
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
              ],
              if (isVoided && w.voidReason != null) ...[
                const SizedBox(height: 2),
                Text(
                  'Void reason: ${w.voidReason}',
                  style: TextStyle(
                    color: theme.colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Chip(
                label: Text(
                  w.status.name,
                  style: TextStyle(
                    fontSize: 10,
                    color: isVoided ? theme.colorScheme.error : null,
                  ),
                ),
                visualDensity: VisualDensity.compact,
              ),
              if (!isVoided)
                PopupMenuButton<String>(
                  onSelected: (val) {
                    if (val == 'delete') {
                      showDialog(
                        context: context,
                        builder: (_) => DeleteWorkEntryDialog(
                          entry: w,
                          workerName: workerName,
                          workTypeName: workTypeName,
                          unitLabel: unitLabel,
                        ),
                      );
                    } else if (val == 'void') {
                      showDialog(
                        context: context,
                        builder: (_) => VoidEntryDialog.work(entry: w),
                      );
                    }
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            color: theme.colorScheme.error,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(l10n.deleteWorkEntry),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'void',
                      child: Row(
                        children: [
                          Icon(
                            Icons.block,
                            color: theme.colorScheme.error,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(l10n.voidEntry),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      );
    } else if (item is PaymentLedgerItem) {
      final p = (item as PaymentLedgerItem).paymentEntry;
      final worker = workersAsync.value?.cast<Worker?>().firstWhere(
        (wk) => wk?.id == p.workerId,
        orElse: () => null,
      );
      final workerName = worker?.name ?? 'Worker ID: ${p.workerId}';
      final isVoided = p.status == PaymentEntryStatus.voided;

      return Card(
        color: isVoided
            ? theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
            : null,
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: isVoided
                ? Colors.grey.shade300
                : Colors.amber.shade100,
            child: Icon(
              Icons.payments_outlined,
              color: isVoided ? Colors.grey.shade700 : Colors.brown.shade900,
            ),
          ),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  workerName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    decoration: isVoided ? TextDecoration.lineThrough : null,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    p.amount.formatAdaptive(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: isVoided ? Colors.grey : Colors.amber.shade900,
                      decoration: isVoided ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  Text(
                    langCode == 'ne'
                        ? 'बाँकी: ${item.runningBalance.formatAdaptive()}'
                        : 'Bal: ${item.runningBalance.formatAdaptive()}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text('$dateStr • ${p.paymentType.name}'),
              if (p.notes != null && p.notes!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  p.notes!,
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
              ],
              if (isVoided && p.voidReason != null) ...[
                const SizedBox(height: 2),
                Text(
                  'Void reason: ${p.voidReason}',
                  style: TextStyle(
                    color: theme.colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Chip(
                label: Text(
                  p.status.name,
                  style: TextStyle(
                    fontSize: 10,
                    color: isVoided ? theme.colorScheme.error : null,
                  ),
                ),
                visualDensity: VisualDensity.compact,
              ),
              if (!isVoided)
                PopupMenuButton<String>(
                  onSelected: (val) {
                    if (val == 'void') {
                      showDialog(
                        context: context,
                        builder: (_) => VoidEntryDialog.payment(entry: p),
                      );
                    }
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem(
                      value: 'void',
                      child: Row(
                        children: [
                          Icon(
                            Icons.block,
                            color: theme.colorScheme.error,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(l10n.voidEntry),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
