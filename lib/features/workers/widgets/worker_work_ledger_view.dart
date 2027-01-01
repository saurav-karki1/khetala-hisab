import 'package:flutter/material.dart';
import 'package:nepali_utils/nepali_utils.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/date_formatters.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/empty_state_view.dart';
import 'package:digital_khetala_hisab_kitab/features/transactions/screens/widgets/delete_work_entry_dialog.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Represents a grouped monthly ledger of work entries in Nepali Bikram Sambat (BS).
class MonthLedgerGroup {
  final int bsYear;
  final int bsMonth;
  final String title;
  final List<WorkEntry> entries;
  final Money totalEarnings;
  final double totalQuantity;
  final int activeRecordsCount;

  MonthLedgerGroup({
    required this.bsYear,
    required this.bsMonth,
    required this.title,
    required this.entries,
    required this.totalEarnings,
    required this.totalQuantity,
    required this.activeRecordsCount,
  });
}

/// Compact date-wise accounting ledger grouping work entries by Nepali BS month.
///
/// Designed like a traditional agricultural household हिसाब-किताब register.
class WorkerWorkLedgerView extends StatelessWidget {
  final List<WorkEntry> entries;
  final Map<String, WorkType> workTypeMap;
  final String workerName;
  final Map<String, Money>? runningBalances;
  final VoidCallback? onRecordWork;

  const WorkerWorkLedgerView({
    super.key,
    required this.entries,
    required this.workTypeMap,
    required this.workerName,
    this.runningBalances,
    this.onRecordWork,
  });

  /// Groups work entries chronologically by BS year and month (newest first).
  static List<MonthLedgerGroup> groupEntriesByBsMonth(
    List<WorkEntry> entries, {
    required String languageCode,
  }) {
    if (entries.isEmpty) return [];

    final Map<int, List<WorkEntry>> map = {};
    final Map<int, NepaliDateTime> sampleDates = {};

    for (final entry in entries) {
      final bsDate = entry.workDate.toNepaliDateTime();
      final key = bsDate.year * 100 + bsDate.month;
      map.putIfAbsent(key, () => []).add(entry);
      sampleDates.putIfAbsent(key, () => bsDate);
    }

    // Sort month groups newest first (descending key)
    final sortedKeys = map.keys.toList()..sort((a, b) => b.compareTo(a));

    final List<MonthLedgerGroup> groups = [];
    final lang = languageCode == 'ne' ? Language.nepali : Language.english;

    for (final key in sortedKeys) {
      final groupEntries = List<WorkEntry>.from(map[key]!);
      // Sort entries within month newest workDate first; secondary newest createdAt
      groupEntries.sort((a, b) {
        final cmp = b.workDate.compareTo(a.workDate);
        if (cmp != 0) return cmp;
        return b.createdAt.compareTo(a.createdAt);
      });

      int activePaisa = 0;
      double totalQty = 0;
      int activeCount = 0;

      for (final e in groupEntries) {
        if (e.status == WorkEntryStatus.active) {
          activePaisa += e.earnings.inPaisa;
          totalQty += e.workAmount.toDouble();
          activeCount++;
        }
      }

      final sample = sampleDates[key]!;
      String title;
      try {
        title = NepaliDateFormat('MMMM y', lang).format(sample);
      } catch (_) {
        title = '${sample.year}/${sample.month}';
      }

      groups.add(
        MonthLedgerGroup(
          bsYear: sample.year,
          bsMonth: sample.month,
          title: title,
          entries: groupEntries,
          totalEarnings: Money.fromPaisa(activePaisa),
          totalQuantity: totalQty,
          activeRecordsCount: activeCount,
        ),
      );
    }

    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final langCode = Localizations.localeOf(context).languageCode;

    if (entries.isEmpty) {
      return EmptyStateView(
        icon: Icons.work_outline,
        title: l10n.noWorkRecords,
        message: langCode == 'ne'
            ? 'यो कामदारको लागि पहिलो काम रेकर्ड गर्नुहोस्।'
            : 'Record the first work entry for this worker.',
        actionLabel: l10n.recordWork,
        onAction: onRecordWork,
      );
    }

    final groups = groupEntriesByBsMonth(entries, languageCode: langCode);

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: groups.length,
      itemBuilder: (context, index) {
        final group = groups[index];
        return _MonthLedgerCard(
          group: group,
          workTypeMap: workTypeMap,
          workerName: workerName,
          runningBalances: runningBalances,
          langCode: langCode,
        );
      },
    );
  }
}

/// Card representing one BS Month's work register.
class _MonthLedgerCard extends StatelessWidget {
  final MonthLedgerGroup group;
  final Map<String, WorkType> workTypeMap;
  final String workerName;
  final Map<String, Money>? runningBalances;
  final String langCode;

