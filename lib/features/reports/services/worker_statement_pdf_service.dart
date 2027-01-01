import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:nepali_utils/nepali_utils.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:digital_khetala_hisab_kitab/core/utils/money.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/attendance_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/entry_status.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/payment_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_entry.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/work_type.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/worker_balance.dart';

/// Data model required to render a complete worker account statement.
class WorkerStatementData {
  final Household household;
  final Worker worker;
  final DateTime? fromDate;
  final DateTime? toDate;
  final List<WorkEntry> workEntries;
  final List<PaymentEntry> paymentEntries;
  final Map<String, WorkType> workTypes;
  final Money openingBalance;
  final Money totalActiveEarnings;
  final Money totalActivePayments;
  final Money closingBalance;
  final bool hasPendingConflicts;
  final DateTime generatedAt;

  const WorkerStatementData({
    required this.household,
    required this.worker,
    this.fromDate,
    this.toDate,
    required this.workEntries,
    required this.paymentEntries,
    required this.workTypes,
    required this.openingBalance,
    required this.totalActiveEarnings,
    required this.totalActivePayments,
    required this.closingBalance,
    required this.hasPendingConflicts,
    required this.generatedAt,
  });

  /// Classifies the final closing balance.
  BalanceStatus get closingStatus {
    if (closingBalance.inPaisa > 0) return BalanceStatus.owedToWorker;
    if (closingBalance.inPaisa < 0) return BalanceStatus.advancePaid;
    return BalanceStatus.settled;
  }
}

/// Service that builds professional, read-only PDF statements and payment receipts.
///
/// CRITICAL INVARIANTS:
/// - Strictly read-only: Never modifies any account balance, status, or SQLite record.
/// - Preserves exact integer paisa arithmetic throughout summary calculations.
/// - Clear labelling for advances (negative balances) and settled accounts.
class WorkerStatementPdfService {
  final DateFormat _dateFormat = DateFormat('yyyy-MM-dd');

  static pw.Font? _cachedRegularFont;
  static pw.Font? _cachedBoldFont;

  /// Preloads and caches the Unicode Devanagari fonts from assets (or local filesystem in tests).
  ///
  /// This ensures Nepali text (Devanagari script) in notes, worker names, work types,
  /// and headers renders correctly without missing-character boxes, fully offline.
  static Future<void> loadFonts() async {
    if (_cachedRegularFont != null && _cachedBoldFont != null) return;

    // 1. Try loading via rootBundle (standard Flutter app runtime)
    try {
      final regularData = await rootBundle.load('assets/fonts/NotoSansDevanagari-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/NotoSansDevanagari-Bold.ttf');
      _cachedRegularFont = pw.Font.ttf(regularData);
      _cachedBoldFont = pw.Font.ttf(boldData);
      return;
    } catch (_) {}

    // 2. Fallback for unit tests (reading directly from filesystem)
    try {
      final regularFile = File('assets/fonts/NotoSansDevanagari-Regular.ttf');
      final boldFile = File('assets/fonts/NotoSansDevanagari-Bold.ttf');
      if (regularFile.existsSync() && boldFile.existsSync()) {
        final regularBytes = await regularFile.readAsBytes();
        final boldBytes = await boldFile.readAsBytes();
        _cachedRegularFont = pw.Font.ttf(regularBytes.buffer.asByteData());
        _cachedBoldFont = pw.Font.ttf(boldBytes.buffer.asByteData());
        return;
      }
    } catch (_) {}
  }

