import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nepali_utils/nepali_utils.dart';
import 'package:printing/printing.dart';

import 'package:digital_khetala_hisab_kitab/core/utils/date_formatters.dart';
import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/features/reports/services/worker_statement_pdf_service.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/nepali_date_picker.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

enum StatementPeriodFilter { allTime, thisMonthBs, custom }

/// Screen allowing the user to configure, preview, download, share, and print
/// a worker's account statement PDF.
///
/// INVARIANTS:
/// - Strictly read-only operation: Never marks any entry as settled or mutates database state.
/// - Accurately computes opening and closing balance across selected period.
class WorkerStatementPreviewScreen extends ConsumerStatefulWidget {
  final String workerId;

  const WorkerStatementPreviewScreen({super.key, required this.workerId});

  @override
  ConsumerState<WorkerStatementPreviewScreen> createState() =>
      _WorkerStatementPreviewScreenState();
}

class _WorkerStatementPreviewScreenState
    extends ConsumerState<WorkerStatementPreviewScreen> {
  StatementPeriodFilter _periodFilter = StatementPeriodFilter.allTime;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  void _setPeriod(StatementPeriodFilter filter) {
    if (filter == _periodFilter && filter != StatementPeriodFilter.custom) {
      return;
    }

    if (filter == StatementPeriodFilter.thisMonthBs) {
      final nowBs = NepaliDateTime.now();
      final startBs = NepaliDateTime(nowBs.year, nowBs.month, 1);
      final daysInMonth = nowBs.totalDays;
      final endBs = NepaliDateTime(
        nowBs.year,
        nowBs.month,
        daysInMonth,
        23,
        59,
        59,
      );

      setState(() {
        _periodFilter = filter;
        _customStartDate = startBs.toDateTime();
        _customEndDate = endBs.toDateTime();
      });
    } else if (filter == StatementPeriodFilter.allTime) {
      setState(() {
        _periodFilter = filter;
        _customStartDate = null;
        _customEndDate = null;
      });
    } else {
      _selectCustomDateRange();
    }
  }

  Future<void> _selectCustomDateRange() async {
    final now = DateTime.now();
    final initialRange = DateTimeRange(
      start: _customStartDate ?? now.subtract(const Duration(days: 30)),
      end: _customEndDate ?? now,
    );

    final picked = await showNepaliDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange: initialRange,
    );

    if (picked != null) {
      setState(() {
        _periodFilter = StatementPeriodFilter.custom;
        _customStartDate = picked.start;
        _customEndDate = picked.end;
      });
    }
  }

  String _formatBsRange(DateTime start, DateTime end) {
    try {
      final bsStart = start.toNepaliDateTime();
      final bsEnd = end.toNepaliDateTime();
      return '${bsStart.year}/${bsStart.month.toString().padLeft(2, '0')}/${bsStart.day.toString().padLeft(2, '0')} - ${bsEnd.year}/${bsEnd.month.toString().padLeft(2, '0')}/${bsEnd.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return '${AppDateFormatter.formatDisplay(start)} - ${AppDateFormatter.formatDisplay(end)}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    final householdId = ref.watch(activeHouseholdIdProvider);
    final householdAsync = ref.watch(activeHouseholdProvider);
    final workersAsync = ref.watch(workersStreamProvider(householdId));
    final workEntriesAsync = ref.watch(
      workEntriesStreamProvider(widget.workerId),
    );
    final paymentEntriesAsync = ref.watch(
      paymentEntriesStreamProvider(widget.workerId),
    );
    final workTypesAsync = ref.watch(allWorkTypesStreamProvider(householdId));
    final balanceAsync = ref.watch(workerBalanceProvider(widget.workerId));
    final pdfService = ref.watch(workerStatementPdfServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.statementTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.date_range_outlined),
            tooltip: 'Custom Date Range',
            onPressed: _selectCustomDateRange,
          ),
        ],
      ),
      body: workersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text(l10n.error(err.toString()))),
        data: (workers) {
          final worker = workers.cast<Worker?>().firstWhere(
            (w) => w?.id == widget.workerId,
            orElse: () => null,
          );
          if (worker == null) {
            return Center(child: Text(l10n.error('Worker not found')));
          }

          return householdAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(child: Text(l10n.error(err.toString()))),
            data: (household) {
              return workEntriesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) =>
                    Center(child: Text(l10n.error(err.toString()))),
                data: (allWorkEntries) {
                  return paymentEntriesAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (err, _) =>
                        Center(child: Text(l10n.error(err.toString()))),
                    data: (allPaymentEntries) {
                      return workTypesAsync.when(
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (err, _) =>
                            Center(child: Text(l10n.error(err.toString()))),
                        data: (workTypesList) {
                          final Map<String, WorkType> workTypesMap = {
                            for (final wt in workTypesList) wt.id: wt,
                          };

                          final hasConflicts =
                              balanceAsync.valueOrNull?.hasPendingConflicts ??
                              false;

                          // Compute period-filtered entries & opening balance
                          final DateTime? fromDate = _customStartDate;
                          final DateTime? toDate = _customEndDate;

                          // 1. Prior records before fromDate
                          Money effectiveOpening = worker.openingBalance;
                          if (fromDate != null) {
                            for (final we in allWorkEntries) {
                              if (we.isActive &&
                                  we.workDate.isBefore(fromDate)) {
                                effectiveOpening += we.earnings;
                              }
                            }
                            for (final pe in allPaymentEntries) {
                              if (pe.isActive &&
                                  pe.paymentDate.isBefore(fromDate)) {
                                effectiveOpening -= pe.amount;
                              }
                            }
                          }

                          // 2. Records within the period
                          final periodWorkEntries =
                              allWorkEntries.where((we) {
                                if (fromDate != null &&
                                    we.workDate.isBefore(fromDate)) {
                                  return false;
                                }
                                if (toDate != null &&
                                    we.workDate.isAfter(toDate)) {
                                  return false;
                                }
                                return true;
                              }).toList()..sort(
                                (a, b) => a.workDate.compareTo(b.workDate),
                              );

                          final periodPaymentEntries =
                              allPaymentEntries.where((pe) {
                                if (fromDate != null &&
                                    pe.paymentDate.isBefore(fromDate)) {
                                  return false;
                                }
                                if (toDate != null &&
                                    pe.paymentDate.isAfter(toDate)) {
                                  return false;
                                }
                                return true;
                              }).toList()..sort(
                                (a, b) =>
                                    a.paymentDate.compareTo(b.paymentDate),
                              );

                          Money totalEarnings = Money.zero;
                          for (final we in periodWorkEntries) {
                            if (we.isActive) totalEarnings += we.earnings;
                          }

                          Money totalPayments = Money.zero;
                          for (final pe in periodPaymentEntries) {
                            if (pe.isActive) totalPayments += pe.amount;
                          }

                          final closingBalance =
                              effectiveOpening + totalEarnings - totalPayments;

                          final statementData = WorkerStatementData(
                            household: household,
                            worker: worker,
                            fromDate: fromDate,
                            toDate: toDate,
                            workEntries: periodWorkEntries,
                            paymentEntries: periodPaymentEntries,
                            workTypes: workTypesMap,
                            openingBalance: effectiveOpening,
                            totalActiveEarnings: totalEarnings,
                            totalActivePayments: totalPayments,
                            closingBalance: closingBalance,
                            hasPendingConflicts: hasConflicts,
                            generatedAt: DateTime.now().toUtc(),
                          );

                          return Column(
                            children: [
                              // 1. Period Filter Selector
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                color: theme.colorScheme.surfaceContainer,
                                child: Column(
                                  children: [
                                    SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                        children: [
                                          ChoiceChip(
                                            label: Text(l10n.periodAllTime),
                                            selected:
                                                _periodFilter ==
                                                StatementPeriodFilter.allTime,
                                            onSelected: (_) => _setPeriod(
                                              StatementPeriodFilter.allTime,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          ChoiceChip(
                                            label: Text(l10n.periodThisMonth),
                                            selected:
                                                _periodFilter ==
                                                StatementPeriodFilter
                                                    .thisMonthBs,
                                            onSelected: (_) => _setPeriod(
                                              StatementPeriodFilter.thisMonthBs,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          ChoiceChip(
                                            label: Text(
                                              _periodFilter ==
                                                          StatementPeriodFilter
                                                              .custom &&
                                                      _customStartDate !=
                                                          null &&
                                                      _customEndDate != null
                                                  ? _formatBsRange(_customStartDate!, _customEndDate!)
                                                  : l10n.periodCustom,
                                            ),
                                            selected:
                                                _periodFilter ==
                                                StatementPeriodFilter.custom,
                                            onSelected: (_) => _setPeriod(
                                              StatementPeriodFilter.custom,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    // Notice
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.info_outline,
                                          size: 14,
                                          color: theme.colorScheme.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            l10n.pdfReadOnlyNotice,
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: theme
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),

                              // 2. Interactive PDF Preview
                              Expanded(
                                child: PdfPreview(
                                  build: (format) => pdfService
                                      .generateStatementPdf(statementData),
                                  canChangeOrientation: false,
                                  canChangePageFormat: false,
                                  allowPrinting: true,
                                  allowSharing: true,
                                  dpi: 110,
                                  maxPageWidth: 600,
                                  pdfFileName:
                                      '${worker.name.replaceAll(RegExp(r'\s+'), '_')}_Statement.pdf',
                                  loadingWidget: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const CircularProgressIndicator(),
                                        const SizedBox(height: 12),
                                        Text(l10n.loading),
                                      ],
                                    ),
                                  ),
                                  onError: (context, error) => Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(16.0),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.error_outline,
                                            size: 48,
                                            color: theme.colorScheme.error,
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            l10n.error(error.toString()),
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              color: theme.colorScheme.error,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
