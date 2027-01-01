import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/balance_badge.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/empty_state_view.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Worker List screen.
///
/// Features:
///  - Search workers by name
///  - List with live balance status badge
///  - Empty state with CTA
///  - Tap worker to open details
class WorkerListScreen extends ConsumerStatefulWidget {
  const WorkerListScreen({super.key});

  @override
  ConsumerState<WorkerListScreen> createState() => _WorkerListScreenState();
}

class _WorkerListScreenState extends ConsumerState<WorkerListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _showArchived = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final householdAsync = ref.watch(activeHouseholdProvider);

    return householdAsync.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (err, _) => Scaffold(body: ErrorView(message: err.toString())),
      data: (household) {
        final workersAsync = ref.watch(workersStreamProvider(household.id));

        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.workers),
            actions: [
              IconButton(
                icon: const Icon(Icons.person_add_outlined),
                tooltip: l10n.addWorker,
                onPressed: () => context.push('/workers/add'),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => context.push('/workers/add'),
            icon: const Icon(Icons.add),
            label: Text(l10n.addWorker),
          ),
          body: Column(
            children: [
              // Search field
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: l10n.searchWorkers,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    isDense: true,
                  ),
                  onChanged: (val) {
                    setState(() => _searchQuery = val.trim().toLowerCase());
                  },
                ),
              ),

              // Filter Chips: Active vs Archived
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: Text(l10n.activeTab),
                      selected: !_showArchived,
                      onSelected: (val) {
                        if (val) setState(() => _showArchived = false);
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(l10n.archivedTab),
                      selected: _showArchived,
                      onSelected: (val) {
                        if (val) setState(() => _showArchived = true);
                      },
                    ),
                  ],
                ),
              ),

              // Workers list
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    await ref
                        .read(syncCoordinatorProvider)
                        .syncNow(household.id, forceFullPull: true);
                    ref.invalidate(workersStreamProvider(household.id));
                  },
                  child: workersAsync.when(
                    loading: () => const LoadingView(),
                    error: (err, _) => ErrorView(message: err.toString()),
                    data: (workers) {
                      if (workers.isEmpty) {
                        return EmptyStateView(
                          icon: Icons.people_outline,
                          title: l10n.noWorkersYet,
                          message: l10n.addFirstWorker,
                          actionLabel: l10n.addWorker,
                          onAction: () => context.push('/workers/add'),
                        );
                      }

                      final filtered = workers.where((w) {
                        // Filter active vs archived
                        if (_showArchived ? w.isActive : !w.isActive) {
                          return false;
                        }

                        if (_searchQuery.isEmpty) return true;
                        return w.name.toLowerCase().contains(_searchQuery) ||
                            (w.phone != null && w.phone!.contains(_searchQuery));
                      }).toList();

                      if (filtered.isEmpty) {
                        if (_showArchived) {
                          return EmptyStateView(
                            icon: Icons.archive_outlined,
                            title: l10n.noArchivedWorkers,
                            message: 'No workers are currently archived.',
                          );
                        }
                        return EmptyStateView(
                          icon: Icons.search_off,
                          title: l10n.noWorkersFound,
                          message: l10n.searchWorkers,
                        );
                      }

                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 80),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final worker = filtered[index];
                          return _WorkerListTile(worker: worker);
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _WorkerListTile extends ConsumerWidget {
  final Worker worker;

  const _WorkerListTile({required this.worker});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balanceAsync = ref.watch(workerBalanceProvider(worker.id));

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: Text(
            worker.name.isNotEmpty ? worker.name[0].toUpperCase() : '?',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onPrimaryContainer,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Text(
          worker.isActive
              ? worker.name
              : '${worker.name} (${AppLocalizations.of(context).archivedBadge})',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 16,
            color:
                worker.isActive ? null : Theme.of(context).colorScheme.outline,
          ),
        ),
        subtitle: worker.phone != null && worker.phone!.isNotEmpty
            ? Text(worker.phone!)
            : null,
        trailing: balanceAsync.when(
          loading: () => const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          error: (e, stack) => const Icon(Icons.error_outline, size: 20),
          data: (balance) => BalanceBadge(balance: balance, compact: true),
        ),
        onTap: () => context.push('/workers/${worker.id}'),
      ),
    );
  }
}
