import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/empty_state_view.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Screen listing all configured work types and rates.
class WorkTypesScreen extends ConsumerWidget {
  const WorkTypesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final householdAsync = ref.watch(activeHouseholdProvider);

    return householdAsync.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (err, _) => Scaffold(body: ErrorView(message: err.toString())),
      data: (household) {
        final workTypesAsync = ref.watch(
          allWorkTypesStreamProvider(household.id),
        );

        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.workTypesTitle),
            actions: [
              IconButton(
                icon: const Icon(Icons.add),
                tooltip: l10n.addWorkType,
                onPressed: () => context.push('/work-types/add'),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => context.push('/work-types/add'),
            icon: const Icon(Icons.add),
            label: Text(l10n.addWorkType),
          ),
          body: workTypesAsync.when(
            loading: () => const LoadingView(),
            error: (err, _) => ErrorView(message: err.toString()),
            data: (workTypes) {
              if (workTypes.isEmpty) {
                return EmptyStateView(
                  icon: Icons.category_outlined,
                  title: l10n.workTypesTitle,
                  message: 'No work types configured yet.',
                  actionLabel: l10n.addWorkType,
                  onAction: () => context.push('/work-types/add'),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                itemCount: workTypes.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final wt = workTypes[index];
                  return _WorkTypeCard(workType: wt);
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _WorkTypeCard extends StatelessWidget {
  final WorkType workType;

  const _WorkTypeCard({required this.workType});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.secondaryContainer,
          child: Icon(
            Icons.grass_outlined,
            color: theme.colorScheme.onSecondaryContainer,
          ),
        ),
        title: Text(
          '${workType.nameEn} / ${workType.nameNe}',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4.0),
          child: Text(
            '${workType.defaultRate.formatAdaptive()} per ${workType.unitLabelEn} (${workType.unitLabelNe})',
            style: TextStyle(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.tune_outlined),
              tooltip: l10n.rateOverrides,
              onPressed: () => context.push(
                '/work-types/${workType.id}/overrides?name=${Uri.encodeComponent(workType.nameEn)}',
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: l10n.editWorkType,
              onPressed: () => context.push('/work-types/${workType.id}/edit'),
            ),
          ],
        ),
      ),
    );
  }
}