  /// Generates the raw PDF bytes for a worker statement.
  Future<Uint8List> generateStatementPdf(
    WorkerStatementData data, {
    pw.Font? regularFont,
    pw.Font? boldFont,
    List<pw.Font>? fontFallback,
  }) async {
    final pdf = pw.Document(
      title: '${data.worker.name} - Statement',
      author: data.household.name,
      creator: 'Digital Khetala Hisab-Kitab',
    );

    if (_cachedRegularFont == null || _cachedBoldFont == null) {
      await loadFonts();
    }

    final fontRegular = regularFont ?? _cachedRegularFont ?? pw.Font.helvetica();
    final fontBold = boldFont ?? _cachedBoldFont ?? pw.Font.helveticaBold();

    final fallbacks = fontFallback ?? [
      if (_cachedRegularFont != null && fontRegular != _cachedRegularFont) _cachedRegularFont!,
    ];

    final theme = pw.ThemeData.withFont(
      base: fontRegular,
      bold: fontBold,
      fontFallback: fallbacks.isNotEmpty ? fallbacks : null,
    );

    pdf.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 32, vertical: 28),
        maxPages: 100,
        header: (context) => _buildHeader(data, context),
        footer: (context) => _buildFooter(data, context),
        build: (context) => [
          _buildWorkerAndPeriodCard(data),
          pw.SizedBox(height: 10),
          _buildReadOnlyNotice(),
          if (data.hasPendingConflicts) ...[
            pw.SizedBox(height: 8),
            _buildConflictWarningBanner(),
          ],
          pw.SizedBox(height: 12),
          _buildFinancialSummaryCards(data),
          pw.SizedBox(height: 18),
          _buildWorkEntriesSection(data),
          pw.SizedBox(height: 18),
          _buildPaymentEntriesSection(data),
          pw.SizedBox(height: 24),
          _buildSignatureSection(),
        ],
      ),
    );

    return pdf.save();
  }

  pw.Widget _buildHeader(WorkerStatementData data, pw.Context context) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 12),
      padding: const pw.EdgeInsets.only(bottom: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.grey400, width: 1),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                data.household.name.toUpperCase(),
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green900,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'WORKER ACCOUNT STATEMENT',
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey800,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'Date: ${_formatDateWithBs(data.generatedAt)}',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey700,
                ),
              ),
              pw.Text(
                'Household ID: ${data.household.id}',
                style: const pw.TextStyle(
                  fontSize: 8,
                  color: PdfColors.grey600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildFooter(WorkerStatementData data, pw.Context context) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 12),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.grey300, width: 0.8),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Digital Khetala Hisab-Kitab - Offline Agricultural Accounting',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
          pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildWorkerAndPeriodCard(WorkerStatementData data) {
    final periodText = (data.fromDate == null && data.toDate == null)
        ? 'All Time Records'
        : 'Period: ${_formatDateWithBs(data.fromDate ?? data.worker.createdAt)}  to  ${_formatDateWithBs(data.toDate ?? data.generatedAt)}';

    return pw.Container(
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
        border: pw.Border.all(color: PdfColors.grey300, width: 0.8),
      ),
      padding: const pw.EdgeInsets.all(10),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'WORKER DETAILS',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey700,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  data.worker.name,
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                if (data.worker.phone != null && data.worker.phone!.isNotEmpty)
                  pw.Text(
                    'Phone: ${data.worker.phone}',
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey800,
                    ),
                  ),
                pw.Text(
                  'Worker ID: ${data.worker.clientId.isNotEmpty ? data.worker.clientId : data.worker.id}',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: PdfColors.grey600,
                  ),
                ),
              ],
            ),
          ),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  'STATEMENT SCOPE',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey700,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  periodText,
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.grey900,
                  ),
                  textAlign: pw.TextAlign.right,
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'Total Records: ${data.workEntries.length} work / ${data.paymentEntries.length} payment',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildReadOnlyNotice() {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: pw.BoxDecoration(
        color: PdfColors.amber50,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
        border: pw.Border.all(color: PdfColors.amber300, width: 0.8),
      ),
      child: pw.Row(
        children: [
          pw.Container(
            width: 14,
            height: 14,
            alignment: pw.Alignment.center,
            decoration: const pw.BoxDecoration(
              color: PdfColors.amber800,
              shape: pw.BoxShape.circle,
            ),
            child: pw.Text(
              '!',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: pw.Text(
              'NOTICE: This statement is an informational ledger summary. Generating or printing this document does NOT settle, clear, or modify any financial balance.',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.amber900),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildConflictWarningBanner() {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: pw.BoxDecoration(
        color: PdfColors.red50,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
        border: pw.Border.all(color: PdfColors.red300, width: 0.8),
      ),
      child: pw.Text(
        'WARNING: This worker has pending sync conflicts across devices. Conflicted transactions are temporarily excluded from this summary until resolved in the Conflicts screen.',
        style: pw.TextStyle(
          fontSize: 8,
          color: PdfColors.red900,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  pw.Widget _buildFinancialSummaryCards(WorkerStatementData data) {
    String balanceLabel;
    PdfColor balanceColor;
    PdfColor balanceBg;

    switch (data.closingStatus) {
      case BalanceStatus.owedToWorker:
        balanceLabel = 'OWED TO WORKER';
        balanceColor = PdfColors.red800;
        balanceBg = PdfColors.red50;
        break;
      case BalanceStatus.advancePaid:
        balanceLabel = 'ADVANCE / EXCESS PAID';
        balanceColor = PdfColors.blue800;
        balanceBg = PdfColors.blue50;
        break;
      case BalanceStatus.settled:
        balanceLabel = 'ACCOUNT FULLY SETTLED';
        balanceColor = PdfColors.green800;
        balanceBg = PdfColors.green50;
        break;
    }

    return pw.Row(
      children: [
        _buildSummaryMetricBox(
          label: 'OPENING BALANCE',
          amount: data.openingBalance,
          subtitle: data.openingBalance.inPaisa >= 0 ? 'Owed' : 'Advance',
        ),
        pw.SizedBox(width: 6),
        _buildSummaryMetricBox(
          label: 'TOTAL EARNINGS',
          amount: data.totalActiveEarnings,
          subtitle:
              '${data.workEntries.where((w) => w.isActive).length} active entries',
          valueColor: PdfColors.green900,
        ),
        pw.SizedBox(width: 6),
        _buildSummaryMetricBox(
          label: 'TOTAL PAYMENTS',
          amount: data.totalActivePayments,
          subtitle:
              '${data.paymentEntries.where((p) => p.isActive).length} active payments',
          valueColor: PdfColors.blue900,
        ),
        pw.SizedBox(width: 6),
        pw.Expanded(
          flex: 4,
          child: pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: balanceBg,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              border: pw.Border.all(color: balanceColor, width: 1.2),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  balanceLabel,
                  style: pw.TextStyle(
                    fontSize: 7.5,
                    fontWeight: pw.FontWeight.bold,
                    color: balanceColor,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'Rs. ${_formatMoney(data.closingBalance.abs())}',
                  style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: balanceColor,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  data.closingStatus == BalanceStatus.advancePaid
                      ? 'Worker received more than earnings'
                      : data.closingStatus == BalanceStatus.owedToWorker
                      ? 'Payable balance'
                      : 'Zero balance',
                  style: const pw.TextStyle(
                    fontSize: 7,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  pw.Widget _buildSummaryMetricBox({
    required String label,
    required Money amount,
    required String subtitle,
    PdfColor? valueColor,
  }) {
    return pw.Expanded(
      flex: 3,
      child: pw.Container(
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          color: PdfColors.grey50,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
          border: pw.Border.all(color: PdfColors.grey300, width: 0.8),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: const pw.TextStyle(
                fontSize: 7.5,
                color: PdfColors.grey700,
              ),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              'Rs. ${_formatMoney(amount.abs())}',
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: valueColor ?? PdfColors.grey900,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              subtitle,
              style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the work entries section with chunked tables for memory-efficient
  /// multi-page pagination. Instead of one monolithic [TableHelper.fromTextArray],
  /// rows are split into chunks of [_kRowsPerChunk] with headers repeated on
  /// each chunk so the `pw.MultiPage` layout can naturally break across pages.
  pw.Widget _buildWorkEntriesSection(WorkerStatementData data) {
    final sectionHeader = pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          'WORK LEDGER (DETAILED WORK ENTRIES)',
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.grey800,
          ),
        ),
        pw.Text(
          'Total: Rs. ${_formatMoney(data.totalActiveEarnings)}',
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.green900,
          ),
        ),
      ],
    );

    if (data.workEntries.isEmpty) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          sectionHeader,
          pw.SizedBox(height: 6),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300, width: 0.6),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Text(
              'No work records found for this period.',
              style: const pw.TextStyle(
                fontSize: 8.5,
                color: PdfColors.grey600,
              ),
            ),
          ),
        ],
      );
    }

    // Prepare all row data up front
    final List<List<String>> rowData = data.workEntries.map((entry) {
      final wt = data.workTypes[entry.workTypeId];
      final taskName = wt?.nameEn ?? 'Work';
      final unitLabel = wt?.unitLabelEn ?? '';
      final isVoided = entry.status == WorkEntryStatus.voided;

      final statusNotes = isVoided
          ? 'VOIDED: ${entry.voidReason ?? ""}'
          : (entry.notes ?? '-');

      final dateStr = _formatDateWithBs(entry.workDate);
      final attendanceStr = _attendanceLabel(entry.attendanceType);
      final quantityStr = '${entry.workAmount} $unitLabel'.trim();
      final rateStr = 'Rs. ${_formatMoney(entry.applicableRate)}';
      final earningsStr = isVoided
          ? '(Rs. ${_formatMoney(entry.earnings)}) [VOID]'
          : 'Rs. ${_formatMoney(entry.earnings)}';

      return [
        dateStr,
        taskName,
        attendanceStr,
        quantityStr,
        rateStr,
        earningsStr,
        statusNotes,
      ];
    }).toList();

    final headers = [
      'Date (AD & BS)',
      'Task / Work Type',
      'Attendance',
      'Quantity',
      'Rate',
      'Earnings',
      'Status / Notes',
    ];

    final tableChunks = _buildChunkedTables(headers: headers, rows: rowData);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        sectionHeader,
        pw.SizedBox(height: 6),
        ...tableChunks,
      ],
    );
  }

  /// Builds the payment entries section with chunked tables for memory-efficient
  /// multi-page pagination. See [_buildWorkEntriesSection] for rationale.
  pw.Widget _buildPaymentEntriesSection(WorkerStatementData data) {
    final sectionHeader = pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          'PAYMENT LEDGER (DETAILED PAYMENTS)',
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.grey800,
          ),
        ),
        pw.Text(
          'Total: Rs. ${_formatMoney(data.totalActivePayments)}',
          style: pw.TextStyle(
            fontSize: 9,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blue900,
          ),
        ),
      ],
    );

    if (data.paymentEntries.isEmpty) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          sectionHeader,
          pw.SizedBox(height: 6),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300, width: 0.6),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Text(
              'No payment records found for this period.',
              style: const pw.TextStyle(
                fontSize: 8.5,
                color: PdfColors.grey600,
              ),
            ),
          ),
        ],
      );
    }

    // Prepare all row data up front
    final List<List<String>> rowData = data.paymentEntries.map((entry) {
      final isVoided = entry.status == PaymentEntryStatus.voided;
      final statusNotes = isVoided
          ? 'VOIDED: ${entry.voidReason ?? ""}'
          : (entry.notes ?? '-');

      final dateStr = _formatDateWithBs(entry.paymentDate);
      final modeStr = _paymentTypeLabel(entry.paymentType);
      final amountStr = isVoided
          ? '(Rs. ${_formatMoney(entry.amount)}) [VOID]'
          : 'Rs. ${_formatMoney(entry.amount)}';

      return [dateStr, modeStr, amountStr, statusNotes];
    }).toList();

    final headers = [
      'Date (AD & BS)',
      'Payment Mode',
      'Amount',
      'Status / Reason / Notes',
    ];

    final tableChunks = _buildChunkedTables(headers: headers, rows: rowData);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        sectionHeader,
        pw.SizedBox(height: 6),
        ...tableChunks,
      ],
    );
  }

  /// Maximum rows per table chunk. Keeps individual table widgets small enough
  /// that `pw.MultiPage` can naturally paginate them without excessive memory.
  static const int _kRowsPerChunk = 25;

  /// Splits [rows] into chunks of [_kRowsPerChunk] and builds a
  /// `TableHelper.fromTextArray` for each chunk, with [headers] repeated
  /// on every chunk. This avoids building one monolithic table widget for
  /// large datasets (200+ rows) which causes excessive memory pressure and
  /// ANR crashes on Android.
  List<pw.Widget> _buildChunkedTables({
    required List<String> headers,
    required List<List<String>> rows,
  }) {
    final List<pw.Widget> chunks = [];
    for (int i = 0; i < rows.length; i += _kRowsPerChunk) {
      final end =
          (i + _kRowsPerChunk > rows.length) ? rows.length : i + _kRowsPerChunk;
      final chunkRows = rows.sublist(i, end);

      chunks.add(
        pw.TableHelper.fromTextArray(
          border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
          headerStyle: pw.TextStyle(
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.grey900,
          ),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          cellStyle: const pw.TextStyle(fontSize: 7.5),
          cellAlignment: pw.Alignment.centerLeft,
          cellPadding: const pw.EdgeInsets.symmetric(
            horizontal: 5,
            vertical: 3.5,
          ),
          headers: headers,
          data: chunkRows,
        ),
      );

      // Small gap between chunks (except after the last)
      if (end < rows.length) {
        chunks.add(pw.SizedBox(height: 2));
      }
    }
    return chunks;
  }

  pw.Widget _buildSignatureSection() {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                width: 170,
                decoration: const pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(color: PdfColors.grey600, width: 0.8),
                  ),
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Worker Signature',
                style: const pw.TextStyle(
                  fontSize: 8,
                  color: PdfColors.grey800,
                ),
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Container(
                width: 170,
                decoration: const pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(color: PdfColors.grey600, width: 0.8),
                  ),
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Authorized Signature',
                style: const pw.TextStyle(
                  fontSize: 8,
                  color: PdfColors.grey800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDateWithBs(DateTime date) {
    final ad = _dateFormat.format(date);
    try {
      final bs = date.toNepaliDateTime();
      return '$ad (BS ${bs.year}/${bs.month.toString().padLeft(2, '0')}/${bs.day.toString().padLeft(2, '0')})';
    } catch (_) {
      return ad;
    }
  }

  String _formatMoney(Money money) {
    final whole = money.inRupees;
    final paisa = (money.inPaisa % 100).abs();
    if (paisa == 0) return whole.toString();
    return '$whole.${paisa.toString().padLeft(2, '0')}';
  }

  String _attendanceLabel(AttendanceType type) {
    switch (type) {
      case AttendanceType.fullDay:
        return 'Full Day';
      case AttendanceType.partialDay:
        return 'Partial Day';
      case AttendanceType.manual:
        return 'Manual';
    }
  }

  String _paymentTypeLabel(PaymentType type) {
    switch (type) {
      case PaymentType.payment:
        return 'Payment (Cash)';
      case PaymentType.advance:
        return 'Advance';
      case PaymentType.excessRecovery:
        return 'Excess Recovery';
    }
  }
}
