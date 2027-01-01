import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/date_formatters.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/empty_state_view.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Screen for inspecting the system audit trail log.
class AuditLogScreen extends ConsumerWidget {
  const AuditLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final householdId = ref.watch(activeHouseholdIdProvider);
    final auditEventsAsync = ref.watch(
      householdAuditEventsProvider(householdId),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.auditLogsTitle)),
      body: auditEventsAsync.when(
        loading: () => const LoadingView(),
        error: (err, _) => ErrorView(message: err.toString()),
        data: (events) {
          if (events.isEmpty) {
            return EmptyStateView(
              icon: Icons.security_outlined,
              title: l10n.auditLogs,
              message: l10n.noAuditEvents,
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: events.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final event = events[index];
              final dateStr = AppDateFormatter.formatDateTime(event.timestamp);

              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    child: Icon(_getIconForAction(event.action.name)),
                  ),
                  title: Text(
                    '${event.entityType}: ${event.action.name}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text('$dateStr • Performed by: ${event.performedBy}'),
                      if (event.afterSnapshot != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          event.afterSnapshot!,
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                  trailing: Chip(
                    label: Text(
                      event.syncStatus.name,
                      style: const TextStyle(fontSize: 10),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  IconData _getIconForAction(String action) {
    switch (action) {
      case 'create':
        return Icons.add_circle_outline;
      case 'voidAction':
        return Icons.cancel_outlined;
      case 'correct':
        return Icons.edit_note_outlined;
      case 'importRestore':
        return Icons.restore_outlined;
      case 'syncConflict':
        return Icons.sync_problem_outlined;
      case 'archiveAction':
        return Icons.archive_outlined;
      case 'restoreAction':
        return Icons.unarchive_outlined;
      case 'deleteAction':
        return Icons.delete_outline;
      default:
        return Icons.info_outline;
    }
  }
}
