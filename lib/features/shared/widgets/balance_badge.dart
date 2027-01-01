import 'package:flutter/material.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_balance.dart';

/// Semantic balance badge widget.
///
/// Visually highlights account status:
/// - Green badge: Owed to worker (positive net balance).
/// - Neutral/grey badge: Settled (zero balance).
/// - Orange/amber badge: Advance paid (negative net balance).
class BalanceBadge extends StatelessWidget {
  final WorkerBalance balance;
  final bool compact;

  const BalanceBadge({super.key, required this.balance, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final Color backgroundColor;
    final Color foregroundColor;
    final IconData icon;
    final String label;

    switch (balance.status) {
      case BalanceStatus.owedToWorker:
        backgroundColor = theme.colorScheme.primaryContainer;
        foregroundColor = theme.colorScheme.onPrimaryContainer;
        icon = Icons.arrow_outward;
        label = compact
            ? balance.netBalance.formatAdaptive()
            : '${balance.netBalance.formatAdaptive()} (बाँकी / Owed)';
        break;

      case BalanceStatus.settled:
        backgroundColor = theme.colorScheme.surfaceContainerHighest;
        foregroundColor = theme.colorScheme.onSurfaceVariant;
        icon = Icons.check_circle_outline;
        label = compact ? 'रू ०' : 'Settled (साफ)';
        break;

      case BalanceStatus.advancePaid:
        backgroundColor = Colors.amber.shade100;
        foregroundColor = Colors.brown.shade900;
        icon = Icons.call_received;
        label = compact
            ? balance.advanceAmount.formatAdaptive()
            : '${balance.advanceAmount.formatAdaptive()} (पेश्की / Advance)';
        break;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: foregroundColor.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 14 : 16, color: foregroundColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: foregroundColor,
              fontWeight: FontWeight.w600,
              fontSize: compact ? 12 : 14,
            ),
          ),
          if (balance.hasPendingConflicts) ...[
            const SizedBox(width: 4),
            Icon(
              Icons.warning_amber_rounded,
              size: 14,
              color: Colors.red.shade700,
            ),
          ],
        ],
      ),
    );
  }
}
