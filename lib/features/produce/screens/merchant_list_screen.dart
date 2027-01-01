import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/produce_merchant.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/empty_state_view.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Screen displaying the list of all produce merchants.
class MerchantListScreen extends ConsumerWidget {
  const MerchantListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final householdId = ref.watch(activeHouseholdIdProvider);
    final merchantsAsync = ref.watch(produceMerchantsStreamProvider(householdId));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.merchants),
      ),
      body: merchantsAsync.when(
        loading: () => const LoadingView(),
        error: (err, _) => ErrorView(message: err.toString()),
        data: (merchants) {
          if (merchants.isEmpty) {
            return EmptyStateView(
              icon: Icons.storefront_outlined,
              title: l10n.noMerchantsFound,
              message: 'Add buyers to track monthly produce deliveries and settlements.',
              actionLabel: l10n.addMerchant,
              onAction: () => context.push('/produce/merchants/add'),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            itemCount: merchants.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final merchant = merchants[index];
              return _MerchantListTile(merchant: merchant);
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/produce/merchants/add'),
        icon: const Icon(Icons.add),
        label: Text(l10n.addMerchant),
      ),
    );
  }
}

class _MerchantListTile extends ConsumerWidget {
  final ProduceMerchant merchant;

  const _MerchantListTile({required this.merchant});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final unsettledItemsAsync =
        ref.watch(produceUnsettledItemsStreamProvider(merchant.id));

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
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primaryContainer,
          child: Icon(
            Icons.storefront,
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
        title: Text(
          merchant.name,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (merchant.notes != null && merchant.notes!.trim().isNotEmpty)
              Text(
                merchant.notes!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            const SizedBox(height: 4),
            unsettledItemsAsync.when(
              data: (items) {
                if (items.isEmpty) {
                  return Text(
                    'All settled',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.green.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  );
                }
                return Text(
                  '${items.length} items unsettled',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.orange.shade800,
                    fontWeight: FontWeight.w600,
                  ),
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
          ],
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: () => context.push('/produce/merchants/${merchant.id}'),
      ),
    );
  }
}