  const _MonthLedgerCard({
    required this.group,
    required this.workTypeMap,
    required this.workerName,
    this.runningBalances,
    required this.langCode,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    final rawQty = group.totalQuantity == group.totalQuantity.roundToDouble()
        ? group.totalQuantity.toInt().toString()
        : group.totalQuantity.toStringAsFixed(1);
    final qtyStr = langCode == 'ne' ? NepaliUnicode.convert(rawQty) : rawQty;
    final recordsCountStr = langCode == 'ne'
        ? NepaliUnicode.convert(group.activeRecordsCount.toString())
        : group.activeRecordsCount.toString();

    final summaryText = langCode == 'ne'
        ? '$qtyStr दिन काम ($recordsCountStr रेकर्ड)'
        : '$qtyStr days worked ($recordsCountStr records)';

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.8),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Month Header Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHigh,
              border: Border(
                bottom: BorderSide(
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.6,
                  ),
                ),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_month_outlined,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        summaryText,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      l10n.monthlyTotal,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      group.totalEarnings.formatAdaptive(),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 2. Compact Register Table Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            color: theme.colorScheme.surfaceContainerLowest,
            child: Row(
              children: [
                SizedBox(
                  width: 72,
                  child: Text(
                    langCode == 'ne' ? 'मिति' : 'Date',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    langCode == 'ne' ? 'काम र दर' : 'Task & Rate',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Text(
                  langCode == 'ne' ? 'कमाई' : 'Earnings',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 18), // Spacer aligning with chevron
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1),

          // 3. Compact Ledger Rows
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: group.entries.length,
            separatorBuilder: (context, index) => Divider(
              height: 1,
              thickness: 0.5,
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
            ),
            itemBuilder: (context, index) {
              final entry = group.entries[index];
              return _CompactLedgerRow(
                entry: entry,
                workType: workTypeMap[entry.workTypeId],
                workerName: workerName,
                runningBalance: runningBalances?[entry.id],
                langCode: langCode,
              );
            },
          ),
        ],
      ),
    );
  }
}

/// A compact row in the date-wise work register.
class _CompactLedgerRow extends StatelessWidget {
  final WorkEntry entry;
  final WorkType? workType;
  final String workerName;
  final Money? runningBalance;
  final String langCode;

  const _CompactLedgerRow({
    required this.entry,
    required this.workType,
    required this.workerName,
    this.runningBalance,
    required this.langCode,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isVoided = entry.status != WorkEntryStatus.active;

    // Nepali BS day/month display (e.g. "०५ कात्तिक" or "05 Kartik")
    String dateLabel;
    try {
      final bsDate = entry.workDate.toNepaliDateTime();
      final lang = langCode == 'ne' ? Language.nepali : Language.english;
      dateLabel = NepaliDateFormat('d MMM', lang).format(bsDate);
    } catch (_) {
      dateLabel = AppDateFormatter.formatDisplay(entry.workDate);
    }

    final workTypeName = workType != null
        ? (langCode == 'ne' ? workType!.nameNe : workType!.nameEn)
        : 'Task';
    final unitLabel = workType != null
        ? (langCode == 'ne' ? workType!.unitLabelNe : workType!.unitLabelEn)
        : 'unit';

    final attendanceLabel = _attendanceLabel(
      entry.attendanceType.name,
      langCode,
    );

    return InkWell(
      onTap: () => _showEntryDetailsBottomSheet(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Date Column
            SizedBox(
              width: 72,
              child: Text(
                dateLabel,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: isVoided ? theme.colorScheme.outline : null,
                  decoration: isVoided ? TextDecoration.lineThrough : null,
                ),
              ),
            ),

            // Task Description and Rate Column
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          workTypeName,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: isVoided ? theme.colorScheme.outline : null,
                            decoration: isVoided
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (entry.notes != null && entry.notes!.isNotEmpty) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.note_alt_outlined,
                          size: 13,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${entry.workAmount} $unitLabel · @${entry.applicableRate.formatAdaptive()}/$unitLabel · $attendanceLabel',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isVoided
                          ? theme.colorScheme.outline
                          : theme.colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (isVoided)
                    Text(
                      langCode == 'ne' ? '(रद्द गरिएको)' : '(Voided)',
                      style: TextStyle(
                        fontSize: 10,
                        color: theme.colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            // Earnings and Running Balance Column
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  entry.earnings.formatAdaptive(),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: isVoided
                        ? theme.colorScheme.outline
                        : theme.colorScheme.primary,
                    decoration: isVoided ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (runningBalance != null)
                  Text(
                    langCode == 'ne'
                        ? 'बाँकी: ${runningBalance!.formatAdaptive()}'
                        : 'Bal: ${runningBalance!.formatAdaptive()}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),

            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right,
              size: 16,
              color: theme.colorScheme.outlineVariant,
            ),
          ],
        ),
      ),
    );
  }

  void _showEntryDetailsBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => _WorkEntryDetailSheet(
        entry: entry,
        workType: workType,
        workerName: workerName,
        runningBalance: runningBalance,
        langCode: langCode,
      ),
    );
  }

  static String _attendanceLabel(String typeName, String langCode) {
    if (langCode == 'ne') {
      switch (typeName) {
        case 'fullDay':
          return 'पूरा दिन';
        case 'partialDay':
          return 'आधा दिन';
        case 'manual':
          return 'म्यानुअल';
        default:
          return typeName;
      }
    }
    switch (typeName) {
      case 'fullDay':
        return 'Full Day';
      case 'partialDay':
        return 'Partial Day';
      case 'manual':
        return 'Manual';
      default:
        return typeName;
    }
  }
}

/// Detailed bottom sheet displaying the complete auditable record with void capability.
class _WorkEntryDetailSheet extends StatelessWidget {
  final WorkEntry entry;
  final WorkType? workType;
  final String workerName;
  final Money? runningBalance;
  final String langCode;

  const _WorkEntryDetailSheet({
    required this.entry,
    required this.workType,
    required this.workerName,
    this.runningBalance,
    required this.langCode,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final isVoided = entry.status != WorkEntryStatus.active;

    final dateDual = AppDateFormatter.formatDual(entry.workDate);
    final workTypeName = workType != null
        ? (langCode == 'ne' ? workType!.nameNe : workType!.nameEn)
        : 'Task';
    final unitLabel = workType != null
        ? (langCode == 'ne' ? workType!.unitLabelNe : workType!.unitLabelEn)
        : 'unit';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header Title
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.workRecordDetails,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Chip(
                  label: Text(
                    entry.status.name.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isVoided
                          ? theme.colorScheme.error
                          : theme.colorScheme.primary,
                    ),
                  ),
                  backgroundColor: isVoided
                      ? theme.colorScheme.errorContainer
                      : theme.colorScheme.primaryContainer,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Detail lines
            _DetailLine(
              icon: Icons.person_outline,
              label: l10n.workers,
              value: workerName,
            ),
            _DetailLine(
              icon: Icons.calendar_today_outlined,
              label: langCode == 'ne' ? 'काम गरेको मिति' : 'Work Date',
              value: dateDual,
            ),
            _DetailLine(
              icon: Icons.grass_outlined,
              label: l10n.task,
              value: workTypeName,
            ),
            _DetailLine(
              icon: Icons.scale_outlined,
              label: langCode == 'ne'
                  ? 'परिमाण / नाप'
                  : 'Quantity / Measurement',
              value: '${entry.workAmount} $unitLabel',
            ),
            _DetailLine(
              icon: Icons.sell_outlined,
              label: langCode == 'ne' ? 'लागू दर' : 'Applicable Rate',
              value: '${entry.applicableRate.formatAdaptive()} / $unitLabel',
            ),
            _DetailLine(
              icon: Icons.account_balance_wallet_outlined,
              label: langCode == 'ne' ? 'कुल कमाई' : 'Total Earnings',
              value: entry.earnings.formatAdaptive(),
              valueColor: theme.colorScheme.primary,
              isBold: true,
            ),
            if (runningBalance != null)
              _DetailLine(
                icon: Icons.account_balance_outlined,
                label: langCode == 'ne'
                    ? 'बाँकी हिसाब (यो रेकर्ड पछि)'
                    : 'Balance (After Entry)',
                value: runningBalance!.formatAdaptive(),
                valueColor: theme.colorScheme.primary,
                isBold: true,
              ),
            if (entry.notes != null && entry.notes!.isNotEmpty)
              _DetailLine(
                icon: Icons.notes_outlined,
                label: langCode == 'ne' ? 'कैफियत' : 'Notes',
                value: entry.notes!,
              ),
            if (isVoided && entry.voidReason != null)
              _DetailLine(
                icon: Icons.warning_amber_rounded,
                label: l10n.voidReason,
                value: entry.voidReason!,
                valueColor: theme.colorScheme.error,
              ),

            const SizedBox(height: 20),

            // Actions
            Row(
              children: [
                if (!isVoided) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.colorScheme.error,
                        side: BorderSide(color: theme.colorScheme.error),
                      ),
                      onPressed: () {
                        Navigator.pop(context); // Close bottom sheet
                        showDialog(
                          context: context,
                          builder: (_) => DeleteWorkEntryDialog(
                            entry: entry,
                            workerName: workerName,
                            workTypeName: workTypeName,
                            unitLabel: unitLabel,
                          ),
                        );
                      },
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: Text(l10n.deleteWorkEntry),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: FilledButton.tonal(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l10n.cancel),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;
  final bool isBold;

  const _DetailLine({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
    this.isBold = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
